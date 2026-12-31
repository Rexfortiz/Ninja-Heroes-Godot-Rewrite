extends RefCounted
## Village buildings: Ninjutsu School (2), Ramen (3), Summon School (5), Hot Spring (6), trials (9, 16), Beast Altar (10), Beast Invasion (13).
var p: Pages
var v

func _init(pages_) -> void: p = pages_; v = pages_.v

func pages() -> Dictionary:
	return {
		"2": [Pages.MAIN, open_school], "3": [Pages.MAIN, open_ramen], "5": [Pages.MAIN, open_summon], "6": [Pages.MAIN, open_spring],
		"9": [Pages.MAIN, func(_a): open_exam(false)], "16": [Pages.MAIN, func(_a): open_exam(true)],
		"10": [Pages.MAIN, open_altar], "13": [Pages.MAIN, open_invasion],
	}

## Close, help and gallery buttons shared by all buildings.
func _corner(o: Dictionary) -> void:
	p.click(o, "closeBtn", p.back); p.click(o, "helpBtn", p.help_top)
	p.click(o, "tujianBtn", func(): p.go("tujian", 1))

func _at(n: Control, x: float, y: float) -> Vector2: # cocos point inside `n` -> cocos point on screen
	var g := n.get_global_transform() * Vector2(x, n.size.y - y)
	return Vector2(g.x, Pages.H - g.y)

func _pick(root: Control, x: float, y: float, on_pick: Callable) -> void:
	if y + 570.0 > 590.0: y = (590.0 - 570.0) / 2.0
	p.select_role(root, x, y, p.sorted_heroes(), p.key(), func(k): p.cur_key = GameData.hkey(k); on_pick.call())

func _skills(cat: int) -> Array:
	var sm = p.hero(p.key()).get("skill", [])
	return sm[cat] if sm is Array and cat < sm.size() and sm[cat] is Array else []

func _learned(rr: Dictionary, page: String) -> void:
	var sid := int(rr["sid"]); var again := func(): p.go(page)
	if not bool(rr.get("replace", false)): p.go("gainSKill", {"id": sid, "done": again})
	elif page == "2": p.go("sKillReplaceNew", {"id": sid, "done": again})
	else: p.go("sKillReplace", {"id": sid, "old": int(rr.get("old_sid", 0)), "done": again})

# === NINJUTSU SCHOOL ===
func open_school(_a = null) -> void:
	var res := p.ccb(Pages.MAIN, "2", "scene/NinJaSchoolScene", Vector2.ZERO, open_school, 0.0)
	var root: Control = res["root"]; var o: Dictionary = res["outlets"]; var B: Control = o["bgContainer"]
	_corner(o)
	p.set_text(o, "spointTF", SaveManager.get_spoint()); p.set_text(o, "lab_goldnum", p.cost(2, 1)[1])
	var stand := p.role_stand(B, p.hero(p.key()), 393, 208, -1)
	var c := _at(B, 393, 208); var ids := _skills(0); var boxes: Array = []
	var spots := [Vector2(c.x - 130, 250), Vector2(c.x - 130, 353), Vector2(c.x + 8, 448), Vector2(c.x + 130, 353), Vector2(c.x + 130, 250)]
	for i in range(5):
		var sid := int(ids[i]) if i < ids.size() and ids[i] != null else 0
		boxes.append(p.skill_box(root, sid, 0, i, spots[i].x, spots[i].y, p.key(), {"frame": true, "lock": i == 4 and sid == 0 and p.last_skill_locked(), "changed": open_school}))
	var ninjutsu := GameData.skills.values().filter(func(s): return int(s.get("type", -1)) == 0)
	var say := func(i: int, txt: String):
		var tf: Label = o["dhTF%d" % i]
		tf.add_theme_color_override("font_outline_color", Color.BLACK); tf.add_theme_constant_override("outline_size", 4)
		CCBLoader.set_text(tf, txt); o["dh%d" % i].visible = true
	for i in range(9):
		p.show(o, "dh%d" % i, false)
		var to: int = {0: 4, 3: 8, 7: 6}.get(i, i)
		p.click(o, "r%d" % i, func():
			say.call(to, str(ninjutsu.pick_random().get("alt", "")))
			var t: Tween = o["dh%d" % to].create_tween(); t.tween_interval(1.0); t.tween_callback(func(): p.show(o, "dh%d" % to, false)))
	var free := int(p.building(2).get("num", 0))
	p.show(o, "chujixuexiTF0", free > 0); p.show(o, "chujixuexiTF", free <= 0)
	p.set_text(o, "chujiTF", "%s%d/%d" % [p.text(3137), free, int(GameData.get_building_meta(2).get("initValue", 5))])
	p.click(o, "xuanzherRole", func(): _pick(root, c.x - 160 - 375, c.y - 100, open_school))
	var study := func(rr: Dictionary):
		if not bool(rr.get("ok", false)): v.toast(str(rr.get("msg", ""))); return
		var tiro_st: Dictionary = SaveManager.state.get("tiro", {})
		if not tiro_st.is_empty() and not bool(tiro_st.get("done", true)):
			tiro_st["studied"] = true
			SaveManager.save()
		_study(root, o, B, stand, boxes, rr, say)
	p.click(o, "chujixuexi", func():
		GameData.play_sfx("japaneseknock"); study.call(SaveManager.roll_ninjutsu_skill(p.key(), false)))
	p.click(o, "juanzhouBtn", func(): p.go("skillItemPanel", study))

## Nine classmates shout ninjutsu names while the ninja casts, then the learned skill shows.
func _study(root: Control, o: Dictionary, B: Control, stand: Node2D, boxes: Array, rr: Dictionary, say: Callable) -> void:
	var sk := GameData.get_skill(int(rr["sid"])); var same: Array = []
	for s in GameData.skills.values():
		if int(s.get("type", -1)) == 0 and int(s.get("quality", 0)) == int(sk.get("quality", 1)): same.append(str(s.get("alt", "")))
	for b in boxes: b.visible = false
	for k in ["chujixuexi", "juanzhouBtn", "xuanzherRole", "closeBtn", "helpBtn", "tujianBtn"]: p.show(o, k, false)
	for n in p.host[Pages.MAIN].get_children(): if n is Hud: n.visible = false
	for i in range(9):
		var txt: String = str(sk.get("alt", "")) if i >= 3 or same.is_empty() or int(rr.get("item_cat", 0)) == 13 else same.pick_random()
		var t := root.create_tween(); t.tween_interval(randf() * 80.0 / 30.0); t.tween_callback(say.bind(i, txt))
	if stand.has_node("arm"): stand.get_node("arm").play("shifaAHit", true)
	var book := EffectArmature.new(); B.add_child(book); book.position = Vector2(363, B.size.y - 238); book.setup_effect("dushu", "", -1, 1.0, false)
	GameData.play_sfx("studyskill")
	var tw := root.create_tween(); tw.tween_interval(80.0 / 30.0)
	tw.tween_callback(func(): v.refresh_hud(); _learned(rr, "2"))

