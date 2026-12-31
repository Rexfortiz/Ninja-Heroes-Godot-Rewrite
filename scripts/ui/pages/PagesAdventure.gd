extends RefCounted
## World map, chapter stage graph, stage window and the result of auto battles.
var p: Pages
var v
var type := 1          # 1 = Normal, 2 = Hard
var ch := 1
var stage := 1
var map: Control       # adventureBg, zooms in behind an open chapter
var glow: Control
var tabs := {}

func _init(pages_) -> void: p = pages_; v = pages_.v

func pages() -> Dictionary:
	return {
		"adventure": [Pages.MAIN, open_map], "adventureChapter": [Pages.CONTENT, open_chapter],
		"adventureStage": [Pages.VIEW, open_stage], "adventureStageOut": [Pages.VIEW, open_out],
	}

# === PROGRESS (AdventureData) ===
func _done(t: int, c: int) -> Array:
	var a: Array = SaveManager.state.get_or_add("adventure", {"adv": [[]], "eadv": []}).get_or_add("adv" if t == 1 else "eadv", [])
	if c > a.size(): return []
	return a[c - 1] if a[c - 1] is Array else [a[c - 1]]

func _has(t: int, c: int, st: int) -> bool:
	return _done(t, c).any(func(x): return int(x) == -1 or int(x) == st)

func row(t: int, c: int, st: int) -> Dictionary: return GameData.get_story_stage(t, c, st)

func chapter(t := type) -> int:
	if t == 1: return clampi((SaveManager.state.get("adventure", {}).get("adv", []) as Array).size(), 1, 14)
	var a := clampi((SaveManager.state.get("adventure", {}).get("eadv", []) as Array).size(), 1, 14)
	while a > 1 and _done(1, a).is_empty(): a -= 1
	return a

## 0 = locked, 1 = beaten, 2 = open but not beaten yet.
func open_num(t: int, c: int, st: int) -> int:
	var r := row(t, c, st)
	if r.is_empty(): return 0
	if _has(t, c, st): return 1
	var pre := int(r.get("preStage", 0))
	if t == 1:
		if c > chapter(1): return 0
		return 2 if pre == 0 or _has(1, c, pre) else 0
	var base := int(r.get("commonStage", 0)); var ok := false
	for x in GameData.adventures:
		if int(x["id"]) == base: ok = _has(1, c, int(x["stage"])); break
	return 2 if ok and (pre == 0 or _has(2, c, pre)) else 0

## Next main stage to beat; on the last chapter the last main stage once all are beaten, else -1.
func max_stage(c: int) -> int:
	var last := -1; var all := true
	for r in GameData.get_story_stages_in_chapter(1, c):
		if int(r.get("mainThread", 0)) != 1: continue
		var n := open_num(1, c, int(r["stage"]))
		if n == 2: return int(r["stage"])
		if n == 0: all = false
		last = int(r["stage"])
	return last if c == 14 and all else -1

## Stage whose villager appears as the story icon of the menu.
func current_stage_row() -> Dictionary:
	return row(1, chapter(1), max_stage(chapter(1))) if type == 1 else {}

## Marks a stage as beaten; the next chapter opens once every main stage of this one is done.
func beat(t: int, c: int, st: int) -> bool:
	if _has(t, c, st): return false
	var a: Array = SaveManager.state["adventure"]["adv" if t == 1 else "eadv"]
	while a.size() < c: a.append([])
	if not (a[c - 1] is Array): return false
	a[c - 1].append(st)
	if c < 14 and a.size() == c and GameData.get_story_stages_in_chapter(t, c).all(func(r): return int(r.get("mainThread", 0)) != 1 or _has(t, c, int(r["stage"]))): a.append([])
	SaveManager.save()
	return true

