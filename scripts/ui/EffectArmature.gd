extends Node2D
class_name EffectArmature
## Native Godot 4.8 Cocos Studio ExportJson VFX Armature Player
## Loads all 277 packed skill/status/number effects lazily from res://assets/battle_raw/effects/

signal effect_finished(eff: EffectArmature)
signal frame_event(evt_name: String)

static var _def_cache: Dictionary = {}
static var _sheet_cache: Dictionary = {}

var _z := {}
var _order: Array = []
var _nested := false # bones hanging on other bones keep z_index, the rest is sorted locally
var export_name: String = ""
var timeline: String = ""
var speed: float = 1.0
var cir: int = 1 # 1 = play once & free, -1 = loop forever, N = play N times

var _def: Dictionary = {}
var _anim: Dictionary = {}
var _sheets: Array[Texture2D] = []
var _frame_tex_cache: Dictionary = {}
var _bones: Dictionary = {}     # bone_name -> {pivot, sprite, base, displays, cur_di}
const BASE_FPS: float = 60.0

var _frame_time: float = 0.0
var _last_evt_fi: float = -1.0
var _loops_done: int = 0
var _playing: bool = false
var _auto_free: bool = true

func is_finite_active() -> bool:
	return _playing and cir > 0

func get_duration_sec(p_speed: float = 1.0) -> float:
	var dur: float = maxf(1.0, float(_anim.get("dr", 12)))
	var sc: float = maxf(0.05, float(_anim.get("sc", 0.5)))
	return maxf(0.1, dur / (BASE_FPS * sc * maxf(0.1, p_speed)))

static func _load_def(name: String) -> Dictionary:
	if _def_cache.has(name):
		return _def_cache[name]
	var p := "res://assets/battle_raw/effects/%s.json" % name
	if not FileAccess.file_exists(p):
		_def_cache[name] = {}
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(p))
	var d: Dictionary = parsed if parsed is Dictionary else {}
	_def_cache[name] = d
	return d

static func _load_sheet(sheet_file: String) -> Texture2D:
	if _sheet_cache.has(sheet_file):
		return _sheet_cache[sheet_file]
	var p := "res://assets/battle_raw/effects/%s" % sheet_file
	var tex: Texture2D = null
	if ResourceLoader.exists(p):
		tex = load(p)
	elif FileAccess.file_exists(p):
		var bytes: PackedByteArray = FileAccess.get_file_as_bytes(p)
		if not bytes.is_empty():
			var img := Image.new()
			if img.load_png_from_buffer(bytes) == OK and not img.is_empty():
				tex = ImageTexture.create_from_image(img)
	_sheet_cache[sheet_file] = tex
	return tex

func setup_effect(p_export: String, p_timeline: String = "", p_cir: int = 1, p_speed: float = 1.0, p_auto_free: bool = true) -> bool:
	export_name = p_export
	cir = p_cir
	speed = p_speed
	_auto_free = p_auto_free
	_def = _load_def(p_export)
	if _def.is_empty():
		return false

	var anims: Dictionary = _def.get("anims", {})
	if anims.is_empty():
		return false
	if not p_timeline.is_empty() and anims.has(p_timeline):
		timeline = p_timeline
	elif anims.has(p_export):
		timeline = p_export
	else:
		timeline = str(anims.keys()[0])
	_anim = anims[timeline]

	_sheets.clear()
	for s_name in _def.get("sheets", []):
		_sheets.append(_load_sheet(str(s_name)))

	_frame_tex_cache.clear()
	_bones.clear()
	for ch in get_children():
		ch.queue_free()

	var bone_list: Array = _def.get("bones", [])
	_z.clear(); _order = []
	_nested = bone_list.any(func(x): return str(x.get("p", "")) != "")
	# Pass 1: create pivots & sprites
	for bd in bone_list:
		var bn: String = str(bd.get("n", ""))
		if bn.is_empty():
			continue
		var pivot := Node2D.new()
		pivot.name = bn
		var sp := Sprite2D.new()
		sp.centered = false
		pivot.add_child(sp)
		_bones[bn] = {
			"pivot": pivot,
			"sprite": sp,
			"base": bd,
			"displays": bd.get("d", []),
			"cur_di": -999,
		}

	# Pass 2: attach to parent bone or root
	for bd in bone_list:
		var bn: String = str(bd.get("n", ""))
		if not _bones.has(bn):
			continue
		var info: Dictionary = _bones[bn]
		var pn: String = str(bd.get("p", ""))
		if not pn.is_empty() and _bones.has(pn):
			_bones[pn]["pivot"].add_child(info["pivot"])
		else:
			add_child(info["pivot"])

	_frame_time = 0.0
	_last_evt_fi = -1.0
	_loops_done = 0
	_playing = true
	_apply_frame(0.0)
	_emit_events_up_to(0.0)
	return true

