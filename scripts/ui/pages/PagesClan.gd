extends RefCounted
## Clan (Juntuan): list, create, main, army, war and their prompts.
## The offline web server answers none of the clan calls (its pages stay on the spinner), so the clan lives in the save
## and the other clans are built from the bot list.
var p: Pages
var v
const TITLES := ["", "Leader", "Captain", "Officer", "Member", "Corporal", "Member", "Trainee"]
const QUALITY := ["D", "C", "B", "A", "S", "SS", "SSS"]
const NAMES := ["Akatsuki", "Uchiha", "Senju", "Hyuga", "Uzumaki", "Kaguya", "Aburame", "Inuzuka", "Nara"]
const WAR_START := 20 * 3600 + 1800
const WAR_LEN := 1800

func _init(pages_) -> void: p = pages_; v = pages_.v

func pages() -> Dictionary:
	return {"juntuan": [Pages.VIEW, open_list], "juntuanMain": [Pages.VIEW, open_main], "juntuanArmy": [Pages.VIEW, open_army],
		"juntuanWar": [Pages.VIEW, open_war], "JuntuanWarSceneNoOpen": [Pages.VIEW, open_war_closed], "JuntuanWarPvp": [Pages.CONTENT, open_pvp],
		"createJuntuan": [Pages.TIP, open_create], "viewJuntuanInfo": [Pages.TIP, open_info], "changeJuntuanInfo": [Pages.TIP, open_settings],
		"JuntuanDonate": [Pages.TIP, open_donate], "JuntuanWarLog": [Pages.TIP, open_log], "JuntuanUpdateTip": [Pages.TIP, open_level_up],
		"strongholdNinjaInfo": [Pages.TIP, open_ninja]}

# === DATA ===
func clan() -> Dictionary: return SaveManager.state.get_or_add("clan", {})
func _table(n: String) -> Array: return GameData._read_json_array("res://data/tables/%s.json" % n)
func guild(l: int) -> Dictionary: var t: Array = _table("Guild"); return t[clampi(l, 1, t.size()) - 1]
func bases(l: int) -> Array: return Array(str(guild(l)["armyposition"]).split("|")).map(func(x): return int(x))

func _bot(i: int, title: int) -> Dictionary:
	var b: Array = Pages.BOTS[i % Pages.BOTS.size()]; var l := clampi(p.lv() - 3 - i, 15, 100)
	return {"name": b[0], "title": title, "lv": l, "power": l * 1480 + i * 137, "role": b[1], "qlv": b[2], "num": 1, "contribution": l * (9 - i % 9), "time": i * 5400}

func others() -> Array:
	var out := []
	for i in range(NAMES.size()):
		var l := clampi(6 - i / 2, 1, 6); var g := guild(l); var b := _bot(i, 1)
		out.append({"name": NAMES[i], "commander": b["name"], "level": l, "cur": int(g["maxnumber"]) - 3 - i, "max": int(g["maxnumber"]), "joinLevel": maxi(15, 60 - i * 5), "power": 2600000 - i * 260000, "wealth": 90000 - i * 9500, "intro": p.text(6119)})
	return out

func _ranked() -> Array:
	var l := others(); var c := clan()
	if not c.is_empty(): l.append({"name": c["name"], "commander": c["leader"], "level": int(c["lv"]), "cur": c["members"].size(), "max": int(guild(int(c["lv"]))["maxnumber"]), "joinLevel": int(c["joinLevel"]), "power": _clan_power(), "wealth": int(c["wealth"]), "intro": c["intro"]})
	l.sort_custom(func(a, b): return a["power"] > b["power"])
	for i in range(l.size()): l[i]["ranking"] = i + 1
	return l

func _me() -> Dictionary:
	for m in clan().get("members", []):
		if m.get("me", false): return m
	return {}

func _sync_me() -> void:
	var m := _me(); if m.is_empty(): return
	m["name"] = str(SaveManager.get_player().get("name", "")); m["lv"] = p.lv(); m["power"] = SaveManager.get_total_cp(); m["num"] = clan()["army"].size(); m["time"] = 0

func _clan_power() -> int: _sync_me(); return clan()["members"].reduce(func(a, m): return a + int(m["power"]), 0)
func title() -> int: return int(_me().get("title", 7))

func _found(nm: String, leader: String, my_title: int, l: int, wealth: int, join_lv: int, intro: String, crew: Array) -> void:
	SaveManager.state["clan"] = {"name": nm, "leader": leader, "lv": l, "wealth": wealth, "joinLevel": join_lv, "intro": intro, "announ": "", "sendquality": 1, "sendlevel": 5,
		"members": [{"me": true, "title": my_title, "contribution": 0, "role": 1}] + crew, "army": [], "bases": {}, "log": [], "wins": 0,
		"reqs": [_bot(9, 6), _bot(10, 6), _bot(11, 6)] if my_title == 1 else []}
	SaveManager.state.erase("clan_applied"); _sync_me(); SaveManager.save()

## Every ninja the clan can field: [{own, key|null, hero}]
func army() -> Array:
	var c := clan(); var out := []; var bots := 0
	c["army"] = c["army"].filter(func(k): return not p.hero(k).is_empty())
	for k in c["army"]: out.append({"id": "me|%s" % GameData.hkey(k), "own": _me()["name"], "key": k, "hero": p.hero(k), "power": SaveManager.hero_power(p.hero(k))})
	for m in c["members"]:
		if m.get("me", false) or bots >= 24: continue
		bots += 1; out.append({"id": str(m["name"]), "own": m["name"], "key": null, "hero": {"id": m["role"], "lv": m["lv"], "qlv": m["qlv"], "slv": 0}, "power": int(m["power"]) / 3})
	return out

func _toggle(o: Dictionary, on: String, tabs: Array) -> void:
	for t in tabs: p.show(o, t + "_0", t != on); p.show(o, t + "_1", t == on)

# === LIST ===
func open_list(a = null) -> void:
	var from_main: bool = a is Dictionary and a.get("fromJuntuanMain", false)
	if not clan().is_empty() and not from_main: open_main(); return
	var applied: Array = SaveManager.state.get("clan_applied", [])
	if not applied.is_empty() and clan().is_empty() and not from_main:
		# the chosen clan has answered by the time the page is opened again
		for c in others():
			if c["name"] == applied[0]: _found(c["name"], c["commander"], 4, c["level"], c["wealth"], c["joinLevel"], c["intro"], range(9).map(func(i): return _bot(i, [1, 2, 3][i] if i < 3 else 4))); open_main(); return
	_list({"view": 0, "page": 1, "find": ""})

