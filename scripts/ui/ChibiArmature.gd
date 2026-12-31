extends Node2D
class_name ChibiArmature
## Native Godot 4.8 DragonBones v2.2 / Cocos Studio Chibi Skeletal Armature Player
## Drives all 241 exported hero/costume/beast skins using shared mainAction keyframes!

signal animation_finished(anim_name: String)
signal frame_event(evt_name: String)

const BASE_FPS: float = 60.0

var xmlfile: String = ""
var weapon_name: String = ""
var anim_name: String = "daiji"
var looping: bool = true
var cir: int = -1 # -1 = loop forever, N > 0 = play N times
var _z := {}
var _order: Array = []
var speed: float = 1.0
var facing: int = 1 # 1 = face right, -1 = face left
var _base_scale: float = 1.0

var _bones: Dictionary = {}       # bone_name -> Node2D
var _skin_data: Dictionary = {}   # bone_name -> skin dict (local copy, never mutates GameData.skins!)
var _frame_time: float = 0.0
var _last_evt_fi: float = -1.0
var _loops_done: int = 0
var _playing: bool = false
var _auto_free: bool = false

func setup(p_xmlfile: String, p_facing: int = 1, p_scale: float = 1.0, p_anim: String = "daiji") -> void:
	xmlfile = p_xmlfile
	facing = p_facing
	_base_scale = p_scale
	_auto_free = false
	scale = Vector2(_base_scale * float(facing), _base_scale)
	_rebuild_skeleton()
	play(p_anim, true)

func setup_as_effect(p_xmlfile: String, p_anim: String, p_cir: int = 1, p_speed: float = 1.0, p_auto_free: bool = true, p_weapon: String = "") -> bool:
	xmlfile = p_xmlfile
	weapon_name = p_weapon
	facing = 1
	_base_scale = 1.0
	speed = p_speed
	_auto_free = p_auto_free
	scale = Vector2.ONE
	_rebuild_skeleton()
	if _bones.is_empty():
		return false
	var anims: Dictionary = GameData.main_action.get("anims", {})
	var use_anim: String = p_anim if (not p_anim.is_empty() and anims.has(p_anim)) else "daiji"
	if not anims.has(use_anim):
		return false
	cir = p_cir
	looping = (p_cir == -1)
	anim_name = use_anim
	_frame_time = 0.0
	_last_evt_fi = -1.0
	_loops_done = 0
	_playing = true
	_apply_frame(0.0)
	_emit_events_up_to(0.0)
	return true

func is_finite_active() -> bool:
	return _playing and not looping and cir > 0

func get_anim_duration_sec(p_anim: String, p_speed: float = 1.0) -> float:
	var anims: Dictionary = GameData.main_action.get("anims", {})
	var ad: Dictionary = anims.get(p_anim, {})
	if ad.is_empty():
		return 0.5
	var dr: float = maxf(1.0, float(ad.get("dr", 30)))
	var sc: float = maxf(0.05, float(ad.get("sc", 0.5)))
	return maxf(0.1, dr / (BASE_FPS * sc * maxf(0.1, p_speed)))

func set_facing(p_facing: int) -> void:
	facing = 1 if p_facing >= 0 else -1
	scale = Vector2(_base_scale * float(facing), _base_scale)

func _rebuild_skeleton() -> void:
	for ch in get_children():
		ch.queue_free()
	_bones.clear()
	var src_skin: Dictionary = GameData.skins.get(xmlfile, {})
	_skin_data = src_skin.duplicate()
	if _skin_data.is_empty():
		# Graceful portrait fallback if an armature atlas is missing
		var sp := Sprite2D.new()
		var t := GameData.get_head_tex(xmlfile)
		if t:
			sp.texture = t
			sp.position = Vector2(0, -64)
			add_child(sp)
			_bones["head"] = sp
		return

	var atlas_tex := GameData.load_tex("res://assets/armatures/%s.png" % xmlfile)
	if atlas_tex == null:
		return

	for b_name in _skin_data.keys():
		var sd: Dictionary = _skin_data[b_name]
		_add_bone_sprite(str(b_name), sd, atlas_tex, b_name == "head_hurt")

	# Attach authentic weapon bone from weapon.png / weapon_skins.json
	var w_tex: Texture2D = GameData.get_weapon_tex()
	if w_tex != null and not GameData.weapon_skins.is_empty():
		var w_nm: String = weapon_name if not weapon_name.is_empty() else GameData.get_role_weapon(xmlfile)
		if not GameData.weapon_skins.has(w_nm):
			w_nm = "wuqi"
		if GameData.weapon_skins.has(w_nm):
			var w_sd: Dictionary = GameData.weapon_skins[w_nm]
			_skin_data["weapon"] = w_sd
			_add_bone_sprite("weapon", w_sd, w_tex, true)

