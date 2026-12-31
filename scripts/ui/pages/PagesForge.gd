extends RefCounted
## Equipment workshop: "enhance" (EnhanceScene: enhance, disassemble, refine, reinforce, reforge) and "compose" (ComposeScene: synthesis and ninja exchange).

const TABS := ["qianghua", "fenjie", "xilian", "jinglian", "reforge"]
const ACC_PROPS := [[0, 3, 2, 1], [1, 2, 3, 0], [2, 0, 1, 3], [3, 1, 0, 2]]
const STATS := ["att", "def", "hp", "agi"]
const SCROLL := {5065: ["C", 50000], 5061: ["B", 70000], 5062: ["A", 90000], 5063: ["S", 110000], 5064: ["SS", 130000], 5067: ["SSS", 160000], 5068: ["UR", 200000]}
const COOL := 3600.0
var p: Pages
var v
var root: Control
var o: Dictionary
var sub: Dictionary
var tab := 0
var cur                       # worn or carried piece shown on the right
var rows := {}
var spage := 1
var scroll                    # chosen ninjutsu scroll
var trio: Array = []
var busy := false
var stone_at := Vector2.ZERO
var kind := 1
var croot: Control
var red := {}

func _init(pages_) -> void: p = pages_; v = pages_.v

func pages() -> Dictionary: return {"enhance": [Pages.VIEW, open_enhance], "compose": [Pages.VIEW, open_compose], "compose2": [Pages.VIEW, func(_a): open_compose(2)]}

static func _layer(par: Node, nm: String) -> Control:
	var old := par.get_node_or_null(nm)
	if old: par.remove_child(old); old.queue_free()
	var c := Control.new(); c.name = nm; c.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.size = (par as Control).size; par.add_child(c); return c

static func _tint(l: Label, col: Color, w := 4) -> void:
	l.add_theme_color_override("font_color", col); l.add_theme_color_override("font_outline_color", Color.WHITE); l.add_theme_constant_override("outline_size", w)

static func _acc(it) -> Dictionary: return GameData.accessories.get(int(it["id"]), {})
static func _ref(it) -> Dictionary: return GameData.quality_refs.get(int(_acc(it).get("quality", 1)), {})
static func _props(it) -> Array: return (it["props"] as Array).map(func(x): return int(x)) if it.get("props") is Array else []
static func _name(it) -> String: return str(_acc(it).get("alt", "")) + ("+%d" % int(it["lv"]) if int(it.get("lv", 0)) > 0 else "")
static func _worn(it) -> bool: return int(it.get("c", 1)) == 0

## Everything ninjas wear, then the bag.
func _equips() -> Array:
	var out: Array = []; var ks := SaveManager.get_heros().keys(); ks.sort_custom(func(a, b): return int(a) < int(b))
	for k in ks:
		var eq = p.hero(k).get("equip", [])
		if not (eq is Array): continue
		for i in range(eq.size()):
			if not (eq[i] is Dictionary): continue
			eq[i]["c"] = 0; eq[i]["idx"] = i; eq[i]["hid"] = int(k); out.append(eq[i])
	var bag: Array = SaveManager.get_items().filter(func(x): return x is Dictionary and int(x.get("c", 2)) == 1); bag.sort_custom(p.mods.filter(func(m): return m.has_method("open_bag"))[0]._before)
	return out + bag

func _can_enhance(it) -> bool:
	return _worn(it) and SaveManager.get_deploy_keys().any(func(k): return k != null and int(k) == int(it["hid"])) and int(it.get("lv", 0)) < p.lv() \
		and int(SaveManager.get_player().get("silver", 0)) >= GameData.get_enhance_silver_cost(int(it.get("lv", 0)), int(it.get("lv", 0)) + 1, int(_acc(it).get("quality", 1)))

func _red_dots(d: Dictionary) -> void:
	p.show(d, "duanzaoTip", p.can_forge()); p.show(d, "composeTip", GameData.formulas.any(func(f): return int(f.get("show", 0)) == 1 and _makeable(f)))

