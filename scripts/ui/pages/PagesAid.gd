extends RefCounted
## "houyuantuan" (HouYuanTuanScene: 15 deployed ninjas linked by chakra colour) and "zuheji" (ZuhejiScene: combo skills).
const NAMES := [3172, 3173, 3174, 3175]
var p: Pages
var v
var _slot := -1          # box being filled, -1 = none
var _combo := 0          # selected row of the combo page

func _init(pages_) -> void: p = pages_; v = p.v

func pages() -> Dictionary:
	return {"houyuantuan": [Pages.VIEW, func(_a): open_aids()], "zuheji": [Pages.VIEW, func(_a): _combo = 0; open_combos()]}

# === BOX (HouYuanBox) ===
## Round box centred on (x, y): four chakra colours, head, and lock / name / tick. `h` = hero Dictionary (may be empty).
func box(parent: Control, h: Dictionary, x: float, y: float, opts := {}) -> Control:
	var b := Control.new(); b.size = Vector2(105, 105); b.mouse_filter = Control.MOUSE_FILTER_PASS; CCBLoader.place(parent, b, x, y)
	CCBLoader.place(b, CCBLoader.sprite(GameData.ui("ichuzhan", "c_yuan_bg")), 52.5, 52.5)
	var r := GameData.get_role(int(h.get("id", 0))) if not h.is_empty() else {}
	if not r.is_empty():
		var i := 0
		for side in ["top", "right", "bottom", "left"]:
			var s := CCBLoader.sprite(GameData.ui("ichuzhan", "c_q_%d" % int(r.get(side, 1)))); s.name = side
			CCBLoader.place(b, s, 52.5, 52.5, 0.5, 0); s.rotation_degrees = 90.0 * i; i += 1
		if h.has("lv"): p.hero_head(b, h, 52.5, 52.5, 60)
		else: p.head_box(b, str(r.get("xmlfile", "")), int(r.get("quality", 1)), 52.5, 52.5, 60)
	if opts.get("tick", false): CCBLoader.place(b, CCBLoader.sprite(GameData.ui("iicon", "gou"), 2.0), 105, 105, 1, 1)
	if opts.get("name", false) and not r.is_empty():
		var l := CCBLoader.label(str(r.get("alt", "")), 18, GameData.get_rank_color(GameData.hero_rank(h)), true); l.size = l.get_minimum_size(); CCBLoader.place(b, l, 52.5, 0.5, 0.5, 1)
	if opts.get("lock", false): CCBLoader.place(b, CCBLoader.sprite(GameData.ui("iicon", "look"), 0.8), 105, 0, 1, 0)
	return b

## ZuhejiBox rows; `all` also marks combos whose ninjas are all owned.
func combo_list(parent: Control, y: float, h: float, list: Array, on_tap: Callable, owned := {}) -> ScrollContainer:
	return p.table(parent, Rect2(-406, parent.size.y - y - h, 220, h), Vector2(220, 46), list, func(c: Control, g, _i):
		CCBLoader.place(c, _line(180), 20, 5, 0, 0)
		if g == null: return
		var l := CCBLoader.label(g["name"], 20, Color.BLACK, false, 0.0, HORIZONTAL_ALIGNMENT_CENTER)
		l.size = Vector2(180, 36); l.vertical_alignment = VERTICAL_ALIGNMENT_TOP; CCBLoader.place(c, l, 20, 5, 0, 0)
		if owned.has(int(g["id"])): CCBLoader.place(c, CCBLoader.sprite(GameData.ui("ichuzhan", "c_hua")), 30, 5, 0.5, 0), on_tap)

func _line(w: float) -> ColorRect:
	var r := ColorRect.new(); r.color = Color8(204, 203, 201, 250); r.size = Vector2(w, 2); r.mouse_filter = Control.MOUSE_FILTER_IGNORE; return r

# === HOUYUANTUAN ===
static func at(i: int) -> Vector2: return Vector2(-104 + 120 * (i % 5), 390 - 120 * int(i / 5.0))

