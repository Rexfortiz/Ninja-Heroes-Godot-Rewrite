extends RefCounted
## "tujian" (IllustratedHandbook: ninja and skill gallery), "haoyou" (FriendScene), the card of another player (FriendTip) and "inforUser" (InforUserScene).
var p: Pages
var v

func _init(pages_) -> void: p = pages_; v = p.v

func pages() -> Dictionary:
	return {"tujian": [Pages.CONTENT, func(a): open_gallery(int(a) if a != null else 0)], "haoyou": [Pages.VIEW, func(a): open_friends(int(a) if a != null else 0)],
		"inforUser": [Pages.PROMPT, open_user]}

# === GALLERY ===
## Rows from the best rank down: a rank heading, then five entries per row.
static func gallery_rows(skills: bool) -> Array:
	var by := {}; var top := 0
	for r in GameData._read_json_array("res://data/tables/%s.json" % ("Skill" if skills else "Role")):
		var q := int(r.get("quality", 1)); top = maxi(top, q)
		by.get_or_add(q, []).append(int(r["id"]))
	var out := []
	for q in range(top, 0, -1):
		out.append(q)
		var l: Array = by.get(q, [])
		for i in range(0, l.size(), 5): out.append(l.slice(i, i + 5))
	return out

func open_gallery(tab: int) -> void:
	var res := p.ccb(Pages.CONTENT, "tujian", "scene/IllustratedHandbook", Vector2(640, 320), func(): open_gallery(tab)); var o: Dictionary = res["outlets"]
	p.click(o, "closeBtn", func(): p.close(Pages.CONTENT))
	for i in range(2):
		p.show(o, "btn%d_0" % i, i == tab); p.show(o, "btn%d_1" % i, i != tab)
		p.click(o, "btn%d_1" % i, func(): open_gallery(i))
	var seen: Dictionary = SaveManager.gallery()
	p.table(res["root"], Rect2(-300, -250, 650, 500), Vector2(650, 120), gallery_rows(tab == 1), func(c, row, _i):
		if row is int:
			p.cell_ccb(c, "scene/IllustratedHandBox", Vector2(0, 60))
			CCBLoader.place(c, CCBLoader.sprite(GameData.ui("iicon", "q_" + GameData.get_rank_label(row))), 90, 68)
			return
		for k in range(row.size()): _entry(c, int(row[k]), 70.0 + k * 124.0, seen))

func _entry(c: Control, id: int, x: float, seen: Dictionary) -> void:
	var pr := p.prop(id); var known: bool = seen.has(id); var q := int(pr["quality"])
	var tex: Texture2D = pr["tex"] if known else GameData.load_tex("res://assets/skills/morenSkill.png" if pr["type"] == "skill" else "res://assets/heads/silhouette.png")
	var b := Control.new(); b.size = Vector2(84, 84); CCBLoader.place(c, b, x, 70)
	for t in [tex, GameData.get_quality_frame_tex("skill", q)]:
		if t == null: continue
		var i := TextureRect.new(); i.texture = t; i.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; i.size = b.size; i.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(i)
	var at := Control.new(); at.mouse_filter = Control.MOUSE_FILTER_IGNORE; at.position = Vector2(42, 51); b.add_child(at)
	var l := CCBLoader.label(str(pr["alt"]) if known else "?????", 16, GameData.get_rank_color(q), false, 115.0)
	l.max_lines_visible = 1; l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT; l.custom_minimum_size = Vector2.ZERO; l.size = Vector2(115, 18); c.add_child(l); l.position = Vector2(x - 57.5, c.size.y - 28.0)
	if known: CCBLoader.bind_click(b, func(): InfoTip.open(p, at, {"id": id}))

# === FRIENDS ===
## The offline server knows no other players, so the lists only hold the rivals added with their card.
func _list(k: String) -> Array:
	var l: Array = SaveManager.state.get_or_add(k, []); var bad := l.filter(func(x): return not x is Dictionary)
	for x in bad: l.erase(x) # names stored by an older version
	return l

func has(k: String, nm: String) -> bool: return _list(k).any(func(x): return x["name"] == nm)

func _move(d: Dictionary, to: String) -> void:
	for k in ["friends", "blacks"]:
		var l := _list(k)
		for x in l.filter(func(e): return e["name"] == d["name"]): l.erase(x)
		if k == to: l.append(d)
	SaveManager.save()

