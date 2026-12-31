extends RefCounted
## FeaturesEconomy — 1:1 6-Tab Forge, Folder-Tab Store, Full-Screen Special Claw Crane,
## Tabbed Warehouse, Laboratory Multi-Select Soul Fusion, and Daily Events

var v: Node
var _shop_page: int = 1
var _sel_eq_idx: int = 0
var _wh_page: int = 0
var _lab_tab: int = 0 # 0=Combine, 1=Soul Fusion, 2=Skill Transfer
var _fusion_target: String = ""
var _fusion_fodders: Array = []
var _reforge_picks: Array = [] # Array of unequipped item dicts (max 3)
var _pending_refine: Dictionary = {}
var _sel_refine_scroll: int = 0

func _init(village: Node) -> void:
	v = village

func open_warehouse(tab: int = 0) -> void:
	v.pages.enter(Pages.VIEW, "beibao", func(): open_warehouse(tab))
	var res: Dictionary = v.open_ccbi_scene("scene/BeiBaoScene", Vector2(1280, 640), Vector2.ZERO)
	var o: Dictionary = res["outlets"]
	var bgc: Control = o.get("bgContainer")
	if o.has("closeBtn"): CCBLoader.bind_click(o["closeBtn"], v.close_all_overlays)

	var tab_defs := [
		["allBtn", "allBtn0", 0],
		["accBtn", "accBtn0", 1],
		["itemBtn", "itemBtn0", 2],
		["imatBtn", "imatBtn0", 3],
	]
	for td in tab_defs:
		var ina_n: Control = o.get(td[0])
		var act_n: Control = o.get(td[1])
		var tidx: int = int(td[2])
		var is_act := (tab == tidx)
		if act_n: act_n.visible = is_act
		if ina_n:
			ina_n.visible = not is_act
			CCBLoader.bind_click(ina_n, func(): _wh_page = 0; open_warehouse(tidx))

	if not bgc: return
	var filtered: Array = []
	for it in SaveManager.get_items():
		var cat := int(it.get("c", 2))
		if tab == 1 and cat != 1: continue
		if tab == 2 and cat != 2: continue
		if tab == 3 and cat != 3: continue
		filtered.append(it)
	# Sort by category (gear first), quality desc, level desc
	filtered.sort_custom(func(a, b):
		var ca := int(a.get("c", 2)); var cb := int(b.get("c", 2))
		if ca != cb: return ca < cb
		var qa := int(GameData.get_item(int(a.get("id", 0))).get("quality", 1))
		var qb := int(GameData.get_item(int(b.get("id", 0))).get("quality", 1))
		if qa != qb: return qa > qb
		return int(a.get("lv", 0)) > int(b.get("lv", 0))
	)
	var per_page := 40 # 10 columns x 4 rows (exact img 10!)
	var total_pages := maxi(1, int(ceil(float(filtered.size()) / float(per_page))))
	_wh_page = clampi(_wh_page, 0, total_pages - 1)

	var grid := GridContainer.new(); grid.columns = 10
	grid.position = Vector2(-424, -468)
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 12)
	bgc.add_child(grid)

	var start_i := _wh_page * per_page
	for i in range(per_page):
		var idx := start_i + i
		var cell := Control.new(); cell.custom_minimum_size = Vector2(76, 76)
		var slot_bg := TextureRect.new(); slot_bg.texture = GameData.ui("iicon", "skillBg01")
		slot_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; slot_bg.size = Vector2(76, 76)
		slot_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE; cell.add_child(slot_bg)
		if idx < filtered.size():
			var it_ref: Dictionary = filtered[idx]
			var id := int(it_ref.get("id", 0))
			var meta := GameData.get_item(id)
			var q := int(meta.get("quality", 1))
			var qty := int(it_ref.get("s", 1))
			var fi: Control = v.make_framed_icon(GameData.get_item_tex(str(meta.get("icon", ""))), q, 64.0)
			fi.position = Vector2(6, 6); fi.mouse_filter = Control.MOUSE_FILTER_IGNORE; cell.add_child(fi)
			if int(it_ref.get("c", 2)) == 1 and int(it_ref.get("lv", 0)) > 0:
				var lv := GameData.make_outline_label("+%d" % int(it_ref.get("lv", 0)), 12, Color(0.65, 1.0, 0.65), 3)
				lv.position = Vector2(28, 3); lv.size = Vector2(44, 18); lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				lv.mouse_filter = Control.MOUSE_FILTER_IGNORE; cell.add_child(lv)
			elif int(it_ref.get("c", 2)) != 1 and qty > 1:
				var qt := GameData.make_outline_label("x%d" % qty, 12, Color.WHITE, 3)
				qt.position = Vector2(6, 52); qt.size = Vector2(64, 18); qt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				qt.mouse_filter = Control.MOUSE_FILTER_IGNORE; cell.add_child(qt)
			var b := Button.new(); b.position = Vector2.ZERO; b.size = Vector2(76, 76); b.flat = true
			b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			b.tooltip_text = "%s (x%d)" % [str(meta.get("alt", "#%d" % id)), qty]
			b.pressed.connect(func(): _open_item_detail(it_ref, tab))
			cell.add_child(b)
		grid.add_child(cell)

	# Bottom authentic LRMenuCCB pagination bar (`< 1 / 18 >`)
	var pager := GameData.make_lr_pager(_wh_page, total_pages, func():
		_wh_page = maxi(0, _wh_page - 1); open_warehouse(tab)
	, func():
		_wh_page = mini(total_pages - 1, _wh_page + 1); open_warehouse(tab)
	)
	pager.position = Vector2(0, -56)
	bgc.add_child(pager)

func _open_item_detail(it_ref: Dictionary, return_tab: int) -> void:
	var id := int(it_ref.get("id", 0))
	var meta := GameData.get_item(id)
	var q := int(meta.get("quality", 1))
	var qty := int(it_ref.get("s", 1))
	var box: Control = v.open_popup_box(Vector2(480, 260))
	var vb := VBoxContainer.new(); vb.alignment = BoxContainer.ALIGNMENT_CENTER; vb.add_theme_constant_override("separation", 10); box.add_child(vb)
	var hr := HBoxContainer.new(); hr.alignment = BoxContainer.ALIGNMENT_CENTER; hr.add_theme_constant_override("separation", 14)
	hr.add_child(v.make_framed_icon(GameData.get_item_tex(str(meta.get("icon", ""))), q, 72.0))
	var nm := Label.new(); nm.text = "%s\nGrade: %s  •  Owned: %d" % [str(meta.get("alt", "#%d" % id)), GameData.get_rank_label(q), qty]
	nm.add_theme_font_size_override("font_size", 16); nm.add_theme_color_override("font_color", Color(0.24, 0.14, 0.06))
	hr.add_child(nm); vb.add_child(hr)
	var ds := Label.new(); ds.text = str(meta.get("desc", "Shinobi item.")); ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ds.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; ds.add_theme_font_size_override("font_size", 13); ds.add_theme_color_override("font_color", Color(0.36, 0.24, 0.14))
	vb.add_child(ds)
	var br := HBoxContainer.new(); br.alignment = BoxContainer.ALIGNMENT_CENTER; br.add_theme_constant_override("separation", 12)
	if id in [5424, 5425, 5426, 5427, 5429, 5430]:
		br.add_child(GameData.make_sprite_btn("gold", "Use on Ninja", func(): _open_exp_hero_picker(id, qty, return_tab), Vector2(142, 38), 13))
	if id in [5421, 5422, 5423, 5428, 5057, 5058]:
		br.add_child(GameData.make_tex_btn(GameData.ui("ibutton", "shiyong"), Vector2(108, 38), func(): v.toast(SaveManager.open_chest(id, 1)); v.clear_popup(); open_warehouse(return_tab)))
		if qty >= 10:
			br.add_child(GameData.make_sprite_btn("blue", "Open x10", func(): v.toast(SaveManager.open_chest(id, 10)); v.clear_popup(); open_warehouse(return_tab), Vector2(118, 38), 14))
	br.add_child(GameData.make_tex_btn(GameData.ui("ibutton", "chushou"), Vector2(104, 38), func(): v.toast(SaveManager.sell_item(it_ref)); v.refresh_hud(); v.clear_popup(); open_warehouse(return_tab)))
	vb.add_child(br)

func _open_exp_hero_picker(item_id: int, qty: int, return_tab: int) -> void:
	var meta: Dictionary = GameData.get_item(item_id)
	var exp_val: int = GameData.get_item_exp_value(item_id)
	var v_lv: int = maxi(1, int(SaveManager.get_player().get("lv", 1)))
	var box: Control = v.open_popup_box(Vector2(560, 420))
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 8); box.add_child(vb)
	var tl := Label.new(); tl.text = "Use %s (+%d EXP, Owned: %d)" % [str(meta.get("alt", "EXP Item")), exp_val, qty]
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tl.add_theme_font_size_override("font_size", 16); tl.add_theme_color_override("font_color", Color(0.24, 0.14, 0.06))
	vb.add_child(tl)
	var scr := ScrollContainer.new(); scr.custom_minimum_size = Vector2(520, 320)
	scr.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; vb.add_child(scr)
	var lst := VBoxContainer.new(); lst.size_flags_horizontal = Control.SIZE_EXPAND_FILL; lst.add_theme_constant_override("separation", 6)
	scr.add_child(lst)
	var entries: Array = v.get_sorted_heroes()
	for i in range(mini(30, entries.size())):
		var e: Dictionary = entries[i]
		var hk: String = str(e["key"])
		var h: Dictionary = e["hero"]
		var rr: Dictionary = GameData.get_role(int(h.get("id", 17)))
		var q: int = int(rr.get("quality", 1))
		var h_lv: int = maxi(1, int(h.get("lv", 1)))
		var row_p := PanelContainer.new()
		row_p.add_theme_stylebox_override("panel", GameData.make_9patch("iRGB32", "RGB_f1eee9", 10.0, 8.0, 6.0))
		var hb := HBoxContainer.new(); hb.add_theme_constant_override("separation", 10)
		hb.add_child(v.make_framed_icon(GameData.get_head_tex(GameData.get_hero_display_xml(h)), q, 46.0))
		var ivb := VBoxContainer.new(); ivb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var nm := Label.new(); nm.text = "%s  (Lv.%d / %d)" % [str(rr.get("alt", "Ninja")), h_lv, v_lv]
		nm.add_theme_font_size_override("font_size", 14); nm.add_theme_color_override("font_color", GameData.get_rank_color(q).darkened(0.28))
		ivb.add_child(nm)
		var req: int = GameData.get_hero_exp_req(h_lv)
		var xp_l := Label.new(); xp_l.text = "EXP: %d / %d" % [int(h.get("rxp", 0)), req] if req > 0 else "MAX"
		xp_l.add_theme_font_size_override("font_size", 11); xp_l.add_theme_color_override("font_color", Color(0.32, 0.22, 0.14))
		ivb.add_child(xp_l); hb.add_child(ivb)
		hb.add_child(GameData.make_sprite_btn("gold", "x1", func():
			var res_e: Dictionary = SaveManager.use_exp_item_on_hero(hk, item_id, 1)
			v.toast(str(res_e.get("msg", ""))); v.refresh_hud(); v.clear_popup(); open_warehouse(return_tab)
		, Vector2(60, 32), 12))
		if qty >= 5:
			hb.add_child(GameData.make_sprite_btn("orange", "x5", func():
				var res_e5: Dictionary = SaveManager.use_exp_item_on_hero(hk, item_id, 5)
				v.toast(str(res_e5.get("msg", ""))); v.refresh_hud(); v.clear_popup(); open_warehouse(return_tab)
			, Vector2(60, 32), 12))
		row_p.add_child(hb); lst.add_child(row_p)