# === ENHANCE PAGE ===
func open_enhance(a = null) -> void:
	var target_tab: int = 0
	var pre_item = null
	if a is Dictionary:
		target_tab = int(a.get("tab", 0))
		pre_item = a.get("item", null)
	elif a != null:
		target_tab = int(a)
	var res := p.ccb(Pages.VIEW, "enhance", "scene/EnhanceScene", Vector2(640, 0), func(): open_enhance({"tab": maxi(0, tab), "item": cur}))
	root = res["root"]; o = res["outlets"]; sub = res["sub_outlets"]; cur = pre_item; busy = false; tab = -1; stone_at = o["costStone"].get_meta("cocos_pos")
	p.click(o, "closeBtn", func(): p.close(Pages.VIEW)); p.click(o, "tab_hecheng", func(): p.go("compose", 1))
	for i in range(5): p.click(o, "tab_" + TABS[i], func(): _show(i))
	var I: Dictionary = sub["itemInfo"]; var D: Dictionary = sub["decomposeCCB"]; var J: Dictionary = sub["jinglianCCB"]; var R: Dictionary = sub["reforgeCCB"]
	for t in [[I, "lvTF", 3203], [I, "qualityTF", 3201], [I, "posTF", 3204], [D, "kfjwTF", 2033], [o, "lqsj", 2031], [o, "costTTF", 2032], [R, "reforgelab", 1106], [R, "reforgeDesc0", 1107], [R, "reforgeDesc1", 1108], [R, "reforgeDesc2", 1109], [R, "reforgeResultLab", 1110]]: p.set_text(t[0], t[1], p.text(t[2]))
	p.click(o, "qianghua", _enhance); p.click(o, "qianghuashici", _enhance_ten); p.click(o, "xilian", _refine); p.click(o, "refresh", _clear_cd)
	p.click(D, "fenjieBtn", _disassemble); p.click(J, "jinglianBtn", _reinforce); p.click(R, "reforgeBtn", _reforge)
	for i in [1, 2]: p.click(R, "reforgeEquipIcon%d" % i, _pick.bind(i))
	var bar := CCBLoader.nine(GameData.ui("iRGB32", "r_kds9"), o["huidi"].size); bar.name = "bar"; var hp: Vector2 = o["huidi"].get_meta("cocos_pos"); CCBLoader.place(root, bar, hp.x, hp.y)
	var tl := GameData.make_outline_label("00:00:00", 16, Color.WHITE, 3, Color.BLACK); tl.name = "cd"; CCBLoader.place(root, tl, hp.x, hp.y)
	var tm := Timer.new(); tm.wait_time = 0.5; tm.autostart = true; tm.timeout.connect(_cd); root.add_child(tm)
	_list(); _show(clampi(target_tab, 0, 4))

func _list() -> void:
	var par := _layer(root, "list"); rows = {}; var all := _equips()
	if all.is_empty(): cur = null; p.add_ccb(par, "scene/EnhanceEmptyUnit", Vector2(-452, 472), Vector2.ZERO); return
	if cur == null or not all.has(cur): cur = all[0]
	var sel_idx: int = all.find(cur)
	var sc := p.table(par, Rect2(-452, par.size.y - 547.7, 400, 500), Vector2(400, 80), all, func(c, it, i): _row(c, it, i), func(it, i):
		for r in rows: rows[r]["bg"].visible = r == i
		cur = it; _select())
	sc.name = "table"
	if sel_idx >= 0 and rows.has(sel_idx):
		rows[sel_idx]["bg"].visible = true
	if sel_idx > 4:
		root.get_tree().process_frame.connect(func(): if is_instance_valid(sc): sc.scroll_vertical = maxi(0, sel_idx * 80 - 210), CONNECT_ONE_SHOT)

func _row(c: Control, it: Dictionary, i: int) -> void:
	var s: Dictionary = p.cell_ccb(c, "scene/EnhanceUnit")["outlets"]; rows[i] = s
	var b := p.item_box(c, int(it["id"]), 1, 36.5, 36.5, 64, it); b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in b.get_children(): if k is Control: k.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.set_text(s, "caTF", _name(it)); _tint(s["caTF"], GameData.get_rank_color(int(_acc(it).get("quality", 1)))); p.set_text(s, "nameTF", "")
	if _worn(it):
		var h := p.hero(it["hid"]); var r := GameData.get_role(int(h["id"])); p.set_text(s, "nameTF", str(r.get("alt", "")) + ("+%d" % int(h["qlv"]) if int(h.get("qlv", 0)) > 0 else "")); _tint(s["nameTF"], GameData.get_rank_color(int(r.get("quality", 1))))
	p.show(s, "bg", false); p.show(s, "redTip", _can_enhance(it)); s["redTip"].move_to_front()

