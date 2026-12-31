extends RefCounted
## Ninja Hut (1), Special Claw (17), the grab animation (ninJaRoomSelect / NinJaCraneSelect), the "new ninja" card and the team page (paibing).
var p: Pages
var v
const FLOOR := [[1, -125, 208], [2, 130, 234], [3, 58, 180], [4, -24, 156], [5, -170, 124], [6, 140, 134], [9, -98, 96], [13, 280, 126], [16, 26, 66], [17, 200, 88]]
const TITLES := [[3156, Color8(29, 146, 190)], [3157, Color8(136, 59, 217)], [3158, Color8(234, 104, 19)]]
const RANK_COL := [Color8(92, 84, 80), Color8(92, 84, 80), Color8(34, 134, 4), Color8(38, 92, 196), Color8(114, 44, 190), Color8(190, 22, 22), Color8(206, 120, 8), Color8(182, 54, 178), Color8(14, 148, 166)]

func _init(pages_) -> void: p = pages_; v = pages_.v

func pages() -> Dictionary:
	return {
		"1": [Pages.MAIN, func(_a): open_claw(false)], "17": [Pages.MAIN, func(_a): open_claw(true)],
		"ninJaRoomSelect": [Pages.MAIN, func(a): open_grab(false, int(a) if a != null else 0)], "NinJaCraneSelect": [Pages.MAIN, func(a): open_grab(true, int(a) if a != null else 0)],
		"gainNinJa": [Pages.TIP, open_gain], "paibing": [Pages.MAIN, open_team],
	}

func _outline(l: Label, col := Color.BLACK, w := 4) -> Label:
	l.add_theme_color_override("font_outline_color", col); l.add_theme_constant_override("outline_size", w); return l

# === CLAW ROOMS ===
func open_claw(special: bool) -> void:
	var page := "17" if special else "1"
	var res := p.ccb(Pages.MAIN, page, "scene/NinJaCraneScene" if special else "scene/NinJaRoomScene", Vector2.ZERO, func(): open_claw(special), 0.0)
	var root: Control = res["root"]
	if special and res["outlets"].has("bg"):
		var bg: Control = res["outlets"]["bg"]; bg.position.x = -(bg.size.x - Pages.W) / 2.0
	else: _crowd(root)
	var x0 := 165.0; p.help_points = []; var ticks: Array = []
	for i in range(3):
		var at := Vector2(x0 + i * 300.0, Pages.H); p.help_points.append(at)
		if special and i == 2: _card50(root, at.x)
		else: ticks.append(_card(root, at.x, i, special))
	_guarantee(root, x0 + 300.0 + 140.0, Pages.H - 210.0, special)
	for b in [["X", 0.99, p.back], ["helpBtn", 0.88, p.help_top], ["h_jian", 0.77, func(): p.go("tujian")]]:
		var s := CCBLoader.sprite(GameData.ui("ibutton", b[0])); CCBLoader.place(root, s, 0.999 * Pages.W, float(b[1]) * Pages.H, 1, 1); CCBLoader.bind_click(s, b[2])
		if b[0] == "X": s.name = "tiro_claw_close"
	var all := func(): for t in ticks: t.call()
	var tm := Timer.new(); tm.wait_time = 1.0; tm.autostart = true; root.add_child(tm); tm.timeout.connect(all)
	all.call()

func _crowd(root: Control) -> void:
	var hold := Control.new(); hold.size = Vector2(Pages.W, Pages.H); hold.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(hold)
	var order := FLOOR.duplicate(); order.sort_custom(func(a, b): return a[2] > b[2])
	for f in order: p.role_stand(hold, int(f[0]), 640.0 + f[1], f[2])
	var bub := CCBLoader.sprite(GameData.ui("iicon", "r_maopao")); bub.visible = false; root.add_child(bub)
	var tf := CCBLoader.label(" ", 22, Color.BLACK, true, 174.0, HORIZONTAL_ALIGNMENT_CENTER); bub.add_child(tf); tf.position = Vector2(24, bub.size.y - 136.0)
	var tm := Timer.new(); tm.wait_time = 2.0; tm.autostart = true; root.add_child(tm)
	tm.timeout.connect(func():
		bub.visible = not bub.visible
		if not bub.visible: return
		var f: Array = FLOOR.pick_random(); tf.text = p.text(randi_range(1, 21))
		CCBLoader.place(root, bub, 640.0 + f[1] - 30.0, f[2] + 100.0, 0, 0))

