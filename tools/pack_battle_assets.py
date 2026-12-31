#!/usr/bin/env python3
"""Pack v2.6.4 full battle assets into ninja-heroes-godot without triggering Godot imports."""
import json
import os
import plistlib
import re
import shutil
import xml.etree.ElementTree as ET

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
GODOT_ROOT = os.path.dirname(SCRIPT_DIR)
REPO_ROOT = os.path.dirname(GODOT_ROOT)

APK_EXPORT = os.path.join(REPO_ROOT, "resources", "assets", "armatures", "Export")
LDP_ROOT = os.path.abspath(os.path.join(REPO_ROOT, "..", "..", "NinjaHeroes_LDPlayer_Data", "files", "tmpdirhy"))
LDP_EXPORT = os.path.join(LDP_ROOT, "armatures", "Export")

APK_FACES = os.path.join(REPO_ROOT, "resources", "assets", "UI", "image", "igameFace")
LDP_FACES = os.path.join(LDP_ROOT, "UI", "image", "igameFace")

APK_SOUND = os.path.join(REPO_ROOT, "resources", "assets", "sound")
LDP_SOUND = os.path.join(LDP_ROOT, "sound")

OUT_RAW = os.path.join(GODOT_ROOT, "assets", "battle_raw")
OUT_EFF = os.path.join(OUT_RAW, "effects")
OUT_FACES = os.path.join(OUT_RAW, "igameFace")
OUT_SOUND = os.path.join(OUT_RAW, "sound")

OUT_MA = os.path.join(GODOT_ROOT, "data", "main_action.json")
OUT_WEAPONS = os.path.join(GODOT_ROOT, "data", "weapon_skins.json")
EFF_TABLE = os.path.join(GODOT_ROOT, "data", "tables", "Effect.json")


def round4(v):
    return round(float(v), 4)


def parse_nums(s):
    return [float(x) for x in re.findall(r"-?\d+(?:\.\d+)?", str(s))]


def load_plist_frames(plist_path):
    """Parse Cocos2d plist format 0, 1, 2, or 3 into dict of frame_key -> (x,y,w,h,ox,oy,ow,oh,rot)."""
    with open(plist_path, "rb") as f:
        pl = plistlib.load(f)
    meta = pl.get("metadata", {})
    fmt = int(meta.get("format", 0))
    frames = {}
    for k, d in pl.get("frames", {}).items():
        if fmt == 0:
            x = float(d.get("x", 0))
            y = float(d.get("y", 0))
            w = float(d.get("width", 0))
            h = float(d.get("height", 0))
            ow = float(d.get("originalWidth", w))
            oh = float(d.get("originalHeight", h))
            ox = float(d.get("offsetX", 0))
            oy = float(d.get("offsetY", 0))
            rot = 1 if d.get("rotated", False) else 0
        elif fmt == 2:
            fr = parse_nums(d.get("frame", "{{0,0},{0,0}}"))
            ss = parse_nums(d.get("sourceSize", "{0,0}"))
            of = parse_nums(d.get("offset", "{0,0}"))
            x, y, w, h = fr[0], fr[1], fr[2], fr[3]
            ow, oh = (ss[0], ss[1]) if len(ss) >= 2 else (w, h)
            ox, oy = (of[0], of[1]) if len(of) >= 2 else (0.0, 0.0)
            rot = 1 if d.get("rotated", False) else 0
        elif fmt == 3:
            fr = parse_nums(d.get("textureRect", "{{0,0},{0,0}}"))
            ss = parse_nums(d.get("spriteSourceSize", "{0,0}"))
            of = parse_nums(d.get("spriteOffset", "{0,0}"))
            x, y, w, h = fr[0], fr[1], fr[2], fr[3]
            ow, oh = (ss[0], ss[1]) if len(ss) >= 2 else (w, h)
            ox, oy = (of[0], of[1]) if len(of) >= 2 else (0.0, 0.0)
            rot = 1 if d.get("textureRotated", False) else 0
        else:
            fr = parse_nums(d.get("frame", "{{0,0},{0,0}}"))
            ss = parse_nums(d.get("sourceSize", "{0,0}"))
            of = parse_nums(d.get("offset", "{0,0}"))
            if len(fr) >= 4:
                x, y, w, h = fr[0], fr[1], fr[2], fr[3]
            else:
                x = y = w = h = 0.0
            ow, oh = (ss[0], ss[1]) if len(ss) >= 2 else (w, h)
            ox, oy = (of[0], of[1]) if len(of) >= 2 else (0.0, 0.0)
            rot = 1 if d.get("rotated", False) else 0
        frames[k] = (x, y, w, h, ox, oy, ow, oh, rot)
    return frames


