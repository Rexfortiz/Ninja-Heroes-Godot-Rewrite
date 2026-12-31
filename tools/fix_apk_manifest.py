#!/usr/bin/env python3
"""
Fix Godot 4.8 non-Gradle Android export bug where BOTH <provider> authorities
(FileProvider and androidx.startup.InitializationProvider) are overwritten to
`<package>.fileprovider`, causing Android to reject the APK as invalid.

Also restores `res/mipmap-anydpi-v26/themed_icon.xml` from the export template
if missing, and strips old META-INF signatures so zipalign + apksigner can
cleanly re-sign with v1/v2/v3 schemes.
"""
import argparse
import struct
import zipfile

RES_XML_TYPE = 0x0003
RES_STRING_POOL_TYPE = 0x0001
RES_XML_START_ELEMENT_TYPE = 0x0102
NO_INDEX = 0xFFFFFFFF


def decode_utf16_str(data: bytes, pos: int) -> str:
    n_chars, = struct.unpack_from("<H", data, pos)
    return data[pos + 2 : pos + 2 + n_chars * 2].decode("utf-16-le", "replace")


def encode_utf16_str(s: str) -> bytes:
    enc = s.encode("utf-16-le")
    n_chars = len(enc) // 2
    return struct.pack("<H", n_chars) + enc + b"\x00\x00"


def decode_utf8_str(data: bytes, pos: int) -> str:
    u16_len = data[pos]
    pos += 1
    if u16_len & 0x80:
        pos += 1
    u8_len = data[pos]
    pos += 1
    if u8_len & 0x80:
        u8_len = ((u8_len & 0x7F) << 8) | data[pos]
        pos += 1
    return data[pos : pos + u8_len].decode("utf-8", "replace")


def parse_string_pool(data: bytes, offset: int):
    ctype, hdr_sz, chunk_sz, scount, stcount, flags, str_off, style_off = struct.unpack_from(
        "<HHIIIIII", data, offset
    )
    if ctype != RES_STRING_POOL_TYPE:
        raise ValueError(f"Expected RES_STRING_POOL_TYPE (0x0001), got {hex(ctype)}")
    if stcount != 0:
        raise ValueError(f"Unsupported string pool with styles={stcount}")
    is_utf8 = bool(flags & (1 << 8))
    if is_utf8:
        raise ValueError("Expected UTF-16LE string pool in AndroidManifest.xml")

    offsets = struct.unpack_from(f"<{scount}I", data, offset + hdr_sz)
    base = offset + str_off
    strings = [decode_utf16_str(data, base + o) for o in offsets]
    return {
        "hdr_sz": hdr_sz,
        "chunk_sz": chunk_sz,
        "flags": flags,
        "strings": strings,
        "end": offset + chunk_sz,
    }


def rebuild_string_pool(strings: list[str], flags: int) -> bytes:
    hdr_sz = 28
    scount = len(strings)
    offsets = []
    blob = bytearray()
    for s in strings:
        offsets.append(len(blob))
        blob.extend(encode_utf16_str(s))
    # Pad string data to 4-byte boundary.
    while len(blob) % 4 != 0:
        blob.append(0)
    str_off = hdr_sz + scount * 4
    chunk_sz = str_off + len(blob)
    header = struct.pack(
        "<HHIIIIII",
        RES_STRING_POOL_TYPE,
        hdr_sz,
        chunk_sz,
        scount,
        0,
        flags,
        str_off,
        0,
    )
    off_table = struct.pack(f"<{scount}I", *offsets)
    return header + off_table + bytes(blob)