func _keep_list() -> void:
	var t = root.get_node_or_null("list/table"); var at: int = t.scroll_vertical if t else 0
	_list(); t = root.get_node_or_null("list/table")
	if t and at > 0: root.get_tree().process_frame.connect(func(): if is_instance_valid(t): t.scroll_vertical = at, CONNECT_ONE_SHOT)
	var all := _equips(); var sel_idx: int = all.find(cur)
	if sel_idx >= 0 and rows.has(sel_idx):
		for r in rows: rows[r]["bg"].visible = r == sel_idx

func _show(t: int) -> void:
	if tab == t: return
	tab = t; scroll = null; InfoTip.hide_tip()
	for i in range(5): p.show(o, "tab_%s_g" % TABS[i], i == t)
	for k in ["qianghua", "qianghuashici", "qianghuageduan", "lqsj", "refresh", "huidi", "costSilver", "silverImg"]: p.show(o, k, t == 0)
	root.get_node("cd").visible = t == 0; p.show(o, "xilian", t == 2); p.show(o, "qhGuang", false); p.show(o, "enhanceTip", false)
	p.show(o, "decomposeCCB", t == 1); p.show(o, "jinglianCCB", t == 3); p.show(o, "reforgeCCB", t == 4); p.show(o, "itemInfo", t != 4)
	p.show(o, "costBG", t == 0 or t == 2); p.show(o, "resultBG", t == 0 or t == 2)
	p.set_text(o, "beforeTTF", p.text(2020 + t) if t in [0, 2] else ""); p.set_text(o, "afterTTF", p.text(2021 + t) if t in [0, 2] else "")
	_select(); _cd()

func _select() -> void:
	_red_dots(o); trio = [cur, null, null]
	for k in ["costTTF", "costStone", "stoneImg", "costGodStone", "GodStoneImg"]: p.show(o, k, false)
	for i in range(4): for k in ["a", "av", "b", "bv", "jiantou"]: p.show(o, k + str(i), false)
	var info: Dictionary = sub["itemInfo"]; var box := _layer(info["itemBg"].get_parent(), "box")
	if cur == null: return
	var ac := _acc(cur); var q := int(ac.get("quality", 1)); var lv := int(cur.get("lv", 0)); var at: Vector2 = info["itemBg"].get_meta("cocos_pos")
	p.item_box(box, int(cur["id"]), 1, at.x, at.y, 64, cur)
	p.set_text(info, "caTF", _name(cur)); info["caTF"].add_theme_color_override("font_color", GameData.get_rank_color(q))
	p.set_text(info, "sydj", int(ac.get("level", 1))); p.set_text(info, "pz", GameData.get_rank_label(q) + p.text(2025)); p.set_text(info, "bw", p.text(3205 + int(ac.get("category", 0))))
	match tab:
		0:
			p.show(o, "costTTF", true); p.set_text(o, "costSilver", GameData.get_enhance_silver_cost(lv, lv + 1, q)); p.show(o, "enhanceTip", _can_enhance(cur)); _stats(ac, lv)
		1: _parts(lv, q)
		2:
			var god := q >= 8; var l: Label = o["costGodStone" if god else "costStone"]; var need := int(_ref(cur).get("wash%d" % (_props(cur).size() + 1), 0)); l.visible = true
			p.set_text(o, "costGodStone" if god else "costStone", "%d/%d" % [SaveManager.get_item_qty(6026 if god else 6011), need] if need > 0 else p.text(2024))
			p.mv(l, stone_at.x + ((10 if need > 0 else -90) if god else (0 if need > 0 else -80)), stone_at.y); p.show(o, "GodStoneImg" if god else "stoneImg", need > 0); p.show(o, "costTTF", need > 0); _stats(ac, lv)
		3: _scrolls()
		4:
			if _worn(cur): v.toast(p.text(1108))
			_trio()

