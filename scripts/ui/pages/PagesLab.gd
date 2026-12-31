extends RefCounted
## Laboratory (8): Combine, Soul fusion, Skill transfer, plus the "ninja upgraded" popup.
var p: Pages
var v
var tab := 0
var src = null          # skill transfer source (hero key)
var picked: Array = []  # Combine / fusion sources, first one stands in the left vat
var si := -1
var ti := -1
const MAX_SRC := 10

func _init(pages_) -> void: p = pages_; v = pages_.v

func pages() -> Dictionary:
	return {"8": [Pages.MAIN, open_lab], "updataNinJaScene": [Pages.PROMPT, open_upgraded]}

func _ids(key) -> Array:
	var out: Array = []; var sm = p.hero(key).get("skill", [])
	if sm is Array and sm.size() > 0 and sm[0] is Array: out = sm[0].map(func(x): return int(x) if x != null else 0)
	while out.size() < 5: out.append(0)
	return out

func _cost() -> int:
	if src == null or si < 0 or _ids(src)[si] == 0: return 0
	return p.cost(8, int(GameData.get_skill_upgrade_info(_ids(src)[si], SaveManager.get_hero_skill_star(GameData.hkey(src), 0, si))["eff_q"]) - 1)[1]

func open_lab(a = null) -> void:
	if a != null and int(a) != tab: tab = int(a); picked = []; src = null
	var tar := p.key()
	picked = picked.filter(func(k): return k != tar and not p.hero(k).is_empty())
	if src != null and (GameData.hkey(src) == tar or p.hero(src).is_empty()): src = null
	var res := p.ccb(Pages.MAIN, "8", "scene/ShiYanShiScene", Vector2.ZERO, open_lab, 0.0)
	var root: Control = res["root"]; var o: Dictionary = res["outlets"]; var B: Control = o["bgContainer"]
	p.click(o, "closeBtn", p.back); p.click(o, "helpBtn", p.help_top)
	for k in ["jiantouMov", "dian0", "dian1"]: p.show(o, k, false)
	# vats
	var left = src if tab == 2 else (picked[0] if not picked.is_empty() else null)
	if left != null: p.role_stand(o["box0"], p.hero(left), 190, 164)
	p.role_stand(o["box1"], p.hero(tar), 190, 164, -1)
	for i in range(2): o["box%d" % i].move_child(o["boli%d" % i], -1); p.show(o, "tunshi%d" % i, tab == 0)
	for i in range(3):
		p.show(o, "menu%d" % i, i != tab); p.show(o, "btn%d" % i, i == tab)
		p.click(o, "menu%d" % i, open_lab.bind(i))
	p.show(o, "image_renshuzhuanyi", tab == 2); p.set_text(o, "gold_num", 0)
	p.show(o, "roleHeadContainer", tab != 2); p.show(o, "BarContainer", tab != 2)
	for k in ["txtTF", "txtTF1", "numTF", "numTF1"]: p.set_text(o, k, "")
	if tab == 1: p.set_text(o, "txtTF", p.text(3190))
	if tab != 2:
		_bar(o, p.hero(tar))
		for i in range(1, 10):
			var s: Control = o["roleHead%d" % i]; var at: Vector2 = s.get_meta("cocos_pos")
			CCBLoader.bind_click(s, pick_sources)
			if i < picked.size():
				var hb := p.hero_head(o["roleHeadContainer"], p.hero(picked[i]), at.x, at.y); hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ex := 0; var pt := 0
		for k in picked: ex += GameData.get_hero_total_exp(p.hero(k)); pt += SaveManager._calc_whole_star_point(p.hero(k))
		if ex > 0: p.set_text(o, "txtTF", p.text(6004)); p.set_text(o, "numTF", ex)
		if pt > 0: p.set_text(o, "txtTF1", p.text(6005)); p.set_text(o, "numTF1", pt)
	else: _skills(B, o, tar)
	p.click(o, "xuanzhe0", func():
		if tab != 2: pick_sources()
		else: p.select_role(root, 540, 35, p.sorted_heroes(), src, func(k): src = GameData.hkey(k); si = -1; _same(); open_lab()))
	p.click(o, "xuanzhe1", func(): p.select_role(root, 740 - 375, 35, p.sorted_heroes(), tar, func(k):
		p.cur_key = GameData.hkey(k); ti = -1; _refresh_sources(); open_lab()))
	p.click(o, "btn%d" % tab, _start)
	var mov: Control = o["mov"]; root.move_child(mov, -1); mov.mouse_filter = Control.MOUSE_FILTER_IGNORE; mov.create_tween().tween_property(mov, "modulate:a", 0.0, 0.5).from(1.0)

