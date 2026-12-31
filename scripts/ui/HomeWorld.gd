extends Control
class_name HomeWorld
## 1:1 port of cocos-web HomeScene: parallax sky, ground, 13 buildings, walking ninjas, building menu, chat box.

const W := 1280.0
const H := 640.0
const SPACING := 360.0
const PRIMARY := {1: "h_icon0", 2: "h_icon4", 3: "h_energy", 5: "h_Senior1", 6: "h_exp", 7: "h_icon1"}

var v
var enabled := true
var _far: Array = []       # [node, ratio, base x]
var _world: Control
var _heroes_layer: Node2D
var _menu: Control
var _menu_bid: int = 0
var _buildings := {}       # id -> {node, icon, primary, lock}
var _x := 0.0              # current parallax offset, <= 0
var _max := 0.0
var _down := false
var _moved := false
var _press_x: float = 0.0
var _held: Walker           # ninja under the finger
var _vel := 0.0
var _chat: Control
static var last_x := 0.0

func setup(village) -> HomeWorld:
	v = village
	size = Vector2(W, H); clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	var base: Control = CCBLoader.instantiate("home/HomeScene", Vector2(W, H))["root"]
	add_child(base)
	var cliff := CCBLoader.sprite(GameData.ui("ibgicon", "renzheshang"))
	CCBLoader.place(self, cliff, 0.6 * W, 310)
	_far.append([cliff, 0.08, cliff.position.x])
	for l in [["home/Home_yun", 0.4], ["home/Home_shan", 0.5]]:
		var n: Control = CCBLoader.instantiate(l[0], Vector2(W, H))["root"]
		add_child(n)
		if n.size.y < 1.0: n.position.y = H
		_far.append([n, l[1], n.position.x])
	_world = Control.new(); _world.size = Vector2(5300, H); _world.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_world)
	var ground := GameData.ibg("dimian2"); var grass := GameData.ibg("cao")
	var gw := float(ground.get_width()); var gh := float(ground.get_height())
	for i in [0, 3, 7, 10, 15, 16, 19]:
		CCBLoader.place(_world, CCBLoader.sprite(grass), gw * i + gw / 3.0, gh - 15.0, 0, 0)
	for i in range(26): CCBLoader.place(_world, CCBLoader.sprite(ground), gw * i, 0, 0, 0)
	var ordered: Array[Dictionary] = []
	for b in GameData.buildings:
		if int(b.get("show", 1)) != 1 or GameData.ui("ibuilding", str(b.get("icon", ""))) == null: continue
		ordered.append(b)
	ordered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var la: int = int(str(a.get("upLevel", "1")).split("|")[0])
		var lb: int = int(str(b.get("upLevel", "1")).split("|")[0])
		if la != lb:
			return la < lb
		return int(a.get("id", 0)) < int(b.get("id", 0))
	)
	var g := 0
	for b in ordered:
		_add_building(b, 300.0 + g * SPACING); g += 1
	_max = maxf(0.0, SPACING * (g - 1) + 360.0 - W + 250.0)
	_heroes_layer = Node2D.new(); _world.add_child(_heroes_layer)
	_menu = Control.new(); _menu.visible = false; _menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_world.add_child(_menu)
	_build_chat()
	_scroll_to(last_x)
	return self

func _add_building(b: Dictionary, x: float) -> void:
	var id := int(b["id"])
	var n := CCBLoader.sprite(GameData.ui("ibuilding", str(b["icon"])))
	CCBLoader.place(_world, n, x, 136, 0.5, 0)
	var d := {"node": n, "x": x, "top": 136.0 + n.size.y, "need": int(str(b.get("upLevel", "1")).split("|")[0])}
	if v.pages.lv() < int(d["need"]):
		n.visible = false
		var lk := CCBLoader.sprite(GameData.ui("ibgicon", "buil-lvBg"))
		CCBLoader.place(_world, lk, x, 136, 0.5, 0)
		var t := CCBLoader.label(str(b["upLevel"]).split("|")[0], 20, Color.RED, true)
		CCBLoader.place(lk, t, 42, 62, 1, 0.5); t.rotation_degrees = -10
		d["lock"] = lk
	else:
		for k in ["h_silver", str(PRIMARY.get(id, ""))]:
			if k == "": continue
			var ic := CCBLoader.sprite(GameData.ui("ibuilding", k))
			CCBLoader.place(_world, ic, x, d["top"], 0.5, 0)
			d["icon" if k == "h_silver" else "primary"] = ic
	_buildings[id] = d
	refresh_building(id)