def fix_axml(data: bytes) -> bytes:
    rtype, rhdr, rsize = struct.unpack_from("<HHI", data, 0)
    if rtype != RES_XML_TYPE:
        raise ValueError(f"Expected RES_XML_TYPE (0x0003), got {hex(rtype)}")

    sp = parse_string_pool(data, rhdr)
    strings = list(sp["strings"])

    pkg_name = None
    file_provider_auth_idx = None
    startup_provider_auth_idx = None

    pos = sp["end"]
    while pos + 8 <= len(data):
        ctype, chdr, csize = struct.unpack_from("<HHI", data, pos)
        if csize < 8 or pos + csize > len(data):
            break
        if ctype == RES_XML_START_ELEMENT_TYPE:
            # Ext follows ResXMLTree_node (16 bytes: line, comment)
            # ResXMLTree_attrExt: ns(I), name(I), attrStart(H), attrSize(H), attrCount(H), id(H), class(H), style(H)
            ns_i, name_i, attr_start, attr_size, attr_count = struct.unpack_from(
                "<IIHHH", data, pos + 16
            )
            tag_name = strings[name_i] if name_i < len(strings) else ""
            attrs = {}
            attr_base = pos + 16 + attr_start
            for i in range(attr_count):
                a_pos = attr_base + i * attr_size
                a_ns, a_name, a_raw, a_val_sz, a_res0, a_type, a_data = struct.unpack_from(
                    "<IIIHBBI", data, a_pos
                )
                aname = strings[a_name] if a_name < len(strings) else ""
                attrs[aname] = (a_raw, a_type, a_data)

            if tag_name == "manifest" and "package" in attrs:
                raw_i, _, data_i = attrs["package"]
                pkg_idx = raw_i if raw_i != NO_INDEX else data_i
                pkg_name = strings[pkg_idx]
            elif tag_name == "provider":
                name_info = attrs.get("name")
                auth_info = attrs.get("authorities")
                if name_info and auth_info:
                    p_idx = name_info[0] if name_info[0] != NO_INDEX else name_info[2]
                    a_idx = auth_info[0] if auth_info[0] != NO_INDEX else auth_info[2]
                    prov_name = strings[p_idx] if p_idx < len(strings) else ""
                    if prov_name == "androidx.core.content.FileProvider":
                        file_provider_auth_idx = a_idx
                    elif prov_name == "androidx.startup.InitializationProvider":
                        startup_provider_auth_idx = a_idx
        pos += csize

    if not pkg_name:
        raise ValueError("Could not find <manifest package='...'> in AndroidManifest.xml")
    if file_provider_auth_idx is None:
        raise ValueError("Could not find FileProvider authorities in AndroidManifest.xml")
    if startup_provider_auth_idx is None:
        raise ValueError("Could not find InitializationProvider authorities in AndroidManifest.xml")
    if startup_provider_auth_idx == file_provider_auth_idx:
        raise ValueError(
            "Both providers share the exact same string pool index; attribute index rewrite required"
        )

    old_fp = strings[file_provider_auth_idx]
    old_su = strings[startup_provider_auth_idx]
    new_fp = f"{pkg_name}.fileprovider"
    new_su = f"{pkg_name}.androidx-startup"

    strings[file_provider_auth_idx] = new_fp
    strings[startup_provider_auth_idx] = new_su

    print(f"Package: {pkg_name}")
    print(f"FileProvider[{file_provider_auth_idx}]: {old_fp} -> {new_fp}")
    print(f"InitializationProvider[{startup_provider_auth_idx}]: {old_su} -> {new_su}")

    new_sp = rebuild_string_pool(strings, sp["flags"])
    rest = data[sp["end"] :]
    new_total = rhdr + len(new_sp) + len(rest)
    new_root_hdr = struct.pack("<HHI", rtype, rhdr, new_total)
    return new_root_hdr + new_sp + rest


def is_sig_file(name: str) -> bool:
    u = name.upper()
    if not u.startswith("META-INF/"):
        return False
    base = u[len("META-INF/") :]
    if base == "MANIFEST.MF":
        return True
    return base.endswith((".SF", ".RSA", ".DSA", ".EC"))


def repack_apk(in_apk: str, out_apk: str, template_apk: str | None) -> None:
    themed_path = "res/mipmap-anydpi-v26/themed_icon.xml"
    with zipfile.ZipFile(in_apk, "r") as zin:
        has_themed = themed_path in zin.namelist()
        themed_item = None
        if not has_themed and template_apk:
            with zipfile.ZipFile(template_apk, "r") as ztpl:
                if themed_path in ztpl.namelist():
                    themed_item = (ztpl.getinfo(themed_path), ztpl.read(themed_path))

        written = 0
        with zipfile.ZipFile(out_apk, "w") as zout:
            for info in zin.infolist():
                if is_sig_file(info.filename):
                    continue
                raw = zin.read(info.filename)
                if info.filename == "AndroidManifest.xml":
                    raw = fix_axml(raw)
                new_info = zipfile.ZipInfo(info.filename, date_time=info.date_time)
                new_info.compress_type = info.compress_type
                new_info.external_attr = info.external_attr
                new_info.internal_attr = info.internal_attr
                new_info.create_system = info.create_system
                new_info.flag_bits = info.flag_bits & ~0x08  # clear data descriptor flag
                zout.writestr(new_info, raw)
                written += 1

            if themed_item is not None:
                tinfo, traw = themed_item
                new_info = zipfile.ZipInfo(tinfo.filename, date_time=tinfo.date_time)
                new_info.compress_type = tinfo.compress_type
                new_info.external_attr = tinfo.external_attr
                zout.writestr(new_info, traw)
                written += 1
                print(f"Restored missing resource from template: {themed_path}")

    print(f"Repacked {written} entries -> {out_apk}")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--in", dest="in_apk", required=True)
    ap.add_argument("--out", dest="out_apk", required=True)
    ap.add_argument("--template", dest="template_apk", default=None)
    args = ap.parse_args()
    repack_apk(args.in_apk, args.out_apk, args.template_apk)


if __name__ == "__main__":
    main()