# === FORGE (True 1:1 CCBI EnhanceScene.json — ALL 6 tabs & equipped-first sorting matching img 9!) ===
func _collect_forge_gears(only_unequipped: bool) -> Array:
	var out: Array = []
	if not only_unequipped:
		var entries: Array = v.get_sorted_heroes()
		for e in entries:
			var h: Dictionary = e["hero"]
			var rr := GameData.get_role(int(h.get("id", 17)))
			var owner_str := "%s+%d" % [str(rr.get("alt", "Ninja")), int(h.get("qlv", 0))]
			var eqs = h.get("equip", [])
			if eqs is Array:
				for ei in range(eqs.size()):
					if eqs[ei] is Dictionary:
						out.append({"item": eqs[ei], "owner": owner_str, "hkey": e["key"]})
	var bag: Array = []
	for it in SaveManager.get_items():
		if int(it.get("c", 2)) == 1:
			bag.append({"item": it, "owner": "", "hkey": ""})
	bag.sort_custom(func(a, b):
		var qa := int(GameData.get_item(int(a["item"].get("id", 0))).get("quality", 1))
		var qb := int(GameData.get_item(int(b["item"].get("id", 0))).get("quality", 1))
		if qa != qb: return qa > qb
		return int(a["item"].get("lv", 0)) > int(b["item"].get("lv", 0))
	)
	out.append_array(bag)
	return out

