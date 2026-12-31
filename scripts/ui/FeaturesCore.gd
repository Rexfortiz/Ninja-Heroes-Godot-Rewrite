extends RefCounted
## FeaturesCore — True 1:1 CCBI-Translated ZhuangBeiScene (Ninja/Equip/Train/Merge/Costume),
## RoleListBox, RoleBasicPropScene, CostumeScene, Story Map, and Deploy!

var v: Node
var _sel_hero_key: String = ""
var _sel_costume_id: int = 0
var _adv_type: int = 1
var _adv_ch: int = 1
var _zb_tab: int = 0 # 0=Ninja, 1=Equip, 2=Train, 3=Merge, 4=Costume
var _eq_page: int = 0
var _merge_keys: Array = []
var _pending_train: Array = []
var _sel_combo_idx: int = 0
var _ur_picker_sort: String = "az"

func _init(village: Node) -> void:
	v = village

# === TRUE 1:1 CCBI ZHUANGBEISCENE (Ninja / Equipment / Training / Merging / Costume) ===
func open_ninjas(preferred_key: String = "") -> void:
	_zb_tab = 0
	_open_zhuangbei(preferred_key)

func open_costumes(preferred_key: String = "") -> void:
	_zb_tab = 4
	_open_zhuangbei(preferred_key)

func open_hero_detail(hero_key: String) -> void:
	_zb_tab = 0
	_open_zhuangbei(hero_key)

func _open_zhuangbei(preferred_key: String = "") -> void:
	v.pages.enter(Pages.VIEW, "huoban", func(): _open_zhuangbei(preferred_key))
	var entries: Array = v.get_sorted_heroes()
	if not preferred_key.is_empty():
		_sel_hero_key = preferred_key
	if (_sel_hero_key.is_empty() or not SaveManager.get_heros().has(_sel_hero_key)) and not entries.is_empty():
		_sel_hero_key = entries[0]["key"]

	var res: Dictionary = v.open_ccbi_scene("scene/ZhuangBeiScene")
	var o: Dictionary = res["outlets"]
	var sub_o: Dictionary = res["sub_outlets"]

	# Wire Close Button (`closeBtn` at exact CCBI position!)
	if o.has("closeBtn"):
		CCBLoader.bind_click(o["closeBtn"], v.close_all_overlays)

	# Wire 5 Folder Tabs (`rwBtn/0`, `accBtn/0`, `trainBtn/0`, `mergeBtn/0`, `costumeBtn/0`)
	var tab_pairs := [
		["rwBtn", "rwBtn0", 0],
		["accBtn", "accBtn0", 1],
		["trainBtn", "trainBtn0", 2],
		["mergeBtn", "mergeBtn0", 3],
		["costumeBtn", "costumeBtn0", 4],
	]
	for tp in tab_pairs:
		var act_n: Control = o.get(tp[0])
		var ina_n: Control = o.get(tp[1])
		var tidx: int = int(tp[2])
		var is_act := tidx == _zb_tab
		if act_n: act_n.visible = is_act
		if ina_n:
			ina_n.visible = not is_act
			CCBLoader.bind_click(ina_n, func():
				_zb_tab = tidx
				_pending_train.clear()
				_open_zhuangbei(_sel_hero_key)
			)

	# Toggle panel containers based on tab (ALL 5 tabs stay INSIDE ZhuangBeiScene!)
	var infor_c: Control = o.get("inforContainer")
	var acc_c: Control = o.get("accContainer")
	var merge_c: Control = o.get("mergeContainer")
	var cos_c: Control = o.get("costumeContainer")
	var role_c: Control = o.get("roleContainer")
	if _zb_tab == 1:
		# Equipment tab (img 6): bgContainer origin is (640, 640); inforContainer LEFT, accContainer 4x5 grid RIGHT!
		if role_c: role_c.visible = false
		if infor_c:
			infor_c.visible = true
			infor_c.position.x = -180.0
		if acc_c:
			acc_c.visible = true
			acc_c.position.x = 280.0
		if merge_c: merge_c.visible = false
		if cos_c: cos_c.visible = false
	elif _zb_tab == 3:
		if role_c: role_c.visible = true
		if infor_c: infor_c.visible = false
		if acc_c: acc_c.visible = false
		if merge_c: merge_c.visible = true
		if cos_c: cos_c.visible = false
	elif _zb_tab == 4:
		if role_c: role_c.visible = true
		if infor_c: infor_c.visible = false
		if acc_c: acc_c.visible = false
		if merge_c: merge_c.visible = false
		if cos_c: cos_c.visible = true
	else:
		# Ninja (0) or Training (2): restore exact CCBI offset inforContainer.x = 184!
		if role_c: role_c.visible = true
		if infor_c:
			infor_c.visible = true
			infor_c.position.x = 184.0
		if acc_c: acc_c.visible = false
		if merge_c: merge_c.visible = false
		if cos_c: cos_c.visible = false

	# Populate LEFT scrollable hero list using REAL `scene/RoleListBox.json`!
	if role_c and role_c.visible:
		_populate_role_list(role_c, entries)

	var h: Dictionary = SaveManager.get_heros().get(_sel_hero_key, {})
	if h.is_empty():
		return

	if _zb_tab == 4 and cos_c:
		_populate_costume_panel(cos_c, o, sub_o, h)
	elif _zb_tab == 3 and merge_c:
		_populate_merge_panel(merge_c, o)
	elif _zb_tab == 1 and infor_c and acc_c:
		_populate_ninja_infor(infor_c, o, sub_o, h)
		_populate_equip_grid(acc_c, h)
	elif infor_c:
		_populate_ninja_infor(infor_c, o, sub_o, h)
		if _zb_tab == 2:
			_populate_training_bar(o, sub_o, h)

func _populate_role_list(role_c: Control, entries: Array) -> void:
	# Sort bar cleanly inside top of roleBg (roleBg top is y=-596 in roleContainer local; keep below tab overhang!)
	var sort_bar := HBoxContainer.new()
	sort_bar.position = Vector2(-170, -566)
	sort_bar.size = Vector2(340, 30)
	sort_bar.add_theme_constant_override("separation", 6)
	var slbl := Label.new(); slbl.text = "Sort:"; slbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	slbl.custom_minimum_size = Vector2(40, 26)
	slbl.add_theme_font_size_override("font_size", 13); slbl.add_theme_color_override("font_color", Color(0.32, 0.18, 0.08))
	sort_bar.add_child(slbl)
	sort_bar.add_child(GameData.make_sprite_btn("orange" if v.sort_by == "cp" else "white", "CP %s" % ("▼" if v.sort_by == "cp" and v.sort_desc else "▲"), func():
		if v.sort_by == "cp": v.sort_desc = not v.sort_desc
		else: v.sort_by = "cp"; v.sort_desc = true
		_open_zhuangbei(_sel_hero_key)
	, Vector2(138, 28), 12))
	sort_bar.add_child(GameData.make_sprite_btn("orange" if v.sort_by == "name" else "white", "Name %s" % ("Z-A" if v.sort_by == "name" and v.sort_desc else "A-Z"), func():
		if v.sort_by == "name": v.sort_desc = not v.sort_desc
		else: v.sort_by = "name"; v.sort_desc = false
		_open_zhuangbei(_sel_hero_key)
	, Vector2(138, 28), 12))
	role_c.add_child(sort_bar)

	var scr := ScrollContainer.new()
	scr.position = Vector2(-170, -528)
	scr.size = Vector2(342, 502)
	scr.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	role_c.add_child(scr)

	var lst := VBoxContainer.new()
	lst.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lst.add_theme_constant_override("separation", 6)
	scr.add_child(lst)

	var mars := SaveManager.get_deploy_keys()
	var mars_s := {}
	for mk in mars:
		if mk != null: mars_s[GameData.hkey(mk)] = true

	for i in range(mini(50, entries.size())):
		var e: Dictionary = entries[i]
		var k: String = e["key"]
		var h: Dictionary = e["hero"]
		var r := GameData.get_role(int(h.get("id", 17)))
		var q := int(r.get("quality", 1))
		var is_sel := (k == _sel_hero_key)
		var q_val := GameData.calc_hero_quality(h)

		var row_wrap := Control.new()
		row_wrap.custom_minimum_size = Vector2(314, 80)
		var lb_res := CCBLoader.instantiate("scene/RoleListBox", Vector2(308, 78))
		var lb_root: Control = lb_res["root"]
		lb_root.position = Vector2(2, 1)
		lb_root.size = Vector2(308, 78)
		var lo: Dictionary = lb_res["outlets"]
		if lo.has("over"): lo["over"].visible = is_sel
		if lo.has("out"): lo["out"].visible = not is_sel
		if lo.has("selectedIcon"): lo["selectedIcon"].visible = false

		CCBLoader.set_text(lo.get("nameTF"), "%s +%d" % [str(r.get("alt", "Ninja")), int(h.get("qlv", 0))])
		if lo.has("nameTF") and lo["nameTF"] is Label:
			var nlbl: Label = lo["nameTF"]
			nlbl.add_theme_color_override("font_color", GameData.get_rank_color(q).darkened(0.38))
			nlbl.add_theme_font_size_override("font_size", 14)
			nlbl.size = Vector2(146, 24)
			nlbl.clip_text = true
		CCBLoader.set_text(lo.get("lvTF"), "Lv.%d" % int(h.get("lv", 1)))
		if lo.has("lvTF") and lo["lvTF"] is Label:
			lo["lvTF"].add_theme_color_override("font_color", Color(0.18, 0.12, 0.06))
			lo["lvTF"].add_theme_font_size_override("font_size", 15)
		CCBLoader.set_text(lo.get("qualityTF"), "Q: %.1f" % q_val)
		if lo.has("qualityTF") and lo["qualityTF"] is Label:
			lo["qualityTF"].add_theme_color_override("font_color", Color(0.22, 0.16, 0.10))
			lo["qualityTF"].add_theme_font_size_override("font_size", 14)
		CCBLoader.set_text(lo.get("powerTF"), str(int(e["cp"])))
		if lo.has("powerTF") and lo["powerTF"] is Label:
			lo["powerTF"].add_theme_color_override("font_color", Color(0.20, 0.12, 0.06))
			lo["powerTF"].add_theme_font_size_override("font_size", 15)
			lo["powerTF"].position = Vector2(218, lo["powerTF"].position.y)
			lo["powerTF"].size = Vector2(82, 24)
			lo["powerTF"].horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row_wrap.add_child(lb_root)

		# Hero portrait on left inside RoleListBox (exact 60x60 + quality border!)
		var hd: Control = v.make_framed_icon(GameData.get_head_tex(GameData.get_hero_display_xml(h)), q, 60.0)
		hd.position = Vector2(16, 10)
		hd.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_wrap.add_child(hd)

		# Star pips on left border (matching uploaded_media_0!)
		var slv := clampi(int(h.get("slv", 0)), 0, 4)
		for si in range(slv):
			var st_ic := TextureRect.new()
			st_ic.texture = GameData.ui("iicon", "quality_xx_%d" % q)
			st_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			st_ic.position = Vector2(4, 10 + si * 15); st_ic.size = Vector2(15, 15)
			st_ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row_wrap.add_child(st_ic)

		# "In battle" ribbon badge
		if mars_s.has(k):
			var rib := GameData.make_outline_label("In battle", 11, Color(1.0, 0.96, 0.85), 3, Color(0.65, 0.12, 0.08))
			rib.position = Vector2(12, 54); rib.size = Vector2(68, 18); rib.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			rib.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row_wrap.add_child(rib)

		var clk := Button.new()
		clk.position = Vector2.ZERO; clk.size = Vector2(310, 78); clk.flat = true
		clk.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		clk.pressed.connect(func():
			GameData.play_sfx("click")
			if _zb_tab == 3:
				if _merge_keys.has(k): _merge_keys.erase(k)
				elif _merge_keys.size() < 3: _merge_keys.append(k)
				_open_zhuangbei(k)
			else:
				_pending_train.clear()
				_open_zhuangbei(k)
		)
		row_wrap.add_child(clk)
		lst.add_child(row_wrap)

