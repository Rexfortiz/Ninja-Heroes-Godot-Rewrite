extends RefCounted
## Arena (7) with ranking, log, daily reward and market; Battleground (14) with camp, team, ranking and season reward.
var p: Pages
var v
var trun := {} # running battleground match: round, squads, name, res, old_score, old_dan

const DAN := ["genin", "genin", "chuunin", "jounin", "anbu", "sannin", "hokage"]
const KAGE := ["", "syodaime", "nidaime", "sandaime", "yondaime"]
const BRACKET_LV := [0, 1, 30, 40, 50, 60, 80]

func _init(pages_) -> void: p = pages_; v = pages_.v

func pages() -> Dictionary:
	return {
		"7": [Pages.MAIN, open_arena], "paihang": [Pages.VIEW, open_arena_rank], "jilu": [Pages.VIEW, open_log], "mr_lingjiang": [Pages.VIEW, open_daily],
		"shopping": [Pages.VIEW, func(a): open_store(int(a) if a != null else 1)], "jingjishop": [Pages.CONTENT, func(_a): open_shop(false)], "ranshouRole": [Pages.CONTENT, func(_a): open_shop(true)],
		"14": [Pages.MAIN, open_ground], "areaHelp": [Pages.VIEW, open_season], "areaRank": [Pages.VIEW, open_ground_rank],
		"areaTeam": [Pages.VIEW, open_ground_team], "areaCamp": [Pages.VIEW, open_camp], "area_lingjiang": [Pages.VIEW, open_season_gain],
	}

# === ARENA ===
func arena() -> Dictionary:
	var a: Dictionary = SaveManager.state.get_or_add("arena", {})
	a.get_or_add("index", 12)
	if (a.get("fighters", []) as Array).is_empty():
		a["fighters"] = [["KakashiHatake", 70, 17, 42000, 0, 5, 11, 15], ["SasukeUchiha", 71, 27, 46000, 0, 6, 10, 20], ["ItachiAnbu", 72, 105, 51000, 0, 7, 9, 25],
			["MinatoNamikaze", 73, 154, 56000, 0, 8, 8, 30], ["MadaraUchiha", 75, 173, 62000, 0, 9, 7, 35]] if int(a["index"]) == 12 else _fighters(int(a["index"]))
	return a

func _fighters(my: int) -> Array:
	var out := []
	for i in range(5):
		var r := maxi(1, my - (5 - i)); var b: Array = Pages.BOTS[(r + i * 2) % Pages.BOTS.size()]; var lv := maxi(15, p.lv() + (i - 2) * 2)
		out.append([b[0], lv, b[1], lv * 750 + (5 - i) * 600, 0, clampi(int(b[2]), 1, 9), r, 10 + i * 5])
	return out

func open_arena(_a = null) -> void:
	var res := p.ccb(Pages.MAIN, "7", "scene/JingJiChangScene", Vector2.ZERO, open_arena, 0.0)
	var o: Dictionary = res["outlets"]; var root: Control = res["root"]; var a := arena(); var b := p.building(7)
	GameData.play_bgm("specialmusic")
	p.set_text(o, "t0", p.text(3168)); p.set_text(o, "myPaimingTF", p.text(3160) + str(int(a["index"]))); p.set_text(o, "lab_arenapoint", int(SaveManager.get_player().get("arenapoint", 0)))
	p.set_text(o, "numTF", "%d/10" % int(b.get("num", 0))); _outline(o["numTF"], Color.WHITE)
	p.show(o, "jiaBtn", int(b.get("num", 0)) <= 0)
	for i in range(mini(5, a["fighters"].size())): _fighter(root, a["fighters"][i], 320.0 + 160.0 * i)
	CCBLoader.place(root, CCBLoader.label(p.text(7089), 20, Color.BLACK), 100, 100, 0.5, 0)
	p.click(o, "closeBtn", func(): p.back_main()); p.click(o, "helpBtn", func(): p.go("jingJiChangHelp"))
	p.click(o, "zhandoujilu", func(): p.go("jilu")); p.click(o, "paihangbang", func(): p.go("paihang")); p.click(o, "jingjishop", func(): p.go("jingjishop"))
	p.click(o, "jiaBtn", func():
		var pl := SaveManager.get_player(); var cost := p._step_cost("PVP_COUNT_COST", int(pl.get("pt", 0))); var inc := int(GameData.get_const_float("PVP_INC", 10))
		p.tip(p.text(7101, [cost, inc]), func():
			if p.pay("gold", cost): pl["pt"] = int(pl.get("pt", 0)) + 1; b["num"] = int(b.get("num", 0)) + inc; SaveManager.save(); open_arena()))
	if a.get("moved", false):
		a.erase("moved"); var up := CCBLoader.sprite(GameData.ui("iRGB32", "kfz_paimingshangsheng"), 0.0); CCBLoader.place(root, up, 640, 420)
		var t := up.create_tween(); t.tween_interval(0.1); t.tween_property(up, "scale", Vector2.ONE * 2.0, 0.8).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		t.tween_property(up, "position:y", up.position.y - 100.0, 0.5); t.tween_property(up, "modulate:a", 0.0, 1.0); t.tween_callback(up.queue_free)
	if int(a.get("status", 0)) == 1: a["status"] = 0; p.go("mr_lingjiang")