func open_forge(tab: int = 0) -> void:
	v.pages.enter(Pages.VIEW, "compose" if tab == 4 else "enhance", func(): open_forge(tab))
	# Tab 4: Authentic ComposeScene + ComposeUnit list!
	if tab == 4:
		var cres: Dictionary = v.open_ccbi_scene("scene/ComposeScene", Vector2.ZERO, Vector2(640, 640))
		var croot: Control = cres["root"]
		var co: Dictionary = cres["outlets"]
		if co.has("closeBtn"): CCBLoader.bind_click(co["closeBtn"], v.close_all_overlays)
		for hid in ["duanzaoTip", "composeTip"]:
			if co.has(hid): co[hid].visible = false
		var c_tabs := [
			["tab_qianghua", 0], ["tab_xilian", 1], ["tab_jinglian", 2],
			["tab_fenjie", 3], ["tab_reforge", 5],
		]
		for ct in c_tabs:
			var tn: Control = co.get(ct[0])
			var tidx: int = int(ct[1])
			if tn:
				CCBLoader.bind_click(tn, func(): _sel_eq_idx = 0; _reforge_picks.clear(); open_forge(tidx))
		var scr := ScrollContainer.new(); scr.position = Vector2(-446, -562); scr.size = Vector2(892, 526)
		scr.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; croot.add_child(scr)
		var lst := VBoxContainer.new(); lst.add_theme_constant_override("separation", 10); lst.size_flags_horizontal = Control.SIZE_EXPAND_FILL; scr.add_child(lst)
		for f in GameData.formulas:
			var prod_id := int(f.get("product", 0))
			var meta := GameData.get_item(prod_id)
			if meta.is_empty(): continue
			var cu := CCBLoader.instantiate("scene/ComposeUnit", Vector2.ZERO)
			var uroot: Control = cu["root"]
			var uo: Dictionary = cu["outlets"]
			var row_w := Control.new(); row_w.custom_minimum_size = Vector2(860, 140)
			uroot.position = Vector2(10, 140)
			row_w.add_child(uroot)
			if uo.has("redTip"): uo["redTip"].visible = false
			# Parse `<id|qty>` material tokens
			var mat_tokens := str(f.get("cost", "")).split("<")
			var mats: Array = []
			for mt in mat_tokens:
				var clean := mt.replace(">", "").strip_edges()
				if clean.is_empty() or not clean.contains("|"): continue
				var ps := clean.split("|")
				mats.append([int(ps[0]), int(ps[1])])
			var mat_xs := [100.0, 276.0, 459.0]
			for mi in range(3):
				var lbg_n: Control = uo.get("lbg%d" % mi)
				if mi < mats.size():
					var mid: int = int(mats[mi][0]); var need: int = int(mats[mi][1])
					var mmeta := GameData.get_item(mid); var have := SaveManager.get_item_qty(mid)
					var mfi: Control = v.make_framed_icon(GameData.get_item_tex(str(mmeta.get("icon", ""))), int(mmeta.get("quality", 1)), 64.0)
					mfi.position = Vector2(mat_xs[mi] - 32.0, -104.0); uroot.add_child(mfi)
					var ml := GameData.make_outline_label("%d/%d" % [have, need], 12, Color(0.55, 1.0, 0.55) if have >= need else Color(1.0, 0.55, 0.55), 3)
					ml.position = Vector2(mat_xs[mi] - 58.0, -34.0); ml.size = Vector2(116, 22)
					ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; uroot.add_child(ml)
					if lbg_n: lbg_n.visible = true
				elif lbg_n:
					lbg_n.visible = false
			# Product icon & title right of arrow + spacing before Synthesize button
			var pfi: Control = v.make_framed_icon(GameData.get_item_tex(str(meta.get("icon", ""))), int(meta.get("quality", 2)), 74.0)
			pfi.position = Vector2(586, -110); uroot.add_child(pfi)
			var pn := Label.new(); pn.text = str(meta.get("alt", "#%d" % prod_id))
			pn.position = Vector2(562, -30); pn.size = Vector2(124, 22); pn.clip_text = true
			pn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; pn.add_theme_font_size_override("font_size", 11)
			pn.add_theme_color_override("font_color", Color(0.24, 0.14, 0.06)); uroot.add_child(pn)
			if uo.has("hecheng"):
				uo["hecheng"].position.x = 696.0
				var fc: Dictionary = f
				CCBLoader.bind_click(uo["hecheng"], func(): v.toast(SaveManager.synthesize_formula(fc)); v.refresh_hud(); open_forge(4))
			lst.add_child(row_w)
		return

	var res: Dictionary = v.open_ccbi_scene("scene/EnhanceScene", Vector2.ZERO, Vector2(640, 640))
	var root: Control = res["root"]
	var o: Dictionary = res["outlets"]
	var sub_o: Dictionary = res["sub_outlets"]
	if o.has("closeBtn"): CCBLoader.bind_click(o["closeBtn"], v.close_all_overlays)

	# Wire 6 exact CCBI tab sprites
	var tab_defs := [
		["tab_qianghua", "tab_qianghua_g", 0],
		["tab_xilian", "tab_xilian_g", 1],
		["tab_jinglian", "tab_jinglian_g", 2],
		["tab_fenjie", "tab_fenjie_g", 3],
		["tab_hecheng", "", 4],
		["tab_reforge", "tab_reforge_g", 5],
	]
	for td in tab_defs:
		var act_n: Control = o.get(td[0])
		var ina_n: Control = o.get(td[1]) if not str(td[1]).is_empty() else null
		var tidx: int = int(td[2])
		var is_act := (tab == tidx)
		if ina_n:
			if act_n: act_n.visible = is_act
			ina_n.visible = not is_act
			CCBLoader.bind_click(ina_n, func(): _sel_eq_idx = 0; _reforge_picks.clear(); _pending_refine.clear(); open_forge(tidx))
		elif act_n:
			act_n.visible = true
			act_n.modulate = Color(1, 1, 1, 1) if is_act else Color(0.75, 0.72, 0.68, 1)
			CCBLoader.bind_click(act_n, func(): _sel_eq_idx = 0; _reforge_picks.clear(); _pending_refine.clear(); open_forge(tidx))

	for hid in ["qhGuang", "duanzaoTip", "composeTip", "enhanceTip", "lqsj", "huidi", "refresh", "qianghuageduan"]:
		if o.has(hid): o[hid].visible = false
	if o.has("itemInfo"): o["itemInfo"].visible = (tab != 5)
	if o.has("jinglianCCB"):
		o["jinglianCCB"].visible = (tab == 2)
		o["jinglianCCB"].position = Vector2(-20, -427)
	if o.has("decomposeCCB"):
		o["decomposeCCB"].visible = (tab == 3)
		o["decomposeCCB"].position = Vector2(-20, -433)
	if o.has("reforgeCCB"):
		o["reforgeCCB"].visible = (tab == 5)
		o["reforgeCCB"].position = Vector2(-5, -27)
	if o.has("qianghuashici"): o["qianghuashici"].visible = (tab == 0)

	# Left list with EXACT equipped-first sorting (img 9!)
	var only_bag := (tab == 3 or tab == 5)
	var gears := _collect_forge_gears(only_bag)
	if _sel_eq_idx >= gears.size(): _sel_eq_idx = 0

	var left_scr := ScrollContainer.new()
	left_scr.position = Vector2(-446, -562)
	left_scr.size = Vector2(414, 526)
	left_scr.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(left_scr)
	var left_lst := VBoxContainer.new(); left_lst.add_theme_constant_override("separation", 4); left_lst.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_scr.add_child(left_lst)

	for gi in range(gears.size()):
		var entry: Dictionary = gears[gi]
		var g: Dictionary = entry["item"]
		var owner_s: String = entry["owner"]
		var meta := GameData.get_item(int(g.get("id", 0)))
		var q := int(meta.get("quality", 1))
		var is_sel := (_reforge_picks.has(g)) if tab == 5 else (gi == _sel_eq_idx)
		var idx_c := gi

		var row_w := Control.new(); row_w.custom_minimum_size = Vector2(396, 72)
		var u_res := CCBLoader.instantiate("scene/EnhanceUnit", Vector2.ZERO)
		var u_root: Control = u_res["root"]
		u_root.position = Vector2(0, 70)
		var uo: Dictionary = u_res["outlets"]
		if uo.has("redTip"): uo["redTip"].visible = false
		if uo.has("bg") and uo["bg"] is NinePatchRect:
			uo["bg"].modulate = Color(1.0, 0.92, 0.74) if is_sel else Color.WHITE
		CCBLoader.set_text(uo.get("caTF"), "%s +%d" % [str(meta.get("alt", "Gear")), int(g.get("lv", 0))])
		if uo.has("caTF") and uo["caTF"] is Label:
			uo["caTF"].add_theme_color_override("font_color", GameData.get_rank_color(q).darkened(0.30))
			uo["caTF"].add_theme_font_size_override("font_size", 15)
			uo["caTF"].size = Vector2(300, 24); uo["caTF"].clip_text = true
		CCBLoader.set_text(uo.get("nameTF"), owner_s if not owner_s.is_empty() else "Grade: %s" % GameData.get_rank_label(q))
		if uo.has("nameTF") and uo["nameTF"] is Label:
			uo["nameTF"].add_theme_color_override("font_color", Color(0.10, 0.56, 0.68) if not owner_s.is_empty() else Color(0.38, 0.28, 0.18))
			uo["nameTF"].position = Vector2(126, -30)
			uo["nameTF"].size = Vector2(250, 22)
		row_w.add_child(u_root)

		var fi: Control = v.make_framed_icon(GameData.get_item_tex(str(meta.get("icon", ""))), q, 56.0)
		fi.position = Vector2(8, 7); fi.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_w.add_child(fi)
		if int(g.get("lv", 0)) > 0:
			var lvt := GameData.make_outline_label("+%d" % int(g.get("lv", 0)), 11, Color(0.65, 1.0, 0.65), 3)
			lvt.position = Vector2(24, 4); lvt.size = Vector2(40, 16); lvt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			lvt.mouse_filter = Control.MOUSE_FILTER_IGNORE; row_w.add_child(lvt)

		var clk := Button.new(); clk.position = Vector2.ZERO; clk.size = Vector2(395, 70); clk.flat = true
		clk.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var g_ref: Dictionary = g
		clk.pressed.connect(func():
			GameData.play_sfx("click")
			if tab == 5:
				if _reforge_picks.has(g_ref): _reforge_picks.erase(g_ref)
				elif _reforge_picks.size() < 3: _reforge_picks.append(g_ref)
			else:
				_sel_eq_idx = idx_c
				_pending_refine.clear()
			open_forge(tab)
		)
		row_w.add_child(clk)
		left_lst.add_child(row_w)

	if gears.is_empty(): return
	var sel: Dictionary = gears[_sel_eq_idx]["item"]
	var smeta := GameData.get_item(int(sel.get("id", 0)))
	var sq := int(smeta.get("quality", 1))
	var slv := int(sel.get("lv", 0))
	var part_names := {1: "Weapon", 2: "Armor", 3: "Helmet", 4: "Boots"}
	var part_str := str(part_names.get(int(smeta.get("type", 1)), "Gear"))

	# Hide Enhance-specific controls on Disassemble/Reforge/Reinforce
	var show_cmp := (tab == 0 or tab == 1)
	for hid in ["resultBG", "beforeTTF", "afterTTF", "b0", "b1", "b2", "b3", "bv0", "bv1", "bv2", "bv3", "a0", "a1", "a2", "a3", "av0", "av1", "av2", "av3", "jiantou0", "jiantou1", "jiantou2", "jiantou3", "qianghua", "xilian", "costBG", "costTTF", "costSilver", "costStone", "silverImg", "stoneImg", "GodStoneImg", "costGodStone"]:
		if o.has(hid): o[hid].visible = show_cmp

	# Top-right Item Header via authentic embedded `ItemUnit.json`!
	if tab != 5:
		var io: Dictionary = sub_o.get("itemInfo", {})
		if not io.is_empty():
			CCBLoader.set_text(io.get("caTF"), "%s +%d" % [str(smeta.get("alt", "Gear")), slv])
			if io.has("caTF") and io["caTF"] is Label:
				io["caTF"].add_theme_color_override("font_color", GameData.get_rank_color(sq).darkened(0.28))
				io["caTF"].add_theme_font_size_override("font_size", 18)
				io["caTF"].size = Vector2(310, 28); io["caTF"].clip_text = true
			CCBLoader.set_text(io.get("lvTF"), "Use Level:")
			CCBLoader.set_text(io.get("sydj"), str(maxi(1, int(smeta.get("useLv", 1)))))
			CCBLoader.set_text(io.get("qualityTF"), "Grade:")
			CCBLoader.set_text(io.get("pz"), GameData.get_rank_label(sq))
			CCBLoader.set_text(io.get("posTF"), "Part:")
			CCBLoader.set_text(io.get("bw"), part_str)
			for ik in ["lvTF", "sydj", "qualityTF", "pz", "posTF", "bw"]:
				if io.has(ik) and io[ik] is Label:
					io[ik].add_theme_color_override("font_color", Color(0.28, 0.18, 0.10))
					io[ik].add_theme_font_size_override("font_size", 14)
			var ibg: Control = io.get("itemBg")
			if ibg:
				var fi: Control = v.make_framed_icon(GameData.get_item_tex(str(smeta.get("icon", ""))), sq, ibg.size.x * 0.90)
				fi.position = (ibg.size - fi.size) * 0.5
				fi.mouse_filter = Control.MOUSE_FILTER_IGNORE
				ibg.add_child(fi)

	if tab == 0 or tab == 1:
		var v_lv: int = maxi(1, int(SaveManager.get_player().get("lv", 1)))
		var cur_st: Dictionary = GameData.calc_equip_stats(sel, 0)
		var nxt_st: Dictionary = GameData.calc_equip_stats(sel, 1)
		var cat: int = clampi(int(smeta.get("category", 0)), 0, 3)
		var w_props_raw = sel.get("props", [])
		var w_props: Array = w_props_raw if w_props_raw is Array else []
		if tab == 0:
			CCBLoader.set_text(o.get("beforeTTF"), "Before (+%d)" % slv)
			CCBLoader.set_text(o.get("afterTTF"), "MAX (Lv.%d)" % v_lv if slv >= v_lv else "After (+%d)" % (slv + 1))
			CCBLoader.set_text(o.get("b0"), "Attack");  CCBLoader.set_text(o.get("bv0"), str(int(cur_st["att"])))
			CCBLoader.set_text(o.get("a0"), "Attack");  CCBLoader.set_text(o.get("av0"), str(int(nxt_st["att"] if slv < v_lv else cur_st["att"])))
			CCBLoader.set_text(o.get("b1"), "Defense"); CCBLoader.set_text(o.get("bv1"), str(int(cur_st["def"])))
			CCBLoader.set_text(o.get("a1"), "Defense"); CCBLoader.set_text(o.get("av1"), str(int(nxt_st["def"] if slv < v_lv else cur_st["def"])))
			CCBLoader.set_text(o.get("b2"), "Agility"); CCBLoader.set_text(o.get("bv2"), str(int(cur_st["agi"])))
			CCBLoader.set_text(o.get("a2"), "Agility"); CCBLoader.set_text(o.get("av2"), str(int(nxt_st["agi"] if slv < v_lv else cur_st["agi"])))
			CCBLoader.set_text(o.get("b3"), "HP");      CCBLoader.set_text(o.get("bv3"), str(int(cur_st["hp"])))
			CCBLoader.set_text(o.get("a3"), "HP");      CCBLoader.set_text(o.get("av3"), str(int(nxt_st["hp"] if slv < v_lv else cur_st["hp"])))
		else:
			const PROP_ORDER := [[0, 3, 2, 1], [1, 2, 3, 0], [2, 0, 1, 3], [3, 1, 0, 2]]
			var order: Array = PROP_ORDER[cat]
			var next_prop: int = int(order[w_props.size() + 1]) if w_props.size() < 3 else -1
			CCBLoader.set_text(o.get("beforeTTF"), "Unlocked (%d/3)" % w_props.size())
			CCBLoader.set_text(o.get("afterTTF"), "All Unlocked!" if next_prop < 0 else "Next: +%s" % GameData.get_stat_label(next_prop))
			var stat_keys := [0, 1, 3, 2] # b0=ATK, b1=DEF, b2=AGI, b3=HP
			var cur_vals := [int(cur_st["att"]), int(cur_st["def"]), int(cur_st["agi"]), int(cur_st["hp"])]
			for si in range(4):
				var sk: int = int(stat_keys[si])
				var is_main: bool = (sk == cat)
				var is_un: bool = is_main or w_props.has(sk)
				var is_nxt: bool = (sk == next_prop)
				CCBLoader.set_text(o.get("b%d" % si), GameData.get_stat_label(sk))
				CCBLoader.set_text(o.get("bv%d" % si), str(cur_vals[si]) if is_un else "Locked")
				CCBLoader.set_text(o.get("a%d" % si), GameData.get_stat_label(sk))
				CCBLoader.set_text(o.get("av%d" % si), "UNLOCK!" if is_nxt else (str(cur_vals[si]) if is_un else "Locked"))
		if o.has("beforeTTF") and o["beforeTTF"] is Label:
			o["beforeTTF"].position.y -= 8
			o["beforeTTF"].size = Vector2(160, 24)
			o["beforeTTF"].add_theme_font_size_override("font_size", 15)
		if o.has("afterTTF") and o["afterTTF"] is Label:
			o["afterTTF"].position.y -= 8
			o["afterTTF"].size = Vector2(180, 24)
			o["afterTTF"].add_theme_font_size_override("font_size", 15)
		for lid in ["b0", "b1", "b2", "b3", "a0", "a1", "a2", "a3"]:
			if o.has(lid) and o[lid] is Label:
				o[lid].position.x -= 12
				o[lid].add_theme_font_size_override("font_size", 15)
		for lid in ["bv0", "bv1", "bv2", "bv3", "av0", "av1", "av2", "av3"]:
			if o.has(lid) and o[lid] is Label:
				o[lid].position.x += 6
				o[lid].add_theme_font_size_override("font_size", 14)
		for lid in ["beforeTTF", "afterTTF", "b0", "b1", "b2", "b3", "bv0", "bv1", "bv2", "bv3", "a0", "a1", "a2", "a3", "av0", "av1", "av2", "av3"]:
			if o.has(lid) and o[lid] is Label:
				o[lid].add_theme_color_override("font_color", Color(0.84, 0.36, 0.10) if lid.begins_with("a") else Color(0.22, 0.14, 0.08))
		var use_wash := (tab == 1)
		if o.has("silverImg"): o["silverImg"].visible = not use_wash; o["silverImg"].position.x = 290
		if o.has("costSilver"):
			o["costSilver"].visible = not use_wash
			var enh_cost: int = GameData.get_enhance_silver_cost(slv, slv + 1, sq)
			CCBLoader.set_text(o["costSilver"], "MAX" if slv >= v_lv else str(enh_cost))
			if o["costSilver"] is Label: o["costSilver"].position.x = 326
		var w_cost: Dictionary = GameData.get_wash_stone_cost(sq, w_props.size())
		var w_need: int = int(w_cost["need"])
		var w_have: int = SaveManager.get_item_qty(int(w_cost["stone_id"]))
		if o.has("stoneImg"): o["stoneImg"].visible = use_wash and sq < 8; o["stoneImg"].position.x = 290
		if o.has("costStone"):
			o["costStone"].visible = use_wash and sq < 8
			CCBLoader.set_text(o["costStone"], "MAX" if w_props.size() >= 3 else "%d/%d" % [w_have, w_need])
			if o["costStone"] is Label: o["costStone"].position.x = 326
		if o.has("GodStoneImg"): o["GodStoneImg"].visible = use_wash and sq >= 8; o["GodStoneImg"].position.x = 290
		if o.has("costGodStone"):
			o["costGodStone"].visible = use_wash and sq >= 8
			CCBLoader.set_text(o["costGodStone"], "MAX" if w_props.size() >= 3 else "%d/%d" % [w_have, w_need])
			if o["costGodStone"] is Label: o["costGodStone"].position.x = 326
		if o.has("costTTF"):
			CCBLoader.set_text(o["costTTF"], "Cost:")
			if o["costTTF"] is Label:
				o["costTTF"].position = Vector2(224, o["costTTF"].position.y)
				o["costTTF"].size = Vector2(62, 26)
				o["costTTF"].add_theme_color_override("font_color", Color(0.24, 0.14, 0.06))
		if o.has("qianghua"):
			o["qianghua"].visible = (tab == 0)
			CCBLoader.bind_click(o["qianghua"], func(): v.toast(SaveManager.enhance_acc(sel, 1)); v.refresh_hud(); open_forge(tab))
		if o.has("qianghuashici"):
			CCBLoader.bind_click(o["qianghuashici"], func():
				v.toast(SaveManager.enhance_acc(sel, 10)); v.refresh_hud(); open_forge(tab)
			)
		if o.has("xilian"):
			o["xilian"].visible = (tab == 1)
			CCBLoader.bind_click(o["xilian"], func(): v.toast(SaveManager.wash_acc(sel)); v.refresh_hud(); open_forge(tab))
	elif tab == 2:
		# Skill Refine tab — authentic embedded `JinglianUnit.json` + Scroll Picker + Keep/Cancel Preview!
		var jo: Dictionary = sub_o.get("jinglianCCB", {})
		var scroll_ids := [5065, 5061, 5062, 5063, 5064, 5067, 5068]
		var scroll_costs := {5065: 50000, 5061: 70000, 5062: 90000, 5063: 110000, 5064: 130000, 5067: 160000, 5068: 200000}
		if _sel_refine_scroll == 0 or not scroll_ids.has(_sel_refine_scroll):
			_sel_refine_scroll = 5062
			for s_try in [5068, 5067, 5064, 5063, 5062, 5061, 5065]:
				if SaveManager.get_item_qty(s_try) >= 10:
					_sel_refine_scroll = s_try
					break
		var cur_ref_raw = sel.get("refineProps", [])
		var cur_ref_str: String = "Current Refine:\n(None)"
		if cur_ref_raw is Array and not cur_ref_raw.is_empty() and cur_ref_raw[0] is Dictionary:
			var r0: Dictionary = cur_ref_raw[0]
			var rsk: Dictionary = GameData.get_skill(int(r0.get("id", 0)))
			cur_ref_str = "Current Refine:\n%s [%s]\nEffect +%d%%" % [
				str(rsk.get("alt", "Skill")),
				GameData.get_rank_label(int(rsk.get("quality", 1))),
				int(r0.get("effect", 5))
			]
		var s_meta: Dictionary = GameData.get_item(_sel_refine_scroll)
		var s_have: int = SaveManager.get_item_qty(_sel_refine_scroll)
		var s_cost: int = int(scroll_costs.get(_sel_refine_scroll, 90000))
		var has_pend: bool = not _pending_refine.is_empty()
		if not jo.is_empty():
			CCBLoader.set_text(jo.get("beforeLabel"), cur_ref_str)
			if jo.has("beforeLabel") and jo["beforeLabel"] is Label:
				jo["beforeLabel"].size = Vector2(180, 120)
				jo["beforeLabel"].autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				jo["beforeLabel"].add_theme_color_override("font_color", Color(0.24, 0.14, 0.06))
				jo["beforeLabel"].add_theme_font_size_override("font_size", 14)
			var aft_txt: String = "Next (10x %s):\n%s Skill\nOwned: %d/10" % [
				GameData.get_rank_label(int(s_meta.get("quality", 4))),
				GameData.get_rank_label(int(s_meta.get("quality", 4))),
				s_have
			]
			if has_pend:
				aft_txt = "NEW ROLLED:\n%s [%s]\nEffect +%d%%" % [
					str(_pending_refine.get("skill_name", "Skill")),
					GameData.get_rank_label(int(_pending_refine.get("quality", 1))),
					int(_pending_refine.get("effect", 5))
				]
			CCBLoader.set_text(jo.get("afterLabel"), aft_txt)
			if jo.has("afterLabel") and jo["afterLabel"] is Label:
				jo["afterLabel"].size = Vector2(190, 120)
				jo["afterLabel"].autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				jo["afterLabel"].add_theme_color_override("font_color", Color(0.10, 0.56, 0.16) if has_pend else Color(0.84, 0.36, 0.10))
				jo["afterLabel"].add_theme_font_size_override("font_size", 14)
			CCBLoader.set_text(jo.get("costLabel"), str(s_cost))
			if jo.has("costLabel") and jo["costLabel"] is Label:
				jo["costLabel"].add_theme_color_override("font_color", Color(0.24, 0.14, 0.06))
			if jo.has("jinglianBtn"):
				jo["jinglianBtn"].visible = not has_pend
				CCBLoader.bind_click(jo["jinglianBtn"], func():
					var rr_res: Dictionary = SaveManager.roll_refine_acc_skill(sel, _sel_refine_scroll)
					if bool(rr_res.get("ok", false)):
						_pending_refine = rr_res
						v.toast("Rolled %s +%d%%! Choose Keep or Cancel." % [str(rr_res["skill_name"]), int(rr_res["effect"])])
					else:
						v.toast(str(rr_res.get("msg", "Refine failed!")))
					v.refresh_hud(); open_forge(2)
				)
			# Scroll selector strip inside JinglianUnit empty peach area (Godot y=0..220 inside 450x400!)
			var jl_node: Control = o.get("jinglianCCB")
			if jl_node:
				var s_hdr := Label.new()
				s_hdr.text = "Select Skill Scroll (x10 required):"
				s_hdr.position = Vector2(18, 22)
				s_hdr.z_index = 20
				s_hdr.add_theme_font_size_override("font_size", 14)
				s_hdr.add_theme_color_override("font_color", Color(0.32, 0.18, 0.08))
				jl_node.add_child(s_hdr)
				var strip := HBoxContainer.new()
				strip.position = Vector2(12, 52)
				strip.z_index = 20
				strip.add_theme_constant_override("separation", 4)
				for sc_id in scroll_ids:
					var sm2: Dictionary = GameData.get_item(sc_id)
					var sq2: int = int(sm2.get("quality", 2))
					var cnt2: int = SaveManager.get_item_qty(sc_id)
					var is_sel_s: bool = (sc_id == _sel_refine_scroll)
					var chip := GameData.make_sprite_btn(
						"gold" if is_sel_s else ("white" if cnt2 >= 10 else "grey"),
						"%s:%d" % [GameData.get_rank_label(sq2), cnt2],
						func():
							_sel_refine_scroll = sc_id
							_pending_refine.clear()
							open_forge(2),
						Vector2(57, 34), 10
					)
					strip.add_child(chip)
				jl_node.add_child(strip)
				var sel_info := Label.new()
				sel_info.text = "Selected: %s  (Owned: %d / 10)\nSilver Cost: %d" % [str(s_meta.get("alt", "Scroll")), s_have, s_cost]
				sel_info.position = Vector2(18, 98)
				sel_info.z_index = 20
				sel_info.add_theme_font_size_override("font_size", 13)
				sel_info.add_theme_color_override("font_color", Color(0.28, 0.16, 0.08))
				jl_node.add_child(sel_info)
				if has_pend:
					var keep_b := GameData.make_sprite_btn("gold", "Keep New", func():
						v.toast(SaveManager.apply_refine_acc_skill(sel, _pending_refine))
						_pending_refine.clear()
						v.refresh_hud(); open_forge(2)
					, Vector2(142, 40), 14)
					keep_b.position = Vector2(18, 148)
					keep_b.z_index = 25
					jl_node.add_child(keep_b)
					var cancel_b := GameData.make_sprite_btn("grey", "Cancel", func():
						_pending_refine.clear()
						v.toast("Kept previous refine.")
						open_forge(2)
					, Vector2(124, 40), 14)
					cancel_b.position = Vector2(174, 148)
					cancel_b.z_index = 25
					jl_node.add_child(cancel_b)
	elif tab == 3:
		# Disassemble tab — authentic embedded `DecomposeUnit.json`!
		var dco: Dictionary = sub_o.get("decomposeCCB", {})
		var ret_sil := 2000 + sq * 3000 + slv * 500
		var stone_id := 6026 if sq >= 7 else 6011
		var stone_qty := maxi(1, sq - 2)
		if not dco.is_empty():
			CCBLoader.set_text(dco.get("kfjwTF"), "Return Materials:")
			if dco.has("kfjwTF") and dco["kfjwTF"] is Label:
				dco["kfjwTF"].add_theme_color_override("font_color", Color(0.24, 0.14, 0.06))
			if dco.has("itemBg0"):
				var bg0: Control = dco["itemBg0"]
				var si0 := TextureRect.new(); si0.texture = GameData.ui("iicon", "silver")
				si0.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; si0.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				si0.position = Vector2(10, 10); si0.size = bg0.size - Vector2(20, 20); si0.mouse_filter = Control.MOUSE_FILTER_IGNORE
				bg0.add_child(si0)
				var sl0 := GameData.make_outline_label("+%d" % ret_sil, 12, Color.WHITE, 3)
				sl0.position = Vector2(-12, bg0.size.y - 16); sl0.size = Vector2(bg0.size.x + 24, 20)
				sl0.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; bg0.add_child(sl0)
			if dco.has("itemBg1"):
				var bg1: Control = dco["itemBg1"]
				var st_meta := GameData.get_item(stone_id)
				var fi1: Control = v.make_framed_icon(GameData.get_item_tex(str(st_meta.get("icon", ""))), int(st_meta.get("quality", 4)), bg1.size.x * 0.9)
				fi1.position = (bg1.size - fi1.size) * 0.5; fi1.mouse_filter = Control.MOUSE_FILTER_IGNORE
				bg1.add_child(fi1)
				var sl1 := GameData.make_outline_label("x%d" % stone_qty, 12, Color.WHITE, 3)
				sl1.position = Vector2(-8, bg1.size.y - 16); sl1.size = Vector2(bg1.size.x + 16, 20)
				sl1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; bg1.add_child(sl1)
			if dco.has("itemBg2"): dco["itemBg2"].visible = false
			if dco.has("fenjieBtn"):
				CCBLoader.bind_click(dco["fenjieBtn"], func(): v.toast(SaveManager.disassemble_acc(sel)); v.refresh_hud(); open_forge(3))
	elif tab == 5:
		# Reforge tab — authentic embedded `ReforgeUnit.json`!
		var rfo: Dictionary = sub_o.get("reforgeCCB", {})
		if not rfo.is_empty():
			CCBLoader.set_text(rfo.get("reforgelab"), "Put 3 Same-Grade Equipments (%d/3)" % _reforge_picks.size())
			if rfo.has("reforgelab") and rfo["reforgelab"] is Label:
				rfo["reforgelab"].position = Vector2(16, -562); rfo["reforgelab"].size = Vector2(400, 26)
				rfo["reforgelab"].autowrap_mode = TextServer.AUTOWRAP_OFF
				rfo["reforgelab"].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				rfo["reforgelab"].add_theme_font_size_override("font_size", 15)
				rfo["reforgelab"].add_theme_color_override("font_color", Color(0.28, 0.16, 0.08))
			for did_i in range(3):
				var dn: Node = rfo.get("reforgeDesc%d" % did_i)
				if dn is Label:
					var dl: Label = dn
					dl.position = Vector2(0, [-386.0, -340.0, -304.0][did_i])
					dl.size = Vector2(430, 34)
					dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
					dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
					dl.add_theme_font_size_override("font_size", 12)
			for si in range(3):
				var icon_n: Control = rfo.get("reforgeEquipIcon%d" % si)
				var name_n: Control = rfo.get("reforgeName%d" % si)
				if si < _reforge_picks.size():
					var pm := GameData.get_item(int(_reforge_picks[si].get("id", 0)))
					if icon_n:
						var fi: Control = v.make_framed_icon(GameData.get_item_tex(str(pm.get("icon", ""))), int(pm.get("quality", 1)), 64.0)
						fi.position = Vector2(3, 3); fi.mouse_filter = Control.MOUSE_FILTER_IGNORE
						icon_n.add_child(fi)
					CCBLoader.set_text(name_n, str(pm.get("alt", "Gear")))
				else:
					CCBLoader.set_text(name_n, "Empty")
			CCBLoader.set_text(rfo.get("reforgeResultrate0"), "100%")
			CCBLoader.set_text(rfo.get("reforgeResultrate1"), "")
			CCBLoader.set_text(rfo.get("reforgeResultrate2"), "")
			if rfo.has("reforgeCostGoldIcon"): rfo["reforgeCostGoldIcon"].visible = false
			CCBLoader.set_text(rfo.get("reforgeCostSilver"), "10000")
			if rfo.has("reforgeBtn"):
				CCBLoader.bind_click(rfo["reforgeBtn"], func():
					v.toast(SaveManager.reforge_three_accs(_reforge_picks)); _reforge_picks.clear(); v.refresh_hud(); open_forge(5)
				)