## Before / after rows: base value of the piece's own stat, one row per refined stat and the next one to unlock.
func _stats(ac: Dictionary, lv: int) -> void:
	var cat := int(ac.get("category", 0)); var base := float(ac.get(STATS[cat], 0)) / (10.0 if cat == 2 else 1.0); var add := float(_ref(cur).get("enhance", 0)); var have := _props(cur); var i := 0
	var put := func(i: int, st: int, locked: bool):
		var m := 10.0 if st == 2 else 1.0; var now := (base + add * lv) * m; var next := (base + add * (lv + 1)) * m
		for k in ["a", "av", "b", "bv", "jiantou"]: p.show(o, k + str(i), not locked or tab == 2)
		p.set_text(o, "a%d" % i, p.text(3172 + st)); p.set_text(o, "b%d" % i, p.text(3172 + st)); p.set_text(o, "bv%d" % i, 0 if locked else int(now)); p.set_text(o, "av%d" % i, int(now if tab == 2 else next))
	for st in [0, 1, 3, 2]:
		if float(ac.get(STATS[st], 0)) > 0.0 or have.has(st): put.call(i, st, false); i += 1
	if i < 4 and have.size() < 3: put.call(i, ACC_PROPS[clampi(cat, 0, 3)][have.size() + 1], true)

# --- enhance ---
func _cd_left() -> float:
	var inv: Dictionary = SaveManager.state.get_or_add("inventory", {}); var now := Time.get_unix_time_from_system()
	inv["cd"] = maxf(0.0, float(inv.get("cd", 0)) - maxf(0.0, now - float(inv.get("cdAt", now)))); inv["cdAt"] = now
	return inv["cd"]

func _cd() -> void:
	var n := int(ceil(_cd_left())); var bar: Control = root.get_node("bar"); bar.visible = tab == 0 and n > 0
	bar.pivot_offset = Vector2.ZERO; bar.scale.x = clampf(n / COOL, 0.05, 1.0); CCBLoader.set_text(root.get_node("cd"), "%02d:%02d:%02d" % [int(n / 3600.0), int(n / 60.0) % 60, n % 60])

func _clear_cost() -> int: return int(ceil(_cd_left() / 60.0))

func _clear_cd() -> void:
	if _cd_left() <= 0.0: return
	p.tip(p.text(2004, [_clear_cost()]), _clear_go)

func _clear_go() -> void:
	if p.pay("gold", _clear_cost()): SaveManager.state.get_or_add("inventory", {})["cd"] = 0.0; SaveManager.save(); _cd()

func _may_enhance() -> bool:
	if cur == null or busy or int(cur.get("lv", 0)) >= 150: return false
	if int(cur.get("lv", 0)) >= p.lv(): p.tip(p.text(1038), Callable(), {"cancel": false}); return false
	if _cd_left() > COOL: p.tip(p.text(2005, [1, _clear_cost()]), _clear_go); return false
	return true

func _enhance() -> void:
	if _may_enhance(): _enhance_go(1, cur)

func _enhance_ten() -> void:
	if not _may_enhance(): return
	var target_item = cur
	var lv := int(target_item.get("lv", 0)); var to := mini(mini(lv + 10, p.lv()), 150)
	p.tip(p.text(6000, [GameData.get_enhance_silver_cost(lv, to, int(_acc(target_item).get("quality", 1))), to]), func(): _enhance_go(to - lv, target_item))

func _enhance_go(n: int, target_item = null) -> void:
	if target_item != null:
		cur = target_item
	if cur == null or n <= 0:
		return
	var lv := int(cur.get("lv", 0)); var c := GameData.get_enhance_silver_cost(lv, lv + n, int(_acc(cur).get("quality", 1)))
	if not p.pay("silver", c): return
	cur["lv"] = lv + n; SaveManager._sync_equipped_mirror(cur)
	var inv_d: Dictionary = SaveManager.state.get_or_add("inventory", {"slot1": 80, "slot2": 80, "slot3": 80, "cd": 0, "cmpoh": {}})
	inv_d["cd"] = minf(3000.0, _cd_left() + n * 30.0)
	SaveManager.save(); v.refresh_hud()
	_hammer(); _keep_list(); _select(); _cd()

func _sparks() -> void:
	GameData.play_sfx("strengthsuccess"); var info: Dictionary = sub["itemInfo"]; var par: Control = info["itemBg"].get_parent(); var at: Vector2 = info["itemBg"].get_meta("cocos_pos"); p.burst(par, at)