func _list(s: Dictionary) -> void:
	var res := p.ccb(Pages.VIEW, "juntuan", "scene/JuntuanScene", Vector2.ZERO, func(): _list(s)); var o: Dictionary = res["outlets"]; var joined := not clan().is_empty()
	var view := int(s["view"]); var other := "searchTab" if joined else "joinTab"
	for t in ["rankingTab", "joinTab", "searchTab"]: p.show(o, t + "_0", (t == "rankingTab" and view != 0) or (t == other and view == 0)); p.show(o, t + "_1", (t == "rankingTab" and view == 0) or (t == other and view != 0))
	p.show(o, "createBtn", not joined); p.show(o, "myJuntuanBtn", joined)
	var bg: Control = o["listBG"]; var top := bg.position.y; bg.size = Vector2(860, 355 if view == 0 else 305); bg.position.y = top
	p.show(o, "searchInputLayer", view != 0); p.show(o, "searchBtn", view != 0)
	var rows := _ranked(); var per := 7 if view == 0 else 6
	if view == 1: rows = rows.filter(func(r): return r["cur"] < r["max"])
	if view == 2: rows = rows.filter(func(r): return s["find"] != "" and str(r["name"]).to_lower().contains(str(s["find"]).to_lower()))
	if view == 2 and rows.is_empty(): v.toast(p.text(6124))
	var pg := clampi(int(s["page"]), 1, maxi(1, ceili(rows.size() / float(per)))); var applied: Array = SaveManager.state.get_or_add("clan_applied", [])
	for i in range(1, 8):
		var idx := (pg - 1) * per + i - 1; var on := i <= per and idx < rows.size(); p.show(o, "listCell%d" % i, on)
		if not on: continue
		var r: Dictionary = rows[idx]; var icon: String = {1: "firstIcon", 2: "secondIcon", 3: "thirdIcon"}.get(i, "")
		p.set_text(o, "rankingText%d" % i, r["ranking"]); p.show(o, "rankingText%d" % i, icon == "" or r["ranking"] != i); if icon != "": p.show(o, icon, r["ranking"] == i)
		for kv in [["nameText", r["name"]], ["leaderNameText", r["commander"]], ["levelText", r["level"]], ["capText", "%d / %d" % [r["cur"], r["max"]]], ["reqLevelText", r["joinLevel"]], ["bpText", r["power"]]]: p.set_text(o, "%s%d" % [kv[0], i], kv[1])
		var ap := applied.has(r["name"]); p.show(o, "applyBtn%d" % i, not joined and not ap); p.show(o, "cancelBtn%d" % i, not joined and ap)
		p.click(o, "applyBtn%d" % i, func(): _apply(r, true); _list(s)); p.click(o, "cancelBtn%d" % i, func(): _apply(r, false); _list(s))
		p.click(o, "viewBtn%d" % i, func(): open_info({"row": r, "done": func(): _list(s)}))
	if view != 0:
		var e := _box(o["searchInputLayer"], 0, 0, 290, 42, "", 6); e.text = str(s["find"])
		var find := func(): _list({"view": 2, "page": 1, "find": e.text.strip_edges()})
		p.click(o, "searchBtn", find); e.text_submitted.connect(func(_t): find.call())
	if view == 0 or not rows.is_empty(): p.show(o, "lrLayer", true); p.lr_menu(o["lrLayer"], 0, 0, pg, ceili(rows.size() / float(per)), func(n): s["page"] = n; _list(s))
	p.click(o, "closeBtn", func(): p.close(Pages.VIEW)); p.click(o, "helpBtn", func(): p.go("JuntuanHelp"))
	p.click(o, "rankingTab_0", func(): _list({"view": 0, "page": 1, "find": ""})); p.click(o, "joinTab_0", func(): _list({"view": 1, "page": 1, "find": ""})); p.click(o, "searchTab_0", func(): _list({"view": 2, "page": 1, "find": ""}))
	p.click(o, "createBtn", func():
		if p.lv() < 40: v.toast(p.text(7046, [40]))
		else: open_create())
	p.click(o, "myJuntuanBtn", func(): open_main())

func _apply(r: Dictionary, on: bool) -> void:
	var l: Array = SaveManager.state.get_or_add("clan_applied", [])
	if on and p.lv() < int(r["joinLevel"]): v.toast(p.text(7045)); return
	if on: l.append(r["name"])
	else: l.erase(r["name"])
	SaveManager.save()

func open_info(a = null) -> void:
	var r: Dictionary = a["row"] if a is Dictionary and a.has("row") else _ranked()[0]
	var res := p.ccb(Pages.TIP, "viewJuntuanInfo", "scene/JuntuanIntroScene", Vector2(350, 30), Callable(), 0.002); var o: Dictionary = res["outlets"]
	for kv in [["nameLabel", r["name"]], ["leaderNameLabel", r["commander"]], ["rankingLabel", r["ranking"]], ["levelLabel", r["level"]], ["capacityLabel", "%d / %d" % [r["cur"], r["max"]]], ["reqLevelLabel", r["joinLevel"]], ["powerLabel", r["power"]], ["wealthLabel", r["wealth"]], ["introLabel", r["intro"]]]: p.set_text(o, kv[0], kv[1])
	var ap: bool = SaveManager.state.get("clan_applied", []).has(r["name"]); var free := clan().is_empty(); p.show(o, "applyBtn", free and not ap); p.show(o, "cancelBtn", free and ap)
	var leave := func(): p.close(Pages.TIP); if a is Dictionary and a.has("done"): a["done"].call()
	p.click(o, "applyBtn", func(): _apply(r, true); leave.call()); p.click(o, "cancelBtn", func(): _apply(r, false); leave.call()); p.click(o, "closeBtn", func(): p.close(Pages.TIP))