# === LABORATORY (True 1:1 CCBI ShiYanShiScene.json — img 7 Orochimaru Green Vats!) ===
func open_lab(tab: int = -1) -> void:
	v.pages.enter(Pages.MAIN, "8", func(): open_lab(tab))
	if tab >= 0: _lab_tab = tab
	var entries: Array = v.get_sorted_heroes()
	if (_fusion_target.is_empty() or not SaveManager.get_heros().has(_fusion_target)) and not entries.is_empty():
		_fusion_target = entries[0]["key"]
	var res: Dictionary = v.open_ccbi_scene("scene/ShiYanShiScene", Vector2(1280, 640), Vector2.ZERO)
	var root: Control = res["root"]
	var o: Dictionary = res["outlets"]
	if o.has("closeBtn"): CCBLoader.bind_click(o["closeBtn"], v.close_all_overlays)
	if o.has("helpBtn"): CCBLoader.bind_click(o["helpBtn"], func(): v.pages.help_top())

	# Bottom 3 authentic CCB tabs (NOTE: menu0/1/2 are BLUE inactive overlays over GOLD active tabs!)
	var m_btns := ["menu0", "menu1", "menu2"]
	for i in range(3):
		var mn: Control = o.get(m_btns[i])
		if mn:
			mn.visible = (i != _lab_tab)
			var ti := i
			var clk := Button.new(); clk.flat = true; clk.focus_mode = Control.FOCUS_NONE
			clk.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			clk.global_position = mn.global_position
			clk.size = mn.size if (mn.size.x > 10 and mn.size.y > 10) else Vector2(180, 56)
			clk.pressed.connect(func(): GameData.play_sfx("click"); _fusion_fodders.clear(); open_lab(ti))
			root.add_child(clk)

	# Hide only unused Chinese text/effects — keep tunshi0/1, xuanzhe0/1, btn0/1/2, roleHead1..9 VISIBLE!
	for hid in ["dian0", "dian1", "jiantouMov", "txtTF", "txtTF1", "numTF", "numTF1", "image_renshuzhuanyi", "mov"]:
		if o.has(hid): o[hid].visible = false

	# Keep authentic `tunshi0` ("Source") and `tunshi1` ("Target") visible
	if o.has("tunshi0"): o["tunshi0"].visible = true
	if o.has("tunshi1"): o["tunshi1"].visible = true

	# Bind authentic `xuanzhe0` / `xuanzhe1` ("Choose Ninja") sprites
	if o.has("xuanzhe0"):
		o["xuanzhe0"].visible = true
		CCBLoader.bind_click(o["xuanzhe0"], func(): _pick_lab_hero(false))
	if o.has("xuanzhe1"):
		o["xuanzhe1"].visible = true
		CCBLoader.bind_click(o["xuanzhe1"], func(): _pick_lab_hero(true))

	# Show selected fodder portraits on authentic CCB `roleHead1..9` slots (with sibling green `+` sprites!)
	var heros := SaveManager.get_heros()
	for si in range(9):
		var slot_n: Control = o.get("roleHead%d" % (si + 1))
		if not slot_n: continue
		slot_n.visible = true
		if si < _fusion_fodders.size() and heros.has(_fusion_fodders[si]):
			var fh: Dictionary = heros[_fusion_fodders[si]]
			var fi: Control = v.make_framed_icon(GameData.get_head_tex(GameData.get_hero_display_xml(fh)), int(GameData.get_role(int(fh.get("id", 17))).get("quality", 1)), 62.0)
			fi.position = (slot_n.size - fi.size) * 0.5; fi.mouse_filter = Control.MOUSE_FILTER_IGNORE
			slot_n.add_child(fi)
			var fk := str(_fusion_fodders[si])
			CCBLoader.bind_click(slot_n, func(): _fusion_fodders.erase(fk); open_lab(_lab_tab))
		else:
			CCBLoader.bind_click(slot_n, func(): _pick_lab_hero(false))

	# Show first fodder chibi inside left vat if selected
	if not _fusion_fodders.is_empty() and heros.has(_fusion_fodders[0]):
		var l_hld := Node2D.new(); l_hld.position = Vector2(322, 430)
		var l_arm := ChibiArmature.new(); l_arm.setup(GameData.get_hero_display_xml(heros[_fusion_fodders[0]]), 1, 0.92, "daiji")
		l_hld.add_child(l_arm); root.add_child(l_hld)

	# Right Vat: Target Hero + live ChibiArmature + 5 Stars + PT bar (`0/4000`)!
	var th: Dictionary = heros.get(_fusion_target, {})
	if not th.is_empty():
		var r_hld := Node2D.new(); r_hld.position = Vector2(832, 430)
		var r_arm := ChibiArmature.new(); r_arm.setup(GameData.get_hero_display_xml(th), -1, 0.96, "daiji")
		r_hld.add_child(r_arm); root.add_child(r_hld)
		var slv := clampi(int(th.get("slv", 0)), 0, 5)
		var q := int(GameData.get_role(int(th.get("id", 17))).get("quality", 1))
		for si in range(5):
			var xn: Node = o.get("xx%d" % si)
			if xn is TextureRect:
				xn.texture = GameData.ui("iicon", "quality_xx_%d" % (q if si < slv else 0))
		CCBLoader.set_text(o.get("loadingBarTF"), "%d / 4000" % int(th.get("pt", 0)))
		CCBLoader.set_text(o.get("upTxtTF0"), "Reach the extreme level after 4 stars")
		CCBLoader.set_text(o.get("upTxtTF1"), "")
		CCBLoader.set_text(o.get("upTxtTF2"), "")

	# Authentic center orange action button sprites (`btn0` Combine, `btn1` Soul Fusion, `btn2` Skill Transfer)
	var act_names := ["btn0", "btn1", "btn2"]
	for ai in range(3):
		var an: Control = o.get(act_names[ai])
		if not an: continue
		an.visible = (ai == _lab_tab)
		if ai == _lab_tab:
			var act_idx := ai
			CCBLoader.bind_click(an, func():
				var msg := ""
				if act_idx == 0:
					msg = SaveManager.combine_heroes(_fusion_target, _fusion_fodders)
				elif act_idx == 1:
					msg = SaveManager.multi_soul_fusion(_fusion_target, _fusion_fodders)
				else:
					var fk := str(_fusion_fodders[0]) if not _fusion_fodders.is_empty() else ""
					msg = SaveManager.transfer_skill(fk, _fusion_target)
				_fusion_fodders.clear(); v.refresh_hud(); v.toast(msg); open_lab(_lab_tab)
			)