## Show a hero's head on the "head" bone (hot spring guests share the `npc` figure).
func set_head(xml: String) -> void:
	var sd: Dictionary = GameData.skins.get(xml, {}).get("head", {}); var tex := GameData.load_tex("res://assets/armatures/%s.png" % xml)
	if not _bones.has("head") or sd.is_empty() or tex == null: return
	var f: Array = sd["f"]; var o: Array = sd.get("o", [0, 0]); var s: Array = sd.get("s", [f[2], f[3]]); var rot := int(sd.get("r", 0)) == 1
	var at := AtlasTexture.new(); at.atlas = tex; at.region = Rect2(f[0], f[1], f[3] if rot else f[2], f[2] if rot else f[3])
	var b: Dictionary = _bones["head"]; b["displays"] = [{"n": "hero_head"}]; b["cur_di"] = -999
	_frame_tex_cache["hero_head"] = {"tex": at, "fw": float(f[2]), "fh": float(f[3]), "ox": float(o[0]), "oy": float(o[1]), "ow": float(s[0]), "oh": float(s[1]), "rot": rot,
		"px": float(sd.get("pX", s[0] * 0.5)) / float(s[0]), "py": 1.0 - float(sd.get("pY", s[1] * 0.5)) / float(s[1])}

func _get_frame_info(frame_key: String) -> Dictionary:
	if _frame_tex_cache.has(frame_key):
		return _frame_tex_cache[frame_key]
	var frames: Dictionary = _def.get("frames", {})
	var f_arr = frames.get(frame_key, null)
	if f_arr == null and frame_key.ends_with(".png"):
		f_arr = frames.get(frame_key.get_basename(), null)
	if f_arr == null:
		f_arr = frames.get(frame_key.get_file(), null)
	if f_arr == null and frame_key.get_file().ends_with(".png"):
		f_arr = frames.get(frame_key.get_file().get_basename(), null)
	if not (f_arr is Array) or f_arr.size() < 12:
		_frame_tex_cache[frame_key] = {}
		return {}

	var s_idx: int = int(f_arr[0])
	if s_idx < 0 or s_idx >= _sheets.size() or _sheets[s_idx] == null:
		_frame_tex_cache[frame_key] = {}
		return {}

	var fx: float = float(f_arr[1])
	var fy: float = float(f_arr[2])
	var fw: float = float(f_arr[3])
	var fh: float = float(f_arr[4])
	var ox: float = float(f_arr[5])
	var oy: float = float(f_arr[6])
	var ow: float = float(f_arr[7])
	var oh: float = float(f_arr[8])
	var rot: bool = int(f_arr[9]) == 1
	var px: float = float(f_arr[10])
	var py: float = float(f_arr[11])

	var at := AtlasTexture.new()
	at.atlas = _sheets[s_idx]
	at.region = Rect2(fx, fy, fh if rot else fw, fw if rot else fh)

	var out := {
		"tex": at,
		"fw": fw,
		"fh": fh,
		"ox": ox,
		"oy": oy,
		"ow": ow,
		"oh": oh,
		"rot": rot,
		"px": px,
		"py": py,
	}
	_frame_tex_cache[frame_key] = out
	return out