func _box(root: Control, x: float) -> Control:
	var b := CCBLoader.nine(GameData.ui("iRGB32", "RGB_FF_04"), Vector2(280, 160)); return CCBLoader.place(root, b, x, Pages.H, 0, 1)

## One price box. `kind` 0 basic, 1 advanced, 2 ten-pull; the special room has no basic one. Returns the once-a-second refresh.
func _card(root: Control, x: float, i: int, special: bool) -> Callable:
	var kind := i + 1 if special else i
	var b := _box(root, x)
	CCBLoader.place(b, CCBLoader.label(p.text(TITLES[kind][0]), 28, TITLES[kind][1], true), 140, 150, 0.5, 1)
	CCBLoader.place(b, CCBLoader.sprite(GameData.ui("irenzhewu", "r_zi_3" if kind == 1 and not special else "r_zi_%d" % kind)), 140, 113, 0.5, 1)
	var y := 160.0 - ((104.0 + 10.0 * i) if special else (124.0 if kind == 2 else 94.0))
	var btn := CCBLoader.sprite(GameData.ui("ibutton", "huangse_c")); CCBLoader.place(b, btn, 140, y)
	if not special and kind == 0: btn.name = "tiro_claw_basic"
	var paid := CCBLoader.sprite(GameData.ui("irenzhewu", "r_btn_%d" % kind)); CCBLoader.place(btn, paid, btn.size.x / 2.0, btn.size.y / 2.0)
	var free := CCBLoader.sprite(GameData.ui("irenzhewu", "b_mianfei_zhuaqu")); CCBLoader.place(btn, free, btn.size.x / 2.0, btn.size.y / 2.0); free.visible = false
	CCBLoader.bind_click(btn, func(): _capture(kind, special))
	if special or kind == 2: return func(): pass
	var tf := CCBLoader.label(" ", 20); tf.size = Vector2(280, tf.size.y); tf.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; CCBLoader.place(b, tf, 140, 26)
	return func():
		var st := SaveManager.claw_state(kind); free.visible = bool(st["free"]); paid.visible = not free.visible
		if int(st["wait"]) > 0: tf.text = p.text(3159, [Hud.clock(int(st["wait"]))]); tf.add_theme_color_override("font_color", Color.BLACK)
		else: tf.text = "%s%d/%d" % [p.text(3137), int(st["num"]), int(st["max"])]; tf.add_theme_color_override("font_color", TITLES[2][1])

func _capture(kind: int, special: bool) -> void:
	if not _room(10 if kind == 2 else 1): return
	if not (not special and bool(SaveManager.claw_state(kind)["free"])) and not p.afford("silver" if kind == 0 else "gold", [30000, 298, 2980][kind]): return
	if kind != 2: p.go("NinJaCraneSelect" if special else "ninJaRoomSelect", kind); return
	_show_gains(SaveManager.raffle(special, kind), special)

func _room(n: int) -> bool:
	if SaveManager.get_heros().size() + n > SaveManager.MAX_HEROES: v.toast(p.text(3014)); return false
	return true

## The new ninjas are shown one card after another, last one first (paramList.pop).
func _show_gains(ids: Array, special: bool) -> void:
	v.refresh_hud()
	if ids.is_empty(): open_claw(special); return
	var id = ids.pop_back(); p.go("gainNinJa", {"rid": id, "done": func(): _show_gains(ids, special)})

func _guarantee(root: Control, x: float, y: float, special: bool) -> void:
	var n := int(SaveManager.get_player().get("drawsNewCount" if special else "drawsCount", 0))
	var bar := CCBLoader.nine(GameData.ui("iRGB32", "hei01"), Vector2(220, 18)); CCBLoader.place(root, bar, x, y)
	if n > 0: CCBLoader.place(bar, CCBLoader.nine(GameData.ui("iRGB32", "r_kds9"), Vector2(220.0 * minf(n / 50.0, 1.0), 15)), 0, 9, 0, 0.5)
	CCBLoader.place(root, _outline(CCBLoader.label("Guarantee UR (Choose Any!)" if special else "Guarantee Ninja UR", 22, Color.WHITE, true)), x, y + 30)
	CCBLoader.place(root, _outline(CCBLoader.label("%d/50" % n, 22, Color.WHITE, true)), x + 130, y, 0, 0.5)
	var c := CCBLoader.sprite(GameData.ui("ibutton", "btn_claim")); CCBLoader.place(root, c, x, y - 35)
	CCBLoader.bind_click(c, func():
		if n < 50: p.tip(p.text(1121, [50 - n])); return
		if special: _ur_picker(root)
		else: _show_gains(SaveManager.raffle(false, 50), false))