# === RAMEN RESTAURANT ===
class Guest extends Node2D:
	var page; var i := 0; var state := -1; var tm := 0.0; var op := 0.0
	var o: Dictionary; var arm: ChibiArmature; var steam: Node2D; var btn: Control; var ring: Control
	func _process(dt: float) -> void:
		var f := dt * 60.0
		tm -= f
		match state:
			-1:
				for k in ["lamian", "kongwan"]: o[k + str(i)].visible = false
				if arm: arm.queue_free()
				arm = ChibiArmature.new(); add_child(arm); op = 0.0; modulate.a = 0.0; state = 0; tm = randf() * 50.0 + randf() * 50.0
				arm.setup(str(GameData.roles.values().pick_random().get("xmlfile", "")), 1, 1.0, "daiji")
			0: if tm <= 0.0: state = 1
			1:
				o["lamian%d" % i].visible = true; o["kongwan%d" % i].visible = false
				op += 10.0 * f / 255.0
				if op >= 1.0: op = 1.0; state = 2; tm = 60.0 + randf() * 120.0; arm.play("leiyun", true); steam.visible = true; GameData.play_sfx("eat")
			2:
				if tm <= 0.0:
					state = 3; arm.play("zoulu", true); steam.visible = false
					o["lamian%d" % i].visible = false; o["kongwan%d" % i].visible = true
					btn.visible = true; ring.scale = Vector2.ONE * 2.0
					var t := btn.create_tween(); t.tween_property(ring, "scale", Vector2.ONE, 1.0); t.tween_callback(leave)
			4:
				op -= 10.0 * f / 255.0
				if op <= 0.0: op = 0.0; state = -1
		modulate.a = clampf(op, 0.0, 1.0)
	func leave() -> void:
		if state == 3: state = 4; btn.visible = false
	func rob() -> void:
		if state != 3: return
		leave(); arm.play("jiangluo", true)
		page.robbed(self)

func open_ramen(_a = null) -> void:
	var res := p.ccb(Pages.MAIN, "3", "scene/LaMianGuanScene", Vector2.ZERO, open_ramen, 0.0)
	var root: Control = res["root"]; var o: Dictionary = res["outlets"]
	_corner(o)
	var pl := SaveManager.get_player(); var hr := int(Time.get_time_dict_from_system()["hour"])
	p.show(o, "lingquMove", int(pl.get("ges", 0)) == 1)
	var guests: Array = []
	for i in range(3):
		var x: float = [640.0, 320.0, 960.0][i]
		for k in ["lamian", "kongwan"]: p.mv(o[k + str(i)], x, 155); o[k + str(i)].visible = false
		var g := Guest.new(); g.page = self; g.i = i; g.o = o; g.position = Vector2(x - 50, 510); g.scale = Vector2.ONE * 1.5
		root.add_child(g); root.move_child(g, 1)
		var st := EffectArmature.new(); st.visible = false; o["lamian%d" % i].add_child(st); st.position = Vector2(55, o["lamian%d" % i].size.y - 50); st.setup_effect("lamian", "", -1, 1.0, false); g.steam = st
		var b := CCBLoader.sprite(GameData.ui("ilamianguan", "anBtn")); CCBLoader.place(root, b, x - 50, 430); b.visible = false; g.btn = b
		var ring := CCBLoader.sprite(GameData.ui("iicon", "gkfl")); ring.show_behind_parent = true; CCBLoader.place(b, ring, b.size.x / 2, b.size.y / 2); g.ring = ring
		CCBLoader.bind_click(b, g.rob); guests.append(g)
	# counter in front of the guests, then cat, lanterns, boards
	for n in root.get_children():
		if n is Control and n.has_meta("tag") and int(n.get_meta("tag")) == 0: root.move_child(n, -1)
	for i in range(3): root.move_child(o["kongwan%d" % i], -1)
	root.move_child(o["maomi"], -1)
	for i in range(3): root.move_child(o["lamian%d" % i], -1)
	for k in ["leftMC", "rightMC", "dajiePai", "countBG", "helpBtn", "closeBtn"]: root.move_child(o[k], -1)
	for g in guests: root.move_child(g.btn, -1)
	p.show(o, "dajiePai", false)
	p.set_text(o, "countTF", "%d/%d" % [int(p.building(3).get("num", 0)), p.vip_times(1)])
	p.click(o, "lingqu", func():
		GameData.play_sfx("japaneseknock")
		var pl2 := SaveManager.get_player()
		if int(pl2.get("ges", 0)) != 1 and not (hr in [12, 13, 18, 19] and int(pl2.get("gesHour", -1)) != hr / 6): v.toast(p.text(3041)); return
		pl2["energy"] = int(pl2.get("energy", 0)) + 50; pl2["ges"] = 0; pl2["gesHour"] = hr / 6; SaveManager.save(); v.refresh_hud()
		p.show(o, "lingquMove", false); v.toast(p.text(3033, [50])))

## A guest left without paying: the player collects the money.
func robbed(g) -> void:
	var b := p.building(3); var root: Control = g.get_parent()
	var tag := p.bubble(g, 0, 220 / 1.5, p.text(6050), 5, 20); tag.scale = Vector2.ONE / 1.5
	var t := tag.create_tween(); t.tween_interval(0.9); t.tween_callback(tag.queue_free)
	if int(b.get("num", 0)) <= 0: return
	b["num"] = int(b["num"]) - 1
	var pl := SaveManager.get_player(); pl["silver"] = int(pl.get("silver", 0)) + 5000; SaveManager.save(); v.refresh_hud()
	p.set_text(g.o, "countTF", "%d/%d" % [int(b["num"]), p.vip_times(1)])
	p.coins(root, g.position - Vector2(0, 260)); GameData.play_sfx("money"); v.toast(p.text(1009, [5000]))