func _pick_lab_hero(is_target: bool) -> void:
	var box: Control = v.open_popup_box(Vector2(920, 480))
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 8); box.add_child(vb)
	vb.add_child(GameData.make_outline_label("Select %s Ninja" % ("Target" if is_target else "Source Fodder (multi)"), 20, Color(1.0, 0.90, 0.52), 3))
	var scr := ScrollContainer.new(); scr.size_flags_vertical = Control.SIZE_EXPAND_FILL; vb.add_child(scr)
	var grid := GridContainer.new(); grid.columns = 5; grid.add_theme_constant_override("h_separation", 8); grid.add_theme_constant_override("v_separation", 8); scr.add_child(grid)
	var entries: Array = v.get_sorted_heroes()
	for i in range(mini(45, entries.size())):
		var e: Dictionary = entries[i]
		var k: String = e["key"]
		var badge := "TARGET" if k == _fusion_target else ("SELECTED" if _fusion_fodders.has(k) else "")
		var card: PanelContainer = v.make_hero_card(k, e["hero"], badge)
		card.get_child(0).add_child(GameData.make_sprite_btn("orange" if _fusion_fodders.has(k) else "gold", "Pick" if is_target else ("Drop" if _fusion_fodders.has(k) else "+Add"), func():
			if is_target:
				_fusion_target = k; _fusion_fodders.erase(k); v.clear_popup(); open_lab(_lab_tab)
			else:
				if k == _fusion_target: return
				if _fusion_fodders.has(k): _fusion_fodders.erase(k)
				elif _fusion_fodders.size() < 9: _fusion_fodders.append(k)
				v.clear_popup(); open_lab(_lab_tab)
		, Vector2(96, 26), 11))
		grid.add_child(card)

