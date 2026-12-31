extends Control
class_name BattleScene
## Authentic 1:1 GameLayerScene + GameUserInfor + ArmatureContainer Battle Engine
## Drives all 407 mainAction timelines, 277 real EffectArmature VFX, igameFace queues,
## authentic `number` damage digits, multi-hit frame events, blackBg dimming, camera shake & Win/Lose CCBIs.

signal battle_closed()

const HOME_X_0: float = 340.0
const HOME_X_1: float = 940.0
const STAGE_Y: float = 520.0
const FIGHTER_SCALE: float = 1.0
const BATTLE_SPEED_BASE: float = 1.2
const LOST_HP := Color8(166, 166, 166)
const ROCK_OFFSETS: Array = [
	Vector2(-8, -8), Vector2(8, 8), Vector2(-6, -6), Vector2(6, 6),
	Vector2(-4, -4), Vector2(4, 4), Vector2(-2, -2), Vector2(2, 2), Vector2.ZERO
]

var _village: Node
var _battle: Dictionary = {}
var _title: String = ""
var _bg_name: String = "shulin"
var _on_finish: Callable = Callable()
var _last_args: Dictionary = {}
var _opts: Dictionary = {}           # squad / hp0 / hp1 (CombatEngine), over(bs, win, root), retry(bool) -> bool

var _stage_shake: Control
var _black_bg: ColorRect
var _scene_fx_back: Node2D
var _scene_fx_front: Node2D
var _num_fx: Node2D
var _hud_root: Control
var _menu_root: Control

var _fighters: Array = []          # [dict0, dict1]
var _huds: Array = []              # [hud0, hud1]
var _active_idx: Array[int] = [0, 0]
var _skill_banner_box: Control
var _skill_icon_tr: TextureRect
var _skill_name_lbl: Label
var _round_lbl: Label
var _spd_btn1: TextureButton
var _spd_btn2: TextureButton

static var _saved_speed: float = -1.0
var _speed: float = 1.0
var _step: int = 0
var _in_battle: bool = false
var _finished: bool = false
var _seq_id: int = 0
var _active_effects: Array = []    # live EffectArmature / replaceRole nodes for speed sync
var _transient_finite_fx: Array = [] # finite (cir > 0) skill VFX waited on before ending turn
var _rock_idx: int = -1
var _rock_timer: float = 0.0
var _slow_timer: float = 0.0

# Current attack event delivery tracking (for frame events + safety flush)
var _cur_ev: Dictionary = {}
var _cur_sk: Dictionary = {}
var _cur_side: int = 0
var _ev_cnt: Dictionary = {}
var _hit_a_done: int = 0
var _hit_b_done: int = 0
var _hit_c_done: int = 0
var _hurt_a_list: Array = []
var _hurt_b_list: Array = []
var _hurt_b_raw: Array = []
var _last_hurt_b_idx: int = -1
var _at_enemy: Array[bool] = [false, false]
var _anim_wait_cb: Callable = Callable()
var _anim_wait_timer: float = 0.0

static func _load_saved_speed() -> float:
	if _saved_speed >= 0.5:
		return _saved_speed
	var cfg := ConfigFile.new()
	if cfg.load("user://login.cfg") == OK:
		var v: float = float(cfg.get_value("battle", "speed", 1.0))
		_saved_speed = 2.0 if v >= 1.5 else 1.0
	else:
		_saved_speed = 1.0
	return _saved_speed

static func _save_speed(sp: float) -> void:
	var val: float = 2.0 if sp >= 1.5 else 1.0
	_saved_speed = val
	var cfg := ConfigFile.new()
	cfg.load("user://login.cfg")
	cfg.set_value("battle", "speed", val)
	cfg.save("user://login.cfg")

func _eff_speed() -> float:
	return BATTLE_SPEED_BASE * _speed

func setup(village: Node, title: String, enemies: Array, rewards: Dictionary, bg_name: String, on_finish: Callable, opts: Dictionary = {}) -> void:
	_opts = opts
	_village = village
	_title = title
	_bg_name = bg_name
	_on_finish = on_finish
	_speed = _load_saved_speed()
	_last_args = {"title": title, "enemies": enemies, "rewards": rewards, "bg": bg_name}
	_battle = CombatEngine.scripted_battle(opts["script"][0], opts["script"][1], rewards) if opts.has("script") else CombatEngine.simulate_battle(enemies, rewards, opts)

	position = Vector2.ZERO
	size = Vector2(1280.0, 640.0)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP

	_build_ui()
	GameData.play_bgm("gameSound")
	if opts.has("script"): _menu_root.visible = false # no skip and speed buttons in the story fight
	_in_battle = true
	if _opts.has("intro"): # stage dialogue first, over the empty battlefield
		var parts: Array = [_hud_root, _menu_root, _fighters[0]["holder"], _fighters[1]["holder"]]
		for n in parts: n.visible = false
		_opts["intro"].call.call_deferred(func():
			for n in parts:
				if n == _menu_root and _opts.has("script"): continue
				n.visible = true
			for f in _fighters: f["arm"].play("jinchang", false)
			_start_entrance())
		return
	_start_entrance()

func get_battle_data() -> Dictionary:
	return _battle

func is_in_battle() -> bool:
	return _in_battle

func is_finished() -> bool:
	return _finished

func get_active_skill_name() -> String:
	return _skill_name_lbl.text if _skill_name_lbl else ""

func get_active_effect_count() -> int:
	var c: int = 0
	for e in _active_effects:
		if is_instance_valid(e):
			c += 1
	return c