func _outline(l: Label, c: Color, n := 3) -> void: l.add_theme_color_override("font_outline_color", c); l.add_theme_constant_override("outline_size", n)

func _fighter(root: Control, f: Array, x: float) -> void:
	var h := {"id": int(f[2]), "qlv": int(f[5])}; var xml := str(GameData.get_role(int(f[2])).get("xmlfile", "mingren"))
	var c := Control.new(); c.size = Vector2(160, 260); CCBLoader.place(root, c, x, 170, 0.5, 0)
	var img := CCBLoader.sprite(GameData.get_dialogue_tex(xml), 0.5); CCBLoader.place(c, img, 80, 60, 0.5, 0); img.scale.x = -0.5
	if int(h["qlv"]) >= 11: var g := p.role_stand(c, h, 80, 60); g.get_child(0).hide()
	var o: Dictionary = p.cell_ccb(c, "scene/JingJiChangRoleBoxCCB", Vector2(80, 10))["outlets"]
	p.set_text(o, "nameTF", f[0]); _outline(o["nameTF"], Color.WHITE); p.set_text(o, "lvTF", "Lv. %d" % int(f[1])); _outline(o["lvTF"], Color.BLACK)
	p.set_text(o, "paiweiTF", p.text(6069, [int(f[6])])); p.show(o, "showContainer", false)
	CCBLoader.place(root, CCBLoader.label(str(int(f[7])), 20, Color.BLACK), x, 130, 0.5, 0)
	CCBLoader.place(root, CCBLoader.sprite(GameData.ui("iicon", "arenapoint"), 0.8), x - 50, 144)
	var hit := Button.new(); hit.flat = true; hit.focus_mode = Control.FOCUS_NONE; hit.size = c.size; c.add_child(hit)
	hit.pressed.connect(func():
		for n in c.get_tree().get_nodes_in_group("arena_go"): n.visible = false
		o["showContainer"].visible = true)
	o["showContainer"].add_to_group("arena_go"); o["showContainer"].z_index = 5; o["tiaozhanBtn"].mouse_filter = Control.MOUSE_FILTER_STOP
	p.click(o, "tiaozhanBtn", func(): _challenge(f))
	(o["showContainer"].get_parent() as Node).move_child(o["showContainer"], -1); c.move_child(hit, 0)

func _challenge(f: Array) -> void:
	var b := p.building(7); var a := arena(); var idx := int(f[6])
	if int(b.get("num", 0)) <= 0: v.toast(p.text(1024)); return
	b["num"] = int(b["num"]) - 1; SaveManager.save()
	var foes := [{"id": int(f[2]), "lv": int(f[1]), "qlv": int(f[5])}]
	for k in [1, 3]: var t: Array = Pages.BOTS[(idx + k) % Pages.BOTS.size()]; foes.append({"id": t[1], "lv": int(f[1]), "qlv": t[2]})
	v.start_animated_battle(str(f[0]), foes, {"silver": 4000, "exp": 40, "rxp": 60}, "jingjichangbg", _arena_done.bind(f), {"retry": func():
		if int(b.get("num", 0)) <= 0: v.toast(p.text(1024)); return false
		b["num"] = int(b["num"]) - 1; return true})

func _arena_done(win: bool, f: Array) -> void:
	var a := arena(); var pl := SaveManager.get_player(); var pts := int(GameData.get_const_float("WIN_ARENA_GET_POINT" if win else "LOSE_ARENA_GET_POINT", 10 if win else 2))
	pl["arenapoint"] = int(pl.get("arenapoint", 0)) + pts
	if win:
		if int(f[6]) < int(a["index"]): a["index"] = int(f[6]); a["moved"] = true
		a["fighters"] = _fighters(int(a["index"]))
	a.get_or_add("log", []).push_front([int(Time.get_unix_time_from_system()), str(f[0]), 1 if win else 0, int(a["index"])]); a["log"] = a["log"].slice(0, 20)
	SaveManager.save(); open_arena(); v.toast(p.text(7085 if win else 7086, [pts]))