# === GRAB ANIMATION ===
func open_grab(special: bool, kind: int) -> void:
	var page := "NinJaCraneSelect" if special else "ninJaRoomSelect"
	var res := p.ccb(Pages.MAIN, page, "scene/" + ("NinJaCraneSelect" if special else "NinJaRoomSelect"), Vector2.ZERO, Callable(), 0.0)
	var root: Control = res["root"]; var o: Dictionary = res["outlets"]; var claw: Control = o["container"]; p.show(o, "shibai", false)
	var beam := EffectArmature.new(); root.add_child(beam); root.move_child(beam, 1); beam.position = Vector2(640, 640)
	beam.setup_effect("hengxiangguangzhu", "zongxiangguangzhu", -1, 1.0, false)
	GameData.play_sfx("catchpeople")
	var ids := SaveManager.raffle(special, kind); v.refresh_hud()
	var leave := func(): p.go("17" if special else "1")
	if ids.is_empty(): leave.call(); return
	var anim: CCBAnimator = root.get_meta("ccb_anim"); anim.run("select01")
	anim.sequence_finished.connect(func(seq: String):
		if seq == "select01":
			var r := p.role_stand(claw, int(ids[0]), 100, -400, 1, 1.0, "zhengzha"); r.scale = Vector2(2, 2); anim.run("select02")
		elif seq == "select02":
			var t := root.create_tween(); t.tween_interval(1.0)
			t.tween_callback(func(): GameData.stop_sfx(); p.go("gainNinJa", {"rid": ids[0], "heti": true, "done": leave})))

# === NEW NINJA CARD ===
## arg {rid, done: Callable, heti: offer Soul Fusion, again: Callable for opening another gourd}
func open_gain(a = null) -> void:
	var d: Dictionary = a if a is Dictionary else {"rid": int(a) if a != null else 17}
	var rid := int(d["rid"]); var r := GameData.get_role(rid); var q := int(r.get("quality", 1)); var col := GameData.get_rank_color(q); var h := {"id": rid, "lv": 1, "qlv": 0, "slv": 0}
	var res := p.ccb(Pages.TIP, "gainNinJa", "scene/GainNinJaCCB", Vector2(640, 320)); var root: Control = res["root"]; var o: Dictionary = res["outlets"]
	p.glitter(o["particleBg"], Vector2.ZERO)
	p.set_text(o, "t0", p.text(3144)); o["t0"].add_theme_font_size_override("font_size", 14); CCBLoader.set_text(o["t0"], p.text(3144))
	p.role_stand(root, h, -132, -124)
	var st := GameData.calc_hero_stats(h)
	for t in [["altTF", str(r.get("alt", ""))], ["qualityTF", GameData.get_rank_label(q)], ["zhiziTF", str(GameData.calc_hero_quality(h))]]:
		p.set_text(o, t[0], t[1]); o[t[0]].add_theme_color_override("font_color", col); _outline(o[t[0]], Color.WHITE); o[t[0]].z_index = 1
	for k in ["att", "def", "hp", "agi"]: p.set_text(o, k + "TF", int(st[k]))
	var i := 0
	for s in str(r.get("skill", "")).split("|", false):
		if int(s) > 0: p.skill_box(root, int(s), 0, i, -10 + i * 73, 10); i += 1
	p.set_text(o, "chakratxt", ", ".join(Array(str(r.get("chakra", "")).split("|", false)).map(func(c): return p.text(6099 + int(c)) if int(c) in range(1, 6) else "None")))
	var own: Array = SaveManager.get_heros().keys().filter(func(k): return int(p.hero(k).get("id", 0)) == rid)
	var tx := p.text(3046, [own.size()]).split("|") if own.size() > 1 else PackedStringArray(["", "", ""])
	if own.size() > 1: tx[1] = str(r.get("alt", "")); o["txt1"].add_theme_color_override("font_color", col)
	var x := -183.0
	for j in range(3):
		var l: Label = o["txt%d" % j]; CCBLoader.set_text(l, tx[j]); l.position.x = x; x += l.size.x if tx[j] != "" else 0.0
	var finish := func():
		p.close(Pages.TIP)
		var cb: Callable = d.get("done", Callable())
		if cb.is_valid(): cb.call()
	p.show(o, "goBtn", false)
	var again: bool = d.has("again"); p.show(o, "renzhehulue", again); p.mv(o["okBtn"], -139 if again else 0, -208)
	if again: p.click(o, "renzhehulue", func(): p.close(Pages.TIP); (d["again"] as Callable).call())
	p.click(o, "okBtn", finish)
	if own.size() > 1 and bool(d.get("heti", false)) and p.lv() >= int(str(GameData.get_building_meta(8).get("upLevel", "1")).split("|")[0]):
		p.show(o, "okBtn", false); p.show(o, "goBtn", true)
		p.click(o, "goBtn", func(): p.close(Pages.TIP); p.cur_key = GameData.hkey(own[0]); p.go("8", 1))