def pack_main_action():
    old_ma = {}
    if os.path.exists(OUT_MA):
        with open(OUT_MA, "r", encoding="utf-8") as f:
            old_ma = json.load(f)
    src = os.path.join(LDP_EXPORT, "mainAction", "mainAction.ExportJson")
    if not os.path.exists(src):
        src = os.path.join(APK_EXPORT, "mainAction", "mainAction.ExportJson")
    print(f"[main_action] Reading {src}")
    with open(src, "r", encoding="utf-8") as f:
        d = json.load(f)

    # Preserve exact existing base format so ChibiArmature stays 100% compatible with village/school/ramen
    base = {}
    old_base = old_ma.get("base", {})
    for b in d.get("armature_data", [{}])[0].get("bone_data", []):
        bn = b.get("name", "")
        if not bn:
            continue
        if bn in old_base:
            base[bn] = old_base[bn]
        else:
            base[bn] = {
                "x": round4(b.get("x", 0.0)),
                "y": round4(b.get("y", 0.0)),
                "z": int(b.get("z", 0)),
                "kX": round4(b.get("kX", 0.0)),
                "cX": round4(b.get("cX", 1.0)),
                "cY": round4(b.get("cY", 1.0)),
            }

    anims = {}
    total_events = 0
    for m in d.get("animation_data", [{}])[0].get("mov_data", []):
        mn = m.get("name", "")
        if not mn:
            continue
        bones_out = {}
        events = []
        for mb in m.get("mov_bone_data", []):
            bn = mb.get("name", "")
            frames_out = []
            for fd in mb.get("frame_data", []):
                fi = int(fd.get("fi", 0))
                ev = fd.get("evt")
                if ev:
                    events.append([fi, str(ev)])
                frames_out.append({
                    "fi": fi,
                    "x": round4(fd.get("x", 0.0)),
                    "y": round4(fd.get("y", 0.0)),
                    "r": round4(fd.get("kX", 0.0)),
                    "sx": round4(fd.get("cX", 1.0)),
                    "sy": round4(fd.get("cY", 1.0)),
                    "z": int(fd.get("z", 0)),
                    "dI": int(fd.get("dI", 0)),
                })
                if int(fd.get("twE", 0)) == -1:
                    frames_out[-1]["tw"] = 0
                al = (fd.get("color") or {}).get("a", 255)
                if al != 255:
                    frames_out[-1]["a"] = round4(al / 255.0)
            if frames_out:
                bones_out[bn] = frames_out
        events.sort(key=lambda item: item[0])
        total_events += len(events)
        anims[mn] = {
            "dr": int(m.get("dr", 1)),
            "sc": round4(m.get("sc", 0.5)),
            "lp": bool(m.get("lp", True)),
            "bones": bones_out,
            "events": events,
        }

    out_data = {"base": base, "anims": anims}
    with open(OUT_MA, "w", encoding="utf-8") as f:
        json.dump(out_data, f, separators=(",", ":"))
    sz_kb = os.path.getsize(OUT_MA) / 1024.0
    print(f"[main_action] Wrote {len(anims)} anims, {len(base)} base bones, {total_events} events ({sz_kb:.1f} KB)")


def collect_export_map():
    ex_map = {}
    for root in (APK_EXPORT, LDP_EXPORT):
        if not os.path.exists(root):
            continue
        for dp, _, fs in os.walk(root):
            for fn in fs:
                if fn.endswith(".ExportJson"):
                    nm = os.path.splitext(fn)[0]
                    ex_map[nm] = os.path.join(dp, fn)
    return ex_map


