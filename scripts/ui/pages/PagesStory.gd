extends RefCounted
## Opening story, village naming, Whack a Ninja (4), Reward Quests (11), Shadow / Kage Hall (12, 15) and their random team.
var p: Pages
var v

func _init(pages_) -> void: p = pages_; v = pages_.v

func pages() -> Dictionary:
	return {
		"story": [Pages.MAIN, open_story], "tiroGameOver": [Pages.MAIN, open_naming], "4": [Pages.MAIN, open_dig], "11": [Pages.MAIN, open_quests],
		"12": [Pages.MAIN, func(_a): open_hall(false)], "15": [Pages.MAIN, func(_a): open_hall(true)],
		"suiJiZuDui": [Pages.VIEW, func(a): open_team(false, a)], "newSuiJiZuDui": [Pages.VIEW, func(a): open_team(true, a)],
	}

func has_quest_ready() -> bool:
	return int(p.building(11).get("num", 0)) > 0 and SaveManager.state.get("quest", {}).get("list", {}).values().any(func(x): return int(x) == 1)

# === OPENING STORY ===
func open_story(_a = null) -> void:
	var h := p.enter(Pages.MAIN, "story")
	var b := ColorRect.new(); b.color = Color.BLACK; b.size = Vector2(1280, 640); h.add_child(b)
	var clip := Control.new(); clip.clip_contents = true; clip.position = Vector2(160, 0); clip.size = Vector2(960, 640); h.add_child(clip)
	var e := EffectArmature.new(); e.position = Vector2(480, 320); clip.add_child(e)
	e.setup_effect("juqing", "", 1, 1.0, false)
	GameData.play_bgm("start01")
	e.frame_event.connect(func(n): GameData.play_combat_sfx(n))
	var done := func(): if p.is_open("story"): _demo_fight()
	e.effect_finished.connect(func(_x): done.call())
	var s := CCBLoader.sprite(GameData.ui("ibutton", "gameskip")); CCBLoader.place(h, s, 1100, 20, 1, 0)
	CCBLoader.bind_click(s, done)

## The sealing of the Nine Tails (TiroData.setCombat 1): a fixed fight with dialogues that leads to the naming page.
func _demo_fight() -> void:
	var h := p.enter(Pages.MAIN, "game"); var b := BattleScene.new(); h.add_child(b)
	b.setup(v, "", [], {}, "shulin", func(_w): p.go("tiroGameOver"), {"script": [
		[[[91, 6000], [100, 5000], [99, 8647]], [[81, 20000]]],
		[["talk", 200000], [1, 1110, 2285], [0, 1150, 3584], [1, 1036, 3715], ["talk", 200001], [0, 1089, 2981], ["swap", 0], ["talk", 200002], [0, 1039, 4173],
			["talk", 200003], [1, 1081, 8547], ["talk", 200004], [0, 1043, 14583]]]})

func open_naming(_a = null) -> void:
	var h := p.enter(Pages.MAIN, "tiroGameOver")
	var b := ColorRect.new(); b.color = Color.BLACK; b.size = Vector2(1280, 640); h.add_child(b)
	var tf := CCBLoader.label("", 34, Color.WHITE, true); CCBLoader.place(h, tf, 430, 320, 0, 0.5)
	var tw := tf.create_tween(); tw.tween_interval(1.0)
	var type := func(t: Tween, s: String):
		for i in range(1, s.length() + 1): t.tween_callback(func(): tf.text = s.left(i)); t.tween_interval(0.1)
		t.tween_interval(1.0)
	for id in [3221, 3222, 3223]: type.call(tw, p.text(id))
	tw.tween_callback(func():
		var e := p.edit_box(h, 430, 320 - 41 - 30 - 29, 420, 58, p.text(3224), 12)
		var rnd := func(): e.text = p.mods[0]._random_name()
		var cur := str(SaveManager.get_player().get("name", "")); e.text = cur
		if cur == "": rnd.call()
		var y := 249.0
		var dice := CCBLoader.sprite(GameData.ui("ibutton", "shaizi")); CCBLoader.place(h, dice, 910, y); CCBLoader.bind_click(dice, rnd)
		var ok := CCBLoader.sprite(GameData.ui("ibutton", "queren"), 1.5); CCBLoader.place(h, ok, 640, y - 87)
		CCBLoader.bind_click(ok, func():
			if RegEx.create_from_string("^[0-9A-Za-z]{2,12}$").search(e.text) == null: v.toast(p.text(1015)); return
			SaveManager.get_player()["name"] = e.text; SaveManager.save()
			for c in [e, dice, ok]: c.queue_free()
			var t2 := tf.create_tween()
			type.call(t2, p.text(3225, [e.text]))
			t2.tween_callback(func():
				SaveManager.state["tiro"] = {"done": false, "phase": 1, "studied": false, "seen_dlgs": []}
				SaveManager.save()
				p.go_home()
				p.go("dialogue", {"id": 200005, "done": func(): p.go("tiroScene", 1)}))))

