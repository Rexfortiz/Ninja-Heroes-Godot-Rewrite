extends RefCounted
## Great Ninja War: 15 battles in a row where HP carries over, plus the robbery squad.
## The offline web server never answers requestWarInfo / doWarFight, so opponents come from its bot list and rewards from War.json.
var p: Pages
var v
const LENG := 15
const ROLE_Y := 270.0

func _init(pages_) -> void: p = pages_; v = pages_.v

func pages() -> Dictionary:
	return {"RSYZ": [Pages.MAIN, open_war], "ranshaoZhanDui": [Pages.CONTENT, open_team], "ranShaoDajie": [Pages.CONTENT, open_rob]}

func war() -> Dictionary:
	var w: Dictionary = SaveManager.state.get_or_add("war", {"pass": 0, "status": 1, "hp": {}, "foes": [], "team": [], "rob": []}); var today := Time.get_date_string_from_system()
	if w.get("date", "") != today: w["date"] = today; w["num"] = 1; w["take"] = 1
	if (w["foes"] as Array).is_empty() and int(w["pass"]) < LENG: _next_foes(w)
	for k in ["team", "rob"]:
		if (w[k] as Array).size() != 3: w[k] = SaveManager.get_deploy_keys().duplicate() if k == "team" else [null, null, null]
		w[k].resize(3)
	return w

func _next_foes(w: Dictionary) -> void:
	var i := int(w["pass"]); w["foes"] = []
	for k in range(3): var b: Array = Pages.BOTS[(i * 3 + k) % Pages.BOTS.size()]; w["foes"].append({"id": b[1], "lv": maxi(20, p.lv() - 15 + i * 2), "qlv": mini(30, int(b[2]) + i / 2), "hp": 1.0})
	w["name"] = str(Pages.BOTS[(i * 3) % Pages.BOTS.size()][0])

func rate(w: Dictionary, k) -> float: return 0.0 if p.hero(k).is_empty() else float(w["hp"].get(GameData.hkey(k), 1.0))