func _same() -> void: # one ninja cannot stand on both sides
	if src != null and GameData.hkey(src) == p.cur_key:
		for k in p.sorted_heroes(): if GameData.hkey(k) != GameData.hkey(src): p.cur_key = GameData.hkey(k); ti = -1; return

func _refresh_sources() -> void:
	var id := int(p.hero(p.cur_key).get("id", 0)); var q := int(GameData.get_role(id).get("quality", 1))
	picked = picked.filter(func(k):
		var r := int(p.hero(k).get("id", 0)); return (r == id) if tab == 1 else (r != id and int(GameData.get_role(r).get("quality", 1)) <= q))

func _bar(o: Dictionary, h: Dictionary) -> void:
	var q := GameData.hero_rank(h); var n := int(h.get("slv", 0)) % 5; var bg: Control = o["loadingBarBG"]
	for i in range(4): CCBLoader.set_sprite(o["xx%d" % i], GameData.ui("iicon", "quality_xx_%d" % (q if n > i else 0)))
	p.show(o, "xx4", q < 8)
	var need: int = SaveManager._get_pt_up_val(int(GameData.get_role(int(h["id"])).get("quality", 1)), int(h.get("slv", 0))); var pt := int(h.get("pt", 0))
	var pct := 100 if need == 0 else int(100.0 * pt / need)
	if pct > 5:
		var bar := CCBLoader.nine(GameData.ui("iRGB32", "quality_bar_%d" % q), Vector2(bg.size.x * minf(pct, 100) / 100.0, bg.size.y))
		bg.add_child(bar)
	p.set_text(o, "loadingBarTF", "%d / %d" % [pt, need]); o["BarContainer"].move_child(o["loadingBarTF"], -1)
	var tx := [p.text(3089 if n == 4 else 3090), "", ""] if q >= 7 else [p.text(3088).split("|")[0], p.text(6066) + GameData.get_rank_label(q + 1), p.text(3088).split("|")[1]]
	var x := 0.0
	for i in range(3):
		var tf: Label = o["upTxtTF%d" % i]; CCBLoader.set_text(tf, tx[i])
		if i == 1: tf.add_theme_color_override("font_color", GameData.get_rank_color(q)); tf.self_modulate = Color.WHITE
		p.mv(tf, x, 0); x += tf.size.x if tx[i] != "" else 0.0
	var c: Control = o["upTxtContainer"]; c.position.x = 99 - x / 2.0

func _skills(B: Control, o: Dictionary, tar: String) -> void:
	for side in range(2):
		var k = tar if side == 1 else src; var ids := _ids(k) if k != null else [0, 0, 0, 0, 0]; var cur := ti if side == 1 else si
		if cur < 0:
			for i in range(5): if (ids[i] > 0) == (side == 0): cur = i; break
			if cur < 0 or (cur == 4 and side == 1 and p.last_skill_locked()): cur = 0
			if side == 1: ti = cur
			elif src != null: si = cur
		for i in range(5):
			var at := Vector2([160, 990][side], 520 - 100 * i); var lock: bool = i == 4 and ids[i] == 0 and p.last_skill_locked()
			var bg := CCBLoader.sprite(GameData.ui("iicon", "skillBg02" if i == cur and k != null else "skillBg01")); CCBLoader.place(B, bg, at.x, at.y)
			var b := p.skill_box(B, ids[i], 0, i, at.x, at.y, GameData.hkey(k) if k != null else "", {"lock": lock, "arrow": false, "on_tap": func():
				if k == null: return
				if side == 1: ti = i
				elif ids[i] > 0: si = i
				open_lab()})
			b.name = "slot%d_%d" % [side, i]
	p.set_text(o, "gold_num", _cost())