# === WHACK A NINJA ===
const HOLES := [Vector2(387, 134), Vector2(640, 140), Vector2(885, 105), Vector2(263, 50), Vector2(516, 8), Vector2(757, 26)]

func open_dig(_a = null) -> void:
	var res := p.ccb(Pages.MAIN, "4", "scene/WaBaoScene", Vector2.ZERO, open_dig, 0.0)
	var o: Dictionary = res["outlets"]; var B: Control = o["bgContainer"]
	GameData.play_bgm("cute")
	var st := {"left": 20, "free": range(6), "hits": [], "bag": []}
	var moles: Array = []
	for i in range(6):
		var m := Control.new(); m.size = Vector2(100, 200); m.mouse_filter = Control.MOUSE_FILTER_STOP; m.scale = Vector2.ONE * 0.8; m.pivot_offset = Vector2(50, 200)
		CCBLoader.place(B, m, HOLES[i].x, HOLES[i].y, 0.5, 0); m.set_meta("y0", m.position.y)
		p.role_stand(m, 41, 50, 0); moles.append(m)
	for k in ["maskMC", "countBg", "countTF"]: o[k].move_to_front()
	var menu := func(on: bool):
		for k in ["closeBtn", "helpBtn", "kaishiwabao", "matContainer"]: o[k].visible = on
		for c in p.host[Pages.MAIN].get_children(): if c is Hud: c.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED if on else Control.MOUSE_BEHAVIOR_DISABLED
		for i in range(11): p.set_text(o, "tf%d" % (6000 + i), "x%d" % SaveManager.get_item_qty(6000 + i))
		var n := int(p.building(4).get("num", 0))
		p.set_text(o, "numTF", "%s%d/%d" % [p.text(3137), n, int(GameData.get_building_meta(4).get("initValue", 5))])
		p.show(o, "kaishiwabaoTF0", n > 0); p.show(o, "kaishiwabaoTF", n <= 0)
	for i in range(11):
		var l = o.get("tf%d" % (6000 + i))
		if l: l.add_theme_color_override("font_color", Color.BLACK); l.add_theme_color_override("font_outline_color", Color.WHITE); l.add_theme_constant_override("outline_size", 3)
	menu.call(true)
	p.click(o, "closeBtn", func(): p.back_main()); p.click(o, "helpBtn", func(): p.go("waBaoHelp"))
	var next := {}
	var finish := func():
		menu.call(true); p.set_text(o, "countTF", "20 / 20")
		var got := {}
		for d in st["hits"]: got[str(d["type"])] = int(got.get(str(d["type"]), 0)) + int(d["amount"])
		if got.is_empty(): return
		p.grant(got.keys().map(func(k): return [k, got[k]])); menu.call(true); p.go("gainItem", got)
	next["f"] = func():
		if not is_instance_valid(B): return
		p.set_text(o, "countTF", "%d / 20" % st["left"])
		if st["left"] <= 0 or st["free"].is_empty():
			var fly := B.create_tween()
			for bx in st.get("boxes", []):
				fly.tween_callback(func(): GameData.play_sfx("collection"))
				fly.tween_property(bx, "scale", Vector2.ONE * 2.25, 0.42); fly.parallel().tween_property(bx, "modulate:a", 0.0, 0.42)
			fly.tween_callback(finish); return
		st["left"] -= 1
		var i: int = st["free"].pick_random(); var d: Dictionary = st["bag"].pop_at(randi() % st["bag"].size()); var m: Control = moles[i]
		var pic := _dig_icon(d); pic.name = "item"; CCBLoader.place(m, pic, 50, 150, 0.5, 0); pic.pivot_offset = Vector2(pic.size.x / 2.0, pic.size.y); pic.scale = Vector2.ONE * 1.5
		(m.get_child(0).get_child(0) as ChibiArmature).play("jushou"); GameData.play_sfx("mousejump")
		var tw := m.create_tween(); st["tw"] = tw; st["cur"] = [i, d, pic]
		tw.tween_property(m, "position:y", float(m.get_meta("y0")) - 200.0, 200.0 / 450.0); tw.tween_property(m, "position:y", float(m.get_meta("y0")), 200.0 / 450.0)
		tw.tween_callback(func(): st["cur"] = null; pic.free(); next["f"].call())
	for i in range(6):
		moles[i].gui_input.connect(func(e):
			if not (e is InputEventMouseButton and e.pressed) or st.get("cur") == null or st["cur"][0] != i: return
			(st["tw"] as Tween).kill(); var c: Array = st["cur"]; st["cur"] = null
			st["free"].erase(i); st["hits"].append(c[1]); c[2].free(); moles[i].position.y = moles[i].get_meta("y0")
			var bx := _dig_icon(c[1]); CCBLoader.place(B, bx, HOLES[i].x, HOLES[i].y + 200, 0.5, 0); bx.pivot_offset = Vector2(bx.size.x / 2.0, bx.size.y)
			st.get_or_add("boxes", []).append(bx); p.cloud(B, Vector2(HOLES[i].x, B.size.y - HOLES[i].y - 200)); GameData.play_sfx("hitmouse")
			next["f"].call())
	var start := func():
		var rows := GameData._read_json_array("res://data/tables/Dig.json"); var plain := rows.filter(func(r): return int(r.get("precious", 0)) == 0)
		st["left"] = 20; st["free"] = range(6); st["hits"] = []; st["boxes"] = []; st["bag"] = []
		for i in range(20): st["bag"].append(rows.pick_random() if i < 6 else plain.pick_random())
		menu.call(false); GameData.play_sfx("japaneseknock"); next["f"].call()
	p.click(o, "kaishiwabao", func():
		var b := p.building(4)
		if int(b.get("num", 0)) > 0: b["num"] = int(b["num"]) - 1; SaveManager.save(); start.call()
		else:
			var cost := int(Pages.rewards(GameData.get_building_meta(4).get("funcCost", "<gold|50>"))[0][1])
			p.tip(p.text(6023, [cost]), func(): if p.pay("gold", cost): start.call()))