# === WORLD MAP ===
func open_map(_a = null) -> void:
	var h := p.enter(Pages.MAIN, "adventure", open_map)
	GameData.play_bgm("homeSound0")
	var sc := ScrollContainer.new(); sc.name = "tiro_map_sc"; sc.size = Vector2(Pages.W, Pages.H)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER; sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	h.add_child(sc)
	var inner := Control.new(); inner.custom_minimum_size = Vector2(1432, Pages.H); inner.mouse_filter = Control.MOUSE_FILTER_PASS; sc.add_child(inner)
	var o: Dictionary = p.add_ccb(inner, "scene/AdventureView", Vector2.ZERO)["outlets"]
	map = o["adventureBg"]; glow = o["adven_Bg"]
	map.pivot_offset = Vector2(0, map.size.y)
	map.mouse_filter = Control.MOUSE_FILTER_PASS
	for k in o: if str(k).begins_with("xian") or k == "buildNodes": o[k].mouse_filter = Control.MOUSE_FILTER_IGNORE
	if type == 2:
		var e := p.pic("bg/ibg/eliteAdventureBg"); e.mouse_filter = Control.MOUSE_FILTER_IGNORE; map.add_child(e); e.position = Vector2.ZERO
	for n in [o["xianGroup"], glow, o["buildNodes"]]: map.move_child(n, -1) # above the clouds
	var now := chapter()
	for i in range(1, 15):
		var a: Control = o["adven_%d" % i]
		a.visible = i <= now; o["adven_%d_n" % i].visible = i <= now
		o["adven_%d_n" % i].mouse_filter = Control.MOUSE_FILTER_IGNORE
		if i < 14: o["xian%d" % i].visible = i < now
		if i <= now: CCBLoader.bind_click(a, func(): p.go("adventureChapter", {"ch": i}))
	var at: Control = o["adven_%d" % now]
	glow.position = (o["buildNodes"] as Control).position + at.position + at.pivot_offset
	var u: Dictionary = p.add_ccb(h, "scene/AdventureScene", Vector2.ZERO)["outlets"]
	tabs = u
	u["adven_15"].visible = type == 2; u["adven_15_n"].visible = type == 1
	u["adven_16"].visible = type == 1; u["adven_16_n"].visible = type == 2
	for t in [1, 2]: CCBLoader.bind_click(u["adven_15" if t == 1 else "adven_16"], func(): type = t; open_map())
	if type == 2:
		(func(): for c in h.get_children(): if c is Hud: c._up["quest"].visible = false).call_deferred.call_deferred()

## The map grows 1.5 times towards the current chapter while a chapter is open.
func _zoom(on: bool) -> void:
	if not is_instance_valid(map) or not p.is_open("adventure"): return
	glow.visible = not on
	for c in p.host[Pages.MAIN].get_children(): if c is Hud: c.show_btn(not on)
	var to := Vector2(0, 0)
	if on:
		var n: Control = map.find_child("adven_%d" % chapter(), true, false)
		var at := Vector2(640, 320)
		if n: at = Vector2(n.position.x + n.pivot_offset.x, map.size.y - n.position.y - n.pivot_offset.y)
		to = Vector2(clampf(-320.0 + 1.5 * (640.0 - at.x), -640.0, 0.0), clampf(-160.0 + 1.5 * (320.0 - at.y), -320.0, 0.0))
	if map.has_meta("tw"): (map.get_meta("tw") as Tween).kill()
	if not map.has_meta("home"): map.set_meta("home", map.position)
	var end: Vector2 = map.get_meta("home") + Vector2(to.x + (10.0 if on else 0.0), -to.y - (10.0 if on else 0.0))
	var tw := map.create_tween().set_parallel()
	map.set_meta("tw", tw)
	tw.tween_property(map, "scale", Vector2.ONE * (1.5 if on else 1.0), 0.17); tw.tween_property(map, "position", end, 0.17)