## The hammer strikes twice; allow instant re-enhancing without waiting.
func _hammer() -> void:
	_sparks(); var info: Dictionary = sub["itemInfo"]; var at: Vector2 = info["itemBg"].get_meta("cocos_pos")
	var par := _layer(info["itemBg"].get_parent(), "hammer"); var e := p.cell_ccb(par, "scene/EnhanceEffect", at); e["root"].z_index = 2
	var t := root.create_tween(); t.tween_interval(1.2); t.tween_callback(func(): if is_instance_valid(par): par.queue_free())

# --- disassemble ---
func _parts(lv: int, q: int) -> void:
	var D: Dictionary = sub["decomposeCCB"]; var L := _layer(D["itemBg0"].get_parent(), "parts"); var got := [["silver", GameData.get_enhance_silver_cost(0, lv, q)]]
	for id in str(_ref(cur).get("item", "")).split("|", false): got.append([id, 1])
	for i in range(mini(3, got.size())):
		var at: Vector2 = D["itemBg%d" % i].get_meta("cocos_pos"); p.item_box(L, got[i][0], int(got[i][1]), at.x, at.y, 64)

func _disassemble() -> void:
	if cur == null: return
	var target_item = cur
	p.tip(p.text(2006, [_name(target_item)]), func():
		var all := _equips(); var i := all.find(target_item); _sparks(); SaveManager.disassemble(target_item); v.refresh_hud()
		all = _equips(); cur = all[mini(i, all.size() - 1)] if not all.is_empty() else null; _keep_list(); _select())

# --- refine: unlocks one more stat ---
func _refine() -> void:
	if cur == null: return
	var n := _props(cur).size(); var god := int(_acc(cur).get("quality", 1)) >= 8
	if n >= 3: v.toast(p.text(1064)); return
	if SaveManager.get_item_qty(6026 if god else 6011) < int(_ref(cur).get("wash%d" % (n + 1), 0)): v.toast(p.text(7122 if god else 1063)); return
	SaveManager.wash_acc(cur); v.refresh_hud(); _sparks(); _select()

# --- reinforce: a skill bonus paid with ten ninjutsu scrolls ---
func _scrolls() -> void:
	var J: Dictionary = sub["jinglianCCB"]; var par: Control = J["jinglianLayer"].get_parent(); var L := _layer(par, "scrolls")
	var list: Array = SaveManager.get_items().filter(func(x): return x is Dictionary and int(x.get("c", 0)) == 2 and int(GameData.items.get(int(x["id"]), {}).get("category", 0)) in [12, 13]); list.sort_custom(func(a, b): return int(a["idx"]) < int(b["idx"]))
	var count := maxi(1, ceili(list.size() / 10.0)); spage = clampi(spage, 1, count)
	for i in range(10):
		var n := (spage - 1) * 10 + i; var x := 25 + 36.5 + 83 * (i % 5); var y := 245 + 36.5 + 83 * (1 - int(i / 5.0))
		CCBLoader.place(L, CCBLoader.sprite(GameData.ui("iicon", "bg_item1")), x, y)
		if n < list.size(): p.item_box(L, int(list[n]["id"]), int(list[n].get("s", 1)), x, y, 64, list[n], {"pre": func(): scroll = list[n]; _scroll_text()})
	p.lr_menu(L, 225, 220, spage, count, func(n): spage = n; _scrolls())
	var rp = cur.get("refineProps", []); var has: bool = rp is Array and not rp.is_empty() and rp[0] is Dictionary and not rp[0].is_empty()
	p.set_text(J, "beforeLabel", p.text(6167, [GameData.get_skill(int(rp[0]["id"])).get("alt", ""), int(rp[0]["effect"])]) if has else p.text(6051)); _scroll_text()

func _scroll_cost() -> int:
	var sk := GameData.get_skill(int(GameData.items.get(int(scroll["id"]), {}).get("sid", 0)))
	return int(sk.get("refinecost", 50000)) if int(sk.get("refine", 0)) == 1 else int(SCROLL.get(int(scroll["id"]), ["", 0])[1])