func _dig_icon(d: Dictionary) -> TextureRect:
	return CCBLoader.sprite(GameData.load_tex("res://assets/items/silver%d.png" % (int(d["amount"]) / 100)) if str(d["type"]) == "silver" else p.prop(d["type"])["tex"])

# === REWARD QUESTS ===
func open_quests(_a = null) -> void:
	var res := p.ccb(Pages.MAIN, "11", "scene/QuestScene", Vector2.ZERO, open_quests, 0.0)
	var o: Dictionary = res["outlets"]; var root: Control = res["root"]
	var q: Dictionary = SaveManager.state.get_or_add("quest", {"list": {}, "status": -1, "count": 0})
	var quests := {}
	for r in GameData._read_json_array("res://data/tables/Quest.json"): quests[str(int(r["id"]))] = r
	p.click(o, "close_b", func(): p.back_main()); p.click(o, "helpBtn", func(): p.go("questHelp"))
	var keys: Array = q["list"].keys(); keys.sort_custom(func(a, b): return int(a) < int(b))
	var list := keys.filter(func(k): return int(q["list"][k]) == 1) + keys.filter(func(k): return int(q["list"][k]) == 0)
	p.set_text(o, "finishTF", p.text(6002)); p.show(o, "finishTF", list.is_empty())
	var sc := p.table(root, Rect2(40, 65, 1200, 295), Vector2(208, 295), list, func(c, k, _i):
		var d: Dictionary = quests.get(str(k), {}); var co: Dictionary = p.cell_ccb(c, "scene/QuestUnit")["outlets"]
		p.set_text(co, "desc", d.get("desc", "")); p.set_text(co, "silver", int(d.get("silver", 0)))
		CCBLoader.set_sprite(co["imgBg"], GameData.ui("iquest", "qq_%d" % int(d.get("quality", 1)))); CCBLoader.set_sprite(co["img"], GameData.ui("iquest", "qt_%d" % int(d.get("type", 1))))
		var ok: bool = int(q["list"][k]) == 1
		p.show(co, "lj", ok); p.show(co, "qw", not ok)
		p.click(co, "qw", func(): _goto_quest(int(d.get("type", 1))))
		p.click(co, "lj", func():
			q["list"].erase(k); q["count"] = int(q.get("count", 0)) + 1; var b := p.building(11); b["num"] = maxi(0, int(b.get("num", 0)) - 1)
			var got := [["silver", int(d.get("silver", 0))], ["exp", 100]]
			p.grant(got); open_quests(); p.go("gainItem", got)), Callable(), true)
	for k in [["leftDir", -210], ["rightDir", 210]]:
		p.click(o, k[0], func(): sc.create_tween().tween_property(sc, "scroll_horizontal", sc.scroll_horizontal + k[1], 0.2))
	var total := int(GameData.get_building_meta(11).get("initValue", 15)); var done := total - int(p.building(11).get("num", total)); var stage := int(q.get("status", -1))
	p.set_text(o, "wcslTF", p.text(2029)); p.set_text(o, "dqTF", done); p.set_text(o, "zsTF", "/%d" % total)
	var refs := GameData._read_json_array("res://data/tables/QuestRef.json")
	for i in range(3):
		p.set_text(o, "gold%d" % i, p.text(2030) + "X"); p.set_text(o, "gcount%d" % i, int(refs[i]["gold"]))
		var can: bool = done >= int(refs[i]["count"]) and i == stage + 1
		p.show(o, "ylq%d" % i, i <= stage); p.show(o, "klq%d" % i, can); p.show(o, "lingqug%d" % i, can)
		if can: p.click(o, "reward%d" % i, func():
			q["status"] = i; var got := [["gold", int(refs[i]["gold"])]]; p.grant(got); open_quests(); p.go("gainItem", got))
	var pct := 100.0 * done / maxf(1, total) + 1
	if pct >= 2:
		var fill := NinePatchRect.new(); fill.texture = GameData.ui("iRGB32", "r_kds9"); fill.size = Vector2(352 * minf(pct, 100) / 100.0, 33)
		o["kd"].get_parent().add_child(fill); fill.position = o["kd"].position + Vector2(0, (o["kd"].size.y - 33) / 2.0); o["kd"].move_to_front()