func _rank_table(o: Dictionary, rows: Array, ground: bool) -> Control:
	var bg: Control = o["paihangbg"]; var c: Control = o["bgContainer"]; var at: Vector2 = bg.position
	return p.table(c, Rect2(at.x + 6, at.y - 3, 580, 375), Vector2(568, 70), rows, func(cell, r, _i):
		var co: Dictionary = p.cell_ccb(cell, "scene/AreaPaihangBox" if ground else "scene/JingjiPaihangBoxCCB")["outlets"]
		p.set_text(co, "nameTF", r[0]); p.set_text(co, "lvTF", int(r[1]))
		if ground: p.set_text(co, "scoreTF", int(r[8]))
		p.rank_badge(cell, int(r[6]), 35, 30)
		var role := GameData.get_role(int(r[2])); p.head_box(cell, str(role.get("xmlfile", "")), int(role.get("quality", 1)), 110, 30), Callable() if ground else func(r, i):
			p.player_card(p.host[Pages.VIEW], {"name": r[0], "lv": int(r[1]), "id": int(r[2]), "rank": int(r[6]), "cp": SaveManager.hero_power({"id": int(r[2]), "lv": int(r[1])})}, minf(680.0, c.global_position.x + at.x + 206), 230))

func open_arena_rank(_a = null) -> void:
	var o: Dictionary = p.ccb(Pages.VIEW, "paihang", "scene/JingjiPaihangScene", Vector2.ZERO)["outlets"]; var a := arena()
	p.set_text(o, "t0", p.text(3160)); p.set_text(o, "myPaiMingTF", int(a["index"]))
	# requestRank of the offline server; its rows lack the head picture, so the leaders' own heads are used here
	var rows := [["HokageNaruto", 45, 17, 0, 0, 0, 1], ["SasukeUchiha", 44, 27, 0, 0, 0, 2], ["ItachiAnbu", 42, 105, 0, 0, 0, 3]]
	rows.append([SaveManager.get_player().get("name", ""), p.lv(), int(p.hero(SaveManager.get_deploy_keys()[0]).get("id", 17)), 0, 0, 0, 4])
	_rank_table(o, rows, false)
	p.click(o, "closeBtn", func(): p.close(Pages.VIEW))

func open_log(_a = null) -> void:
	var res := p.ccb(Pages.VIEW, "jilu", "scene/JingjiJiLuScene", Vector2.ZERO); var o: Dictionary = res["outlets"]; var bg: Control = o["listBg"]
	p.click(o, "closeBtn", func(): p.close(Pages.VIEW))
	var me := str(SaveManager.get_player().get("name", ""))
	p.table(o["bgContainer"], Rect2(bg.position.x, bg.position.y + 2, 820, 395), Vector2(820, 50), arena().get("log", []), func(c, r, _i):
		var co: Dictionary = p.cell_ccb(c, "scene/JingJiJiluBoxCCB")["outlets"]; var win: bool = int(r[2]) == 1; var t := Time.get_datetime_dict_from_unix_time(int(r[0]))
		p.set_text(co, "tmTF", "%02d-%02d %02d:%02d" % [t["month"], t["day"], t["hour"], t["minute"]]); p.set_text(co, "nameTF0", me); p.set_text(co, "nameTF", r[1])
		p.set_text(co, "txtTF", p.text(6069, [int(r[3])])); p.show(co, "wins", win); p.show(co, "lost", not win); p.show(co, "fuchouBtn", false))

func open_daily(_a = null) -> void:
	var o: Dictionary = p.ccb(Pages.VIEW, "mr_lingjiang", "scene/MeiRiLingJiangScene", Vector2.ZERO)["outlets"]; var a := arena(); var c: Control = o["bgContainer"]
	p.set_text(o, "myPaiMingTF", p.text(3155) + str(int(a["index"]))); p.set_text(o, "altTF", "%sx%d" % [p.prop("arenapoint")["alt"], int(a.get("counts", 10))])
	p.item_box(c, "arenapoint", 1, 0, 10); p.glitter(c, Vector2.ZERO)
	p.click(o, "okBtn", func(): p.close(Pages.VIEW))