func open_war(_a = null) -> void:
	var res := p.ccb(Pages.MAIN, "RSYZ", "scene/Ranshaoyuanzheng", Vector2.ZERO, open_war, 0.0); var o: Dictionary = res["outlets"]; var h: Control = res["root"]; var w := war()
	GameData.play_bgm("invadeadventure")
	o["stageNode"].position.x = 160; o["goNode"].position.x = 390 - o["goNode"].size.x / 2.0; o["nextBtn"].position.x = 1110 - o["nextBtn"].size.x / 2.0
	p.set_text(o, "numTF", "%s\n%d/1" % [p.text(3059), int(w["num"])]); p.set_text(o, "coinTF", "x %d" % int(SaveManager.get_player().get("coin", 0)))
	var ps := int(w["pass"])
	for i in range(LENG): p.show(o, "x_h_%d" % i, i < ps); p.show(o, "y_h_%d" % i, i < ps); p.set_text(o, "txt%d" % i, i + 1)
	p.show(o, "gxmov", ps < LENG)
	var mark: Control = o["rsyz_h_tiao%d" % mini(ps, LENG - 1)]; var at: Vector2 = mark.position + (mark.size / 2.0 if ps >= LENG - 1 else Vector2.ZERO); o["gxmov"].position = at
	var mine := []; var foe := Node2D.new()
	for i in [1, 0, 2]:
		mine.append(p.role_stand(h, p.hero(w["team"][i]), 200 + [0, -60, -90][i], ROLE_Y + [0, 60, -20][i]))
	foe.position = Vector2(1430, 640 - ROLE_Y); h.add_child(foe)
	for i in [1, 0, 2]:
		if w["foes"].is_empty(): break
		var c := Control.new(); c.size = Vector2.ONE; foe.add_child(c); p.role_stand(c, w["foes"][i], [0, 60, 80][i], [0, 60, -20][i], -1)
	for k in ["stageNode", "goNode", "nextBtn", "btn0"]: if o[k].get_parent() == h: o[k].move_to_front()
	p.click(o, "helpBtn", func(): p.go("RanSYZHelp")); p.click(o, "closeBtn", func(): p.back_main())
	p.click(o, "btn0", func():
		if int(w.get("defend", 0)) > int(Time.get_unix_time_from_system()): v.toast(p.text(3066))
		else: p.go("ranShaoDajie"))
	p.click(o, "btn1", func(): p.go("ranshouRole"))
	p.click(o, "btn2", func():
		if int(w["num"]) <= 0: v.toast(p.text(3069, [mini(12, int(SaveManager.get_player().get("vip", 0)) + 1), 2])); return
		p.tip(p.text(3068), func(): w.merge({"num": int(w["num"]) - 1, "pass": 0, "status": 1, "hp": {}, "foes": []}, true); SaveManager.save(); open_war()))
	p.click(o, "nextBtn", func():
		if int(w["pass"]) >= LENG: v.toast(p.text(3060)); return
		p.host[Pages.MAIN].mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
		for n in mine: if n.get_child_count() > 0: n.get_child(0).play("paobu")
		var t := foe.create_tween(); t.tween_property(foe, "position:x", 980.0, 2.0); t.parallel().tween_property(o["bgContainer"], "position:x", o["bgContainer"].position.x - 450.0, 2.0)
		t.tween_callback(func():
			p.host[Pages.MAIN].mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
			for n in mine: if n.get_child_count() > 0: n.get_child(0).play("daiji")
			p.go("ranshaoZhanDui")))
	if int(w.get("defend", 0)) > 0 and int(w["defend"]) <= int(Time.get_unix_time_from_system()):
		w["defend"] = 0; var got := [["coin", int(GameData.get_const_float("RS_COIN", 20))]]; p.grant(got); p.go("gainItem", got)
	if ps > 0 and int(w["status"]) == 0:
		w["status"] = 1; var got := [["coin", int(GameData._read_json_array("res://data/tables/War.json")[ps - 1]["coin"])]]; p.grant(got); SaveManager.save()
		var box := p.pic("ui_loose/ranshaoyuanzheng/open_box"); CCBLoader.place(h, box, 640, 640, 0.5, 0)
		var t := box.create_tween(); t.tween_property(box, "position:y", box.position.y + 640.0 - ROLE_Y, 0.5); t.tween_interval(0.5)
		t.tween_callback(func(): box.queue_free(); p.go("gainItem", got))

func open_team(_a = null) -> void:
	var res := p.ccb(Pages.CONTENT, "ranshaoZhanDui", "scene/RanshaoZhanDuiCCB", Vector2(640, 320), open_team, 200.0 / 255.0); var o: Dictionary = res["outlets"]; var h: Control = p.host[Pages.CONTENT]; var w := war()
	p.set_text(o, "alt0", SaveManager.get_player().get("name", "")); p.set_text(o, "alt1", w.get("name", "")); p.set_text(o, "nameTF", p.text(6048, [int(w["pass"]) + 1]))
	var keys := p.sorted_heroes(int(GameData.get_const_float("RS_ROLE_LEVEL", 10)), false); var alive := keys.any(func(k): return rate(w, k) > 0.0)
	p.show(o, "cancelBtn", not alive); p.show(o, "okBtn", alive)
	for i in range(3):
		var b: Control = o["xuanzheBtn%d" % i]; var at: Vector2 = b.get_meta("cocos_pos"); var y := 320 + at.y + b.size.y / 2.0 + 10
		p.squad_role(h, 640 + at.x, y, i, p.hero(w["team"][i]), 0.8, rate(w, w["team"][i]))
		var f: Dictionary = w["foes"][i] if w["foes"].size() > i else {}
		var fx: float = (o["xuanzheBtn%d" % (2 - i)].get_meta("cocos_pos") as Vector2).x
		p.squad_role(h, 640 - fx, y, i, f, 0.8, float(f.get("hp", 0.0)))
		p.click(o, "xuanzheBtn%d" % i, func(): p.select_role(h, 740, 35, keys, w["team"][i], func(k): _swap(w["team"], i, k); open_team(), func(k): return rate(w, k) <= 0.0))
	var leave := func(): p.close(Pages.CONTENT); if p.is_open("RSYZ"): open_war()
	p.click(o, "cancelBtn", leave)
	p.click(o, "okBtn", func():
		var team: Array = w["team"].filter(func(k): return rate(w, k) > 0.0)
		if team.is_empty(): v.toast(p.text(3065)); return
		var foes: Array = w["foes"].filter(func(f): return float(f["hp"]) > 0.0); var hp0 := team.map(func(k): return rate(w, k)); var hp1 := foes.map(func(f): return float(f["hp"]))
		v.start_animated_battle(str(w["name"]), foes, {"silver": 4000, "exp": 40, "rxp": 60}, "shamo", func(_win): open_war(), {"squad": team, "hp0": hp0, "hp1": hp1, "no_retry": true,
			"over": func(bs, win, _r, _oo, _ret): _after(w, bs.get_battle_data(), team, foes, win)}))