## `put` = key of the ninja that was just placed: its links flash and the gained bonus floats up; `before` = link counts before that.
func open_aids(put := "", before: Array = []) -> void:
	_slot = -1
	var res := p.ccb(Pages.VIEW, "houyuantuan", "scene/HouYuanTuanCCB", Vector2(640, 0), open_aids); var root: Control = res["root"]; var o: Dictionary = res["outlets"]
	for i in range(3): p.set_text(o, "t%d" % i, p.text(3169 + i))
	if o["t2"] is Label: o["t2"].add_theme_font_size_override("font_size", 18)
	p.click(o, "closeBtn", func(): p.close(Pages.VIEW)); p.click(o, "helpBtn", func(): p.help_for("houyuantuan")); p.click(o, "zuhejiBtn", func(): p.go("zuheji"))
	var groups: Array = SaveManager.get_active_combos()
	while groups.size() < 6: groups.append(null)
	combo_list(root, 80, 280, groups, func(g, _i): if g != null: v.toast(g["desc"]))
	var bg := CCBLoader.nine(GameData.ui("ichuzhan", "c_bg_01"), Vector2(330, 112)); CCBLoader.place(root, bg, at(7).x, at(7).y)
	var info := SaveManager.get_aid_chakra_bonuses(); var grid := SaveManager.get_effective_aid_grid()
	var links := Control.new(); links.mouse_filter = Control.MOUSE_FILTER_IGNORE; links.size = root.size; root.add_child(links)
	var boxes := []
	for i in range(15):
		var lock: bool = i in [6, 7, 8]
		var h: Dictionary = p.hero(grid[i]) if grid[i] != null else {}
		var b := box(root, h, at(i).x, at(i).y, {"lock": lock}); boxes.append(b)
		CCBLoader.bind_click(b, func():
			if lock: p.tip(p.text(3020), func(): p.close(Pages.VIEW); p.go("paibing"))
			else: _pick(root, i))
	for e in info["h_links"] + info["v_links"]:
		var down: bool = info["v_links"].has(e); var i: int = e["r"] * 5 + e["c"]; var j := i + (5 if down else 1); var m := (at(i) + at(j)) / 2.0
		var s := CCBLoader.sprite(GameData.ui("ichuzhan", "c_h_%d" % e["color"])); CCBLoader.place(links, s, m.x, m.y); s.rotation_degrees = 90.0 if down else 0.0
		if put != "" and (GameData.hkey(grid[i]) == put or GameData.hkey(grid[j]) == put):
			for n in [s, boxes[i].get_node("bottom" if down else "right"), boxes[j].get_node("top" if down else "left")]: _flash(n)
			_fly(root, o, at(i if GameData.hkey(grid[i]) == put else j), int(e["color"]) - 1)
	for i in range(4):
		CCBLoader.set_text(o["TF%d" % i], "%s +%d" % [p.text(NAMES[i]), info["bonuses"][i]])
		if o["TF%d" % i] is Label: o["TF%d" % i].add_theme_constant_override("outline_size", 3); o["TF%d" % i].add_theme_color_override("font_outline_color", Color.BLACK)
		var gain: int = 0 if before.is_empty() else info["counts"][i] - before[i]
		if gain > 0: _float(root, o["tfBg%d" % i], "+%d" % (gain * int(info["bonuses"][i] / maxi(1, info["counts"][i]))))

func _flash(n: CanvasItem) -> void:
	var t := n.create_tween(); t.tween_property(n, "modulate:a", 0.0, 1.0); t.tween_property(n, "modulate:a", 1.0, 1.0)

## addParticleEffect: a spark of the chakra colour flies from the box to the attribute, which then swells for a moment.
func _fly(root: Control, o: Dictionary, from: Vector2, c: int) -> void:
	var bg: Control = o["tfBg%d" % c]; var to: Vector2 = bg.get_meta("cocos_pos")
	var s := CCBLoader.sprite(GameData.ui("ichuzhan", "c_yuan_box"), 0.5); s.modulate = [Color(1, 0.2, 0.2), Color(0.2, 0.6, 1), Color(0.2, 1, 0.2), Color(1, 1, 0.3)][c]
	var m := CanvasItemMaterial.new(); m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD; s.material = m; CCBLoader.place(root, s, from.x, from.y)
	var t := s.create_tween(); t.tween_property(s, "position", Vector2(to.x, root.size.y - to.y) - s.size / 2.0, 0.8); t.parallel().tween_property(s, "scale", Vector2(0.15, 0.15), 0.8)
	t.tween_callback(s.queue_free)
	var u := bg.create_tween(); u.tween_interval(0.8); u.tween_property(bg, "scale", Vector2(1.2, 1.2), 0.2); u.tween_property(bg, "scale", Vector2.ONE, 0.4)

func _float(root: Control, bg: Control, txt: String) -> void:
	var at_: Vector2 = bg.get_meta("cocos_pos")
	var l := CCBLoader.label(txt, 30); l.add_theme_constant_override("outline_size", 3); l.add_theme_color_override("font_outline_color", Color.BLACK); l.size = l.get_minimum_size()
	CCBLoader.place(root, l, at_.x, at_.y); l.visible = false
	var t := l.create_tween(); t.tween_interval(0.8); t.tween_callback(l.show); t.tween_property(l, "position:y", l.position.y - 50.0, 0.8); t.tween_callback(l.queue_free)