func _populate_ninja_infor(infor_c: Control, o: Dictionary, sub_o: Dictionary, h: Dictionary) -> void:
	var r := GameData.get_role(int(h.get("id", 17)))
	var q := int(r.get("quality", 1))
	var deploy_bonus: Dictionary = SaveManager.get_deploy_stat_bonuses()
	var st := GameData.calc_hero_stats(h, deploy_bonus)
	var q_val := GameData.calc_hero_quality(h)
	var h_lv: int = maxi(1, int(h.get("lv", 1)))
	var h_rxp: int = maxi(0, int(h.get("rxp", 0)))
	var h_req: int = GameData.get_hero_exp_req(h_lv)
	var v_lv: int = maxi(1, int(SaveManager.get_player().get("lv", 1)))

	# Bind exact header outlets (`powerTF`, `alt`, `lvTF`, `qualityTF`, `zhiziTF`)
	CCBLoader.set_text(o.get("powerTF"), str(int(st["cp"])))
	CCBLoader.set_text(o.get("alt"), "%s +%d" % [str(r.get("alt", "Ninja")), int(h.get("qlv", 0))])
	if o.has("alt") and o["alt"] is Label:
		o["alt"].add_theme_color_override("font_color", GameData.get_rank_color(q).darkened(0.28))
		o["alt"].add_theme_font_size_override("font_size", 19)
		o["alt"].z_index = 5
		o["alt"].position = Vector2(-115, -568)
		o["alt"].size = Vector2(230, 32)
		o["alt"].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	CCBLoader.set_text(o.get("lvTF"), "Lv.%d" % h_lv)
	if o.has("lvTF") and o["lvTF"] is Label:
		o["lvTF"].z_index = 10
	CCBLoader.set_text(o.get("qualityTF"), GameData.get_rank_label(q))
	if o.has("qualityTF") and o["qualityTF"] is Label:
		o["qualityTF"].add_theme_color_override("font_color", GameData.get_rank_color(q).darkened(0.18))
		o["qualityTF"].add_theme_font_size_override("font_size", 28)
		o["qualityTF"].z_index = 5
	CCBLoader.set_text(o.get("zhiziTF"), "%.1f" % q_val)
	if o.has("zhiziTF") and o["zhiziTF"] is Label:
		o["zhiziTF"].z_index = 5

	# Hero EXP bar inside loadingBarBG + compact "+EXP" button
	if o.has("loadingBarBG") and o["loadingBarBG"] is Control:
		var lbg: Control = o["loadingBarBG"]
		lbg.z_index = 10
		var eb := GameData.make_tex_bar(float(maxi(1, h_req)), float(mini(h_rxp, h_req) if h_req > 0 else 1), Vector2(128, 14), "quality_bar_3")
		var eb_r: Control = eb["root"]
		eb_r.position = Vector2(-2, -2)
		lbg.add_child(eb_r)
		var fmt_rxp: String = ("%.1fK" % (float(h_rxp) / 1000.0)) if h_rxp >= 1000 else str(h_rxp)
		var fmt_req: String = ("%.0fK" % (float(h_req) / 1000.0)) if h_req >= 1000 else str(h_req)
		var exp_txt: String = ("%s/%s" % [fmt_rxp, fmt_req]) if h_req > 0 else "MAX"
		if h_lv >= v_lv and h_rxp >= h_req:
			exp_txt = "CAP (V.Lv.%d)" % v_lv
		var elbl := GameData.make_outline_label(exp_txt, 10, Color.WHITE, 2, Color(0.06, 0.04, 0.02))
		elbl.position = Vector2(-2, -3); elbl.size = Vector2(128, 16)
		elbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; elbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		elbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbg.add_child(elbl)
	var exp_btn := GameData.make_sprite_btn("gold", "+EXP", func():
		_open_hero_exp_popup(_sel_hero_key)
	, Vector2(58, 24), 11)
	exp_btn.position = Vector2(180, -574)
	exp_btn.z_index = 90
	infor_c.add_child(exp_btn)

	# Stars column (`xx0..xx3`)
	var slv := clampi(int(h.get("slv", 0)), 0, 4)
	for si in range(4):
		var xx_n: Node = o.get("xx%d" % si)
		if xx_n is TextureRect:
			xx_n.texture = GameData.ui("iicon", "quality_xx_%d" % (q if si < slv else 0))

	# Live ChibiArmature right on `bagua` (keep behind Refine/Enhance buttons!)
	var holder := Node2D.new()
	holder.position = Vector2(0, -342)
	holder.z_index = 2
	var arm := ChibiArmature.new()
	arm.setup(GameData.get_hero_display_xml(h), 1, 0.96, "daiji")
	holder.add_child(arm)
	infor_c.add_child(holder)

	# Equipment Slots (`acc0..acc3`) — exact CCBI positions + real premium0 icons!
	var eq_list = h.get("equip", [null, null, null, null])
	for ei in range(4):
		var acc_n: Control = o.get("acc%d" % ei)
		if not acc_n: continue
		var eq = eq_list[ei] if (eq_list is Array and ei < eq_list.size()) else null
		if eq is Dictionary:
			var meta := GameData.get_item(int(eq.get("id", 0)))
			var eq_q := int(meta.get("quality", 2))
			var fi: Control = v.make_framed_icon(GameData.get_item_tex(str(meta.get("icon", ""))), eq_q, acc_n.size.x * 0.90)
			fi.position = (acc_n.size - fi.size) * 0.5
			fi.mouse_filter = Control.MOUSE_FILTER_IGNORE
			acc_n.add_child(fi)
			var lv_tag := GameData.make_outline_label("+%d" % int(eq.get("lv", 0)), 13, Color(0.65, 1.0, 0.65), 3)
			lv_tag.position = Vector2(acc_n.size.x - 36, 2)
			acc_n.add_child(lv_tag)
			var tip_parts: Array = ["%s +%d" % [str(meta.get("alt", "Gear")), int(eq.get("lv", 0))]]
			var w_props = eq.get("props", [])
			if w_props is Array and not w_props.is_empty():
				var w_names: Array = []
				for pi in w_props: w_names.append(GameData.get_stat_label(int(pi)))
				tip_parts.append("Wash: " + ", ".join(w_names))
			var r_props = eq.get("refineProps", [])
			if r_props is Array and not r_props.is_empty() and r_props[0] is Dictionary:
				var rp0: Dictionary = r_props[0]
				var rsk: Dictionary = GameData.get_skill(int(rp0.get("id", 0)))
				tip_parts.append("Refine: %s +%d%%" % [str(rsk.get("alt", "Skill")), int(rp0.get("effect", 0))])
			acc_n.tooltip_text = "\n".join(tip_parts)
		var slot_idx := ei
		CCBLoader.bind_click(acc_n, func():
			if _zb_tab == 1 and eq is Dictionary:
				v.toast(SaveManager.unequip_acc_from_hero(_sel_hero_key, slot_idx))
				v.refresh_hud(); _open_zhuangbei(_sel_hero_key)
			else:
				_zb_tab = 1; _open_zhuangbei(_sel_hero_key)
		)

	# Refine (`gotoBtn0`/`gotoBtn1`) & Enhance (`gotoQanghua`) buttons (always above long hero hair!)
	for bid_s in ["gotoBtn0", "gotoBtn1", "gotoQanghua"]:
		if o.has(bid_s) and o[bid_s] is Control:
			o[bid_s].z_index = 80
	if o.has("gotoBtn0"): CCBLoader.bind_click(o["gotoBtn0"], func(): v.econ.open_forge(1))
	if o.has("gotoBtn1"): CCBLoader.bind_click(o["gotoBtn1"], func(): v.econ.open_forge(0))
	if o.has("gotoQanghua"): CCBLoader.bind_click(o["gotoQanghua"], func(): v.econ.open_forge(0))

	# Toggle RoleBasicPropScene vs RoleTrainPropsScene/RoleTrainScene
	var is_train := (_zb_tab == 2)
	if o.has("roleProps"): o["roleProps"].visible = not is_train
	if o.has("roleTrainProps"): o["roleTrainProps"].visible = is_train
	if o.has("roleTrain"): o["roleTrain"].visible = is_train

	# RoleBasicPropScene outlets (`atk`, `def`, `hp`, `agi`, `costume*`, `chakranode1`)
	var po: Dictionary = sub_o.get("roleProps", {})
	if not po.is_empty() and not is_train:
		CCBLoader.set_text(po.get("attr"), "Attribute")
		if po.has("attr") and po["attr"] is Label:
			po["attr"].position = Vector2(-10, po["attr"].position.y)
			po["attr"].add_theme_font_size_override("font_size", 15)
		CCBLoader.set_text(po.get("atk"), str(int(st["att"])))
		CCBLoader.set_text(po.get("def"), str(int(st["def"])))
		CCBLoader.set_text(po.get("hp"), str(int(st["hp"])))
		CCBLoader.set_text(po.get("agi"), str(int(st["agi"])))
		CCBLoader.set_text(po.get("chakraAttr"), "Chakra")
		var bonus_pct := (SaveManager.get_costume_bonus_mult() - 1.0) * 100.0
		var b_str := "+%.1f%%" % bonus_pct if bonus_pct > 0.05 else ""
		CCBLoader.set_text(po.get("costumeAtk"), b_str)
		CCBLoader.set_text(po.get("costumeDef"), b_str)
		CCBLoader.set_text(po.get("costumeHp"), b_str)
		CCBLoader.set_text(po.get("costumeAgi"), b_str)
		var ch_node: Control = po.get("chakranode1")
		if ch_node:
			var c_arr = h.get("chakra", [1])
			var cid := int(c_arr[0]) if (c_arr is Array and not c_arr.is_empty()) else 1
			var ctex := GameData.get_chakra_icon(cid)
			if ctex:
				var ci := TextureRect.new(); ci.texture = ctex; ci.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				ci.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				ci.position = Vector2(-24, -24); ci.size = Vector2(48, 48)
				ch_node.add_child(ci)

	# Labels for skills (hidden cleanly on Training tab!)
	CCBLoader.set_text(o.get("tf1"), "" if is_train else "Ninjutsu")
	CCBLoader.set_text(o.get("tf2"), "")
	CCBLoader.set_text(o.get("tf3"), "" if is_train else "Summon")
	CCBLoader.set_text(o.get("tf4"), "" if is_train else "Tailed Beast")
	for tid in ["tf1", "tf3", "tf4"]:
		if o.has(tid) and o[tid] is Label:
			var tl: Label = o[tid]
			tl.visible = not is_train
			tl.autowrap_mode = TextServer.AUTOWRAP_OFF
			tl.add_theme_font_size_override("font_size", 16)
			tl.add_theme_color_override("font_color", Color(0.24, 0.20, 0.22))
			tl.size = Vector2(110, 28)
			tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if o.has("tf1") and o["tf1"] is Label: o["tf1"].position = Vector2(-264, -184)
	if o.has("tf3") and o["tf3"] is Label: o["tf3"].position = Vector2(54, -184)
	if o.has("tf4") and o["tf4"] is Label: o["tf4"].position = Vector2(50, -92)

	if is_train:
		return

	# Exact 2-row Skill Layout matching ZhuangBeiScene & uploaded_media_0:
	# Row 1 (y=-172): Ninjutsu[0] @ -122, Ninjutsu[1] @ -26, Summon[0] @ +194
	# Row 2 (y=-80):  Ninjutsu[2] @ -218, Ninjutsu[3] @ -122, Ninjutsu[4] @ -26, Beast[0] @ +194
	var sm = h.get("skill", [[], [], []])
	var nj: Array = sm[0] if (sm is Array and sm.size() > 0 and sm[0] is Array) else []
	var su: Array = sm[1] if (sm is Array and sm.size() > 1 and sm[1] is Array) else []
	var bt: Array = sm[2] if (sm is Array and sm.size() > 2 and sm[2] is Array) else []

	var skill_coords := [
		[Vector2(-122, -172), int(nj[0]) if nj.size() > 0 and nj[0] != null else 0, 0, 0],
		[Vector2(-26, -172),  int(nj[1]) if nj.size() > 1 and nj[1] != null else 0, 0, 1],
		[Vector2(-218, -80),  int(nj[2]) if nj.size() > 2 and nj[2] != null else 0, 0, 2],
		[Vector2(-122, -80),  int(nj[3]) if nj.size() > 3 and nj[3] != null else 0, 0, 3],
		[Vector2(-26, -80),   int(nj[4]) if nj.size() > 4 and nj[4] != null else 0, 0, 4],
		[Vector2(194, -172),  int(su[0]) if su.size() > 0 and su[0] != null else 0, 1, 0],
		[Vector2(194, -80),   int(bt[0]) if bt.size() > 0 and bt[0] != null else 0, 2, 0],
	]
	for sc in skill_coords:
		var slot := _make_skill_slot(int(sc[1]), int(sc[2]), int(sc[3]))
		var pt: Vector2 = sc[0]
		slot.position = Vector2(pt.x - 36, pt.y - 36)
		infor_c.add_child(slot)