func _build_ui() -> void:
	_stage_shake = Control.new()
	_stage_shake.position = Vector2.ZERO
	_stage_shake.size = Vector2(1280.0, 640.0)
	_stage_shake.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage_shake)

	# Solid black base + full-bleed stage background (fallback to shulin so viewport grey never shows)
	var base_blk := ColorRect.new()
	base_blk.position = Vector2(-20, -20)
	base_blk.size = Vector2(1320.0, 680.0)
	base_blk.color = Color.BLACK
	base_blk.z_index = -1
	base_blk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_shake.add_child(base_blk)

	var bg_tex: Texture2D = GameData.load_tex("res://assets/bg/gamebg/%s.png" % _bg_name)
	if bg_tex == null: bg_tex = GameData.get_bg_tex(_bg_name)
	if bg_tex == null: bg_tex = GameData.load_tex("res://assets/bg/gamebg/shulin.png")
	if bg_tex:
		var bg := TextureRect.new()
		bg.texture = bg_tex
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg.size = bg_tex.get_size() if bg_tex.get_height() == 720 else Vector2(1280.0, 640.0)
		bg.position = Vector2(640.0 - bg.size.x / 2.0, 640.0 - bg.size.y)
		bg.z_index = 0
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_stage_shake.add_child(bg)

	# Authentic blackBg dimming overlay for ultimate skills
	_black_bg = ColorRect.new()
	_black_bg.position = Vector2(-20, -20)
	_black_bg.size = Vector2(1320.0, 680.0)
	_black_bg.color = Color(0.0, 0.0, 0.0, 0.0)
	_black_bg.visible = false
	_black_bg.z_index = 2
	_black_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_shake.add_child(_black_bg)

	# Create both sides' fighter rigs
	var teams: Array = [_battle["team0"], _battle["team1"]]
	for side in range(2):
		var home_x: float = HOME_X_0 if side == 0 else HOME_X_1
		var facing: int = 1 if side == 0 else -1
		var holder := Node2D.new()
		holder.position = Vector2(home_x, STAGE_Y)
		holder.z_index = 10 if side == 1 else 20
		_stage_shake.add_child(holder)

		var back_fx := Node2D.new(); back_fx.z_index = -10; holder.add_child(back_fx)
		var arm := ChibiArmature.new()
		var first_f: Dictionary = teams[side][0]
		arm.setup(str(first_f["xmlfile"]), facing, FIGHTER_SCALE, "jinchang")
		arm.speed = _eff_speed()
		holder.add_child(arm)
		var buf_fx := Node2D.new(); buf_fx.z_index = 20; holder.add_child(buf_fx)
		var front_fx := Node2D.new(); front_fx.z_index = 30; holder.add_child(front_fx)

		var s_idx: int = side
		arm.frame_event.connect(func(ev_nm: String): _on_fighter_frame_event(s_idx, ev_nm))
		arm.animation_finished.connect(func(an: String): _on_fighter_anim_finished(s_idx, an))

		_fighters.append({
			"holder": holder,
			"arm": arm,
			"back_fx": back_fx,
			"buf_fx": buf_fx,
			"front_fx": front_fx,
			"buf_nodes": {}, # sid -> EffectArmature
			"home_x": home_x,
			"facing": facing,
			"team": teams[side],
		})

	_scene_fx_back = Node2D.new(); _scene_fx_back.z_index = 5; _stage_shake.add_child(_scene_fx_back)
	_scene_fx_front = Node2D.new(); _scene_fx_front.z_index = 55; _stage_shake.add_child(_scene_fx_front)
	_num_fx = Node2D.new(); _num_fx.z_index = 90; _stage_shake.add_child(_num_fx)

	# Top Authentic GameUserInfor HUD (z_index = 110)
	_hud_root = Control.new()
	_hud_root.position = Vector2.ZERO
	_hud_root.size = Vector2(1280.0, 640.0)
	_hud_root.z_index = 110
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud_root)

	var h0 := _build_user_infor(_battle["team0"], true)
	h0["root"].position = Vector2.ZERO
	_hud_root.add_child(h0["root"])
	var h1 := _build_user_infor(_battle["team1"], false)
	h1["root"].position = Vector2(1280.0, 0.0); h1["root"].scale.x = -1.0 # mirrored like userInfor1
	_hud_root.add_child(h1["root"])
	_huds = [h0, h1]
	for e in [[h0, 86.0, 0.0, HORIZONTAL_ALIGNMENT_LEFT], [h1, 1194.0, 1.0, HORIZONTAL_ALIGNMENT_RIGHT]]:
		var nm: Label = e[0]["name"]; nm.size = Vector2(260.0, 22.0); nm.position = Vector2(e[1] - 260.0 * e[2], 53.0); nm.horizontal_alignment = e[3]; _hud_root.add_child(nm)

	var vs_ic := TextureRect.new()
	vs_ic.texture = GameData.ui("iicon", "vs")
	vs_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vs_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	vs_ic.position = Vector2(595.0, 20.0)
	vs_ic.size = Vector2(90.0, 93.0)
	vs_ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(vs_ic)

	_round_lbl = GameData.make_outline_label(_title, 15, Color(1.0, 0.94, 0.68), 3, Color(0.08, 0.04, 0.02))
	_round_lbl.visible = false # not on the web screen
	_round_lbl.position = Vector2(480.0, 104.0)
	_round_lbl.size = Vector2(320.0, 24.0)
	_round_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_root.add_child(_round_lbl)

	# Center skill callout banner (`skill_alt`)
	_skill_banner_box = Control.new()
	_skill_banner_box.position = Vector2(390.0, 117.0)
	_skill_banner_box.size = Vector2(500.0, 48.0)
	_skill_banner_box.pivot_offset = Vector2(250.0, 24.0)
	_skill_banner_box.visible = false
	_skill_banner_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(_skill_banner_box)

	var sb_row := HBoxContainer.new()
	sb_row.alignment = BoxContainer.ALIGNMENT_CENTER
	sb_row.size = Vector2(500.0, 48.0)
	sb_row.add_theme_constant_override("separation", 10)
	sb_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skill_banner_box.add_child(sb_row)

	_skill_icon_tr = TextureRect.new()
	_skill_icon_tr.custom_minimum_size = Vector2(40.0, 40.0)
	_skill_icon_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_skill_icon_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_skill_icon_tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skill_icon_tr.visible = false # the web shows only the name
	sb_row.add_child(_skill_icon_tr)

	_skill_name_lbl = GameData.make_outline_label("", 28, Color.WHITE, 5, Color(0.08, 0.03, 0.01))
	_skill_name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sb_row.add_child(_skill_name_lbl)

	# Bottom Controls (z_index = 120) — exact GameLayerScene menu buttons!
	_menu_root = Control.new()
	_menu_root.position = Vector2.ZERO
	_menu_root.size = Vector2(1280.0, 640.0)
	_menu_root.z_index = 120
	_menu_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_menu_root)

	var cancel_btn := GameData.make_tex_btn(GameData.ui("ibutton", "quxiao"), Vector2(110.0, 50.0), func():
		_cleanup_and_close()
	)
	cancel_btn.visible = false # the web battle can only be skipped
	cancel_btn.position = Vector2(20.0, 574.0)
	cancel_btn.size = Vector2(110.0, 50.0)
	_menu_root.add_child(cancel_btn)

	_spd_btn1 = GameData.make_tex_btn(GameData.ui("ibutton", "sudu1"), Vector2(96.0, 54.0), func(): _set_speed(2.0))
	_spd_btn1.position = Vector2(596.0, 575.0)
	_spd_btn1.size = Vector2(88.0, 65.0)
	_spd_btn1.visible = (_speed < 1.5)
	_menu_root.add_child(_spd_btn1)

	_spd_btn2 = GameData.make_tex_btn(GameData.ui("ibutton", "sudu3"), Vector2(96.0, 54.0), func(): _set_speed(1.0))
	_spd_btn2.position = Vector2(596.0, 575.0)
	_spd_btn2.size = Vector2(88.0, 65.0)
	_spd_btn2.visible = (_speed >= 1.5)
	_menu_root.add_child(_spd_btn2)

	var skip_btn := GameData.make_tex_btn(GameData.ui("ibutton", "gameskip"), Vector2(114.0, 54.0), func(): skip_battle())
	skip_btn.position = Vector2(1171.0, 575.0)
	skip_btn.size = Vector2(89.0, 65.0)
	_menu_root.add_child(skip_btn)

## GameUserInfor: bar and portraits as on the left side; the right one is the same panel mirrored. The name is placed by _build_ui.
func _build_user_infor(team: Array, is_left: bool) -> Dictionary:
	var panel := Control.new(); panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var add := func(par: Control, t: Texture2D, at: Vector2, sz: Vector2) -> TextureRect:
		var r := TextureRect.new(); r.texture = t; r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; r.position = at; r.size = sz; r.mouse_filter = Control.MOUSE_FILTER_IGNORE; par.add_child(r); return r
	add.call(panel, GameData.ibg("hpshowbg"), Vector2(82, 30), Vector2(314, 22))
	var lost := ColorRect.new(); lost.color = LOST_HP; lost.position = Vector2(84, 29); lost.size = Vector2(310, 21); lost.pivot_offset = Vector2(310, 0); lost.scale.x = 0.0; lost.mouse_filter = Control.MOUSE_FILTER_IGNORE; panel.add_child(lost)
	var slots: Array = []
	for si in range(3):
		var w := Control.new(); w.size = Vector2(82, 48); w.pivot_offset = Vector2(0, 48); w.mouse_filter = Control.MOUSE_FILTER_IGNORE; panel.add_child(w)
		var bg: TextureRect = add.call(w, GameData.get_battle_face_asset("gameFaceBg") if si < team.size() else null, Vector2.ZERO, Vector2(82, 48))
		var face: TextureRect = add.call(w, GameData.get_game_face_tex(str(team[si]["xmlfile"])) if si < team.size() else GameData.get_battle_face_asset("morentouxiang"), Vector2(0, 1), Vector2(81, 47))
		var ko: TextureRect = add.call(panel, GameData.get_battle_face_asset("siwang_icon"), Vector2.ZERO, Vector2(44, 29)); ko.visible = false
		slots.append({"wrap": w, "bg": bg, "face": face, "ko": ko})
	add.call(panel, GameData.ibg("hpbg"), Vector2.ZERO, Vector2(413, 89))
	var status_row := HBoxContainer.new(); status_row.visible = false; panel.add_child(status_row) # the web shows no status chips
	var max_hp0: int = int(team[0]["max_hp"]); var nm := Label.new(); nm.text = str(team[0]["name"]); nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nm.add_theme_font_size_override("font_size", 16); nm.add_theme_color_override("font_color", Color.WHITE)
	var hud := {"root": panel, "is_left": is_left, "lost": lost, "name": nm, "status_row": status_row, "slots": slots, "team_len": team.size(), "cur_hp": float(max_hp0), "max_hp": float(maxi(1, max_hp0))}
	_refresh_queue_portraits(hud, 0)
	return hud