# === SUMMON SCHOOL ===
func open_summon(_a = null) -> void:
	var res := p.ccb(Pages.MAIN, "5", "scene/TongLingXueYuanScene", Vector2.ZERO, open_summon, 0.0)
	var root: Control = res["root"]; var o: Dictionary = res["outlets"]; var B: Control = o["bgContainer"]
	_corner(o)
	var LB: Control = o["laohujiBg"]; LB.visible = false; p.show(o, "mengbanBg", true)
	var blv := clampi(int(p.building(5).get("lv", 1)), 1, 10)
	var q: int = [5, 5, 5, 5, 5, 5, 6, 6, 6, 6][blv - 1]; var need: int = [7, 7, 7, 7, 7, 7, 10, 10, 10, 10][blv - 1]
	var parts := p.text(3093, [need, GameData.get_rank_label(q)]).split("|"); var x := 0.0
	for i in range(3):
		var tf: Label = o["tf%d" % i]; CCBLoader.set_text(tf, parts[i] if i < parts.size() else "")
		if i == 1: tf.add_theme_color_override("font_color", GameData.get_rank_color(q)); tf.self_modulate = Color.WHITE
		p.mv(tf, x, 0); x += tf.size.x
	p.mv(o["tfContainer"], 200 - x / 2.0, 110)
	var ids := _skills(1); var sid := int(ids[0]) if not ids.is_empty() and ids[0] != null else 0
	var sp: Vector2 = o["skillBG"].get_meta("cocos_pos")
	var box := p.skill_box(B, sid, 1, 0, sp.x, sp.y, p.key(), {"changed": open_summon})
	var npc := p.role_stand(B, 89, 840, 372, -1); var me := p.role_stand(B, p.hero(p.key()), 390, 372)
	var free := int(p.building(5).get("num", 0))
	p.show(o, "chujixuexiTF0", free > 0); p.show(o, "chujixuexiTF", free <= 0)
	p.set_text(o, "chujiTF", "%s%d/%d" % [p.text(3137), free, int(GameData.get_building_meta(5).get("initValue", 1))])
	p.show(o, "gaojixuexiTF0", false); p.show(o, "gaojixuexiTF", true)
	p.click(o, "xuanzherRole", func(): _pick(root, 40, 10, open_summon))
	for i in range(3): p.show(o, "guang%d" % i, false)
	var spin := func(adv: bool):
		var rr := SaveManager.roll_summon_skill(p.key(), adv)
		if not bool(rr.get("ok", false)): v.toast(str(rr.get("msg", ""))); return
		v.refresh_hud(); GameData.play_sfx("japaneseknock"); GameData.play_sfx("gamblerevolve")
		if npc.has_node("arm"): npc.get_node("arm").play("shifaAHit", false)
		for k in ["mengbanBg", "skillBG", "chujixuexi", "gaojixuexi", "xuanzherRole", "closeBtn", "helpBtn", "tujianBtn"]: p.show(o, k, false)
		box.visible = false; me.visible = false; LB.visible = true
		p.cloud(B, LB.position + LB.size / 2.0, 1.5)
		var m := BanditSlotMachine.new(); LB.add_child(m); m.setup(); LB.move_child(m, 0)
		m.all_reels_locked.connect(func(won: Array):
			for i in range(3):
				if i < won.size() and bool(won[i]):
					p.show(o, "guang%d" % i, true)
					var t: Tween = o["guang%d" % i].create_tween().set_loops(4); t.tween_property(o["guang%d" % i], "modulate:a", 0.3, 0.14); t.tween_property(o["guang%d" % i], "modulate:a", 1.0, 0.14))
		m.spin_finished.connect(func(_w): _learned(rr, "5"))
		var sk := GameData.get_skill(int(rr["sid"]))
		m.start_spin(str(sk.get("imgTls", "tls_icon001")), int(sk.get("quality", 1)))
	p.click(o, "chujixuexi", spin.bind(false)); p.click(o, "gaojixuexi", spin.bind(true))

# === HOT SPRING ===
const GUYS := [[173, "Baryon"], [148, "Madara"], [144, "Menma"], [160, "Shisui"], [99, "Minato"]]

func prac() -> Dictionary: return SaveManager.state.get_or_add("pracInfo", {"hid": -1, "ptype": -1})
func prac_left() -> int: return maxi(0, int(float(prac().get("end", 0)) - Time.get_unix_time_from_system())) if int(prac().get("ptype", -1)) >= 0 else 0

func _bather(parent: Control, h: Dictionary, on_tap: Callable) -> Node2D:
	var a := 10.0 * randf(); var b := 10.0 * randf()
	if a < 2.0: b = 8.0 * randf()
	elif a > 7.0: b = 2.0 + 8.0 * randf()
	var n := Node2D.new(); n.position = Vector2(360 + int(50 * a), parent.size.y - int(40 * b)); parent.add_child(n)
	var e := EffectArmature.new(); n.add_child(e); e.setup_effect("npc", "paozao", -1, 1.0, false); e.set_head(GameData.get_hero_display_xml(h))
	if randf() < 0.5: e.scale.x = -1
	var hit := Control.new(); hit.size = Vector2(110, 130); hit.position = Vector2(-55, -110); n.add_child(hit); CCBLoader.bind_click(hit, on_tap)
	return n