func _make_skill_slot(sid: int, slot_cat: int = 0, slot_idx: int = -1) -> Control:
	# Authentic double-frame matching img 4/5: outer rounded skillBg01 (78x78) + inner rarity frame (64x64)!
	var w := Control.new(); w.custom_minimum_size = Vector2(78, 78); w.size = Vector2(78, 78)
	var outer := TextureRect.new()
	outer.texture = GameData.ui("iicon", "skillBg01") if GameData.ui("iicon", "skillBg01") else GameData.ui("iicon", "bg_skill")
	outer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; outer.size = Vector2(78, 78)
	outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w.add_child(outer)
	if sid <= 0 or not GameData.skills.has(sid):
		var bg := TextureRect.new(); bg.texture = GameData.ui("iicon", "bg_skill")
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; bg.position = Vector2(7, 7); bg.size = Vector2(64, 64)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		w.add_child(bg); return w
	var sk := GameData.get_skill(sid)
	var cur_sstar: int = SaveManager.get_hero_skill_star(_sel_hero_key, slot_cat, slot_idx) if slot_idx >= 0 else 0
	var uinfo: Dictionary = GameData.get_skill_upgrade_info(sid, cur_sstar)
	var eff_q: int = int(uinfo["eff_q"])
	var inner: Control = v.make_framed_icon(GameData.get_skill_tex(str(sk.get("icon", ""))), eff_q, 64.0)
	inner.position = Vector2(7, 7); inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w.add_child(inner)
	if cur_sstar > 0:
		var st_badge := GameData.make_outline_label("★%d" % cur_sstar, 11, Color(1.0, 0.90, 0.25), 3, Color(0.28, 0.12, 0.02))
		st_badge.position = Vector2(8, 6); st_badge.size = Vector2(54, 16)
		st_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		w.add_child(st_badge)
	var rk := GameData.make_outline_label(GameData.get_rank_label(eff_q), 14, GameData.get_rank_color(eff_q), 3)
	rk.position = Vector2(4, 52); rk.size = Vector2(66, 20); rk.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w.add_child(rk)
	var clk := Button.new(); clk.position = Vector2.ZERO; clk.size = Vector2(78, 78); clk.flat = true
	clk.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	clk.pressed.connect(func():
		GameData.play_sfx("click")
		v.open_skill_info_popup(sid, _sel_hero_key, slot_cat, slot_idx, func(): _open_zhuangbei(_sel_hero_key))
	)
	w.add_child(clk)
	return w