func open_friends(tab: int, page := 1, found: Array = []) -> void:
	var again := func(): open_friends(tab, page, found)
	var o: Dictionary = p.ccb(Pages.VIEW, "haoyou", "scene/Friend", Vector2.ZERO, again)["outlets"]; var c: Control = o["bgContainer"]
	p.click(o, "closeBtn", func(): p.close(Pages.VIEW))
	var names := ["tab_friend", "tab_black", "tab_search", "tab_refer"]
	for i in range(4):
		p.show(o, names[i], i != tab); p.show(o, names[i] + "_0", i == tab)
		p.click(o, names[i], func(): open_friends(i))
	var list: Array = [_list("friends"), _list("blacks"), found, []][tab]; var count := maxi(1, ceili(list.size() / 15.0)); page = clampi(page, 1, count)
	var ask := tab == 3 or (tab == 2 and list.is_empty())
	p.show(o, "searchLayer", ask); p.show(o, "searchBtn", ask and tab == 2); p.show(o, "referBtn", tab == 3)
	if tab != 2 or not ask: p.lr_menu(c, 0, 42, page, count, func(n): open_friends(tab, n, found))
	var B: Control = o["viewBg"]
	for i in range(mini(15, list.size() - (page - 1) * 15)):
		var d: Dictionary = list[(page - 1) * 15 + i]; var x := 155.0 * (i % 5) + 20.0; var y := 155.0 * (2 - int(i / 5.0)) + 20.0
		var b := Control.new(); b.size = Vector2(130, 130); CCBLoader.place(B, b, x, y, 0, 0); CCBLoader.place(b, CCBLoader.sprite(GameData.ui("iRGB32", "bg_fri_head")), 0, 0, 0, 0)
		CCBLoader.place(b, CCBLoader.sprite(GameData.load_tex("res://assets/dialogues/%s_d.png" % GameData.get_role(int(d["id"])).get("xmlfile", "")), 0.42), 65, -8, 0.5, 0)
		CCBLoader.place(b, CCBLoader.nine(GameData.ui("iRGB32", "bg_fri_name"), Vector2(130, 35)), 2, -8, 0, 0)
		CCBLoader.place(b, CCBLoader.label(str(d["name"]), 18, Color.WHITE, true), 72, 9)
		CCBLoader.bind_click(b, func(): open_player_card(p.host[Pages.VIEW], d, card_x(b.global_position.x), card_y(510.0 - b.global_position.y), again))
	if not ask: return
	var e := p.edit_box(o["searchLayer"], 0, 0, 400, 60, "", 40)
	p.click(o, "searchBtn", func():
		var q := e.text.strip_edges().to_lower(); e.text = ""
		if q == "": return
		var hit := []
		for b in Pages.BOTS: if str(b[0]).to_lower().contains(q): hit.append({"name": b[0], "id": b[1], "qlv": b[2], "lv": p.lv(), "rank": Pages.BOTS.find(b) + 1, "cp": SaveManager.hero_power(rival(b[1], p.lv(), b[2]))})
		if not hit.is_empty(): open_friends(2, 1, hit))
	p.click(o, "referBtn", func(): e.text = ""; v.toast("Please enter your friend name"))

# === OTHER PLAYERS ===
## A ninja of a rival: level and fusion as given, the skills it is born with, no equipment.
static func rival(id: int, l: int, qlv := 0) -> Dictionary:
	var sk := Array(str(GameData.get_role(id).get("skill", "")).split("|", false)).map(func(x): return int(x)).filter(func(x): return GameData.skills.has(x))
	return {"id": id, "lv": l, "qlv": qlv, "slv": 0, "rxp": 0, "equip": [null, null, null, null], "skill": [sk.slice(0, 5), [], []]}

func _team(d: Dictionary) -> Array:
	if d.has("heros"): return (d["heros"] as Array).map(func(h): var r := rival(int(h["id"]), int(h.get("lv", 1)), int(h.get("qlv", 0))); r.merge(h, true); return r)
	var out := [rival(int(d.get("id", 17)), int(d.get("lv", 1)), int(d.get("qlv", 0)))]; var i: int = absi(str(d["name"]).hash())
	while out.size() < 3:
		var b: Array = Pages.BOTS[i % Pages.BOTS.size()]; i += 1
		if not out.any(func(h): return h["id"] == b[1]): out.append(rival(b[1], int(d.get("lv", 1)), b[2]))
	return out