func _add_bone_sprite(b_name: String, sd: Dictionary, atlas_tex: Texture2D, start_hidden: bool) -> void:
	var f: Array = sd.get("f", [])
	if f.size() < 4:
		return
	var fw := float(f[2])
	var fh := float(f[3])
	if fw <= 0.5 or fh <= 0.5:
		return
	var rotated := int(sd.get("r", 0)) == 1
	var region := Rect2(float(f[0]), float(f[1]), fh if rotated else fw, fw if rotated else fh)

	var at := AtlasTexture.new()
	at.atlas = atlas_tex
	at.region = region

	var pivot := Node2D.new()
	pivot.name = b_name

	var sp := Sprite2D.new()
	sp.texture = at
	sp.centered = false
	var s_arr: Array = sd.get("s", [fw, fh])
	var o_arr: Array = sd.get("o", [0, 0])
	var px := float(sd.get("pX", float(s_arr[0]) * 0.5))
	var py := float(sd.get("pY", float(s_arr[1]) * 0.5))
	# Offset sprite inside bone pivot so (pX, pY) sits right at bone origin (0, 0)
	var trim_x := (float(s_arr[0]) - fw) * 0.5 + float(o_arr[0])
	var trim_y := (float(s_arr[1]) - fh) * 0.5 - float(o_arr[1])
	if rotated:
		sp.rotation_degrees = -90.0
		sp.position = Vector2(trim_x - px, trim_y + fw - py)
	else:
		sp.position = Vector2(trim_x - px, trim_y - py)

	if start_hidden:
		pivot.visible = false
	pivot.add_child(sp)
	add_child(pivot)
	_bones[b_name] = pivot

func has_anim(p_anim: String) -> bool:
	var anims: Dictionary = GameData.main_action.get("anims", {})
	return not p_anim.is_empty() and anims.has(p_anim)

func play(p_anim: String, p_loop: bool = true) -> void:
	var anims: Dictionary = GameData.main_action.get("anims", {})
	if not anims.has(p_anim):
		p_anim = "daiji"
	anim_name = p_anim
	looping = p_loop
	cir = -1 if p_loop else 1
	_frame_time = 0.0
	_last_evt_fi = -1.0
	_loops_done = 0
	_playing = true
	_apply_frame(0.0)
	_emit_events_up_to(0.0)

func _emit_events_up_to(check_fi: float) -> void:
	var anims: Dictionary = GameData.main_action.get("anims", {})
	if not anims.has(anim_name):
		return
	var evs: Array = anims[anim_name].get("events", [])
	if evs.is_empty():
		return
	for ev in evs:
		var e_fi: float = float(ev[0])
		if e_fi > _last_evt_fi and e_fi <= check_fi:
			frame_event.emit(str(ev[1]))
	_last_evt_fi = check_fi