# === FULL-SCREEN NINJA HUT (True 1:1 NinJaRoomScene.json!) & SPECIAL CLAW (NinJaCraneScene.json!) ===
func _play_claw_grab_anim(is_special: bool, rid: int) -> void:
	var old_ov: Node = v.full_root.get_node_or_null("ClawGrabOverlay")
	if old_ov: old_ov.queue_free()

	var overlay := Control.new()
	overlay.name = "ClawGrabOverlay"
	overlay.position = Vector2.ZERO; overlay.size = Vector2(1280, 640)
	overlay.z_index = 40
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	v.full_root.add_child(overlay)

	var sel_ccb := CCBLoader.instantiate("scene/NinJaCraneSelect" if is_special else "scene/NinJaRoomSelect", Vector2(1280, 640))
	var sr: Control = sel_ccb["root"]
	var so: Dictionary = sel_ccb["outlets"]
	overlay.add_child(sr)
	if so.has("shibai"): so["shibai"].visible = false

	var r := GameData.get_role(rid)
	var claw_n: Control = so.get("container")
	var arm := ChibiArmature.new()
	arm.setup(str(r.get("xmlfile", "mingren")), 1, 1.15, "daiji")
	var done_flag := {"done": false}

	var finish_reveal := func():
		if bool(done_flag["done"]): return
		done_flag["done"] = true
		if is_instance_valid(overlay): overlay.queue_free()
		v.open_gain_ninja_popup(rid, func(): open_claw([], is_special))

	# Skip button / tap anywhere
	var skip_b := Button.new()
	skip_b.position = Vector2.ZERO; skip_b.size = Vector2(1280, 640)
	skip_b.flat = true; skip_b.focus_mode = Control.FOCUS_NONE
	skip_b.pressed.connect(finish_reveal)
	overlay.add_child(skip_b)
	var skip_lbl := GameData.make_outline_label("Tap to skip...", 16, Color(1.0, 0.94, 0.72), 3)
	skip_lbl.position = Vector2(540, 594); skip_lbl.size = Vector2(200, 28)
	skip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	skip_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(skip_lbl)

	if claw_n != null:
		var orig_y := claw_n.position.y
		claw_n.position.y = orig_y - 240.0
		var arm_hld := Node2D.new()
		arm_hld.position = Vector2(claw_n.size.x * 0.5, claw_n.size.y * 0.92)
		arm_hld.visible = false
		arm_hld.add_child(arm)
		claw_n.add_child(arm_hld)

		var tw := overlay.create_tween()
		tw.tween_property(claw_n, "position:y", orig_y, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func(): arm_hld.visible = true)
		tw.tween_property(claw_n, "rotation_degrees", 4.0, 0.08)
		tw.tween_property(claw_n, "rotation_degrees", -4.0, 0.08)
		tw.tween_property(claw_n, "rotation_degrees", 0.0, 0.09)
		tw.tween_property(claw_n, "position:y", orig_y - 240.0, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(finish_reveal)
	else:
		var tw2 := overlay.create_tween()
		tw2.tween_interval(0.55)
		tw2.tween_callback(finish_reveal)

func _claw_roll_basic(is_special: bool) -> void:
	var res := SaveManager.roll_special_claw(1, "basic")
	if res.is_empty(): v.toast("Need 30,000 Silver!")
	else:
		v.refresh_hud()
		_play_claw_grab_anim(is_special, int(res[0]))

func _claw_roll_adv(is_special: bool) -> void:
	var res := SaveManager.roll_special_claw(1, "adv")
	if res.is_empty(): v.toast("Need 298 Gold!")
	else:
		v.refresh_hud()
		_play_claw_grab_anim(is_special, int(res[0]))

func _claw_roll_10(is_special: bool) -> void:
	var res := SaveManager.roll_special_claw(10)
	if res.is_empty(): v.toast("Need 2980 Gold!")
	else: v.refresh_hud(); open_claw(res, is_special)

func _claw_roll_50(is_special: bool) -> void:
	var res := SaveManager.roll_special_claw(50)
	if res.is_empty(): v.toast("Need 14900 Gold!")
	else: v.refresh_hud(); open_claw(res, is_special)

func _make_claw_card(title: String, title_col: Color, sub_glyph: String, sub_h: float, btn_glyph: String, btn_y: float, footer_text: String, footer_col: Color, on_press: Callable) -> Control:
	var card := Control.new()
	card.size = Vector2(280, 160)
	var bg := NinePatchRect.new()
	bg.texture = GameData.ui("iRGB32", "RGB_FF_04")
	bg.patch_margin_left = 14; bg.patch_margin_right = 14
	bg.patch_margin_top = 14; bg.patch_margin_bottom = 14
	bg.position = Vector2.ZERO; bg.size = Vector2(280, 160)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(bg)

	var tl := Label.new()
	tl.text = title
	tl.position = Vector2(0, 8); tl.size = Vector2(280, 32)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tl.add_theme_font_size_override("font_size", 24)
	tl.add_theme_color_override("font_color", title_col)
	card.add_child(tl)

	var sub := TextureRect.new()
	sub.texture = GameData.ui("irenzhewu", sub_glyph)
	sub.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sub.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sub.position = Vector2(18, 42); sub.size = Vector2(244, sub_h)
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(sub)

	var b: Button = GameData.make_sprite_btn("gold", "", on_press, Vector2(179, 38), 14)
	b.position = Vector2((280.0 - 179.0) * 0.5, btn_y)
	var bt := GameData.ui("irenzhewu", btn_glyph)
	if bt:
		var glyph := TextureRect.new()
		glyph.texture = bt
		glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		glyph.position = Vector2(8, 5); glyph.size = Vector2(163, 28)
		glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(glyph)
	card.add_child(b)

	if not footer_text.is_empty():
		var ft := Label.new()
		ft.text = footer_text
		ft.position = Vector2(4, 126); ft.size = Vector2(272, 26)
		ft.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ft.add_theme_font_size_override("font_size", 14)
		ft.add_theme_color_override("font_color", footer_col)
		card.add_child(ft)
	return card

func _make_special_50x_card(on_press: Callable) -> Control:
	var card := Control.new()
	card.size = Vector2(280, 160)
	var bg := NinePatchRect.new()
	bg.texture = GameData.ui("iRGB32", "RGB_FF_04")
	bg.patch_margin_left = 14; bg.patch_margin_right = 14
	bg.patch_margin_top = 14; bg.patch_margin_bottom = 14
	bg.position = Vector2.ZERO; bg.size = Vector2(280, 160)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(bg)

	var tl := Label.new()
	tl.text = "Special 50x"
	tl.position = Vector2(0, 8); tl.size = Vector2(280, 32)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tl.add_theme_font_size_override("font_size", 24)
	tl.add_theme_color_override("font_color", Color(226.0 / 255.0, 68.0 / 255.0, 16.0 / 255.0))
	card.add_child(tl)

	var s1 := Label.new()
	s1.text = "Get 50 A-UR Ninja"
	s1.position = Vector2(0, 44); s1.size = Vector2(280, 22)
	s1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s1.add_theme_font_size_override("font_size", 15)
	s1.add_theme_color_override("font_color", Color(55.0 / 255.0, 45.0 / 255.0, 38.0 / 255.0))
	card.add_child(s1)

	var s2 := Label.new()
	s2.text = "Guaranteed 5 UR Ninja"
	s2.position = Vector2(0, 66); s2.size = Vector2(280, 22)
	s2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s2.add_theme_font_size_override("font_size", 14)
	s2.add_theme_color_override("font_color", Color(200.0 / 255.0, 62.0 / 255.0, 16.0 / 255.0))
	card.add_child(s2)

	var b: Button = GameData.make_sprite_btn("gold", "", on_press, Vector2(186, 40), 14)
	b.position = Vector2((280.0 - 186.0) * 0.5, 102)
	var coin := TextureRect.new()
	coin.texture = GameData.ui("iicon", "gold")
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin.position = Vector2(12, 7); coin.size = Vector2(26, 26)
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(coin)
	var txt := GameData.make_outline_label("14900 capture", 16, Color.WHITE, 3, Color(122.0 / 255.0, 58.0 / 255.0, 4.0 / 255.0))
	txt.position = Vector2(36, 0); txt.size = Vector2(146, 40)
	txt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	txt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(txt)
	card.add_child(b)
	return card

func _build_guarantee_widget(root: Control, cx: float, top_y: float, is_special: bool) -> void:
	var g_cnt := int(SaveManager.state.get("craneGuarantee", 0))
	var wrap := Control.new()
	wrap.position = Vector2.ZERO; wrap.size = Vector2(1280, 640)
	wrap.z_index = 6
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(wrap)

	var gl := GameData.make_outline_label("Guarantee Ninja UR", 20, Color.WHITE, 3, Color.BLACK)
	gl.position = Vector2(cx - 180.0, top_y); gl.size = Vector2(360, 26)
	gl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wrap.add_child(gl)

	var track := NinePatchRect.new()
	track.texture = GameData.ui("iRGB32", "hei01")
	track.patch_margin_left = 4; track.patch_margin_right = 4
	track.patch_margin_top = 3; track.patch_margin_bottom = 3
	track.position = Vector2(cx - 110.0, top_y + 28.0); track.size = Vector2(220, 18)
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(track)

	var ratio := clampf(float(g_cnt) / 50.0, 0.0, 1.0)
	if ratio > 0.0:
		var fill := NinePatchRect.new()
		fill.texture = GameData.ui("iRGB32", "r_kds9")
		fill.patch_margin_left = 3; fill.patch_margin_right = 3
		fill.patch_margin_top = 2; fill.patch_margin_bottom = 2
		fill.position = Vector2(cx - 110.0, top_y + 29.5)
		fill.size = Vector2(maxf(8.0, 220.0 * ratio), 15.0)
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wrap.add_child(fill)

	var cnt_l := GameData.make_outline_label("%d/50" % g_cnt, 19, Color.WHITE, 3, Color.BLACK)
	cnt_l.position = Vector2(cx + 118.0, top_y + 24.0); cnt_l.size = Vector2(100, 26)
	wrap.add_child(cnt_l)

	var claim := GameData.make_tex_btn(GameData.ui("ibutton", "btn_claim"), Vector2(105, 44), func():
		if g_cnt >= 50: _open_ur_picker(is_special)
		else: v.toast("Pull %d more times to guarantee ANY UR!" % (50 - g_cnt))
	)
	if g_cnt < 50: claim.modulate = Color(0.76, 0.72, 0.68)
	claim.position = Vector2(cx - 52.5, top_y + 50.0); claim.size = Vector2(105, 44)
	wrap.add_child(claim)

func _find_first_bg_sprite(node: Node, target_substr: String) -> TextureRect:
	if node is TextureRect and node.texture != null:
		var rp: String = str(node.texture.resource_path)
		if rp.find(target_substr) >= 0:
			return node
	for ch in node.get_children():
		var hit: TextureRect = _find_first_bg_sprite(ch, target_substr)
		if hit != null:
			return hit
	return null

func open_claw(last_results: Array = [], is_special: bool = true) -> void:
	v.pages.enter(Pages.MAIN, "17" if is_special else "1", func(): open_claw([], is_special))
	var root: Control
	var free_b := int(SaveManager.state.get("craneFreeBasic", 0))
	var free_a := int(SaveManager.state.get("craneFreeAdv", 0))
	var start_x := 165.0
	var gap := 20.0
	var card_w := 280.0

	if not is_special:
		# Regular Ninja Hut (scene/NinJaRoomScene — authentic tatami room + claw + 9 chibis!)
		var res_r: Dictionary = v.open_ccbi_scene("scene/NinJaRoomScene", Vector2(1280, 640), Vector2.ZERO)
		root = res_r["root"]
		var bg_spr: TextureRect = _find_first_bg_sprite(root, "rzwbg")
		if bg_spr == null:
			for ch in root.get_children():
				if ch is TextureRect and ch.texture != null and ch.get_index() == 1:
					bg_spr = ch
					break
		if bg_spr != null:
			bg_spr.texture = GameData.load_tex("res://assets/bg/gamebg/rzwbg.png")
			bg_spr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			bg_spr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			bg_spr.position = Vector2.ZERO; bg_spr.size = Vector2(1280, 640)
			bg_spr.z_index = 0
		# Place 9 cute ninjas standing on tatami floor (behind top cards, in front of tatami)
		var demo_xmls := ["mingren", "xiaoli", "chutian", "kakaxi", "tiantian", "bai", "daitu", "zuozhu", "you"]
		var demo_pos := [
			Vector2(485, 420), Vector2(545, 488), Vector2(615, 452),
			Vector2(678, 526), Vector2(738, 466), Vector2(792, 412),
			Vector2(842, 498), Vector2(910, 470), Vector2(552, 396),
		]
		for di in range(demo_xmls.size()):
			var arm := ChibiArmature.new()
			arm.position = demo_pos[di]
			arm.z_index = 3
			arm.setup(demo_xmls[di], 1 if di % 2 == 0 else -1, 0.88, "daiji")
			root.add_child(arm)

		# Ensure claw arm stays in front of tatami floor and behind cards
		for ch in root.get_children():
			if ch is TextureRect and ch != bg_spr and ch.texture != null:
				ch.z_index = 2

		# Top 3 NinJaRoomCrawl cards (Basic, Advanced, Special 10x) — NO Special 50x here!
		var f_b := ("Today free tries: %d/5" % free_b) if free_b > 0 else "Free to capture 00:05:00 later"
		var f_a := ("Today free tries: %d/1" % free_a) if free_a > 0 else "Free to capture 22:00:00 later"
		var c0 := _make_claw_card("Basic capture", Color(29.0 / 255.0, 146.0 / 255.0, 190.0 / 255.0), "r_zi_0", 20.0, "b_mianfei_zhuaqu" if free_b > 0 else "r_btn_0", 78.0, f_b, Color(234.0 / 255.0, 104.0 / 255.0, 19.0 / 255.0) if free_b > 0 else Color(0.18, 0.14, 0.10), func(): _claw_roll_basic(false))
		c0.position = Vector2(start_x, 0); c0.z_index = 6; root.add_child(c0)
		var c1 := _make_claw_card("Advanced capture", Color(136.0 / 255.0, 59.0 / 255.0, 217.0 / 255.0), "r_zi_1", 20.0, "b_mianfei_zhuaqu" if free_a > 0 else "r_btn_1", 78.0, f_a, Color(234.0 / 255.0, 104.0 / 255.0, 19.0 / 255.0) if free_a > 0 else Color(0.18, 0.14, 0.10), func(): _claw_roll_adv(false))
		c1.position = Vector2(start_x + (card_w + gap), 0); c1.z_index = 6; root.add_child(c1)
		var c2 := _make_claw_card("Special capture", Color(234.0 / 255.0, 104.0 / 255.0, 19.0 / 255.0), "r_zi_2", 42.0, "r_btn_2", 104.0, "", Color.BLACK, func(): _claw_roll_10(false))
		c2.position = Vector2(start_x + 2.0 * (card_w + gap), 0); c2.z_index = 6; root.add_child(c2)

		_build_guarantee_widget(root, start_x + card_w + gap + card_w * 0.5, 166.0, false)
	else:
		# Special Crane (scene/NinJaCraneScene — authentic v2.6.4 full-moon Prime Isshiki rzwbg_new.png!)
		var res_s: Dictionary = v.open_ccbi_scene("scene/NinJaCraneScene", Vector2(1280, 640), Vector2.ZERO)
		root = res_s["root"]
		var so: Dictionary = res_s["outlets"]
		var sbg: TextureRect = so.get("bg") if so.get("bg") is TextureRect else _find_first_bg_sprite(root, "rzwbg_new")
		if sbg != null:
			sbg.texture = GameData.load_tex("res://assets/bg/gamebg/rzwbg_new.png")
			sbg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			sbg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			sbg.position = Vector2(-60, 0); sbg.size = Vector2(1400, 640)
			sbg.z_index = 0

		# Top 3 Special Crane cards (Advanced, Special 10x, Special 50x)
		var sc0 := _make_claw_card("Advanced capture", Color(136.0 / 255.0, 59.0 / 255.0, 217.0 / 255.0), "r_zi_1", 20.0, "r_btn_1", 92.0, "", Color.BLACK, func(): _claw_roll_adv(true))
		sc0.position = Vector2(start_x, 0); sc0.z_index = 6; root.add_child(sc0)
		var sc1 := _make_claw_card("Special capture", Color(234.0 / 255.0, 104.0 / 255.0, 19.0 / 255.0), "r_zi_2", 42.0, "r_btn_2", 104.0, "", Color.BLACK, func(): _claw_roll_10(true))
		sc1.position = Vector2(start_x + (card_w + gap), 0); sc1.z_index = 6; root.add_child(sc1)
		var sc2 := _make_special_50x_card(func(): _claw_roll_50(true))
		sc2.position = Vector2(start_x + 2.0 * (card_w + gap), 0); sc2.z_index = 6; root.add_child(sc2)

		# Guarantee bar + Claim kept cleanly ABOVE the Prime Isshiki banner frame!
		_build_guarantee_widget(root, start_x + card_w + gap + card_w * 0.5, 162.0, true)

	# Right-top stacked X, ?, Codex buttons
	v.add_scene_close_btn(root, Vector2(1212, 8), false)
	var hb := GameData.make_tex_btn(GameData.ui("ibutton", "helpBtn"), Vector2(52, 50), func(): v.pages.help_top())
	hb.position = Vector2(1212, 74); hb.size = Vector2(52, 50); hb.z_index = 10; root.add_child(hb)
	var cb := GameData.make_tex_btn(GameData.ui("ibutton", "h_jian"), Vector2(52, 50), func(): v.open_codex())
	cb.position = Vector2(1212, 138); cb.size = Vector2(52, 50); cb.z_index = 10; root.add_child(cb)

	if not last_results.is_empty():
		_show_claw_results_popup(last_results, is_special)

func _show_claw_results_popup(results: Array, is_special: bool = true) -> void:
	var box: Control = v.open_popup_box(Vector2(1040, 540))
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 8); box.add_child(vb)

	var hdr := NinePatchRect.new()
	hdr.texture = GameData.ui("iRGB32", "RGB_FF_08")
	hdr.patch_margin_left = 10; hdr.patch_margin_right = 10; hdr.patch_margin_top = 8; hdr.patch_margin_bottom = 8
	hdr.self_modulate = Color(0.86, 0.44, 0.14)
	hdr.custom_minimum_size = Vector2(0, 38)
	var ht := GameData.make_outline_label("Capture Results (%d Ninjas)" % results.size(), 20, Color.WHITE, 3, Color(0.34, 0.14, 0.03))
	ht.set_anchors_preset(Control.PRESET_FULL_RECT)
	ht.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; ht.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hdr.add_child(ht)
	vb.add_child(hdr)

	var counts := {}
	for rid in results: counts[int(rid)] = int(counts.get(int(rid), 0)) + 1
	var keys := counts.keys()
	keys.sort_custom(func(a, b): return int(GameData.get_role(a).get("quality", 1)) > int(GameData.get_role(b).get("quality", 1)))

	var scr := ScrollContainer.new(); scr.size_flags_vertical = Control.SIZE_EXPAND_FILL; vb.add_child(scr)
	var grid := GridContainer.new(); grid.columns = 6; grid.add_theme_constant_override("h_separation", 8); grid.add_theme_constant_override("v_separation", 8); scr.add_child(grid)
	for rid in keys:
		var qty := int(counts[rid])
		var card: PanelContainer = v.make_hero_card("", {"id": rid, "lv": 1, "qlv": 0}, "")
		if qty > 1:
			var qtag := GameData.make_outline_label("x%d" % qty, 16, Color(1.0, 0.92, 0.36), 3, Color.BLACK)
			qtag.position = Vector2(108, 152); qtag.size = Vector2(44, 24)
			qtag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			card.add_child(qtag)
		grid.add_child(card)

	var btn_row := HBoxContainer.new(); btn_row.alignment = BoxContainer.ALIGNMENT_CENTER; btn_row.add_theme_constant_override("separation", 18)
	if is_special and results.size() > 10:
		btn_row.add_child(GameData.make_sprite_btn("gold", "Capture 50x (14900)", func(): v.clear_popup(); _claw_roll_50(true), Vector2(220, 42), 15))
	btn_row.add_child(GameData.make_sprite_btn("orange", "OK", func(): v.clear_popup(), Vector2(140, 42), 17))
	vb.add_child(btn_row)

