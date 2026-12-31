extends RefCounted
## Backpack page "beibao" (BeiBaoScene, AccPageView, InforTip.show_item_btn of cocos-web).

const TABS := ["allBtn", "accBtn", "itemBtn", "imatBtn"]
const CONSTS := ["", "BAG_EQP", "BAG_ITEM", "BAG_MATERIAL"]
const SORT_LABELS := ["Grade", "Level", "Part", "Name"]
var p: Pages
var v
var root: Control
var o: Dictionary
var tab := 0
var page := 1

func _init(pages_) -> void: p = pages_; v = pages_.v

func pages() -> Dictionary: return {"beibao": [Pages.VIEW, open_bag]}

func _ninja(): return p.mods.filter(func(m): return m.has_method("bag_cell"))[0]

func open_bag(a = null) -> void:
	var res := p.ccb(Pages.VIEW, "beibao", "scene/BeiBaoScene", Vector2.ZERO, func(): open_bag(tab), 0.0)
	root = res["root"]; o = res["outlets"]; page = 1; tab = -1
	for i in range(4): p.click(o, TABS[i], func(): _show(i))
	p.click(o, "closeBtn", func(): p.close(Pages.VIEW))
	_show(int(a) if a != null else 0)

func _show(t: int) -> void:
	InfoTip.hide_tip()
	if tab != t:
		page = 1
	tab = t
	for i in range(4): p.show(o, TABS[i], i != t); p.show(o, TABS[i] + "0", i == t)
	_draw()

static func _cap(i: int) -> int: return GameData.get_const_int_array(CONSTS[i], [240])[0]

## InventoryData.sortUP
static func _before(a: Dictionary, b: Dictionary) -> bool:
	var x := GameData.get_item(int(a["id"])); var y := GameData.get_item(int(b["id"]))
	for k in ["category", "quality"]:
		var m := int(x.get(k, 0)); var n := int(y.get(k, 0))
		if m != n: return m < n if k == "category" else m > n
	if int(a.get("lv", 0)) != int(b.get("lv", 0)): return int(a.get("lv", 0)) > int(b.get("lv", 0))
	return int(a["id"]) < int(b["id"])

func _draw() -> void:
	if not is_instance_valid(root): return
	var box: Control = o["bgContainer"]; var old := box.get_node_or_null("bag")
	if old: box.remove_child(old); old.queue_free()
	var B := Control.new(); B.name = "bag"; B.mouse_filter = Control.MOUSE_FILTER_IGNORE; box.add_child(B)
	var list: Array = SaveManager.get_items().filter(func(i): return i is Dictionary and (int(i.get("c", 2)) == tab if tab > 0 else int(i.get("c", 2)) > 0))
	if tab == 1:
		list.sort_custom(func(a, b): return SaveManager.compare_bag_items(a, b))
	elif tab == 0:
		list.sort_custom(func(a, b):
			var ca: int = int(a.get("c", 2)); var cb: int = int(b.get("c", 2))
			if ca != cb: return ca < cb
			if ca == 1: return SaveManager.compare_bag_items(a, b)
			return _before(a, b))
	else:
		list.sort_custom(_before)
	var count := int(((_cap(tab) if tab > 0 else _cap(1) + _cap(2) + _cap(3)) + 39) / 40.0); page = clampi(page, 1, count)
	var open: int = SaveManager.get_bag_open_slots(tab) if tab > 0 else 1 << 30
	var cap_txt: String = "All: %d" % list.size() if tab == 0 else "%s: %d / %d" % [["", "Equipment", "Items", "Materials"][tab], list.size(), open]
	var cap_lbl := CCBLoader.label(cap_txt, 18, Color8(96, 60, 30), true)
	cap_lbl.name = "bagCapLabel"
	CCBLoader.place(B, cap_lbl, -275, 60)
	if tab == 0 or tab == 1:
		var sort_lbl: String = "Sort: %s" % SORT_LABELS[SaveManager.bag_sort_mode % SORT_LABELS.size()]
		p.crane_btn(B, 118, 30, sort_lbl, "neutral", 14, 290, 60, func():
			var nxt: int = (SaveManager.bag_sort_mode + 1) % SORT_LABELS.size()
			SaveManager.tidy_bag(1, nxt)
			page = 1
			_draw()
			v.toast("Sorted by %s" % SORT_LABELS[nxt]))
	var nj = _ninja()
	for i in range(40):
		var n := (page - 1) * 40 + i
		nj.bag_cell(B, -415 + 36.5 + 83 * (i % 10), 116 + 249 + 36.5 - 83 * int(i / 10.0), n, list[n] if n < list.size() else null, open, "slot%d" % tab, _tip, _draw)
	p.lr_menu(B, 0, 60, page, count, func(n): page = n; _draw())