func open_spring(_a = null) -> void:
	var res := p.ccb(Pages.MAIN, "6", "scene/WenQuanScene", Vector2.ZERO, open_spring, 0.0)
	var root: Control = res["root"]; var o: Dictionary = res["outlets"]; var pool: Control = o["bgRole"]; var B: Control = o["bgContainer"]
	_corner(o)
	var fall := EffectArmature.new(); pool.add_child(fall); fall.position = Vector2(925, pool.size.y - 550); fall.setup_effect("pubu", "", -1, 1.0, false)
	var on := int(prac().get("ptype", -1)) >= 0; var guys: Array = []
	for g in GUYS:
		guys.append(_bather(pool, {"id": g[0]}, func(): p.player_card(p.host[Pages.MAIN], {"name": g[1], "lv": p.lv(), "id": g[0], "rank": 1 + GUYS.find(g), "cp": SaveManager.hero_power({"id": g[0], "lv": p.lv()})}, 680, 230)))
	if on: guys.append(_bather(pool, p.hero(prac()["hid"]), func(): pass))
	guys.sort_custom(func(a, b): return a.position.y < b.position.y)
	for g in guys: pool.move_child(g, -1)
	if not on: p.role_stand(root, p.hero(p.key()), 230, 155)
	var bub := CCBLoader.sprite(GameData.ui("iicon", "r_maopao")); root.add_child(bub); bub.visible = false
	var tf := CCBLoader.label("", 22, Color.BLACK, true, 174, HORIZONTAL_ALIGNMENT_CENTER); CCBLoader.place(bub, tf, 24, 136, 0, 1)
	var t := bub.create_tween().set_loops()
	t.tween_interval(2.0)
	t.tween_callback(func():
		tf.text = p.text(4100 + randi() % 39); bub.visible = true
		bub.position = Vector2(300, 340 - bub.size.y))
	t.tween_interval(2.0); t.tween_callback(bub.hide)
	for k in ["yinghuashu", "bgContainer", "xuanzherRole", "helpBtn", "closeBtn"]: o[k].get_parent().move_child(o[k], -1)
	o["yinghuashu"].mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in ["xuanzherRole", "chujikecheng", "gaojikecheng"]: p.show(o, k, not on)
	B.visible = on; p.show(o, "lijijieshu", on); p.show(o, "cdTF", on)
	p.set_text(o, "txtTF", "")
	p.click(o, "xuanzherRole", func(): _pick(root, 400, 100, open_spring))
	for i in range(2):
		p.click(o, ["chujikecheng", "gaojikecheng"][i], func():
			var c := p.cost(6, i); var gain := int(str(GameData.get_building_meta(6)["initValue"]).split("|")[i])
			p.tip(p.text([3018, 3021][i], [c[1], gain, 8]), func():
				var h := p.hero(p.key())
				if int(h.get("lv", 1)) > p.lv(): v.toast(p.text(3010)); return
				if not p.pay(c[0], c[1]): return
				SaveManager.state["pracInfo"] = {"hid": int(p.key()), "ptype": i, "end": Time.get_unix_time_from_system() + 8 * 3600}
				SaveManager.save(); v.refresh_hud(); GameData.play_sfx("streamwater"); p.cloud(root, Vector2(230, 485)); open_spring()))
	if on:
		var tick := func():
			p.set_text(o, "cdTF", p.text(3135) + Hud.clock(prac_left()))
			if prac_left() <= 0 and not p.is_open("tip"):
				var h := p.hero(prac()["hid"])
				p.tip(p.text(3022, [GameData.get_role(int(h.get("id", 17))).get("alt", ""), str(GameData.get_building_meta(6)["initValue"]).split("|")[int(prac()["ptype"])]]), _end_prac)
		tick.call()
		var tm := Timer.new(); tm.autostart = true; root.add_child(tm); tm.timeout.connect(tick)
	p.click(o, "lijijieshu", func(): p.tip(p.text(3019), _end_prac))

func _end_prac() -> void:
	if int(prac().get("ptype", -1)) >= 0 and not p.hero(prac()["hid"]).is_empty():
		SaveManager.add_hero_exp(GameData.hkey(prac()["hid"]), 20000 if int(prac()["ptype"]) == 1 else 4000)
	SaveManager.state["pracInfo"] = {"hid": -1, "ptype": -1}; SaveManager.save(); v.refresh_hud()
	p.close(Pages.PROMPT); open_spring()

# === SENIOR NINJA TRIAL / GOD SHINOBI TOWER ===
const STEP := 217.0
func open_exam(neu: bool, side := -1) -> void:
	var page := "16" if neu else "9"; var bid := 16 if neu else 9
	var res := p.ccb(Pages.MAIN, page, "scene/NewExamScene" if neu else "scene/ExamScene", Vector2.ZERO, func(): open_exam(neu), 0.0)
	var root: Control = res["root"]; var o: Dictionary = res["outlets"]; var sub: Dictionary = res["sub_outlets"]
	var ex: Dictionary = SaveManager.state["newexam" if neu else "exam"]; var cur := int(ex.get("currPass", -1))
	if side < 0: side = 1 if cur > 0 and cur % 2 != 0 else 0
	# floor rows: c1 is the current floor when standing left, c2 (moved one down) when standing right
	var rows: Array = []
	var row_floors: Array[int] = []
	for i in range(6):
		var c: Control = o["c%d" % i]; var n := cur + i - 1 - side
		if side == 1 and i == 0: n = cur + 5
		p.mv(c, 640, -127 + STEP * ((6 if side == 1 and i == 0 else i) - side))
		var tf: Label = sub["c%d" % i]["tf"]; var cb: Control = sub["c%d" % i]["cb"]
		cb.visible = n >= 0; CCBLoader.set_text(tf, str(n))
		tf.add_theme_color_override("font_outline_color", Color.WHITE); tf.add_theme_constant_override("outline_size", 4)
		rows.append(c)
		row_floors.append(n)
	var at := Vector2(640 + 11, -1) if side == 1 else Vector2(640 - 234, 1)
	var man := p.role_stand(root, p.hero(_lead()), at.x, 118, int(at.y), 0.7)
	for k in ["waikuang", "info", "record", "helpBtn", "close_b"]: if o.has(k): root.move_child(o[k], -1)
	p.click(o, "helpBtn", p.help_top)
	for k in {"close_b": 0, "zslk": 0}: p.click(o, k, p.back)
	for k in [["inTF0", 2008], ["xycTF", 2011], ["kszdTF", 2012], ["ljlkTF", 2013], ["quedingTF", 2014], ["letNumTF", 2015], ["zslkTF", 2016]]: p.set_text(o, k[0], p.text(k[1]))
	p.set_text(o, "leftNum", "%d/%d" % [int(p.building(bid).get("num", 0)), p.vip_times(2)])
	var gift: Array = [5428] if neu else [5423, 5422, 5421]
	for i in range(gift.size()):
		p.set_text(o, "lab_reward%d" % (i + 1), "Obtain a Platinum Box every 10 Floor" if neu else p.text(7090 + i))
		var b := p.item_box(o["image_%d" % (i + 1)], gift[i], 1, 25, 25, 64); b.scale = Vector2.ONE * 0.8 * 0.8; b.pivot_offset = b.size / 2.0
	p.show(o, "record", false); p.show(o, "queding", false)
	p.show(o, "jinru0", cur < 0)
	for k in ["xyc", "kszd", "ljlk", "zslk"]: p.show(o, k, cur >= 0)
	var climb := func(done: Callable):
		for k in ["waikuang", "info", "helpBtn", "close_b"]: p.show(o, k, false)
		var t := root.create_tween().set_parallel()
		for c in rows: t.tween_property(c, "position:y", STEP, 2.0).as_relative()
		t.tween_property(man, "position:x", 245.0 if side == 0 else -245.0, 2.0).as_relative()
		if man.has_node("arm"): man.get_node("arm").play("paobu", true)
		GameData.play_sfx("run")
		t.chain().tween_callback(done)
	p.click(o, "jinru0", func():
		if int(p.building(bid).get("num", 0)) <= 0: v.toast(p.text(1999)); return
		if not p.pay("silver", int(ex.get("cost", [1000])[0])): return
		p.building(bid)["num"] = int(p.building(bid)["num"]) - 1; ex["currPass"] = 0; SaveManager.save()
		climb.call(func(): v.refresh_hud(); open_exam(neu, 1)))
	p.click(o, "xyc", func(): climb.call(func(): _exam_fight(neu)))
	p.click(o, "kszd", func():
		var vips: Array = GameData._read_json_array("res://data/tables/Vip.json")
		var fun_parts := str(vips[clampi(int(SaveManager.get_player().get("vipLv", 0)), 0, vips.size() - 1)].get("fun", "")).split("|")
		var free: bool = fun_parts.size() > 5 and fun_parts[5] == "1"
		var run := func():
			var res_q := _quick_exam(neu); v.refresh_hud(); _show_records(neu, root, o, sub, rows, row_floors, man, side, res_q)
		if free: run.call()
		else: p.tip(p.text(2002, [int(ex.get("quickGold", 10))]), func(): if p.pay("gold", int(ex.get("quickGold", 10))): run.call()))
	p.click(o, "ljlk", func():
		var rxp := 0
		for fi in range(1, maxi(0, cur) + 1): rxp += int(_floor_spec(neu, fi)["rxp"])
		p.tip(p.text(2000, [cur, rxp]), func(): ex["currPass"] = -1; SaveManager.save(); p.back_main()))