func _goto_quest(t: int) -> void:
	GameData.play_sfx("click")
	match t:
		1: p.back_main(); p.go("enhance")
		2: p.back_main(); p.go("compose", 1)
		3: p.go("1")
		4: p.go("2")
		5: p.go("5")
		6: p.go("8", 0)
		7: p.go("8", 2)
		8: p.go("10")
		9, 10: p.go("7")
		11: p.go("9")
		12: p.go("12")
		13: p.go("4")
		14: p.buy_energy()
		15: p.back_main(); p.go("houyuantuan")
		16: p.go("3")
		17: p.back_main(); p.go("buyGold")
		18: p.go("RSYZ")

# === SHADOW NINJA HALL / KAGE HALL ===
func _rec(kage: bool) -> Dictionary: return SaveManager.state.get_or_add("newRecInfo" if kage else "recInfo", {"idx": 0, "progress": 0, "team": [173, 148, 144]})
func _rec_list(kage: bool) -> Array: return GameData.recruits.filter(func(r): return int(r.get("type", 1)) == (2 if kage else 1))

func open_hall(kage: bool) -> void:
	var name := "15" if kage else "12"
	var res := p.ccb(Pages.MAIN, name, "scene/RenYingTangNewScene" if kage else "scene/RenYingTangScene", Vector2.ZERO, func(): open_hall(kage), 0.0)
	var o: Dictionary = res["outlets"]; var root: Control = res["root"]
	GameData.play_bgm("specialmusic")
	var info := _rec(kage); var list := _rec_list(kage); var idx := mini(int(info.get("idx", 0)), list.size() - 1)
	var bg: Control = o["bg"]
	o["menlian0"].position = bg.position; o["menlian1"].position = bg.position + Vector2(bg.size.x - o["menlian1"].size.x, 0) # curtains hang from the picture corners
	p.click(o, "closeBtn", func(): p.back_main()); p.click(o, "helpBtn", func(): p.go("renYingTangHelp"))
	var sc := p.table(root, Rect2(0, 150, 1280, 400), Vector2(200, 400), list, func(c, r, i): _hall_cell(c, r, i, kage, info, int(info.get("idx", 0))), Callable(), true)
	sc.set_deferred("scroll_horizontal", int(200 * idx - 540))
	for k in ["leftMC", "rightMC", "menlian0", "menlian1", "closeBtn", "helpBtn"]: o[k].move_to_front()
	for k in [["leftMC", -200], ["rightMC", 200]]:
		p.click(o, k[0], func(): sc.create_tween().tween_property(sc, "scroll_horizontal", sc.scroll_horizontal + k[1], 0.2))
	var s := float(list[idx]["level"]) / float(list[-1]["level"])
	var bar: Control = o["sclMC"]; bar.pivot_offset = Vector2(0, bar.size.y / 2.0); bar.scale.x = s
	o["lvMC"].position.x = bar.position.x + int(bar.size.x * s) - o["lvMC"].size.x / 2.0
	p.set_text(o, "lvTF", "Lv.%d" % int(list[idx]["needLv"]))
	if int(info.get("progress", 0)) >= 100: GameData.play_sfx("waitrecruit")