func _open_hero_exp_popup(hero_key: String) -> void:
	var h: Dictionary = SaveManager.get_heros().get(hero_key, {})
	if h.is_empty():
		return
	var r: Dictionary = GameData.get_role(int(h.get("id", 17)))
	var h_lv: int = maxi(1, int(h.get("lv", 1)))
	var v_lv: int = maxi(1, int(SaveManager.get_player().get("lv", 1)))
	var h_rxp: int = maxi(0, int(h.get("rxp", 0)))
	var h_req: int = GameData.get_hero_exp_req(h_lv)

	var box: Control = v.open_popup_box(Vector2(560, 420))
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 10); box.add_child(vb)

	var title := Label.new()
	title.text = "%s — Lv.%d / Max Lv.%d (Village Lv)" % [str(r.get("alt", "Ninja")), h_lv, v_lv]
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 18); title.add_theme_color_override("font_color", Color(0.24, 0.14, 0.06))
	vb.add_child(title)

	var bar_d := GameData.make_tex_bar(float(maxi(1, h_req)), float(mini(h_rxp, h_req) if h_req > 0 else 1), Vector2(510, 20), "quality_bar_3")
	var b_root: Control = bar_d["root"]; b_root.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var b_txt := GameData.make_outline_label("EXP: %d / %d" % [h_rxp, h_req] if h_req > 0 else "MAX LEVEL", 12, Color.WHITE, 3)
	b_txt.set_anchors_preset(Control.PRESET_FULL_RECT); b_txt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; b_txt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	b_root.add_child(b_txt); vb.add_child(b_root)

	var scr := ScrollContainer.new(); scr.custom_minimum_size = Vector2(520, 270)
	scr.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; vb.add_child(scr)
	var lst := VBoxContainer.new(); lst.size_flags_horizontal = Control.SIZE_EXPAND_FILL; lst.add_theme_constant_override("separation", 8)
	scr.add_child(lst)

	var exp_ids := [5424, 5425, 5426, 5427, 5429, 5430]
	var any_owned: bool = false
	for iid in exp_ids:
		var qty: int = SaveManager.get_item_qty(iid)
		if qty <= 0:
			continue
		any_owned = true
		var meta: Dictionary = GameData.get_item(iid)
		var q: int = int(meta.get("quality", 3))
		var e_val: int = GameData.get_item_exp_value(iid)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", GameData.make_9patch("iRGB32", "RGB_f1eee9", 10.0, 8.0, 6.0))
		var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 10)
		row.add_child(v.make_framed_icon(GameData.get_item_tex(str(meta.get("icon", ""))), q, 50.0))
		var ivb := VBoxContainer.new(); ivb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var nm := Label.new(); nm.text = "%s (x%d)" % [str(meta.get("alt", "EXP Item")), qty]
		nm.add_theme_font_size_override("font_size", 14); nm.add_theme_color_override("font_color", GameData.get_rank_color(q).darkened(0.28))
		ivb.add_child(nm)
		var evl := Label.new(); evl.text = "+%d Hero EXP each" % e_val
		evl.add_theme_font_size_override("font_size", 12); evl.add_theme_color_override("font_color", Color(0.20, 0.45, 0.16))
		ivb.add_child(evl); row.add_child(ivb)
		var id_c: int = iid
		row.add_child(GameData.make_sprite_btn("gold", "Use x1", func():
			var res_e: Dictionary = SaveManager.use_exp_item_on_hero(hero_key, id_c, 1)
			v.toast(str(res_e.get("msg", "Used!"))); v.refresh_hud(); _open_zhuangbei(hero_key); _open_hero_exp_popup(hero_key)
		, Vector2(82, 34), 12))
		if qty >= 5:
			row.add_child(GameData.make_sprite_btn("orange", "Use x5", func():
				var res_e5: Dictionary = SaveManager.use_exp_item_on_hero(hero_key, id_c, 5)
				v.toast(str(res_e5.get("msg", "Used!"))); v.refresh_hud(); _open_zhuangbei(hero_key); _open_hero_exp_popup(hero_key)
			, Vector2(82, 34), 12))
		card.add_child(row); lst.add_child(card)

	if not any_owned:
		var empty_l := Label.new(); empty_l.text = "No EXP items in Warehouse.\nTrain with battles, Hot Spring, or Quick Train below!"
		empty_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_l.add_theme_font_size_override("font_size", 14); empty_l.add_theme_color_override("font_color", Color(0.45, 0.30, 0.16))
		lst.add_child(empty_l)

	var bot := HBoxContainer.new(); bot.alignment = BoxContainer.ALIGNMENT_CENTER; bot.add_theme_constant_override("separation", 12)
	var sil_cost: int = 1000 * h_lv
	if h_lv < v_lv:
		bot.add_child(GameData.make_sprite_btn("blue", "Quick +1 Lv (%d Silver)" % sil_cost, func():
			if SaveManager.level_up_hero(hero_key, 1):
				v.toast("Leveled up to Lv.%d!" % (h_lv + 1))
			else:
				v.toast("Need %d Silver!" % sil_cost)
			v.refresh_hud(); _open_zhuangbei(hero_key); _open_hero_exp_popup(hero_key)
		, Vector2(240, 36), 13))
	bot.add_child(GameData.make_sprite_btn("grey", "Close", v.clear_popup, Vector2(100, 36), 13))
	vb.add_child(bot)

func _populate_equip_grid(acc_c: Control, _h: Dictionary) -> void:
	# 4x5 paginated grid of unequipped gear inside accContainer (exact img 6!)
	var gears: Array = []
	for it in SaveManager.get_items():
		if int(it.get("c", 2)) == 1: gears.append(it)
	gears.sort_custom(func(a, b):
		var qa := int(GameData.get_item(int(a.get("id", 0))).get("quality", 1))
		var qb := int(GameData.get_item(int(b.get("id", 0))).get("quality", 1))
		if qa != qb: return qa > qb
		return int(a.get("lv", 0)) > int(b.get("lv", 0))
	)
	var per_page := 20
	var total_pages := maxi(1, int(ceil(float(gears.size()) / float(per_page))))
	_eq_page = clampi(_eq_page, 0, total_pages - 1)
	var hdr := Label.new(); hdr.text = "Click gear to equip (%d)" % gears.size()
	hdr.position = Vector2(-170, -562); hdr.size = Vector2(340, 26); hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_size_override("font_size", 14); hdr.add_theme_color_override("font_color", Color(0.28, 0.16, 0.08))
	acc_c.add_child(hdr)

	var grid := GridContainer.new(); grid.columns = 4
	grid.position = Vector2(-168, -530)
	grid.add_theme_constant_override("h_separation", 8); grid.add_theme_constant_override("v_separation", 10)
	acc_c.add_child(grid)
	var start_i := _eq_page * per_page
	for i in range(per_page):
		var idx := start_i + i
		var cell := Control.new(); cell.custom_minimum_size = Vector2(76, 76)
		var slot_bg := TextureRect.new(); slot_bg.texture = GameData.ui("iicon", "skillBg01")
		slot_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; slot_bg.size = Vector2(76, 76)
		slot_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE; cell.add_child(slot_bg)
		if idx < gears.size():
			var eq: Dictionary = gears[idx]
			var meta := GameData.get_item(int(eq.get("id", 0)))
			var q := int(meta.get("quality", 1))
			var fi: Control = v.make_framed_icon(GameData.get_item_tex(str(meta.get("icon", ""))), q, 64.0)
			fi.position = Vector2(6, 6); fi.mouse_filter = Control.MOUSE_FILTER_IGNORE; cell.add_child(fi)
			if int(eq.get("lv", 0)) > 0:
				var lv := GameData.make_outline_label("+%d" % int(eq.get("lv", 0)), 12, Color(0.65, 1.0, 0.65), 3)
				lv.position = Vector2(28, 4); lv.size = Vector2(44, 18); lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				lv.mouse_filter = Control.MOUSE_FILTER_IGNORE; cell.add_child(lv)
			var eq_ref: Dictionary = eq
			var b := Button.new(); b.position = Vector2.ZERO; b.size = Vector2(76, 76); b.flat = true
			b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			b.tooltip_text = "%s (+%d)" % [str(meta.get("alt", "Gear")), int(eq.get("lv", 0))]
			b.pressed.connect(func():
				v.toast(SaveManager.equip_acc_on_hero(_sel_hero_key, eq_ref))
				v.refresh_hud(); _open_zhuangbei(_sel_hero_key)
			)
			cell.add_child(b)
		grid.add_child(cell)

	# Bottom authentic LRMenuCCB pagination bar (`< 1 / N >`)
	var pager := GameData.make_lr_pager(_eq_page, total_pages, func():
		_eq_page = maxi(0, _eq_page - 1); _open_zhuangbei(_sel_hero_key)
	, func():
		_eq_page = mini(total_pages - 1, _eq_page + 1); _open_zhuangbei(_sel_hero_key)
	)
	pager.position = Vector2(0, -64)
	acc_c.add_child(pager)

func _populate_training_bar(o: Dictionary, sub_o: Dictionary, h: Dictionary) -> void:
	# Authentic embedded RoleTrainPropsScene.json + RoleTrainScene.json!
	var r := GameData.get_role(int(h.get("id", 17)))
	var st := GameData.calc_hero_stats(h)
	var tr: Dictionary = GameData.trainings.get(int(r.get("quality", 1)), {"trainSilver": 50000, "attMax": 500, "defMax": 500, "hpMax": 2500, "agiMax": 300})
	var cost := int(tr.get("trainSilver", 50000))
	var has_pending := (_pending_train.size() == 4)

	if o.has("roleTrainProps"): o["roleTrainProps"].visible = true
	if o.has("roleTrain"): o["roleTrain"].visible = true

	var tpo: Dictionary = sub_o.get("roleTrainProps", {})
	if not tpo.is_empty():
		CCBLoader.set_text(tpo.get("attr"), "Attributes")
		if tpo.has("attr") and tpo["attr"] is Label:
			tpo["attr"].position.x = -24.0
			tpo["attr"].add_theme_font_size_override("font_size", 15)
		CCBLoader.set_text(tpo.get("atk"), str(int(st["att"])))
		CCBLoader.set_text(tpo.get("def"), str(int(st["def"])))
		CCBLoader.set_text(tpo.get("hp"), str(int(st["hp"])))
		CCBLoader.set_text(tpo.get("agi"), str(int(st["agi"])))
		var tr_arr: Array = h.get("props", [0, 0, 0, 0]) if h.get("props") is Array else [0, 0, 0, 0]
		CCBLoader.set_text(tpo.get("trainAtk"), "%d/%d" % [int(tr_arr[0]) if tr_arr.size() > 0 else 0, int(tr.get("attMax", 500))])
		CCBLoader.set_text(tpo.get("trainDef"), "%d/%d" % [int(tr_arr[1]) if tr_arr.size() > 1 else 0, int(tr.get("defMax", 500))])
		CCBLoader.set_text(tpo.get("trainHp"),  "%d/%d" % [int(tr_arr[2]) if tr_arr.size() > 2 else 0, int(tr.get("hpMax", 2500))])
		CCBLoader.set_text(tpo.get("trainAgi"), "%d/%d" % [int(tr_arr[3]) if tr_arr.size() > 3 else 0, int(tr.get("agiMax", 300))])
		var d_keys := ["trainGetAtkTF", "trainGetDefTF", "trainGetHPTF", "trainAgiTF"]
		for di in range(4):
			var d_node: Node = tpo.get(d_keys[di])
			if d_node is Label:
				var dl: Label = d_node
				dl.visible = has_pending
				if has_pending:
					var dv := int(_pending_train[di])
					dl.text = "%+d" % dv
					dl.add_theme_font_size_override("font_size", 14)
					dl.add_theme_color_override("font_color", Color(0.14, 0.56, 0.16) if dv >= 0 else Color(0.76, 0.18, 0.14))
					dl.z_index = 10
				else:
					dl.text = ""

	var rto: Dictionary = sub_o.get("roleTrain", {})
	if not rto.is_empty():
		CCBLoader.set_text(rto.get("cost"), "Cost")
		CCBLoader.set_text(rto.get("costSilver"), str(cost))
		if rto.has("trainBtn"):
			rto["trainBtn"].visible = not has_pending
			if not has_pending:
				CCBLoader.bind_click(rto["trainBtn"], func():
					var res_t := SaveManager.roll_hero_training(_sel_hero_key)
					if bool(res_t.get("ok", false)): _pending_train = res_t["deltas"]; v.refresh_hud(); _open_zhuangbei(_sel_hero_key)
					else: v.toast(str(res_t.get("msg", "Failed!")))
				)
		if rto.has("acceptBtn"):
			rto["acceptBtn"].visible = has_pending
			if has_pending:
				CCBLoader.bind_click(rto["acceptBtn"], func():
					SaveManager.apply_hero_training(_sel_hero_key, _pending_train); _pending_train.clear()
					v.toast("Training applied!"); v.refresh_hud(); _open_zhuangbei(_sel_hero_key)
				)
		if rto.has("giveupBtn"):
			rto["giveupBtn"].visible = has_pending
			if has_pending:
				CCBLoader.bind_click(rto["giveupBtn"], func():
					_pending_train.clear(); _open_zhuangbei(_sel_hero_key)
				)
		if rto.has("grayBg"): rto["grayBg"].visible = not has_pending
		if rto.has("cost"): rto["cost"].visible = not has_pending
		if rto.has("costSilverImg"): rto["costSilverImg"].visible = not has_pending
		if rto.has("costSilver"): rto["costSilver"].visible = not has_pending