def pack_effects(only=None):
    os.makedirs(OUT_EFF, exist_ok=True)
    with open(EFF_TABLE, "r", encoding="utf-8") as f:
        eff_rows = json.load(f)
    if isinstance(eff_rows, dict):
        eff_rows = list(eff_rows.values())
    wanted = set()
    for row in eff_rows:
        if isinstance(row, dict) and row.get("exportJson"):
            wanted.add(str(row["exportJson"]))
    wanted.add("number")
    wanted.update(["yun", "juqing", "glow", "lamian", "pubu", "npc", "fazhen", "dushu", "guanghuan", "fei"])  # story and building pages
    wanted.update(["yiweishouhe", "erwei", "sanwei", "siwei", "wuwei", "liuwei", "qiwei", "bawei", "jiuwei", "shiwei"])  # tailed beasts
    if only:
        wanted = set(only)

    ex_map = collect_export_map()
    packed = 0
    missing = []
    sub_arm_count = 0
    total_png_bytes = 0
    errors = []

    for nm in sorted(wanted):
        ej_path = ex_map.get(nm)
        if not ej_path:
            missing.append(nm)
            continue
        ej_dir = os.path.dirname(ej_path)
        try:
            with open(ej_path, "r", encoding="utf-8") as f:
                ed = json.load(f)

            # Build texture_data pivot lookup (strip .png if any)
            pivots = {}
            for td in ed.get("texture_data", []):
                tn = str(td.get("name", ""))
                px = float(td.get("pX", 0.5))
                py = float(td.get("pY", 0.5))
                pivots[tn] = (px, py)
                pivots[tn + ".png"] = (px, py)
                pivots[os.path.basename(tn)] = (px, py)
                pivots[os.path.basename(tn) + ".png"] = (px, py)

            sheets = []
            frames = {}
            cfp = ed.get("config_file_path", [])
            for s_idx, pl_rel in enumerate(cfp):
                pl_path = os.path.join(ej_dir, pl_rel)
                png_rel = os.path.splitext(pl_rel)[0] + ".png"
                png_path = os.path.join(ej_dir, png_rel)
                if not os.path.exists(png_path):
                    continue
                out_png_name = f"{nm}_{s_idx}.png" if len(cfp) > 1 else f"{nm}0.png"
                dst_png = os.path.join(OUT_EFF, out_png_name)
                shutil.copy2(png_path, dst_png)
                total_png_bytes += os.path.getsize(dst_png)
                actual_idx = len(sheets)
                sheets.append(out_png_name)

                if os.path.exists(pl_path):
                    pframes = load_plist_frames(pl_path)
                    for fk, (x, y, w, h, ox, oy, ow, oh, rot) in pframes.items():
                        base_k = os.path.splitext(fk)[0]
                        px, py = pivots.get(fk, pivots.get(base_k, pivots.get(os.path.basename(fk), (0.5, 0.5))))
                        entry = [actual_idx, round4(x), round4(y), round4(w), round4(h), round4(ox), round4(oy), round4(ow), round4(oh), rot, round4(px), round4(py)]
                        frames[fk] = entry
                        frames[base_k] = entry

            arm_list = ed.get("armature_data", [])
            if not arm_list:
                continue
            arm = arm_list[0]
            bones_out = []
            for b in arm.get("bone_data", []):
                disps = []
                for dd in b.get("display_data", []):
                    dt = int(dd.get("displayType", 0))
                    if dt != 0:
                        sub_arm_count += 1
                    sk_list = dd.get("skin_data", [])
                    sk0 = sk_list[0] if sk_list else {}
                    disps.append({
                        "n": str(dd.get("name", "")),
                        "dt": dt,
                        "x": round4(sk0.get("x", 0.0)),
                        "y": round4(sk0.get("y", 0.0)),
                        "cX": round4(sk0.get("cX", 1.0)),
                        "cY": round4(sk0.get("cY", 1.0)),
                        "kX": round4(sk0.get("kX", 0.0)),
                        "kY": round4(sk0.get("kY", 0.0)),
                    })
                bones_out.append({
                    "n": str(b.get("name", "")),
                    "p": str(b.get("parent", "")),
                    "x": round4(b.get("x", 0.0)),
                    "y": round4(b.get("y", 0.0)),
                    "z": int(b.get("z", 0)),
                    "cX": round4(b.get("cX", 1.0)),
                    "cY": round4(b.get("cY", 1.0)),
                    "kX": round4(b.get("kX", 0.0)),
                    "kY": round4(b.get("kY", 0.0)),
                    "d": disps,
                })

            anims_out = {}
            anim_list = ed.get("animation_data", [])
            if anim_list:
                for m in anim_list[0].get("mov_data", []):
                    mn = m.get("name", "")
                    if not mn:
                        continue
                    mb_out = {}
                    evs = []
                    for mb in m.get("mov_bone_data", []):
                        bn = mb.get("name", "")
                        f_out = []
                        for fd in mb.get("frame_data", []):
                            fi = int(fd.get("fi", 0))
                            ev = fd.get("evt")
                            if ev:
                                evs.append([fi, str(ev)])
                            col = fd.get("color") or {}
                            f_out.append({
                                "fi": fi,
                                "dI": int(fd.get("dI", 0)),
                                "x": round4(fd.get("x", 0.0)),
                                "y": round4(fd.get("y", 0.0)),
                                "z": int(fd.get("z", 0)),
                                "cX": round4(fd.get("cX", 1.0)),
                                "cY": round4(fd.get("cY", 1.0)),
                                "kX": round4(fd.get("kX", 0.0)),
                                "kY": round4(fd.get("kY", 0.0)),
                                "a": int(col.get("a", 255)) if col else 255,
                                "r": int(col.get("r", 255)) if col else 255,
                                "g": int(col.get("g", 255)) if col else 255,
                                "b": int(col.get("b", 255)) if col else 255,
                            })
                            if int(fd.get("twE", 0)) == -1:
                                f_out[-1]["tw"] = 0
                        if f_out:
                            mb_out[bn] = f_out
                    evs.sort(key=lambda item: item[0])
                    anims_out[mn] = {
                        "dr": int(m.get("dr", 1)),
                        "sc": round4(m.get("sc", 1.0)),
                        "lp": bool(m.get("lp", False)),
                        "ev": evs,
                        "b": mb_out,
                    }

            out_obj = {
                "sheets": sheets,
                "frames": frames,
                "bones": bones_out,
                "anims": anims_out,
            }
            with open(os.path.join(OUT_EFF, f"{nm}.json"), "w", encoding="utf-8") as f:
                json.dump(out_obj, f, separators=(",", ":"))
            packed += 1
        except Exception as exc:
            errors.append((nm, str(exc)))

    print(f"[effects] Packed {packed}/{len(wanted)} effects, missing={len(missing)} {missing[:10]}, sub_arm_displays={sub_arm_count}, PNG MB={total_png_bytes/(1024*1024):.2f}, errors={len(errors)} {errors[:5]}")