func _scroll_text() -> void:
	var J: Dictionary = sub["jinglianCCB"]; p.show(J, "jiantouLayer", scroll != null); p.set_text(J, "afterLabel", ""); p.set_text(J, "costLabel", "")
	if scroll == null: return
	var sk := GameData.get_skill(int(GameData.items.get(int(scroll["id"]), {}).get("sid", 0))); var c := _scroll_cost(); p.set_text(J, "costLabel", c if c > 0 else "")
	if int(sk.get("refine", 0)) == 1: p.set_text(J, "afterLabel", p.text(6167, [sk.get("alt", ""), int(sk.get("refineplus", 5))]))
	elif SCROLL.has(int(scroll["id"])): p.set_text(J, "afterLabel", p.text(6168, [" %s " % SCROLL[int(scroll["id"])][0]]))

func _reinforce() -> void:
	if cur == null or busy: return
	if scroll == null: v.toast(p.text(6175)); return
	if _scroll_cost() <= 0: v.toast(p.text(6170)); return
	if SaveManager.get_item_qty(int(scroll["id"])) < 10: v.toast(p.text(6169)); return
	if int(SaveManager.get_player().get("silver", 0)) < _scroll_cost(): v.toast(p.text(6062)); return
	var r := SaveManager.roll_refine_acc_skill(cur, int(scroll["id"]))
	if not bool(r.get("ok", false)): v.toast(str(r.get("msg", ""))); return
	SaveManager.apply_refine_acc_skill(cur, r); scroll = null; v.refresh_hud(); _hammer(); v.toast(p.text(6171)); _select()

# --- reforge: three pieces of one quality become a new one ---
func _trio() -> void:
	var R: Dictionary = sub["reforgeCCB"]; var L := _layer(R["reforgeEquipIcon0"].get_parent(), "trio"); var q := int(_acc(trio[0]).get("quality", 1)); var pre := false; var ref: Dictionary = GameData.quality_refs.get(q, {})
	for i in range(3):
		var l: Label = R["reforgeName%d" % i]; CCBLoader.set_text(l, "")
		if trio[i] == null: continue
		var ac := _acc(trio[i]); var b := p.item_box(L, int(trio[i]["id"]), 1, 40 + 175 * i, 475, 64, trio[i])
		if i > 0: CCBLoader.bind_click(b, _pick.bind(i))
		CCBLoader.set_text(l, str(ac.get("alt", ""))); l.add_theme_color_override("font_color", GameData.get_rank_color(int(ac.get("quality", 1)))); pre = pre or int(ac.get("suit", 0)) == 6
	var odds := reforge_odds(q, pre)
	for i in range(3): for k in ["reforge_rate_icon%d", "reforgeResult%d", "reforgeResultrate%d"]: p.show(R, k % i, false)
	for j in range(odds.size()):
		var i := j if odds.size() > 1 else 2; var d: Array = odds[j]; var lab := ("premium_" if d[2] else "") + GameData.get_rank_label(d[1])
		CCBLoader.set_sprite(R["reforge_rate_icon%d" % i], GameData.ui("iicon", "quality_equip_" + lab)); CCBLoader.set_sprite(R["reforgeResult%d" % i], GameData.ui("iicon", "quality_skill_" + lab)); p.set_text(R, "reforgeResultrate%d" % i, "%d%%" % d[0]); _tint(R["reforgeResultrate%d" % i], GameData.get_rank_color(d[1]))
		for k in ["reforge_rate_icon%d", "reforgeResult%d", "reforgeResultrate%d"]: p.show(R, k % i, true)
	var gold := int(ref.get("reforgeGold", 0)); p.set_text(R, "reforgeCostSilver", gold if gold > 0 else int(ref.get("reforgeSilver", 0))); p.show(R, "reforgeCostSilverIcon", gold <= 0); p.show(R, "reforgeCostGoldIcon", gold > 0)

## [[percent, quality, premium]…] in the order of the three result places.
static func reforge_odds(q: int, premium: bool) -> Array:
	var s := Array(str(GameData.quality_refs.get(q, {}).get("reforgeShow", "0")).split("|")).map(func(x): return int(x))
	if q >= 8: return [[100, 8, true]] if premium else [[s[0], 8, false], [s[1], 8, true]]
	if q >= 6: return [[s[0] + s[1], q, true], [s[2], q + 1, false]] if premium else [[s[0], q, false], [s[2], q + 1, false], [s[1], q, true]]
	return [[100 - s[0], q, false], [s[0], q + 1, false]]