# === CHAPTER ===
func open_chapter(a = null) -> void:
	if a is Dictionary: ch = int(a.get("ch", ch)); type = int(a.get("type", type))
	elif a != null: ch = int(a)
	if not p.is_open("adventure"): open_map()
	var h := p.enter(Pages.CONTENT, "adventureChapter", open_chapter)
	p.add_dim(h)
	_zoom.call_deferred(true)
	var m: Array = GameData.adventure_maps.get("chapter%d" % ch, [])
	var cols := 0
	for r in m: cols = maxi(cols, r.size())
	var w := 60.0 * cols; var fits := w < Pages.W - 200.0
	var x0 := Pages.W / 2.0 - w / 2.0 if fits else 100.0; var y0 := 370.0 - 30.0 * m.size()
	var sc := ScrollContainer.new(); sc.name = "tiro_chapter_sc"; sc.size = Vector2(Pages.W, Pages.H)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER; sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	h.add_child(sc)
	var box := Control.new(); box.custom_minimum_size = Vector2(Pages.W if fits else w + 260.0, Pages.H); box.mouse_filter = Control.MOUSE_FILTER_PASS; sc.add_child(box)
	var next := Vector2.INF
	for y in range(m.size()):
		for x in range(m[y].size()):
			var n := int(m[y][x]); var at := Vector2(x0 + 60.0 * x, y0 + 60.0 * y)
			if n == 0: continue
			if n < 0:
				var l := CCBLoader.sprite(GameData.ui("iadventure", "guanka_lianjie")); l.mouse_filter = Control.MOUSE_FILTER_IGNORE
				CCBLoader.place_free(box, l, at)
				if n == -2: l.pivot_offset = l.size / 2.0; l.rotation_degrees = 90
				continue
			if _node(box, n, at) == 2 and int(row(type, ch, n).get("mainThread", 0)) == 1: next = at
	if next != Vector2.INF:
		if not (chapter(1) == 1 and max_stage(1) < 4):
			var g: Control = CCBLoader.instantiate("scene/AdventureStageTexiao", Vector2.ZERO)["root"]
			g.z_index = 10; g.position = next; box.add_child(g)
			for c in g.find_children("*", "Control", true, false): c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sc.set_deferred("scroll_horizontal", int(next.x - 640.0))
	var o: Dictionary = p.add_ccb(h, "scene/AdventureChapterMenu", Vector2(Pages.W - 10, Pages.H - 10))["outlets"]
	o["duihuanGuang"].visible = p.can_compose_hero(); o["jiangliGuang"].visible = p.has_daily_reward()
	p.click(o, "duihuan", func(): p.go("compose", 2)); p.click(o, "jiangli", func(): p.go("huodong"))
	p.click(o, "closeBtn", func(): p.close(Pages.CONTENT))
	var gone := Node.new(); h.add_child(gone); gone.tree_exiting.connect(func(): _zoom.call_deferred(false)) # any way of closing zooms the map back

func _node(box: Control, n: int, at: Vector2) -> int:
	var r := row(type, ch, n); var open := open_num(type, ch, n)
	var kind := clampi(int(r.get("mainThread", 1)), 1, 3)
	var c := Control.new(); c.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.position = at; c.z_index = 2; box.add_child(c)
	var add := func(tex: Texture2D, x: float, y: float, sc := 1.0) -> TextureRect:
		var s := CCBLoader.sprite(tex, sc); s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		CCBLoader.place_free(c, s, Vector2(x, -y)); return s
	add.call(GameData.ui("iadventure", "guankaBg_kai" if open else "guankaBg_guan"), 0.0, 0.0)
	var label := int(r.get("stageLabel", 0))
	if label > 0:
		var e := str(r.get("enemy", "")).split("|")
		var t := GameData.get_head_tex(str(GameData.get_role(int(e[mini(label, e.size()) - 1])).get("xmlfile", "")))
		if t:
			var hd: TextureRect = add.call(t, 2.0, 2.0, maxf(68.0 / t.get_width(), 68.0 / t.get_height()))
			if open == 0: hd.modulate = Color8(150, 150, 150)
	var ring: TextureRect = add.call(GameData.ui("iadventure", "guankaBg0%d" % (kind * 2 - (1 if open else 0))), 6.0 if kind == 2 else 0.0, 2.0 if kind == 2 else 0.0)
	ring.name = "tiro_stage_%d_%d" % [ch, n]
	if label <= 0: add.call(GameData.ui("iadventure", "guanka_kai" if open else "guanka_guan"), 0.0, 0.0)
	if open == 0: add.call(GameData.ui("iadventure", "guan_lock"), -30.0, 18.0)
	else:
		CCBLoader.bind_click(ring, func(): p.go("adventureStage", {"ch": ch, "stage": n, "type": type}))
	return open