func _lead():
	for k in SaveManager.get_deploy_keys(): if k != null: return k
	return p.key()

func _floors(neu: bool) -> Array: return GameData.exam_new_floors if neu else GameData.exam_floors

func _floor_spec(neu: bool, n: int) -> Dictionary:
	var tbl: Array = _floors(neu)
	if n <= tbl.size():
		var row: Dictionary = tbl[maxi(0, n - 1)].duplicate()
		row["qlv"] = 0
		return row
	var extra: int = n - tbl.size()
	var pool_size: int = mini(30, tbl.size())
	var base_row: Dictionary = tbl[tbl.size() - pool_size + ((extra - 1) % pool_size)]
	var top_row: Dictionary = tbl[tbl.size() - 1]
	var top_lvs := str(top_row.get("level", 500)).split("|")
	var top_lv: int = int(top_lvs[0]) if top_lvs.size() > 0 else 500
	var lv_val: int = top_lv + extra * (12 if neu else 15)
	var qlv_val: int = int(extra / 10.0)
	var rid_s: String = str(base_row.get("rid", "194|194|194" if neu else "151"))
	var cnt: int = maxi(1, rid_s.split("|").size())
	var lv_parts: PackedStringArray = PackedStringArray()
	for _i in range(cnt):
		lv_parts.append(str(lv_val))
	return {
		"id": n,
		"rid": rid_s,
		"level": "|".join(lv_parts),
		"exp": int(top_row.get("exp", 0)),
		"rxp": int(top_row.get("rxp", 50)) + mini(200, int(extra / 5.0) * 5),
		"silver": int(top_row.get("silver", 4600)) + extra * 40,
		"rate": 0.6,
		"qlv": qlv_val,
	}

func _floor_enemy(neu: bool, n: int) -> Array:
	var r: Dictionary = _floor_spec(neu, n)
	var lvs := str(r.get("level", n * 2)).split("|"); var out: Array = []; var ids := str(r.get("rid", "8")).split("|")
	var qlv_v: int = int(r.get("qlv", 0))
	for i in range(ids.size()): out.append({"id": int(ids[i]), "lv": int(lvs[mini(i, lvs.size() - 1)]), "qlv": qlv_v})
	return out

func _exam_drop(neu: bool, n: int) -> int:
	if n % 10 == 0:
		if neu: return 5428
		return 5421 if n in [10, 30] else (5422 if n in [20, 50, 70, 90, 110, 130] else 5423)
	var r: Dictionary = _floor_spec(neu, n)
	if randf() >= float(r.get("rate", 0.5)): return 0
	if neu: return [6008, 6009, 6010, 6011, 6020, 6021, 6022, 6023, 6024, 6025, 6026].pick_random() if n >= 60 else [6006, 6007, 6008, 6009, 6010, 6011, 6020, 6021, 6022].pick_random()
	return [6001, 6002, 6005, 6006, 6007, 6008, 6011, 6016, 6017].pick_random() if n >= 50 else [6000, 6001, 6002, 6005, 6014, 6015, 6016, 6017].pick_random()

func _pass_floor(neu: bool, n: int) -> Array:
	var ex: Dictionary = SaveManager.state["newexam" if neu else "exam"]
	ex["currPass"] = n; ex["pass"] = maxi(int(ex.get("pass", 0)), n)
	var it := _exam_drop(neu, n)
	if it > 0: SaveManager.add_item(it, 1)
	var r: Dictionary = _floor_spec(neu, n)
	return [n, int(r.get("silver", 2000)), it, int(r.get("rxp", 50))]

func _exam_fight(neu: bool) -> void:
	var ex: Dictionary = SaveManager.state["newexam" if neu else "exam"]; var n := maxi(0, int(ex.get("currPass", 0))) + 1
	var r: Dictionary = _floor_spec(neu, n)
	v.start_animated_battle(p.text(6046, [n]), _floor_enemy(neu, n), {"silver": int(r.get("silver", 2000)), "exp": int(r.get("exp", 0)), "rxp": int(r.get("rxp", 50))}, "shulin", func(win: bool):
		if win: _pass_floor(neu, n); SaveManager.save()
		v.refresh_hud(); p.go("16" if neu else "9"))