func _set_bone_display(info: Dictionary, d_idx: int) -> void:
	if int(info["cur_di"]) == d_idx:
		return
	info["cur_di"] = d_idx
	var sp: Sprite2D = info["sprite"]
	var displays: Array = info["displays"]
	if d_idx < 0 or d_idx >= displays.size():
		sp.visible = false
		return
	var dd: Dictionary = displays[d_idx]
	var fkey: String = str(dd.get("n", ""))
	var fi: Dictionary = _get_frame_info(fkey)
	if fi.is_empty():
		sp.visible = false
		return
	sp.visible = true
	sp.texture = fi["tex"]
	var fw: float = float(fi["fw"])
	var fh: float = float(fi["fh"])
	var ow: float = float(fi["ow"])
	var oh: float = float(fi["oh"])
	var ox: float = float(fi["ox"])
	var oy: float = float(fi["oy"])
	var px: float = float(fi["px"]) * ow
	var py: float = (1.0 - float(fi["py"])) * oh
	var trim_x: float = (ow - fw) * 0.5 + ox
	var trim_y: float = (oh - fh) * 0.5 - oy
	var sk_x: float = float(dd.get("x", 0.0))
	var sk_y: float = float(dd.get("y", 0.0))
	var sk_sx: float = float(dd.get("cX", 1.0))
	var sk_sy: float = float(dd.get("cY", 1.0))
	var sk_r: float = float(dd.get("kX", 0.0))
	sp.scale = Vector2(sk_sx, sk_sy)
	if bool(fi["rot"]):
		sp.rotation = -PI * 0.5 + sk_r
		sp.position = Vector2(sk_x + trim_x - px, -sk_y + trim_y + fw - py)
	else:
		sp.rotation = sk_r
		sp.position = Vector2(sk_x + trim_x - px, -sk_y + trim_y - py)

func _emit_events_up_to(check_fi: float) -> void:
	var evs: Array = _anim.get("ev", [])
	for ev in evs:
		var e_fi: float = float(ev[0])
		if e_fi > _last_evt_fi and e_fi <= check_fi:
			frame_event.emit(str(ev[1]))
	_last_evt_fi = check_fi

func _process(delta: float) -> void:
	if not _playing:
		return
	var dur: float = maxf(1.0, float(_anim.get("dr", 12)))
	var sc: float = maxf(0.05, float(_anim.get("sc", 0.5)))
	_frame_time += delta * BASE_FPS * sc * speed
	if _frame_time >= dur:
		_emit_events_up_to(dur)
		_loops_done += 1
		if cir == -1 or _loops_done < cir:
			_frame_time = fmod(_frame_time, dur)
			_last_evt_fi = -1.0
			_emit_events_up_to(_frame_time)
		else:
			_frame_time = dur
			_playing = false
			_apply_frame(_frame_time)
			effect_finished.emit(self)
			if _auto_free:
				queue_free()
			return
	else:
		_emit_events_up_to(_frame_time)
	_apply_frame(_frame_time)

func _apply_frame(fi: float) -> void:
	var mb_map: Dictionary = _anim.get("b", {})
	for bn in _bones.keys():
		var info: Dictionary = _bones[bn]
		var pivot: Node2D = info["pivot"]
		var sp: Sprite2D = info["sprite"]
		var bd: Dictionary = info["base"]
		var bx: float = float(bd.get("x", 0.0))
		var by: float = -float(bd.get("y", 0.0))
		var bz: int = int(bd.get("z", 0))
		var bsx: float = float(bd.get("cX", 1.0))
		var bsy: float = float(bd.get("cY", 1.0))
		var br: float = float(bd.get("kX", 0.0))

		var frames: Array = mb_map.get(bn, [])
		if frames.is_empty():
			pivot.visible = false
			continue

		var f0: Dictionary = frames[0]
		var f1: Dictionary = f0
		var t: float = 0.0
		for i in range(frames.size()):
			if float(frames[i]["fi"]) <= fi:
				f0 = frames[i]
				f1 = frames[mini(i + 1, frames.size() - 1)]
			else:
				f1 = frames[i]
				break
		var fi0: float = float(f0["fi"])
		var fi1: float = float(f1["fi"])
		if fi1 > fi0 and int(f0.get("tw", 1)) != 0:
			t = clampf((fi - fi0) / (fi1 - fi0), 0.0, 1.0)

		var d_idx: int = int(f0.get("dI", 0))
		if d_idx < 0:
			pivot.visible = false
			continue
		var dx: float = lerpf(float(f0.get("x", 0.0)), float(f1.get("x", 0.0)), t)
		var dy: float = lerpf(float(f0.get("y", 0.0)), float(f1.get("y", 0.0)), t)
		var dr: float = lerpf(float(f0.get("kX", 0.0)), float(f1.get("kX", 0.0)), t)
		var dsx: float = lerpf(float(f0.get("cX", 1.0)), float(f1.get("cX", 1.0)), t)
		var dsy: float = lerpf(float(f0.get("cY", 1.0)), float(f1.get("cY", 1.0)), t)
		var a: float = lerpf(float(f0.get("a", 255)), float(f1.get("a", 255)), t) / 255.0
		var cr: float = lerpf(float(f0.get("r", 255)), float(f1.get("r", 255)), t) / 255.0
		var cg: float = lerpf(float(f0.get("g", 255)), float(f1.get("g", 255)), t) / 255.0
		var cb: float = lerpf(float(f0.get("b", 255)), float(f1.get("b", 255)), t) / 255.0

		pivot.visible = a > 0.001
		pivot.position = Vector2(bx + dx, by - dy)
		pivot.rotation = br + dr
		pivot.scale = Vector2(bsx * dsx, bsy * dsy)
		if _nested: pivot.z_index = bz + int(f0.get("z", 0))
		else: _z[bn] = bz + int(f0.get("z", 0))
		sp.modulate = Color(cr, cg, cb, clampf(a, 0.0, 1.0))
		_set_bone_display(info, d_idx)
	if not _nested: _order = ChibiArmature.sort_bones(self, _bones, _z, _order)