func _populate_merge_panel(merge_c: Control, o: Dictionary) -> void:
	CCBLoader.set_text(o.get("mergelab"), "Select 3 same-grade ninjas from left:")
	if o.has("mergelab") and o["mergelab"] is Label:
		o["mergelab"].position = Vector2(-210, -568)
		o["mergelab"].size = Vector2(430, 26)
		o["mergelab"].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		o["mergelab"].autowrap_mode = TextServer.AUTOWRAP_OFF
		o["mergelab"].add_theme_font_size_override("font_size", 16)
	for did in ["mergeDesc0", "mergeDesc1", "mergeDesc2"]:
		if o.has(did) and o[did] is Label:
			o[did].size = Vector2(480, 32)
			o[did].position.x = -234
			o[did].autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			o[did].add_theme_font_size_override("font_size", 13)
			o[did].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if o.has("mergeDesc0") and o["mergeDesc0"] is Label: o["mergeDesc0"].position.y = -372
	if o.has("mergeDesc1") and o["mergeDesc1"] is Label: o["mergeDesc1"].position.y = -336
	if o.has("mergeDesc2") and o["mergeDesc2"] is Label: o["mergeDesc2"].position.y = -310
	CCBLoader.set_text(o.get("mergeResultLab"), "Merging Result")
	CCBLoader.set_text(o.get("mergeCostLab"), "Cost")
	var heros := SaveManager.get_heros()
	var q0 := 1
	for i in range(3):
		var slot_n: Control = o.get("mergeRoleHead%d" % i)
		var nm_n: Control = o.get("mergeName%d" % i)
		if i < _merge_keys.size() and heros.has(_merge_keys[i]):
			var hh: Dictionary = heros[_merge_keys[i]]
			var rr := GameData.get_role(int(hh.get("id", 17)))
			q0 = int(rr.get("quality", 1))
			if slot_n:
				var fi: Control = v.make_framed_icon(GameData.get_head_tex(GameData.get_hero_display_xml(hh)), q0, 64.0)
				fi.position = Vector2(3, 3); fi.mouse_filter = Control.MOUSE_FILTER_IGNORE
				slot_n.add_child(fi)
			CCBLoader.set_text(nm_n, str(rr.get("alt", "Ninja")))
		else:
			CCBLoader.set_text(nm_n, "Empty")
	CCBLoader.set_text(o.get("mergeCostSilver"), str(q0 * 10000))
	CCBLoader.set_text(o.get("mergeResultrate0"), "100%% %s" % GameData.get_rank_label(mini(8, q0 + 1)))
	if o.has("mergeResultrate0") and o["mergeResultrate0"] is Label:
		o["mergeResultrate0"].size = Vector2(96, 26)
		o["mergeResultrate0"].autowrap_mode = TextServer.AUTOWRAP_OFF
		o["mergeResultrate0"].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		o["mergeResultrate0"].position.x = -138
	CCBLoader.set_text(o.get("mergeResultrate1"), "")
	if o.has("merge_btn"):
		CCBLoader.bind_click(o["merge_btn"], func():
			var msg := SaveManager.merge_three_heroes(_merge_keys)
			_merge_keys.clear(); v.toast(msg); v.refresh_hud(); _open_zhuangbei(_sel_hero_key)
		)

func _populate_costume_panel(cos_c: Control, o: Dictionary, _sub_o: Dictionary, _h: Dictionary) -> void:
	var ids := GameData.costumes.keys(); ids.sort()
	if _sel_costume_id <= 0 and not ids.is_empty(): _sel_costume_id = int(ids[0])
	var cm: Dictionary = GameData.costumes.get(_sel_costume_id, {})
	var xml := str(cm.get("xmlfile", ""))
	var owned_map: Dictionary = SaveManager.state.get("costume", {})
	var is_owned := owned_map.has(str(_sel_costume_id))
	var clv := int(owned_map[str(_sel_costume_id)].get("lv", 1)) if is_owned else 1

	# Show live ChibiArmature wearing the costume
	var hld := Node2D.new(); hld.position = Vector2(-148, -345)
	var arm := ChibiArmature.new(); arm.setup(xml, 1, 1.05, "daiji")
	hld.add_child(arm); cos_c.add_child(hld)

	if o.has("adImg"):
		var ftex := GameData.get_costume_tex(xml, "f")
		if ftex: CCBLoader.set_sprite(o["adImg"], ftex)
	if o.has("costumeBuyBtn"):
		o["costumeBuyBtn"].visible = not is_owned
		if not is_owned:
			CCBLoader.bind_click(o["costumeBuyBtn"], func():
				var msg := SaveManager.buy_costume(_sel_costume_id)
				v.toast("Costume unlocked!" if msg == "OK" else msg); v.refresh_hud(); _open_zhuangbei(_sel_hero_key)
			)
	if o.has("costumeEquipBtn"):
		o["costumeEquipBtn"].visible = is_owned
		if is_owned:
			CCBLoader.bind_click(o["costumeEquipBtn"], func():
				SaveManager.equip_costume(_sel_hero_key, _sel_costume_id); v.refresh_village_chibis(); v.toast("Equipped %s!" % xml)
			)
	if o.has("upgradeBtn"):
		o["upgradeBtn"].visible = is_owned
		if is_owned:
			CCBLoader.bind_click(o["upgradeBtn"], func():
				var msg := SaveManager.upgrade_costume(_sel_costume_id)
				v.toast("Upgraded Lv.%d!" % (clv + 1) if msg == "OK" else msg); v.refresh_hud(); _open_zhuangbei(_sel_hero_key)
			)

	# Bottom compact selector strip inside costumeContainer
	var strip := ScrollContainer.new()
	strip.position = Vector2(-260, -96); strip.size = Vector2(520, 62)
	strip.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var srow := HBoxContainer.new(); srow.add_theme_constant_override("separation", 6); strip.add_child(srow)
	for cid in ids:
		var c_id := int(cid)
		var cxml := str(GameData.costumes[c_id].get("xmlfile", ""))
		var tb := Button.new(); tb.custom_minimum_size = Vector2(88, 50)
		tb.add_theme_stylebox_override("normal", GameData.make_9patch("iRGB32", "huangse_03" if c_id == _sel_costume_id else "RGB_FF_04", 6.0, 2.0, 2.0))
		tb.add_theme_stylebox_override("hover", GameData.make_9patch("iRGB32", "huangse_03", 6.0, 2.0, 2.0))
		tb.pressed.connect(func(): _sel_costume_id = c_id; _open_zhuangbei(_sel_hero_key))
		var ti := TextureRect.new(); ti.position = Vector2(2, 2); ti.size = Vector2(84, 46); ti.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ti.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED; ti.texture = GameData.get_costume_tex(cxml, "f"); ti.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tb.add_child(ti); srow.add_child(tb)
	cos_c.add_child(strip)