func open_create(_a = null) -> void:
	var res := p.ccb(Pages.TIP, "createJuntuan", "scene/JuntuanChuangjianScene", Vector2(350, 30), Callable(), 0.002); var o: Dictionary = res["outlets"]
	p.set_text(o, "reqTextLabel", p.text(6161, [1000000, 500])); p.set_text(o, "levelReqTextLabel", p.text(6162)); p.set_text(o, "detailsLabel", "")
	var nm := p.edit_box(o["IntroLayer"], 0, 0, 275, 40, "", 8); var lv_e := _box(o["LevelReqInpt"], 0, 0, 120, 40, "", 3); lv_e.text = "15"; var txt := _area(o["DetailsLayer"], 400, 180, p.text(6119))
	p.click(o, "closeBtn", func(): p.close(Pages.TIP))
	p.click(o, "createBtn", func():
		var n := nm.text.replace("'", "").replace(" ", ""); var pl := SaveManager.get_player()
		if n == "": v.toast(p.text(6163)); return
		if int(pl.get("silver", 0)) < 1000000: v.toast(p.text(6120, [1000000])); return
		if int(pl.get("gold", 0)) < 500: v.toast(p.text(6121, [500])); return
		pl["silver"] = int(pl["silver"]) - 1000000; pl["gold"] = int(pl["gold"]) - 500
		_found(n, str(pl.get("name", "")), 1, 1, 0, clampi(int(lv_e.text), 15, 100), txt.text, []); v.refresh_hud(); p.close(Pages.TIP); open_main())

## Edit box without its own frame: the layouts already draw one.
func _box(parent: Control, x: float, y: float, w: float, h: float, hint := "", max_len := 0) -> LineEdit:
	var e := p.edit_box(parent, x, y, w, h, hint, max_len); e.add_theme_font_size_override("font_size", 17); _plain(e); return e

func _plain(e: Control) -> void:
	var sb := StyleBoxEmpty.new(); sb.content_margin_left = 10; sb.content_margin_top = 6
	for k in ["normal", "focus", "read_only"]: e.add_theme_stylebox_override(k, sb)

func _area(parent: Control, w: float, h: float, t: String) -> TextEdit:
	var e := TextEdit.new(); e.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY; e.text = t; e.size = Vector2(w, h)
	_plain(e)
	e.add_theme_font_size_override("font_size", 17); e.add_theme_color_override("font_color", Color.BLACK); e.add_theme_color_override("caret_color", Color.BLACK)
	e.text_changed.connect(func(): if e.text.length() > 80: e.text = e.text.left(80))
	return CCBLoader.place(parent, e, 0, 0, 0, 0)

# === MAIN ===
func open_main(a = null) -> void:
	if clan().is_empty(): _list({"view": 0, "page": 1, "find": ""}); return
	var view := int(a) if a != null else 0; var c := clan(); _sync_me(); var t := title(); var g := guild(int(c["lv"]))
	if t > 3: view = 0
	var res := p.ccb(Pages.VIEW, "juntuanMain", "scene/JuntuanMainScene", Vector2.ZERO, func(): open_main(view)); var o: Dictionary = res["outlets"]; var h: Control = p.host[Pages.VIEW]
	_toggle(o, "juntuanTab" if view == 0 else "applyShenheTab", ["juntuanTab", "armyTab", "applyShenheTab"]); if t > 3: p.show(o, "applyShenheTab_0", false)
	for k in ["titleLabel", "contributionLabel", "offlineLabel", "memberlevel", "Member_power", "Sendnum", "Send_power", "line_1", "line_2", "line_3", "line_4", "line_5", "line_6", "line_0"]: p.show(o, k, view == 0)
	for k in ["powerLabel", "reqTimeLabel", "line_7"]: p.show(o, k, view == 1)
	p.show(o, "settingsBtn", t <= 2); p.show(o, "quitBtn", t != 1); p.show(o, "dismantleBtn", t == 1); p.show(o, "upgradeBtn", t < 4); p.show(o, "juntuan_rename", t == 1); p.show(o, "act_war", _war_open())
	var rank := 0
	for r in _ranked(): if r["name"] == c["name"]: rank = r["ranking"]
	for kv in [["nameLabel", c["name"]], ["rankingLabel", rank], ["capacityLabel", "%d / %d" % [c["members"].size(), int(g["maxnumber"])]], ["reqLevelLabel", int(c["joinLevel"])], ["levelLabel", int(c["lv"])], ["wealthLabel", int(c["wealth"])], ["win_count", int(c["wins"])], ["announcementLabel", c["announ"]]]: p.set_text(o, kv[0], kv[1])
	var rows: Array = c["members"].duplicate() if view == 0 else c["reqs"].duplicate()
	if view == 0: rows.sort_custom(func(x, y): return int(x["title"]) < int(y["title"]) if int(x["title"]) != int(y["title"]) else int(x["lv"]) > int(y["lv"]))
	p.table(h, Rect2(210, 640 - 54 - 310, 860, 310), Vector2(860, 48), rows, func(cell, m, _i):
		var co: Dictionary = p.cell_ccb(cell, "scene/JuntuanMemberCell")["outlets"]
		p.set_text(co, "Name", m["name"])
		for k in ["titleLabel", "LevelLabel", "Member_power", "Sendnum", "Send_power", "contributionLabel", "offlineLabel", "line_0", "line_1", "line_2", "line_3", "line_4", "line_5", "line_6"]: p.show(co, k, view == 0)
		for k in ["powerLabel", "reqTimeLabel", "accBtn1", "rejBtn1", "line_7"]: p.show(co, k, view == 1)
		if view == 1:
			p.set_text(co, "powerLabel", int(m["power"])); p.set_text(co, "reqTimeLabel", _ago(int(m["time"])))
			p.click(co, "accBtn1", func():
				if c["members"].size() >= int(g["maxnumber"]): v.toast(p.text(7017, [c["name"]])); return
				c["reqs"].erase(m); c["members"].append(m); SaveManager.save(); open_main(1))
			p.click(co, "rejBtn1", func(): c["reqs"].erase(m); SaveManager.save(); open_main(1))
			return
		var sent := army().filter(func(x): return x["own"] == m["name"])
		for kv in [["titleLabel", TITLES[int(m["title"])]], ["LevelLabel", int(m["lv"])], ["Member_power", int(m["power"])], ["Sendnum", sent.size()], ["Send_power", sent.reduce(func(s, x): return s + int(x["power"]), 0)], ["contributionLabel", int(m["contribution"])], ["offlineLabel", _ago(int(m["time"]))]]: p.set_text(co, kv[0], kv[1])
	, func(m, i): if view == 0 and not m.get("me", false): _member_tip(h, m, 640 - (276 + 48 * i)))
	p.click(o, "closeBtn", func(): p.close(Pages.VIEW)); p.click(o, "helpBtn", func(): p.go("JuntuanMainHelp")); p.click(o, "btn_log", func(): open_log())
	p.click(o, "juntuanTab_0", func(): open_main(0)); p.click(o, "applyShenheTab_0", func(): open_main(1)); p.click(o, "armyTab_0", func(): open_army()); p.click(o, "warTab_0", func(): _war_tab())
	p.click(o, "settingsBtn", func(): open_settings()); p.click(o, "donateBtn", func(): open_donate()); p.click(o, "othersBtn", func(): open_list({"fromJuntuanMain": true}))
	p.click(o, "juntuan_shop", func(): p.go("shopping", 5)); p.click(o, "juntuan_rename", func(): p.go("rename", 2))
	var gone := func(): SaveManager.state.erase("clan"); SaveManager.save(); p.close(Pages.VIEW)
	p.click(o, "quitBtn", func(): p.tip(p.text(7015), gone)); p.click(o, "dismantleBtn", func(): p.tip(p.text(7014), func(): v.toast(p.text(7012)); gone.call()))
	p.click(o, "upgradeBtn", func():
		if int(c["lv"]) >= _table("Guild").size(): v.toast(p.text(7078)); return
		var need := int(str(g["upgrade"]).split("|")[1])
		p.tip(p.text(7016, [need]), func():
			if int(c["wealth"]) < need: v.toast(p.text(7010)); return
			c["wealth"] = int(c["wealth"]) - need; c["lv"] = int(c["lv"]) + 1; SaveManager.save(); open_main(view); open_level_up(int(c["lv"]))))