## SYSRoleListScene: two ninjas per row, several can be ticked.
func pick_sources() -> void:
	var h: Control = p.host[Pages.MAIN]; var tar := p.key(); var id := int(p.hero(tar).get("id", 0))
	var busy: Array = (SaveManager.get_deploy_keys() + SaveManager.get_aid_keys()).map(func(k): return GameData.hkey(k))
	var keys := p.sorted_heroes().filter(func(k): return k != tar and not busy.has(k) and (int(p.hero(k)["id"]) == id) == (tab == 1))
	var shield := Button.new(); shield.flat = true; shield.focus_mode = Control.FOCUS_NONE; shield.size = Vector2(Pages.W, Pages.H); shield.z_index = 30; h.add_child(shield)
	shield.pressed.connect(open_lab)
	var box := CCBLoader.nine(GameData.ui("iRGB32", "RGB_FF_05"), Vector2(600, 550)); box.mouse_filter = Control.MOUSE_FILTER_STOP; CCBLoader.place(shield, box, 510, 55, 0, 0)
	CCBLoader.place(box, CCBLoader.sprite(GameData.ui("iicon", "duogerenzhe")), 20, 560, 0, 1)
	CCBLoader.place(box, CCBLoader.sprite(GameData.ui("iicon", "jiantou-up")), 300, 510)
	var dn := CCBLoader.sprite(GameData.ui("iicon", "jiantou-up")); dn.flip_v = true; CCBLoader.place(box, dn, 300, 40)
	var ok := CCBLoader.sprite(GameData.ui("ibutton", "queren"), 1.5); CCBLoader.place(box, ok, 300, 0); CCBLoader.bind_click(ok, open_lab)
	if keys.is_empty(): CCBLoader.place(box, GameData.make_outline_label(p.text(6049), 30, Color.WHITE, 4, Color.BLACK), 300, 275)
	var L := {"t": null}
	var fill := func():
		if L["t"]: L["t"].queue_free()
		var ks := p.sort_keys(keys); var rows: Array = []
		for i in range(0, ks.size(), 2): rows.append(ks.slice(i, i + 2))
		L["t"] = p.table(box, Rect2(37.5, 100, 525, 390), Vector2(525, 90), rows, func(c, pair, _i):
			for j in range(pair.size()):
				var k = pair[j]; var hr := p.hero(k); var cell := Control.new(); cell.size = Vector2(260, 78); cell.position = Vector2(265 * j, 0); c.add_child(cell); cell.mouse_filter = Control.MOUSE_FILTER_PASS
				var o: Dictionary = p.cell_ccb(cell, "scene/SYSRoleCCB")["outlets"]; var col := GameData.get_rank_color(GameData.hero_rank(hr))
				p.show(o, "over", picked.has(k)); p.show(o, "out", not picked.has(k)); p.set_text(o, "t0", p.text(3132))
				p.set_text(o, "nameTF", p.hero_name(hr)); p.set_text(o, "zhiziTF", GameData.calc_hero_quality(hr)); p.set_text(o, "lvTF", "Lv.%d" % int(hr.get("lv", 1)))
				for t in ["nameTF", "zhiziTF"]: o[t].add_theme_color_override("font_color", col); o[t].self_modulate = Color.WHITE
				p.hero_head(cell, hr, 45, 39)
				var press_pos := [Vector2(-9999.0, -9999.0)]
				cell.gui_input.connect(func(e: InputEvent):
					if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
						if e.pressed:
							press_pos[0] = e.global_position
						else:
							var moved: float = e.global_position.distance_to(press_pos[0])
							var had_press: bool = press_pos[0].x > -9000.0
							press_pos[0] = Vector2(-9999.0, -9999.0)
							if had_press and not DragScroll.dragged and moved < 14.0:
								GameData.play_sfx("click")
								if _toggle(k):
									p.show(o, "over", picked.has(k))
									p.show(o, "out", not picked.has(k))))
		p.keep_scroll(L["t"], "lab_sources_%d" % tab)
	fill.call(); p.sort_bar(box, 37.5, 454, 525, fill)