func _hall_cell(c: Control, r: Dictionary, i: int, kage: bool, info: Dictionary, cur: int) -> void:
	var role := GameData.get_role(int(r["id"])); var on: bool = i == cur and p.lv() >= int(r["needLv"]); var pr := mini(100, int(info.get("progress", 0)))
	CCBLoader.place(c, CCBLoader.sprite(GameData.ui("iicon", "taizi")), 100, 70, 0.5, 0)
	var n := p.role_stand(c, int(r["id"]), 100, 117)
	if n.get_child_count() > 0: (n.get_child(0) as ChibiArmature).set_process(false)
	if i > cur or p.lv() < int(r["needLv"]): n.modulate = Color8(100, 100, 100)
	CCBLoader.place(c, CCBLoader.sprite(GameData.ui("iicon", "buluo%d" % int(role.get("home", 1)))), 100, 90)
	if i < cur: CCBLoader.place(c, CCBLoader.sprite(GameData.ui("iicon", "xunzhang")), 150, 70, 0.5, 0)
	for t in [["Lv.%d" % int(r["needLv"]), 18, Color8(40, 4, 44), 300], [str(role.get("alt", "")), 18, Color8(40, 4, 44), 320], [GameData.get_rank_label(int(role["quality"])), 24, GameData.get_rank_color(int(role["quality"])), 345]]:
		var l := CCBLoader.label(t[0], t[1], t[2], true)
		l.add_theme_color_override("font_outline_color", Color.WHITE); l.add_theme_constant_override("outline_size", 3)
		CCBLoader.place(c, l, 100, t[3] - 10)
	if not on: return
	var bar := p.cell_ccb(c, "scene/ProgressBar", Vector2(100, 0))["outlets"] as Dictionary
	bar["jindu"].pivot_offset = Vector2(0, bar["jindu"].size.y / 2.0); bar["jindu"].scale.x = maxf(pr / 100.0, 0.001)
	CCBLoader.place(c, CCBLoader.label("%d %%" % pr, 16, Color.BLACK, true), 100, 16)
	var full := pr >= 100
	if full:
		var g := CCBLoader.instantiate("scene/DengGuang", Vector2.ZERO)["root"] as Control
		c.add_child(g); g.position = Vector2(100, 400 - 60); g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var b := CCBLoader.sprite(GameData.ui("ibutton", "tiaozhan" if not full else ("lingqu" if kage and not info.get("rewardHero", false) else "zhaomu")))
	CCBLoader.place(c, b, 100, 32, 0.5, 0)
	CCBLoader.bind_click(b, func():
		if not full: p.go("newSuiJiZuDui" if kage else "suiJiZuDui", r); return
		info["progress"] = 0; info["idx"] = cur + 1; info["rewardHero"] = false
		SaveManager.add_hero(int(r["id"])); open_hall(kage)
		v.open_gain_ninja_popup(int(r["id"])))

