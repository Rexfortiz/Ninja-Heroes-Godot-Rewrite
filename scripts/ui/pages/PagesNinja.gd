extends RefCounted
## Ninja page (huoban = ZhuangBeiScene, five tabs), costume gallery, skill scroll panel, skill result windows and the exp item window.
var p: Pages
var v
const SEATS := [[-280, 184, 658], [-650, -186, 278]]
const TABS := ["rwBtn", "accBtn", "trainBtn", "mergeBtn", "costumeBtn"]
const SPOTS := [Vector2(-100, 160), Vector2(10, 160), Vector2(-210, 70), Vector2(-100, 70), Vector2(10, 70)]
const TRAIN_ITEMS := [5996, 5997, 5995, 5998, 5999]
const ACC := [Vector2(-184, 484), Vector2(180, 484), Vector2(-184, 392), Vector2(180, 390)]
const SLOT_NAMES := ["att", "def", "hp", "agi"]
var root: Control
var o := {}
var sub := {}
var tab := -1
var bag := 1
var pick := -1
var team: Array = [null, null, null]
var cells := {}
var cid := 0
var full := false

func _init(pages_) -> void: p = pages_; v = pages_.v

func pages() -> Dictionary:
	return {
		"huoban": [Pages.VIEW, open_huoban], "costume": [Pages.VIEW, open_costume], "costumeForecasts": [Pages.PROMPT, open_costume_forecast], "skillItemPanel": [Pages.CONTENT, open_scrolls],
		"sKillReplace": [Pages.VIEW, open_replace], "sKillReplaceNew": [Pages.VIEW, open_replace_new], "gainSKill": [Pages.VIEW, open_gain_skill],
		"gainUpSKill": [Pages.VIEW, open_star_up],
	}

## Fresh empty holder inside `par`, replacing the one of the same name.
func _layer(par: Node, nm: String, before: Node = null) -> Control:
	var old := par.get_node_or_null(nm)
	if old: par.remove_child(old); old.queue_free()
	var c := Control.new(); c.name = nm; c.mouse_filter = Control.MOUSE_FILTER_IGNORE; par.add_child(c)
	if before: par.move_child(c, before.get_index())
	return c

func _tint(l: Label, col: Color, w := 4) -> void:
	l.add_theme_color_override("font_color", col); l.add_theme_color_override("font_outline_color", Color.WHITE); l.add_theme_constant_override("outline_size", w)

func _num(x: float) -> String: return str(int(x)) if is_equal_approx(x, roundf(x)) else "%.1f" % x

func _area(par: Control, r: Rect2, cb: Callable) -> Control:
	var c := Control.new(); c.size = r.size; CCBLoader.place(par, c, r.position.x, r.position.y, 0, 0); CCBLoader.bind_click(c, cb); return c

# === NINJA PAGE ===
## arg null | {tab, key}
func open_huoban(a = null) -> void:
	if a is Dictionary and a.get("key") != null: p.cur_key = GameData.hkey(a["key"])
	var res := p.ccb(Pages.VIEW, "huoban", "scene/ZhuangBeiScene", Vector2.ZERO, func(): open_huoban({"tab": maxi(0, tab)}), 0.0)
	root = res["root"]; o = res["outlets"]; sub = res["sub_outlets"]; tab = -1; bag = 1; pick = -1; team = [p.key(), null, null]
	var P: Dictionary = sub["roleProps"]; var T: Dictionary = sub["roleTrainProps"]; var R: Dictionary = sub["roleTrain"]
	p.set_text(P, "attr", p.text(3127)); p.set_text(P, "chakraAttr", p.text(3133)); p.set_text(o, "tf2", ""); p.set_text(o, "tf3", p.text(3130)); p.set_text(o, "tf4", p.text(3131))
	for i in range(5): p.set_text(o, ["mergelab", "mergeDesc0", "mergeDesc1", "mergeDesc2", "mergeResultLab"][i], p.text(1097 + i))
	for i in range(5): p.click(o, TABS[i], func(): pick = -1; _show_tab(i))
	p.click(o, "closeBtn", func(): p.close(Pages.VIEW))
	for g in ["gotoBtn0", "gotoBtn1"]: p.click(o, g, func(): p.go("enhance", 2))
	p.click(o, "gotoQanghua", func(): p.go("enhance"))
	for d in [P, T]:
		for i in range(4): p.click(d, ["atkBg", "defBg", "hpBg", "agiBg"][i], func(): InfoTip.open(p, d[["atkBg", "defBg", "hpBg", "agiBg"][i]], p.text(3023 + i)))
	p.click(P, "chakra1", _chakra_tip)
	_area(o["inforContainer"], Rect2(120, 534, 100, 49), _exp_panel)
	_swipe(o["inforContainer"])
	p.click(R, "trainBtn", _train_go)
	p.click(R, "acceptBtn", func(): SaveManager.train_commit(p.key(), true); _refresh())
	p.click(R, "giveupBtn", func(): SaveManager.train_commit(p.key(), false); _refresh())
	for i in [1, 2]: p.click(o, "mergeRoleHead%d" % i, _merge_pick.bind(i))
	p.click(o, "merge_btn", _merge_go)
	p.click(o, "costumeEquipBtn", func(): SaveManager.equip_costume(p.key(), cid); _refresh(); v.refresh_hud())
	p.click(o, "costmueUnequipBtn", func(): SaveManager.unequip_costume(p.key()); _refresh(); v.refresh_hud())
	_costume_static()
	_show_tab(clampi(int(a.get("tab", 0)) if a is Dictionary else (int(a) if a != null else 0), 0, 4), false)