# === REUSABLE HOUYUAN CIRCLE (c_yuan_bg + 4 directional chakra wedges c_q_1..4 + head + lock/check) ===
func _build_houyuan_circle(hero_or_rid, is_main_locked: bool = false, show_check: bool = false, show_name: bool = false) -> Control:
	var wrap := Control.new()
	wrap.custom_minimum_size = Vector2(105, 126 if show_name else 105)
	wrap.size = Vector2(105, 105)
	wrap.pivot_offset = Vector2(52.5, 52.5)
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var bg := TextureRect.new()
	bg.texture = GameData.ui("ichuzhan", "c_yuan_bg")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bg.position = Vector2.ZERO; bg.size = Vector2(105, 105)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(bg)

	var rid := 0
	var display_xml := ""
	var hero_dict: Dictionary = {}
	if hero_or_rid is Dictionary:
		hero_dict = hero_or_rid
		rid = int(hero_dict.get("id", 0))
		display_xml = GameData.get_hero_display_xml(hero_dict)
	elif hero_or_rid is int or hero_or_rid is float:
		rid = int(hero_or_rid)
	elif hero_or_rid is String and str(hero_or_rid).is_valid_int():
		rid = int(str(hero_or_rid))

	var role := GameData.get_role(rid) if rid > 0 else {}
	if not role.is_empty():
		if display_xml.is_empty():
			display_xml = str(role.get("xmlfile", "mingren"))
		var dirs := [
			int(role.get("top", -1)),
			int(role.get("right", -1)),
			int(role.get("bottom", -1)),
			int(role.get("left", -1)),
		]
		for di in range(4):
			var col_id: int = dirs[di]
			if col_id < 1 or col_id > 4:
				continue
			var wt := GameData.ui("ichuzhan", "c_q_%d" % col_id)
			if wt == null:
				continue
			var wedge := TextureRect.new()
			wedge.texture = wt
			wedge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			wedge.stretch_mode = TextureRect.STRETCH_SCALE
			wedge.size = Vector2(72, 51)
			wedge.pivot_offset = Vector2(36.0, 51.0)
			wedge.position = Vector2(52.5 - 36.0, 52.5 - 51.0)
			wedge.rotation_degrees = float(di * 90)
			wedge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			wrap.add_child(wedge)

		var hd := TextureRect.new()
		hd.texture = GameData.get_head_tex(display_xml)
		hd.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		hd.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hd.position = Vector2(21.5, 21.5); hd.size = Vector2(62, 62)
		hd.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wrap.add_child(hd)

		if show_name:
			var q := int(role.get("quality", 1))
			var nl := GameData.make_outline_label(str(role.get("alt", "Ninja")), 11, GameData.get_rank_color(q), 2, Color(0.08, 0.04, 0.02))
			nl.position = Vector2(-10, 102); nl.size = Vector2(125, 22)
			nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			wrap.add_child(nl)

	if is_main_locked:
		var lk := TextureRect.new()
		lk.texture = GameData.ui("iicon", "look")
		lk.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		lk.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		lk.position = Vector2(72, 72); lk.size = Vector2(28, 28)
		lk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wrap.add_child(lk)

	if show_check:
		var ck := TextureRect.new()
		ck.texture = GameData.ui("iicon", "gou")
		ck.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ck.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ck.position = Vector2(68, 2); ck.size = Vector2(34, 34)
		ck.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wrap.add_child(ck)

	return wrap

# === AUTHENTIC TOP-RIBBON SCROLL PICKER (HouYuanTuanPageView) ===
func _open_aid_scroll_picker(hroot: Control, slot_idx: int, chosen_ring: Control) -> void:
	var old_p: Node = hroot.get_node_or_null("AidScrollPicker")
	if old_p:
		old_p.queue_free()

	var holder := Control.new()
	holder.name = "AidScrollPicker"
	holder.position = Vector2(-640, -640)
	holder.size = Vector2(1280, 640)
	holder.z_index = 30
	hroot.add_child(holder)

	# Transparent click-outside backdrop to dismiss picker cleanly
	var dismiss := Button.new()
	dismiss.position = Vector2.ZERO; dismiss.size = Vector2(1280, 640)
	dismiss.flat = true; dismiss.focus_mode = Control.FOCUS_NONE
	dismiss.pressed.connect(func():
		chosen_ring.visible = false
		holder.queue_free()
	)
	holder.add_child(dismiss)

	# Full-width top scroll ribbon (y=4..160, height=156)
	var ribbon := NinePatchRect.new()
	ribbon.texture = GameData.ui("iRGB32", "huangse_04")
	ribbon.patch_margin_left = 12; ribbon.patch_margin_right = 12
	ribbon.patch_margin_top = 12; ribbon.patch_margin_bottom = 12
	ribbon.position = Vector2(30, 8); ribbon.size = Vector2(1220, 156)
	ribbon.mouse_filter = Control.MOUSE_FILTER_STOP
	holder.add_child(ribbon)

	var l_roll := TextureRect.new()
	l_roll.texture = GameData.ui("ichuzhan", "c_juan")
	l_roll.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	l_roll.stretch_mode = TextureRect.STRETCH_SCALE
	l_roll.position = Vector2(4, 2); l_roll.size = Vector2(42, 168)
	l_roll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(l_roll)

	var r_roll := TextureRect.new()
	r_roll.texture = GameData.ui("ichuzhan", "c_juan")
	r_roll.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r_roll.stretch_mode = TextureRect.STRETCH_SCALE
	r_roll.position = Vector2(1280 - 46, 2); r_roll.size = Vector2(42, 168)
	r_roll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(r_roll)

	var scr := ScrollContainer.new()
	scr.position = Vector2(48, 18); scr.size = Vector2(1184, 138)
	scr.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	holder.add_child(scr)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	scr.add_child(row)

	# Option 0: Remove currently assigned Aid ninja
	var aids := SaveManager.get_aid_keys()
	if slot_idx >= 0 and slot_idx < aids.size() and aids[slot_idx] != null:
		var rm_wrap := Control.new()
		rm_wrap.custom_minimum_size = Vector2(105, 126)
		var rm_bg := TextureRect.new()
		rm_bg.texture = GameData.ui("ichuzhan", "c_yuan_bg")
		rm_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; rm_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		rm_bg.position = Vector2.ZERO; rm_bg.size = Vector2(105, 105)
		rm_bg.modulate = Color(0.95, 0.55, 0.55)
		rm_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rm_wrap.add_child(rm_bg)
		var rm_x := TextureRect.new()
		rm_x.texture = GameData.ui("ibutton", "X")
		rm_x.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; rm_x.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		rm_x.position = Vector2(28, 28); rm_x.size = Vector2(49, 49)
		rm_x.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rm_wrap.add_child(rm_x)
		var rm_l := GameData.make_outline_label("Remove", 12, Color.WHITE, 2)
		rm_l.position = Vector2(0, 102); rm_l.size = Vector2(105, 22); rm_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rm_wrap.add_child(rm_l)
		var rm_b := Button.new()
		rm_b.position = Vector2.ZERO; rm_b.size = Vector2(105, 126); rm_b.flat = true
		rm_b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		rm_b.pressed.connect(func():
			SaveManager.set_aid_slot(slot_idx, "")
			v.refresh_hud(); v.pages.go("houyuantuan")
		)
		rm_wrap.add_child(rm_b)
		row.add_child(rm_wrap)

	var mars_set := {}
	for mk in SaveManager.get_deploy_keys():
		if mk != null: mars_set[GameData.hkey(mk)] = true
	var aid_set := {}
	for ai in range(aids.size()):
		if ai >= 6 and ai <= 8: continue
		if aids[ai] != null: aid_set[GameData.hkey(aids[ai])] = true

	var entries: Array = v.get_sorted_heroes()
	for e in entries:
		var hk: String = e["key"]
		if mars_set.has(hk):
			continue
		var hh: Dictionary = e["hero"]
		var item_c := _build_houyuan_circle(hh, false, aid_set.has(hk), true)
		var sel_b := Button.new()
		sel_b.position = Vector2.ZERO; sel_b.size = Vector2(105, 126); sel_b.flat = true
		sel_b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var chosen_k := hk
		sel_b.pressed.connect(func():
			SaveManager.set_aid_slot(slot_idx, chosen_k)
			v.refresh_hud(); v.pages.go("houyuantuan")
		)
		item_c.add_child(sel_b)
		row.add_child(item_c)

func _pick_hero_popup(slot_idx: int, is_aid: bool, return_tab: int = 0) -> void:
	var box: Control = v.open_popup_box(Vector2(920, 480))
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 8); box.add_child(vb)
	vb.add_child(GameData.make_outline_label("Choose Ninja for %s Slot %d" % ["Aid" if is_aid else "Main", slot_idx + 1], 20, Color(1.0, 0.90, 0.52), 3))
	var scr := ScrollContainer.new(); scr.size_flags_vertical = Control.SIZE_EXPAND_FILL; vb.add_child(scr)
	var grid := GridContainer.new(); grid.columns = 5; grid.add_theme_constant_override("h_separation", 8); grid.add_theme_constant_override("v_separation", 8); scr.add_child(grid)
	var entries: Array = v.get_sorted_heroes()
	for i in range(mini(40, entries.size())):
		var e: Dictionary = entries[i]
		var card: PanelContainer = v.make_hero_card(e["key"], e["hero"], "")
		card.get_child(0).add_child(GameData.make_sprite_btn("gold", "Select", func():
			if is_aid: SaveManager.set_aid_slot(slot_idx, e["key"])
			else: SaveManager.set_deploy_slot(slot_idx, e["key"])
			v.clear_popup(); v.refresh_hud(); v.refresh_village_chibis(); v.pages.go(["paibing", "houyuantuan", "zuheji"][clampi(return_tab, 0, 2)])
		, Vector2(96, 28), 12))
		grid.add_child(card)