func refresh_building(id: int) -> void:
	var d: Dictionary = _buildings.get(id, {})
	if d.is_empty(): return
	if d.has("lock") and v.pages.lv() >= int(d.get("need", 1)):
		var lk: Node = d["lock"] as Node
		if lk != null and is_instance_valid(lk):
			lk.queue_free()
		d.erase("lock")
		(d["node"] as Control).visible = true
		for k in ["h_silver", str(PRIMARY.get(id, ""))]:
			if k == "": continue
			var ic := CCBLoader.sprite(GameData.ui("ibuilding", k))
			CCBLoader.place(_world, ic, float(d["x"]), float(d["top"]), 0.5, 0)
			d["icon" if k == "h_silver" else "primary"] = ic
		if _heroes_layer != null and is_instance_valid(_heroes_layer):
			_heroes_layer.move_to_front()
		if _menu != null and is_instance_valid(_menu):
			_menu.move_to_front()
	if not d.has("icon"): return
	var ready: bool = SaveManager.is_building_silver_ready(id)
	d["icon"].visible = ready
	if d.has("primary"): d["primary"].visible = not ready and _primary_ready(id)

func _primary_ready(id: int) -> bool:
	var s: Dictionary = SaveManager.state
	match id:
		1: return bool(SaveManager.claw_state(0)["free"])
		2: return int(s.get("buildings", {}).get("2", {}).get("num", 0)) > 0
		5: return int(s.get("buildings", {}).get("5", {}).get("num", 0)) > 0
		6: return int(s.get("pracInfo", {}).get("ptype", -1)) >= 0 and float(s["pracInfo"].get("end", 0)) <= Time.get_unix_time_from_system()
	return false

func refresh() -> void:
	for id in _buildings: refresh_building(id)
	for c in _heroes_layer.get_children(): c.queue_free()
	var hs := SaveManager.get_heros()
	var keys: Array = []
	for k in SaveManager.get_deploy_keys():
		if k != null and hs.has(GameData.hkey(k)): keys.append(GameData.hkey(k))
	for k in hs:
		if keys.size() >= 10: break
		if not keys.has(k): keys.append(k)
	var span := _buildings.size() * SPACING / maxf(1.0, keys.size())
	for i in range(keys.size()):
		var w := Walker.new()
		_heroes_layer.add_child(w)
		w.setup(self, hs[keys[i]], i, span, _max + W)
	_heroes_layer.move_to_front()
	_menu.move_to_front()

# === SCROLL & TAPS ===
func _scroll_to(x: float) -> void:
	_x = clampf(x, -_max, 0.0); last_x = _x
	_world.position.x = _x
	for f in _far: f[0].position.x = f[2] + _x * f[1]

func _process(_dt: float) -> void:
	if not _down and absf(_vel) > 3.0:
		_scroll_to(_x + _vel); _vel -= 3.0 * signf(_vel)

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_RIGHT] and e.pressed: hide_menu(); _scroll_to(_x - 120.0)
		elif e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_LEFT] and e.pressed: hide_menu(); _scroll_to(_x + 120.0)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			_down = e.pressed
			if e.pressed:
				_moved = false; _press_x = e.position.x; _vel = 0.0; _held = null
				for w in _heroes_layer.get_children(): if w is Walker and w.hit(e.position - _world.position): _held = w
				if _held: hide_menu(); _down = false; _held.tapped(); if _held.talked: _held = null
			elif _held: _held.drop(); _held = null
			elif not _moved: _tap(e.position)
	elif e is InputEventMouseMotion and is_instance_valid(_held):
		_held.lift(e.position - _world.position)
	elif e is InputEventMouseMotion and _down:
		if absf(e.relative.x) > 0.0:
			_vel = e.relative.x
			if not _moved and absf(e.position.x - _press_x) >= 10.0: _moved = true; hide_menu()
			if _moved: _scroll_to(_x + e.relative.x)
	elif e is InputEventPanGesture: hide_menu(); _scroll_to(_x - e.delta.x * 28.0)