## setImageRefresh: the fighting ninja is the big portrait, the next ones wait above the bar, the beaten ones go last.
func _refresh_queue_portraits(hud: Dictionary, active_i: int) -> void:
	var spots := [[Vector2(10, 78), 1.0], [Vector2(90, 34), 0.55], [Vector2(125, 34), 0.55]]; var n := int(hud["team_len"])
	for i in range(3):
		var s: Dictionary = hud["slots"][i]; var k := posmod(i - active_i, n) if i < n else i; var dead := i < n and i < active_i
		s["wrap"].position = spots[k][0] - Vector2(0, 48); s["wrap"].scale = Vector2.ONE * spots[k][1]
		s["ko"].position = spots[k][0] - Vector2(0, 29); s["ko"].visible = dead; s["face"].modulate = Color8(150, 150, 150) if dead else Color.WHITE

func _set_hud_hp(side: int, hp_val: float, max_hp_val: float, instant: bool = false) -> void:
	var hud: Dictionary = _huds[side]
	var mx: float = maxf(1.0, max_hp_val)
	var cur: float = clampf(hp_val, 0.0, mx)
	hud["cur_hp"] = cur
	hud["max_hp"] = mx
	var lost: ColorRect = hud["lost"]
	if instant: lost.scale.x = 1.0 - cur / mx
	else: create_tween().tween_property(lost, "scale:x", 1.0 - cur / mx, 0.5 / maxf(0.5, _speed))

func _update_status_chips(side: int, summary: Dictionary) -> void:
	var row: HBoxContainer = _huds[side]["status_row"]
	for ch in row.get_children():
		ch.queue_free()
	var chips: Array = [
		["shield", "SHD", Color(0.42, 0.88, 1.0)],
		["reflect", "REF", Color(0.95, 0.52, 1.0)],
		["stun", "STN", Color(1.0, 0.78, 0.22)],
		["silence", "SIL", Color(0.85, 0.40, 0.95)],
		["dots", "DOT", Color(1.0, 0.36, 0.26)],
		["att_up", "ATK+", Color(1.0, 0.62, 0.24)],
		["def_up", "DEF+", Color(0.45, 0.82, 1.0)],
		["agi_up", "AGI+", Color(0.48, 1.0, 0.55)],
		["revive", "REV", Color(1.0, 0.92, 0.36)],
	]
	for item in chips:
		if bool(summary.get(str(item[0]), false)):
			var lbl := GameData.make_outline_label(str(item[1]), 11, item[2], 2, Color(0, 0, 0))
			row.add_child(lbl)

func _show_skill_banner(sid: int, txt: String, q: int) -> void:
	if sid == 2000 or txt.is_empty():
		_skill_banner_box.visible = false
		return
	var sk: Dictionary = GameData.get_skill(sid)
	var icon_tex: Texture2D = GameData.get_skill_tex(str(sk.get("icon", ""))) if not sk.is_empty() else null
	_skill_icon_tr.texture = icon_tex
	_skill_icon_tr.visible = false
	_skill_name_lbl.text = txt
	_skill_name_lbl.add_theme_color_override("font_color", Color.WHITE)
	_skill_banner_box.visible = true
	_skill_banner_box.scale = Vector2(0.75, 0.75)
	_skill_banner_box.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_property(_skill_banner_box, "scale", Vector2(1.06, 1.06), 0.14 / maxf(0.5, _speed))
	tw.tween_property(_skill_banner_box, "scale", Vector2(1.0, 1.0), 0.10 / maxf(0.5, _speed))

func _set_speed(sp: float) -> void:
	_speed = 2.0 if sp >= 1.5 else 1.0
	_save_speed(_speed)
	_spd_btn1.visible = (_speed < 1.5)
	_spd_btn2.visible = (_speed >= 1.5)
	var eff_sp: float = _eff_speed()
	for f in _fighters:
		f["arm"].speed = eff_sp
	var alive_fx: Array = []
	for e in _active_effects:
		if is_instance_valid(e):
			e.speed = eff_sp
			alive_fx.append(e)
	_active_effects = alive_fx

func _parse_ids(raw_v) -> Array:
	var out: Array = []
	if raw_v == null:
		return out
	if raw_v is int or raw_v is float:
		var iv: int = int(raw_v)
		if iv != 0:
			out.append(iv)
		return out
	var s: String = str(raw_v).strip_edges()
	if s.is_empty():
		return out
	for tok in s.split("|"):
		var t: String = tok.strip_edges()
		if t.is_valid_int():
			out.append(int(t))
		elif t.is_valid_float():
			out.append(int(round(float(t))))
		else:
			out.append(0)
	return out

func _parse_csv_ids(raw_v) -> Array:
	var out: Array = []
	if raw_v == null:
		return out
	if raw_v is int or raw_v is float:
		out.append(int(raw_v))
		return out
	var s: String = str(raw_v).strip_edges()
	if s.is_empty():
		return out
	for tok in s.split(","):
		var t: String = tok.strip_edges()
		out.append(int(round(float(t))) if t.is_valid_float() else 0)
	return out

func _parse_csv_floats(raw_v) -> Array:
	var out: Array = []
	var s: String = str(raw_v).strip_edges()
	if s.is_empty():
		return out
	for tok in s.split(","):
		var t: String = tok.strip_edges()
		out.append(float(t) if t.is_valid_float() else 0.0)
	return out

func _parse_id_slots(raw_v) -> Array:
	var out: Array = []
	if raw_v == null:
		return out
	if raw_v is int or raw_v is float:
		out.append([int(raw_v)])
		return out
	var s: String = str(raw_v).strip_edges()
	if s.is_empty():
		return out
	for tok in s.split("|"):
		var slot: Array = []
		var sub: String = tok.strip_edges()
		if not sub.is_empty():
			for part in sub.split(","):
				var pt: String = part.strip_edges()
				slot.append(int(round(float(pt))) if pt.is_valid_float() else 0)
		out.append(slot)
	return out

func _parse_float_slots(raw_v) -> Array:
	var out: Array = []
	var s: String = str(raw_v).strip_edges()
	if s.is_empty():
		return out
	for tok in s.split("|"):
		var slot: Array = []
		var sub: String = tok.strip_edges()
		if not sub.is_empty():
			for part in sub.split(","):
				var pt: String = part.strip_edges()
				slot.append(float(pt) if pt.is_valid_float() else 0.0)
		out.append(slot)
	return out

func _parse_strs(raw_v) -> Array:
	var out: Array = []
	var s: String = str(raw_v).strip_edges()
	if s.is_empty():
		return out
	for tok in s.split("|"):
		out.append(tok.strip_edges())
	return out

func _parse_floats(raw_v) -> Array:
	var out: Array = []
	var s: String = str(raw_v).strip_edges()
	if s.is_empty():
		return out
	for tok in s.split("|"):
		var t: String = tok.strip_edges()
		out.append(float(t) if t.is_valid_float() else 0.0)
	return out

func _on_effect_frame_event(ev_nm: String) -> void:
	if not _in_battle:
		return
	if ev_nm.begins_with("soundWav_") or ev_nm.begins_with("soundMp3_"):
		GameData.play_combat_sfx(ev_nm)
	elif ev_nm == "rock":
		_trigger_rock()
	elif ev_nm.begins_with("sceneBlack_"):
		_set_black(float(ev_nm.substr(11)))
	elif ev_nm.begins_with("black_"):
		_set_black(float(ev_nm.substr(6)))
	elif ev_nm.begins_with("sceneBlank_"):
		_set_black(float(ev_nm.substr(11)))
	elif ev_nm == "sceneBlack":
		_set_black(180.0)
	elif ev_nm == "sceneBlackClose":
		_set_black(0.0)