func _show_tab(t: int, move := true) -> void:
	if tab == t: return
	tab = t; InfoTip.hide_tip()
	for i in range(5): p.show(o, TABS[i], i != t); p.show(o, TABS[i] + "0", i == t)
	p.show(o, "gotoBtn0", t != 1); p.show(o, "gotoBtn1", t == 1)
	p.show(o, "roleContainer", t != 1); p.show(o, "inforContainer", t < 3); p.show(o, "accContainer", t == 1); p.show(o, "mergeContainer", t == 3); p.show(o, "costumeContainer", t == 4)
	p.show(o, "roleProps", t < 2); p.show(o, "roleTrainProps", t == 2); p.show(o, "roleTrain", t == 2); p.show(o, "tf3", t != 2); p.show(o, "tf4", t != 2)
	p.set_text(o, "tf1", p.text(6174 if t == 2 else 3128))
	var seat: Array = SEATS[int(t == 1)]
	for c in [["roleContainer", 0], ["inforContainer", 1], ["accContainer", 2], ["mergeContainer", 1], ["costumeContainer", 1]]:
		var n: Control = o[c[0]]; var x: float = seat[c[1]] + n.get_parent().size.x * 0.0
		var dx: float = x - float(n.get_meta("seat", SEATS[0][c[1]])); n.set_meta("seat", x)
		var goal: float = float(n.get_meta("goal", n.position.x)) + dx; n.set_meta("goal", goal)
		if move and n.visible and not is_zero_approx(n.position.x - goal): root.create_tween().tween_property(n, "position:x", goal, 0.2)
		else: n.position.x = goal
	_refresh()

func _refresh() -> void:
	if not is_instance_valid(root): return
	if tab != 1: _role_list()
	match tab:
		0, 1, 2: _infor()
		3: _merge()
		4: _costume()
	if tab == 1: _bag()

func _choose(k) -> void:
	p.cur_key = GameData.hkey(k); pick = -1; team = [p.cur_key, null, null]; InfoTip.hide_tip()
	for c in cells: p.show(cells[c], "over", c == p.cur_key); p.show(cells[c], "out", c != p.cur_key)
	match tab:
		0, 1, 2: _infor()
		3: _merge()
		4: _costume()

func _role_list() -> void:
	var par: Control = o["roleContainer"]; var old := par.get_node_or_null("list/table"); var at: int = old.scroll_vertical if old else 0
	var L := _layer(par, "list"); cells = {}
	var sc := p.table(L, Rect2(-164, -530, 330, 510), Vector2(330, 90), p.sort_keys(p.sorted_heroes(0, false)), func(c, k, _i): cells[GameData.hkey(k)] = p.role_cell(c, k, p.key(), Vector2(5, 6)), func(k, _i): _choose(k))
	sc.name = "table"
	if at > 0: L.get_tree().process_frame.connect(func(): if is_instance_valid(sc): sc.scroll_vertical = at, CONNECT_ONE_SHOT)
	p.sort_bar(L, -164, 534, 330, _role_list)

func _costume_pct(h: Dictionary = {}) -> Array:
	var cp: Dictionary = SaveManager.get_costume_stat_pcts(h)
	return [float(cp["att"]), float(cp["def"]), float(cp["hp"]), float(cp["agi"])]

## Bonus of four worn pieces of one set, in percent.
func _suit_pct(h: Dictionary) -> int:
	var eq: Array = h.get("equip", []) if h.get("equip") is Array else []
	if eq.size() < 4 or eq.any(func(e): return not (e is Dictionary)): return 0
	var ac: Dictionary = GameData.accessories.get(int(eq[0]["id"]), {}); var need := Array(str(ac.get("suitId", "")).split("|", false)).map(func(x): return int(x))
	if need.size() < 4 or eq.any(func(e): return not need.has(int(e["id"]))): return 0
	return int({8: 15, 7: 12, 6: 9}.get(int(ac.get("quality", 0)), 0))

func _infor() -> void:
	var k := p.key(); var h := p.hero(k)
	if h.is_empty(): return
	var r := GameData.get_role(int(h["id"])); var q := GameData.hero_rank(h); var col := GameData.get_rank_color(q); var N: Control = o["inforContainer"]
	var fig := _layer(N, "figure", o["powerTF"]); var D := _layer(N, "boxes")
	p.set_text(o, "powerTF", SaveManager.hero_power(h)); p.set_text(o, "lvTF", "Lv.%d" % int(h.get("lv", 1)))
	for t in [["alt", str(r.get("alt", "")) + (" +%d" % int(h["qlv"]) if int(h.get("qlv", 0)) > 0 else "")], ["qualityTF", GameData.get_rank_label(q)], ["zhiziTF", _num(snappedf(GameData.calc_hero_quality(h), 0.1))]]: p.set_text(o, t[0], t[1]); _tint(o[t[0]], col)
	for i in range(4): CCBLoader.set_sprite(o["xx%d" % i], GameData.ui("iicon", "quality_xx_%d" % (q if int(h.get("slv", 0)) % 5 > i else 0)))
	var need := GameData.get_hero_exp_req(int(h.get("lv", 1))); var pct := clampf(float(h.get("rxp", 0)) / need, 0.0, 1.0) if need > 0 else 1.0
	if pct >= 0.06: CCBLoader.place(D, CCBLoader.nine(GameData.ui("iRGB32", "lvse01"), Vector2(120 * pct, 10)), 110, 540, 0, 0.5)
	p.role_stand(fig, h, 0, 350, -1, 1.1)
	var eq: Array = h.get("equip", []) if h.get("equip") is Array else []
	for i in range(4):
		var e = eq[i] if i < eq.size() else null
		if e is Dictionary and int(e.get("id", 0)) > 0:
			var b := p.item_box(D, int(e["id"]), 1, ACC[i].x, ACC[i].y, 64, e, {"have": eq, "buttons": [["shexia", -50, func(): SaveManager.take_off(k, i); _worn()]]})
			if tab == 1: _drag(b, func(at: int): if at >= 0: SaveManager.take_off(k, i, at); _worn())
		else: _area(D, Rect2(ACC[i] - Vector2(40, 40), Vector2(80, 80)), func(): _show_tab(1))
	var st := GameData.calc_hero_stats(h)
	if tab == 2: _train(k, h, st, D); return
	var P: Dictionary = sub["roleProps"]; var cp := _costume_pct(h); var sp := _suit_pct(h)
	for i in range(4):
		p.set_text(P, ["atk", "def", "hp", "agi"][i], int(st[SLOT_NAMES[i]])); var n: String = ["costumeAtk", "costumeDef", "costumeHp", "costumeAgi"][i]
		p.set_text(P, n, "+%s%%" % _num(cp[i] + sp)); p.show(P, n, cp[i] + sp > 0)
	var cn := _layer(P["chakranode1"], "ic"); CCBLoader.place(cn, CCBLoader.sprite(GameData.get_chakra_icon(_chakra(h))), 0, 0)
	for i in range(5): p.skill_box(D, _skill(h, 0, i), 0, i, SPOTS[i].x, SPOTS[i].y, k, {"frame": true, "lock": i == 4 and p.last_skill_locked() and _skill(h, 0, i) == 0, "changed": _refresh})
	p.skill_box(D, _skill(h, 1, 0), 1, 0, 170, 160, k, {"frame": true}); p.skill_box(D, _skill(h, 2, 0), 2, 0, 170, 70, k, {"frame": true})