func _process(delta: float) -> void:
	if not _playing or _bones.is_empty():
		return
	var anims: Dictionary = GameData.main_action.get("anims", {})
	if not anims.has(anim_name):
		return
	var ad: Dictionary = anims[anim_name]
	var dur: float = maxf(1.0, float(ad.get("dr", 30)))
	var sc: float = maxf(0.05, float(ad.get("sc", 0.5)))
	_frame_time += delta * BASE_FPS * sc * speed
	if _frame_time >= dur:
		_emit_events_up_to(dur)
		_loops_done += 1
		if looping or cir == -1 or _loops_done < cir:
			_frame_time = fmod(_frame_time, dur)
			_last_evt_fi = -1.0
			_emit_events_up_to(_frame_time)
		else:
			_frame_time = dur
			_playing = false
			_apply_frame(_frame_time)
			animation_finished.emit(anim_name)
			if _auto_free:
				queue_free()
			return
	else:
		_emit_events_up_to(_frame_time)
	_apply_frame(_frame_time)

## Bones are ordered among themselves only, so a figure never cuts through the UI around it.
## `z` = {bone: order}; returns the values to compare with next frame.
static func sort_bones(host: Node, bones: Dictionary, z: Dictionary, last: Array) -> Array:
	var now := z.values()
	if now == last: return last
	var ks := bones.keys(); var at := {}
	for i in range(ks.size()): at[ks[i]] = i
	ks.sort_custom(func(x, y): return at[x] < at[y] if z.get(x, 0) == z.get(y, 0) else z.get(x, 0) < z.get(y, 0))
	for i in range(ks.size()): host.move_child(bones[ks[i]] if bones[ks[i]] is Node else bones[ks[i]]["pivot"], i)
	return now

func _apply_frame(fi: float) -> void:
	var base_bones: Dictionary = GameData.main_action.get("base", {})
	var anims: Dictionary = GameData.main_action.get("anims", {})
	var ad: Dictionary = anims.get(anim_name, {})
	var mb_map: Dictionary = ad.get("bones", {})

	for b_name in _bones.keys():
		var pivot: Node2D = _bones[b_name]
		var sd: Dictionary = _skin_data.get(b_name, {})
		var bd: Dictionary = base_bones.get(b_name, {})
		var bx := float(sd.get("x", bd.get("x", 0.0)))
		var by := float(sd.get("y", -float(bd.get("y", 0.0))))
		var bz := int(bd.get("z", sd.get("z", 0)))

		var frames: Array = mb_map.get(b_name, [])
		if frames.is_empty():
			pivot.position = Vector2(bx, by)
			pivot.rotation = 0.0
			pivot.scale = Vector2.ONE
			_z[b_name] = bz
			pivot.modulate.a = 1.0
			if b_name == "head_hurt" or b_name == "weapon":
				pivot.visible = false
			elif b_name == "head":
				pivot.visible = true
			continue

		var f0: Dictionary = frames[0]
		var f1: Dictionary = f0
		var t := 0.0
		for i in range(frames.size()):
			if float(frames[i]["fi"]) <= fi:
				f0 = frames[i]
				f1 = frames[mini(i + 1, frames.size() - 1)]
			else:
				f1 = frames[i]
				break
		var fi0 := float(f0["fi"])
		var fi1 := float(f1["fi"])
		if fi1 > fi0 and int(f0.get("tw", 1)) != 0:
			t = clampf((fi - fi0) / (fi1 - fi0), 0.0, 1.0)

		var dx := lerpf(float(f0.get("x", 0.0)), float(f1.get("x", 0.0)), t)
		var dy := lerpf(float(f0.get("y", 0.0)), float(f1.get("y", 0.0)), t)
		var rot := lerpf(float(f0.get("r", 0.0)), float(f1.get("r", 0.0)), t)
		var sx := lerpf(float(f0.get("sx", 1.0)), float(f1.get("sx", 1.0)), t)
		var sy := lerpf(float(f0.get("sy", 1.0)), float(f1.get("sy", 1.0)), t)
		var d_idx := int(f0.get("dI", 0))

		pivot.position = Vector2(bx + dx, by - dy)
		pivot.rotation = rot
		pivot.scale = Vector2(sx, sy)
		_z[b_name] = bz + int(f0.get("z", 0))
		pivot.modulate.a = lerpf(float(f0.get("a", 1.0)), float(f1.get("a", 1.0)), t)
		pivot.visible = d_idx >= 0 and pivot.modulate.a > 0.0
	_order = sort_bones(self, _bones, _z, _order)