# === SPECIAL ROOM WINDOWS (game_patches.js) ===
func _card50(root: Control, x: float) -> void:
	var b := _box(root, x)
	for t in [["Special 50x", 28, Color8(226, 68, 16), 150], ["Get 50 A-UR Ninja", 16, Color8(55, 45, 38), 112], ["Guaranteed 5 UR Ninja", 15, Color8(200, 62, 16), 90]]:
		CCBLoader.place(b, CCBLoader.label(t[0], t[1], t[2], true), 140, t[3], 0.5, 1)
	var btn := CCBLoader.nine(GameData.ui("ibutton", "huangse_c"), Vector2(186, 42)); CCBLoader.place(b, btn, 140, 42)
	CCBLoader.place(btn, CCBLoader.sprite(GameData.ui("iicon", "gold"), 0.72), 26, 21)
	CCBLoader.place(btn, _outline(CCBLoader.label("14900 capture", 19, Color.WHITE, true), Color8(122, 58, 4)), 105, 22)
	CCBLoader.bind_click(btn, func(): _pull50(root))

func _pull50(root: Control) -> void:
	if not _room(50) or not p.afford("gold", 14900): return
	var ids := SaveManager.raffle(true, 5); open_claw(true); _result(p.host[Pages.MAIN].get_child(-1), ids)

## 828x530 window with a brown title plate; returns the panel. `node.free` on the shield closes it.
func _window(root: Control, title: String) -> Array:
	var sh := ColorRect.new(); sh.color = Color(0, 0, 0, 155 / 255.0); sh.size = Vector2(Pages.W, Pages.H); sh.z_index = 25; root.add_child(sh); sh.global_position = Vector2.ZERO
	var pan := CCBLoader.nine(GameData.ui("iRGB32", "RGB_FF_05"), Vector2(828, 530)); sh.add_child(pan); pan.position = Vector2(226, 55)
	var bn := _strip(pan, 360, 40, Color8(186, 94, 24)); CCBLoader.place(pan, bn, 414, 526)
	CCBLoader.place(bn, _outline(CCBLoader.label(title, 21, Color.WHITE, true), Color8(86, 36, 8)), 180, 21)
	var xb := CCBLoader.sprite(GameData.ui("ibutton", "X")); CCBLoader.place(pan, xb, 816, 520); CCBLoader.bind_click(xb, sh.queue_free)
	return [sh, pan]

func _strip(par: Control, w: float, h: float, col: Color) -> Control:
	var n := CCBLoader.nine(GameData.ui("iRGB32", "RGB_FF_08"), Vector2(w, h)); n.self_modulate = col; par.add_child(n); return n

func _btn(par: Control, w: float, h: float, txt: String, style: String, fs: int, x: float, y: float, cb: Callable) -> void: p.crane_btn(par, w, h, txt, style, fs, x, y, cb)