# === STAGE WINDOW ===
func open_stage(a = null) -> void:
	if a is Dictionary: ch = int(a.get("ch", ch)); stage = int(a.get("stage", stage)); type = int(a.get("type", type))
	var r := row(type, ch, stage); var sweep := open_num(type, ch, stage) == 1
	var res := p.ccb(Pages.VIEW, "adventureStage", "scene/AdventureStageCCB", Vector2(640, 320), open_stage)
	var o: Dictionary = res["outlets"]; var root: Control = res["root"]
	for i in range(4): p.set_text(o, "t%d" % i, p.text(3185 + i))
	for k in ["LeftTTF", "LeftValueTTF", "LeftValueMaxTTF", "resetBtn", "saodang0"]: p.show(o, k, false)
	for k in ["shaodaoBg", "shaodao10", "shaodang", "SaodangValueTTF"]: p.show(o, k, sweep)
	p.set_text(o, "SaodangValueTTF", "10"); p.set_text(o, "altTF", "%d-%d   %s" % [ch, stage, r.get("desc", "")]); p.set_text(o, "energyTF", int(r.get("energy", 0)))
	var pos := [Vector2(-140, -70), Vector2(-60, -70), Vector2(-140, -150), Vector2(-60, -150), Vector2(20, -150)]
	var i := 0
	for k in ["exp", "silver"]:
		if int(r.get(k, 0)) > 0: p.item_box(root, k, int(r[k]), pos[i].x, pos[i].y); i += 1
	if i == 1: i = 2
	for d in Pages.rewards(str(r.get("firstItem", ""))):
		if i < 5: p.item_box(root, d[0], 1, pos[i].x, pos[i].y); i += 1
	var e := str(r.get("enemy", "")).split("|", false)
	for j in range(mini(3, e.size())):
		var b := p.hero_head(root, {"id": int(e[j])}, -140.0 + 80.0 * j, 10.0, 64.0)
		CCBLoader.bind_click(b, func(): InfoTip.open(p, b, {"id": int(e[j])}))
	p.click(o, "closeBtn", func(): p.close(Pages.VIEW))
	p.click(o, "shaodang", func(): _sweep(1)); p.click(o, "shaodao10", func(): _sweep(10)); p.click(o, "gotoGameBtn", _fight)

func _sweep(n: int) -> void:
	var r := row(type, ch, stage); var per := maxi(1, int(r.get("energy", 5))); var have := int(SaveManager.get_player().get("energy", 0))
	if n > 1 and have >= per: n = mini(n, have / per)
	if not p.pay("energy", per * n): return
	var got := {}
	var first: Array = Pages.rewards(str(r.get("firstItem", "")))
	for _i in range(n):
		for d in first:
			if randf() < (0.7 if first.size() == 1 else 0.45): got[d[0]] = int(got.get(d[0], 0)) + int(d[1])
	if n >= 2 and got.is_empty() and not first.is_empty():
		var d: Array = first.pick_random(); got[d[0]] = int(d[1])
	var list: Array = got.keys().map(func(k): return [k, got[k]])
	for k in ["silver", "exp", "rxp"]: list.append([k, int(r.get(k, 0)) * n])
	p.grant(list)
	p.go("adventureStageOut", list)