func _spawn_effect_on(parent: Node2D, eid: int, offset_x: float, offset_y: float, facing: int = 1, cir_override: int = 0, caster_xml: String = "", track_transient: bool = true) -> Node2D:
	if eid <= 0:
		return null
	var ed: Dictionary = GameData.get_effect(eid)
	if ed.is_empty():
		return null
	var ex_nm: String = str(ed.get("exportJson", "")).strip_edges()
	if ex_nm.is_empty():
		return null
	var tl: String = str(ed.get("timeline", ""))
	var cir_v: int = cir_override if cir_override != 0 else int(ed.get("cir", 1))
	var eff_sp: float = _eff_speed()
	var z_ord: int = int(ed.get("stages", 0))

	# Handle Cocos2d-x replaceRole effects (190 rows using mainAction + hero/clone skin)
	var rr_v = ed.get("replaceRole", null)
	var rr_id: int = 0
	if rr_v is int or rr_v is float:
		rr_id = int(rr_v)
	else:
		var rr_str: String = str(rr_v).strip_edges() if rr_v != null else ""
		if not rr_str.is_empty() and rr_str.is_valid_float():
			rr_id = int(round(float(rr_str)))
	if ex_nm == "mainAction" and rr_id != 0:
		var rep_xml: String = caster_xml
		if rr_id != -1:
			var r_row: Dictionary = GameData.get_role(rr_id)
			var rx: String = str(r_row.get("xmlfile", ""))
			if not rx.is_empty():
				rep_xml = rx
		if rep_xml.is_empty():
			return null
		var ch := ChibiArmature.new()
		if not ch.setup_as_effect(rep_xml, tl, cir_v, eff_sp, cir_v > 0):
			ch.queue_free()
			return null
		ch.position = Vector2(offset_x * float(facing), -offset_y)
		if int(ed.get("noScaleX", 1)) == 1:
			ch.scale.x = float(facing)
		ch.z_index = z_ord
		ch.frame_event.connect(_on_effect_frame_event)
		parent.add_child(ch)
		_active_effects.append(ch)
		if track_transient and cir_v > 0:
			_transient_finite_fx.append(ch)
		return ch

	var eff := EffectArmature.new()
	if not eff.setup_effect(ex_nm, tl, cir_v, eff_sp, cir_v > 0):
		eff.queue_free()
		return null
	eff.position = Vector2(offset_x * float(facing), -offset_y)
	if int(ed.get("noScaleX", 1)) == 1:
		eff.scale.x = float(facing)
	eff.z_index = z_ord
	eff.frame_event.connect(_on_effect_frame_event)
	parent.add_child(eff)
	_active_effects.append(eff)
	if track_transient and cir_v > 0:
		_transient_finite_fx.append(eff)
	return eff

func _spawn_buf_effect(side: int, sid: int, raw_ids, raw_xs = "", raw_ys = "") -> void:
	if sid <= 0:
		return
	var ids: Array = _parse_csv_ids(raw_ids)
	if ids.is_empty() or int(ids[0]) <= 0:
		return
	var xs: Array = _parse_csv_floats(raw_xs)
	var ys: Array = _parse_csv_floats(raw_ys)
	var enter_id: int = int(ids[0])
	var loop_id: int = int(ids[1]) if (ids.size() > 1 and int(ids[1]) > 0) else enter_id
	var ox: float = float(xs[0]) if not xs.is_empty() else 0.0
	var oy: float = float(ys[0]) if not ys.is_empty() else 20.0
	var f: Dictionary = _fighters[side]
	var bmap: Dictionary = f["buf_nodes"]
	if bmap.has(sid) and is_instance_valid(bmap[sid]):
		bmap[sid].queue_free()
		bmap.erase(sid)
	var caster_xml: String = str(f["arm"].xmlfile)
	var ed_enter: Dictionary = GameData.get_effect(enter_id)
	var parent_layer: Node2D = f["back_fx"] if int(ed_enter.get("stages", 15)) < 10 else f["buf_fx"]
	if enter_id != loop_id:
		var enter_node: Node2D = _spawn_effect_on(parent_layer, enter_id, ox, oy, int(f["facing"]), 1, caster_xml, false)
		if enter_node != null:
			bmap[sid] = enter_node
			var seq_keep: int = _seq_id
			var on_enter_done := func(_n):
				if not _in_battle or seq_keep != _seq_id or not is_instance_valid(f["buf_fx"]):
					return
				if float(_huds[side]["cur_hp"]) <= 0.0:
					return
				if bmap.get(sid, null) != enter_node:
					return
				var ed_loop: Dictionary = GameData.get_effect(loop_id)
				var loop_layer: Node2D = f["back_fx"] if int(ed_loop.get("stages", 15)) < 10 else f["buf_fx"]
				var lx: float = float(xs[1]) if xs.size() > 1 else ox
				var ly: float = float(ys[1]) if ys.size() > 1 else oy
				var loop_node: Node2D = _spawn_effect_on(loop_layer, loop_id, lx, ly, int(f["facing"]), -1, caster_xml, false)
				if loop_node != null:
					bmap[sid] = loop_node
			if enter_node is EffectArmature:
				(enter_node as EffectArmature).effect_finished.connect(on_enter_done)
			elif enter_node is ChibiArmature:
				(enter_node as ChibiArmature).animation_finished.connect(on_enter_done)
	else:
		var eff: Node2D = _spawn_effect_on(parent_layer, loop_id, ox, oy, int(f["facing"]), -1, caster_xml, false)
		if eff != null:
			bmap[sid] = eff

func _clear_transient_fx() -> void:
	_black_bg.visible = false
	_black_bg.color.a = 0.0
	for ch in _scene_fx_back.get_children():
		ch.queue_free()
	for ch in _scene_fx_front.get_children():
		ch.queue_free()
	for f in _fighters:
		var bnodes: Dictionary = f["buf_nodes"]
		for ch in f["back_fx"].get_children():
			var is_buf: bool = false
			for bn in bnodes.values():
				if bn == ch:
					is_buf = true
					break
			if not is_buf:
				ch.queue_free()
		for ch in f["front_fx"].get_children():
			ch.queue_free()
	_transient_finite_fx.clear()
	var kept: Array = []
	for e in _active_effects:
		if is_instance_valid(e):
			kept.append(e)
	_active_effects = kept

func _wait_finite_effects(seq: int, max_wait_sec: float) -> void:
	var elapsed: float = 0.0
	while elapsed < max_wait_sec and _in_battle and seq == _seq_id:
		var any_alive: bool = false
		var kept: Array = []
		for fx in _transient_finite_fx:
			if is_instance_valid(fx) and fx.has_method("is_finite_active") and bool(fx.call("is_finite_active")):
				any_alive = true
				kept.append(fx)
		_transient_finite_fx = kept
		if not any_alive:
			return
		await get_tree().process_frame
		elapsed += get_process_delta_time()

func _clear_buf_fx(side: int) -> void:
	var f: Dictionary = _fighters[side]
	var bnodes: Dictionary = f["buf_nodes"]
	for bn in bnodes.values():
		if is_instance_valid(bn):
			bn.queue_free()
	for ch in f["buf_fx"].get_children():
		ch.queue_free()
	f["buf_nodes"].clear()

func _trigger_rock() -> void:
	_rock_idx = 0
	_rock_timer = 0.0

func _set_black(alpha_255: float) -> void:
	var a: float = clampf(alpha_255 / 255.0, 0.0, 0.78)
	_black_bg.visible = a > 0.01
	_black_bg.color = Color(0.0, 0.0, 0.0, a)

func _start_entrance() -> void:
	var seq: int = _seq_id
	await get_tree().create_timer(0.65 / maxf(0.5, _speed)).timeout
	if not _in_battle or seq != _seq_id:
		return
	for f in _fighters:
		f["arm"].play("daiji", true)
	_next_event()

func _wait_anim_or_timeout(arm: ChibiArmature, expected_anim: String, max_sec: float) -> void:
	var done := [false]
	var cb := func(an: String):
		if an == expected_anim or an == "daiji":
			done[0] = true
	var conn_cb: Callable = cb
	arm.animation_finished.connect(conn_cb)
	var elapsed: float = 0.0
	var seq: int = _seq_id
	while not done[0] and elapsed < max_sec and _in_battle and seq == _seq_id:
		await get_tree().process_frame
		elapsed += get_process_delta_time()
	if is_instance_valid(arm) and arm.animation_finished.is_connected(conn_cb):
		arm.animation_finished.disconnect(conn_cb)

func _next_event() -> void:
	if not _in_battle or _finished:
		return
	var log: Array = _battle["log"]
	if _step >= log.size():
		if not bool(_opts.get("preview", false)) or log.is_empty(): _finish_battle(); return
		_step = 0 # the costume preview plays on until "skip"
	var ev: Dictionary = log[_step]
	_step += 1
	var turn_n: int = int(ev.get("turn_num", 0))
	if turn_n > 0:
		_round_lbl.text = "%s  •  Round %d" % [_title, turn_n]

	var kind: String = str(ev.get("kind", "attack"))
	var side: int = int(ev.get("side", 0))
	if ev.has("buffs_a"):
		_update_status_chips(side, ev["buffs_a"])
	if ev.has("buffs_b"):
		_update_status_chips(1 - side, ev["buffs_b"])

	match kind:
		"talk":
			var said := [false]
			_village.pages.go("dialogue", {"id": ev["tid"], "done": func(): said[0] = true})
			while not said[0] and _in_battle: await get_tree().process_frame
		"swap":
			await _next_fighter(side)
		"passive":
			await _play_passive(ev)
		"stun":
			await _play_stun(ev)
		"revive":
			await _play_revive(ev)
		"dot", "hot":
			await _play_dot_hot(ev)
		_:
			await _play_attack(ev)

	if _in_battle and not _finished:
		_next_event()