func _worn() -> void:
	_infor(); v.refresh_hud()
	if tab == 1: _bag()

func _skill(h: Dictionary, cat: int, i: int) -> int:
	var s = h.get("skill", [])
	return int(s[cat][i]) if s is Array and cat < s.size() and s[cat] is Array and i < s[cat].size() and s[cat][i] != null else 0

func _chakra(h: Dictionary) -> int:
	var c = h.get("chakra", [])
	return int(c[0]) if c is Array and not c.is_empty() else maxi(1, int(str(GameData.get_role(int(h["id"])).get("chakra", "1")).split("|")[0]))

func _chakra_tip() -> void:
	var c := _chakra(p.hero(p.key())); var nm := func(i: int): return p.text(6099 + i)
	InfoTip.open(p, sub["roleProps"]["chakra1"], p.text(6105, [nm.call(c), nm.call(c % 5 + 1), nm.call(5 if c <= 1 else c - 1)]))

func _exp_panel() -> void:
	var N: Control = o["inforContainer"]; var h := p.hero(p.key())
	var sh := Button.new(); sh.flat = true; sh.focus_mode = Control.FOCUS_NONE; sh.size = Vector2(Pages.W, Pages.H); sh.z_index = 20; N.add_child(sh); sh.global_position = Vector2.ZERO; sh.pressed.connect(sh.queue_free)
	var b := CCBLoader.nine(GameData.ui("iRGB32", "RGB32_01"), Vector2(300, 100)); sh.add_child(b); b.global_position = N.global_position + Vector2(-140, -500)
	CCBLoader.place(b, CCBLoader.label("Exp:%d" % int(h.get("rxp", 0)), 20), 10, 70, 0, 0.5); CCBLoader.place(b, CCBLoader.label("Required Exp:%d" % GameData.get_hero_exp_req(int(h.get("lv", 1))), 20), 10, 30, 0, 0.5)

## The portrait pages left/right through the ninjas.
func _swipe(N: Control) -> void:
	var c := Control.new(); c.size = Vector2(200, 150); CCBLoader.place(N, c, 0, 440); var s := {"x": -1.0}
	N.move_child(c, o["powerTF"].get_index()); N.move_child(o["gotoBtn0"], o["acc0"].get_index()) # the glow of the figure lies over this button
	c.gui_input.connect(func(e: InputEvent):
		if not (e is InputEventMouseButton) or e.button_index != MOUSE_BUTTON_LEFT: return
		if e.pressed: s["x"] = e.position.x; return
		var d: float = e.position.x - float(s["x"])
		if absf(d) < 40.0: return
		var ks := p.sort_keys(p.sorted_heroes(0, false)).map(func(k): return GameData.hkey(k)); var i := clampi(ks.find(p.key()) + (1 if d < 0.0 else -1), 0, ks.size() - 1)
		if ks[i] != p.key(): _choose(ks[i]))

# --- equipment bag ---
func _bag() -> void:
	var A: Control = o["accContainer"]; var B := _layer(A, "bag"); var open: int = SaveManager.get_bag_open_slots(1); var at := {}; var top := 0; var fixed := false
	for it in SaveManager.get_items():
		if it is Dictionary and int(it.get("c", 2)) == 1:
			var cur_idx: int = int(it.get("idx", -1))
			if cur_idx < 0 or at.has(cur_idx):
				cur_idx = 0
				while at.has(cur_idx): cur_idx += 1
				it["idx"] = cur_idx
				fixed = true
			at[cur_idx] = it
			top = maxi(top, cur_idx + 1)
	if fixed:
		SaveManager.save_deferred()
	var count := maxi(1, ceili(top / 20.0)); bag = clampi(bag, 1, count)
	for i in range(20):
		var n := (bag - 1) * 20 + i; var x := -129.5 + 83.0 * (i % 4); var y := 488.0 - 83.0 * int(i / 4.0)
		bag_cell(B, x, y, n, at.get(n), open, "slot1", func(it): return {"have": p.hero(p.key()).get("equip", []), "buttons": [["zhuangbei01", 50, func(): _wear(it)], ["chushou", -50, func(): sell(it, _worn)]]}, _bag)
	p.lr_menu(B, -44, 60, bag, count, func(n): bag = n; _bag())
	var sort_names: Array = ["Grade", "Level", "Part", "Name"]
	var sort_lbl: String = "Sort: %s" % str(sort_names[SaveManager.bag_sort_mode % 4])
	p.crane_btn(B, 106, 28, sort_lbl, "neutral", 13, 108, 60, func():
		var nxt: int = (SaveManager.bag_sort_mode + 1) % 4
		SaveManager.tidy_bag(1, nxt)
		bag = 1
		_bag()
		v.toast("Sorted by %s" % str(sort_names[nxt])))

## Drag a piece of equipment. `drop` gets the bag place under it, or -1 when it is let go over the ninja.
func _drag(b: Control, drop: Callable) -> void:
	var g := {"from": null, "img": null}
	b.get_child(-1).gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed: g["from"] = e.global_position; return
			g["from"] = null
			if g["img"] == null: return
			g["img"].queue_free(); g["img"] = null; b.modulate.a = 1.0
			var at: Vector2 = e.global_position; var B: Control = o["accContainer"]; var l := at - B.global_position; var N: Control = o["inforContainer"]
			var col := roundi((l.x + 129.5) / 83.0); var row := roundi((l.y + 488.0) / 83.0)
			if absf(at.x - N.global_position.x) < 278.0: drop.call(-1)
			elif col in range(4) and row in range(5): drop.call((bag - 1) * 20 + row * 4 + col)
		elif e is InputEventMouseMotion and g["from"] != null:
			if g["img"] == null and e.global_position.distance_to(g["from"]) > 12.0:
				InfoTip.hide_tip(); g["img"] = b.duplicate(0); g["img"].z_index = 40; g["img"].mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(g["img"]); b.modulate.a = 0.0
			if g["img"]: g["img"].global_position = e.global_position - b.size / 2.0)