# === ARENA MARKET / MYSTERY SHOP ===
## Same stock split as the offline server: store = shop type 1, arena = type 3, ninja war = type 4.
func _shop(key: String) -> Dictionary:
	var s: Dictionary = SaveManager.state.get_or_add(key, {})
	# The label says "Daily refresh time 21:00", so the shop day starts three hours before midnight.
	var today := Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_datetime_string(Time.get_datetime_string_from_system())) + 10800)
	if s.get("date", "") != today: s["date"] = today; s["items"] = []; s["count"] = 0
	return s

func open_shop(war: bool) -> void:
	var name := "ranshouRole" if war else "jingjishop"
	var res := p.ccb(Pages.CONTENT, name, "scene/RanshouRoleCCB", Vector2(640, 320), func(): open_shop(war), 200.0 / 255.0)
	var o: Dictionary = res["outlets"]; var root: Control = res["root"]; var s := _shop("warShop" if war else "jingjiShop")
	if not war: CCBLoader.set_sprite(o["image_shopname"], GameData.ui("ishop", "shop_jingji"))
	p.set_text(o, "timeTF", p.text(3154)); p.click(o, "closeBtn", func(): p.close(Pages.CONTENT))
	var rows: Array = GameData._read_json_array("res://data/tables/Shop.json").filter(func(r): return int(r.get("shopType", 0)) == (4 if war else 3))
	rows.reverse() # the client's sort callback has no page number to compare, which flips the list
	var sc: Control = _goods(root, Rect2(-410, -140, 820, 400), rows, s, Vector2(374, -136), func(): open_shop(war))
	p.keep_scroll(sc as ScrollContainer, "area_shop_%d" % int(war), true)
	p.click(o, "btn", func(): _refresh_shop(s, "REFRESH_ARENASHOP" if war else "REFRESH_NINJASHOP", func(): open_shop(war)))

## Two rows of goods that scroll sideways, with the paper edge of the web on the right.
func _goods(root: Control, r: Rect2, rows: Array, s: Dictionary, line_at: Vector2, again: Callable, locked := false) -> Control:
	var cols := []
	r.position.y += root.size.y; line_at.y += root.size.y # the store layout is a full-screen layer, the arena one has no size
	for i in range(0, rows.size(), 2): cols.append(rows.slice(i, i + 2))
	var t := p.table(root, r, Vector2(220, 400), cols, func(c, pair, _i):
		for k in range(pair.size()): _good(c, pair[k], 300.0 - 200.0 * k, s, again, locked), Callable(), true)
	var line := NinePatchRect.new(); line.texture = GameData.ui("ishop", "shop_line"); line.size = Vector2(40, 392); line.position = line_at; line.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(line)
	return t

func _refresh_shop(s: Dictionary, key: String, again: Callable) -> void:
	var used := int(s["count"]); var cost := p._step_cost(key + "_COST", used)
	if not p.afford("gold", cost): return
	p.tip(p.text(7084, [cost]), func(): if p.pay("gold", cost): s["items"] = []; s["count"] = used + 1; SaveManager.save(); again.call())

func _good(c: Control, r: Dictionary, y: float, s: Dictionary, again: Callable, locked: bool) -> void:
	var o: Dictionary = p.cell_ccb(c, "scene/RanshouItemBoxCCB", Vector2(130, y))["outlets"]; var price: Array = Pages.rewards(r["price"])[0]
	var id := int(r["id"]); var n := int(r.get("num", 1)); var alt := str(p.prop(id)["alt"]); var bought: bool = s["items"].any(func(x): return int(x) == int(r["onlyid"]))
	p.item_box(c, id, 1, 130, y + 10, 77); p.set_text(o, "altTF", "%s x%d" % [alt, n]); p.set_text(o, "coinTF", int(price[1]))
	p.show(o, "btn_buy", not bought); p.show(o, "costBg", false)
	CCBLoader.place(c, CCBLoader.sprite(GameData.ui("iicon", str(price[0])), 0.8), 130 - 77, y - 71)
	p.click(o, "btn_buy", func():
		if locked: p.tip(p.text(2035)); return
		if not p.afford(str(price[0]), int(price[1])): return
		p.tip(p.text({"silver": 6059, "gold": 6058, "contribute": 6064}.get(str(price[0]), 3061), [int(price[1]), alt]), func():
			if not p.pay(str(price[0]), int(price[1])): return
			s["items"].append(int(r["onlyid"])); p.grant([[id, n]]); again.call(); p.go("gainItem", [[id, n]])))

# === STORE ===
const STORE_TABS := ["daoju", "cailiao", "zhaohuanka", "Vip", "clan"]
var _store: Control
var _store_x := {}   # scroll position per tab, kept after a purchase