func _pick(i: int) -> void:
	if cur == null: return
	if _worn(cur): v.toast(p.text(1108)); return
	var q := int(_acc(cur).get("quality", 1)); var list := _equips().filter(func(x): return not _worn(x) and int(_acc(x).get("quality", 1)) == q and not trio.any(func(t): return is_same(t, x)))
	var win := p.pick_window(root, -187.5 + 150, 0)
	if list.is_empty(): CCBLoader.place(win, GameData.make_outline_label(p.text(1116), 30, Color.WHITE, 4, Color.BLACK), 187.5, 285); return
	p.table(win, Rect2(27.5, 60, 320, 450), Vector2(320, 90), list, func(c, it, _j):
		var s: Dictionary = p.cell_ccb(c, "scene/SelectItemBox", Vector2(6, 6))["outlets"]; p.show(s, "over", false)
		var b := p.item_box(c, int(it["id"]), 1, 51, 45, 64, it)
		for k in b.get_children(): if k is Control: k.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE; p.set_text(s, "nameTF", _acc(it).get("alt", "")); s["nameTF"].add_theme_color_override("font_color", GameData.get_rank_color(q)); p.set_text(s, "lvTF", "+%d" % int(it["lv"]) if int(it.get("lv", 0)) > 0 else ""); p.set_text(s, "tipTF", "")
	, func(it, _j): win.get_parent().queue_free(); trio[i] = it; _trio())

func _reforge() -> void:
	if cur == null: return
	if _worn(cur): v.toast(p.text(1108)); return
	if trio.any(func(t): return t == null): return
	var ref := _ref(cur)
	if int(SaveManager.get_player().get("silver", 0)) < int(ref.get("reforgeSilver", 0)): v.toast(p.text(6062)); return
	if int(SaveManager.get_player().get("gold", 0)) < int(ref.get("reforgeGold", 0)): v.toast(p.text(1020)); return
	var it := SaveManager.reforge(trio); cur = it; v.refresh_hud(); _list(); var i := _equips().find(it); var t = root.get_node_or_null("list/table")
	if t: root.get_tree().process_frame.connect(func(): if is_instance_valid(t): t.scroll_vertical = maxi(0, i * 80 - 210), CONNECT_ONE_SHOT)
	_select(); p.go("gainItem", [[int(it["id"]), 1]])

# === SYNTHESIS / NINJA EXCHANGE ===
## Later exchanges of the same ninja cost more.
func _times(f: Dictionary) -> float:
	var made = SaveManager.state.get("inventory", {}).get("cmpoh", {}); var n := int(made.get(str(int(f["product"])), 0)) if made is Dictionary else 0
	if n <= 0 or not GameData.roles.has(int(f["product"])): return 1.0
	var m := str(GameData.consts.get("COST_MUTI", "1")).split("|", false); return float(m[mini(n, m.size() - 1)])

func _costs(f: Dictionary) -> Array:
	var t := _times(f); return Pages.rewards(f.get("cost", "")).map(func(c): return [c[0], int(ceil(c[1] * t))])

func _have(k) -> int: return int(SaveManager.get_player().get(k, 0)) if not str(k).is_valid_int() else SaveManager.get_item_qty(int(k))
func _makeable(f: Dictionary) -> bool: return _costs(f).all(func(c): return _have(c[0]) >= c[1])

## arg 1 equipment materials, 2 ninjas, 3 = 1 with the gear box on top (first quest)
func open_compose(a = null) -> void:
	kind = int(a) if a != null else 1; var hero := kind == 2
	var res := p.ccb(Pages.VIEW, "compose", "scene/HeroComposeScene" if hero else "scene/ComposeScene", Vector2(640, 0), func(): open_compose(kind))
	croot = res["root"]; var d: Dictionary = res["outlets"]; red = d
	p.click(d, "closeBtn", func(): p.close(Pages.VIEW))
	if not hero:
		for i in range(5): p.click(d, "tab_" + TABS[i], func(): p.go("enhance", i))
	_formulas()