func _open_ur_picker(is_special: bool = true, sort_mode: String = "az") -> void:
	var box: Control = v.open_popup_box(Vector2(1040, 540))
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 8); box.add_child(vb)

	var hdr := NinePatchRect.new()
	hdr.texture = GameData.ui("iRGB32", "RGB_FF_08")
	hdr.patch_margin_left = 10; hdr.patch_margin_right = 10; hdr.patch_margin_top = 8; hdr.patch_margin_bottom = 8
	hdr.self_modulate = Color(0.74, 0.38, 0.10)
	hdr.custom_minimum_size = Vector2(0, 38)
	var ht := GameData.make_outline_label("Claim Guaranteed UR Ninja", 20, Color.WHITE, 3, Color(0.34, 0.14, 0.03))
	ht.set_anchors_preset(Control.PRESET_FULL_RECT)
	ht.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; ht.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hdr.add_child(ht)
	vb.add_child(hdr)

	var owned_ids := {}
	for h in SaveManager.get_heros().values():
		if h is Dictionary: owned_ids[int(h.get("id", 0))] = true

	var srow := HBoxContainer.new(); srow.alignment = BoxContainer.ALIGNMENT_END; srow.add_theme_constant_override("separation", 10)
	var g_cnt := int(SaveManager.state.get("craneGuarantee", 0))
	var glbl := Label.new(); glbl.text = "Guarantee Points: %d/50" % g_cnt
	glbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	glbl.add_theme_font_size_override("font_size", 15); glbl.add_theme_color_override("font_color", Color(0.34, 0.20, 0.08))
	srow.add_child(glbl)
	srow.add_child(GameData.make_sprite_btn("orange" if sort_mode == "az" else "gray", "Name A-Z", func(): _open_ur_picker(is_special, "az"), Vector2(116, 30), 13))
	srow.add_child(GameData.make_sprite_btn("orange" if sort_mode == "unowned" else "gray", "Not Owned", func(): _open_ur_picker(is_special, "unowned"), Vector2(124, 30), 13))
	vb.add_child(srow)

	var ur_list := GameData.get_roles_by_min_quality(8).duplicate()
	ur_list.sort_custom(func(a, b):
		if sort_mode == "unowned":
			var ao := owned_ids.has(int(a["id"]))
			var bo := owned_ids.has(int(b["id"]))
			if ao != bo: return not ao
		return str(a.get("alt", "")).naturalnocasecmp_to(str(b.get("alt", ""))) < 0
	)

	var scr := ScrollContainer.new(); scr.size_flags_vertical = Control.SIZE_EXPAND_FILL; vb.add_child(scr)
	var grid := GridContainer.new(); grid.columns = 6; grid.add_theme_constant_override("h_separation", 8); grid.add_theme_constant_override("v_separation", 8); scr.add_child(grid)
	for r in ur_list:
		var rid := int(r["id"])
		var is_owned := owned_ids.has(rid)
		var card: PanelContainer = v.make_hero_card("", {"id": rid, "lv": 1, "qlv": 0}, "Owned" if is_owned else "NEW")
		var cb := GameData.make_tex_btn(GameData.ui("ibutton", "btn_claim"), Vector2(92, 28), func():
			if SaveManager.claim_guaranteed_ur(rid):
				v.clear_popup(); v.toast("Claimed %s!" % str(r.get("alt", "UR"))); open_claw([], is_special)
			else:
				v.toast("Need 50/50 Guarantee points first!")
		)
		if g_cnt < 50: cb.modulate = Color(0.75, 0.70, 0.65)
		cb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		card.get_child(0).add_child(cb)
		grid.add_child(card)

	var bot := HBoxContainer.new(); bot.alignment = BoxContainer.ALIGNMENT_CENTER
	bot.add_child(GameData.make_sprite_btn("gray", "Cancel", func(): v.clear_popup(), Vector2(130, 38), 15))
	vb.add_child(bot)