## Fast battle: climbs up to MAX_QUICK_BATCH floors per press (unlimited total), retrying flaky RNG up to 3 times.
const MAX_QUICK_BATCH := 200
func _quick_exam(neu: bool) -> Dictionary:
	var ex: Dictionary = SaveManager.state["newexam" if neu else "exam"]
	var recs: Array = []
	var pl := SaveManager.get_player()
	var lost_flag := false
	var total_rxp := 0
	for _step in range(MAX_QUICK_BATCH):
		var n := maxi(0, int(ex.get("currPass", 0))) + 1
		var foes := _floor_enemy(neu, n)
		var won := false
		for _attempt in range(3):
			if bool(CombatEngine.simulate_battle(foes).get("win", false)):
				won = true
				break
		if not won:
			lost_flag = true
			break
		var rec := _pass_floor(neu, n)
		recs.append([rec[0], rec[1], rec[2]])
		pl["silver"] = int(pl.get("silver", 0)) + int(rec[1])
		total_rxp += int(rec[3])
	if total_rxp > 0:
		SaveManager.grant_team_battle_exp(total_rxp)
	SaveManager.save()
	return {"recs": recs, "lost": lost_flag}

func _show_records(neu: bool, root: Control, o: Dictionary, sub: Dictionary, rows: Array, _row_floors: Array[int], man: Node2D, side: int, res_q: Dictionary) -> void:
	for k in ["waikuang", "info", "helpBtn", "close_b", "queding"]: p.show(o, k, false)
	p.show(o, "record", true)
	o["record"].move_to_front()
	var R: Control = o["record"]
	var old_tbl: Node = R.get_node_or_null("rec_table")
	if old_tbl != null:
		R.remove_child(old_tbl)
		old_tbl.queue_free()
	var recs: Array = res_q.get("recs", [])
	var lost_flag: bool = bool(res_q.get("lost", false))
	var rec_rows: Array = recs.duplicate()
	if lost_flag:
		rec_rows.append([maxi(0, int(SaveManager.state["newexam" if neu else "exam"].get("currPass", 0))) + 1])
	var sc := p.table(R, Rect2(0, R.size.y - 390, 370, 300), Vector2(370, 50), rec_rows, func(c, r, _i):
		var u: Dictionary = p.cell_ccb(c, "scene/ExamUnit", Vector2(0, 0))["outlets"]; var won: bool = r.size() > 1
		p.show(u, "win", won); p.show(u, "lost", not won); p.set_text(u, "lv", p.text(6046 if won else 6047, [r[0]]))
		p.set_text(u, "bonus", ("%s%d %s" % [p.text(3191), r[1], p.prop(r[2])["alt"] if int(r[2]) > 0 else ""]) if won else "")
		if won: u["bonus"].add_theme_color_override("font_color", Color8(122, 40, 217)); u["bonus"].self_modulate = Color.WHITE)
	sc.name = "rec_table"
	o["queding"].move_to_front()
	p.click(o, "queding", func(): open_exam(neu))
	var list_box: Node = sc.get_child(0)
	var cells: Array = list_box.get_children()
	for c in cells:
		c.visible = false
	if recs.is_empty():
		for c in cells:
			c.visible = true
		p.show(o, "queding", true)
		o["queding"].move_to_front()
		return
	var arm: ChibiArmature = man.get_node_or_null("arm") if man != null else null
	if arm != null:
		arm.play("paobu", true)
	GameData.play_sfx("run")
	var vis_steps: int = mini(recs.size(), 30)
	var step_dt: float = clampf(4.5 / float(vis_steps), 0.13, 0.32)
	var st := {"prev_rec": 0}
	var t := root.create_tween()
	for s in range(vis_steps):
		var step_side: int = (side + s) % 2
		var next_side: int = 1 - step_side
		var target_x: float = (640.0 + 11.0) if step_side == 0 else (640.0 - 234.0)
		var end_rec: int = int(ceil(float(s + 1) * float(recs.size()) / float(vis_steps)))
		var target_floor: int = int(recs[mini(end_rec - 1, recs.size() - 1)][0])
		t.chain().tween_callback(func():
			for ri in range(int(st["prev_rec"]), mini(end_rec, cells.size())):
				var cell: Control = cells[ri]
				cell.visible = true
				sc.scroll_vertical = maxi(0, int(cell.position.y) - 250)
			if arm != null:
				arm.set_facing(1 if step_side == 0 else -1)
		)
		t.chain().tween_property(man, "position:x", target_x, step_dt)
		for c_row in rows:
			t.parallel().tween_property(c_row, "position:y", STEP, step_dt).as_relative()
		t.chain().tween_callback(func():
			var bot_i := 0
			var max_y: float = rows[0].position.y
			var min_y: float = rows[0].position.y
			for ri in range(1, rows.size()):
				var ry: float = rows[ri].position.y
				if ry > max_y:
					max_y = ry
					bot_i = ri
				if ry < min_y:
					min_y = ry
			rows[bot_i].position.y = min_y - STEP
			var lbl_n: int = target_floor + 4
			var tf: Label = sub["c%d" % bot_i]["tf"]
			var cb: Control = sub["c%d" % bot_i]["cb"]
			cb.visible = lbl_n >= 0
			CCBLoader.set_text(tf, str(lbl_n))
			tf.add_theme_color_override("font_outline_color", Color.WHITE)
			tf.add_theme_constant_override("outline_size", 4)
			st["prev_rec"] = end_rec
			if arm != null:
				arm.set_facing(1 if next_side == 0 else -1)
		)
	var final_side: int = (side + vis_steps) % 2
	t.chain().tween_callback(func():
		for c in cells:
			c.visible = true
		if not cells.is_empty():
			var last_c: Control = cells[cells.size() - 1]
			sc.scroll_vertical = maxi(0, int(last_c.position.y) - 250)
		if arm != null:
			arm.set_facing(1 if final_side == 0 else -1)
			arm.play("daiji", true)
		p.show(o, "queding", true)
		o["queding"].move_to_front()
	)

# === TAILED BEAST ALTAR ===
const BEAST_AT := {7000: Vector2(400, 220), 7001: Vector2(300, 200), 7002: Vector2(300, 300), 7003: Vector2(300, 270), 7004: Vector2(300, 190), 7005: Vector2(300, 220), 7006: Vector2(300, 320), 7007: Vector2(440, 200), 7008: Vector2(260, 250), 7009: Vector2(400, 220)}
var beast_id := 7000

func _beast(parent: Control, id: int, off: Vector2, flip := 1) -> EffectArmature:
	var b := _beast_row(id); var e := EffectArmature.new(); parent.add_child(e); var at: Vector2 = BEAST_AT.get(id, Vector2(300, 220))
	e.position = Vector2(off.x + at.x * flip, parent.size.y - off.y - at.y); e.scale = Vector2(0.7 * flip, 0.7)
	e.setup_effect(str(b.get("icon", "")), "daiji", -1, 1.0, false)
	return e

func _beast_row(id: int) -> Dictionary:
	for b in GameData.beasts: if int(b["id"]) == id: return b
	return GameData.beasts[0]