func _play_passive(ev: Dictionary) -> void:
	var seq: int = _seq_id
	var side: int = int(ev["side"])
	var sid: int = int(ev.get("sid", 0))
	var f: Dictionary = _fighters[side]
	_show_skill_banner(sid, str(ev.get("skill_name", "")), int(ev.get("skill_quality", 4)))
	var sk: Dictionary = GameData.get_skill(sid)
	var b_raw: String = str(sk.get("bufA", ""))
	if not b_raw.strip_edges().is_empty():
		_spawn_buf_effect(side, sid, b_raw, sk.get("bufA_X", ""), sk.get("bufA_Y", ""))
	var eff_slots: Array = _parse_id_slots(sk.get("effectAReady", sk.get("effectAHit", "")))
	if not eff_slots.is_empty():
		var slot0: Array = eff_slots[0]
		for e_id in slot0:
			if int(e_id) > 0:
				var ed: Dictionary = GameData.get_effect(int(e_id))
				var tlayer: Node2D = f["back_fx"] if int(ed.get("stages", 15)) < 10 else f["front_fx"]
				_spawn_effect_on(tlayer, int(e_id), 0.0, 20.0, int(f["facing"]), 0, str(f["arm"].xmlfile), false)
	f["arm"].play("shifaAReady", false)
	await get_tree().create_timer(0.55 / maxf(0.5, _speed)).timeout
	if not _in_battle or seq != _seq_id:
		return
	f["arm"].play("daiji", true)
	_skill_banner_box.visible = false

func _play_stun(ev: Dictionary) -> void:
	var seq: int = _seq_id
	var side: int = int(ev["side"])
	var f: Dictionary = _fighters[side]
	_show_skill_banner(1, "Stunned!", 5)
	EffectArmature.spawn_number_popup(_num_fx, f["holder"].position + Vector2(0, -165), 0, false, false, _eff_speed())
	await get_tree().create_timer(0.45 / maxf(0.5, _speed)).timeout
	if not _in_battle or seq != _seq_id:
		return
	_skill_banner_box.visible = false

func _play_revive(ev: Dictionary) -> void:
	var seq: int = _seq_id
	var side: int = int(ev["side"])
	var f: Dictionary = _fighters[side]
	_show_skill_banner(int(ev.get("sid", 0)), str(ev.get("skill_name", "REVIVE!")), 7)
	f["arm"].play("fuhuo", false)
	_set_hud_hp(side, float(ev.get("a_hp", 1)), float(ev.get("a_max", 1)))
	EffectArmature.spawn_number_popup(_num_fx, f["holder"].position + Vector2(0, -175), int(ev.get("heal", 0)), false, false, _eff_speed())
	await get_tree().create_timer(0.75 / maxf(0.5, _speed)).timeout
	if not _in_battle or seq != _seq_id:
		return
	f["arm"].play("daiji", true)
	_skill_banner_box.visible = false

func _play_dot_hot(ev: Dictionary) -> void:
	var seq: int = _seq_id
	var side: int = int(ev["side"]) # dealer side
	var def_side: int = 1 - side
	var df: Dictionary = _fighters[def_side]
	var dmg: int = int(ev.get("dmg", 0))
	var heal_amt: int = int(ev.get("heal", 0))
	if dmg > 0:
		_set_hud_hp(def_side, float(ev.get("d_hp", 0)), float(ev.get("d_max", 1)))
		EffectArmature.spawn_number_popup(_num_fx, df["holder"].position + Vector2(0, -165), -dmg, false, false, _eff_speed())
		df["arm"].play("beiji", false)
	elif heal_amt > 0:
		_set_hud_hp(def_side, float(ev.get("d_hp", 1)), float(ev.get("d_max", 1)))
		EffectArmature.spawn_number_popup(_num_fx, df["holder"].position + Vector2(0, -165), heal_amt, false, false, _eff_speed())
	await get_tree().create_timer(0.45 / maxf(0.5, _speed)).timeout
	if not _in_battle or seq != _seq_id:
		return
	if bool(ev.get("ko", false)):
		await _handle_ko(def_side)
	else:
		df["arm"].play("daiji", true)

func _return_fighter_home(side: int, seq: int) -> void:
	if not _at_enemy[side]:
		return
	_at_enemy[side] = false
	var f: Dictionary = _fighters[side]
	f["arm"].set_facing(-int(f["facing"]))
	f["arm"].play("paobu", true)
	var tw_back := create_tween()
	tw_back.tween_property(f["holder"], "position:x", float(f["home_x"]), 0.28 / maxf(0.5, _speed))
	await tw_back.finished
	if not _in_battle or seq != _seq_id:
		return
	f["arm"].set_facing(int(f["facing"]))
	f["arm"].play("daiji", true)

func _play_attack(ev: Dictionary) -> void:
	var seq: int = _seq_id
	var side: int = int(ev["side"])
	var def_side: int = 1 - side
	var af: Dictionary = _fighters[side]
	var df: Dictionary = _fighters[def_side]
	var sid: int = int(ev.get("sid", 2000))
	var sk: Dictionary = GameData.get_skill(sid)

	# Promote active attacker above defender (authentic roleZ vs 2*roleZ!)
	af["holder"].z_index = 45
	df["holder"].z_index = 10

	_cur_ev = ev
	_cur_sk = sk
	_cur_side = side
	_ev_cnt = {
		"effectAReady": 0, "effectARun": 0, "effectAHit": 0, "effectHitA": 0,
		"effectB": 0, "sceneEffect": 0, "sceneEffect2": 0, "hpHurtA": 0, "hpHurtB": 0,
		"bufA": 0, "bufB": 0
	}
	_hit_a_done = 0
	_hit_b_done = 0
	_hit_c_done = 0
	_hurt_a_list = _parse_floats(sk.get("hpHurtA", ""))
	_hurt_b_list = _parse_floats(sk.get("hpHurtB", ""))
	_hurt_b_raw = _parse_strs(sk.get("hpHurtB", ""))
	_last_hurt_b_idx = -1
	for hi in range(_hurt_b_raw.size()):
		if not str(_hurt_b_raw[hi]).is_empty():
			_last_hurt_b_idx = hi

	_show_skill_banner(sid, str(ev.get("skill_name", "")), int(ev.get("skill_quality", 1)))

	# Phase 1: timelineAReady
	var ready_tls: Array = _parse_strs(sk.get("timelineAReady", ""))
	for rtl in ready_tls:
		if not _in_battle or seq != _seq_id:
			return
		var use_r: String = rtl if af["arm"].has_anim(rtl) else "shifaAReady"
		af["arm"].play(use_r, false)
		var r_timeout: float = af["arm"].get_anim_duration_sec(use_r, _eff_speed()) + 1.5
		await _wait_anim_or_timeout(af["arm"], use_r, r_timeout)

	# Phase 2: timelineARun (dash toward defender)
	var run_tl: String = str(sk.get("timelineARun", "")).strip_edges()
	if run_tl.is_empty() and (sid == 2001 or str(ev.get("kind", "")) == "counter") and not _at_enemy[def_side]:
		run_tl = "paobu"
	if not run_tl.is_empty() and not _at_enemy[side] and not _at_enemy[def_side]:
		_at_enemy[side] = true
		var dist: float = float(sk.get("distance", 110.0))
		if dist <= 0.0:
			dist = 110.0
		var target_x: float = (float(df["home_x"]) - dist) if side == 0 else (float(df["home_x"]) + dist)
		target_x = clampf(target_x, 60.0, 1220.0)
		var use_run: String = run_tl if af["arm"].has_anim(run_tl) else "paobu"
		af["arm"].play(use_run, true)
		var run_effs: Array = _parse_ids(sk.get("effectARun", ""))
		if not run_effs.is_empty() and int(run_effs[0]) > 0:
			var ed_run: Dictionary = GameData.get_effect(int(run_effs[0]))
			var r_layer: Node2D = af["back_fx"] if int(ed_run.get("stages", 15)) < 10 else af["front_fx"]
			var rxs: Array = _parse_floats(sk.get("effectARun_X", ""))
			var rys: Array = _parse_floats(sk.get("effectARun_Y", ""))
			var rox: float = float(rxs[0]) if not rxs.is_empty() else 0.0
			var roy: float = float(rys[0]) if not rys.is_empty() else 0.0
			_spawn_effect_on(r_layer, int(run_effs[0]), rox, roy, int(af["facing"]), 0, str(af["arm"].xmlfile))
		var tw_go := create_tween()
		tw_go.tween_property(af["holder"], "position:x", target_x, 0.34 / maxf(0.5, _speed))
		await tw_go.finished
		if not _in_battle or seq != _seq_id:
			return

	# Phase 3: timelineAHit
	var hit_tls: Array = _parse_strs(sk.get("timelineAHit", ""))
	if hit_tls.is_empty():
		hit_tls = ["quanji"]
	for htl in hit_tls:
		if not _in_battle or seq != _seq_id:
			return
		var use_h: String = htl
		if not af["arm"].has_anim(use_h):
			use_h = "shifaAHit" if (not _parse_ids(sk.get("sceneEffect", "")).is_empty() or not _parse_ids(sk.get("effectB", "")).is_empty()) else "quanji"
		af["arm"].play(use_h, false)
		var h_timeout: float = af["arm"].get_anim_duration_sec(use_h, _eff_speed()) + 1.5
		await _wait_anim_or_timeout(af["arm"], use_h, h_timeout)

	if not _in_battle or seq != _seq_id:
		return

	# Wait for finite skill VFX (getOverEffect parity) before clearing transient FX!
	await _wait_finite_effects(seq, 4.5 / maxf(0.5, _speed))
	if not _in_battle or seq != _seq_id:
		return

	# Safety flush: guarantee ALL damage/heal/reflect is always delivered even if frame events omitted!
	_flush_remaining_impacts()
	_clear_transient_fx()
	_skill_banner_box.visible = false

	# Phase 4: Return to home X (hold position if next event is a COUNTER on the spot!)
	var def_ko: bool = bool(ev.get("ko", false))
	var atk_ko: bool = int(ev.get("a_hp", 1)) <= 0
	var log_arr: Array = _battle.get("log", [])
	var next_is_counter: bool = (_step < log_arr.size() and str(log_arr[_step].get("kind", "")) == "counter" and not def_ko and not atk_ko)
	if _at_enemy[side] and not next_is_counter and not atk_ko:
		await _return_fighter_home(side, seq)
	elif _at_enemy[def_side] and not next_is_counter and not def_ko:
		await _return_fighter_home(def_side, seq)
	if not _in_battle or seq != _seq_id:
		return

	if not atk_ko:
		af["arm"].play("daiji", true)
	_cur_ev = {}

	# Phase 5: Handle KOs & substitutions cleanly
	if def_ko:
		await _handle_ko(def_side)
	else:
		df["arm"].play("daiji", true)
	if atk_ko and _in_battle and seq == _seq_id:
		await _handle_ko(side)