func _tap(p: Vector2) -> void:
	hide_menu()
	var wp := p - _world.position
	for id in _buildings:
		var d: Dictionary = _buildings[id]
		var n: Control = d["node"]
		var area := Rect2(n.position, n.size)
		if d.has("icon") and d["icon"].visible: area = area.merge(Rect2(d["icon"].position, d["icon"].size))
		if d.has("lock") or not area.has_point(wp): continue
		GameData.play_sfx("japaneseknock")
		if d["icon"].visible: _collect(id)
		else: show_menu(id)
		return

func _collect(id: int) -> void:
	var n := SaveManager.claim_building_silver(id)
	refresh_building(id); v.refresh_hud()
	money_burst(Vector2(_buildings[id]["x"], H - _buildings[id]["top"]), "silver")
	v.toast(v.pages.text(1009, [n]))

func money_burst(at: Vector2, icon: String) -> void:
	GameData.play_sfx("money")
	for i in range(10):
		var s := CCBLoader.sprite(GameData.ui("iicon", icon), 0.7)
		_world.add_child(s); s.position = at - s.size / 2.0
		var tw := create_tween()
		var dx := randf_range(-90, 90)
		tw.tween_interval(i * 0.03)
		tw.tween_property(s, "position", s.position + Vector2(dx * 0.6, -randf_range(50, 110)), 0.25).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(s, "position", Vector2(s.position.x + dx, 500.0), 0.35).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(s, "modulate:a", 0.0, 0.3)
		tw.tween_callback(s.queue_free)

func hide_menu() -> void:
	_menu_bid = 0
	if _menu.visible:
		_menu.visible = false
		for id in _buildings: refresh_building(id)

func show_menu(id: int) -> void:
	for c in _menu.get_children():
		_menu.remove_child(c)
		c.queue_free()
	var d: Dictionary = _buildings[id]
	for k in ["icon", "primary"]:
		if d.has(k): d[k].visible = false
	_menu_bid = id
	_menu.position = Vector2(d["x"], H - d["top"] - 20.0); _menu.z_index = 20; _menu.visible = true; _menu.move_to_front()
	var up := CCBLoader.sprite(GameData.ui("ibuilding", "h_shengji"))
	CCBLoader.place(_menu, up, -10, 0, 1, 0)
	up.mouse_filter = Control.MOUSE_FILTER_STOP
	var up_btn: Button = CCBLoader.bind_click(up, func(): hide_menu(); v.pages.go("upgrade", id))
	up_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	up_btn.z_index = 10
	var en := CCBLoader.sprite(GameData.ui("ibuilding", "h_jinru"))
	en.name = "tiro_enter_btn"
	CCBLoader.place(_menu, en, 10, 0, 0, 0)
	en.mouse_filter = Control.MOUSE_FILTER_STOP
	var en_btn: Button = CCBLoader.bind_click(en, func(): hide_menu(); v.pages.go(str(id)))
	en_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	en_btn.z_index = 10
	CCBLoader.place(_menu, CCBLoader.sprite(GameData.ui("iRGB32", "lv")), 0, -23, 1, 0)
	var i := 0
	for ch in str(SaveManager.get_building_lv(id)):
		CCBLoader.place(_menu, CCBLoader.sprite(GameData.ui("iRGB32", "lv-" + ch)), 20 * i, -23, 0, 0); i += 1