func _toggle(k) -> bool:
	if picked.has(k): picked.erase(k); return true
	var tid := _blocked([k]); var q := int(GameData.get_role(int(p.hero(p.cur_key)["id"])).get("quality", 1))
	if picked.size() >= MAX_SRC: v.toast(p.text(6112, [MAX_SRC])); return false
	if tab == 0 and int(GameData.get_role(int(p.hero(k)["id"])).get("quality", 1)) > q: v.toast(p.text(3012)); return false
	if (p.hero(k).get("equip", []) as Array).any(func(e): return e != null and str(e) != "" and str(e) != "0"): tid = 7117
	if tid > 0: v.toast(p.text(tid)); return false
	if tab == 1 and _fused(picked + [k]) > _cap(): v.toast(p.text(3048, [_cap()])); return false
	picked.append(k); return true

func _cap() -> int: return SaveManager._get_max_qlv(int(GameData.get_role(int(p.hero(p.cur_key)["id"])).get("quality", 1)))
func _fused(list: Array) -> int: return list.reduce(func(a, k): return a + int(p.hero(k).get("qlv", 0)) + 1, int(p.hero(p.cur_key).get("qlv", 0)))

## Text id of the formation a ninja is still part of, 0 = free.
func _blocked(list: Array) -> int:
	var st: Dictionary = SaveManager.state
	var groups := {7119: SaveManager.get_deploy_keys(), 7118: st.get("roleData", {}).get("rings", []), 7121: st.get("clan", {}).get("army", []), 7120: st.get("war", {}).get("team", []) + [st.get("pracInfo", {}).get("hid", -1)]}
	for id in groups:
		var g: Array = (groups[id] as Array).map(func(k): return GameData.hkey(k) if k != null else "")
		for k in list: if g.has(GameData.hkey(k)): return id
	return 0

func _start() -> void:
	var list: Array = [src] if tab == 2 else picked
	if list.is_empty() or list[0] == null: v.toast(p.text(3009)); return
	if tab == 2:
		var a: int = _ids(src)[si]; var b: int = _ids(p.cur_key)[ti]
		if int(SaveManager.get_player().get("gold", 0)) < _cost(): v.toast(p.text(1020)); return
		if a == 0: v.toast(p.text(3042)); return
		if b > 0: p.tip(p.text(3040, [p.prop(a)["alt"], p.prop(b)["alt"]]), _run)
		else: _run()
		return
	var tid := _blocked(list)
	if tid > 0: v.toast(p.text(tid)); return
	if tab == 1 and _fused(list) > _cap(): v.toast(p.text(3048, [_cap()])); return
	var with := list.filter(func(k): return _ids(k).any(func(s): return s > 0))
	if with.is_empty(): _run()
	else: p.tip(p.text(3043, [GameData.get_role(int(p.hero(with[-1])["id"])).get("alt", "")]), _run)