# === FULL-SCREEN STORY WORLD MAP (True 1:1 CCBI AdventureView.json + AdventureYun.json!) ===
func open_story(adv_type: int = 1, ch: int = 1) -> void:
	v.pages.enter(Pages.MAIN, "adventure", func(): open_story(adv_type, ch))
	_adv_type = adv_type; _adv_ch = ch
	var root: Control = v.open_full_scene("")

	var map_holder := Control.new()
	map_holder.position = Vector2.ZERO; map_holder.size = Vector2(1280, 640)
	map_holder.clip_contents = true
	root.add_child(map_holder)

	var av_res := CCBLoader.instantiate("scene/AdventureView", Vector2(1452, 768))
	var av_root: Control = av_res["root"]
	var ao: Dictionary = av_res["outlets"]
	if ao.has("adventureBg") and ao["adventureBg"] is Control:
		var abg: Control = ao["adventureBg"]
		abg.pivot_offset = Vector2.ZERO
		abg.position = Vector2.ZERO
		if adv_type == 2 and abg is TextureRect:
			var elite_t := GameData.ibg("eliteAdventureBg")
			if elite_t: abg.texture = elite_t
		# Add authentic clouds from AdventureYun.json
		var yun_res := CCBLoader.instantiate("scene/AdventureYun", Vector2(1452, 768))
		var yun_root: Control = yun_res["root"]
		yun_root.pivot_offset = Vector2.ZERO
		yun_root.position = Vector2.ZERO
		yun_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		abg.add_child(yun_root)
		yun_root.z_index = 2
	if ao.has("adven_Bg"): ao["adven_Bg"].visible = false
	if ao.has("xianGroup"): ao["xianGroup"].z_index = 1
	if ao.has("buildNodes"): ao["buildNodes"].z_index = 3

	av_root.pivot_offset = Vector2.ZERO
	av_root.scale = Vector2(1280.0 / 1452.0, 640.0 / 768.0)
	av_root.position = Vector2.ZERO
	map_holder.add_child(av_root)

	# Bind all 14 chapter landmarks (`adven_1..14` + `adven_1_n..14_n`)
	var valid_chs := {}
	for cn in GameData.get_story_chapters(adv_type):
		valid_chs[int(cn)] = true
	for ci in range(1, 15):
		var c_idx := ci
		var ic_n: Control = ao.get("adven_%d" % ci)
		var lb_n: Control = ao.get("adven_%d_n" % ci)
		var has_ch := valid_chs.has(ci)
		if ic_n:
			ic_n.visible = has_ch
			if has_ch:
				CCBLoader.bind_click(ic_n, func(): _open_chapter_graph(adv_type, c_idx))
		if lb_n:
			lb_n.visible = has_ch
			if has_ch:
				CCBLoader.bind_click(lb_n, func(): _open_chapter_graph(adv_type, c_idx))

	# Top-left Normal / Hard tabs (NOTE: _n = brown ACTIVE, plain = white INACTIVE!)
	var tabs := HBoxContainer.new()
	tabs.position = Vector2(28, 16); tabs.add_theme_constant_override("separation", 8)
	tabs.z_index = 10
	tabs.add_child(GameData.make_tex_btn(GameData.ui("iadventure", "adven_13_n" if adv_type == 1 else "adven_13"), Vector2(124, 46), func(): open_story(1, 1)))
	tabs.add_child(GameData.make_tex_btn(GameData.ui("iadventure", "adven_14_n" if adv_type == 2 else "adven_14"), Vector2(114, 46), func(): open_story(2, 1)))
	root.add_child(tabs)

# === CONNECTED STAGE NODE GRAPH OVERLAY (True 1:1 AdventureChapter + AdventureMapObject_v264!) ===
func _open_chapter_graph(adv_type: int, ch: int) -> void:
	v.pages.enter(Pages.CONTENT, "adventureChapter", func(): _open_chapter_graph(adv_type, ch))
	_adv_type = adv_type; _adv_ch = ch
	var old: Node = v.full_root.get_node_or_null("ChapterGraphOverlay")
	if old: old.queue_free()

	var overlay := Control.new()
	overlay.name = "ChapterGraphOverlay"
	overlay.position = Vector2.ZERO; overlay.size = Vector2(1280, 640)
	overlay.z_index = 20
	v.full_root.add_child(overlay)

	var dim := ColorRect.new()
	dim.position = Vector2.ZERO; dim.size = Vector2(1280, 640)
	dim.color = Color(0, 0, 0, 0.58)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.add_child(dim)

	# Top-left dimmed Normal/Hard tabs
	var tabs := HBoxContainer.new()
	tabs.position = Vector2(28, 16); tabs.add_theme_constant_override("separation", 8)
	tabs.modulate = Color(0.65, 0.65, 0.65, 0.90)
	tabs.add_child(GameData.make_tex_btn(GameData.ui("iadventure", "adven_13_n" if adv_type == 1 else "adven_13"), Vector2(124, 46), func(): open_story(1, 1)))
	tabs.add_child(GameData.make_tex_btn(GameData.ui("iadventure", "adven_14_n" if adv_type == 2 else "adven_14"), Vector2(114, 46), func(): open_story(2, 1)))
	overlay.add_child(tabs)

	# Top-right AdventureChapterMenu (`Exchange`, `Daily Event`, `X` back to world map)
	var menu_res := CCBLoader.instantiate("scene/AdventureChapterMenu", Vector2.ZERO)
	var menu_root: Control = menu_res["root"]
	menu_root.position = Vector2(1270, 10)
	menu_root.z_index = 12
	var mo: Dictionary = menu_res["outlets"]
	if mo.has("jiangliGuang"): mo["jiangliGuang"].visible = false
	if mo.has("duihuanGuang"): mo["duihuanGuang"].visible = false
	if mo.has("jiangli"): CCBLoader.bind_click(mo["jiangli"], func(): v.pages.go("huodong"))
	if mo.has("duihuan"): CCBLoader.bind_click(mo["duihuan"], func(): v.pages.go("compose2"))
	if mo.has("closeBtn"): CCBLoader.bind_click(mo["closeBtn"], func(): v.pages.close(Pages.CONTENT))
	overlay.add_child(menu_root)

	# Load chapter matrix from AdventureMapObject.json
	var mat: Array = GameData.adventure_maps.get("chapter%d" % ch, [])
	if mat.is_empty():
		var empty_l := GameData.make_outline_label("Chapter %d has no stage layout." % ch, 20, Color.WHITE, 4)
		empty_l.position = Vector2(400, 300); empty_l.size = Vector2(480, 40)
		empty_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		overlay.add_child(empty_l)
		return

	var num_rows := mat.size()
	var num_cols := 0
	for row in mat:
		if row is Array and row.size() > num_cols:
			num_cols = row.size()

	var stride := 60.0 # exact Cocos2d AdventureChapter.getSize(): int(2 * 90 / 3) = 60
	var graph_w := maxf(1280.0, float(num_cols - 1) * stride + 220.0)
	var graph_h := 530.0

	var scr := ScrollContainer.new()
	scr.position = Vector2(0, 92); scr.size = Vector2(1280, 540)
	scr.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	overlay.add_child(scr)

	var canvas := Control.new()
	canvas.custom_minimum_size = Vector2(graph_w, graph_h)
	canvas.size = Vector2(graph_w, graph_h)
	scr.add_child(canvas)

	var ox := (1280.0 - float(num_cols - 1) * stride) * 0.5 if float(num_cols - 1) * stride + 180.0 <= 1280.0 else 110.0
	var oy := (graph_h - float(num_rows - 1) * stride) * 0.5

	var conn_tex := GameData.ui("iadventure", "guanka_lianjie")
	var bg_kai_tex := GameData.ui("iadventure", "guankaBg_kai")
	var scroll_tex := GameData.ui("iadventure", "guanka_kai")
	var ring_main := GameData.ui("iadventure", "guankaBg01")
	var ring_boss := GameData.ui("iadventure", "guankaBg03")
	var ring_branch := GameData.ui("iadventure", "guankaBg05")

	# Pass 1: Connectors (-1 horizontal, -2 vertical)
	for r_i in range(num_rows):
		var row = mat[r_i]
		if not (row is Array): continue
		for c_i in range(row.size()):
			var val := int(row[c_i])
			if val != -1 and val != -2: continue
			if conn_tex == null: continue
			var tr := TextureRect.new()
			tr.texture = conn_tex
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.size = Vector2(90, 27)
			tr.pivot_offset = Vector2(45, 13.5)
			tr.position = Vector2(ox + float(c_i) * stride - 45.0, oy + float(r_i) * stride - 13.5)
			if val == -2:
				tr.rotation_degrees = 90.0
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tr.z_index = 0
			canvas.add_child(tr)

	# Pass 2: Stage nodes (val > 0)
	for r_i in range(num_rows):
		var row = mat[r_i]
		if not (row is Array): continue
		for c_i in range(row.size()):
			var val := int(row[c_i])
			if val <= 0: continue
			var st := GameData.get_story_stage(adv_type, ch, val)
			if st.is_empty(): continue
			var center := Vector2(ox + float(c_i) * stride, oy + float(r_i) * stride)
			var wrap := Control.new()
			wrap.position = center - Vector2(56, 56)
			wrap.size = Vector2(112, 112)
			wrap.z_index = 2
			canvas.add_child(wrap)

			# Layer 0: white circular backdrop
			if bg_kai_tex:
				var bg_sp := TextureRect.new()
				bg_sp.texture = bg_kai_tex
				bg_sp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				bg_sp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				bg_sp.position = Vector2(11, 11); bg_sp.size = Vector2(90, 90)
				bg_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
				wrap.add_child(bg_sp)

			var sl := int(st.get("stageLabel", 0))
			if sl > 0:
				# Layer 1: enemy head portrait
				var e_parts := str(st.get("enemy", "")).split("|")
				var e_idx := clampi(sl - 1, 0, maxi(0, e_parts.size() - 1))
				var eid := int(e_parts[e_idx]) if e_idx < e_parts.size() else 0
				var er := GameData.get_role(eid)
				var htex := GameData.get_head_tex(str(er.get("xmlfile", "")))
				if htex:
					var hp := TextureRect.new()
					hp.texture = htex
					hp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
					hp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
					hp.position = Vector2(22, 22); hp.size = Vector2(68, 68)
					hp.mouse_filter = Control.MOUSE_FILTER_IGNORE
					wrap.add_child(hp)

			# Layer 2: Frame ring by mainThread (1=Main, 2=Boss cat-ears, else=Branch badge)
			var mt := int(st.get("mainThread", 1))
			var ring_sp := TextureRect.new()
			ring_sp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ring_sp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ring_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if mt == 2:
				ring_sp.texture = ring_boss
				ring_sp.position = Vector2(3, 1); ring_sp.size = Vector2(118, 106)
			elif mt == 1:
				ring_sp.texture = ring_main
				ring_sp.position = Vector2(4, 5); ring_sp.size = Vector2(104, 102)
			else:
				ring_sp.texture = ring_branch
				ring_sp.position = Vector2(4, 6); ring_sp.size = Vector2(104, 101)
			wrap.add_child(ring_sp)

			# Layer 3: scroll+cloud icon when stageLabel == 0
			if sl == 0 and scroll_tex:
				var sc_sp := TextureRect.new()
				sc_sp.texture = scroll_tex
				sc_sp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				sc_sp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				sc_sp.position = Vector2(17, 20); sc_sp.size = Vector2(78, 72)
				sc_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
				wrap.add_child(sc_sp)

			var st_c: Dictionary = st
			var clk := Button.new()
			clk.flat = true; clk.focus_mode = Control.FOCUS_NONE
			clk.position = Vector2(6, 6); clk.size = Vector2(100, 100)
			clk.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			clk.tooltip_text = "%d-%d %s" % [ch, val, str(st.get("desc", "Stage"))]
			clk.mouse_entered.connect(func(): wrap.modulate = Color(1.14, 1.12, 1.06))
			clk.mouse_exited.connect(func(): wrap.modulate = Color.WHITE)
			clk.pressed.connect(func():
				GameData.play_sfx("click")
				_open_stage_detail_ccb(adv_type, ch, st_c)
			)
			wrap.add_child(clk)