func get_building_rect(id: int) -> Rect2:
	if not _buildings.has(id):
		return Rect2()
	if _buildings[id].has("lock") and v.pages.lv() >= int(_buildings[id].get("need", 1)):
		refresh_building(id)
	var d: Dictionary = _buildings[id]
	if d.has("lock"):
		return Rect2()
	var n: Control = d.get("node") as Control
	if n == null or not is_instance_valid(n):
		return Rect2()
	var r: Rect2 = n.get_global_rect()
	if d.has("icon"):
		var ic: Control = d["icon"] as Control
		if ic != null and is_instance_valid(ic) and ic.visible:
			r = r.merge(ic.get_global_rect())
	return r

func scroll_to_building(id: int) -> void:
	if not _buildings.has(id):
		return
	var d: Dictionary = _buildings[id]
	_vel = 0.0
	_scroll_to(W * 0.5 - float(d["x"]))

func _build_chat() -> void:
	_chat = Control.new(); _chat.size = Vector2(W, H); _chat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chat.add_to_group("chat_box"); add_child(_chat)
	CCBLoader.place(_chat, CCBLoader.sprite(GameData.ui("ibgicon", "chatBg")), 0, 0, 0, 0)
	var b := CCBLoader.sprite(GameData.ui("ibutton", "chatBtn"))
	CCBLoader.place(_chat, b, 0, 0, 0, 0)
	CCBLoader.bind_click(b, func():
		if v.pages.lv() < 40: v.toast(v.pages.text(6093))
		else: v.pages.go("chat"))
	_chat.visible = not Hud.menu_open