## FriendTip.modifyPos: where the card goes for something tapped at x / y (cocos).
static func card_x(x: float) -> float: return 680.0 if x + 500.0 > 1280.0 else x
static func card_y(y: float) -> float: return 230.0 if y + 394.0 > 640.0 else y

func open_player_card(parent: Control, d: Dictionary, x: float, y: float, changed := Callable()) -> void:
	var sh := Button.new(); sh.flat = true; sh.focus_mode = Control.FOCUS_NONE; sh.size = Vector2(1280, 640); parent.add_child(sh); sh.global_position = Vector2.ZERO; sh.pressed.connect(sh.queue_free)
	var c := Control.new(); c.size = Vector2(400, 344); c.mouse_filter = Control.MOUSE_FILTER_STOP; CCBLoader.place(sh, c, x, y, 0, 0)
	CCBLoader.place(c, CCBLoader.nine(GameData.ui("iRGB32", "RGB32_01"), Vector2(380, 324)), 10, 10, 0, 0)
	p.role_stand(c, {"id": int(d["id"]), "qlv": int(d.get("qlv", 0))}, 80, 140, -1)
	var yel := Color8(243, 221, 25); var cp := int(d.get("cp", 0))
	for r in [[d["name"], 300, 24, yel], [" Lv      %d" % int(d.get("lv", 1)), 265, 18, Color.WHITE], ["%s  %d" % [p.text(2112), int(d.get("rank", 0))], 240, 18, Color.WHITE], [p.text(2113, [d["clan"] if str(d.get("clan", "")) != "" else p.text(6051)]) if not p.is_open("paihangbang") else "", 215, 18, Color.WHITE], [p.text(2114), 175, 18, yel]]:
		CCBLoader.place(c, CCBLoader.label(str(r[0]), r[2], r[3], r[1] == 175), 170, r[1], 0, 0.5)
	CCBLoader.place(c, CCBLoader.label(str(cp), 20, Color8(46, 198, 74), true), 310, 175, 0, 0.5)
	var ln := ColorRect.new(); ln.color = Color8(143, 136, 143, 150); ln.size = Vector2(330, 2); CCBLoader.place(c, ln, 30, 100, 0, 0)
	var btn := func(t: String, bx: float, by: float, a: float, cb: Callable): var b := CCBLoader.sprite(GameData.ui("ibutton", t)); CCBLoader.place(c, b, bx, by, a, a); CCBLoader.bind_click(b, func(): sh.queue_free(); cb.call())
	var move := func(to: String): _move(d, to); if changed.is_valid(): changed.call()
	btn.call("x_close", 365, 304, 0.5, func(): pass)
	btn.call("fri_playerInfo", 80, 20, 0.0, func(): p.go("inforUser", d))
	var nm := str(d["name"]); var black := has("blacks", nm)
	if not black: btn.call("fri_letter", 240, 20, 0.0, func(): p.go("letter", {"name": nm}))
	if nm == str(SaveManager.get_player().get("name", "")): return
	if black: btn.call("fri_readd", 150, 110, 0.0, func(): move.call("friends"))
	elif has("friends", nm):
		btn.call("fri_rm", 150, 110, 0.0, func(): move.call("")); btn.call("fri_black", 270, 110, 0.0, func(): move.call("blacks"))
	else: btn.call("fri_add", 150, 110, 0.0, func(): move.call("friends"))

func open_user(d = null) -> void:
	if not d is Dictionary: d = {"name": "MadaraUchiha", "id": 173, "lv": p.lv()}
	var res := p.ccb(Pages.PROMPT, "inforUser", "scene/InforUserSceneCCB", Vector2(640, 0)); var o: Dictionary = res["outlets"]; var root: Control = res["root"]
	p.set_text(o, "nameTF", d["name"]); p.click(o, "closeBtn", func(): p.close(Pages.PROMPT))
	var I := p.cell_ccb(root, "scene/InforNinJaCCB", Vector2(160, 0)); root.move_child(o["closeBtn"], -1)
	var team := _team(d).slice(0, 3); var cells := []
	var pick := func(i: int):
		for k in range(cells.size()): p.show(cells[k], "over", k == i); p.show(cells[k], "out", k != i)
		_ninja(I, team[i])
	for i in range(team.size()):
		var c := Control.new(); c.size = Vector2(320, 78); CCBLoader.place(root, c, -430, 330 - i * 83, 0, 0)
		cells.append(p.role_cell(c, team[i])); CCBLoader.bind_click(c, func(): pick.call(i))
	pick.call(0)