func _tip(it: Dictionary) -> Dictionary:
	var sell := ["chushou", -50, func(): _ninja().sell(it, _draw)]
	var id := int(it["id"])
	match int(it.get("c", 2)):
		1:
			return {"buttons": [
				["zhuangbei01", 0, func(): p.go("huoban", {"tab": 1})],
				["qianghua01", 1, func(): p.go("enhance", {"tab": 0, "item": it})],
				sell,
			]}
		3:
			var go_cb := func():
				if id >= 6100: p.go("compose", 2)
				elif id == 6011 or id == 6026: p.go("enhance", 2)
				else: p.go("compose", 1)
			return {"buttons": [["qianwang", 50, go_cb], sell]}
	var d := GameData.get_item(id); var cat := int(d.get("category", 0)); var frag := cat == 13
	var out := {"buttons": [] if frag else [sell]}
	if frag and SaveManager.get_item_qty(id) < 10: out["note"] = p.text(6024)
	else:
		out["buttons"].append(["shiyong-piliang" if int(d.get("batch", 0)) == 1 or cat == 14 else "shiyong", 50, func(): _use(it, d, cat)])
	return out

func _use(it: Dictionary, d: Dictionary, cat: int) -> void:
	match cat:
		11: p.go("10"); return
		12, 13: p.go("2"); return
		19: p.go("huoban", {"tab": 2}); return
	if int(d.get("level", 0)) > p.lv(): v.toast(p.text(3028)); return
	if cat == 20: _ninja().open_exp(it, _draw); return
	_open(it, int(it.get("s", 1)) if cat == 14 else 1, int(d.get("batch", 0)) == 1)