func _on_fighter_frame_event(side: int, evt_name: String) -> void:
	if not _in_battle or _cur_ev.is_empty() or side != _cur_side:
		return
	var caster_xml: String = str(_fighters[side]["arm"].xmlfile)
	if evt_name.begins_with("soundWav_") or evt_name.begins_with("soundMp3_"):
		GameData.play_combat_sfx(evt_name)
	elif evt_name.begins_with("sceneBlack_"):
		_set_black(float(evt_name.substr(11)))
	elif evt_name.begins_with("black_"):
		_set_black(float(evt_name.substr(6)))
	elif evt_name.begins_with("sceneBlank_"):
		_set_black(float(evt_name.substr(11)))
	elif evt_name == "sceneBlack":
		_set_black(180.0)
	elif evt_name == "sceneBlackClose":
		_set_black(0.0)
	elif evt_name == "default":
		if float(_huds[side]["cur_hp"]) > 0.0:
			_fighters[side]["arm"].play("daiji", true)
	elif evt_name == "rock":
		_trigger_rock()
	elif evt_name == "sceneEffect" or evt_name == "sceneEffect2":
		var key: String = "sceneEffect"
		var idx: int = int(_ev_cnt.get(key, 0))
		_ev_cnt[key] = idx + 1
		var ids: Array = _parse_ids(_cur_sk.get(key, ""))
		if idx < ids.size() and int(ids[idx]) > 0:
			var eid: int = int(ids[idx])
			var ed: Dictionary = GameData.get_effect(eid)
			var xs: Array = _parse_floats(_cur_sk.get(key + "_X", ""))
			var ys: Array = _parse_floats(_cur_sk.get(key + "_Y", ""))
			var ox: float = float(xs[idx]) if idx < xs.size() else 0.0
			var oy: float = float(ys[idx]) if idx < ys.size() else 0.0
			var use_flip: bool = (side != 0 and int(ed.get("noScaleX", 1)) == 1)
			var f_dir: int = -1 if use_flip else 1
			var s_layer: Node2D = _scene_fx_back if int(ed.get("stages", 15)) < 10 else _scene_fx_front
			var eff: Node2D = _spawn_effect_on(s_layer, eid, 0.0, 0.0, f_dir, 0, caster_xml)
			if eff != null:
				eff.position = Vector2(640.0 + ox * float(f_dir), STAGE_Y - oy)
	elif evt_name == "effectAReady" or evt_name == "effectAHit" or evt_name == "effectHitA":
		var key: String = "effectAHit" if evt_name == "effectHitA" else evt_name
		var idx: int = int(_ev_cnt.get(key, 0))
		_ev_cnt[key] = idx + 1
		var id_slots: Array = _parse_id_slots(_cur_sk.get(key, ""))
		if idx < id_slots.size():
			var slot_ids: Array = id_slots[idx]
			var x_slots: Array = _parse_float_slots(_cur_sk.get(key + "_X", ""))
			var y_slots: Array = _parse_float_slots(_cur_sk.get(key + "_Y", ""))
			var sx_arr: Array = x_slots[idx] if idx < x_slots.size() else []
			var sy_arr: Array = y_slots[idx] if idx < y_slots.size() else []
			for k in range(slot_ids.size()):
				var eid: int = int(slot_ids[k])
				if eid <= 0:
					continue
				var ox: float = float(sx_arr[k]) if k < sx_arr.size() else 0.0
				var oy: float = float(sy_arr[k]) if k < sy_arr.size() else 0.0
				var ed: Dictionary = GameData.get_effect(eid)
				var target_layer: Node2D = _fighters[side]["back_fx"] if int(ed.get("stages", 15)) < 10 else _fighters[side]["front_fx"]
				_spawn_effect_on(target_layer, eid, ox, oy, int(_fighters[side]["facing"]), 0, caster_xml)
	elif evt_name == "effectARun":
		var idx: int = int(_ev_cnt.get("effectARun", 0))
		_ev_cnt["effectARun"] = idx + 1
		var ids: Array = _parse_ids(_cur_sk.get("effectARun", ""))
		if idx < ids.size() and int(ids[idx]) > 0:
			var eid: int = int(ids[idx])
			var xs: Array = _parse_floats(_cur_sk.get("effectARun_X", ""))
			var ys: Array = _parse_floats(_cur_sk.get("effectARun_Y", ""))
			var ox: float = float(xs[idx]) if idx < xs.size() else 0.0
			var oy: float = float(ys[idx]) if idx < ys.size() else 0.0
			var ed: Dictionary = GameData.get_effect(eid)
			var target_layer: Node2D = _fighters[side]["back_fx"] if int(ed.get("stages", 15)) < 10 else _fighters[side]["front_fx"]
			_spawn_effect_on(target_layer, eid, ox, oy, int(_fighters[side]["facing"]), 0, caster_xml)
	elif evt_name == "effectB":
		var idx: int = int(_ev_cnt.get("effectB", 0))
		_ev_cnt["effectB"] = idx + 1
		var id_slots: Array = _parse_id_slots(_cur_sk.get("effectB", ""))
		if idx < id_slots.size():
			var slot_ids: Array = id_slots[idx]
			var x_slots: Array = _parse_float_slots(_cur_sk.get("effectB_X", ""))
			var y_slots: Array = _parse_float_slots(_cur_sk.get("effectB_Y", ""))
			var sx_arr: Array = x_slots[idx] if idx < x_slots.size() else []
			var sy_arr: Array = y_slots[idx] if idx < y_slots.size() else []
			var def_side: int = 1 - side
			for k in range(slot_ids.size()):
				var eid: int = int(slot_ids[k])
				if eid <= 0:
					continue
				var ox: float = float(sx_arr[k]) if k < sx_arr.size() else 0.0
				var oy: float = float(sy_arr[k]) if k < sy_arr.size() else 0.0
				var ed: Dictionary = GameData.get_effect(eid)
				var target_layer: Node2D = _fighters[def_side]["back_fx"] if int(ed.get("stages", 15)) < 10 else _fighters[def_side]["front_fx"]
				_spawn_effect_on(target_layer, eid, ox, oy, int(_fighters[def_side]["facing"]), 0, caster_xml)
	elif evt_name == "bufA":
		if int(_ev_cnt.get("bufA", 0)) == 0:
			_ev_cnt["bufA"] = 1
			var b_raw: String = str(_cur_sk.get("bufA", ""))
			if not b_raw.strip_edges().is_empty():
				_spawn_buf_effect(side, int(_cur_ev.get("sid", 0)), b_raw, _cur_sk.get("bufA_X", ""), _cur_sk.get("bufA_Y", ""))
	elif evt_name == "bufB":
		if not bool(_cur_ev.get("dodge", false)) and int(_ev_cnt.get("bufB", 0)) == 0:
			_ev_cnt["bufB"] = 1
			var b_raw: String = str(_cur_sk.get("bufB", ""))
			if not b_raw.strip_edges().is_empty():
				_spawn_buf_effect(1 - side, int(_cur_ev.get("sid", 0)), b_raw, _cur_sk.get("bufB_X", ""), _cur_sk.get("bufB_Y", ""))
	elif evt_name == "hpHurtA":
		_deliver_hp_hurt_a()
	elif evt_name == "hpHurtB":
		_deliver_hp_hurt_b()