## InforNinJaScene: figure, equipment, attributes and skills of one ninja of another player.
func _ninja(res: Dictionary, h: Dictionary) -> void:
	var o: Dictionary = res["outlets"]; var root: Control = res["root"]; var r := GameData.get_role(int(h["id"])); var q := GameData.hero_rank(h); var col := GameData.get_rank_color(q)
	for nm in ["figure", "boxes"]:
		var old := root.get_node_or_null(nm)
		if old: root.remove_child(old); old.queue_free()
	var D := Control.new(); D.name = "boxes"; D.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(D); var F := Control.new(); F.name = "figure"; F.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(F); root.move_child(F, o["alt"].get_index())
	p.role_stand(F, h, 0, 350, -1, 1.1)
	for t in [["tf0", 3127], ["tf1", 3128], ["tf3", 3130], ["tf4", 3131], ["tf5", 3133]]: p.set_text(o, t[0], p.text(t[1]))
	for t in [["alt", str(r.get("alt", "")) + (" +%d" % int(h["qlv"]) if int(h.get("qlv", 0)) > 0 else "")], ["qualityTF", GameData.get_rank_label(q)], ["zhiziTF", str(snappedf(GameData.calc_hero_quality(h), 0.1)).trim_suffix(".0")]]:
		p.set_text(o, t[0], t[1]); var l: Label = o[t[0]]; l.add_theme_color_override("font_color", col); l.add_theme_color_override("font_outline_color", Color.WHITE); l.add_theme_constant_override("outline_size", 4)
	p.set_text(o, "powerTF", SaveManager.hero_power(h)); p.set_text(o, "lvTF", "Lv.%d" % int(h["lv"]))
	for i in range(4): CCBLoader.set_sprite(o["xx%d" % i], GameData.ui("iicon", "quality_xx_%d" % (q if int(h.get("slv", 0)) % 5 > i else 0)))
	var need := GameData.get_hero_exp_req(int(h["lv"])); var pct := clampf(float(h.get("rxp", 0)) / need, 0.0, 1.0) if need > 0 else 1.0
	if pct >= 0.06: CCBLoader.place(D, CCBLoader.nine(GameData.ui("iRGB32", "lvse01"), Vector2(120 * pct, 10)), 110, 540, 0, 0.5)
	var st := GameData.calc_hero_stats(h); var eq: Array = h.get("equip", [])
	for i in range(4):
		p.set_text(o, ["attTF", "defTF", "hpTF", "agiTF"][i], int(st[["att", "def", "hp", "agi"][i]]))
		var bg: Control = o[["attBg", "defBg", "hpBg", "agiBg"][i]]
		if not bg.has_meta("tip"): bg.set_meta("tip", true); CCBLoader.bind_click(bg, func(): InfoTip.open(p, bg, p.text(3023 + i)))
		if i < eq.size() and eq[i] is Dictionary: p.item_box(D, int(eq[i]["id"]), 1, [-184, 180, -184, 180][i], [484, 484, 392, 390][i], 64, eq[i], {"have": eq})
	var ch := int(str(r.get("chakra", "1")).split("|")[0])
	CCBLoader.place(D, CCBLoader.sprite(GameData.get_chakra_icon(ch)), 161, 266); CCBLoader.place(D, CCBLoader.sprite(GameData.get_chakra_icon(0)), 229, 266)
	var sk: Array = h.get("skill", []); var at := func(cat: int, i: int) -> int: return int(sk[cat][i]) if cat < sk.size() and sk[cat] is Array and i < sk[cat].size() and sk[cat][i] != null else 0
	for i in range(5): p.skill_box(D, at.call(0, i), 0, i, [-94, 10, -199, -94, 10][i], 166 if i < 2 else 74, "", {"frame": true})
	p.skill_box(D, at.call(1, 0), 1, 0, 172, 166, "", {"frame": true}); p.skill_box(D, at.call(2, 0), 2, 0, 171, 73, "", {"frame": true})