func _wear(it: Dictionary) -> void:
	if int(GameData.accessories.get(int(it["id"]), {}).get("level", 0)) > int(p.hero(p.key()).get("lv", 1)): v.toast(p.text(3029)); return
	SaveManager.wear(p.key(), it); _worn()

## One 73 px place of a bag page: item, empty or locked.
func bag_cell(par: Control, x: float, y: float, n: int, it, open: int, slot: String, tip_opts: Callable, changed: Callable) -> void:
	CCBLoader.place(par, CCBLoader.sprite(GameData.ui("iicon", "bg_item1")), x, y)
	if it is Dictionary:
		var b := p.item_box(par, int(it["id"]), int(it.get("s", 1)), x, y, 64, it, {"make": func(): return tip_opts.call(it)})
		if slot == "slot1" and p.is_open("huoban"):
			_drag(b, func(at: int):
				if at < 0: _wear(it)
				elif at < open: SaveManager.move_item(it, at); _bag())
	elif n >= open:
		CCBLoader.place(par, CCBLoader.sprite(GameData.ui("iicon", "look")), x, y)
		_area(par, Rect2(x - 36, y - 36, 73, 73), func():
			var cnt := n - open + 1; var each := int(GameData.get_const_float("OPEN_SLOT_PRICE", 10.0))
			p.tip(p.text(3017, [each * cnt, cnt]), func():
				if not p.pay("gold", each * cnt): return
				var inv_d: Dictionary = SaveManager.state.get_or_add("inventory", {"slot1": 80, "slot2": 80, "slot3": 80, "cd": 0, "cmpoh": {}})
				inv_d[slot] = n + 1; SaveManager.save(); v.refresh_hud(); changed.call()))

func sell(it: Dictionary, done: Callable) -> void:
	var n := maxi(1, int(it.get("s", 1))) if int(it.get("c", 2)) != 1 else 1; var pr := SaveManager.sell_price(int(it["id"]))
	p.tip(p.text(3094, [n, GameData.get_item(int(it["id"])).get("alt", ""), int(pr[1]) * n]), func(): SaveManager.sell(it, n); v.refresh_hud(); done.call())

# --- training ---
func _train_row(h: Dictionary) -> Dictionary: return GameData.trainings.get(int(GameData.get_role(int(h["id"])).get("quality", 1)), {})

func _train(k: String, h: Dictionary, st: Dictionary, D: Control) -> void:
	var t := _train_row(h); var T: Dictionary = sub["roleTrainProps"]; var R: Dictionary = sub["roleTrain"]; var need := int(t.get("trainItem", 1))
	for i in range(5):
		var id: int = TRAIN_ITEMS[i]; var have := SaveManager.get_item_qty(id)
		var b := p.item_box(D, id, have if have >= need else 0, SPOTS[i].x, SPOTS[i].y, 64, {"id": id, "s": have}, {"pre": func(): pick = i})
		if have < need:
			var l := GameData.make_outline_label("x%d" % have, 14, Color.RED, 3, Color.BLACK); l.size = l.get_minimum_size(); b.add_child(l); l.position = Vector2(60 - l.size.x, 63 - l.size.y)
	var cur: Array = h["props"] if h.get("props") is Array else []; var cap := SaveManager.train_caps(h); var d = h.get("tmptrainprops", []); var wait: bool = d is Array and d.size() >= 4
	for i in range(4):
		p.set_text(T, ["atk", "def", "hp", "agi"][i], int(st[SLOT_NAMES[i]]))
		p.set_text(T, ["trainAtk", "trainDef", "trainHp", "trainAgi"][i], "%d/%d" % [maxi(0, int(cur[i])) if i < cur.size() else 0, int(cap[i])])
		var g: String = ["trainGetAtkTF", "trainGetDefTF", "trainGetHPTF", "trainAgiTF"][i]; p.show(T, g, wait and int(d[i]) != 0)
		if wait: p.set_text(T, g, "%+d" % int(d[i])); T[g].add_theme_color_override("font_color", Color.GREEN if int(d[i]) > 0 else Color.RED)
	for n in ["acceptBtn", "giveupBtn"]: p.show(R, n, wait)
	for n in ["grayBg", "cost", "costSilverImg", "costSilver", "trainBtn"]: p.show(R, n, not wait)
	p.set_text(R, "costSilver", int(t.get("trainSilver", 0)))

func _train_go() -> void:
	if pick < 0: v.toast(p.text(6176)); return
	var t := _train_row(p.hero(p.key())); var id: int = TRAIN_ITEMS[pick]; var need := int(t.get("trainItem", 1))
	if int(SaveManager.get_player().get("silver", 0)) < int(t.get("trainSilver", 0)): v.toast(p.text(6062)); return
	if SaveManager.get_item_qty(id) < need: p.tip(p.text(6172, [need, GameData.get_item(id).get("alt", "")])); return
	SaveManager.train_hero(p.key(), id); v.refresh_hud(); _infor()

# --- merging ---
func _busy(k) -> int:
	var has := func(l) -> bool: return l is Array and l.any(func(x): return x != null and GameData.hkey(x) == GameData.hkey(k))
	if has.call(SaveManager.get_deploy_keys()): return 7119
	if has.call(SaveManager.get_ring_keys()): return 7118
	if has.call(SaveManager.state.get("clan", {}).get("team", [])): return 7121
	return 7120 if has.call(SaveManager.state.get("war", {}).get("team", [])) else 0

