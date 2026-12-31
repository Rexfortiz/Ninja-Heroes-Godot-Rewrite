extends Control
class_name InfoTip
## InforTip of cocos-web: dark bubble with the data of an item, skill or ninja next to the touched box.
## A press outside closes it without swallowing the press.

const TW := 240.0
var p: Pages
var wn := 0.0
var hn := 0.0
var body := Control.new()
var bg := NinePatchRect.new()
var at := Rect2()
static var cur: InfoTip = null

static func hide_tip() -> void:
	if is_instance_valid(cur): cur.queue_free()
	cur = null

## data: {id, lv, props, refineProps, s, c, idx} (item), {id, key, type, idx} (skill) or a plain String.
## opts: have (equipment worn, for the set list), up (skill upgrade row), changed (Callable), buttons [[ibutton frame, x from left (< 0 = from right), Callable]], note
static func open(pages: Pages, target: Control, data, opts := {}) -> InfoTip:
	hide_tip()
	var t := InfoTip.new(); cur = t; t.p = pages
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE; t.z_index = 60
	pages.host[Pages.TIP].get_parent().add_child(t)
	var inv: Transform2D = t.get_global_transform().affine_inverse() * target.get_global_transform()
	t.at = Rect2(inv * Vector2.ZERO, inv.basis_xform(target.size)).abs()
	t.bg.texture = GameData.ui("iRGB32", "RGB32_01"); t.bg.mouse_filter = Control.MOUSE_FILTER_STOP
	for m in ["left", "right", "top", "bottom"]: t.bg.set("patch_margin_" + m, 10)
	t.add_child(t.bg); t.bg.add_child(t.body); t.body.position = Vector2(10, 10); t.body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if data is String: t._val(data, 0.0)
	else: t._fill(data, opts)
	if opts.has("note"): t._line(true); t._tip(str(opts["note"]), false)
	var btns: Array = opts.get("buttons", []) as Array
	if not btns.is_empty():
		var b_count: int = btns.size()
		t.wn = maxf(t.wn, 320.0 if b_count >= 3 else TW)
		for bi in range(b_count):
			var b: Array = btns[bi]
			var s := CCBLoader.sprite(GameData.ui("ibutton", b[0]))
			var bx: float = (t.wn / float(b_count)) * (float(bi) + 0.5) if b_count >= 3 else (float(b[1]) if float(b[1]) >= 0.0 else t.wn + float(b[1]))
			CCBLoader.place_free(t.body, s, Vector2(bx, t.hn + 30))
			CCBLoader.bind_click(s, func(): hide_tip(); (b[2] as Callable).call())
		t.hn += 50.0
	t._layout()
	return t

func _layout() -> void:
	bg.size = Vector2(wn + 20.0, hn + 20.0)
	var x := at.position.x + 5.0
	if x + bg.size.x > Pages.W: x = at.end.x - bg.size.x
	var top := at.position.y - 5.0 - bg.size.y
	if top < 0.0: top = at.end.y + 5.0
	if top + bg.size.y > Pages.H: top = Pages.H - bg.size.y - 5.0
	bg.position = Vector2(maxf(0.0, x), maxf(0.0, top))

func _input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and not bg.get_global_rect().has_point(get_canvas_transform().affine_inverse() * e.position): hide_tip()

# === ROWS ===
func _key(txt: String) -> void:
	var l := CCBLoader.label(txt, 20); body.add_child(l); l.position = Vector2(0, hn)

func _val(v, x: float) -> Label:
	var l := CCBLoader.label(str(v), 20)
	if l.size.x > TW: l = CCBLoader.label(str(v), 20, Color.WHITE, false, TW)
	body.add_child(l); l.position = Vector2(x, hn)
	wn = maxf(wn, x + l.size.x); hn += l.size.y
	return l

func _line(gray := false, w := 0.0) -> void:
	var c := ColorRect.new(); c.color = Color8(128, 128, 128, 150) if gray else Color8(250, 250, 250, 150)
	c.size = Vector2(w if w > 0.0 else wn, 2); c.position = Vector2(0, hn + 3.0); c.mouse_filter = Control.MOUSE_FILTER_IGNORE; body.add_child(c)

func _tip(txt: String, line := true, col := Color.WHITE) -> void:
	var l := CCBLoader.label(txt, 18, col, false, TW); body.add_child(l); l.position = Vector2(0, hn + 10.0)
	wn = maxf(wn, l.size.x)
	if line: _line(true)
	hn += l.size.y + 10.0