func _ago(s: int) -> String:
	for u in [[60, 0, ""], [3600, 60, " m"], [86400, 3600, " h"], [604800, 86400, " d"], [2592000, 604800, " w"]]:
		if s == 0: return "Online"
		if s < u[0]: return "<1m" if u[1] == 0 else "%d%s" % [s / u[1], u[2]]
	return ">1month"

## JuntuanMemberTip: 410x324 card next to the tapped row.
func _member_tip(h: Control, m: Dictionary, y: float) -> void:
	var shield := Button.new(); shield.flat = true; shield.focus_mode = Control.FOCUS_NONE; shield.size = Vector2(1280, 640); h.add_child(shield); shield.pressed.connect(shield.queue_free)
	var c := Control.new(); c.size = Vector2(430, 344); c.mouse_filter = Control.MOUSE_FILTER_STOP; shield.add_child(c); CCBLoader.place(shield, c, 680 + 130, minf(y, 230), 0, 0)
	var bg := NinePatchRect.new(); bg.texture = GameData.ui("iRGB32", "RGB32_01"); for k in ["left", "right", "top", "bottom"]: bg.set("patch_margin_" + k, 14)
	bg.size = Vector2(410, 324); CCBLoader.place(c, bg, 10, 10, 0, 0); p.role_stand(c, {"id": m["role"], "qlv": m.get("qlv", 0)}, 90, 150)
	var yel := Color8(243, 221, 25); var rank := 1 + Pages.BOTS.map(func(b): return b[0]).find(m["name"])
	for r in [[m["name"], 300, 24, yel], [p.text(6153, [int(m["lv"])]), 265, 18, Color.WHITE], [p.text(6182, [rank]), 240, 18, Color.WHITE], [p.text(7020, [TITLES[int(m["title"])]]), 215, 18, Color.WHITE], [p.text(2114), 175, 18, yel]]: CCBLoader.place(c, CCBLoader.label(str(r[0]), r[2], r[3], r[1] == 175), 170, r[1], 0, 0.5)
	CCBLoader.place(c, CCBLoader.label(str(int(m["power"])), 18, Color8(46, 198, 74), true), 300, 175, 0, 0.5)
	var ln := ColorRect.new(); ln.color = Color8(143, 136, 143, 150); ln.size = Vector2(350, 2); CCBLoader.place(c, ln, 30, 100, 0, 0)
	var t := title(); var mt := int(m["title"]); var cl := clan(); var btn := func(tex: String, x: float, by: float, cb: Callable): var b := p.pic(tex); CCBLoader.place(c, b, x, by, 0.5 if x == 365 else 0.0, 0.5 if x == 365 else 0.0); CCBLoader.bind_click(b, cb)
	var redo := func(): SaveManager.save(); open_main(0)
	btn.call("ui/ibutton/fri_playerInfo", 80, 20, func(): p.go("inforUser", {"name": m["name"], "lv": m["lv"], "rank": rank, "cp": m["power"], "heros": [{"id": m["role"], "lv": m["lv"], "qlv": m["qlv"]}]}))
	btn.call("ui/ibutton/fri_letter", 240, 20, func(): p.go("letter", {"name": m["name"]})); btn.call("ui/ibutton/x_close", 365, 304, shield.queue_free)
	if t <= 2 and t < mt - (1 if t == 2 else 0) and mt > 2: btn.call("ui_loose/ijuntuan/btn_promotion", 325, 240, func():
		var to := mini(mt, 4) - 1; var cap := int(str(guild(int(cl["lv"]))["jobnumber"]).split("|")[to - 1])
		if cl["members"].filter(func(x): return int(x["title"]) == to).size() >= cap: v.toast(p.text(7017, [TITLES[to]])); return
		m["title"] = to; redo.call())
	if t <= 2 and t < mt and mt < 4: btn.call("ui_loose/ijuntuan/btn_demotion", 325, 190, func(): m["title"] = mt + 1; redo.call())
	if t <= 2 and t < mt: btn.call("ui_loose/ijuntuan/btn_fire", 280, 110, func(): p.tip(p.text(7022), func(): cl["members"].erase(m); redo.call()))
	if not SaveManager.state.get("friends", []).any(func(x): return x is Dictionary and x["name"] == m["name"]):
		btn.call("ui/ibutton/fri_add", 150, 110, func(): SaveManager.state.get_or_add("friends", []).append({"name": m["name"], "lv": m["lv"], "id": m["role"], "qlv": m.get("qlv", 0), "cp": m["power"], "rank": rank, "clan": cl["name"]}); redo.call())