func _merge() -> void:
	var M: Control = o["mergeContainer"]; var D := _layer(M, "boxes"); team[0] = p.key()
	for i in range(3):
		p.set_text(o, "mergeName%d" % i, "")
		if team[i] == null: continue
		var h := p.hero(team[i]); var x := -185.0 + 185.0 * i; var b := p.head_box(D, GameData.get_hero_display_xml({"id": h["id"]}), GameData.hero_rank(h), x, 475, 60)
		p.set_text(o, "mergeName%d" % i, str(GameData.get_role(int(h["id"])).get("alt", "")) + (" +%d" % int(h["qlv"]) if int(h.get("qlv", 0)) > 0 else "")); _tint(o["mergeName%d" % i], GameData.get_rank_color(GameData.hero_rank(h)))
		if i > 0: CCBLoader.bind_click(b, _merge_pick.bind(i))
	var h0 := p.hero(team[0]); var q := GameData.hero_rank(h0); var ref: Dictionary = GameData.quality_refs.get(int(GameData.get_role(int(h0["id"])).get("quality", 1)), {}); var top := q >= 8
	for i in range(2):
		for n in ["mergeResultrate%d", "merge_rate_icon%d", "mergeResult%d"]: p.show(o, n % i, not top)
		if top: continue
		var lab := GameData.get_rank_label(q + i); CCBLoader.set_sprite(o["merge_rate_icon%d" % i], GameData.ui("iicon", "quality_merge_" + lab)); CCBLoader.set_sprite(o["mergeResult%d" % i], GameData.ui("iicon", "quality_skill_" + lab))
		var up := int(ref.get("mergeShow", 0)); p.set_text(o, "mergeResultrate%d" % i, "%d%%" % (up if i == 1 else 100 - up)); _tint(o["mergeResultrate%d" % i], GameData.get_rank_color(q + i))
	var gold := int(ref.get("mergeGold", 0))
	p.show(o, "mergeCostSilver", not top); p.show(o, "mergeCostSilverIcon", not top and gold <= 0); p.show(o, "mergeCostGoldIcon", not top and gold > 0); p.set_text(o, "mergeCostSilver", gold if gold > 0 else int(ref.get("mergeSilver", 0)))

## Text id of the rule that keeps the first ninja from merging, 0 when fine.
func _merge_ok() -> bool:
	var h := p.hero(team[0]); var id := 0
	if GameData.hero_rank(h) >= 8: id = 1103
	elif h.get("equip") is Array and h["equip"].any(func(e): return e is Dictionary): id = 1115
	else:
		var pr: Dictionary = SaveManager.state.get("pracInfo", {})
		if int(pr.get("ptype", -1)) != -1:
			for k in team:
				if k != null and GameData.hkey(k) == GameData.hkey(pr.get("hid", 0)): v.toast(p.text(1041, [GameData.get_role(int(p.hero(k)["id"])).get("alt", "")])); return false
		for k in team: if k != null and id == 0: id = _busy(k)
	if id > 0: v.toast(p.text(id))
	return id == 0

func _merge_pick(i: int) -> void:
	if tab != 3 or not _merge_ok(): return
	var q := GameData.hero_rank(p.hero(team[0]))
	var l := p.sorted_heroes(0, false).filter(func(k): return GameData.hero_rank(p.hero(k)) == q and _busy(k) == 0 and not team.any(func(x): return x != null and GameData.hkey(x) == GameData.hkey(k)))
	p.select_role(o["mergeContainer"], -100 - 184, 20, l, null, func(k): team[i] = GameData.hkey(k); _merge())

func _merge_go() -> void:
	if team.any(func(k): return k == null): v.toast(p.text(1104)); return
	if not _merge_ok(): return
	var ref: Dictionary = GameData.quality_refs.get(int(GameData.get_role(int(p.hero(team[0])["id"])).get("quality", 1)), {})
	if int(SaveManager.get_player().get("silver", 0)) < int(ref.get("mergeSilver", 0)): v.toast(p.text(6062)); return
	if not p.afford("gold", int(ref.get("mergeGold", 0))): return
	var r := SaveManager.merge_heroes(team); p.cur_key = r["key"]; team = [r["key"], null, null]; v.refresh_hud(); _refresh()
	p.go("gainNinJa", {"rid": r["rid"]})

# === COSTUMES ===
## Things of the right-hand panel both pages share: preview button and the full picture.
func _costume_static() -> void:
	full = false; p.click(o, "skillReviewBtn", func(): _preview(cid)); p.show(o, "upgradeBtn", false); p.show(o, "costumeBuyBtn", false)
	p.click(o, "adImg", func(): _full(true)); p.click(o, "fullImg", func(): _full(false))

func _full(on: bool) -> void:
	full = on; var B: Control = o["bgContainer"]
	for n in B.get_children():
		if n == o["fullImg"] or not (n is CanvasItem): continue
		if on: n.set_meta("was", n.visible); n.visible = false
		elif n.has_meta("was"): n.visible = n.get_meta("was"); n.remove_meta("was")
	p.show(o, "fullImg", on)