func open_store(page: int) -> void:
	var res := p.ccb(Pages.VIEW, "shopping", "scene/ShoppingNewCCB", Vector2(640, 320), func(): open_store(page), 200.0 / 255.0)
	var o: Dictionary = res["outlets"]; var s := _shop("newShop"); var locked := page == 4 and int(SaveManager.get_player().get("vipLv", 0)) < 5
	p.set_text(o, "timeTF", p.text(3154)); p.click(o, "closeBtn", func(): p.close(Pages.VIEW))
	for i in range(5):
		var k: String = "btn_" + STORE_TABS[i]
		p.show(o, k + "1", i + 1 == page); p.show(o, k + "2", i + 1 != page)
		p.click(o, k + "2", func():
			if i == 4 and str(SaveManager.state.get("clan", {}).get("name", "")) == "": p.tip(p.text(1120)); return
			_store_x.erase(i + 1); open_store(i + 1))
	_store = _goods(res["root"], Rect2(-390, -170, 780, 400), GameData.shop_items.filter(func(r): return int(r["page"]) == page), s, Vector2(368, -166), func(): _store_x[page] = _store.scroll_horizontal if is_instance_valid(_store) else 0; open_store(page), locked)
	if _store_x.has(page): _store.set_deferred("scroll_horizontal", _store_x[page])
	p.click(o, "btn", func():
		if locked: p.tip(p.text(2035)); return
		_refresh_shop(s, "REFRESH_SHOP", func(): open_store(page)))

# === BATTLEGROUND ===
func ring() -> Dictionary: return SaveManager.state.get_or_add("ring", {"dan": 1, "score": 1000, "index": 0, "counts": 5, "hasReward": 0})
static func dan_of(sc: int) -> int: return 6 if sc >= 2000 else (5 if sc >= 1750 else (4 if sc >= 1500 else (3 if sc >= 1300 else (2 if sc >= 1150 else 1))))
func bracket() -> int: var l := p.lv(); return 6 if l >= 80 else (5 if l >= 60 else (4 if l >= 50 else (3 if l >= 40 else (2 if l >= 30 else 1))))
func _title(dan: int, idx: int) -> String: return "ui_loose/iarea/" + (KAGE[idx] if dan == 6 and idx in range(1, 5) else DAN[dan])
func _badge(dan: int, idx: int) -> String: return "ui_loose/iarea/dxc_jjc_huizhang_%02d" % (dan + (5 - idx) if dan == 6 and idx in range(1, 5) else maxi(1, dan))

func ring_rows(tier: int) -> Array:
	var r := ring(); var rows := []; var lv0 := maxi(20, p.lv() - 18 + tier * 4)
	for i in range(10):
		var b: Array = Pages.BOTS[(tier * 3 + i) % Pages.BOTS.size()]
		rows.append(["%s_%d%d" % [b[0], tier, i + 1], maxi(10, lv0 + 9 - i), b[1], 0, 0, b[2], i + 1, 0, [0, 1020, 1170, 1340, 1540, 1790, 2050][tier] + (9 - i) * (35 if tier >= 5 else 18)])
	if int(r.get("dan", 1)) == tier:
		var me := p.hero(SaveManager.get_deploy_keys()[0]); var row := [SaveManager.get_player().get("name", ""), p.lv(), int(me.get("id", 17)), 0, 0, int(me.get("qlv", 0)), 0, 0, int(r.get("score", 1000))]
		var at := 0
		while at < rows.size() and int(rows[at][8]) >= int(row[8]): at += 1
		rows.insert(at, row); r["index"] = at
		for i in range(rows.size()): rows[i][6] = i + 1
	return rows.slice(0, 10)