func open_settings(_a = null) -> void:
	var c := clan(); if c.is_empty(): return
	var res := p.ccb(Pages.TIP, "changeJuntuanInfo", "scene/JuntuanShezhiScene", Vector2.ZERO, Callable(), 0.002); var o: Dictionary = res["outlets"]
	p.set_text(o, "announcementLabel", ""); p.set_text(o, "introLabel", ""); var an := _area(o["announcementLayer"], 500, 100, str(c["announ"])); var it := _area(o["introLayer"], 500, 100, str(c["intro"]))
	var s := {"juntuanlevel": int(c["joinLevel"]), "quality": int(c["sendquality"]) - 1, "level": int(c["sendlevel"])}
	var show := func():
		p.set_text(o, "levelReqTextInput", s["juntuanlevel"]); p.set_text(o, "lab_quality", QUALITY[s["quality"]]); p.set_text(o, "lab_level", s["level"])
		p.show(o, "juntuanlevel_jian", s["juntuanlevel"] > 5); p.show(o, "quality_jian", s["quality"] > 0); p.show(o, "level_jian", s["level"] > 5)
	for k in s:
		var st := 1 if k == "quality" else 5; var lo := 0 if k == "quality" else 5; var hi := 6 if k == "quality" else 100
		p.click(o, k + "_jia", func(): s[k] = mini(hi, s[k] + st); show.call()); p.click(o, k + "_jian", func(): s[k] = maxi(lo, s[k] - st); show.call())
	show.call()
	p.click(o, "closeBtn", func(): p.close(Pages.TIP))
	p.click(o, "changeBtn", func(): c.merge({"announ": an.text, "intro": it.text, "joinLevel": s["juntuanlevel"], "sendquality": s["quality"] + 1, "sendlevel": s["level"]}, true); SaveManager.save(); p.close(Pages.TIP); open_main())

func open_donate(_a = null) -> void:
	var c := clan(); if c.is_empty(): return
	var res := p.ccb(Pages.TIP, "JuntuanDonate", "scene/JuntuanDonateScene", Vector2(590, 270), Callable(), 0.002); var o: Dictionary = res["outlets"]; var pl := SaveManager.get_player()
	var unit := int(GameData.get_const_float("DONATE_WEALTH_SILVER", 10000)); var n := [0]; var e := p.edit_box(o["goldInpt"], 0, 0, 120, 40, "", 8); e.text = "0"
	var a_l := CCBLoader.label("", 19); var c_l := CCBLoader.label("", 19); CCBLoader.place(o["addWealthTxt"], a_l, 0, 0, 0, 0); CCBLoader.place(o["getContributionTxt"], c_l, 0, 0, 0, 0)
	var show := func():
		var w := str(5 * maxi(0, int(e.text)) + int(n[0])); a_l.text = w; c_l.text = w; p.set_text(o, "lab_silver", unit * int(n[0]))
		p.show(o, "btn_jian", n[0] > 0); p.show(o, "btn_jia", unit * (int(n[0]) + 1) <= int(pl.get("silver", 0)))
	show.call(); e.text_changed.connect(func(_t): show.call())
	p.click(o, "btn_jia", func(): n[0] += 1; show.call()); p.click(o, "btn_jian", func(): n[0] = maxi(0, n[0] - 1); show.call()); p.click(o, "closeBtn", func(): p.close(Pages.TIP))
	p.click(o, "okBtn", func():
		var gold := maxi(0, int(e.text)); var add := 5 * gold + int(n[0])
		if gold > int(pl.get("gold", 0)): p.tip(p.text(6062)); return
		if add <= 0: return
		pl["gold"] = int(pl["gold"]) - gold; pl["silver"] = int(pl["silver"]) - unit * int(n[0]); c["wealth"] = mini(int(c["wealth"]) + add, int(guild(int(c["lv"]))["maxmoney"])); var m := _me(); m["contribution"] = int(m["contribution"]) + add
		pl["contribution"] = int(pl.get("contribution", 0)) + add; SaveManager.save(); v.refresh_hud(); p.close(Pages.TIP); open_main(); v.toast(p.text(7011)))

func open_level_up(a = null) -> void:
	var l := maxi(2, int(a) if a != null else 2); var res := p.ccb(Pages.TIP, "JuntuanUpdateTip", "scene/JuntuanLevelUpdate", Vector2.ZERO, Callable(), 0.002); var o: Dictionary = res["outlets"]
	for i in range(4): p.set_text(o, "t%d" % i, p.text(7097 + i))
	for i in range(2): var g := guild(l - 1 + i); p.set_text(o, "lv%d" % i, l - 1 + i); p.set_text(o, "member%d" % i, int(g["maxnumber"])); p.set_text(o, "rLv%d" % i, int(g["guildarmy"])); p.set_text(o, "base%d" % i, bases(l - 1 + i).size())
	p.click(o, "okBtn", func(): p.close(Pages.TIP))

# === ARMY ===
func open_army(a = null) -> void:
	if clan().is_empty(): open_list(); return
	var s: Dictionary = a if a is Dictionary else {"mine": false, "page": 1}; var c := clan(); var res := p.ccb(Pages.VIEW, "juntuanArmy", "scene/JuntuanArmyScene", Vector2.ZERO, func(): open_army(s)); var o: Dictionary = res["outlets"]; var subs: Dictionary = res["sub_outlets"]
	var all := army(); var list := all.filter(func(x): return x["key"] != null) if s["mine"] else all; var top := maxi(1, ceili(list.size() / 8.0)); var pg := clampi(int(s["page"]), 1, top)
	p.show(o, "applyShenheTab_0", title() < 4); p.show(o, "act_war", _war_open()); p.show(o, "btn_mysend", not s["mine"]); p.show(o, "btn_allsend", s["mine"])
	for k in ["btn_last", "btn_next", "floor"]: p.show(o, k, top > 1)
	p.set_text(o, "lab_page", "%d/%d" % [pg, top]); p.set_text(o, "role_count", p.text(7079, [list.size()])); p.set_text(o, "role_demand", p.text(7080, [QUALITY[int(c["sendquality"]) - 1], int(c["sendlevel"])]))
	for i in range(8):
		var idx := (pg - 1) * 8 + i; var box: Control = o["role_%d" % i]; box.visible = idx < list.size(); if not box.visible: continue
		var x: Dictionary = list[idx]; var so: Dictionary = subs["role_%d" % i].duplicate(); so.merge(subs.get("role_%d/roleInfo" % i, {})); var mine: bool = x["key"] != null
		p.set_text(so, "ownBaseLbl", x["own"]); p.show(so, "viewBtn", title() < 3 or mine); _hero_cell(box, so, x)
		p.click(so, "viewBtn", func(): _withdraw(x); open_army(s)); p.click(so, "floor", func(): open_ninja(x))
	p.click(o, "closeBtn", func(): p.close(Pages.VIEW)); p.click(o, "btn_log", func(): open_log()); p.click(o, "juntuanTab_0", func(): open_main(0)); p.click(o, "applyShenheTab_0", func(): open_main(1)); p.click(o, "warTab_0", func(): _war_tab())
	p.click(o, "btn_mysend", func(): open_army({"mine": true, "page": 1})); p.click(o, "btn_allsend", func(): open_army({"mine": false, "page": 1}))
	p.click(o, "btn_last", func(): open_army({"mine": s["mine"], "page": maxi(1, pg - 1)})); p.click(o, "btn_next", func(): open_army({"mine": s["mine"], "page": mini(top, pg + 1)}))
	p.click(o, "sendRoleBtn", func():
		if c["army"].size() >= int(guild(int(c["lv"]))["guildarmy"]): v.toast(p.text(7073)); return
		var busy: Array = SaveManager.get_deploy_keys().map(func(k): return GameData.hkey(k)) + c["army"].map(func(k): return GameData.hkey(k))
		var keys := p.sorted_heroes(int(c["sendlevel"]), false).filter(func(k): return not busy.has(GameData.hkey(k)) and int(GameData.get_role(int(p.hero(k)["id"])).get("quality", 1)) >= int(c["sendquality"]))
		p.select_role(p.host[Pages.VIEW], 452, 35, keys, null, func(k): c["army"].append(k); SaveManager.save(); open_army(s)))