# === AUTHENTIC STAGE DETAIL MODAL (True 1:1 CCBI AdventureStageCCB.json!) ===
func _open_stage_detail_ccb(adv_type: int, ch: int, st: Dictionary) -> void:
	v.clear_popup()
	v.popup_root.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.position = Vector2.ZERO; dim.size = Vector2(1280, 640)
	dim.color = Color(0, 0, 0, 0.56)
	v.popup_root.add_child(dim)
	var dismiss := Button.new()
	dismiss.position = Vector2.ZERO; dismiss.size = Vector2(1280, 640); dismiss.flat = true
	dismiss.pressed.connect(v.clear_popup)
	dim.add_child(dismiss)

	var res := CCBLoader.instantiate("scene/AdventureStageCCB", Vector2.ZERO)
	var ccb_root: Control = res["root"]
	ccb_root.position = Vector2(640, 320)
	var o: Dictionary = res["outlets"]
	dim.add_child(ccb_root)

	var stage_num := int(st.get("stage", 1))
	CCBLoader.set_text(o.get("altTF"), "%d-%d   %s" % [ch, stage_num, str(st.get("desc", "Stage"))])
	if o.has("altTF") and o["altTF"] is Label:
		var al: Label = o["altTF"]
		al.autowrap_mode = TextServer.AUTOWRAP_OFF
		al.size = Vector2(460, 36)
		al.add_theme_font_size_override("font_size", 24)
		al.add_theme_color_override("font_color", Color(1.0, 0.80, 0.42))

	var lbl_map := [
		["t0", "Stamina cost"],
		["t1", "Enemy formation"],
		["t2", "Stage reward"],
		["t3", "Possible reward"],
	]
	for lm in lbl_map:
		CCBLoader.set_text(o.get(lm[0]), lm[1])
		if o.has(lm[0]) and o[lm[0]] is Label:
			var tl: Label = o[lm[0]]
			tl.autowrap_mode = TextServer.AUTOWRAP_OFF
			tl.size = Vector2(180, 28)
			tl.add_theme_font_size_override("font_size", 20)
			tl.add_theme_color_override("font_color", Color(0.95, 0.86, 0.62))

	CCBLoader.set_text(o.get("energyTF"), str(int(st.get("energy", 5))))
	if o.has("energyTF") and o["energyTF"] is Label:
		o["energyTF"].add_theme_font_size_override("font_size", 22)
		o["energyTF"].add_theme_color_override("font_color", Color.WHITE)

	# Hide daily limit controls (unlimited auto-battle!)
	for hid in ["LeftTTF", "LeftValueTTF", "LeftValueMaxTTF", "resetBtn", "saodang0"]:
		if o.has(hid): o[hid].visible = false
	for shw in ["shaodaoBg", "shaodao10", "shaodang", "gotoGameBtn", "SaodangValueTTF"]:
		if o.has(shw): o[shw].visible = true
	if o.has("SaodangValueTTF") and o["SaodangValueTTF"] is Label:
		var sv: Label = o["SaodangValueTTF"]
		sv.text = "10"
		sv.size = Vector2(44, 26)
		sv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sv.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		sv.position = Vector2(260, -92)
		sv.add_theme_font_size_override("font_size", 18)
		sv.add_theme_color_override("font_color", Color(1.0, 0.90, 0.42))
		sv.z_index = 6

	# Enemy formation (up to 3 enemies)
	var e_pos := [Vector2(-140, -10), Vector2(-60, -10), Vector2(20, -10)]
	var e_parts := str(st.get("enemy", "")).split("|")
	var e_drawn := 0
	for ep in e_parts:
		if e_drawn >= 3: break
		if not ep.is_valid_int(): continue
		var er := GameData.get_role(int(ep))
		if er.is_empty(): continue
		var fi: Control = v.make_framed_icon(GameData.get_head_tex(str(er.get("xmlfile", ""))), int(er.get("quality", 2)), 64.0)
		fi.position = e_pos[e_drawn] - Vector2(32, 32)
		ccb_root.add_child(fi)
		e_drawn += 1

	# Stage reward (EXP + Silver)
	var exp_val := int(st.get("exp", 10))
	var sil_val := int(st.get("silver", 1000))
	var rw_specs := [
		[Vector2(-140, 70), GameData.ui("iicon", "exp"), 3, "x%d" % exp_val],
		[Vector2(-60, 70), GameData.ui("iicon", "silver"), 2, "x%d" % sil_val],
	]
	for rs in rw_specs:
		var fi: Control = v.make_framed_icon(rs[1], int(rs[2]), 64.0)
		fi.position = rs[0] - Vector2(32, 32)
		ccb_root.add_child(fi)
		var ql := GameData.make_outline_label(str(rs[3]), 13, Color.WHITE, 3)
		ql.position = Vector2(2, 42); ql.size = Vector2(58, 18); ql.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		fi.add_child(ql)

	# Possible reward (parsed from `<id|qty>` tokens in firstItem)
	var p_pos := [Vector2(-140, 150), Vector2(-60, 150), Vector2(20, 150)]
	var drop_ids: Array = []
	var tok_idx := 0
	for tok in str(st.get("firstItem", "")).split("<"):
		if tok_idx >= 3: break
		var cl := tok.replace(">", "").strip_edges()
		if cl.is_empty() or not cl.contains("|"): continue
		var ps := cl.split("|")
		var did := int(ps[0])
		if did <= 0: continue
		drop_ids.append(did)
		var im := GameData.get_item(did)
		var fi: Control = v.make_framed_icon(GameData.get_item_tex(str(im.get("icon", ""))), int(im.get("quality", 2)), 64.0)
		fi.position = p_pos[tok_idx] - Vector2(32, 32)
		ccb_root.add_child(fi)
		tok_idx += 1

	# Wire authentic buttons
	if o.has("closeBtn"):
		CCBLoader.bind_click(o["closeBtn"], v.clear_popup)
	var st_c: Dictionary = st
	if o.has("shaodang"):
		CCBLoader.bind_click(o["shaodang"], func():
			SaveManager.get_player()["silver"] = int(SaveManager.get_player().get("silver", 0)) + sil_val
			SaveManager.add_player_exp(exp_val)
			if not drop_ids.is_empty(): SaveManager.add_item(int(drop_ids[0]), 1)
			SaveManager.save(); v.refresh_hud()
			v.toast("Auto 1x! +%d Silver, +%d EXP" % [sil_val, exp_val])
		)
	if o.has("shaodao10"):
		CCBLoader.bind_click(o["shaodao10"], func():
			SaveManager.get_player()["silver"] = int(SaveManager.get_player().get("silver", 0)) + sil_val * 10
			SaveManager.add_player_exp(exp_val * 10)
			SaveManager.add_item(6011, 5)
			for did in drop_ids: SaveManager.add_item(int(did), 1)
			SaveManager.save(); v.refresh_hud()
			v.toast("Auto 10x! +%d Silver, +%d EXP & +5 Refining Stone" % [sil_val * 10, exp_val * 10])
		)
	if o.has("gotoGameBtn"):
		CCBLoader.bind_click(o["gotoGameBtn"], func():
			v.clear_popup()
			_start_stage_battle(st_c)
		)

func _start_stage_battle(st: Dictionary) -> void:
	var enemies: Array = []
	var lv_parts := str(st.get("level", "1")).split("|")
	var e_parts := str(st.get("enemy", "100|101")).split("|")
	var ch := int(st.get("chapter", 1))
	for i in range(e_parts.size()):
		var eid := int(e_parts[i])
		var raw_lv := int(lv_parts[mini(i, lv_parts.size() - 1)])
		var elv := maxi(1, raw_lv if raw_lv > 0 else (ch * 5))
		if eid > 0: enemies.append({"id": eid, "lv": elv, "qlv": 0})
	v.start_animated_battle("Story %s-%s" % [str(st.get("chapter", 1)), str(st.get("stage", 1))], enemies, {"silver": int(st.get("silver", 2000)), "exp": int(st.get("exp", 30)), "rxp": int(st.get("rxp", 60))}, str(st.get("bg", "shulin")))