## Picture, bonus, skill and the buy / upgrade button. `rid` = figure, bx/by = place of the button.
func _costume_panel(h: Dictionary, bx: float, by: float, redraw: Callable) -> Control:
	var C: Control = o["costumeContainer"]; var D := _layer(C, "costume"); var c: Dictionary = GameData.costumes.get(cid, {}); var on := not c.is_empty(); var own: bool = SaveManager.state["costume"].has(str(cid)); var S: Dictionary = sub["costmueProps"]
	for n in ["adImg", "skillReviewBtn", "costmueProps", "costumeSplit"]: p.show(o, n, on)
	p.show(o, "costmueTip", not on)
	p.role_stand(D, h, -140, 322, 1, 1.1)
	if not on: return D
	for x in [["adImg", "u"], ["fullImg", "f"]]: _swap(o[x[0]], GameData.get_costume_tex(str(c["xmlfile"]), x[1]))
	var lv := int(SaveManager.state["costume"][str(cid)].get("lv", 1)) if own else 1
	var update_stats := func(cur_lv: int):
		for x in [["atkp", "att"], ["defp", "def"], ["hpp", "hp"], ["agip", "agi"]]:
			p.set_text(S, x[0], "+%s%%" % _num(float(c.get(x[1], 0)) + float(c.get(x[1] + "up", 0)) * (cur_lv - 1)))
	update_stats.call(lv)
	p.skill_box(D, int(c.get("skill", 0)), 1, 0, 60, 350, "", {"arrow": false})
	var cost := lv * 150 if own else GameData.get_costume_gold_price(cid)
	var bw: float = 196.0 if own else 176.0
	var bh: float = 38.0 if own else 40.0
	var btn_ref: Array = [null, null]
	p.crane_btn(D, bw, bh, "Upgrade Lv.%d (%dg)" % [lv + 1, cost] if own else "Buy (%dg)" % cost, "active" if own else "gold", 15 if own else 17, bx, by, func():
		var cur_lv: int = int(SaveManager.state["costume"][str(cid)].get("lv", 1)) if own else 1
		var cur_cost: int = cur_lv * 150 if own else GameData.get_costume_gold_price(cid)
		if not p.afford("gold", cur_cost): return
		if own:
			SaveManager.upgrade_costume(cid)
			var new_lv: int = int(SaveManager.state["costume"][str(cid)].get("lv", 1))
			update_stats.call(new_lv)
			if btn_ref[1] is Label and btn_ref[0] is Control:
				var ul: Label = btn_ref[1]
				var ub: Control = btn_ref[0]
				ul.text = "Upgrade Lv.%d (%dg)" % [new_lv + 1, new_lv * 150]
				ul.size = ul.get_minimum_size()
				CCBLoader.place(ub, ul, bw / 2.0, bh / 2.0 + 1.0)
			v.refresh_hud_fast()
		else:
			SaveManager.buy_costume(cid)
			v.refresh_hud()
			redraw.call())
	if own and D.get_child_count() > 0:
		var ub_n: Node = D.get_child(D.get_child_count() - 1)
		if ub_n is Control:
			btn_ref[0] = ub_n
			for ch in ub_n.get_children():
				if ch is Label:
					btn_ref[1] = ch
					break
	return D

func _swap(n: Control, tex: Texture2D) -> void:
	if tex == null: return
	CCBLoader.set_sprite(n, tex); var c := n.position + n.size / 2.0; n.size = tex.get_size(); n.position = c - n.size / 2.0; n.pivot_offset = n.size / 2.0
	for b in n.get_children(): if b is Button: b.size = n.size

func _costume() -> void:
	var h := p.hero(p.key()); cid = 0
	for c in GameData.costumes.keys(): if cid == 0 and Array(str(GameData.costumes[c].get("role", "")).split("|")).has(str(int(h["id"]))): cid = int(c)
	var f := h.duplicate(); f["costume"] = cid
	_costume_panel(f, 0, 82, func(): _refresh())
	var own: bool = cid > 0 and SaveManager.state["costume"].has(str(cid)); var on: bool = own and int(h.get("costume", 0)) == cid
	p.show(o, "costumeEquipBtn", own and not on); p.show(o, "costmueUnequipBtn", on); p.show(o, "costmueEquipTip", on); p.show(o, "costmueUnequipTip", own and not on)
	for n in ["costumeEquipBtn", "costmueUnequipBtn"]: o[n].move_to_front()

func open_costume(a = null) -> void:
	var res := p.ccb(Pages.VIEW, "costume", "scene/CostumeScene", Vector2.ZERO, func(): open_costume(cid), 0.0)
	root = res["root"]; o = res["outlets"]; sub = res["sub_outlets"]; tab = -1
	var ids := GameData.costumes.keys(); ids.sort()
	cid = int(a) if a != null and GameData.costumes.has(int(a)) else (cid if GameData.costumes.has(cid) else int(ids[0]))
	p.click(o, "closeBtn", func(): p.close(Pages.VIEW)); _costume_static(); cells = {}
	var draw := func(self_ref: Callable):
		_costume_panel({"id": int(str(GameData.costumes[cid]["role"]).split("|")[0]), "costume": cid}, -140, 258, func(): self_ref.call(self_ref))
	draw.call(draw)
	var L := _layer(o["costumeListContainer"], "list")
	p.table(L, Rect2(-164, -570, 330, 550), Vector2(330, 90), ids, func(c, id, _i):
		var q: Dictionary = p.cell_ccb(c, "scene/SelectCostumeBox", Vector2(5, 5))["outlets"]; _swap(q["costumeImg"], GameData.get_costume_tex(str(GameData.costumes[id]["xmlfile"]), "m")); cells[id] = q; p.show(q, "over", id == cid); p.show(q, "out", id != cid)
	, func(id, _i):
		cid = id; draw.call(draw)
		for k in cells: p.show(cells[k], "over", k == cid); p.show(cells[k], "out", k != cid))

## Costume forecast prompt: offline mode has no scheduled server event, so show the official empty-event text.
func open_costume_forecast(_a = null) -> void:
	var res := p.ccb(Pages.PROMPT, "costumeForecasts", "scene/CostumeForecast", Vector2(640, 320))
	var fo: Dictionary = res["outlets"]
	var froot: Control = res["root"]
	p.click(fo, "closeBtn", func(): p.close(Pages.PROMPT))
	p.show(fo, "costumeBuyBtn", false)
	p.show(fo, "skillReviewBtn", false)
	if fo.has("forecastImg") and fo["forecastImg"] is Control:
		(fo["forecastImg"] as Control).modulate = Color(0.25, 0.25, 0.25, 0.72)
	var msg: Label = GameData.make_outline_label(p.text(6083), 24, Color.WHITE, 4, Color(0.06, 0.04, 0.02))
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	msg.size = Vector2(760, 140)
	msg.position = Vector2(-380, -70)
	msg.z_index = 20
	froot.add_child(msg)

## Endless demonstration of the costume's skill, ended with "skip".
func _preview(c: int) -> void:
	var m: Dictionary = GameData.costumes[c]; var rid := int(str(m["role"]).split("|")[0]); var from: String = "huoban" if p.is_open("huoban") else "costume"
	v.start_animated_battle(str(GameData.get_role(rid).get("alt", "")), [{"id": rid, "lv": 1}], {}, "shulin", func(_w): v.close_all_overlays(); p.go(from, {"tab": 4} if from == "huoban" else c),
		{"preview": true, "squad": [], "heroes": [{"id": rid, "lv": 2, "costume": c, "skill": [[], [], []]}]})