func _formulas() -> void:
	if not is_instance_valid(croot): return
	if kind != 2: _red_dots(red)
	var old = croot.get_node_or_null("list/table"); var at: int = old.scroll_vertical if old else 0
	var par := _layer(croot, "list"); var list: Array = GameData.formulas.filter(func(f): return int(f.get("show", 0)) == (2 if kind == 2 else 1)); var rank := {}
	for f in list:
		var c := _costs(f); rank[f] = [0 if _makeable(f) else 1, -int((GameData.get_role(int(f["product"])) if kind == 2 else GameData.get_item(int(f["product"]))).get("quality", 1)), -_have(c[-1][0]) if kind == 2 and not c.is_empty() else 0, int(f["id"])]
	list.sort_custom(func(x, y): return rank[x] < rank[y])
	if kind == 3: list = list.filter(func(f): return int(f["product"]) == 5052) + list.filter(func(f): return int(f["product"]) != 5052)
	var h := 440.0 if kind == 2 else 500.0
	var t := p.table(par, Rect2(-400, par.size.y - 48 - h, 900, h), Vector2(800, 142), list, func(c, f, _i): _formula(c, f)); t.name = "table"
	if at > 0: croot.get_tree().process_frame.connect(func(): if is_instance_valid(t): t.scroll_vertical = at, CONNECT_ONE_SHOT)

func _formula(c: Control, f: Dictionary) -> void:
	var res := p.cell_ccb(c, "scene/ComposeUnit"); var s: Dictionary = res["outlets"]; var U: Control = res["root"]; var cs := _costs(f); var ok := _makeable(f); var id := int(f["product"])
	for i in range(3):
		var bar: Control = res["sub_outlets"]["lbg%d" % i]["jindu"]; bar.pivot_offset = Vector2(0, bar.size.y / 2.0); bar.scale.x = 0.0
		if i >= cs.size(): continue
		var n := _have(cs[i][0]); bar.scale.x = maxf(0.001, minf(1.0, float(n) / maxf(1.0, cs[i][1])))
		p.item_box(U, cs[i][0], 1, 100 + 180 * i, 80, 64 * 1.2, {}, {"make": func(): return _source(cs[i][0])})
		CCBLoader.place(U, GameData.make_outline_label(str(cs[i][1]) if cs[i][0] == "silver" else "%d/%d" % [n, cs[i][1]], 19, Color.WHITE, 3, Color.BLACK), [100.89, 275.89, 458.89][i], 26)
	if GameData.roles.has(id):
		var b := p.head_box(U, str(GameData.get_role(id).get("xmlfile", "")), int(GameData.get_role(id).get("quality", 1)), 700, 80, 72); CCBLoader.bind_click(b, func(): InfoTip.open(p, b, {"id": id}))
	else: p.item_box(U, id, 1, 700, 80, 64 * 1.2)
	p.show(s, "hecheng", ok)
	if not ok: return
	var at: Vector2 = s["jiantou_g"].get_meta("cocos_pos"); var go := CCBLoader.sprite(GameData.ui("iicon", "jiantou3")); CCBLoader.place(U, go, at.x, at.y, 0, 0)
	for n in [go, s["hecheng"]]: CCBLoader.bind_click(n, _make.bind(f))

## Materials that drop in the adventure get a "Go" button.
func _source(id) -> Dictionary:
	var m: Dictionary = GameData.materials.get(int(str(id)), {}) if str(id).is_valid_int() else {}
	return {"buttons": [["qianwang", -50, func(): p.goto_stage(str(m["chapter"]).split("|"), str(m.get("stage", "1")).split("|"))]]} if str(m.get("chapter", "")) != "" else {}

func _make(f: Dictionary) -> void:
	if not _makeable(f): return
	var id := int(f["product"]); var hero := GameData.roles.has(id)
	if hero and SaveManager.get_heros().size() >= SaveManager.MAX_HEROES: v.toast(p.text(3014)); return
	for c in _costs(f):
		if str(c[0]).is_valid_int(): SaveManager.consume_item(int(c[0]), c[1])
		else: SaveManager.get_player()[c[0]] = int(SaveManager.get_player()[c[0]]) - c[1]
	if hero:
		var inv: Dictionary = SaveManager.state.get_or_add("inventory", {"slot1": 80, "slot2": 80, "slot3": 80, "cd": 0, "cmpoh": {}})
		if not (inv.get("cmpoh") is Dictionary): inv["cmpoh"] = {}
		inv["cmpoh"][str(id)] = int(inv["cmpoh"].get(str(id), 0)) + 1
	p.grant([[str(id), 1]]); _formulas()
	if hero: p.go("gainNinJa", {"rid": id, "heti": true})
	else: p.go("gainItem", [[id, 1]])