## Six 120x120 hero cards per row. entry = {rid, n, own}
func _grid(pan: Control, h: float, entries: Array, picked: int, on_pick := Callable()) -> ScrollContainer:
	var rows: Array = []
	for i in range(0, entries.size(), 6): rows.append(entries.slice(i, i + 6))
	return p.table(pan, Rect2(30, 530 - 76 - h, 768, h), Vector2(768, 126), rows, func(c, row, _i):
		for j in range(row.size()):
			var e: Dictionary = row[j]; var r := GameData.get_role(int(e["rid"])); var q := clampi(int(r.get("quality", 1)), 1, 8); var sel: bool = int(e["rid"]) == picked
			var k := Control.new(); k.size = Vector2(120, 120); k.mouse_filter = Control.MOUSE_FILTER_PASS; CCBLoader.place(c, k, j * 128 + 4, 3, 0, 0)
			var bg := _strip(k, 120, 120, Color8(255, 224, 152) if sel else {8: Color8(228, 248, 252), 7: Color8(252, 232, 250), 6: Color8(255, 242, 220)}.get(q, Color8(250, 244, 234)))
			if sel:
				var fr := ColorRect.new(); fr.color = Color8(245, 158, 11); fr.size = k.size; fr.mouse_filter = Control.MOUSE_FILTER_IGNORE; k.add_child(fr)
				CCBLoader.place(k, _strip(k, 114, 114, Color8(255, 236, 192)), 60, 60)
			bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
			p.head_box(k, str(r.get("xmlfile", "")), q, 60, 74, 72)
			var rk := GameData.get_rank_label(q); var rw := 28.0 if rk.length() >= 3 else (22.0 if rk.length() == 2 else 16.0)
			_tag(k, 25, 109, 0, rw, 15, Color(RANK_COL[q], 0.92), rk, 10, Color.WHITE)
			if int(e["n"]) > 1: _tag(k, 95, 57, 1, 32 if int(e["n"]) > 9 else 24, 18, Color8(24, 18, 14, 225), "x%d" % int(e["n"]), 13, Color8(255, 242, 168))
			if int(e.get("own", 0)) > 0: _tag(k, 95, 109, 1, 38 if int(e["own"]) == 1 else 26, 15, Color8(16, 138, 68, 235), "Owned" if int(e["own"]) == 1 else "x%d" % int(e["own"]), 9, Color.WHITE)
			var nm := CCBLoader.label(str(r.get("alt", "")), 12, RANK_COL[q], true, 112, HORIZONTAL_ALIGNMENT_CENTER); nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; nm.size = Vector2(112, 30); CCBLoader.place(k, nm, 60, 19)
			if on_pick.is_valid(): CCBLoader.bind_click(k, func(): on_pick.call(int(e["rid"]))))

func _tag(k: Control, x: float, top: float, ax: float, w: float, h: float, bg: Color, txt: String, fs: int, col: Color) -> void:
	var t := ColorRect.new(); t.color = bg; t.size = Vector2(w, h); t.mouse_filter = Control.MOUSE_FILTER_IGNORE; CCBLoader.place(k, t, x, top, ax, 1)
	CCBLoader.place(t, CCBLoader.label(txt, fs, col, true), w / 2.0, h / 2.0)

func _result(root: Control, ids: Array) -> void:
	var w := _window(root, "Special Capture x%d" % ids.size()); var pan: Control = w[1]
	var cnt := {}; var per := {}
	for id in ids:
		cnt[id] = int(cnt.get(id, 0)) + 1; var q := int(GameData.get_role(id).get("quality", 1)); per[q] = int(per.get(q, 0)) + 1
	var es: Array = cnt.keys().map(func(id): return {"rid": id, "n": cnt[id], "q": int(GameData.get_role(id).get("quality", 1)), "alt": str(GameData.get_role(id).get("alt", ""))})
	es.sort_custom(func(a, b): return a["q"] > b["q"] if a["q"] != b["q"] else (a["n"] > b["n"] if a["n"] != b["n"] else a["alt"] < b["alt"]))
	var parts: Array = []
	for q in range(8, 0, -1): if per.has(q): parts.append("%s: %d" % [GameData.get_rank_label(q), per[q]])
	var st := _strip(pan, 768, 30, Color8(232, 214, 184)); CCBLoader.place(pan, st, 30, 462, 0, 0)
	CCBLoader.place(st, CCBLoader.label("Unique: %d / %d   |   %s" % [es.size(), ids.size(), "   ".join(parts)], 15, Color8(92, 56, 26), true), 384, 16)
	_grid(pan, 372, es, 0)
	_btn(pan, 230, 42, "Capture 50x (14900)", "gold", 17, 304, 40, func(): w[0].queue_free(); _pull50(root))
	_btn(pan, 130, 42, "OK", "active", 19, 539, 40, w[0].queue_free)