## Grants box rewards directly when space allows; overflows into System Mail when bag or hero roster is full.
func _grant_box_rewards(got: Array, box_name: String) -> void:
	var direct: Array = []
	var overflow := {}
	var hero_room: int = maxi(0, SaveManager.MAX_HEROES - SaveManager.get_heros().size())
	var acc_room: int = maxi(0, SaveManager.get_bag_open_slots(1) - SaveManager.get_bag_used_slots(1))
	var item_room: int = maxi(0, SaveManager.get_bag_open_slots(2) - SaveManager.get_bag_used_slots(2))
	var mat_room: int = maxi(0, SaveManager.get_bag_open_slots(3) - SaveManager.get_bag_used_slots(3))
	var item_seen := {}
	var mat_seen := {}
	for existing in SaveManager.get_items():
		if not (existing is Dictionary): continue
		var ec: int = int(existing.get("c", 2))
		var eid: int = int(existing.get("id", 0))
		if ec == 2: item_seen[eid] = true
		elif ec == 3: mat_seen[eid] = true
	for r in got:
		var k: String = str(r[0])
		var qty: int = maxi(1, int(r[1]))
		var clean: String = k.trim_prefix("h")
		var clean_ok: bool = clean.is_valid_float()
		var clean_id: int = int(round(float(clean))) if clean_ok else -1
		var norm_k: String = ("h%d" % clean_id) if (k.begins_with("h") and clean_ok) else (str(clean_id) if clean_ok else k)
		if k in ["gold", "silver", "energy", "coin", "arenapoint", "contribute", "spoint", "exp", "rxp"]:
			direct.append([k, qty])
		elif clean_ok and GameData.roles.has(clean_id):
			var fit: int = mini(qty, hero_room)
			var extra: int = qty - fit
			hero_room -= fit
			if fit > 0: direct.append([norm_k, fit])
			if extra > 0: overflow[norm_k] = int(overflow.get(norm_k, 0)) + extra
		elif clean_ok and GameData.accessories.has(clean_id):
			var fit_a: int = mini(qty, acc_room)
			var extra_a: int = qty - fit_a
			acc_room -= fit_a
			if fit_a > 0: direct.append([norm_k, fit_a])
			if extra_a > 0: overflow[norm_k] = int(overflow.get(norm_k, 0)) + extra_a
		elif clean_ok and GameData.materials.has(clean_id):
			if mat_seen.has(clean_id) or mat_room > 0:
				if not mat_seen.has(clean_id): mat_room -= 1; mat_seen[clean_id] = true
				direct.append([norm_k, qty])
			else:
				overflow[norm_k] = int(overflow.get(norm_k, 0)) + qty
		elif clean_ok and GameData.items.has(clean_id):
			if item_seen.has(clean_id) or item_room > 0:
				if not item_seen.has(clean_id): item_room -= 1; item_seen[clean_id] = true
				direct.append([norm_k, qty])
			else:
				overflow[norm_k] = int(overflow.get(norm_k, 0)) + qty
		else:
			direct.append([k, qty])
	if not direct.is_empty():
		p.grant(direct)
	if not overflow.is_empty():
		SaveManager.push_mail("Box Reward (Inventory Full)", "Your inventory or ninja roster was full when opening %s. Claim your reward below." % box_name, overflow)
		v.refresh_hud()
		v.toast("Inventory full! Overflow sent to System Mail.")

## Batch boxes: OK opens the next one, Skip opens all remaining boxes and shows the summary popup.
func _open(it: Dictionary, n: int, batch: bool) -> void:
	if not SaveManager.get_items().has(it): _draw(); return
	var meta: Dictionary = GameData.get_item(int(it["id"]))
	var cat: int = int(meta.get("category", 0))
	var box_name: String = str(meta.get("alt", "Box"))
	if cat == 15 and SaveManager.get_heros().size() + n > SaveManager.MAX_HEROES: v.toast(p.text(3014)); return
	var got := SaveManager.open_box(it, n)
	_grant_box_rewards(got, box_name)
	_draw()
	var a := {"list": got}
	var still_left: bool = SaveManager.get_items().has(it) and int(it.get("s", 0)) > 0
	if batch and still_left:
		a["done"] = func(): _open(it, 1, true)
		a["skip"] = func():
			if not SaveManager.get_items().has(it): _draw(); return
			var rem: int = maxi(0, int(it.get("s", 1)))
			if rem <= 0: _draw(); return
			var open_cnt: int = mini(rem, maxi(0, SaveManager.MAX_HEROES - SaveManager.get_heros().size())) if cat == 15 else rem
			if open_cnt <= 0:
				v.toast(p.text(3014)); _draw(); return
			var skip_got := SaveManager.open_box(it, open_cnt)
			_grant_box_rewards(skip_got, box_name)
			_draw()
			if not skip_got.is_empty():
				p.go("gainItem", {"list": skip_got})
	if got.size() == 1 and GameData.roles.has(int(str(got[0][0]))):
		a["rid"] = int(str(got[0][0])); a["heti"] = not (batch and still_left)
		if batch and still_left: a["again"] = a["skip"]
		p.go("gainNinJa", a)
	elif not got.is_empty(): p.go("gainItem", a)