func _hero_cell(box: Control, so: Dictionary, x: Dictionary) -> void:
	var h: Dictionary = x["hero"]; var col := GameData.get_rank_color(GameData.hero_rank(h)); p.hero_head(box, h, 45, 39, 60)
	p.set_text(so, "nameTF", str(GameData.get_role(int(h["id"])).get("alt", ""))); p.set_text(so, "zhiziTF", GameData.calc_hero_quality(h)); p.set_text(so, "lvTF", "Lv.%d" % int(h["lv"])); p.set_text(so, "powerTF", int(x["power"]))
	for k in ["nameTF", "zhiziTF"]: if so.has(k): so[k].add_theme_color_override("font_color", col)

func _withdraw(x: Dictionary) -> void:
	var c := clan()
	if x["key"] != null: c["army"].erase(x["key"])
	for b in c["bases"]: c["bases"][b].erase(x["id"])
	SaveManager.save(); v.toast(p.text(7009))

func open_ninja(a = null) -> void:
	var x: Dictionary = a if a is Dictionary else (army()[0] if not clan().is_empty() and not army().is_empty() else {}); if x.is_empty(): return
	p.go("inforUser", {"name": x["own"], "lv": x["hero"]["lv"], "rank": 0, "cp": x["power"], "heros": [x["hero"]]})

# === WAR ===
func _day() -> int: var t := Time.get_time_dict_from_system(); return t["hour"] * 3600 + t["minute"] * 60 + t["second"]
func _war_open() -> bool: return _day() >= WAR_START and _day() < WAR_START + WAR_LEN and str(clan().get("war", {}).get("done", "")) != Time.get_date_string_from_system()
func _war_tab() -> void:
	if _war_open(): open_war()
	else: open_war_closed()

func _clock(l: Label, until: int) -> void:
	var t := Timer.new(); t.autostart = true; l.add_child(t); var f := func(): var s := posmod(until - _day(), 86400); l.text = "%02d:%02d:%02d" % [s / 3600, s / 60 % 60, s % 60]
	t.timeout.connect(f); f.call()

func _base_heads(so: Dictionary, open: Array, who: Callable, tap: Callable) -> void:
	for i in range(1, 22):
		p.set_text(so, "StrongholdLabel%d" % i, p.text(7023 + i)); p.show(so, "isLocked%d" % i, not open.has(i)); if not open.has(i): continue
		var h = who.call(i); var box: Control = so["stronghold%d" % i]
		if h != null and not h.is_empty(): CCBLoader.place(box, CCBLoader.sprite(GameData.get_head_tex(str(GameData.get_role(int(h["id"])).get("xmlfile", ""))), 0.85), 35, 35)
		CCBLoader.bind_click(box, func(): tap.call(i))

func _in_base(i: int) -> Array:
	var ids: Array = clan()["bases"].get(str(i), []); var all := army(); var out := []
	for id in ids: for x in all: if x["id"] == id: out.append(x)
	return out

func open_war_closed(_a = null) -> void:
	if clan().is_empty(): open_list(); return
	var c := clan(); var res := p.ccb(Pages.VIEW, "JuntuanWarSceneNoOpen", "scene/JuntuanWarSceneNoOpen", Vector2.ZERO, open_war_closed); var o: Dictionary = res["outlets"]; var so: Dictionary = res["sub_outlets"]["strongholdScene"]; var h: Control = p.host[Pages.VIEW]
	p.show(o, "applyShenheTab_0", title() < 4); var tv: Control = o["tableView"]; p.set_text(o, "lab_rules", "")
	var sc := ScrollContainer.new(); sc.size = Vector2(400, 230); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER; h.add_child(sc); sc.global_position = tv.global_position
	var rl: Label = o["lab_rules"]; var lb := CCBLoader.label(p.text(7051), rl.get_theme_font_size("font_size"), rl.get_theme_color("font_color"), false, 400); lb.custom_minimum_size = Vector2(400, 0); sc.add_child(lb)
	var gw: Dictionary = _table("GuildWar")[int(c["lv"]) - 1]
	for kv in [["win", "winrewarditem"], ["lose", "loserewarditem"], ["ping", "drawrewarditem"]]:
		var l := Pages.rewards(gw.get(kv[1], ""))
		for i in range(mini(4, l.size())): var b: Control = o["image_%s_%d" % [kv[0], i + 1]]; p.item_box(b.get_parent(), l[i][0], int(l[i][1]), (b.get_meta("cocos_pos") as Vector2).x + 35, (b.get_meta("cocos_pos") as Vector2).y + 35, 70); b.visible = false
	_base_heads(so, bases(int(c["lv"])), func(i): var l := _in_base(i); return l[0]["hero"] if not l.is_empty() else null, func(i): _ninjas(h, o, i))
	_clock(o["lab_times"], WAR_START)
	p.click(o, "closeBtn", func(): p.close(Pages.VIEW)); p.click(o, "helpBtn", func(): p.go("JuntuanWarHelp")); p.click(o, "btn_log", func(): open_log())
	p.click(o, "juntuanTab_0", func(): open_main(0)); p.click(o, "applyShenheTab_0", func(): open_main(1)); p.click(o, "armyTab_0", func(): open_army())