func _swap(l: Array, i: int, k) -> void:
	var j := l.map(func(z): return GameData.hkey(z) if z != null else "").find(GameData.hkey(k))
	if j >= 0: l[j] = l[i]
	l[i] = k; SaveManager.save()

func _after(w: Dictionary, d: Dictionary, team: Array, foes: Array, win: bool) -> void:
	var r := func(f: Dictionary) -> float: return clampf(float(f["curr_hp"]) / maxf(1.0, float(f["max_hp"])), 0.0, 1.0)
	for i in range(team.size()): w["hp"][GameData.hkey(team[i])] = r.call(d["team0"][i])
	for i in range(foes.size()): foes[i]["hp"] = r.call(d["team1"][i])
	if win: w["pass"] = int(w["pass"]) + 1; w["status"] = 0; w["foes"] = []; if int(w["pass"]) < LENG: _next_foes(w)
	SaveManager.save()

func open_rob(_a = null) -> void:
	var res := p.ccb(Pages.CONTENT, "ranShaoDajie", "scene/RanShaoDajieCCB", Vector2(640, 320), open_rob, 200.0 / 255.0); var o: Dictionary = res["outlets"]; var h: Control = p.host[Pages.CONTENT]; var w := war()
	p.set_text(o, "numTF", "%s%d/10" % [p.text(3067), int(w["take"])]); p.show(o, "timeContainer", false)
	var keys := p.sorted_heroes(int(GameData.get_const_float("RS_ROLE_LEVEL", 10)), false)
	for i in range(3):
		var b: Control = o["xuanzheBtn%d" % i]; var at: Vector2 = b.get_meta("cocos_pos")
		if w["rob"][i] != null: p.squad_role(h, 640 + at.x, 320 + at.y + b.size.y / 2.0 + 15, i, p.hero(w["rob"][i]))
		else: p.squad_role(h, 640 + at.x, 320 + at.y + b.size.y / 2.0 + 15, i, {})
		p.click(o, "xuanzheBtn%d" % i, func(): p.select_role(h, 240 if i == 2 else 740, 35, keys, w["rob"][i], func(k): _swap(w["rob"], i, k); open_rob()))
	p.click(o, "closeBtn", func(): p.close(Pages.CONTENT))
	p.click(o, "okBtn", func():
		if w["rob"].has(null) or int(w["take"]) <= 0: v.toast(p.text(1069) if int(w["take"]) > 0 else p.text(1024)); return
		w["take"] = int(w["take"]) - 1; w["defend"] = int(Time.get_unix_time_from_system()) + 1800; SaveManager.save(); p.close(Pages.CONTENT); v.toast(p.text(3066)))