func open_ground(tier = null) -> void:
	var t: int = tier if tier is int else bracket()
	var o: Dictionary = p.ccb(Pages.MAIN, "14", "scene/AreaScene", Vector2.ZERO, func(): open_ground(t), 0.0)["outlets"]; var r := ring(); ring_rows(int(r["dan"]))
	for i in range(1, 7): p.show(o, "select%d" % i, i == t); p.click(o, "rankBtn%d" % i, func(): open_ground(i))
	p.set_text(o, "curRank", (o["tabText%d" % t] as Label).text)
	var rows := ring_rows(t)
	for i in range(1, 4):
		var b: Control = o["roleBody%d" % i]; var row: Array = rows[i - 1]
		p.role_stand(b, {"id": row[2], "qlv": row[5]}, b.size.x / 2.0, 59, -1)
		p.set_text(o, "roleLv%d" % i, "Lv.%d" % int(row[1])); p.set_text(o, "roleName%d" % i, row[0]); p.show(o, "shadow%d" % i, true); b.move_child(o["shadow%d" % i], 0)
		for k in ["roleLv", "roleName"]: o[k + str(i)].move_to_front()
	var dan := int(r["dan"]); var idx := int(r.get("index", -1)) + 1
	CCBLoader.place(o["my"], p.pic(_title(dan, idx), 0.6), 0, 0); CCBLoader.place(o["myTitle"], p.pic(_title(dan, idx), 1.2), 0, 0); CCBLoader.place(o["myIcon"], p.pic(_badge(dan, idx), 0.5), 0, 0)
	p.set_text(o, "myRank", idx if idx > 0 else p.text(1080)); p.set_text(o, "myPoint", int(r["score"])); p.set_text(o, "myName", SaveManager.get_player().get("name", "")); p.set_text(o, "numTF", int(SaveManager.get_player().get("energy", 0)))
	CCBLoader.place(o["myHead"], CCBLoader.sprite(GameData.get_head_tex(GameData.get_hero_display_xml(p.hero(SaveManager.get_deploy_keys()[0])))), 0, 0)
	p.click(o, "closeBtn", func(): p.back_main()); p.click(o, "helpBtn", func(): p.go("areaHelp")); p.click(o, "goBtn", func(): p.go("areaTeam")); p.click(o, "jiaBtn", func(): p.buy_energy())
	for k in ["rankBtn", "rank1Btn"]: p.click(o, k, func(): p.go("areaRank"))
	if int(r.get("hasReward", 0)) == 1:
		var got := Pages.rewards(_tiers(p.lv())[clampi(dan, 1, 6) - 1]["reward"]); r["hasReward"] = 0; p.grant(got); p.go("area_lingjiang", got)

func _tiers(lv: int) -> Array:
	var key := 80 if lv >= 80 else (60 if lv >= 60 else (50 if lv >= 50 else (40 if lv >= 40 else (30 if lv >= 30 else 1))))
	return GameData._read_json_array("res://data/tables/Battleground.json").filter(func(x): return int(x["level"]) == key)

func _tabs(o: Dictionary, on_tab: Callable) -> void:
	for i in range(1, 7): p.click(o, "rankBtn%d" % i, func(): for k in range(1, 7): p.show(o, "select%d" % k, k == i); on_tab.call(i))

func open_season(_a = null) -> void:
	var o: Dictionary = p.ccb(Pages.VIEW, "areaHelp", "scene/AreaHelpScene", Vector2.ZERO)["outlets"]; var r := ring(); var sv: Control = o["scrollView"]
	for i in range(1, 6): p.set_text(o, "des%d" % i, p.text(1071 + i))
	var d := Time.get_date_dict_from_system(); var nxt := Time.get_unix_time_from_datetime_dict({"year": int(d["year"]) + (1 if int(d["month"]) == 12 else 0), "month": int(d["month"]) % 12 + 1, "day": 1})
	p.set_text(o, "text1", p.text(1071)); p.set_text(o, "day", int((nxt - Time.get_unix_time_from_datetime_dict({"year": d["year"], "month": d["month"], "day": 1})) / 86400) - int(d["day"]))
	CCBLoader.place(o["bgNode"], p.pic(_badge(int(r["dan"]), int(r.get("index", -1)) + 1), 0.6), 30, 185)
	var fill := func(t: int):
		for c in sv.get_children(): c.queue_free()
		p.table(sv, Rect2(0, 0, 404, 400), Vector2(404, 80), _tiers(BRACKET_LV[t]), func(c, x, i):
			var co: Dictionary = p.cell_ccb(c, "scene/AreaHelpBox")["outlets"]; var got := Pages.rewards(x["reward"])
			CCBLoader.place(c, p.pic("ui_loose/iarea/dxc_jjc_huizhang_%02d" % (i + 1), 0.6), 32, 40)
			p.set_text(co, "name", x["name"]); p.set_text(co, "rank", p.text(1085 + i)); p.set_text(co, "energy", int(got[0][1])); p.set_text(co, "gold", int(got[1][1]))
			for k in range(2): var ic := CCBLoader.sprite(p.prop(got[k][0])["tex"], 0.7); CCBLoader.place(co["reward%d" % (k + 1)], ic, 0, 0))
	_tabs(o, fill)
	for i in range(1, 7): p.show(o, "select%d" % i, i == bracket())
	fill.call(bracket()); p.click(o, "closeBtn", func(): p.close(Pages.VIEW))