## HouYuanTuanPageView: scroll with every ninja outside the main team. Tapping the ringed box again empties it.
func _pick(root: Control, i: int) -> void:
	_slot = i
	var shield := Button.new(); shield.flat = true; shield.focus_mode = Control.FOCUS_NONE; shield.size = Vector2(Pages.W, Pages.H); root.add_child(shield); shield.position = Vector2(-640, root.size.y - 640)
	shield.pressed.connect(func(): _slot = -1; shield.queue_free())
	var ring := CCBLoader.sprite(GameData.ui("ichuzhan", "c_yuan_box")); CCBLoader.place(shield, ring, 640 + at(i).x, at(i).y)
	CCBLoader.bind_click(ring, func(): _put(i, ""))
	ring.mouse_filter = Control.MOUSE_FILTER_PASS
	var bar := CCBLoader.nine(GameData.ui("iRGB32", "huangse_04"), Vector2(1280, 160)); bar.mouse_filter = Control.MOUSE_FILTER_STOP; CCBLoader.place(shield, bar, 0, 510, 0, 0.5)
	var mars: Array = SaveManager.get_deploy_keys().map(func(k): return GameData.hkey(k))
	var aids: Array = SaveManager.get_effective_aid_grid().map(func(k): return GameData.hkey(k))
	var keys: Array = SaveManager.get_heros().keys().filter(func(k): return not mars.has(k))
	p.table(shield, Rect2(42, 55, 1196, 160), Vector2(110, 160), keys, func(c: Control, k, _i):
		box(c, p.hero(k), 55, 80, {"tick": aids.has(k), "name": true}), func(k, _i): _put(i, k), true)
	for e in [[0, 0], [1280, 1]]: CCBLoader.place(shield, CCBLoader.nine(GameData.ui("ichuzhan", "c_juan"), Vector2(42, 189)), e[0], 510, e[1], 0.5)

func _put(i: int, key: String) -> void:
	var before: Array = SaveManager.get_aid_chakra_bonuses()["counts"]
	SaveManager.set_aid_slot(i, key); v.refresh_hud(); open_aids(key, before)

# === ZUHEJI ===
func open_combos() -> void:
	var res := p.ccb(Pages.VIEW, "zuheji", "scene/ZuhejiSceneCCB", Vector2(640, 0), open_combos); var root: Control = res["root"]; var o: Dictionary = res["outlets"]
	p.click(o, "closeBtn", func(): p.close(Pages.VIEW)); p.click(o, "helpBtn", func(): p.help_for("zuheji")); p.click(o, "houyuantuanBtn", func(): p.go("houyuantuan"))
	var ids := {}
	for h in SaveManager.get_heros().values(): ids[int(h.get("id", 0))] = true
	var seen := SaveManager.gallery(); var owned := {}; var list := []
	for g in GameData.role_groups:
		var roles := str(g.get("roles", "")).split("|", false)
		if Array(roles).all(func(r): return ids.has(int(r))): owned[int(g["id"])] = true
		list.append(g if Array(roles).any(func(r): return seen.has(int(r))) else {"id": g["id"], "name": "???????"})
	combo_list(root, 80, 420, list, func(g, _i): _show_combo(root, o, g), owned)
	_show_combo(root, o, list[0])

func _show_combo(root: Control, o: Dictionary, g: Dictionary) -> void:
	var old := root.get_node_or_null("roles")
	if old: old.name = "old"; old.queue_free()
	var line: Control = o["xianBG"]; var tf: Label = o["tf"]
	if not g.has("roles"): p.set_text(o, "nameTF", ""); p.set_text(o, "tf", p.text(3126)); return
	p.set_text(o, "nameTF", g["name"])
	tf.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; tf.text = str(g.get("desc", "")); var a: Vector2 = tf.get_meta("cocos_pos")
	tf.size = Vector2(510, 0); tf.size = Vector2(510, tf.get_minimum_size().y); CCBLoader.place(root, tf, a.x, a.y, 0, 1)
	var y := a.y - tf.size.y - 10.0; var lp: Vector2 = line.get_meta("cocos_pos"); var la: Vector2 = line.get_meta("cocos_anchor", Vector2.ZERO); CCBLoader.place(root, line, lp.x, y, la.x, la.y)
	var c := Control.new(); c.name = "roles"; c.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.size = root.size; root.add_child(c)
	var i := 0
	for r in str(g["roles"]).split("|", false):
		var id := int(r); var b := box(c, {"id": id}, -80 + 115 * (i % 5), y - 60 - 115 * int(i / 5.0)); i += 1
		CCBLoader.bind_click(b, func(): InfoTip.open(p, b, {"id": id}))