# === DAILY EVENTS / SIGN-IN / LEVEL PACKAGES TO MAIL ===
func open_events() -> void:
	v.pages.enter(Pages.VIEW, "huodong", func(): open_events())
	v.open_tabs_modal(["Daily Sign-In", "Level Packages"], 0, func(_i: int): open_events())
	var bn := TextureRect.new(); bn.texture = GameData.get_bg_tex("bg_daily"); bn.custom_minimum_size = Vector2(1040, 145)
	bn.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; bn.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED; v.body_container.add_child(bn)
	v.body_container.add_child(GameData.make_sprite_btn("gold", "Claim Daily Sign-In (Day %d)" % (int(SaveManager.state["daily"].get("day", 0)) + 1), func():
		v.toast(SaveManager.claim_daily_signin()); v.refresh_hud(); open_events()
	, Vector2(300, 44), 16))
	var grid := GridContainer.new(); grid.columns = 4; grid.add_theme_constant_override("h_separation", 12); grid.add_theme_constant_override("v_separation", 12)
	for lv_req in [10, 20, 30, 40, 50, 60, 70, 80]:
		var lr := int(lv_req)
		grid.add_child(GameData.make_sprite_btn("orange", "Lv.%d Pack -> Mail" % lr, func(): v.toast(SaveManager.claim_level_package(lr)), Vector2(210, 44), 14))
	v.body_container.add_child(grid)