func _deliver_hp_hurt_a() -> void:
	var idx: int = int(_ev_cnt.get("hpHurtA", 0))
	_ev_cnt["hpHurtA"] = idx + 1
	var total_heal: int = int(_cur_ev.get("heal", 0))
	var total_recoil: int = int(_cur_ev.get("recoil", 0))
	var total_a: int = total_heal - total_recoil
	if total_a == 0:
		return
	var ratio: float = float(_hurt_a_list[idx]) / 100.0 if idx < _hurt_a_list.size() else 1.0
	var chunk: int = (total_a - _hit_a_done) if (idx >= _hurt_a_list.size() - 1) else int(round(float(total_a) * ratio))
	if chunk == 0:
		return
	_hit_a_done += chunk
	var af: Dictionary = _fighters[_cur_side]
	var cur_hud: Dictionary = _huds[_cur_side]
	var new_hp: float = float(cur_hud["cur_hp"]) + float(chunk)
	_set_hud_hp(_cur_side, new_hp, float(_cur_ev.get("a_max", cur_hud["max_hp"])))
	EffectArmature.spawn_number_popup(_num_fx, af["holder"].position + Vector2(0, -180), chunk, false, false, _eff_speed())

func _deliver_hp_hurt_b() -> void:
	var idx: int = int(_ev_cnt.get("hpHurtB", 0))
	_ev_cnt["hpHurtB"] = idx + 1
	var def_side: int = 1 - _cur_side
	var df: Dictionary = _fighters[def_side]
	var af: Dictionary = _fighters[_cur_side]
	var raw_slot: String = str(_hurt_b_raw[idx]) if idx < _hurt_b_raw.size() else ""
	var tb_list: Array = _parse_strs(_cur_sk.get("timelineB", ""))

	# Empty slot (e.g. "|100" on Baryon Rasengan / Indra no Ya / Double Nine Tails): reaction only, NO damage/dodge!
	if raw_slot.is_empty():
		if idx < tb_list.size() and not str(tb_list[idx]).is_empty():
			var reaction: String = str(tb_list[idx])
			if df["arm"].has_anim(reaction):
				df["arm"].play(reaction, false)
		return

	if bool(_cur_ev.get("dodge", false)):
		df["arm"].play("shanbi", false)
		EffectArmature.spawn_number_popup(_num_fx, df["holder"].position + Vector2(0, -170), 0, false, true, _eff_speed())
		return
	var total_b: int = int(_cur_ev.get("dmg", 0))
	if total_b <= 0:
		return
	var ratio: float = float(_hurt_b_list[idx]) / 100.0 if idx < _hurt_b_list.size() else 1.0
	var is_last: bool = (_last_hurt_b_idx >= 0 and idx >= _last_hurt_b_idx) or (_last_hurt_b_idx < 0 and idx >= _hurt_b_list.size() - 1)
	var chunk: int = (total_b - _hit_b_done) if is_last else int(round(float(total_b) * ratio))
	if chunk <= 0:
		return
	_hit_b_done += chunk
	var is_crit: bool = bool(_cur_ev.get("crit", false))
	var cur_d: Dictionary = _huds[def_side]
	_set_hud_hp(def_side, float(cur_d["cur_hp"]) - float(chunk), float(_cur_ev.get("d_max", cur_d["max_hp"])))
	EffectArmature.spawn_number_popup(_num_fx, df["holder"].position + Vector2(randf_range(-18, 18), -170 + randf_range(-14, 14)), -chunk, is_crit and is_last, false, _eff_speed())

	var hit_anim: String = str(tb_list[idx]) if idx < tb_list.size() else "beiji"
	if not df["arm"].has_anim(hit_anim):
		hit_anim = "beiji"
	df["arm"].play(hit_anim, false)

	var ref_tot: int = int(_cur_ev.get("reflect_dmg", 0))
	if ref_tot > 0:
		var ref_chunk: int = (ref_tot - _hit_c_done) if is_last else int(round(float(ref_tot) * ratio))
		if ref_chunk > 0:
			_hit_c_done += ref_chunk
			var cur_a: Dictionary = _huds[_cur_side]
			_set_hud_hp(_cur_side, float(cur_a["cur_hp"]) - float(ref_chunk), float(_cur_ev.get("a_max", cur_a["max_hp"])))
			EffectArmature.spawn_number_popup(_num_fx, af["holder"].position + Vector2(0, -145), -ref_chunk, false, false, _eff_speed())
			var ref_sid: int = int(_cur_ev.get("reflect_sid", 0))
			if ref_sid > 0 and is_last:
				var ref_sk: Dictionary = GameData.get_skill(ref_sid)
				var ec_ids: Array = _parse_ids(ref_sk.get("effectC", ""))
				if not ec_ids.is_empty() and int(ec_ids[0]) > 0:
					_spawn_effect_on(af["front_fx"], int(ec_ids[0]), 0.0, 20.0, int(af["facing"]), 0, str(df["arm"].xmlfile))

func _flush_remaining_impacts() -> void:
	if _cur_ev.is_empty():
		return
	var def_side: int = 1 - _cur_side
	var af: Dictionary = _fighters[_cur_side]
	var df: Dictionary = _fighters[def_side]
	if bool(_cur_ev.get("dodge", false)):
		if int(_ev_cnt.get("hpHurtB", 0)) == 0:
			df["arm"].play("shanbi", false)
			EffectArmature.spawn_number_popup(_num_fx, df["holder"].position + Vector2(0, -170), 0, false, true, _eff_speed())
	else:
		var total_b: int = int(_cur_ev.get("dmg", 0))
		if total_b > _hit_b_done:
			var rem_b: int = total_b - _hit_b_done
			_hit_b_done = total_b
			df["arm"].play("beiji", false)
			EffectArmature.spawn_number_popup(_num_fx, df["holder"].position + Vector2(0, -170), -rem_b, bool(_cur_ev.get("crit", false)), false, _eff_speed())
		if total_b > 0:
			_set_hud_hp(def_side, float(_cur_ev.get("d_hp", 0)), float(_cur_ev.get("d_max", 1)))
	var total_a: int = int(_cur_ev.get("heal", 0)) - int(_cur_ev.get("recoil", 0))
	if total_a != _hit_a_done:
		var rem_a: int = total_a - _hit_a_done
		_hit_a_done = total_a
		EffectArmature.spawn_number_popup(_num_fx, af["holder"].position + Vector2(0, -180), rem_a, false, false, _eff_speed())
	var ref_tot: int = int(_cur_ev.get("reflect_dmg", 0))
	if ref_tot > _hit_c_done:
		var rem_r: int = ref_tot - _hit_c_done
		_hit_c_done = ref_tot
		EffectArmature.spawn_number_popup(_num_fx, af["holder"].position + Vector2(0, -145), -rem_r, false, false, _eff_speed())
	_set_hud_hp(_cur_side, float(_cur_ev.get("a_hp", 1)), float(_cur_ev.get("a_max", 1)))