func open_altar(_a = null) -> void:
	var res := p.ccb(Pages.MAIN, "10", "scene/WeiShouJiTanScene", Vector2.ZERO, open_altar, 0.0)
	var root: Control = res["root"]; var o: Dictionary = res["outlets"]; var B: Control = o["bgContainer"]
	_corner(o)
	var pick := CCBLoader.sprite(GameData.ui("ibutton", "xuanzhe")); CCBLoader.place(B, pick, 892, 220)
	var go := CCBLoader.sprite(GameData.ui("iweishoujitan", "weishou_zhuru")); CCBLoader.place(B, go, 590, 358)
	CCBLoader.bind_click(pick, func(): _pick(root, 640 - 187.5, 100, open_altar))
	p.role_stand(B, p.hero(p.key()), 895, 250, -1, 1.5)
	var mine := _skills(2); var sid := int(mine[0]) if not mine.is_empty() and mine[0] != null else 0
	var L := {"box": p.skill_box(B, sid, 2, 0, 765, 360, p.key(), {"changed": open_altar}), "beast": null, "left": [], "open": [], "have": 0}
	var show_beast := func(id: int):
		beast_id = id; var b := _beast_row(id)
		for n in L["left"]: n.queue_free()
		if L["beast"]: L["beast"].queue_free()
		L["left"] = []; L["open"] = []
		L["beast"] = _beast(B, id, Vector2.ZERO); B.move_child(L["beast"], 0); p.cloud(B, L["beast"].position)
		var ids := str(b.get("skills", "")).split("|"); var chs := str(b.get("chapter", "")).split("|"); var sts := str(b.get("stage", "")).split("|")
		for i in range(mini(6, ids.size())):
			var open := stage_open(int(chs[i]), int(sts[i]))
			if open: L["open"].append(int(ids[i]))
			L["left"].append(p.skill_box(B, int(ids[i]), 3, i, 170 + 100 * i, 555, "", {"lock": not open, "locked_tip": p.text(3034, [chs[i], sts[i]])}))
		L["left"].append(p.item_box(B, int(b["itemId"]), 1, 590, 240))
		L["have"] = SaveManager.get_item_qty(int(b["itemId"]))
		p.set_text(o, "numTF", "%s%s%d/%d" % [b["name"], p.text(3133), L["have"], int(b["cost"])])
	var hit := Control.new(); hit.size = Vector2(400, 350); CCBLoader.place(B, hit, 140, 180, 0, 0)
	CCBLoader.bind_click(hit, func(): _beast_play(L["beast"], "zhuli"))
	var frames: Array = []
	var ids := GameData.beasts.map(func(b): return int(b["id"]))
	if not ids.has(beast_id): beast_id = ids[0]
	var sc := p.table(root, Rect2(640 - 426, 640 - 14 - 152, 852, 152), Vector2(152, 152), ids, func(c, id, _i):
		CCBLoader.place(c, CCBLoader.sprite(GameData.ui("iweishoujitan", str(_beast_row(id)["icon"]))), 73.5, 72)
		var f := CCBLoader.sprite(GameData.ui("iweishoujitan", "w_xuanzhe_box")); CCBLoader.place(c, f, 0, 10, 0, 0); f.visible = id == beast_id; frames.append(f)
	, func(id, i):
		for f in frames: f.visible = false
		frames[i].visible = true; GameData.play_sfx("japaneseknock"); show_beast.call(id), true)
	sc.set_deferred("scroll_horizontal", 152 * ids.find(beast_id))
	show_beast.call(beast_id)
	CCBLoader.bind_click(go, func():
		GameData.play_sfx("japaneseknock")
		if L["open"].is_empty(): v.toast(p.text(3013)); return
		var b := _beast_row(beast_id)
		if int(L["have"]) < int(b["cost"]): p.tip(p.text(3007, [b["name"]])); return
		var row := b.duplicate(); row["skills"] = "|".join(L["open"].map(func(x): return str(x)))
		var rr := SaveManager.roll_beast_skill(p.key(), row)
		if not bool(rr.get("ok", false)): v.toast(str(rr.get("msg", ""))); return
		for n in [pick, go, o["closeBtn"], o["helpBtn"], o["tujianBtn"]]: n.visible = false
		var n := [0]; var tm := Timer.new(); tm.wait_time = 0.08; tm.autostart = true; root.add_child(tm)
		tm.timeout.connect(func():
			L["box"].queue_free(); L["box"] = p.skill_box(B, L["open"][n[0] % L["open"].size()], 3, 0, 765, 360, ""); n[0] += 1)
		_beast_play(L["beast"], "zhuli", func():
			var e := EffectArmature.new(); B.add_child(e); e.position = Vector2(895, B.size.y - 430); e.scale = Vector2.ONE * 2.0
			e.effect_finished.connect(func(_x): tm.stop(); _learned(rr, "10"))
			e.setup_effect("fazhen", "", 1, 1.0, true)))

func _beast_play(e: EffectArmature, anim: String, done: Callable = Callable()) -> void:
	if e == null or e.timeline == anim: return
	e.setup_effect(e.export_name, anim, 1, 1.0, false)
	e.effect_finished.connect(func(_x):
		e.setup_effect.call_deferred(e.export_name, "daiji", -1, 1.0, false)
		if done.is_valid(): done.call(), CONNECT_ONE_SHOT)

func stage_open(ch: int, st: int) -> bool:
	var adv: Array = SaveManager.state.get("adventure", {}).get("adv", [])
	return ch <= adv.size() and adv[ch - 1] is Array and st <= (adv[ch - 1] as Array).size()