## Result of an auto battle.
func open_out(a = null) -> void:
	var res := p.ccb(Pages.VIEW, "adventureStageOut", "scene/AdventureStageOutCCB", Vector2(640, 320))
	var o: Dictionary = res["outlets"]
	p.set_text(o, "t0", p.text(3183)); p.set_text(o, "t1", p.text(3184))
	p.set_text(o, "altTF", "%d-%d   %s" % [ch, stage, row(type, ch, stage).get("desc", "")])
	var list: Array = (a if a is Array else []).filter(func(x): return int(x[1]) > 0)
	for i in range(6):
		var s: Control = o["item%d" % i]
		s.visible = i < list.size()
		if s.visible: p.item_box(s, list[i][0], int(list[i][1]), 35, 35)
	p.click(o, "closeBtn", func(): p.go("adventureStage"))

# === BATTLE ===
func _fight() -> void:
	var r := row(type, ch, stage); var t := type; var c := ch; var st := stage
	if not p.pay("energy", int(r.get("energy", 5))): return
	var talk := func(id: String, then: Callable):
		if int(r.get(id, 0)) > 0 and p.npc_talk.has(int(r[id])): p.go("dialogue", {"id": int(r[id]), "done": then})
		else: then.call()
	var lvs := str(r.get("level", "1")).split("|"); var enemies: Array = []
	for e in str(r.get("enemy", "9|10")).split("|", false):
		enemies.append({"id": int(e), "lv": maxi(1, int(lvs[mini(enemies.size(), lvs.size() - 1)])), "qlv": 0})
	var win := {"silver": int(r.get("silver", 0)), "exp": int(r.get("exp", 0)), "rxp": int(r.get("rxp", 0))}
	# First win gives every listed item, later wins sometimes one of them.
	var first: Array = Pages.rewards(str(r.get("firstItem", "")))
	if not _has(t, c, st): for d in first: win[str(d[0])] = int(win.get(str(d[0]), 0)) + int(d[1])
	elif not first.is_empty() and randf() < 0.45: win[str(first.pick_random()[0])] = 1
	var before := chapter(t)
	var finish := func(won: bool):
		if won: beat(t, c, st)
		talk.call("afterBattle", func():
			var to := chapter(t) if chapter(t) > before else c
			open_map(); open_chapter({"ch": to, "type": t}))
	var opts: Dictionary = {
		"on_win": func(): beat(t, c, st),
		"intro": func(go: Callable): talk.call("beforeBattle", go),
		"retry": func(): return p.pay("energy", int(r.get("energy", 5)))
	}
	# Authentic tutorial battles 2-4 (TiroData.setCombat for Stages 1-1, 1-2, 1-3 on first clear)
	if t == 1 and c == 1 and st in [1, 2, 3] and not _has(1, 1, st):
		var dkeys: Array = SaveManager.get_deploy_keys()
		var lead_rid: int = int(p.hero(dkeys[0]).get("id", 17)) if (not dkeys.is_empty() and dkeys[0] != null) else 17
		var e0: int = int(enemies[0]["id"]) if not enemies.is_empty() else 9
		if st == 1:
			opts["script"] = [[[[lead_rid, 200]], [[e0, 200]]], [[0, 2000, 35], [1, 1133, 41], [1, 1131, 96], [0, 1151, 165]]]
		elif st == 2:
			opts["script"] = [[[[17, 200]], [[e0, 1000]]], [[0, 1125, 78], [1, 1116, 90], [0, 2000, 35], [1, 1042, 102], [0, 1151, 887]]]
		else:
			opts["script"] = [[[[17, 200]], [[e0, 200]]], [[0, 1125, 46], [1, 1009, 74], [0, 2000, 32], [1, 2001, 33], [1, 1025, 75], [0, 1152, 122]]]
		opts["show_result"] = true
	v.start_animated_battle("Story %d-%d" % [c, st], enemies, win, str(r.get("bg", "shulin")), finish, opts)