func open_ground_rank(_a = null) -> void:
	var o: Dictionary = p.ccb(Pages.VIEW, "areaRank", "scene/AreaRankScene", Vector2.ZERO)["outlets"]; var held := {}
	var fill := func(t: int): if held.has("t"): held["t"].queue_free()
	var show := func(t: int): fill.call(t); held["t"] = _rank_table(o, ring_rows(t), true)
	ring_rows(int(ring()["dan"])); _tabs(o, show)
	for i in range(1, 7): p.show(o, "select%d" % i, i == bracket())
	show.call(bracket())
	var idx := int(ring().get("index", -1)); p.set_text(o, "t0", p.text(3160)); p.set_text(o, "myPaiMingTF", idx + 1 if idx > -1 else p.text(1080))
	p.click(o, "closeBtn", func(): p.close(Pages.VIEW))

func rings() -> Array:
	var l: Array = SaveManager.state["roleData"].get_or_add("rings", [])
	while l.size() < 9: l.append(null)
	for i in range(9): if p.hero(l[i]).is_empty(): l[i] = null
	return l

func open_ground_team(_a = null) -> void:
	var res := p.ccb(Pages.VIEW, "areaTeam", "scene/AreaTeamScene", Vector2.ZERO, open_ground_team); var o: Dictionary = res["outlets"]; var l := rings()
	for i in range(1, 10):
		var b: Control = o["roleBody%d" % i]; p.role_stand(b, p.hero(l[i - 1]), b.size.x / 2.0, 59, -1); o["selectBtn%d" % i].move_to_front()
		p.click(o, "selectBtn%d" % i, func():
			var r: Rect2 = (o["selectBtn%d" % i] as Control).get_global_rect(); var h: Control = res["root"]; var at: Vector2 = h.get_global_transform().affine_inverse() * r.get_center()
			var x := at.x + r.size.x / 2.0
			if x + 375.0 > 1280.0: x = at.x - r.size.x - 375.0
			p.select_role(h, x, 10, p.sorted_heroes(), l[i - 1], func(k):
				var j := l.map(func(z): return GameData.hkey(z) if z != null else "").find(GameData.hkey(k))
				if j == i - 1: return
				if j >= 0: l[j] = l[i - 1]
				l[i - 1] = k; SaveManager.save(); open_ground_team()))
	for i in range(3): p.set_text(o, "teamPower%d" % (i + 1), SaveManager.get_total_cp(l.slice(i * 3, i * 3 + 3)))
	p.set_text(o, "curEnergy", int(SaveManager.get_player().get("energy", 0)))
	p.click(o, "closeBtn", func(): p.close(Pages.VIEW)); p.click(o, "jiaBtn", func(): p.buy_energy())
	p.click(o, "goBtn", func():
		if l.has(null): v.toast(p.text(1069)); return
		if not p.pay("energy", 5): return
		var pool := Pages.BOTS.duplicate(); pool.shuffle(); var dan := int(ring()["dan"]); var lv := maxi(10, roundi(p.lv() * (0.68 + dan * 0.08)))
		trun = {"round": 1, "name": str(pool[0][0]) + " (Bot)", "squads": [], "res": [], "old_score": int(ring()["score"]), "old_dan": dan}
		for i in range(3): trun["squads"].append(range(3).map(func(k): return {"id": pool[i * 3 + k][1], "lv": lv + k * 2, "qlv": clampi(dan + k, 0, 10)}))
		SaveManager.save(); p.go("areaCamp"))

func open_camp(_a = null) -> void:
	var o: Dictionary = p.ccb(Pages.VIEW, "areaCamp", "scene/AreaCampScene", Vector2.ZERO)["outlets"]; var rd := int(trun.get("round", 1)); var l := rings()
	p.set_text(o, "roundTF", p.text(1076 + rd)); p.set_text(o, "alt0", SaveManager.get_player().get("name", "")); p.set_text(o, "alt1", trun.get("name", ""))
	for i in range(1, 7):
		var b: Control = o["roleBody%d" % i]; var who: Dictionary = p.hero(l[3 * (rd - 1) + i - 1]) if i < 4 else (trun["squads"][rd - 1][i - 4] if trun.has("squads") else {})
		p.role_stand(b, who, b.size.x / 2.0, 59, -1 if i < 4 else 1)
	p.click(o, "btn_close", func(): p.go("areaTeam"))
	p.click(o, "startBtn", func():
		if trun.is_empty(): p.go("areaTeam"); return
		v.start_animated_battle(str(trun["name"]), trun["squads"][rd - 1], {"silver": 2500, "exp": 25, "rxp": 40}, "jingjichangbg", func(_w): p.go("14"), {"squad": l.slice(3 * (rd - 1), 3 * rd), "over": _over}))