## HomeArmature: a ninja that idles, walks between two points, and talks when tapped.
class Walker extends Node2D:
	const Y := 520.0
	const SCL := 0.7
	var arm: ChibiArmature
	var world
	var fx := 1
	var spd := 1.0
	var min_x := 0.0
	var max_x := 0.0
	var home_w := 1000.0
	var mov := 0.0
	var stop_t := 0.0
	var play_t := 0.0
	var state := ""
	var bubble: Control
	var bubble_t := 0.0
	var silver_amt: int = 0
	var money_icon: EffectArmature
	var talk: int = 0
	var talk_icon: EffectArmature
	var talked := false
	var lifted := false
	var fall := 0.0          # > 0 while dropping back to the ground

	func setup(w, h: Dictionary, i: int, span: float, hw: float) -> void:
		world = w; home_w = hw
		var vx := i * span + 50.0
		position = Vector2(vx + randf() * span / 2.0, Y)
		min_x = vx - (randf() * span + span / 2.0); max_x = vx + randf() * span + span / 2.0
		fx = 1 if randf() < 0.5 else -1
		spd = 1.0 + randf(); stop_t = randf() * 400.0 + 200.0; play_t = randf() * 200.0 + 100.0; mov = randf() * 600.0 + 100.0
		arm = ChibiArmature.new(); add_child(arm)
		arm.setup(GameData.get_hero_display_xml(h), fx, SCL, "daiji")
		state = "daiji"; modulate.a = 0.0
		if randf() < 0.3:
			var ids: Array = world.v.pages.npc_talk.keys().filter(func(k): return k >= 200101 and k <= 200199 and int(world.v.pages.npc_talk[k][0].get("level", 0)) <= world.v.pages.lv())
			if not ids.is_empty():
				talk = ids.pick_random()
				talk_icon = EffectArmature.new(); add_child(talk_icon); talk_icon.position = Vector2(0, -55.0 * SCL)
				talk_icon.setup_effect("npc", "duihua", -1, 1.0, false); talk_icon.scale = Vector2(-fx * SCL, SCL)
		if talk == 0 and (i == 0 or randf() < 0.25):
			silver_amt = 1000 * maxi(1, world.v.pages.lv() / 5)
			money_icon = EffectArmature.new(); add_child(money_icon); money_icon.position = Vector2(0, -55.0 * SCL)
			money_icon.setup_effect("npc", "yinbi", -1, 1.0, false); money_icon.scale = Vector2(-fx * SCL, SCL)

	func hit(p: Vector2) -> bool:
		return Rect2(position.x - 35.0, position.y - 110.0, 70.0, 110.0).has_point(p)

	## Pressing a ninja: silver-carrier drops silver, story ninja talks, others say something.
	func tapped() -> void:
		if silver_amt > 0:
			var amt: int = silver_amt
			silver_amt = 0
			talked = true
			if money_icon:
				money_icon.queue_free()
				money_icon = null
			var pl: Dictionary = SaveManager.get_player()
			pl["silver"] = int(pl.get("silver", 0)) + amt
			SaveManager.save()
			world.v.refresh_hud()
			world.money_burst(position - Vector2(0, 80.0), "silver")
			world.v.toast(world.v.pages.text(1009, [amt]))
			return
		if talk > 0:
			var id := talk; talk = 0; talked = true
			talk_icon.queue_free(); talk_icon = null
			world.v.pages.go("dialogue", {"id": id})
			return
		talked = false
		_say(world.v.pages.text(4000 + randi() % 80))

	func _say(t: String) -> void:
		if bubble: bubble.queue_free()
		bubble = Control.new(); add_child(bubble); bubble_t = 100.0
		CCBLoader.place_free(bubble, CCBLoader.sprite(GameData.ui("iicon", "duihua5"), 1.8), Vector2.ZERO)
		var l := CCBLoader.label(t, 18, Color.BLACK, true)
		if l.size.x > 190.0: l = CCBLoader.label(t, 18, Color.BLACK, true, 190.0)
		CCBLoader.place_free(bubble, l, Vector2(3, 0))
		_place_bubble()
		z_index = 5

	func _place_bubble() -> void:
		if bubble: bubble.position = Vector2(0, -231.0 if lifted else -231.0 * SCL); bubble.scale = Vector2.ONE * (1.0 if lifted else 1.3 * SCL)

	## The ninja hangs from the finger and struggles; let go and it falls down again.
	func lift(at: Vector2) -> void:
		if not lifted:
			lifted = true; fall = 0.0; GameData.play_sfx("child"); arm.scale *= 1.0 / SCL; _anim("zhengzha"); _place_bubble()
		position = Vector2(at.x, minf(at.y + 110.0, 640.0))

	func drop() -> void:
		if not lifted: return
		lifted = false; arm.scale *= SCL
		min_x = position.x - randf() * home_w / 10.0 - 100.0; max_x = position.x + randf() * home_w / 10.0 + 100.0
		if bubble: bubble.queue_free(); bubble = null; z_index = 0
		if position.y < Y: fall = 1.0; _anim("jiangluo")
		else: position.y = Y; mov = 0.0; _anim("daiji")

	func _anim(a: String) -> void:
		if state != a: state = a; arm.play(a, true)

	func _process(dt: float) -> void:
		var f := dt * 60.0
		modulate.a = minf(1.0, modulate.a + 10.0 / 255.0 * f)
		if bubble:
			bubble_t -= f
			if bubble_t <= 0.0: bubble.queue_free(); bubble = null; z_index = 0
		if talk_icon: talk_icon.scale.x = -fx * SCL; talk_icon.modulate.a = modulate.a
		if money_icon: money_icon.scale.x = -fx * SCL; money_icon.modulate.a = modulate.a
		if lifted: return
		if fall > 0.0:
			fall += f; position.y += fall * f
			if position.y >= Y: position.y = Y; fall = 0.0; mov = 0.0; _anim("daiji")
			return
		if mov > stop_t + play_t:
			stop_t = randf() * 500.0 + 300.0; play_t = randf() * 200.0 + 100.0; mov = 0.0; spd = 1.0 + randf()
			_anim("daiji"); _turn()
		elif mov > stop_t:
			if (fx == -1 and (position.x < min_x or position.x < 35.0)) or (fx == 1 and (position.x > max_x or position.x > home_w - 35.0)): _turn()
			arm.set_facing(fx); position.x += spd * fx * f
			_anim("zoulu")
		else: _anim("daiji")
		mov += f

	func _turn() -> void:
		if fx == -1: fx = 1; max_x = position.x + randf() * 400.0 + 100.0
		else: fx = -1; min_x = position.x - (randf() * 400.0 + 100.0)