static func spawn_number_popup(parent: Node, pos: Vector2, amount: int, is_crit: bool = false, is_dodge: bool = false, p_speed: float = 1.0) -> Node2D:
	var holder := Node2D.new()
	holder.position = pos
	holder.z_index = 95
	parent.add_child(holder)

	if is_dodge:
		var de := EffectArmature.new()
		if de.setup_effect("number", "shanbi", 1, p_speed, false):
			holder.add_child(de)
			de.effect_finished.connect(func(_e):
				if is_instance_valid(holder): holder.queue_free()
			)
			return holder
		var dl := GameData.make_outline_label("DODGE!", 28, Color(1.0, 0.95, 0.35), 5)
		dl.position = Vector2(-70, -24); dl.size = Vector2(140, 40)
		dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		holder.add_child(dl)
		var tw_d := holder.create_tween()
		tw_d.tween_property(holder, "position:y", pos.y - 60.0, 0.65 / maxf(0.5, p_speed))
		tw_d.parallel().tween_property(holder, "modulate:a", 0.0, 0.65 / maxf(0.5, p_speed))
		tw_d.tween_callback(holder.queue_free)
		return holder

	var color_pfx: String = "green" if amount > 0 else "red"
	var text_s: String = ("+%d" % amount) if amount > 0 else ("-%d" % abs(amount))
	var step_x: float = 36.0 * (1.2 if is_crit else 1.0)
	var total_w: float = float(text_s.length() - 1) * step_x
	var start_x: float = -total_w * 0.5
	var any_loaded: bool = false

	for i in range(text_s.length()):
		var ch: String = text_s.substr(i, 1)
		var mov_nm: String = color_pfx + ch
		var dig := EffectArmature.new()
		if dig.setup_effect("number", mov_nm, 1, p_speed, false):
			any_loaded = true
			dig.position = Vector2(start_x + float(i) * step_x, 0.0)
			if is_crit:
				dig.scale = Vector2(1.2, 1.2)
			holder.add_child(dig)
			if i == 0:
				dig.effect_finished.connect(func(_e):
					if is_instance_valid(holder): holder.queue_free()
				)
		else:
			dig.queue_free()

	if any_loaded and is_crit:
		var bj := EffectArmature.new()
		if bj.setup_effect("number", "baoji", 1, p_speed, true):
			bj.z_index = -1
			bj.position = Vector2(0.0, -8.0)
			holder.add_child(bj)
		else:
			bj.queue_free()

	if not any_loaded:
		var col: Color = Color(0.38, 1.0, 0.42) if amount > 0 else (Color(1.0, 0.86, 0.16) if is_crit else Color(1.0, 0.32, 0.24))
		var lbl := GameData.make_outline_label(("CRIT %s" % text_s) if is_crit else text_s, 32 if is_crit else 26, col, 5)
		lbl.position = Vector2(-100, -24); lbl.size = Vector2(200, 44)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		holder.add_child(lbl)
		var tw := holder.create_tween()
		tw.tween_property(holder, "position:y", pos.y - 68.0, 0.72 / maxf(0.5, p_speed))
		tw.parallel().tween_property(holder, "modulate:a", 0.0, 0.72 / maxf(0.5, p_speed))
		tw.tween_callback(holder.queue_free)

	return holder