func _head(alt: String, q: int, lv := 0) -> void:
	var l := CCBLoader.label(alt, 24, Color.WHITE if q <= 1 else GameData.get_rank_color(q), true)
	l.add_theme_color_override("font_outline_color", Color.BLACK); l.add_theme_constant_override("outline_size", 3)
	body.add_child(l); wn = l.size.x
	if lv > 0:
		var n := CCBLoader.label("[+%d]" % lv, 20, Color8(146, 176, 94)); body.add_child(n)
		n.position = Vector2(l.size.x + 5.0, (l.size.y - n.size.y) / 2.0); wn += 5.0 + n.size.x
	hn = l.size.y + 10.0

# === CONTENT ===
func _fill(d: Dictionary, opts: Dictionary) -> void:
	var pr := p.prop(d["id"]); var id := int(float(str(d["id"]))) if str(d["id"]).is_valid_float() else 0; var q := int(pr["quality"])
	match str(pr["type"]):
		"skill": _skill(d, opts)
		"accessory":
			var ac: Dictionary = GameData.accessories[id]
			_head(pr["alt"], q, int(d.get("lv", 0)))
			_key(p.text(3201)); _val(GameData.get_rank_label(q), 132)
			_key(p.text(3203)); _val(int(ac.get("level", 1)), 134)
			_key(p.text(3204)); _val(p.text(3205 + clampi(int(ac.get("category", 0)), 0, 3)), 132)
			var st := GameData.calc_equip_stats(d)
			for r in [["att", 3172, 92], ["def", 3173, 92], ["agi", 3175, 92], ["hp", 3174, 52]]:
				if int(st[r[0]]) > 0: _key(p.text(r[1])); _val(int(st[r[0]]), r[2])
			_key("Reinforce")
			var rp = d.get("refineProps", [])
			if rp is Array and not rp.is_empty() and rp[0] is Dictionary and not rp[0].is_empty(): _val(p.text(6167, [GameData.get_skill(int(rp[0]["id"])).get("alt", ""), int(rp[0].get("effect", 0))]), 102)
			else: _val("None", 102)
			var full := false; var suit := str(ac.get("suitId", "")).split("|", false)
			if not suit.is_empty():
				_line(true); hn += 10.0
				var worn: Array = (opts.get("have", []) as Array).filter(func(e): return e is Dictionary).map(func(e): return int(e.get("id", 0)))
				var n := 0
				for s in suit:
					if not GameData.accessories.has(int(s)): continue
					var on := worn.has(int(s)); n += int(on)
					var l := CCBLoader.label(str(GameData.accessories[int(s)].get("alt", "")), 18, Color8(102, 204, 0) if on else Color.WHITE, false, TW)
					body.add_child(l); l.position = Vector2(0, hn); wn = maxf(wn, l.size.x); hn += l.size.y + 2.0
				full = n == suit.size()
			_tip(pr["tip"], true, Color8(102, 204, 0) if full else Color.WHITE)
		"item", "material":
			_head(pr["alt"], q); _key(p.text(3201)); _val(GameData.get_rank_label(q), 92)
			if pr["type"] == "item": _key(p.text(3203)); _val(int(GameData.items[id].get("level", 1)), 134)
			_tip(pr["tip"])
		"role":
			var h: Dictionary = p.hero(d["key"]) if d.get("key") != null else {"id": id}
			var r := GameData.get_role(id); var rq := GameData.hero_rank(h) if h.has("slv") else q
			_head(pr["alt"], rq); _key(p.text(3201)); _val(GameData.get_rank_label(rq), 152)
			_key(p.text(3132)); _val(GameData.calc_hero_quality(h), 152)
			var slv := int(h.get("slv", 0)); var pts := str(GameData.quality_refs.get(mini(q + int(slv / 5.0), 6), {}).get("points", "")).split("|")
			_key(p.text(3202)); _val(pts[slv % 5] if slv % 5 < pts.size() else "0", 154)
			_chakra(str(r.get("chakra", ""))); _tip(pr["tip"])
		_:
			_head(pr["alt"], q); _tip(pr["tip"])

func _chakra(raw: String) -> void:
	var l: Array = []
	for c in raw.split("|", false):
		if int(c) > 0: l.append(p.text(6099 + int(c)))
	if not l.is_empty(): _key(p.text(3133) + ":"); _val(", ".join(l), 194)