# === SKILL SCROLLS ===
## arg = Callable(result of SaveManager.roll_scroll_skill)
func open_scrolls(study = null) -> void:
	var res := p.ccb(Pages.CONTENT, "skillItemPanel", "scene/SkillItemPanel", Vector2(640, 320), Callable(), 200 / 255.0); var s: Dictionary = res["outlets"]; var R: Control = res["root"]
	p.set_text(s, "tipTF", p.text(6003)); p.click(s, "closeBtn", func(): p.close(Pages.CONTENT))
	var l: Array = GameData.items.values().filter(func(i): return int(i.get("category", 0)) in [12, 13]); var n := {}
	for i in l: n[int(i["id"])] = SaveManager.get_item_qty(int(i["id"]))
	l.sort_custom(func(a, b): return n[int(a["id"])] > n[int(b["id"])] if n[int(a["id"])] != n[int(b["id"])] else int(a["id"]) < int(b["id"]))
	var rows: Array = range(ceili(l.size() / 5.0))
	p.table(R, Rect2(-410, -150, 820, 400), Vector2(820, 200), rows, func(c, r, _i):
		for i in range(5):
			if r * 5 + i >= l.size(): break
			var it: Dictionary = l[r * 5 + i]; var id := int(it["id"]); var have: int = n[id]; var need := maxi(1, int(it.get("snum", 1))); var b := Control.new(); CCBLoader.place(c, b, 90 + 160 * i, 100)
			var q: Dictionary = p.cell_ccb(b, "scene/SkillItemBox")["outlets"]
			p.set_text(q, "altTF", it.get("alt", "")); p.set_text(q, "countTF", "%d/%d" % [have, need]); p.show(q, "btn", have >= need); p.show(q, "btn0", have < need)
			p.item_box(b, id, 1, 0, 44, 83)
			p.click(q, "btn", func():
				p.close(Pages.CONTENT)
				var rr := SaveManager.roll_scroll_skill(p.key(), id)
				if study is Callable: study.call(rr)
				elif bool(rr.get("ok", false)): p.go("gainSKill", {"id": rr["sid"]}) if not bool(rr.get("replace", false)) else p.go("sKillReplaceNew", {"id": rr["sid"]})))

# === SKILL RESULT WINDOWS ===
func _done(a) -> void:
	p.close(Pages.VIEW); v.refresh_hud()
	var cb = a.get("done") if a is Dictionary else null
	if cb is Callable and cb.is_valid(): cb.call()

func _skill_text(sid: int) -> String:
	var s := GameData.get_skill(sid); var ch: Array = Array(str(s.get("chakra", "")).split("|", false)).map(func(c): return p.text(6099 + int(c)) if int(c) in range(1, 6) else "None")
	return "%s%s\n%s%s%s%s" % [p.text(3148), s.get("alt", ""), "%s: %s\n" % [p.text(3133), ", ".join(ch)] if not ch.is_empty() else "", "%s%s\n" % [p.text(3147), s["descDmg"]] if str(s.get("descDmg", "")) != "" else "", p.text(3149), s.get("desc", "")]

func _card(par: Control, sid: int, x: float, y: float) -> void:
	var res := p.cell_ccb(par, "scene/SkillShowInfor", Vector2(x, y)); var s: Dictionary = res["outlets"]; var q := int(GameData.get_skill(sid).get("quality", 1))
	p.set_text(s, "titleTF", ""); p.set_text(s, "pingjiatxt", "Quality:"); p.set_text(s, "qualityTF", GameData.get_rank_label(q)); _tint(s["qualityTF"], GameData.get_rank_color(q)); p.set_text(s, "txtTF", _skill_text(sid))
	p.skill_box(res["root"], sid, 0, -1, 0, 128, "", {"frame": true})

func _result(page: String, path: String, sid: int) -> Dictionary:
	var res := p.ccb(Pages.VIEW, page, path, Vector2(640, 320)); var g := _layer(res["root"], "glitter"); p.glitter(g, Vector2.ZERO)
	if not GameData.skills.has(sid): push_warning("%s without a skill" % page)
	return res

## {id, done}
func open_gain_skill(a = null) -> void:
	var d: Dictionary = a if a is Dictionary else {"id": 1125}; var res := _result("gainSKill", "scene/GainSKill", int(d["id"]))
	_card(res["root"], int(d["id"]), 0, -20); p.click(res["outlets"], "okBtn", _done.bind(d)); res["outlets"]["okBtn"].move_to_front()

## {id: new skill, old: worn skill, done}
func open_replace(a = null) -> void:
	var d: Dictionary = a if a is Dictionary else {"id": 1125, "old": 1130}; var res := _result("sKillReplace", "scene/SKillReplace", int(d["id"])); var R: Control = res["root"]; var s: Dictionary = res["outlets"]
	_card(R, int(d["id"]), -230, -20); _card(R, int(d["old"]), 230, -10); CCBLoader.place(R, CCBLoader.sprite(GameData.ui("iicon", "jiantou3")), 0, -20)
	for b in ["okBtn", "closeBtn"]: s[b].move_to_front()
	p.click(s, "okBtn", func(): SaveManager.replace_pending_skill(0); _done(d))
	p.click(s, "closeBtn", func(): SaveManager.giveup_pending_skill(false); _done(d))

## {id: new skill, done}: choose which worn ninjutsu it replaces, or turn it into skill points
func open_replace_new(a = null) -> void:
	var d: Dictionary = a if a is Dictionary else {"id": 1125}; var sid := int(d["id"]); var res := _result("sKillReplaceNew", "scene/SKillReplaceNew", sid); var R: Control = res["root"]; var s: Dictionary = res["outlets"]
	p.set_text(s, "infoTF", p.text(6011)); p.click(s, "giveupBtn", func(): v.toast(SaveManager.giveup_pending_skill(true)); _done(d))
	var c := p.cell_ccb(R, "scene/SkillShowInfor1", Vector2(-220, -20)); p.set_text(c["outlets"], "txtTF", _skill_text(sid)); p.skill_box(c["root"], sid, 0, -1, -100, 85, "", {"frame": true})
	var k := p.key(); var h := p.hero(k); var x0 := -290.0 + (70.0 if p.last_skill_locked() else 0.0)
	for i in range(5):
		var w := _skill(h, 0, i)
		if w <= 0: continue
		p.skill_box(R, w, 0, i, x0 + 140 * i, -150, k, {"frame": true, "arrow": false}); CCBLoader.place(R, CCBLoader.label(str(GameData.get_skill(w).get("alt", "")), 14, Color.BLACK, true), x0 + 140 * i, -80)
		var b := CCBLoader.sprite(GameData.ui("ibutton", "btnReplace")); CCBLoader.place(R, b, x0 + 140 * i, -220); CCBLoader.bind_click(b, func(): SaveManager.replace_pending_skill(i); _done(d))