func _ur_picker(root: Control) -> void:
	var own := {}
	for h in SaveManager.get_heros().values(): own[int(h.get("id", 0))] = int(own.get(int(h.get("id", 0)), 0)) + 1
	var all: Array = GameData.get_roles_by_min_quality(8).map(func(r): return {"rid": int(r["id"]), "n": 1, "own": int(own.get(int(r["id"]), 0)), "alt": str(r.get("alt", ""))})
	var S := {"by": "az", "pick": 0, "nodes": [], "y": 0}
	var w := _window(root, "Claim Guaranteed UR Ninja"); var pan: Control = w[1]
	var bar := _strip(pan, 768, 34, Color8(232, 214, 184)); CCBLoader.place(pan, bar, 30, 458, 0, 0)
	CCBLoader.place(bar, CCBLoader.label("Select 1 UR Ninja (%d available)" % all.size(), 15, Color8(92, 56, 26), true), 14, 18, 0, 0.5)
	CCBLoader.place(pan, _strip(pan, 480, 40, Color8(236, 224, 200)), 30, 40, 0, 0.5)
	var R := {}
	R["draw"] = func():
		for n in S["nodes"]: n.queue_free()
		var top := Control.new(); top.size = pan.size; top.mouse_filter = Control.MOUSE_FILTER_IGNORE; pan.add_child(top)
		all.sort_custom(func(a, b):
			if S["by"] == "unowned" and (a["own"] > 0) != (b["own"] > 0): return a["own"] == 0
			return a["alt"].naturalnocasecmp_to(b["alt"]) < 0)
		var g := _grid(pan, 368, all, S["pick"], func(id):
			S["pick"] = id; S["y"] = S["grid"].scroll_vertical; R["draw"].call())
		S["grid"] = g; S["nodes"] = [top, g]; g.set_deferred("scroll_vertical", S["y"])
		CCBLoader.place(top, CCBLoader.label("Selected: " + str(GameData.get_role(S["pick"]).get("alt", "")) if S["pick"] > 0 else "Tap a UR ninja above to choose", 16, Color8(14, 134, 150) if S["pick"] > 0 else Color8(92, 56, 26), true), 42, 40, 0, 0.5)
		for t in [["Name A-Z", "az", 116, 602], ["Not Owned", "unowned", 122, 730]]:
			_btn(top, t[2], 26, t[0], "active" if S["by"] == t[1] else "neutral", 14, t[3], 475, func(): S["by"] = t[1]; S["y"] = 0; R["draw"].call())
		_btn(top, 150, 42, "Claim", "gold" if S["pick"] > 0 else "muted", 19, 608, 40, func():
			if S["pick"] <= 0: v.toast("Please select a UR ninja first."); return
			w[0].queue_free(); _show_gains(SaveManager.raffle(true, 50, S["pick"]), true))
		_btn(top, 110, 42, "Cancel", "neutral", 17, 743, 40, w[0].queue_free)
	R["draw"].call()

# === TEAM ===
func open_team(_a = null) -> void:
	var res := p.ccb(Pages.MAIN, "paibing", "scene/BuZhenScene", Vector2.ZERO, open_team, 0.0); var root: Control = res["root"]; var o: Dictionary = res["outlets"]; var B: Control = o["bgContainer"]
	p.click(o, "closeBtn", p.back); p.click(o, "helpBtn", p.help_top); p.click(o, "btn_zhanli", func(): p.go("score"))
	p.click(o, "houyuantuanBtn", func(): p.go("houyuantuan")); p.click(o, "zhuhejiBtn", func(): p.go("zuheji"))
	p.help_anchor = o["xuanzheBtn0"]
	var pw: Control = o["powerBg"]; p.number(pw, SaveManager.get_total_cp(), "v", pw.size.x / 2.0 + 20.0, pw.size.y / 2.0)
	var mars := SaveManager.get_deploy_keys()
	for i in range(3):
		var b: Control = o["xuanzheBtn%d" % i]; var at: Vector2 = b.get_meta("cocos_pos")
		var key = mars[i] if i < mars.size() else null
		p.squad_role(B, at.x, at.y + b.size.y / 2.0 + 10.0, i, p.hero(key))
		p.click(o, "xuanzheBtn%d" % i, func():
			var c := CCBLoader.get_global_center(b); var x := c.x + b.size.x / 2.0
			if x + 375.0 > Pages.W: x = c.x - b.size.x - 375.0
			p.select_role(root, x, 10, p.sorted_heroes(), key, func(k): SaveManager.set_deploy_slot(i, GameData.hkey(k)); v.refresh_hud(); open_team()))