func _skill(d: Dictionary, opts: Dictionary) -> void:
	var sid := int(d["id"]); var s := GameData.get_skill(sid); var bq := int(s.get("quality", 1)); var ty := int(d.get("type", 0))
	var key := str(d.get("key", "")); var idx := int(d.get("idx", -1)); var dmg := str(s.get("descDmg", ""))
	var star := SaveManager.get_hero_skill_star(key, 0, idx) if ty == 0 and key != "" and idx >= 0 else 0
	var info := GameData.get_skill_upgrade_info(sid, star); var q := int(info["eff_q"]) if ty == 0 else bq; var st := int(info["stars"]) if ty == 0 else 0
	_head(str(s.get("alt", "")), q)
	if key != "":
		var e := chakra_effect(p.hero(key), s)
		if not is_zero_approx(e):
			var ar := CCBLoader.sprite(GameData.ibg("jiantou5" if e > 0.0 else "jiantou4")); CCBLoader.place_free(body, ar, Vector2(wn + 30.0, hn / 2.0))
			if e < 0.0: ar.rotation_degrees = 180
	_key(p.text(3201)); _val(GameData.get_rank_label(q), 198)
	_chakra(str(s.get("chakra", "")))
	var tail := dmg.split("%")[1] if dmg.contains("%") else ""; var pct := int(dmg.split("%")[0]) + 4 * (4 * (q - bq) + st)
	if dmg != "": _key(p.text(3147)); _val("%d%%%s" % [pct, tail] if dmg.contains("%") and ty == 0 else dmg, 194)
	if str(s.get("desc", "")) != "": _key(p.text(3210)); _val(s["desc"], 194)
	if str(s.get("descTurn", "")) not in ["", "0"]: _key(p.text(3211)); _val(str(s["descTurn"]).trim_suffix(".0"), 194)
	var when: String = p.text({0: 3216, 9: 3217, 2: 3218}.get(int(s["when"]), 0)) if s.has("when") else ""
	if str(s.get("alterSelf", "")) == "recover": when = p.text(3219)
	if when != "": _key(p.text(3212)); _val(when, 194)
	if int(s.get("probability", 0)) != 0: _key(p.text(3213)); _val("%d%%" % (100 if int(s["probability"]) < 0 else int(s["probability"])), 194)
	if int(s.get("limit", 0)) > 0: _key(p.text(3214)); _val(p.text(3215, [int(s["limit"])]), 194)
	if not bool(opts.get("up", false)) or dmg == "" or ty != 0: return
	_line(false, 334); hn += 2.0
	if q < 8: _val(p.text(6013, [4, GameData.get_rank_label(q + 1)]), 194)
	var x := 32.0 + 100.0 + 94.0; var row := 0.0
	for i in range(3 if q >= 8 else 4):
		var xs := CCBLoader.sprite(GameData.ui("iicon", "quality_xx_%d" % (q if i < st else 0))); CCBLoader.place_free(body, xs, Vector2(x, hn + 19.0), Vector2(1, 0.5)); x += xs.size.x; row = xs.size.y
	hn += row
	if not bool(info["can_upgrade"]): return
	_key(p.text(6014)); _val("%d%%→%d%%%s" % [pct, pct + 4, tail], 194)
	var have := SaveManager.get_spoint(); var need := int(info["cost_sp"])
	var n := CCBLoader.label("%d/%d" % [have, need], 20); body.add_child(n); n.position = Vector2(198, hn + 10.0); hn += 30.0
	var ic := CCBLoader.sprite(GameData.ui("iicon", "spoint"), 0.3); body.add_child(ic); ic.position = Vector2(100, hn - 20.0)
	var b := CCBLoader.sprite(GameData.ui("ibutton", "btn_h_104x38" if have >= need else "btn_huise")); CCBLoader.place_free(body, b, Vector2(wn - 50.0, hn))
	CCBLoader.place_free(body, CCBLoader.sprite(GameData.ui("ibutton", "upstar")), Vector2(wn - 50.0, hn))
	CCBLoader.bind_click(b, func():
		if SaveManager.get_spoint() < need: p.v.toast("Not enough SP"); return
		SaveManager.upgrade_hero_skill(key, 0, idx); hide_tip()
		p.go("gainUpSKill", {"id": sid, "idx": idx, "type": 0, "key": key, "on_close": opts.get("changed", Callable())}))
	hn += b.size.y / 2.0

## RoleData.getChakraEffect: +10 % per chakra shared with the skill, -10 % when a skill chakra beats the ninja's.
## 1 fire > 2 wind > 3 thunder > 4 earth > 5 water > 1 fire
static func chakra_effect(h: Dictionary, s: Dictionary) -> float:
	var e: Array = Array(str(s.get("chakra", "")).split("|", false)).map(func(c): return int(c))
	var c = h.get("chakra", [])
	if e.is_empty() or not (c is Array) or c.is_empty(): return 0.0
	var a := int(c[0]); var b := int(c[1]) if c.size() > 1 and c[1] != null else 0
	var beats := func(x: int, y: int) -> bool: return x > 0 and y > 0 and (y == x + 1 or (x == 5 and y == 1))
	if b == 0:
		if e.has(a): return 0.0 if e.any(func(k): return beats.call(k, a)) else 0.1
		return -0.1 if e.any(func(k): return beats.call(k, a)) else 0.0
	if e.has(a) and e.has(b) and e.size() == 2: return 0.2
	if e.has(a) or e.has(b): return 0.1
	return -0.1 if e.any(func(k): return beats.call(k, a) or beats.call(k, b)) else 0.0