## {id, idx, type, key, on_close}: a skill got a star
func open_star_up(a = null) -> void:
	var d: Dictionary = a if a is Dictionary else {"id": 1125, "idx": 0, "key": p.key()}; var sid := int(d["id"]); var res := _result("gainUpSKill", "scene/GainUpSKill", sid); var R: Control = res["root"]
	p.skill_box(R, sid, 0, int(d["idx"]), -150, 85, str(d.get("key", p.key())), {"frame": true, "arrow": false})
	var s := GameData.get_skill(sid); var dmg := str(s.get("descDmg", ""))
	if dmg.contains("%"):
		var i := GameData.get_skill_upgrade_info(sid, SaveManager.get_hero_skill_star(str(d.get("key", p.key())), 0, int(d["idx"]))); var n := int(dmg.split("%")[0]) + 4 * (4 * (int(i["eff_q"]) - int(s.get("quality", 1))) + int(i["stars"]))
		CCBLoader.place(R, CCBLoader.label("%s%s\n%d%%→%d%%%s" % [p.text(3148), s.get("alt", ""), n - 4, n, dmg.split("%")[1]], 28, Color.BLACK, true), -90, 120, 0, 1)
	res["outlets"]["okBtn"].move_to_front(); p.click(res["outlets"], "okBtn", _done.bind({"done": d.get("on_close")}))

# === EXP ITEMS (RoleLevelUp) ===
## Window over the bag: every tap on a ninja uses one of the items; holding repeats.
func open_exp(it: Dictionary, done: Callable) -> void:
	var sh := ColorRect.new(); sh.color = Color(0, 0, 0, 0); sh.size = Vector2(Pages.W, Pages.H); sh.z_index = 30; p.host[Pages.VIEW].add_child(sh)
	var pan := CCBLoader.nine(GameData.ui("iRGB32", "RGB_FF_05"), Vector2(664, 480)); sh.add_child(pan); pan.position = Vector2(308, 80)
	CCBLoader.place(pan, CCBLoader.sprite(GameData.ui("iicon", "jiantou-up")), 332, 440); var dn := CCBLoader.sprite(GameData.ui("iicon", "jiantou-up")); dn.flip_v = true; CCBLoader.place(pan, dn, 332, 40)
	var xb := CCBLoader.sprite(GameData.ui("ibutton", "X")); CCBLoader.place(pan, xb, 624, 510, 0, 1); CCBLoader.bind_click(xb, func(): sh.queue_free(); done.call())
	var id := int(it["id"]); var fill := {}
	fill["f"] = func():
		var L := _layer(pan, "list"); L.size = pan.size; var ks := p.sort_keys(p.sorted_heroes(0, false)); var rows: Array = range(ceili(ks.size() / 2.0))
		p.table(L, Rect2(24, 480 - 55 - 330, 620, 330), Vector2(620, 85), rows, func(c, r, _i):
			for j in range(2):
				if r * 2 + j < ks.size(): _exp_cell(c, GameData.hkey(ks[r * 2 + j]), 310 * j, id))
		p.sort_bar(L, 24, 389, 620, fill["f"])
	fill["f"].call()

func _exp_cell(c: Control, k: String, x: float, id: int) -> void:
	var par := Control.new(); par.size = Vector2(308, 78); par.mouse_filter = Control.MOUSE_FILTER_PASS; par.position = Vector2(x, 3.5); c.add_child(par)
	var s: Dictionary = p.cell_ccb(par, "scene/RoleUpListBox")["outlets"]; var box := {"n": null}
	var draw := func():
		var h := p.hero(k); var lv := int(h.get("lv", 1)); var q := GameData.hero_rank(h); var need := GameData.get_hero_exp_req(lv); var cur := int(h.get("rxp", 0)); var cap: bool = lv >= p.lv() and (need <= 0 or cur >= need)
		p.set_text(s, "nameTF", GameData.get_role(int(h["id"])).get("alt", "")); s["nameTF"].add_theme_color_override("font_color", GameData.get_rank_color(q))
		p.set_text(s, "lvTF", "Lv.%d" % lv); p.set_text(s, "num", ""); p.show(s, "touch2", cap); p.show(s, "lab_exp", cap); p.show(s, "image_up", false)
		p.show(s, "label_exp_grade", false); p.show(s, "image_level", true); var bar: Control = s["image_level"]; bar.pivot_offset = Vector2(0, bar.size.y / 2.0); bar.scale.x = clampf(float(cur) / need, 0.001, 1.0) if need > 0 else 1.0
		if box["n"] == null: box["n"] = p.hero_head(par, h, 45, 39, 60, k)
	draw.call()
	var btn := Button.new(); btn.flat = true; btn.focus_mode = Control.FOCUS_NONE; btn.size = par.size; btn.mouse_filter = Control.MOUSE_FILTER_PASS; par.add_child(btn)
	var tm := Timer.new(); tm.wait_time = 0.15; btn.add_child(tm); var st := {"held": false}
	var use := func():
		if SaveManager.get_item_qty(id) <= 0: tm.stop(); v.toast("Item not enough"); return
		var rr := SaveManager.use_exp_item_on_hero(k, id, 1)
		if not bool(rr.get("ok", true)): tm.stop(); v.toast(str(rr.get("msg", ""))); return
		GameData.play_sfx("click"); draw.call()
	tm.timeout.connect(func(): st["held"] = true; use.call())
	btn.button_down.connect(func(): st["held"] = false; tm.start(0.5); tm.wait_time = 0.15)
	btn.button_up.connect(tm.stop); btn.mouse_exited.connect(tm.stop)
	btn.pressed.connect(func(): if not st["held"]: use.call())