## AreaOverScene: score, summary and rank change on top of the win / lose screen.
func _over(_bs, win: bool, root: Control, oo: Dictionary, on_ret: Callable) -> void:
	oo["fanhui"].visible = false
	for k in ["resultBg", "loseMenus"]: p.show(oo, k, false)
	trun["res"].append(win); var wins: int = trun["res"].count(true); var done: bool = wins >= 2 or trun["res"].size() - wins >= 2
	var o: Dictionary = p.add_ccb(root, "game/AreaOverScene", Vector2.ZERO)["outlets"]; var r := ring(); var won := wins >= 2
	p.show(o, "eventNode", true); p.show(o, "showInfoNode", false); p.show(o, "showDanNode", false); p.show(o, "result", done)
	p.show(o, "next", not done); p.show(o, "acquire", done and won); p.show(o, "fanhui", done and not won)
	p.click(o, "next", func(): trun["round"] = int(trun["round"]) + 1; p.go("areaCamp"))
	if not done: return
	r["score"] = int(r["score"]) + 30 if won else maxi(1000, int(r["score"]) - 10); r["dan"] = dan_of(int(r["score"])); ring_rows(int(r["dan"]))
	p.grant([["arenapoint", 100], ["silver", 8000], ["exp", 60], [5073, 10]] if won else [["arenapoint", 25]])
	for k in ["point1", "point21"]: p.set_text(o, k, trun["old_score"])
	for k in ["point2", "point22"]: p.set_text(o, k, int(r["score"]))
	p.set_text(o, "alt0", SaveManager.get_player().get("name", "")); p.set_text(o, "alt1", trun["name"])
	for i in range(3):
		var on: bool = i < trun["res"].size(); p.set_text(o, "battleText%d" % (i + 1), p.text(1077 + i) if on else "")
		p.show(o, "win%d" % (i + 1), on and trun["res"][i]); p.show(o, "lost%d" % (i + 1), on and not trun["res"][i])
	for k in ["acquire", "fanhui"]: p.click(o, k, func(): p.show(o, "eventNode", false); p.show(oo, "effectBtn", false); p.show(o, "showInfoNode", true))
	var dan := int(r["dan"]); var idx := int(r.get("index", -1)) + 1; var changed: bool = int(trun["old_dan"]) != dan
	CCBLoader.place(o["myHead"], CCBLoader.sprite(GameData.get_head_tex(GameData.get_hero_display_xml(p.hero(SaveManager.get_deploy_keys()[0])))), 0, 0)
	p.set_text(o, "myRank", idx if idx > 0 else p.text(1080)); p.set_text(o, "myPoint", int(r["score"])); p.set_text(o, "myName", SaveManager.get_player().get("name", ""))
	CCBLoader.place(o["my"], p.pic(_title(dan, idx), 0.6), 0, 0); CCBLoader.place(o["myIcon"], p.pic(_badge(dan, idx), 0.5), 0, 0)
	p.click(o, "exitBtn2", on_ret)
	p.click(o, "exitBtn", func():
		if not changed: on_ret.call(); return
		p.show(o, "showInfoNode", false); p.show(o, "showDanNode", true); var ti: Control = o["myTitle"]; var a := p.pic(_title(int(trun["old_dan"]), idx)); CCBLoader.place(ti, a, 0, 0)
		var t := ti.create_tween(); t.tween_interval(0.4); t.tween_property(ti, "scale", Vector2.ONE * 8.0, 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		t.tween_callback(func(): a.queue_free(); CCBLoader.place(ti, p.pic(_title(dan, idx)), 0, 0))
		t.tween_property(ti, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT))

func open_season_gain(got = null) -> void:
	var o: Dictionary = p.ccb(Pages.VIEW, "area_lingjiang", "scene/AreaLingJiangScene", Vector2.ZERO)["outlets"]
	var l: Array = got if got is Array else Pages.rewards(_tiers(p.lv())[0]["reward"])
	for i in range(2):
		var it := p.prop(l[i][0]); p.set_text(o, ["altTF", "altTF1"][i], "%s x%d" % [it["alt"], int(l[i][1])]); CCBLoader.place(o[["energy", "gold"][i]], CCBLoader.sprite(it["tex"]), 0, 0)
	p.glitter(o["bgContainer"], Vector2.ZERO); p.click(o, "okBtn", func(): p.close(Pages.VIEW))