# === TAILED BEAST INVASION ===
func open_invasion(_a = null) -> void:
	var h := p.enter(Pages.MAIN, "13", open_invasion)
	var dark := ColorRect.new(); dark.color = Color.BLACK; dark.size = Vector2(Pages.W, Pages.H); h.add_child(dark)
	CCBLoader.place(h, p.pic("bg/gamebg/weishouhuodong"), 640, 0, 0, 0)
	var bi: Dictionary = SaveManager.state.get_or_add("beastInvasion", {"activeBeastId": 7008, "hpRate": 0.0, "damage": 0})
	var b := _beast_row(int(bi.get("activeBeastId", 7008))); var pl := SaveManager.get_player(); var dmg := int(bi.get("damage", 0))
	_beast(h, int(b["id"]), Vector2(1240, -100), -1)
	var a := 10.0 * randf(); var r := 8.0 * randf() if a < 2.0 else (2.0 + 8.0 * randf() if a > 7.0 else 10.0 * randf())
	p.role_stand(h, p.hero(_lead()), 640 - 50 - int(40 * a), 20 + int(15 * r), 1, 0.8)
	var o: Dictionary = p.add_ccb(h, "scene/HDWeiShouCCB", Vector2(640, 0))["outlets"]
	for i in range(6): p.set_text(o, "t%d" % i, p.text(3177 + i))
	p.mv(o["explainContainer"], 635, 5); p.mv(o["rankingContainer"], -635, 635)
	p.mv(o["closeBtn"], 633.6, 633.6); p.mv(o["helpBtn"], 553.6, 633.6); p.mv(o["hpContainer"], 640, 633.6 - o["closeBtn"].size.y)
	p.click(o, "closeBtn", p.back); p.click(o, "helpBtn", p.help_top)
	p.show(o, "cdContainer", false)
	for i in range(6):
		var me := dmg > 0 and i in [0, 5]
		p.set_text(o, "n%d" % i, i + 1 if i < 5 else (1 if me else "------"))
		p.set_text(o, "alt%d" % i, pl.get("name", "") if me or i == 5 else "------"); p.set_text(o, "power%d" % i, dmg if me else "-----")
	o["hp"].pivot_offset = Vector2(0, o["hp"].size.y / 2.0); o["hp"].scale.x = 1.0 - clampf(float(bi.get("hpRate", 0.0)), 0.0, 1.0)
	CCBLoader.place(o["hpContainer"], CCBLoader.sprite(GameData.load_tex("res://assets/heads/%s_h_w.png" % b["icon"])), -48, -44)
	var tm := Timer.new(); tm.wait_time = 3.0; tm.autostart = true; h.add_child(tm)
	tm.timeout.connect(func(): EffectArmature.spawn_number_popup(h, Vector2(790, 240), 1000 + randi() % 9000, true))
	var sel: Button = GameData.make_sprite_btn("gold", "Select Beast", _select_beast, Vector2(168, 38), 17)
	h.add_child(sel); sel.position = Vector2(1155 - 84, 175 - 19)
	p.click(o, "tiaozhanBtn", func():
		v.start_animated_battle(str(b["name"]), [{"id": int(b["role"]), "lv": int(b["level"]), "qlv": 0}], {"silver": 15000, "exp": 80, "rxp": 150}, "weishouhuodong", func(win: bool):
			_beast_hit(bi, b, win); v.refresh_hud(); p.go("13")))

func _beast_hit(bi: Dictionary, b: Dictionary, win: bool) -> void:
	var dmg := int(bi.get("damage", 0)) + (15000 if win else 5000); var rate := float(bi.get("hpRate", 0.0)) + (0.12 if win else 0.04)
	bi["damage"] = dmg; bi["hpRate"] = rate
	if rate >= 1.0:
		var id := int(b["itemId"]); var n := clampi(ceili(dmg / 15000.0), 2, 20); var nm := str(GameData.get_item(id).get("alt", "Tailed Beast Chakra"))
		SaveManager.push_mail("Tailed Beast Defeated (Rank #1)", "Congratulations! You defeated %s and placed Rank #1 with %d total damage.\n\nRewards: %dx %s, 2x Ten Tailed Chakra, 2x Diamond, and 50,000 Silver." % [b["name"], dmg, n, nm], {str(id): n, "6025": 2, "6022": 2, "silver": 50000})
		bi["damage"] = 0; bi["hpRate"] = 0.0
		v.toast("%s defeated! Rank #1 rewards (%dx %s, Ten Tailed Chakra, Diamond) sent to Mail." % [b["name"], n, nm])
	SaveManager.save()

func _select_beast() -> void:
	var h: Control = p.host[Pages.MAIN]; var shield := p.add_dim(h, 160.0 / 255.0)
	var box := CCBLoader.nine(GameData.ui("iRGB32", "RGB_FF_05"), Vector2(660, 490)); CCBLoader.place(shield, box, 640, 320); box.mouse_filter = Control.MOUSE_FILTER_STOP
	var bar := CCBLoader.nine(GameData.ui("iRGB32", "RGB_FF_08"), Vector2(360, 40)); bar.self_modulate = Color8(186, 94, 24); CCBLoader.place(box, bar, 330, 486)
	var t: Label = GameData.make_outline_label("Select Tailed Beast Invasion", 20, Color.WHITE, 4, Color8(86, 36, 8)); t.size = t.get_minimum_size(); CCBLoader.place(bar, t, 180, 21)
	var x := CCBLoader.sprite(GameData.ui("ibutton", "X")); CCBLoader.place(box, x, 648, 480); CCBLoader.bind_click(x, shield.queue_free)
	var bi: Dictionary = SaveManager.state["beastInvasion"]
	for i in range(mini(9, GameData.beasts.size())):
		var b: Dictionary = GameData.beasts[i]; var act := int(b["id"]) == int(bi.get("activeBeastId", 0))
		var c := Control.new(); c.size = Vector2(192, 122); CCBLoader.place(box, c, 26 + (i % 3) * 208, 438 - (i / 3) * 136, 0, 1)
		if act: var e := ColorRect.new(); e.color = Color8(245, 158, 11); e.size = c.size; c.add_child(e)
		var f := CCBLoader.nine(GameData.ui("iRGB32", "RGB_FF_08"), c.size - (Vector2(6, 6) if act else Vector2.ZERO)); f.self_modulate = Color8(255, 242, 206) if act else Color8(250, 244, 234); CCBLoader.place(c, f, 96, 61)
		var ic := CCBLoader.sprite(GameData.load_tex("res://assets/heads/%s_h_w.png" % b["icon"])); ic.scale = Vector2.ONE * minf(68.0 / ic.size.x, 68.0 / ic.size.y); CCBLoader.place(c, ic, 96, 72)
		if act: CCBLoader.place(c, GameData.make_outline_label("ACTIVE", 11, Color.WHITE, 3, Color8(20, 110, 40)), 40, 106)
		CCBLoader.place(c, CCBLoader.label(str(b["name"]), 12, Color8(82, 46, 18), true, 178, HORIZONTAL_ALIGNMENT_CENTER), 96, 22)
		CCBLoader.bind_click(c, func():
			SaveManager.state["beastInvasion"] = {"activeBeastId": int(b["id"]), "hpRate": 0.0, "damage": 0}; SaveManager.save(); open_invasion())