func _on_fighter_anim_finished(side: int, anim: String) -> void:
	if not _in_battle or side == _cur_side:
		return
	if anim == "daiji" or anim == "siwang" or anim == "jinchang" or anim == "shengli":
		return
	if float(_huds[side]["cur_hp"]) > 0.0:
		_fighters[side]["arm"].play("daiji", true)

func _handle_ko(side: int) -> void:
	var seq: int = _seq_id
	var f: Dictionary = _fighters[side]
	_clear_buf_fx(side)
	_slow_timer = 0.25
	f["arm"].play("siwang", false)
	await get_tree().create_timer(0.62 / maxf(0.5, _speed)).timeout
	if not _in_battle or seq != _seq_id:
		return
	await _next_fighter(side)

func _next_fighter(side: int) -> void:
	var seq: int = _seq_id
	var f: Dictionary = _fighters[side]
	var next_idx: int = _active_idx[side] + 1
	var team: Array = f["team"]
	if next_idx < team.size():
		_active_idx[side] = next_idx
		_at_enemy[side] = false
		f["holder"].position.x = float(f["home_x"])
		var nxt: Dictionary = team[next_idx]
		f["arm"].setup(str(nxt["xmlfile"]), int(f["facing"]), FIGHTER_SCALE, "jinchang")
		f["arm"].speed = _eff_speed()
		_huds[side]["name"].text = str(nxt["name"])
		_refresh_queue_portraits(_huds[side], next_idx)
		_set_hud_hp(side, float(nxt["max_hp"]), float(nxt["max_hp"]), true)
		_update_status_chips(side, {})
		await get_tree().create_timer(0.52 / maxf(0.5, _speed)).timeout
		if not _in_battle or seq != _seq_id:
			return
		f["arm"].play("daiji", true)
	else:
		_refresh_queue_portraits(_huds[side], team.size())

func _process(delta: float) -> void:
	if _rock_idx >= 0:
		_rock_timer += delta
		if _rock_timer >= 0.03:
			_rock_timer = 0.0
			if _rock_idx < ROCK_OFFSETS.size():
				_stage_shake.position = ROCK_OFFSETS[_rock_idx]
				_rock_idx += 1
			else:
				_stage_shake.position = Vector2.ZERO
				_rock_idx = -1
	if _slow_timer > 0.0:
		_slow_timer -= delta
		var eff_sp: float = _eff_speed() * (0.35 if _slow_timer > 0.0 else 1.0)
		for f in _fighters:
			f["arm"].speed = eff_sp

func skip_battle() -> void:
	if _finished:
		return
	if bool(_opts.get("preview", false)): _finish_battle(); return
	if int(SaveManager.get_player().get("vipLv", 0)) < 3:
		if _village != null and _village.pages != null:
			_village.toast(_village.pages.text(3032))
		return
	_seq_id += 1
	_cur_ev = {}
	_at_enemy = [false, false]
	_clear_transient_fx()
	_skill_banner_box.visible = false
	var win: bool = bool(_battle.get("win", false))
	var lose_side: int = 1 if win else 0
	var lose_team: Array = _fighters[lose_side]["team"]
	_refresh_queue_portraits(_huds[lose_side], lose_team.size())
	_set_hud_hp(lose_side, 0.0, float(_huds[lose_side]["max_hp"]), true)
	_fighters[lose_side]["arm"].play("siwang", false)
	_finish_battle()

func _finish_battle() -> void:
	if _finished:
		return
	_finished = true
	_in_battle = false
	_seq_id += 1
	_clear_transient_fx()
	for ch in _num_fx.get_children():
		ch.queue_free()
	_skill_banner_box.visible = false
	_menu_root.visible = false
	if bool(_opts.get("preview", false)) or (_opts.has("script") and not bool(_opts.get("show_result", false))): _on_finish.call(true); return

	var win: bool = bool(_battle.get("win", false))
	var rw: Dictionary = _battle.get("rewards", {})
	var sil: int = int(rw.get("silver", 0))
	var ex: int = int(rw.get("exp", 0))
	var rxp: int = int(rw.get("rxp", ex * 8))
	var v_res: Dictionary = {"leveled_up": false}
	var pages: Pages = _village.pages
	var squad: Array = _opts.get("squad", SaveManager.get_deploy_keys()).filter(func(k): return not pages.hero(k).is_empty())
	var lv_before: Array = squad.map(func(k): return int(pages.hero(k).get("lv", 1)))
	var gains: Array = []
	if win:
		if sil > 0: gains.append(["silver", sil])
		if ex > 0: gains.append(["exp", ex])
	var extra_gains: Array = []
	for k in rw:
		if win and not (str(k) in ["silver", "exp", "rxp"]) and int(rw[k]) > 0:
			extra_gains.append([k, int(rw[k])])
			gains.append([k, int(rw[k])])

	if win:
		GameData.play_sfx("win")
		_fighters[0]["arm"].play("shengli", true)
		SaveManager.get_player()["silver"] = int(SaveManager.get_player().get("silver", 0)) + sil
		if not extra_gains.is_empty(): pages.grant(extra_gains)
		v_res = SaveManager.add_player_exp(ex, false)
		for k in squad: SaveManager.add_hero_exp(GameData.hkey(k), rxp)
		if _opts.has("on_win") and _opts["on_win"] is Callable and (_opts["on_win"] as Callable).is_valid():
			(_opts["on_win"] as Callable).call()
		SaveManager.save()
		_village.refresh_hud()
	else:
		GameData.play_sfx("lose")
		_fighters[1]["arm"].play("shengli", true)

	# WinScene / LoseScene + GameOverScene
	var res_ccb: Dictionary = CCBLoader.instantiate("game/WinScene" if win else "game/LoseScene", Vector2(1280.0, 640.0))
	var ov_root: Control = res_ccb["root"]
	ov_root.z_index = 140
	var oo: Dictionary = res_ccb["outlets"]
	add_child(ov_root)
	var bgc: Control = oo["bgContainer"]
	for i in range(mini(3, squad.size())):
		var h := pages.hero(squad[i]); var y := 440.0 - 90.0 * i; var x := (238.0 if win else 238.0) - 30.0 * i
		pages.hero_head(bgc, h, x, y, 70)
		var g: Dictionary = CCBLoader.instantiate("game/GameOverRole", Vector2.ZERO); var go: Dictionary = g["outlets"]
		bgc.add_child(g["root"]); (g["root"] as Control).position = Vector2(x + 62.0, bgc.size.y - y)
		var need := GameData.get_hero_exp_req(int(h.get("lv", 1))); var have := int(h.get("rxp", 0))
		CCBLoader.set_text(go["nameTF"], str(GameData.get_role(int(h["id"])).get("alt", ""))); CCBLoader.set_text(go["xpTF"], "+%d" % (rxp if win else 0)); CCBLoader.set_text(go["lvTF"], str(int(h.get("lv", 1))))
		go["uplv_icon"].visible = int(h.get("lv", 1)) > lv_before[i]
		CCBLoader.set_text(go["expTF"], "%d / %d" % [have, need] if need > 0 else "MAX")
		var bar: Control = go["expMC"]; bar.pivot_offset = Vector2(0, bar.size.y / 2.0); bar.scale.x = clampf(float(have) / need, 0.001, 1.0) if need > 0 else 1.0
	for i in range(gains.size()): pages.item_box(bgc, gains[i][0], int(gains[i][1]), 100.0 + 80.0 * i, 88.0)

	var finish_cb: Callable = _on_finish
	_on_finish = Callable()
	var on_ret := func():
		GameData.play_sfx("click")
		if finish_cb.is_valid(): finish_cb.call(win)
		else: _village.close_all_overlays()
	CCBLoader.bind_click(oo["fanhui"], on_ret)
	if not win:
		oo["zaishiyici"].visible = not bool(_opts.get("no_retry", false))
		var args := _last_args; var opts := _opts
		CCBLoader.bind_click(oo["zaishiyici"], func():
			if opts.has("retry") and not opts["retry"].call(): return
			_village.start_animated_battle(args["title"], args["enemies"], args["rewards"], args["bg"], finish_cb, opts))
		CCBLoader.bind_click(oo["qianghua"], func(): on_ret.call(); pages.go("score"))
	if _opts.has("over"): _opts["over"].call(self, win, ov_root, oo, on_ret)
	if bool(v_res.get("leveled_up", false)): _village.open_village_levelup_popup(v_res)

func _cleanup_and_close() -> void:
	_in_battle = false
	_seq_id += 1
	battle_closed.emit()
	if _village != null:
		_village.close_all_overlays()