func _run() -> void:
	p.close(Pages.PROMPT)
	var tar := p.key(); var h := p.hero(tar); var slv := int(h.get("slv", 0)); var was := tab
	var r := SaveManager.lab_exchange(tab, tar, [src] if tab == 2 else picked, si, ti)
	if int(r["res"]) != 0: v.toast(p.text(int(r["res"]), [r.get("param", "")])); return
	picked = []
	if tab == 0:
		var s := p.text(3027, [r["exp"]])
		if int(h.get("rxp", 0)) <= int(r["exp"]): s += "," + p.text(3047, [int(h["lv"])])
		if int(r["pt"]) > 0: s += "," + p.text(3091, [r["pt"]])
		v.toast(s)
	si = -1; ti = -1; GameData.play_sfx("transport"); v.refresh_hud(); open_lab()
	var host: Control = p.host[Pages.MAIN]; var shield := Control.new(); shield.size = Vector2(Pages.W, Pages.H); shield.mouse_filter = Control.MOUSE_FILTER_STOP; host.add_child(shield)
	var boli: Array = []
	for n in ["boli0", "boli1"]: var b: Control = host.find_child(n, true, false); boli.append(b.get_global_rect().get_center() - Vector2(0, 20))
	var play := func(i: int, done: Callable):
		var e := EffectArmature.new(); shield.add_child(e); e.position = boli[i]; e.scale = Vector2.ONE * 2.0; e.effect_finished.connect(func(_x): done.call()); e.setup_effect("fazhen", "", 1, 1.0, true)
	play.call(0, func(): play.call(1, func():
		shield.queue_free()
		if was == 1 or (was == 0 and slv != int(h.get("slv", 0))): p.go("updataNinJaScene", {"key": tar, "fuse": was == 1})
		elif was == 2: v.toast(p.text(6025, [GameData.get_role(int(h["id"])).get("alt", ""), p.prop(r["sid"])["alt"]]))))

## UpdataNinJaScene: stats before and after a grade-up or fusion. {key, fuse}
func open_upgraded(a = null) -> void:
	var key = a["key"] if a is Dictionary else p.key(); var h := p.hero(key); var id := int(h["id"]); var fuse: bool = a is Dictionary and bool(a.get("fuse", false))
	var res := p.ccb(Pages.PROMPT, "updataNinJaScene", "scene/UpdataNinJaCCB", Vector2(640, 320)); var o: Dictionary = res["outlets"]; var root: Control = res["root"]
	p.role_stand(root, h, -132, -124); p.click(o, "okBtn", func(): p.close(Pages.PROMPT))
	var q := GameData.hero_rank(h); var col := GameData.get_rank_color(q)
	var now := {"id": id, "lv": h.get("lv", 1), "qlv": h.get("qlv", 0), "slv": h.get("slv", 0)}; var old := now.duplicate(); var f := "qlv" if fuse else "slv"; old[f] = maxi(0, int(old[f]) - 1)
	p.set_text(o, "t0", p.text(3144)); p.set_text(o, "t1", p.text(3132)); p.set_text(o, "altTF", p.hero_name(h)); p.set_text(o, "qualityTF", GameData.get_rank_label(q))
	p.set_text(o, "zhiziTF", GameData.calc_hero_quality(old)); p.set_text(o, "zhiziTF0", GameData.calc_hero_quality(now))
	for k in ["altTF", "qualityTF", "zhiziTF", "zhiziTF0"]:
		o[k].add_theme_color_override("font_color", col); o[k].self_modulate = Color.WHITE; o[k].add_theme_color_override("font_outline_color", Color.WHITE); o[k].add_theme_constant_override("outline_size", 2)
	var s0 := GameData.calc_hero_stats(old); var s1 := GameData.calc_hero_stats(now)
	for k in ["att", "def", "hp", "agi"]: p.set_text(o, k + "TF", int(s0.get(k, 0))); p.set_text(o, k + "TF0", int(s1.get(k, 0)))
	for i in range(4): CCBLoader.set_sprite(o["xx%d" % i], GameData.ui("iicon", "quality_xx_%d" % (q if int(h.get("slv", 0)) % 5 > i else 0)))
	var n := SaveManager.get_heros().values().filter(func(x): return x is Dictionary and int(x.get("id", 0)) == id).size()
	var parts := p.text(3046, [n]).split("|"); var x: float = (o["txt0"].get_meta("cocos_pos") as Vector2).x
	for i in range(3):
		var tf: Label = o["txt%d" % i]; CCBLoader.set_text(tf, "" if n < 2 else (str(GameData.get_role(id).get("alt", "")) if i == 1 else parts[mini(i, parts.size() - 1)]))
		if i == 1: tf.add_theme_color_override("font_color", GameData.get_rank_color(int(GameData.get_role(id).get("quality", 1)))); tf.self_modulate = Color.WHITE
		p.mv(tf, x, (tf.get_meta("cocos_pos") as Vector2).y); x += tf.size.x