def copy_overlay_dir(src_apk, src_ldp, dst, ext):
    os.makedirs(dst, exist_ok=True)
    files = {}
    for root in (src_apk, src_ldp):
        if not os.path.exists(root):
            continue
        for fn in os.listdir(root):
            if fn.lower().endswith(ext):
                files[fn] = os.path.join(root, fn)
    total = 0
    for fn, src_p in files.items():
        dst_p = os.path.join(dst, fn)
        shutil.copy2(src_p, dst_p)
        total += os.path.getsize(dst_p)
    print(f"[{os.path.basename(dst)}] Copied {len(files)} {ext} files ({total/(1024*1024):.2f} MB)")


def pack_weapons():
    ldp_dir = os.path.join(LDP_ROOT, "armatures", "resXML-iphonehd")
    apk_dir = os.path.join(REPO_ROOT, "resources", "assets", "armatures", "resXML-iphonehd")

    def resolve_file(fn):
        p = os.path.join(ldp_dir, fn)
        if os.path.exists(p):
            return p
        return os.path.join(apk_dir, fn)

    w_png = resolve_file("weapon.png")
    w_plist = resolve_file("weapon.plist")
    w_xml = resolve_file("weapon.xml")
    if not (os.path.exists(w_png) and os.path.exists(w_plist) and os.path.exists(w_xml)):
        print(f"[weapons] MISSING weapon files: {w_png}, {w_plist}, {w_xml}")
        return

    os.makedirs(OUT_RAW, exist_ok=True)
    shutil.copy2(w_png, os.path.join(OUT_RAW, "weapon.png"))

    pframes = load_plist_frames(w_plist)
    tree = ET.parse(w_xml)
    root = tree.getroot()
    pivots = {}
    for b_el in root.findall(".//b"):
        b_name = b_el.attrib.get("name", "")
        for d_el in b_el.findall("d"):
            d_name = d_el.attrib.get("name", "")
            px = float(d_el.attrib.get("pX", 0.0))
            py = float(d_el.attrib.get("pY", 0.0))
            if d_name:
                pivots[d_name] = (px, py)
                pivots[d_name + ".png"] = (px, py)
            if b_name:
                pivots[b_name] = (px, py)

    out_weapons = {}
    for fk, (x, y, w, h, ox, oy, ow, oh, rot) in pframes.items():
        short_nm = os.path.splitext(fk)[0]
        if short_nm.startswith("weapon_s-"):
            short_nm = short_nm[len("weapon_s-"):]
        px, py = pivots.get(fk, pivots.get("weapon_s-" + short_nm, pivots.get(short_nm, (ow * 0.5, oh * 0.5))))
        out_weapons[short_nm] = {
            "f": [round4(x), round4(y), round4(w), round4(h)],
            "o": [round4(ox), round4(oy)],
            "s": [round4(ow), round4(oh)],
            "r": int(rot),
            "pX": round4(px),
            "pY": round4(py),
        }

    with open(OUT_WEAPONS, "w", encoding="utf-8") as f:
        json.dump(out_weapons, f, separators=(",", ":"))
    print(f"[weapons] Wrote {len(out_weapons)} weapon skins to {OUT_WEAPONS} and copied weapon.png")


def main():
    os.makedirs(OUT_RAW, exist_ok=True)
    gdignore = os.path.join(OUT_RAW, ".gdignore")
    with open(gdignore, "w", encoding="utf-8") as f:
        f.write("")
    pack_main_action()
    pack_effects()
    pack_weapons()
    copy_overlay_dir(APK_FACES, LDP_FACES, OUT_FACES, ".png")
    copy_overlay_dir(APK_SOUND, LDP_SOUND, OUT_SOUND, ".mp3")
    print("[DONE] All battle assets packed cleanly.")


if __name__ == "__main__":
    main()