func open_team(kage: bool, row) -> void:
	var info := _rec(kage); var list := _rec_list(kage)
	var r: Dictionary = row if row is Dictionary else list[mini(int(info.get("idx", 0)), list.size() - 1)]
	var res := p.ccb(Pages.VIEW, "newSuiJiZuDui" if kage else "suiJiZuDui", "scene/NewSuiJiZuDui" if kage else "scene/SuiJiZuDui", Vector2.ZERO, func(): open_team(kage, r), 0.0)
	var o: Dictionary = res["outlets"]
	var bid := 15 if kage else 12; var kind := "gold" if kage else "energy"; var cost := int(info.get(kind, 0))
	p.set_text(o, "t0", p.text(3146)); p.set_text(o, "t1", p.text(3145)); p.set_text(o, "energyTF", cost)
	for i in range(1, 4): p.set_text(o, "lvtxt%d" % i, p.text(3142) + ":"); p.set_text(o, "powertxt%d" % i, p.text(6070) + ":")
	var me := p.hero(SaveManager.get_deploy_keys()[0])
	p.hero_head(o["role0"], me, -100, 45, 90); p.set_text(o, "nameTF0", SaveManager.get_player().get("name", "")); p.set_text(o, "lvTF0", p.lv()); p.set_text(o, "powerTF0", SaveManager.hero_power(me))
	var team: Array = info.get("team", [])
	for i in range(1, 3):
		var t = team[i - 1] if team.size() >= i else null
		p.show(o, "role%d" % i, t is Array) # the offline server sends bare ids here, so the web keeps these two rows hidden
		if t is Array: p.head_box(o["role%d" % i], str(GameData.get_role(int(t[0])).get("xmlfile", "")), int(GameData.get_role(int(t[0])).get("quality", 1)), -100, 45, 90); p.set_text(o, "nameTF%d" % i, t[1]); p.set_text(o, "lvTF%d" % i, t[2]); p.set_text(o, "powerTF%d" % i, t[3])
	var b := p.building(12); var num := int(b.get("num", 0)); var free := int(GameData.get_building_meta(bid).get("initValue", 10))
	p.set_text(o, "numTF", "%d/%d" % [int(p.building(bid).get("num", free)), free])
	p.show(o, "shuaxinduiwuTF0", num > 0); p.show(o, "shuaxinduiwuTF", num <= 0)
	p.click(o, "closeBtn", func(): p.close(Pages.VIEW))
	p.click(o, "shuaxinduiwu", func():
		if num > 0: b["num"] = num - 1
		elif not p.pay("gold", 9): return
		var pool := GameData.get_roles_by_min_quality(6 if kage else 4)
		info["team"] = range(3).map(func(_i): return int(pool.pick_random()["id"])); info["progress"] = 0
		SaveManager.save(); open_team(kage, r))
	p.click(o, "kaishitiaozhan", func():
		if p.lv() < int(r["needLv"]): v.toast(p.text(1019)); return
		if cost > 0 and not p.pay(kind, cost): return
		GameData.play_sfx("japaneseknock")
		var foes: Array = team.slice(0, 3).map(func(t): return {"id": int(t[0]) if t is Array else int(t), "lv": int(r["level"]), "qlv": 0})
		v.start_animated_battle(str(GameData.get_role(int(r["id"])).get("alt", "")), foes, {"silver": int(r.get("silver", 4000)), "exp": int(r.get("exp", 40)), "rxp": int(r.get("rxp", 60))}, "renyingtangnew" if kage else "renyingtang", func(win: bool):
			if win:
				info["progress"] = mini(100, int(info.get("progress", 0)) + (35 if kage else 50)); info["rewardHero"] = kage and info["progress"] >= 100
				SaveManager.save()
			open_hall(kage)))