## StrongholdNinjas: the three seats of one base.
func _ninjas(h: Control, o: Dictionary, i: int) -> void:
	var shield := Button.new(); shield.flat = true; shield.focus_mode = Control.FOCUS_NONE; shield.size = Vector2(1280, 640); h.add_child(shield); shield.pressed.connect(shield.queue_free)
	var box: Control = Control.new(); box.size = Vector2(400, 180); box.mouse_filter = Control.MOUSE_FILTER_STOP; shield.add_child(box)
	var at: Vector2 = (o["strongholdScene"] as Control).global_position; at = Vector2(at.x + 215, 0)
	box.position = Vector2(clampf(at.x + 60, 0, 860), 230 if i in [1, 2, 3, 4, 14, 15] else 330)
	var no: Dictionary = p.cell_ccb(box, "scene/StrongholdNinjas")["outlets"]; var l := _in_base(i); var c := clan()
	p.set_text(no, "currentStrongholdLabel", p.text(7023 + i)); p.set_text(no, "battlePowerLabel", p.text(7081, [l.reduce(func(s, x): return s + int(x["power"]), 0)]))
	for k in range(3):
		if k < l.size(): CCBLoader.place(no["ninja%d" % k], CCBLoader.sprite(GameData.get_head_tex(str(GameData.get_role(int(l[k]["hero"]["id"])).get("xmlfile", ""))), 0.9), 35, 35)
		var b: Control = no["chooseBtn%d" % k]; if title() > 3 or k > l.size(): b.modulate = Color(0.5, 0.5, 0.5); continue
		CCBLoader.bind_click(b, func(): _pick(h, func(x):
			var ids: Array = c["bases"].get_or_add(str(i), [])
			var was: bool = k < ids.size() and ids[k] == x["id"]
			for q in c["bases"]: c["bases"][q].erase(x["id"])
			if not was: ids.insert(mini(k, ids.size()), x["id"]); if ids.size() > 3: ids.resize(3)
			SaveManager.save(); open_war_closed()))

func _pick(h: Control, on: Callable, pg := 1) -> void:
	var shield := ColorRect.new(); shield.color = Color(0, 0, 0, 0.67); shield.size = Vector2(1280, 640); shield.mouse_filter = Control.MOUSE_FILTER_STOP; h.add_child(shield)
	var box := Control.new(); box.size = Vector2(700, 480); shield.add_child(box); CCBLoader.place(shield, box, 240, 70, 0, 0); var res := p.cell_ccb(box, "scene/JuntuanNoOpenSelectRoles"); var o: Dictionary = res["outlets"]; var subs: Dictionary = res["sub_outlets"]
	var l := army(); var top := maxi(1, ceili(l.size() / 8.0)); for k in ["btn_left", "btn_right", "img_bg"]: p.show(o, k, top > 1)
	p.set_text(o, "lab_cpag", "%d/%d" % [pg, top])
	for i in range(8):
		var idx := (pg - 1) * 8 + i; var c: Control = o["role_%d" % i]; c.visible = idx < l.size(); if not c.visible: continue
		_hero_cell(c, subs["role_%d" % i], l[idx]); p.set_text(subs["role_%d" % i], "ownBaseLbl", l[idx]["own"]); p.click(subs["role_%d" % i], "floor", func(): on.call(l[idx]))
	p.click(o, "btn_close", shield.queue_free); p.click(o, "btn_left", func(): shield.queue_free(); _pick(h, on, maxi(1, pg - 1))); p.click(o, "btn_right", func(): shield.queue_free(); _pick(h, on, mini(top, pg + 1)))

func _war() -> Dictionary:
	var c := clan(); var today := Time.get_date_string_from_system(); var w: Dictionary = c.get_or_add("war", {})
	if w.get("day", "") != today:
		var i := (Time.get_date_dict_from_system()["day"] as int) % NAMES.size(); var foe := {}
		for b in bases(int(c["lv"])): foe[str(b)] = range(3).map(func(k): var m := _bot(b * 3 + k, 4); return {"id": m["role"], "lv": m["lv"], "qlv": m["qlv"], "slv": 0})
		w.clear(); w.merge({"day": today, "enemy": NAMES[i], "foe": foe, "me": 0, "them": 0, "mine": 0, "team": [], "hp": {}})
	return w

func open_war(_a = null) -> void:
	if clan().is_empty(): open_list(); return
	var c := clan(); var w := _war(); var res := p.ccb(Pages.VIEW, "juntuanWar", "scene/JuntuanWarScene", Vector2.ZERO, open_war); var o: Dictionary = res["outlets"]; var subs: Dictionary = res["sub_outlets"]; var open := bases(int(c["lv"]))
	p.show(o, "applyShenheTab_0", title() < 4); p.set_text(o, "enemyscore", "score:%d" % int(w["them"])); p.set_text(o, "myscore", "score:%d" % int(w["me"])); p.set_text(o, "EnemyTeamName", w["enemy"]); p.set_text(o, "MyTeamName", c["name"]); p.set_text(o, "lab_score", "Individual scores:%d" % int(w["mine"]))
	_base_heads(subs["mystronghold"], open, func(i): var l := _in_base(i); return l[0]["hero"] if not l.is_empty() else null, func(_i): pass)
	_base_heads(subs["enemystronghold"], open, func(i): var l: Array = w["foe"].get(str(i), []); return l[0] if not l.is_empty() else null, func(i):
		# the main base (21) opens once a front base has fallen
		if i == open.max() and int(w["mine"]) == 0: v.toast(p.text(7049)); return
		if (w["foe"].get(str(i), []) as Array).is_empty(): v.toast(p.text(7052)); return
		open_pvp(i))
	for i in range(1, 22): subs["enemystronghold"]["strongholdkuang%d" % i].modulate = Color8(255, 60, 60)
	for i in open:
		subs["mystronghold"]["StrongholdLabel%d" % i].add_theme_color_override("font_color", Color8(46, 198, 74)); subs["enemystronghold"]["StrongholdLabel%d" % i].add_theme_color_override("font_color", Color8(46, 198, 74) if (w["foe"].get(str(i), []) as Array).is_empty() else Color8(255, 60, 60))
	_clock(o["overtime"], WAR_START + WAR_LEN)
	p.click(o, "closeBtn", func(): p.close(Pages.VIEW)); p.click(o, "helpBtn", func(): p.go("JuntuanWarHelp")); p.click(o, "btn_log", func(): open_log())
	p.click(o, "juntuanTab_0", func(): open_main(0)); p.click(o, "applyShenheTab_0", func(): open_main(1)); p.click(o, "armyTab_0", func(): open_army())

func open_pvp(a = null) -> void:
	if clan().is_empty(): return
	var c := clan(); var w := _war(); var base := int(a) if a != null else int(bases(int(c["lv"]))[0]); var foes: Array = w["foe"].get(str(base), [])
	var res := p.ccb(Pages.CONTENT, "JuntuanWarPvp", "scene/RanshaoZhanDuiCCB", Vector2(640, 320), func(): open_pvp(base), 200.0 / 255.0); var o: Dictionary = res["outlets"]; var h: Control = p.host[Pages.CONTENT]
	p.set_text(o, "alt0", SaveManager.get_player().get("name", "")); p.set_text(o, "alt1", str(w["enemy"]) + p.text(6265)); p.set_text(o, "nameTF", p.text(7023 + base)); p.show(o, "cancelBtn", false); p.show(o, "btn_close", true)
	var team: Array = w["team"]; var keys := p.sorted_heroes(int(c["sendlevel"]), false)
	var hp := func(k): return float(w["hp"].get(GameData.hkey(k), 1.0))
	for i in range(3):
		var b: Control = o["xuanzheBtn%d" % i]; var at: Vector2 = b.get_meta("cocos_pos"); var y := 320 + at.y + b.size.y / 2.0 + 10; var fx: float = (o["xuanzheBtn%d" % (2 - i)].get_meta("cocos_pos") as Vector2).x
		p.squad_role(h, 640 + at.x, y, i, p.hero(team[i]) if i < team.size() else {}, 0.8, hp.call(team[i]) if i < team.size() else -1.0); p.squad_role(h, 640 - fx, y, i, foes[i] if i < foes.size() else {}, 0.8, 1.0 if i < foes.size() else -1.0)
		if i > team.size(): b.modulate = Color(0.5, 0.5, 0.5); continue
		p.click(o, "xuanzheBtn%d" % i, func(): p.select_role(h, 740, 35, keys, team[i] if i < team.size() else null, func(k):
			var j := team.map(func(q): return GameData.hkey(q)).find(GameData.hkey(k))
			if j >= 0 and i < team.size(): team[j] = team[i]; team[i] = k
			elif j < 0 and i < team.size(): team[i] = k
			elif j < 0: team.append(k)
			SaveManager.save(); open_pvp(base), func(k): return hp.call(k) <= 0.0))
	p.click(o, "btn_close", func(): w["team"] = []; p.close(Pages.CONTENT))
	p.click(o, "okBtn", func():
		var go: Array = team.filter(func(k): return hp.call(k) > 0.0)
		if go.is_empty(): v.toast(p.text(7058)); return
		v.start_animated_battle(p.text(7023 + base), foes, {}, "jiaowai", func(_w): open_war(), {"squad": go, "hp0": go.map(hp), "no_retry": true, "over": func(bs, win, _r, _oo, _ret):
			var gw: Dictionary = _table("GuildWar")[int(c["lv"]) - 1]; var pts := int(gw["attackpoint"]) if win else 0; var m := _me()
			if win: w["foe"][str(base)] = []; w["me"] = int(w["me"]) + pts; w["mine"] = int(w["mine"]) + pts
			else: w["them"] = int(w["them"]) + int(gw["defendpoint"])
			var d: Dictionary = bs.get_battle_data()
			for i in range(go.size()): w["hp"][GameData.hkey(go[i])] = clampf(float(d["team0"][i]["curr_hp"]) / maxf(1.0, float(d["team0"][i]["max_hp"])), 0.0, 1.0)
			var add := int(gw["oncewincontribution"] if win else gw["oncelosecontribution"]); m["contribution"] = int(m["contribution"]) + add; var pl := SaveManager.get_player(); pl["contribution"] = int(pl.get("contribution", 0)) + add
			c["log"].push_front({"me": m["name"], "foe": w["enemy"], "win": win, "a": go.map(func(k): return int(p.hero(k)["id"])), "b": foes.map(func(f): return int(f["id"])), "pts": pts, "epts": 0 if win else int(gw["defendpoint"]), "base": base, "at": int(Time.get_unix_time_from_system())}); c["log"].resize(mini(c["log"].size(), 30))
			w["team"] = []
			if w["foe"].values().all(func(x): return x.is_empty()): c["wins"] = int(c["wins"]) + 1; w["done"] = Time.get_date_string_from_system(); p.grant(Pages.rewards(gw["winrewarditem"]).slice(0, 1)); v.toast(p.text(7067))
			SaveManager.save()}))

func open_log(_a = null) -> void:
	var res := p.ccb(Pages.TIP, "JuntuanWarLog", "scene/JuntuanWarLogScene", Vector2.ZERO, Callable(), 200.0 / 255.0); var o: Dictionary = res["outlets"]
	p.table(p.host[Pages.TIP], Rect2(295, 640 - 80 - 470, 690, 470), Vector2(690, 80), clan().get("log", []), func(cell, r, _i):
		var co: Dictionary = p.cell_ccb(cell, "scene/JuntuanWarLogListViewCell")["outlets"]; var win: bool = r["win"]; var grn := Color8(46, 198, 74); var red := Color8(255, 60, 60)
		p.set_text(co, "sorce", "+%dscore" % int(r["pts"]) if int(r["pts"]) > 0 else ""); p.set_text(co, "armysorce", "+%dscore" % int(r["epts"]) if int(r["epts"]) > 0 else ""); p.show(co, "lab_win1", win); p.show(co, "lab_win2", not win)
		p.set_text(co, "Lab_name1", r["me"]); p.set_text(co, "Lab_name2", r["foe"]); co["Lab_name1"].add_theme_color_override("font_color", grn); co["Lab_name2"].add_theme_color_override("font_color", red); co["lab_position"].add_theme_color_override("font_color", red)
		for side in [["image_role", r["a"]], ["image_army_role", r["b"]]]:
			for k in range(3):
				var b: Control = co["%s%d" % [side[0], k + 1]]; b.visible = k < side[1].size(); if not b.visible: continue
				var role := GameData.get_role(int(side[1][k])); p.head_box(b, str(role.get("xmlfile", "")), int(role.get("quality", 1)), b.size.x / 2.0, b.size.y / 2.0, 70)
		var s := int(Time.get_unix_time_from_system()) - int(r["at"]); p.set_text(co, "lab_position", p.text(7023 + int(r["base"]))); p.set_text(co, "lab_time", "now" if s < 60 else ("%d m ago" % ceili(s / 60.0) if s < 3600 else "%d h ago" % ceili(s / 3600.0))))
	p.click(o, "closeBtn", func(): p.close(Pages.TIP))
