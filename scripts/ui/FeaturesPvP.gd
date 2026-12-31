extends RefCounted
## FeaturesPvP — 1:1 Full-Screen Arena, Battleground (Podiums + Bracket Scroll),
## Kage & Shadow Halls (Pedestals), Senior/God Pagoda Towers, Tailed Beast Invasion, School, Mail

const BanditSlotMachine := preload("res://scripts/ui/BanditSlotMachine.gd")

var v: Node

var _school_hero_key: String = ""
var _altar_beast_idx: int = 0

func _init(village: Node) -> void:
	v = village

func _ensure_school_hero() -> Dictionary:
	var entries: Array = v.get_sorted_heroes()
	if (_school_hero_key.is_empty() or not SaveManager.get_heros().has(_school_hero_key)) and not entries.is_empty():
		_school_hero_key = entries[0]["key"]
	return SaveManager.get_heros().get(_school_hero_key, {})

func _find_ccb_child_by_var(root: Node, var_name: String) -> Node:
	return root.find_child(var_name, true, false)

func _open_arena_rank_popup(my_rank: int) -> void:
	var box: Control = v.open_popup_box(Vector2(680, 480))
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 8); box.add_child(vb)
	var hdr := NinePatchRect.new()
	hdr.texture = GameData.ui("iRGB32", "RGB_FF_08")
	hdr.patch_margin_left = 10; hdr.patch_margin_right = 10; hdr.patch_margin_top = 8; hdr.patch_margin_bottom = 8
	hdr.self_modulate = Color(0.84, 0.44, 0.12); hdr.custom_minimum_size = Vector2(0, 38)
	var ht := GameData.make_outline_label("Arena Top Ranking", 20, Color.WHITE, 3, Color(0.32, 0.14, 0.04))
	ht.set_anchors_preset(Control.PRESET_FULL_RECT); ht.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; ht.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hdr.add_child(ht); vb.add_child(hdr)
	var scr := ScrollContainer.new(); scr.size_flags_vertical = Control.SIZE_EXPAND_FILL; vb.add_child(scr)
	var lst := VBoxContainer.new(); lst.size_flags_horizontal = Control.SIZE_EXPAND_FILL; lst.add_theme_constant_override("separation", 6); scr.add_child(lst)
	var top_names := ["PrimeNaruto", "BaryonKing", "IsshikiLord", "MadaraSixPath", "SasukeRinne", "DaemonEX", "KawakiKarma", "BorutoTS", "KaguyaMoon", "MinatoFlash"]
	var my_name := str(SaveManager.get_player().get("name", "Player"))
	var my_cp := SaveManager.get_total_cp()
	for i in range(10):
		var rk := i + 1
		var is_me := (rk == my_rank)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", GameData.make_9patch("iRGB32", "huangse_03" if is_me else "RGB_FF_01", 10.0, 10.0, 6.0))
		var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 12)
		var rl := GameData.make_outline_label("#%d" % rk, 18, Color(1.0, 0.86, 0.25) if rk <= 3 else Color.WHITE, 3); rl.custom_minimum_size = Vector2(46, 0); row.add_child(rl)
		var nl := Label.new(); nl.text = my_name + " (You)" if is_me else top_names[i]; nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nl.add_theme_font_size_override("font_size", 15); nl.add_theme_color_override("font_color", Color(0.24, 0.14, 0.06)); row.add_child(nl)
		var cpl := Label.new(); cpl.text = "CP %d" % (my_cp if is_me else (150000 - i * 4800))
		cpl.add_theme_font_size_override("font_size", 14); cpl.add_theme_color_override("font_color", Color(0.72, 0.32, 0.08)); row.add_child(cpl)
		card.add_child(row); lst.add_child(card)
	var foot := Label.new(); foot.text = "Your Current Rank: #%d  •  CP: %d" % [my_rank, my_cp]
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.add_theme_font_size_override("font_size", 15); foot.add_theme_color_override("font_color", Color(0.28, 0.16, 0.06)); vb.add_child(foot)

func _open_arena_log_popup() -> void:
	var box: Control = v.open_popup_box(Vector2(700, 440))
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 8); box.add_child(vb)
	var hdr := NinePatchRect.new()
	hdr.texture = GameData.ui("iRGB32", "RGB_FF_08")
	hdr.patch_margin_left = 10; hdr.patch_margin_right = 10; hdr.patch_margin_top = 8; hdr.patch_margin_bottom = 8
	hdr.self_modulate = Color(0.76, 0.40, 0.12); hdr.custom_minimum_size = Vector2(0, 38)
	var ht := GameData.make_outline_label("Arena Combat Log", 20, Color.WHITE, 3, Color(0.32, 0.14, 0.04))
	ht.set_anchors_preset(Control.PRESET_FULL_RECT); ht.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; ht.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hdr.add_child(ht); vb.add_child(hdr)
	var logs: Array = SaveManager.state.get("arena", {}).get("logs", [])
	var scr := ScrollContainer.new(); scr.size_flags_vertical = Control.SIZE_EXPAND_FILL; vb.add_child(scr)
	var lst := VBoxContainer.new(); lst.size_flags_horizontal = Control.SIZE_EXPAND_FILL; lst.add_theme_constant_override("separation", 6); scr.add_child(lst)
	if logs.is_empty():
		var empty := Label.new(); empty.text = "No battles recorded yet. Challenge an opponent in the Arena!"
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.add_theme_font_size_override("font_size", 15); empty.add_theme_color_override("font_color", Color(0.36, 0.24, 0.14)); lst.add_child(empty)
	else:
		for entry in logs:
			var card := PanelContainer.new()
			card.add_theme_stylebox_override("panel", GameData.make_9patch("iRGB32", "RGB_FF_01", 10.0, 10.0, 6.0))
			var ll := Label.new(); ll.text = str(entry)
			ll.add_theme_font_size_override("font_size", 14); ll.add_theme_color_override("font_color", Color(0.18, 0.42, 0.18))
			card.add_child(ll); lst.add_child(card)

# === FULL-SCREEN ARENA (True 1:1 CCBI JingJiChangScene.json!) ===
func open_arena() -> void:
	v.pages.enter(Pages.MAIN, "7", func(): open_arena())
	var ar: Dictionary = SaveManager.state["arena"]
	var res: Dictionary = v.open_ccbi_scene("scene/JingJiChangScene", Vector2(1280, 640), Vector2.ZERO)
	var root: Control = res["root"]
	var o: Dictionary = res["outlets"]
	if o.has("closeBtn"): CCBLoader.bind_click(o["closeBtn"], v.close_all_overlays)
	if o.has("bg") and o["bg"] is TextureRect:
		o["bg"].stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		o["bg"].position = Vector2.ZERO
		o["bg"].size = Vector2(1280, 640)
	if o.has("helpBtn"): CCBLoader.bind_click(o["helpBtn"], func(): v.pages.help_top())
	if o.has("paihangbang"): CCBLoader.bind_click(o["paihangbang"], func(): _open_arena_rank_popup(int(ar.get("index", 12))))
	if o.has("zhandoujilu"): CCBLoader.bind_click(o["zhandoujilu"], func(): _open_arena_log_popup())
	if o.has("jingjishop"): CCBLoader.bind_click(o["jingjishop"], func(): _open_arena_market_popup())
	if o.has("jiaBtn"):
		CCBLoader.bind_click(o["jiaBtn"], func():
			ar["tickets"] = int(ar.get("tickets", 0)) + 5; SaveManager.save()
			v.toast("Added +5 Arena tries!"); open_arena()
		)

	CCBLoader.set_text(o.get("myPaimingTF"), "My ranking: %d" % int(ar.get("index", 12)))
	if o.has("myPaimingTF") and o["myPaimingTF"] is Label:
		o["myPaimingTF"].size = Vector2(220, 28)
		o["myPaimingTF"].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		o["myPaimingTF"].position.x = -110
		o["myPaimingTF"].add_theme_color_override("font_color", Color(0.20, 0.14, 0.08))
	CCBLoader.set_text(o.get("lab_arenapoint"), str(int(SaveManager.get_player().get("arenapoint", 0))))
	if o.has("lab_arenapoint") and o["lab_arenapoint"] is Label:
		o["lab_arenapoint"].add_theme_color_override("font_color", Color(0.20, 0.14, 0.08))
	CCBLoader.set_text(o.get("t0"), "Challenge tries:")
	if o.has("t0") and o["t0"] is Label:
		o["t0"].size = Vector2(180, 28)
		o["t0"].horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		o["t0"].position = Vector2(-148, -54)
		o["t0"].add_theme_font_size_override("font_size", 17)
		o["t0"].add_theme_color_override("font_color", Color(0.20, 0.14, 0.08))
	CCBLoader.set_text(o.get("numTF"), "%d/10" % int(ar.get("tickets", 10)))
	if o.has("numTF") and o["numTF"] is Label:
		o["numTF"].size = Vector2(68, 28)
		o["numTF"].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		o["numTF"].position = Vector2(38, -54)
		o["numTF"].add_theme_font_size_override("font_size", 18)
		o["numTF"].add_theme_color_override("font_color", Color(0.82, 0.34, 0.08))

	# 5 LIVE ChibiArmature Opponents across the arena floor (above tiaozhanContainer!)
	var names := ["KakashiHatake", "SasukeUchiha", "ItachiAnbu", "MinatoNamikaze", "MadaraUchiha"]
	var rids := [17, 27, 105, 154, 173]
	var lv_base := maxi(10, int(SaveManager.get_player().get("lv", 70)) - 5)
	var xs := [257.0, 448.0, 640.0, 832.0, 1023.0]
	for i in range(5):
		var target_rank := maxi(1, int(ar.get("index", 12)) - (5 - i))
		var role := GameData.get_role(rids[i])
		var lvl := GameData.make_outline_label("Lv. %d" % (lv_base + i), 17, Color(1.0, 0.90, 0.42), 4)
		lvl.position = Vector2(xs[i] - 50, 180); lvl.size = Vector2(100, 26); lvl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lvl.z_index = 20
		root.add_child(lvl)

		var arm := ChibiArmature.new(); arm.position = Vector2(xs[i], 388); arm.z_index = 5
		arm.setup(str(role.get("xmlfile", "mingren")), 1 if i < 2 else -1, 1.02, "daiji"); root.add_child(arm)

		var nml := GameData.make_outline_label(names[i], 16, Color(0.55, 0.92, 1.0), 4)
		nml.position = Vector2(xs[i] - 88, 404); nml.size = Vector2(176, 26); nml.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; root.add_child(nml)

		var idx_c := i; var rk_c := target_rank
		var cb: Button = GameData.make_sprite_btn("white", "Ranking %d" % target_rank, func():
			if int(ar.get("tickets", 0)) <= 0: v.toast("No Arena tickets left!"); return
			ar["tickets"] = int(ar["tickets"]) - 1; ar["index"] = mini(int(ar["index"]), rk_c)
			var pts := 15 + idx_c * 5
			SaveManager.get_player()["arenapoint"] = int(SaveManager.get_player().get("arenapoint", 0)) + pts
			if not ar.has("logs") or not (ar["logs"] is Array): ar["logs"] = []
			ar["logs"].push_front("Challenged %s (Rank #%d) — +%d Arena Pts" % [names[idx_c], rk_c, pts])
			if ar["logs"].size() > 15: ar["logs"].resize(15)
			SaveManager.save()
			v.start_animated_battle("Arena vs %s" % names[idx_c], [{"id": rids[idx_c], "lv": lv_base + idx_c, "qlv": 2}], {"silver": 5000, "exp": 45}, "jingjichangbg", func(_win: bool): open_arena())
		, Vector2(142, 36), 14)
		cb.position = Vector2(xs[i] - 71, 436); root.add_child(cb)

		var rw_row := HBoxContainer.new(); rw_row.position = Vector2(xs[i] - 32, 476); rw_row.add_theme_constant_override("separation", 6)
		var ai := TextureRect.new(); ai.texture = GameData.ui("iicon", "arenapoint"); ai.custom_minimum_size = Vector2(24, 24); ai.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rw_row.add_child(ai)
		rw_row.add_child(GameData.make_outline_label(str(15 + i * 5), 16, Color.WHITE, 3))
		root.add_child(rw_row)

func _open_arena_market_popup() -> void:
	var box: Control = v.open_popup_box(Vector2(900, 490))
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 8); box.add_child(vb)
	var hdr := NinePatchRect.new()
	hdr.texture = GameData.ui("iRGB32", "RGB_FF_08")
	hdr.patch_margin_left = 10; hdr.patch_margin_right = 10; hdr.patch_margin_top = 8; hdr.patch_margin_bottom = 8
	hdr.self_modulate = Color(0.84, 0.42, 0.12); hdr.custom_minimum_size = Vector2(0, 38)
	var ht := GameData.make_outline_label("Arena Market", 20, Color.WHITE, 3, Color(0.32, 0.14, 0.04))
	ht.set_anchors_preset(Control.PRESET_FULL_RECT); ht.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; ht.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hdr.add_child(ht); vb.add_child(hdr)
	var pts_l := Label.new(); pts_l.text = "Available Arena Points: %d" % int(SaveManager.get_player().get("arenapoint", 0))
	pts_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pts_l.add_theme_font_size_override("font_size", 15); pts_l.add_theme_color_override("font_color", Color(0.68, 0.28, 0.06))
	vb.add_child(pts_l)
	var stock := [
		[6011, 10, 50], [6026, 5, 180], [5062, 5, 120], [5063, 5, 220],
		[5064, 5, 350], [5423, 2, 160], [5428, 1, 300], [6025, 1, 200],
	]
	var scr := ScrollContainer.new(); scr.size_flags_vertical = Control.SIZE_EXPAND_FILL; vb.add_child(scr)
	var grid := GridContainer.new(); grid.columns = 4; grid.add_theme_constant_override("h_separation", 12); grid.add_theme_constant_override("v_separation", 12); scr.add_child(grid)
	for st in stock:
		var iid := int(st[0]); var qty := int(st[1]); var cost := int(st[2])
		var meta := GameData.get_item(iid); var q := int(meta.get("quality", 4))
		var card := PanelContainer.new(); card.custom_minimum_size = Vector2(202, 152)
		card.add_theme_stylebox_override("panel", GameData.make_9patch("iRGB32", "RGB_FF_01", 12.0, 8.0, 8.0))
		var cvb := VBoxContainer.new(); cvb.alignment = BoxContainer.ALIGNMENT_CENTER; cvb.add_theme_constant_override("separation", 4); card.add_child(cvb)
		var ic: Control = v.make_framed_icon(GameData.get_item_tex(str(meta.get("icon", ""))), q, 50.0)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; cvb.add_child(ic)
		var nm := Label.new(); nm.text = "%s x%d" % [str(meta.get("alt", "Item #%d" % iid)), qty]
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; nm.clip_text = true
		nm.add_theme_font_size_override("font_size", 12); nm.add_theme_color_override("font_color", Color(0.24, 0.14, 0.06)); cvb.add_child(nm)
		var b := GameData.make_sprite_btn("orange", "%d Pts" % cost, func():
			v.toast(SaveManager.buy_arena_market_item(iid, qty, cost))
			v.refresh_hud()
			_open_arena_market_popup()
		, Vector2(120, 32), 13)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; cvb.add_child(b)
		grid.add_child(card)

func _open_battleground_rank_popup() -> void:
	var rg: Dictionary = SaveManager.state["ring"]
	var dan := clampi(int(rg.get("dan", 1)), 1, 6)
	var dan_names := ["", "GENIN", "CHUUNIN", "JOUNIN", "ANBU", "SANNIN", "HOKAGE"]
	var box: Control = v.open_popup_box(Vector2(660, 440))
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 8); box.add_child(vb)
	var hdr := NinePatchRect.new()
	hdr.texture = GameData.ui("iRGB32", "RGB_FF_08")
	hdr.patch_margin_left = 10; hdr.patch_margin_right = 10; hdr.patch_margin_top = 8; hdr.patch_margin_bottom = 8
	hdr.self_modulate = Color(0.76, 0.44, 0.12); hdr.custom_minimum_size = Vector2(0, 38)
	var ht := GameData.make_outline_label("Battleground Dan Tiers", 20, Color.WHITE, 3, Color(0.32, 0.14, 0.04))
	ht.set_anchors_preset(Control.PRESET_FULL_RECT); ht.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; ht.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hdr.add_child(ht); vb.add_child(hdr)
	var cur_l := Label.new(); cur_l.text = "Your Dan: %s   •   Battle Points: %d" % [dan_names[dan], int(rg.get("score", 1000))]
	cur_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cur_l.add_theme_font_size_override("font_size", 15); cur_l.add_theme_color_override("font_color", Color(0.28, 0.16, 0.06)); vb.add_child(cur_l)
	for di in range(1, 7):
		var is_me := (di == dan)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", GameData.make_9patch("iRGB32", "huangse_03" if is_me else "RGB_FF_01", 10.0, 12.0, 6.0))
		var row := HBoxContainer.new()
		var tl := Label.new(); tl.text = "%s%s" % [dan_names[di], "  [CURRENT]" if is_me else ""]
		tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tl.add_theme_font_size_override("font_size", 14); tl.add_theme_color_override("font_color", Color(0.22, 0.14, 0.06)); row.add_child(tl)
		var rwl := Label.new(); rwl.text = "Daily: %d Silver • %dg • %d Ref. Stones" % [di * 15000, di * 80, di * 5]
		rwl.add_theme_font_size_override("font_size", 12); rwl.add_theme_color_override("font_color", Color(0.16, 0.48, 0.18)); row.add_child(rwl)
		card.add_child(row); vb.add_child(card)
	var claim_b := GameData.make_sprite_btn("gold", "Claim Daily Reward", func():
		v.toast(SaveManager.claim_battleground_daily()); v.refresh_hud(); _open_battleground_rank_popup()
	, Vector2(220, 42), 15)
	claim_b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; vb.add_child(claim_b)

# === FULL-SCREEN BATTLEGROUND (True 1:1 CCBI AreaScene.json!) ===
func open_battleground(tier_idx: int = 5) -> void:
	v.pages.enter(Pages.MAIN, "14", func(): open_battleground(tier_idx))
	var rg: Dictionary = SaveManager.state["ring"]
	var dan := clampi(int(rg.get("dan", 1)), 1, 6)
	var dan_names := ["", "GENIN", "CHUUNIN", "JOUNIN", "ANBU", "SANNIN", "HOKAGE"]
	var tier_labels := ["1-29", "30-39", "40-49", "50-59", "60-79", "80-99"]
	var res: Dictionary = v.open_ccbi_scene("scene/AreaScene", Vector2(1280, 640), Vector2.ZERO)
	var o: Dictionary = res["outlets"]
	if o.has("closeBtn"): CCBLoader.bind_click(o["closeBtn"], v.close_all_overlays)
	if o.has("bg") and o["bg"] is TextureRect:
		o["bg"].stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		o["bg"].position = Vector2.ZERO
		o["bg"].size = Vector2(1280, 640)
	if o.has("helpBtn"): CCBLoader.bind_click(o["helpBtn"], func(): v.pages.help_top())
	if o.has("rank1Btn"): CCBLoader.bind_click(o["rank1Btn"], func(): _open_battleground_rank_popup())
	if o.has("jiaBtn"):
		CCBLoader.bind_click(o["jiaBtn"], func():
			rg["tickets"] = int(rg.get("tickets", 0)) + 5; SaveManager.save()
			v.toast("Added +5 Battleground tries!"); open_battleground(tier_idx)
		)

	# Bind 6 bracket buttons & selection highlights
	for bi in range(1, 7):
		var is_sel := (bi == tier_idx)
		if o.has("select%d" % bi): o["select%d" % bi].visible = is_sel
		if o.has("tabText%d" % bi) and o["tabText%d" % bi] is Label:
			var tl: Label = o["tabText%d" % bi]
			tl.add_theme_color_override("font_color", Color(0.24, 0.12, 0.04))
			tl.add_theme_font_size_override("font_size", 16)
		if o.has("rankBtn%d" % bi):
			var ti := bi
			CCBLoader.bind_click(o["rankBtn%d" % bi], func(): open_battleground(ti))
	if o.has("curRank"):
		CCBLoader.set_text(o["curRank"], tier_labels[clampi(tier_idx - 1, 0, 5)])
		if o["curRank"] is Label:
			o["curRank"].add_theme_color_override("font_color", Color(0.24, 0.12, 0.04))
			o["curRank"].add_theme_font_size_override("font_size", 20)

	# 3 Live ChibiArmature Bots standing cleanly on roleBody1/2/3 podiums!
	var bot_specs := [
		[1, 173, "MadaraBot", 76],
		[2, 27,  "SasukeBot", 72],
		[3, 208, "BorutoBot", 70],
	]
	for bs in bot_specs:
		var bi := int(bs[0])
		var body_n: Control = o.get("roleBody%d" % bi)
		var r := GameData.get_role(int(bs[1]))
		if body_n:
			var arm := ChibiArmature.new()
			arm.position = Vector2(body_n.size.x * 0.5, body_n.size.y * 0.62)
			arm.setup(str(r.get("xmlfile", "mingren")), 1, 0.96, "daiji")
			body_n.add_child(arm)
		if o.has("roleName%d" % bi):
			CCBLoader.set_text(o["roleName%d" % bi], str(bs[2]))
		if o.has("roleLv%d" % bi):
			CCBLoader.set_text(o["roleLv%d" % bi], "Lv.%d" % int(bs[3]))

	# Populate right player card outlets (`myHead`, `myName`, `myPoint`, `myRank`, `numTF`)
	var pl := SaveManager.get_player()
	var mars := SaveManager.get_deploy_keys()
	var lead_h: Dictionary = SaveManager.get_heros().get(GameData.hkey(mars[0]), {"id": 17}) if not mars.is_empty() else {"id": 17}
	if o.has("myHead"):
		var phd: Control = v.make_framed_icon(GameData.get_head_tex(GameData.get_hero_display_xml(lead_h)), 8, 76.0)
		phd.position = Vector2(-38, -38)
		o["myHead"].add_child(phd)
	var my_rank_lbl_holder = o.get("myarenpoint")
	if my_rank_lbl_holder is Node:
		for ch in my_rank_lbl_holder.get_children():
			if ch is Label and ch.text.strip_edges() == "MyRank":
				ch.text = "Tier: %s" % dan_names[dan]
				ch.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42))
	CCBLoader.set_text(o.get("myName"), str(pl.get("name", "Player")))
	if o.has("myName") and o["myName"] is Label:
		o["myName"].position = Vector2(-110, -116)
		o["myName"].size = Vector2(220, 28)
		o["myName"].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		o["myName"].add_theme_color_override("font_color", Color(1.0, 0.90, 0.36))
	CCBLoader.set_text(o.get("myPoint"), str(int(rg.get("score", 1000))))
	if o.has("myPoint") and o["myPoint"] is Label:
		o["myPoint"].add_theme_color_override("font_color", Color.WHITE)
	CCBLoader.set_text(o.get("myRank"), "#%d (%s)" % [maxi(1, int(rg.get("index", 1))), dan_names[dan]])
	if o.has("myRank") and o["myRank"] is Label:
		o["myRank"].add_theme_color_override("font_color", Color(1.0, 0.80, 0.25))
	CCBLoader.set_text(o.get("numTF"), "%d" % int(rg.get("tickets", 10)))

	# Bind exact `goBtn` (CHALLENGE NOW!)
	if o.has("goBtn"):
		CCBLoader.bind_click(o["goBtn"], func():
			var pool := [17, 27, 105, 144, 148, 154, 155, 159, 173]
			var enemies: Array = []
			var lv := maxi(10, int(pl.get("lv", 50)) - 6 + dan * 2)
			for idx in range(3): enemies.append({"id": pool[(randi() + idx * 3) % pool.size()], "lv": lv, "qlv": dan})
			rg["score"] = int(rg.get("score", 1000)) + 30
			rg["dan"] = mini(6, 1 + int((int(rg["score"]) - 1000) / 150))
			SaveManager.add_item(5073, 10); SaveManager.save()
			v.start_animated_battle("Battleground vs Bot Squad", enemies, {"silver": 8000, "exp": 60}, "jingjichangbg", func(_win: bool): open_battleground(tier_idx))
		)

# === FULL-SCREEN KAGE & SHADOW NINJA HALLS (True 1:1 CCBI RenYingTangNewScene / RenYingTangScene!) ===
func open_halls(is_kage: bool = true) -> void:
	v.pages.enter(Pages.MAIN, "15" if is_kage else "12", func(): open_halls(is_kage))
	var key := "newRecInfo" if is_kage else "recInfo"
	var info: Dictionary = SaveManager.state[key]
	var bosses := GameData.recruits.filter(func(r): return int(r.get("type", 1)) == (2 if is_kage else 1))
	var idx := clampi(int(info.get("idx", 0)), 0, maxi(0, bosses.size() - 1))
	var res: Dictionary = v.open_ccbi_scene("scene/RenYingTangNewScene" if is_kage else "scene/RenYingTangScene", Vector2(1280, 640), Vector2.ZERO)
	var root: Control = res["root"]
	var o: Dictionary = res["outlets"]
	if o.has("closeBtn"):
		o["closeBtn"].z_index = 12
		CCBLoader.bind_click(o["closeBtn"], v.close_all_overlays)
	if o.has("bg") and o["bg"] is TextureRect:
		o["bg"].stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		o["bg"].position = Vector2.ZERO
		o["bg"].size = Vector2(1280, 640)
	# Hide bulky red curtains so all 6 boss names/ranks/levels and shrine art shine cleanly with zero seam
	if o.has("menlian0") and o["menlian0"] is Control:
		o["menlian0"].visible = false
	if o.has("menlian1") and o["menlian1"] is Control:
		o["menlian1"].visible = false
	if o.has("helpBtn"):
		o["helpBtn"].z_index = 12
		CCBLoader.bind_click(o["helpBtn"], func(): v.pages.help_top())
	if o.has("leftMC"):
		o["leftMC"].z_index = 10
		CCBLoader.bind_click(o["leftMC"], func():
			info["idx"] = maxi(0, idx - 1); SaveManager.save(); open_halls(is_kage)
		)
	if o.has("rightMC"):
		o["rightMC"].z_index = 10
		CCBLoader.bind_click(o["rightMC"], func():
			info["idx"] = mini(maxi(0, bosses.size() - 1), idx + 1); SaveManager.save(); open_halls(is_kage)
		)
	if o.has("sclMC"):
		var ratio := float(idx + 1) / float(maxi(1, bosses.size()))
		o["sclMC"].size.x = 840.0 * clampf(ratio, 0.04, 1.0)
	CCBLoader.set_text(o.get("lvTF"), "Lv.%d" % int(SaveManager.get_player().get("lv", 75)))

	# 6 Gold Pedestals (`taizi.png`) across shrine floor with live ChibiArmature bosses!
	var xs := [105.0, 290.0, 475.0, 660.0, 845.0, 1030.0]
	for si in range(mini(6, bosses.size())):
		var bi := mini(bosses.size() - 1, idx + si)
		var b: Dictionary = bosses[bi]
		var rid := int(b.get("id", 99))
		var role := GameData.get_role(rid)
		var is_cur := si == 0
		var ped_t := GameData.ui("iicon", "taizi")
		if ped_t:
			var pt := TextureRect.new(); pt.texture = ped_t; pt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pt.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; pt.position = Vector2(xs[si] - 78, 405); pt.size = Vector2(156, 76)
			root.add_child(pt)
		var arm := ChibiArmature.new(); arm.position = Vector2(xs[si], 432)
		arm.setup(str(role.get("xmlfile", "mingren")), 1, 0.94, "daiji")
		if not is_cur: arm.modulate = Color(0.55, 0.55, 0.58)
		root.add_child(arm)

		var gl := GameData.make_outline_label("%s\n%s\nLv.%d" % [GameData.get_rank_label(int(role.get("quality", 6))), str(role.get("alt", "Boss")), int(b.get("level", 40))], 15, Color(1.0, 0.90, 0.42), 4)
		gl.position = Vector2(xs[si] - 85, 186); gl.size = Vector2(170, 72); gl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; root.add_child(gl)

		if not is_cur:
			var b_nm := str(role.get("alt", "Boss"))
			var b_rk := GameData.get_rank_label(int(role.get("quality", 6)))
			var b_lv := int(b.get("level", 40))
			var b_req := int(b.get("needLv", 1))
			var pbtn := Button.new(); pbtn.position = Vector2(xs[si] - 58, 300); pbtn.size = Vector2(116, 150); pbtn.flat = true
			pbtn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			pbtn.pressed.connect(func(): v.toast("%s (%s, Lv.%d) — Need Village Lv.%d to recruit" % [b_nm, b_rk, b_lv, b_req]))
			root.add_child(pbtn)

		if is_cur:
			var b_lv_c := int(b.get("level", 40))
			var b_nm_c := str(role.get("alt", "Boss"))
			var cb := GameData.make_tex_btn(GameData.ui("ibutton", "tiaozhan"), Vector2(126, 36), func():
				v.start_animated_battle(
					"%s — %s" % ["Kage Hall" if is_kage else "Shadow Hall", b_nm_c],
					[{"id": rid, "lv": b_lv_c, "qlv": 2 if is_kage else 0}],
					{"silver": 5000 if is_kage else 2500, "exp": 40},
					"renyingtangnew" if is_kage else "renyingtang",
					func(win: bool):
						if win:
							info["progress"] = mini(100, int(info.get("progress", 0)) + 50)
							SaveManager.save()
							v.toast("Victory! %s Progress: %d%%" % [b_nm_c, int(info["progress"])])
						else:
							v.toast("Defeated by %s! Train stronger and retry." % b_nm_c)
						open_halls(is_kage)
				)
			)
			cb.position = Vector2(xs[si] - 63, 486); cb.size = Vector2(126, 36); root.add_child(cb)

			var pb_d := GameData.make_tex_bar(100.0, float(info.get("progress", 0)), Vector2(126, 20), "lvse")
			var pb_root: Control = pb_d["root"]
			pb_root.position = Vector2(xs[si] - 63, 526); root.add_child(pb_root)
			var pct_l := GameData.make_outline_label("%d%%" % int(info.get("progress", 0)), 12, Color.WHITE, 3)
			pct_l.position = Vector2(xs[si] - 63, 526); pct_l.size = Vector2(126, 20)
			pct_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; pct_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			root.add_child(pct_l)

			if int(info.get("progress", 0)) >= 100:
				var rec := GameData.make_tex_btn(GameData.ui("ibutton", "zhaomu"), Vector2(126, 36), func():
					SaveManager.add_hero(rid); info["progress"] = 0; info["idx"] = idx + 1; SaveManager.save()
					v.open_gain_ninja_popup(rid, func(): open_halls(is_kage))
				)
				rec.position = Vector2(xs[si] - 63, 552); rec.size = Vector2(126, 36); root.add_child(rec)

# === FULL-SCREEN PAGODA TOWERS (True 1:1 CCBI ExamScene / NewExamScene!) ===
func open_towers(is_new: bool = false) -> void:
	v.pages.enter(Pages.MAIN, "16" if is_new else "9", func(): open_towers(is_new))
	var key := "newexam" if is_new else "exam"
	var obj: Dictionary = SaveManager.state[key]
	var floor_num := maxi(0, int(obj.get("currPass", 0)))
	var res: Dictionary = v.open_ccbi_scene("scene/NewExamScene" if is_new else "scene/ExamScene", Vector2(1280, 640), Vector2.ZERO)
	var root: Control = res["root"]
	var o: Dictionary = res["outlets"]

	# Background sky color for sidebars behind pagoda rooms
	var sky := ColorRect.new()
	sky.position = Vector2.ZERO; sky.size = Vector2(1280, 640)
	sky.color = Color(0.28, 0.34, 0.48) if is_new else Color(0.45, 0.74, 0.80)
	sky.z_index = -2; sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(sky); root.move_child(sky, 0)

	# Hide record overlay by default
	if o.has("record"): o["record"].visible = false

	# Ensure close/help buttons stay on top
	if o.has("close_b"):
		o["close_b"].z_index = 20
		CCBLoader.bind_click(o["close_b"], v.close_all_overlays)
	if o.has("helpBtn"):
		o["helpBtn"].z_index = 20
		CCBLoader.bind_click(o["helpBtn"], func(): v.pages.help_top())

	# Populate stacked room floor badges c0..c5 if present
	for ci in range(6):
		var cn = o.get("c%d" % ci)
		if cn is Node:
			var tfn: Node = cn.find_child("tf", true, false)
			if tfn is Label:
				tfn.text = str(maxi(1, floor_num + ci - 1))

	# Live lead hero ChibiArmature on the active stairs
	var mars := SaveManager.get_deploy_keys()
	var lead_h: Dictionary = SaveManager.get_heros().get(GameData.hkey(mars[0]), {"id": 17}) if not mars.is_empty() else {"id": 17}
	var at_left := (floor_num % 2) == 0
	var arm := ChibiArmature.new()
	arm.position = Vector2(360 if at_left else 520, 505)
	arm.z_index = 6
	arm.setup(GameData.get_hero_display_xml(lead_h), 1 if at_left else -1, 1.0, "paobu")
	root.add_child(arm)

	# Text.json exact English labels
	CCBLoader.set_text(o.get("letNumTF"), "Remaining trials today:")
	if o.has("letNumTF") and o["letNumTF"] is Label:
		o["letNumTF"].size = Vector2(210, 26)
		o["letNumTF"].add_theme_font_size_override("font_size", 15)
		o["letNumTF"].add_theme_color_override("font_color", Color(0.24, 0.14, 0.06))
	CCBLoader.set_text(o.get("leftNum"), "∞")
	if o.has("leftNum") and o["leftNum"] is Label:
		o["leftNum"].add_theme_font_size_override("font_size", 20)
		o["leftNum"].add_theme_color_override("font_color", Color(0.84, 0.34, 0.08))
	CCBLoader.set_text(o.get("inTF0"), "Enter")
	CCBLoader.set_text(o.get("xycTF"), "Next Floor")
	CCBLoader.set_text(o.get("kszdTF"), "Fast Battle")
	CCBLoader.set_text(o.get("ljlkTF"), "Quit")
	CCBLoader.set_text(o.get("zslkTF"), "Leave")
	CCBLoader.set_text(o.get("quedingTF"), "OK")
	for lk in ["inTF0", "xycTF", "kszdTF", "ljlkTF", "zslkTF", "quedingTF"]:
		if o.has(lk) and o[lk] is Label:
			o[lk].add_theme_color_override("font_color", Color(0.24, 0.14, 0.06))
			o[lk].add_theme_font_size_override("font_size", 12)
			o[lk].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			o[lk].vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			var p_btn = o[lk].get_parent()
			if p_btn is Control:
				o[lk].position = Vector2.ZERO
				o[lk].size = p_btn.size

	# Reward info labels
	if is_new:
		CCBLoader.set_text(o.get("lab_reward1"), "Obtain a Platinum Box every 10 Floor")
		if o.has("lab_reward1") and o["lab_reward1"] is Label:
			o["lab_reward1"].size = Vector2(320, 26)
			o["lab_reward1"].add_theme_color_override("font_color", Color.WHITE)
	else:
		CCBLoader.set_text(o.get("lab_reward1"), "40/60/80/100/120 Floor")
		CCBLoader.set_text(o.get("lab_reward2"), "20/50/70/90/110 Floor")
		CCBLoader.set_text(o.get("lab_reward3"), "10/30 Floor")
		for rk in ["lab_reward1", "lab_reward2", "lab_reward3"]:
			if o.has(rk) and o[rk] is Label:
				o[rk].size = Vector2(260, 24)
				o[rk].add_theme_color_override("font_color", Color.WHITE)

	# Crisp RGB_FF_05 battle log card placed cleanly in right blue area BELOW Remaining trials bar & ABOVE rewards
	var log_card := PanelContainer.new()
	log_card.position = Vector2(832, 134)
	log_card.size = Vector2(420, 224)
	log_card.z_index = 12
	log_card.add_theme_stylebox_override("panel", GameData.make_9patch("iRGB32", "RGB_FF_05", 16.0, 14.0, 12.0))
	var lvb := VBoxContainer.new(); lvb.add_theme_constant_override("separation", 8); log_card.add_child(lvb)
	var tt := Label.new()
	tt.text = "%s — Floor %d / 150" % ["God Shinobi Tower" if is_new else "Senior Ninja Trial", floor_num]
	tt.add_theme_font_size_override("font_size", 17); tt.add_theme_color_override("font_color", Color(0.28, 0.14, 0.06))
	lvb.add_child(tt)
	for step_off in range(mini(5, maxi(1, floor_num))):
		var ff := maxi(1, floor_num - step_off)
		var rw_txt := "WIN • Floor %d — %d Silver%s" % [ff, 2000 + ff * 20, " + Platinum Box!" if (is_new and ff % 10 == 0) else (" + Chest!" if ff % 10 == 0 else "")]
		var rlbl := Label.new(); rlbl.text = rw_txt
		rlbl.add_theme_font_size_override("font_size", 13); rlbl.add_theme_color_override("font_color", Color(0.16, 0.50, 0.20))
		lvb.add_child(rlbl)
	var best_l := Label.new(); best_l.text = "Best Record: Floor %d" % int(obj.get("bestPass", floor_num))
	best_l.add_theme_font_size_override("font_size", 13); best_l.add_theme_color_override("font_color", Color(0.45, 0.28, 0.10))
	lvb.add_child(best_l)
	root.add_child(log_card)

	var host: Control = o.get("waikuang", root)
	if host is Control:
		host.z_index = 12

	# Show Enter (floor 0) OR Next Floor (floor > 0) — real animated floor battle!
	var do_floor_battle := func():
		var next_f := mini(150, floor_num + 1)
		var tbl: Array = GameData.exam_new_floors if is_new else GameData.exam_floors
		var row: Dictionary = tbl[clampi(next_f - 1, 0, tbl.size() - 1)] if not tbl.is_empty() else {}
		var e_rid := int(str(row.get("rid", "8")).split("|")[0])
		var e_lv := int(str(row.get("level", str(12 + next_f * 2))).split("|")[0])
		var f_sil := int(row.get("silver", 2000 + next_f * 20))
		v.start_animated_battle(
			"%s — Floor %d" % ["God Tower" if is_new else "Senior Trial", next_f],
			[{"id": e_rid, "lv": e_lv, "qlv": 2 if is_new else 0}],
			{"silver": f_sil, "exp": 30},
			"shulin",
			func(win: bool):
				if win:
					obj["currPass"] = next_f
					obj["bestPass"] = maxi(int(obj.get("bestPass", 0)), next_f)
					var extra := ""
					if next_f % 10 == 0:
						var bid := 5428 if is_new else (5421 if next_f <= 30 else (5422 if next_f <= 90 else 5423))
						SaveManager.add_item(bid, 1)
						extra = " + Bonus Box!"
					SaveManager.save()
					v.toast("Cleared Floor %d! +%d Silver%s" % [next_f, f_sil, extra])
				else:
					v.toast("Defeated on Floor %d! Strengthen your team." % next_f)
				v.refresh_hud()
				open_towers(is_new)
		)
	if o.has("jinru0"):
		o["jinru0"].visible = (floor_num == 0)
		CCBLoader.bind_click(o["jinru0"], do_floor_battle)
	if o.has("xyc"):
		o["xyc"].visible = (floor_num > 0)
		CCBLoader.bind_click(o["xyc"], do_floor_battle)
	if o.has("kszd"):
		CCBLoader.bind_click(o["kszd"], func():
			var summary: String = SaveManager.fast_climb_tower(is_new, 150)
			v.refresh_hud()
			open_towers(is_new)
			var box: Control = v.open_popup_box(Vector2(540, 290))
			var vb := VBoxContainer.new(); vb.alignment = BoxContainer.ALIGNMENT_CENTER; vb.add_theme_constant_override("separation", 12); box.add_child(vb)
			var tt2 := GameData.make_outline_label("Fast Battle Complete!", 22, Color(1.0, 0.88, 0.34), 3, Color(0.28, 0.14, 0.04))
			tt2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; vb.add_child(tt2)
			var det := Label.new(); det.text = summary; det.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; det.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			det.add_theme_font_size_override("font_size", 16); det.add_theme_color_override("font_color", Color(0.20, 0.42, 0.16)); vb.add_child(det)
			var ok_b := GameData.make_sprite_btn("orange", "OK", func(): v.clear_popup(), Vector2(140, 42), 16)
			ok_b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; vb.add_child(ok_b)
		)
	if o.has("ljlk"):
		CCBLoader.bind_click(o["ljlk"], func():
			obj["currPass"] = 0; SaveManager.save(); v.toast("Tower progress reset!"); open_towers(is_new)
		)
	if o.has("zslk"):
		CCBLoader.bind_click(o["zslk"], v.close_all_overlays)

# === FULL-SCREEN TAILED BEAST INVASION (True 1:1 CCBI HDWeiShouCCB.json!) ===
func open_beasts(show_selector: bool = false) -> void:
	v.pages.enter(Pages.MAIN, "13", func(): open_beasts(false))
	var bi: Dictionary = SaveManager.state["beastInvasion"]
	var active_id := int(bi.get("activeBeastId", 7008))
	var hp_rate := clampf(float(bi.get("hpRate", 0.0)), 0.0, 1.0)
	var hp_pct := int(round((1.0 - hp_rate) * 100.0))
	var res: Dictionary = v.open_ccbi_scene("scene/HDWeiShouCCB", Vector2.ZERO, Vector2(640, 640))
	var root: Control = res["root"]
	var o: Dictionary = res["outlets"]
	# Place real weishoujitanBg behind CCB root!
	var btex := GameData.get_bg_tex("weishoujitanBg")
	if btex:
		var bg := TextureRect.new(); bg.texture = btex
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg.position = Vector2(-640, -640); bg.size = Vector2(1280, 640)
		root.add_child(bg); root.move_child(bg, 0)

	if o.has("closeBtn"): CCBLoader.bind_click(o["closeBtn"], v.close_all_overlays)
	if o.has("bg") and o["bg"] is TextureRect:
		o["bg"].stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		o["bg"].position = Vector2.ZERO
		o["bg"].size = Vector2(1280, 640)
	if o.has("helpBtn"): CCBLoader.bind_click(o["helpBtn"], func(): v.pages.help_top())
	if o.has("cdContainer"): o["cdContainer"].visible = false

	# Dark backing panel behind rankingContainer outlets (authentic RGB32_01 9-patch!)
	var rk_bg := Panel.new()
	rk_bg.position = Vector2(-490, -624); rk_bg.size = Vector2(360, 232)
	rk_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rk_bg.add_theme_stylebox_override("panel", GameData.make_9patch("iRGB32", "RGB32_01", 14.0, 0.0, 0.0))
	root.add_child(rk_bg)
	if o.has("rankingContainer"): root.move_child(rk_bg, o["rankingContainer"].get_index())

	CCBLoader.set_text(o.get("t3"), "Rank")
	CCBLoader.set_text(o.get("t4"), "Name")
	CCBLoader.set_text(o.get("t5"), "Damage")
	for tid in ["t3", "t4", "t5"]:
		if o.has(tid) and o[tid] is Label:
			o[tid].add_theme_color_override("font_color", Color(1.0, 0.90, 0.62))
	for ri in range(6):
		var is_me := (ri == 0)
		CCBLoader.set_text(o.get("n%d" % ri), str(ri + 1))
		CCBLoader.set_text(o.get("alt%d" % ri), str(SaveManager.get_player().get("name", "Player")) if is_me else "------")
		CCBLoader.set_text(o.get("power%d" % ri), str(int(bi.get("damage", 0))) if is_me else "------")
		for k in ["n%d" % ri, "alt%d" % ri, "power%d" % ri]:
			if o.has(k) and o[k] is Label:
				o[k].add_theme_color_override("font_color", Color(1.0, 0.84, 0.24) if is_me else Color(0.92, 0.86, 0.72))

	# HP bar fill inside hpContainer
	if o.has("hp"):
		o["hp"].size.x = 260.0 * (1.0 - hp_rate)
	var hp_txt := GameData.make_outline_label("HP %d%%" % hp_pct, 16, Color.WHITE, 3)
	hp_txt.position = Vector2(216, -540); hp_txt.size = Vector2(140, 24); hp_txt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(hp_txt)

	# Instructions (`t0..2`)
	CCBLoader.set_text(o.get("t0"), "Select any Tailed Beast to summon Invasion!")
	CCBLoader.set_text(o.get("t1"), "Rank #1 rewards are delivered directly to Mail.")
	CCBLoader.set_text(o.get("t2"), "Tailed Beast Chakra drops on defeat.")
	for tid in ["t0", "t1", "t2"]:
		if o.has(tid) and o[tid] is Label:
			o[tid].add_theme_color_override("font_color", Color(1.0, 0.96, 0.84))

	# Select Beast button (cleanly inside 1280x640 top-right)
	var sel_btn: Button = GameData.make_sprite_btn("gold", "Select Beast", func(): open_beasts(true), Vector2(190, 44), 16)
	sel_btn.position = Vector2(405, -520); root.add_child(sel_btn)

	# Active Tailed Beast portrait cleanly ABOVE the Fight button (no square scroll blocking tiaozhanBtn!)
	var cur_beast: Dictionary = GameData.beasts[0] if not GameData.beasts.is_empty() else {}
	for bb in GameData.beasts:
		if int(bb.get("id", 0)) == active_id:
			cur_beast = bb
			break
	if not cur_beast.is_empty():
		var b_num := clampi(int(cur_beast.get("num", 1)), 1, 9)
		var bt := GameData.get_head_tex(str(cur_beast.get("icon", "")))
		if bt != null:
			var b_frame: Control = v.make_framed_icon(bt, 8, 128.0)
			b_frame.position = Vector2(-64, -592)
			b_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b_frame.z_index = 4
			root.add_child(b_frame)
		var b_lbl := GameData.make_outline_label("%d-Tail: %s" % [b_num, str(cur_beast.get("name", "Tailed Beast"))], 18, Color(1.0, 0.88, 0.42), 4)
		b_lbl.position = Vector2(-180, -448); b_lbl.size = Vector2(360, 28)
		b_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b_lbl.z_index = 5
		root.add_child(b_lbl)

	# Bind exact `tiaozhanBtn` (Real animated Tailed Beast battle!)
	var do_fight := func():
		var b_obj: Dictionary = GameData.beasts[0]
		for bb in GameData.beasts:
			if int(bb["id"]) == active_id: b_obj = bb
		var b_rid := int(b_obj.get("role", 40))
		var b_lv := mini(95, maxi(40, int(SaveManager.get_player().get("lv", 70)) + 5))
		v.start_animated_battle(
			"Tailed Beast Invasion: %s" % str(b_obj.get("name", "Beast")),
			[{"id": b_rid, "lv": b_lv, "qlv": 3}],
			{"silver": 12000, "exp": 60},
			"weishoujitanBg",
			func(win: bool):
				var deal := 35000 if win else 15000
				var dmg := int(bi.get("damage", 0)) + deal
				var new_rate := minf(1.0, float(bi.get("hpRate", 0.0)) + (0.35 if win else 0.15))
				if new_rate >= 1.0:
					var cid := int(b_obj.get("itemId", 5049))
					var cname := str(GameData.get_item(cid).get("alt", "Tailed Beast Chakra"))
					var qty := clampi(int(ceil(dmg / 15000.0)), 2, 20)
					SaveManager.push_mail("Tailed Beast Defeated (Rank #1)", "Defeated %s (%d dmg)! Claim %dx %s, 2x Ten Tailed Chakra, 2x Diamond & 50,000 Silver." % [str(b_obj["name"]), dmg, qty, cname], {str(cid): qty, "6025": 2, "6022": 2, "silver": 50000})
					bi["hpRate"] = 0.0; bi["damage"] = 0
					v.toast("%s defeated! Rank #1 rewards sent to Mail." % str(b_obj["name"]))
				else:
					bi["hpRate"] = new_rate; bi["damage"] = dmg
					v.toast("Dealt %d damage to %s!" % [deal, str(b_obj.get("name", "Beast"))])
				SaveManager.save(); v.refresh_hud(); open_beasts(false)
		)

	if o.has("tiaozhanBtn"):
		CCBLoader.bind_click(o["tiaozhanBtn"], do_fight)

	if not show_selector: return
	var box: Control = v.open_popup_box(Vector2(860, 500))
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 10); box.add_child(vb)
	var hdr := GameData.make_outline_label("Select Tailed Beast Invasion", 22, Color(1.0, 0.90, 0.50), 3)
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; vb.add_child(hdr)
	var grid := GridContainer.new(); grid.columns = 3; grid.add_theme_constant_override("h_separation", 14); grid.add_theme_constant_override("v_separation", 12); vb.add_child(grid)
	for b in GameData.beasts:
		var bid := int(b["id"]); var is_act := bid == active_id
		var card := Button.new(); card.custom_minimum_size = Vector2(262, 134)
		var st_n := GameData.make_9patch("iRGB32", "huangse_03" if is_act else "RGB_FF_01", 14.0, 8.0, 8.0)
		var st_h := GameData.make_9patch("iRGB32", "huangse_03", 14.0, 8.0, 8.0)
		card.add_theme_stylebox_override("normal", st_n)
		card.add_theme_stylebox_override("hover", st_h)
		card.add_theme_stylebox_override("pressed", st_h)
		card.pressed.connect(func():
			bi["activeBeastId"] = bid; bi["hpRate"] = 0.0; bi["damage"] = 0; SaveManager.save()
			v.toast("Activated %s!" % str(b.get("name", "Beast"))); open_beasts(false)
		)
		var cvb := VBoxContainer.new(); cvb.position = Vector2(8, 8); cvb.size = Vector2(246, 118); cvb.alignment = BoxContainer.ALIGNMENT_CENTER; cvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tag := Label.new(); tag.text = "%d-Tail %s" % [int(b.get("num", 1)), " [ACTIVE]" if is_act else ""]; tag.add_theme_font_size_override("font_size", 12)
		tag.add_theme_color_override("font_color", Color(0.12, 0.56, 0.22) if is_act else Color(0.45, 0.30, 0.16)); cvb.add_child(tag)
		var im := TextureRect.new(); im.texture = GameData.get_head_tex(str(b.get("icon", ""))); im.custom_minimum_size = Vector2(68, 68)
		im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; im.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; im.mouse_filter = Control.MOUSE_FILTER_IGNORE; cvb.add_child(im)
		var bn := Label.new(); bn.text = str(b.get("name", "Beast")); bn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bn.add_theme_font_size_override("font_size", 13); bn.add_theme_color_override("font_color", Color(0.24, 0.14, 0.06)); cvb.add_child(bn)
		card.add_child(cvb); grid.add_child(card)

# === FULL-SCREEN NINJUTSU SCHOOL (True 1:1 CCBI NinJaSchoolScene.json!) ===
func open_school() -> void:
	v.pages.enter(Pages.MAIN, "2", func(): open_school())
	var h: Dictionary = _ensure_school_hero()
	var res: Dictionary = v.open_ccbi_scene("scene/NinJaSchoolScene", Vector2(1280, 640), Vector2.ZERO)
	var root: Control = res["root"]
	var o: Dictionary = res["outlets"]

	# Hide static dialogue bubbles cleanly
	for di in range(9):
		if o.has("dh%d" % di): o["dh%d" % di].visible = false

	# Keep dojo classroom background snugly centered over 1136x640 (zero empty right gap!)
	if o.has("xuexiaoBg") and o["xuexiaoBg"] is Control:
		o["xuexiaoBg"].position = Vector2((1280.0 - 1440.0) * 0.5 + 32.0, 640.0 - 720.0)

	# Wire authentic CCB controls: close, help, codex, choose ninja, scroll/basic/adv train
	if o.has("closeBtn"): CCBLoader.bind_click(o["closeBtn"], v.close_all_overlays)
	if o.has("helpBtn"): CCBLoader.bind_click(o["helpBtn"], func(): v.pages.help_top())
	if o.has("tujianBtn"): CCBLoader.bind_click(o["tujianBtn"], func(): v.open_skill_codex(0))
	if o.has("xuanzherRole"):
		o["xuanzherRole"].z_index = 6
		CCBLoader.bind_click(o["xuanzherRole"], func(): _pick_school_hero("school"))

	# Skill Points counter inside real moneyBg + spoint star
	CCBLoader.set_text(o.get("spointTF"), str(SaveManager.get_spoint()))
	if o.has("spointTF") and o["spointTF"] is Label:
		o["spointTF"].add_theme_color_override("font_color", Color(0.20, 0.14, 0.08))
		o["spointTF"].add_theme_font_size_override("font_size", 20)

	# Wire 9 classroom students (`r0..r8`) to pop random jutsu bubbles on click (matching web!)
	var all_nj: Array = []
	for sk_v in GameData.skills.values():
		if int(sk_v.get("type", -1)) == 0:
			all_nj.append(sk_v)
	for ri in range(9):
		if o.has("r%d" % ri) and o["r%d" % ri] is Control:
			var d_idx: int = 4 if ri == 0 else (8 if ri == 3 else (6 if ri == 7 else ri))
			CCBLoader.bind_click(o["r%d" % ri], func():
				if all_nj.is_empty() or not o.has("dh%d" % d_idx): return
				var pick_sk: Dictionary = all_nj[randi() % all_nj.size()]
				var bub: Control = o["dh%d" % d_idx]
				bub.visible = true; bub.z_index = 18
				if o.has("dhTF%d" % d_idx) and o["dhTF%d" % d_idx] is Label:
					var dl: Label = o["dhTF%d" % d_idx]
					dl.add_theme_font_size_override("font_size", 15)
					dl.add_theme_color_override("font_color", Color.WHITE)
					dl.add_theme_color_override("font_outline_color", Color.BLACK)
					dl.add_theme_constant_override("outline_size", 2)
					CCBLoader.set_text(dl, str(pick_sk.get("alt", "Jutsu")))
				var tw_b := root.create_tween()
				tw_b.tween_interval(1.0)
				tw_b.tween_callback(func():
					if is_instance_valid(bub): bub.visible = false
				)
			)

	# Exact 2-button right layout matching web `NinJaSchoolScene` (HIDE `gaojixuexi`!)
	for hid in ["gaojixuexi", "gaojiTF", "gaojixuexiTF", "gaojixuexiTF0"]:
		if o.has(hid): o[hid].visible = false

	# Free Basic / 50 Gold Train (`chujixuexi` = btn_yuan_l)
	var free_n: int = int(SaveManager.state.get("schoolFreeBasic", 0))
	if o.has("chujixuexiTF0"): o["chujixuexiTF0"].visible = (free_n > 0)
	if o.has("chujixuexiTF"): o["chujixuexiTF"].visible = (free_n <= 0)
	if o.has("lab_goldnum"):
		o["lab_goldnum"].visible = (free_n <= 0)
		CCBLoader.set_text(o["lab_goldnum"], "50")
	CCBLoader.set_text(o.get("chujiTF"), "Today free tries %d/5" % free_n)
	if o.has("chujiTF") and o["chujiTF"] is Label:
		o["chujiTF"].size = Vector2(180, 26)
		o["chujiTF"].position.x = -20
		o["chujiTF"].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		o["chujiTF"].add_theme_color_override("font_color", Color.WHITE)
		o["chujiTF"].add_theme_font_size_override("font_size", 13)

	# Selected hero live ChibiArmature centered right above `xuanzherRole`
	var pick_center := Vector2(620, 420)
	if o.has("xuanzherRole") and o["xuanzherRole"] is Control:
		var pr: Control = o["xuanzherRole"]
		pick_center = pr.global_position + Vector2(pr.size.x * 0.5, -18.0)
	var harm: ChibiArmature = null
	if not h.is_empty():
		var hld := Node2D.new(); hld.position = pick_center; hld.z_index = 4
		harm = ChibiArmature.new()
		harm.setup(GameData.get_hero_display_xml(h), 1, 1.12, "daiji")
		hld.add_child(harm); root.add_child(hld)

	if o.has("chujixuexi"):
		CCBLoader.bind_click(o["chujixuexi"], func():
			var rr: Dictionary = SaveManager.roll_ninjutsu_skill(_school_hero_key, false)
			if bool(rr.get("ok", false)):
				_run_school_gacha_anim(root, o, harm, rr)
			else:
				v.toast(str(rr.get("msg", "Error")))
		)
	# Scroll Train (`juanzhouBtn` -> authentic `SkillItemPanel` + `SkillItemBox`)
	if o.has("juanzhouBtn"):
		CCBLoader.bind_click(o["juanzhouBtn"], func(): _open_scroll_picker(root, o, harm))

	# 5 surrounding Skill Slots matching exact web arc coordinates
	var sm = h.get("skill", [[], [], []])
	var nj: Array = sm[0] if (sm is Array and sm.size() > 0 and sm[0] is Array) else []
	var slot_offsets := [
		Vector2(-168, -74), Vector2(-168, -177), Vector2(-31, -272),
		Vector2(92, -177), Vector2(92, -74),
	]
	for i in range(5):
		var sid: int = int(nj[i]) if i < nj.size() and nj[i] != null else 0
		var sw: Control = v.core._make_skill_slot(sid, 0, i)
		sw.position = pick_center + slot_offsets[i]
		sw.z_index = 5
		if sid > 0:
			var s_idx: int = i
			var s_id: int = sid
			var sb := Button.new(); sb.position = Vector2.ZERO; sb.size = sw.size; sb.flat = true
			sb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			sb.pressed.connect(func(): v.open_skill_info_popup(s_id, _school_hero_key, 0, s_idx, func(): open_school()))
			sw.add_child(sb)
		root.add_child(sw)

func _run_school_gacha_anim(root: Control, o: Dictionary, harm: ChibiArmature, rr: Dictionary) -> void:
	var sid: int = int(rr.get("sid", 0))
	var is_replace: bool = bool(rr.get("replace", false))
	var item_cat: int = int(rr.get("item_cat", 0))
	var sk_obj: Dictionary = GameData.get_skill(sid)
	var sk_q: int = clampi(int(sk_obj.get("quality", 1)), 1, 8)
	var sk_name: String = str(sk_obj.get("alt", "Jutsu"))
	var same_q: Array = []
	for sv in GameData.skills.values():
		if int(sv.get("type", -1)) == 0 and int(sv.get("quality", 0)) == sk_q:
			same_q.append(str(sv.get("alt", "Jutsu")))
	if same_q.is_empty():
		same_q.append(sk_name)

	GameData.play_sfx("japaneseknock")
	if o.has("chujixuexi"): o["chujixuexi"].visible = false
	if o.has("juanzhouBtn"): o["juanzhouBtn"].visible = false
	if harm and is_instance_valid(harm):
		harm.play("quanji", true)

	var tw := root.create_tween()
	for di in range(9):
		var d_i: int = di
		var txt: String = sk_name if (item_cat == 13 or d_i >= 3) else str(same_q[randi() % same_q.size()])
		tw.tween_callback(func():
			if o.has("dh%d" % d_i) and is_instance_valid(o["dh%d" % d_i]):
				o["dh%d" % d_i].visible = true
				o["dh%d" % d_i].z_index = 20
			if o.has("dhTF%d" % d_i) and o["dhTF%d" % d_i] is Label and is_instance_valid(o["dhTF%d" % d_i]):
				var dl: Label = o["dhTF%d" % d_i]
				dl.add_theme_font_size_override("font_size", 15)
				dl.add_theme_color_override("font_color", Color.WHITE)
				dl.add_theme_color_override("font_outline_color", Color.BLACK)
				dl.add_theme_constant_override("outline_size", 2)
				CCBLoader.set_text(dl, txt)
		)
		tw.tween_interval(0.14)
	tw.tween_interval(0.32)
	tw.tween_callback(func():
		for di in range(9):
			if o.has("dh%d" % di) and is_instance_valid(o["dh%d" % di]):
				o["dh%d" % di].visible = false
		if harm and is_instance_valid(harm):
			harm.play("daiji", true)
		v.refresh_hud()
		if is_replace:
			v.open_skill_replace_new_popup(_school_hero_key, sid, func(): open_school())
		else:
			v.open_gain_skill_popup(sid, func(): open_school())
	)

# === FULL-SCREEN SUMMON SCHOOL (True 1:1 CCBI TongLingXueYuanScene.json!) ===
func open_summon_school() -> void:
	v.pages.enter(Pages.MAIN, "5", func(): open_summon_school())
	var h: Dictionary = _ensure_school_hero()
	var res: Dictionary = v.open_ccbi_scene("scene/TongLingXueYuanScene", Vector2(1280, 640), Vector2.ZERO)
	var root: Control = res["root"]
	var o: Dictionary = res["outlets"]
	if o.has("closeBtn"):
		o["closeBtn"].z_index = 15
		CCBLoader.bind_click(o["closeBtn"], v.close_all_overlays)
	if o.has("helpBtn"):
		o["helpBtn"].z_index = 15
		CCBLoader.bind_click(o["helpBtn"], func(): v.pages.help_top())
	if o.has("tujianBtn"):
		o["tujianBtn"].z_index = 15
		CCBLoader.bind_click(o["tujianBtn"], func(): v.open_skill_codex(1))
	if o.has("laohujiBg"): o["laohujiBg"].visible = false
	if o.has("mengbanBg"): o["mengbanBg"].visible = true

	# Hide winning red-frame glow overlays (`guang0..2`) initially above laohujiBg
	for gi in range(3):
		var gk: String = "guang%d" % gi
		if o.has(gk) and o[gk] is Control:
			o[gk].visible = false
			o[gk].z_index = 4

	# Attach authentic vertical-scrolling BanditSlotMachine behind tonglingxueyuanbg02 cutouts
	var slot_machine: BanditSlotMachine = null
	if o.has("laohujiBg") and o["laohujiBg"] is Control:
		slot_machine = BanditSlotMachine.new()
		slot_machine.name = "BanditSlotMachine"
		slot_machine.setup()
		o["laohujiBg"].add_child(slot_machine)

	# Replace Chinese text in tf0/tf1/tf2 with one clean centered line (zero overlap!)
	CCBLoader.set_text(o.get("tf0"), "Summon School unlocks SS Summon Jutsu!")
	if o.has("tf0") and o["tf0"] is Label:
		o["tf0"].size = Vector2(540, 32)
		o["tf0"].position = Vector2(-270, -16)
		o["tf0"].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		o["tf0"].add_theme_color_override("font_color", Color(1.0, 0.92, 0.50))
		o["tf0"].add_theme_font_size_override("font_size", 18)
	if o.has("tf1"): o["tf1"].visible = false
	if o.has("tf2"): o["tf2"].visible = false

	if o.has("xuanzherRole"):
		o["xuanzherRole"].z_index = 60
		CCBLoader.bind_click(o["xuanzherRole"], func(): _pick_school_hero("summon"))

	# Display hero's equipped Summon Skill inside skillBG (`RGB_FF_07`) — clickable for info/upgrade!
	var sm = h.get("skill", [[], [], []])
	var sum_arr: Array = sm[1] if (sm is Array and sm.size() > 1 and sm[1] is Array) else []
	var sum_sid := int(sum_arr[0]) if not sum_arr.is_empty() and sum_arr[0] != null else 0
	if o.has("skillBG") and o["skillBG"] is Control:
		var sbg: Control = o["skillBG"]
		sbg.z_index = 55
		var sw: Control = v.core._make_skill_slot(sum_sid)
		sw.position = (sbg.size - sw.size) * 0.5
		sw.z_index = 8
		if sum_sid > 0:
			var sb := Button.new(); sb.position = Vector2.ZERO; sb.size = sw.size; sb.flat = true
			sb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			sb.pressed.connect(func(): v.open_skill_info_popup(sum_sid, _school_hero_key, 1, 0, func(): open_summon_school()))
			sw.add_child(sb)
		sbg.add_child(sw)

	# Selected hero cleanly positioned on left Gamabunta pedestal & Jiraiya on right
	if not h.is_empty():
		var hl := Node2D.new(); hl.position = Vector2(298, 412); hl.z_index = 2
		var arm := ChibiArmature.new(); arm.setup(GameData.get_hero_display_xml(h), 1, 1.04, "daiji")
		hl.add_child(arm); root.add_child(hl)

	var jr := Node2D.new(); jr.position = Vector2(850, 405); jr.z_index = 2
	var jarm := ChibiArmature.new(); jarm.setup("zilaiye", -1, 1.08, "daiji")
	jr.add_child(jarm); root.add_child(jr)

	# Authentic 1:1 BanditScene 3-Reel Slot Machine Spin Helper (`TongLingXueYuanScene.startGO`)
	var is_spinning := [false]
	var pending_rr := [{}]
	var restore_controls := func(show_idle: bool):
		for key in ["mengbanBg", "skillBG", "xuanzherRole", "chujixuexi", "gaojixuexi"]:
			if o.has(key) and o[key] is Control:
				o[key].visible = show_idle

	if slot_machine != null:
		slot_machine.all_reels_locked.connect(func(show_flags: Array):
			for gi in range(3):
				var gk: String = "guang%d" % gi
				if o.has(gk) and o[gk] is Control:
					var won: bool = gi < show_flags.size() and bool(show_flags[gi])
					o[gk].visible = won
					if won:
						o[gk].modulate = Color(1.0, 1.0, 1.0, 0.35)
						var tw_g := root.create_tween().set_loops(3)
						tw_g.tween_property(o[gk], "modulate:a", 1.0, 0.14)
						tw_g.tween_property(o[gk], "modulate:a", 0.45, 0.14)
		)
		slot_machine.spin_finished.connect(func(_show_flags: Array):
			is_spinning[0] = false
			if is_instance_valid(jarm):
				jarm.play("daiji", true)
			for gi in range(3):
				var gk: String = "guang%d" % gi
				if o.has(gk) and o[gk] is Control:
					o[gk].visible = false
					o[gk].modulate = Color.WHITE
			if o.has("laohujiBg") and o["laohujiBg"] is Control:
				o["laohujiBg"].visible = false
			restore_controls.call(true)
			var rr_done: Dictionary = pending_rr[0]
			var fin_sid: int = int(rr_done.get("sid", 0))
			if fin_sid > 0:
				if bool(rr_done.get("replace", false)):
					v.open_skill_replace_compare_popup(_school_hero_key, fin_sid, int(rr_done.get("old_sid", 0)), func(): open_summon_school())
				else:
					v.open_gain_skill_popup(fin_sid, func(): open_summon_school())
		)

	var do_summon_roll := func(is_adv: bool):
		if bool(is_spinning[0]):
			return
		var rr := SaveManager.roll_summon_skill(_school_hero_key, is_adv)
		if not bool(rr.get("ok", false)):
			v.toast(str(rr.get("msg", "Error"))); return
		var final_sid := int(rr["sid"])
		var sk_info: Dictionary = GameData.get_skill(final_sid)
		pending_rr[0] = rr
		v.refresh_hud()
		if slot_machine != null and o.has("laohujiBg") and o["laohujiBg"] is Control:
			is_spinning[0] = true
			restore_controls.call(false)
			for gi in range(3):
				var gk: String = "guang%d" % gi
				if o.has(gk) and o[gk] is Control:
					o[gk].visible = false
			var slot_bg: Control = o["laohujiBg"]
			slot_bg.visible = true
			slot_bg.z_index = 70
			if is_instance_valid(jarm):
				jarm.play("shifaAReady", true)
			GameData.play_sfx("japaneseknock")
			GameData.play_sfx("gamblerevolve")
			slot_machine.start_spin(str(sk_info.get("imgTls", "tls_icon001")), int(sk_info.get("quality", 1)))
		else:
			if bool(rr.get("replace", false)):
				v.open_skill_replace_compare_popup(_school_hero_key, final_sid, int(rr.get("old_sid", 0)), func(): open_summon_school())
			else:
				v.open_gain_skill_popup(final_sid, func(): open_summon_school())

	# Basic & Advanced Summon Train buttons
	var free_s := int(SaveManager.state.get("summonFreeBasic", 5))
	if o.has("chujixuexiTF0"): o["chujixuexiTF0"].visible = (free_s > 0)
	if o.has("chujixuexiTF"): o["chujixuexiTF"].visible = (free_s <= 0)
	CCBLoader.set_text(o.get("chujiTF"), "Free tries %d/5" % free_s if free_s > 0 else "98 Gold")
	if o.has("chujiTF") and o["chujiTF"] is Label:
		o["chujiTF"].size = Vector2(160, 26); o["chujiTF"].position.x = -12
		o["chujiTF"].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		o["chujiTF"].add_theme_color_override("font_color", Color.WHITE)
		o["chujiTF"].add_theme_font_size_override("font_size", 13)
	if o.has("chujixuexi"):
		o["chujixuexi"].z_index = 60
		CCBLoader.bind_click(o["chujixuexi"], func(): do_summon_roll.call(false))

	if o.has("gaojixuexiTF0"): o["gaojixuexiTF0"].visible = false
	if o.has("gaojixuexiTF"): o["gaojixuexiTF"].visible = true
	CCBLoader.set_text(o.get("gaojiTF"), "298 Gold")
	if o.has("gaojiTF") and o["gaojiTF"] is Label:
		o["gaojiTF"].size = Vector2(160, 26); o["gaojiTF"].position.x = -12
		o["gaojiTF"].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		o["gaojiTF"].add_theme_color_override("font_color", Color.WHITE)
		o["gaojiTF"].add_theme_font_size_override("font_size", 13)
	if o.has("gaojixuexi"):
		o["gaojixuexi"].z_index = 60
		CCBLoader.bind_click(o["gaojixuexi"], func(): do_summon_roll.call(true))

# === FULL-SCREEN RAMEN RESTAURANT (True 1:1 CCBI LaMianGuanScene.json!) ===
func open_ramen() -> void:
	v.pages.enter(Pages.MAIN, "3", func(): open_ramen())
	var res: Dictionary = v.open_ccbi_scene("scene/LaMianGuanScene", Vector2(1280, 640), Vector2.ZERO)
	var root: Control = res["root"]
	var o: Dictionary = res["outlets"]
	# Restore exact LaMianGuanScene.initUI Z-order above max ChibiArmature bone z_index!
	for ch in root.get_children():
		if ch is Control and int(ch.get_meta("tag", -1)) == 0:
			ch.z_index = 60
	if o.has("maomi"): o["maomi"].z_index = 62
	if o.has("leftMC"): o["leftMC"].z_index = 70
	if o.has("rightMC"): o["rightMC"].z_index = 71
	if o.has("dajiePai"):
		o["dajiePai"].z_index = 80
		o["dajiePai"].visible = false
	if o.has("countBG"): o["countBG"].z_index = 80
	if o.has("helpBtn"):
		o["helpBtn"].z_index = 85
		CCBLoader.bind_click(o["helpBtn"], func(): v.pages.help_top())
	if o.has("closeBtn"):
		o["closeBtn"].z_index = 85
		CCBLoader.bind_click(o["closeBtn"], v.close_all_overlays)
	if o.has("lingquMove"): o["lingquMove"].visible = false

	var eaten: Array = SaveManager.state.get("ramenEaten", [])
	var xs := [640.0, 356.0, 924.0]
	var mars := SaveManager.get_deploy_keys()
	var heros := SaveManager.get_heros()
	for i in range(3):
		var is_eaten := eaten.has(i)
		var hk = mars[i] if i < mars.size() else null
		var hh = heros.get(GameData.hkey(hk), null) if hk != null else null
		if hh is Dictionary:
			var hl := Node2D.new(); hl.position = Vector2(xs[i] - 46.0, 510.0); hl.z_index = 2
			var arm := ChibiArmature.new(); arm.setup(GameData.get_hero_display_xml(hh), 1, 1.48, "daiji")
			hl.add_child(arm); root.add_child(hl)
		var kw: Control = o.get("kongwan%d" % i)
		var lm: Control = o.get("lamian%d" % i)
		if kw:
			kw.position = Vector2(xs[i] - kw.size.x * 0.5, 640.0 - 155.0 - kw.size.y)
			kw.visible = is_eaten; kw.z_index = 63
		if lm:
			lm.position = Vector2(xs[i] - lm.size.x * 0.5, 640.0 - 155.0 - lm.size.y)
			lm.visible = not is_eaten; lm.z_index = 64
			var bi := i; var bx_c: float = float(xs[i])
			CCBLoader.bind_click(lm, func():
				GameData.play_sfx("eat")
				var msg := SaveManager.eat_ramen(bi)
				v.refresh_hud()
				var pop := GameData.make_outline_label("+50 Stamina!" if msg.find("+50 ") >= 0 else "+500 Stamina!", 24, Color(1.0, 0.92, 0.34), 4, Color(0.24, 0.10, 0.02))
				pop.position = Vector2(bx_c - 110, 390); pop.size = Vector2(220, 32); pop.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; pop.z_index = 90
				root.add_child(pop)
				var tw := root.create_tween()
				tw.tween_property(pop, "position:y", 310.0, 0.55)
				tw.parallel().tween_property(pop, "modulate:a", 0.0, 0.55)
				tw.tween_callback(func(): v.toast(msg); open_ramen())
			)

	if eaten.size() >= 3:
		var refill_row := HBoxContainer.new(); refill_row.position = Vector2(360, 560); refill_row.z_index = 82; refill_row.add_theme_constant_override("separation", 12)
		refill_row.add_child(GameData.make_sprite_btn("gold", "Extra Bowl (50g → +500)", func():
			v.toast(SaveManager.eat_ramen(3)); v.refresh_hud(); open_ramen()
		, Vector2(220, 38), 14))
		refill_row.add_child(GameData.make_sprite_btn("orange", "Refill Free Bowls", func():
			SaveManager.state["ramenEaten"] = []; SaveManager.save(); open_ramen()
		, Vector2(168, 38), 14))
		root.add_child(refill_row)

	CCBLoader.set_text(o.get("countTF"), "%d / 100" % int(SaveManager.get_player().get("energy", 0)))
	if o.has("countTF") and o["countTF"] is Label:
		o["countTF"].add_theme_color_override("font_color", Color.WHITE)
		o["countTF"].add_theme_color_override("font_outline_color", Color.BLACK)
		o["countTF"].add_theme_constant_override("outline_size", 4)
		o["countTF"].add_theme_font_size_override("font_size", 24)
	if o.has("lingqu"):
		CCBLoader.bind_click(o["lingqu"], func():
			v.toast(SaveManager.eat_ramen(eaten.size())); v.refresh_hud(); open_ramen()
		)

# === FULL-SCREEN HOT SPRING (True 1:1 CCBI WenQuanScene.json!) ===
func open_hotspring() -> void:
	v.pages.enter(Pages.MAIN, "6", func(): open_hotspring())
	var h: Dictionary = _ensure_school_hero()
	var res: Dictionary = v.open_ccbi_scene("scene/WenQuanScene", Vector2(1280, 640), Vector2.ZERO)
	var root: Control = res["root"]
	var o: Dictionary = res["outlets"]
	if o.has("closeBtn"):
		o["closeBtn"].z_index = 15
		CCBLoader.bind_click(o["closeBtn"], v.close_all_overlays)
	if o.has("helpBtn"):
		o["helpBtn"].z_index = 15
		CCBLoader.bind_click(o["helpBtn"], func(): v.pages.help_top())
	if o.has("yinghuashu") and o["yinghuashu"] is Control:
		o["yinghuashu"].mouse_filter = Control.MOUSE_FILTER_IGNORE
	if o.has("xuanzherRole"):
		o["xuanzherRole"].z_index = 12
		CCBLoader.bind_click(o["xuanzherRole"], func(): _pick_school_hero("hotspring"))

	var hs_state: Dictionary = SaveManager.state.get("hotspring", {})
	var is_soaking := bool(hs_state.get("active", false))
	CCBLoader.set_text(o.get("cdTF"), "Soaking! Click End Now!" if is_soaking else "Ready to Bathe!")
	if o.has("cdTF") and o["cdTF"] is Label:
		o["cdTF"].size = Vector2(260, 30)
		o["cdTF"].position.x = -170
		o["cdTF"].horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		o["cdTF"].add_theme_color_override("font_color", Color(1.0, 0.92, 0.36) if is_soaking else Color.WHITE)
		o["cdTF"].add_theme_color_override("font_outline_color", Color.BLACK)
		o["cdTF"].add_theme_constant_override("outline_size", 3)
		o["cdTF"].add_theme_font_size_override("font_size", 18)
	CCBLoader.set_text(o.get("txtTF"), "Soak your ninja in the Hot Spring to earn Hero & Village EXP!")
	if o.has("txtTF") and o["txtTF"] is Label:
		o["txtTF"].size = Vector2(560, 30)
		o["txtTF"].add_theme_color_override("font_color", Color(1.0, 0.94, 0.65))
		o["txtTF"].add_theme_color_override("font_outline_color", Color.BLACK)
		o["txtTF"].add_theme_constant_override("outline_size", 3)
		o["txtTF"].add_theme_font_size_override("font_size", 15)

	# Selected hero soaking (+ bobbing tween when active!) + EXP bar below Choose Ninja
	if not h.is_empty():
		var hl := Node2D.new(); hl.position = Vector2(240, 485); hl.z_index = 5
		var arm := ChibiArmature.new(); arm.setup(GameData.get_hero_display_xml(h), 1, 1.05, "daiji")
		hl.add_child(arm); root.add_child(hl)
		if is_soaking:
			var bob := hl.create_tween().set_loops()
			bob.tween_property(hl, "position:y", 478.0, 0.85).set_trans(Tween.TRANS_SINE)
			bob.tween_property(hl, "position:y", 488.0, 0.85).set_trans(Tween.TRANS_SINE)
		var exp_lbl := GameData.make_outline_label("Lv.%d  EXP %d/500" % [int(h.get("lv", 1)), int(h.get("rxp", 0))], 13, Color.WHITE, 3)
		exp_lbl.position = Vector2(168, 558); exp_lbl.size = Vector2(150, 20); exp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; exp_lbl.z_index = 12
		root.add_child(exp_lbl)
		var ebar_d := GameData.make_tex_bar(500.0, float(int(h.get("rxp", 0))), Vector2(148, 16), "lvse")
		var ebar_r: Control = ebar_d["root"]
		ebar_r.position = Vector2(170, 580); ebar_r.z_index = 12
		root.add_child(ebar_r)
	var mars := SaveManager.get_deploy_keys()
	var heros := SaveManager.get_heros()
	var mate_pos := [Vector2(540, 440), Vector2(760, 455)]
	var placed := 0
	for mk in mars:
		if placed >= 2: break
		if mk == null or GameData.hkey(mk) == _school_hero_key: continue
		var mh = heros.get(GameData.hkey(mk), null)
		if mh is Dictionary:
			var ml := Node2D.new(); ml.position = mate_pos[placed]; ml.z_index = 4
			var marm := ChibiArmature.new(); marm.setup(GameData.get_hero_display_xml(mh), -1 if placed == 1 else 1, 0.95, "daiji")
			ml.add_child(marm); root.add_child(ml)
			placed += 1

	if o.has("chujikecheng"):
		o["chujikecheng"].z_index = 12
		CCBLoader.bind_click(o["chujikecheng"], func():
			v.toast(SaveManager.start_hotspring_bath(_school_hero_key, false)); v.refresh_hud(); open_hotspring()
		)
	if o.has("gaojikecheng"):
		o["gaojikecheng"].z_index = 12
		CCBLoader.bind_click(o["gaojikecheng"], func():
			v.toast(SaveManager.start_hotspring_bath(_school_hero_key, true)); v.refresh_hud(); open_hotspring()
		)
	if o.has("lijijieshu"):
		o["lijijieshu"].z_index = 12
		CCBLoader.bind_click(o["lijijieshu"], func():
			var res_b := SaveManager.collect_hotspring_bath()
			v.toast(str(res_b.get("msg", ""))); v.refresh_hud(); open_hotspring()
		)

# === FULL-SCREEN BEAST ALTAR (True 1:1 CCBI WeiShouJiTanScene.json!) ===
func open_beast_altar() -> void:
	v.pages.enter(Pages.MAIN, "10", func(): open_beast_altar())
	var h: Dictionary = _ensure_school_hero()
	if GameData.beasts.is_empty():
		open_beasts(false); return
	_altar_beast_idx = clampi(_altar_beast_idx, 0, GameData.beasts.size() - 1)
	var sel_beast: Dictionary = GameData.beasts[_altar_beast_idx]
	var res: Dictionary = v.open_ccbi_scene("scene/WeiShouJiTanScene", Vector2(1280, 640), Vector2.ZERO)
	var root: Control = res["root"]
	var o: Dictionary = res["outlets"]
	if o.has("closeBtn"):
		o["closeBtn"].z_index = 15
		CCBLoader.bind_click(o["closeBtn"], v.close_all_overlays)
	if o.has("helpBtn"):
		o["helpBtn"].z_index = 15
		CCBLoader.bind_click(o["helpBtn"], func(): v.pages.help_top())
	if o.has("tujianBtn"):
		o["tujianBtn"].z_index = 15
		CCBLoader.bind_click(o["tujianBtn"], func(): v.open_skill_codex(3))

	# 3x3 Tailed Beast selector inside left weiShouContainer scroll
	var b_spr_names := ["yiweishouhe", "erwei", "sanwei", "siwei", "wuwei", "liuwei", "qiwei", "bawei", "jiuwei"]
	var ws_host: Control = o.get("weiShouContainer", root)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	grid.position = Vector2(26, 20) if ws_host != root else Vector2(170, 160)
	grid.z_index = 8
	ws_host.add_child(grid)
	for bi in range(mini(9, GameData.beasts.size())):
		var b_row: Dictionary = GameData.beasts[bi]
		var is_sel := (bi == _altar_beast_idx)
		var cell := Control.new(); cell.custom_minimum_size = Vector2(106, 94)
		var b_img := TextureRect.new()
		var bt := GameData.ui("iweishoujitan", b_spr_names[bi])
		if bt == null: bt = GameData.get_head_tex(str(b_row.get("icon", "")))
		b_img.texture = bt; b_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		b_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		b_img.position = Vector2(6, 4); b_img.size = Vector2(94, 86); b_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(b_img)
		if is_sel:
			var sel_box := TextureRect.new()
			sel_box.texture = GameData.ui("iweishoujitan", "w_xuanzhe_box")
			sel_box.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; sel_box.stretch_mode = TextureRect.STRETCH_SCALE
			sel_box.position = Vector2.ZERO; sel_box.size = Vector2(106, 94)
			sel_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cell.add_child(sel_box)
		var btn := Button.new(); btn.position = Vector2.ZERO; btn.size = Vector2(106, 94); btn.flat = true
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var b_idx := bi
		btn.pressed.connect(func(): _altar_beast_idx = b_idx; open_beast_altar())
		cell.add_child(btn); grid.add_child(cell)

	var cid := int(sel_beast.get("itemId", 5049))
	var have_c := SaveManager.get_item_qty(cid)
	CCBLoader.set_text(o.get("numTF"), "%s Chakra: %d / 1" % [str(sel_beast.get("name", "Beast")), have_c])
	if o.has("numTF") and o["numTF"] is Label:
		o["numTF"].size = Vector2(440, 28)
		o["numTF"].position = Vector2(-220, 0)
		o["numTF"].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		o["numTF"].add_theme_color_override("font_color", Color.WHITE)
		o["numTF"].add_theme_color_override("font_outline_color", Color.BLACK)
		o["numTF"].add_theme_constant_override("outline_size", 3)
		o["numTF"].add_theme_font_size_override("font_size", 16)
	var num_c = o.get("numContainer")
	if num_c is Control:
		num_c.position = Vector2(480, 502)
		num_c.z_index = 10

	# Equipped Tailed Beast skill inside myskillBg (`w_box.png`) — clickable for info/upgrade!
	var sm = h.get("skill", [[], [], []])
	var bs_arr: Array = sm[2] if (sm is Array and sm.size() > 2 and sm[2] is Array) else []
	var beast_sid := int(bs_arr[0]) if not bs_arr.is_empty() and bs_arr[0] != null else 0
	if o.has("myskillBg") and o["myskillBg"] is Control:
		var mbg: Control = o["myskillBg"]
		var sw: Control = v.core._make_skill_slot(beast_sid)
		sw.position = (mbg.size - sw.size) * 0.5
		sw.z_index = 8
		if beast_sid > 0:
			var sb := Button.new(); sb.position = Vector2.ZERO; sb.size = sw.size; sb.flat = true
			sb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			sb.pressed.connect(func(): v.open_skill_info_popup(beast_sid, _school_hero_key, 2, 0, func(): open_beast_altar()))
			sw.add_child(sb)
		mbg.add_child(sw)

	# Authentic learnable Tailed Beast skill icons strip from Beast.json on bottom cream scroll!
	var preview_row := HBoxContainer.new()
	preview_row.position = Vector2(215, 548); preview_row.z_index = 10
	preview_row.add_theme_constant_override("separation", 10)
	var plbl := Label.new(); plbl.text = "Skills:"
	plbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	plbl.add_theme_font_size_override("font_size", 14); plbl.add_theme_color_override("font_color", Color(0.28, 0.16, 0.08))
	preview_row.add_child(plbl)
	var b_sk_cnt := 0
	for tok in str(sel_beast.get("skills", "")).split("|"):
		if not tok.is_valid_int() or b_sk_cnt >= 6: continue
		var psid := int(tok)
		if not GameData.skills.has(psid): continue
		var psk := GameData.get_skill(psid)
		var pic: Control = v.make_framed_icon(GameData.get_skill_tex(str(psk.get("icon", ""))), int(psk.get("quality", 6)), 48.0)
		var pb := Button.new(); pb.position = Vector2.ZERO; pb.size = Vector2(48, 48); pb.flat = true
		pb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		pb.pressed.connect(func(): v.open_skill_info_popup(psid))
		pic.add_child(pb)
		preview_row.add_child(pic)
		b_sk_cnt += 1
	root.add_child(preview_row)

	# Right side: selected hero ChibiArmature + Choose Ninja + Infuse button
	if not h.is_empty():
		var hl := Node2D.new(); hl.position = Vector2(855, 440); hl.z_index = 6
		var harm := ChibiArmature.new(); harm.setup(GameData.get_hero_display_xml(h), -1, 1.15, "daiji")
		hl.add_child(harm); root.add_child(hl)

	var choose_b := GameData.make_tex_btn(GameData.ui("ibutton", "xuanzhe"), Vector2(138, 42), func(): _pick_school_hero("altar"))
	choose_b.position = Vector2(786, 466); choose_b.size = Vector2(138, 42); choose_b.z_index = 10; root.add_child(choose_b)

	var infuse_b := GameData.make_tex_btn(GameData.ui("iweishoujitan", "weishou_zhuru"), Vector2(168, 52), func():
		var rr: Dictionary = SaveManager.roll_beast_skill(_school_hero_key, sel_beast)
		if not bool(rr.get("ok", false)):
			v.toast(str(rr.get("msg", "Error"))); return
		var final_sid: int = int(rr["sid"])
		var is_rep: bool = bool(rr.get("replace", false))
		var old_sid: int = int(rr.get("old_sid", 0))
		v.refresh_hud()
		var cycle_ids: Array = []
		for tok in str(sel_beast.get("skills", "")).split("|"):
			if tok.is_valid_int() and GameData.skills.has(int(tok)):
				cycle_ids.append(int(tok))
		if cycle_ids.is_empty():
			cycle_ids.append(final_sid)
		var mbg_n: Control = o.get("myskillBg")
		var cyc_ic := TextureRect.new()
		if mbg_n:
			cyc_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			cyc_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			cyc_ic.size = Vector2(64, 64)
			cyc_ic.position = (mbg_n.size - cyc_ic.size) * 0.5
			cyc_ic.z_index = 25
			mbg_n.add_child(cyc_ic)
		var tw_a := root.create_tween()
		for step_k in range(6):
			var sk_pick: int = int(cycle_ids[step_k % cycle_ids.size()])
			tw_a.tween_callback(func():
				if is_instance_valid(cyc_ic):
					cyc_ic.texture = GameData.get_skill_tex(str(GameData.get_skill(sk_pick).get("icon", "")))
			)
			tw_a.tween_interval(0.09)
		tw_a.tween_callback(func():
			if is_instance_valid(cyc_ic): cyc_ic.queue_free()
			if is_rep:
				v.open_skill_replace_compare_popup(_school_hero_key, final_sid, old_sid, func(): open_beast_altar())
			else:
				v.open_gain_skill_popup(final_sid, func(): open_beast_altar())
		)
	)
	infuse_b.position = Vector2(771, 530); infuse_b.size = Vector2(168, 52); infuse_b.z_index = 10; root.add_child(infuse_b)

func _pick_school_hero(return_mode: String = "school") -> void:
	var box: Control = v.open_popup_box(Vector2(900, 460))
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 8); box.add_child(vb)
	vb.add_child(GameData.make_outline_label("Choose Ninja", 20, Color(1.0, 0.90, 0.52), 3))
	var scr := ScrollContainer.new(); scr.size_flags_vertical = Control.SIZE_EXPAND_FILL; vb.add_child(scr)
	var grid := GridContainer.new(); grid.columns = 5; grid.add_theme_constant_override("h_separation", 8); grid.add_theme_constant_override("v_separation", 8); scr.add_child(grid)
	var entries: Array = v.get_sorted_heroes()
	for i in range(mini(40, entries.size())):
		var e: Dictionary = entries[i]
		var card: PanelContainer = v.make_hero_card(e["key"], e["hero"], "")
		card.get_child(0).add_child(GameData.make_sprite_btn("gold", "Select", func():
			_school_hero_key = e["key"]; v.clear_popup()
			if return_mode == "summon": open_summon_school()
			elif return_mode == "hotspring": open_hotspring()
			elif return_mode == "altar": open_beast_altar()
			else: open_school()
		, Vector2(96, 28), 12))
		grid.add_child(card)

func _open_scroll_picker(school_root: Control = null, school_o: Dictionary = {}, school_harm: ChibiArmature = null) -> void:
	v.clear_popup()
	v.popup_root.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.position = Vector2.ZERO; dim.size = Vector2(1280, 640)
	dim.color = Color(0, 0, 0, 0.72)
	v.popup_root.add_child(dim)

	var res := CCBLoader.instantiate("scene/SkillItemPanel", Vector2.ZERO)
	var pr: Control = res["root"]
	pr.position = Vector2(640, 320)
	dim.add_child(pr)
	var o: Dictionary = res["outlets"]

	if o.has("closeBtn"):
		o["closeBtn"].z_index = 20
		CCBLoader.bind_click(o["closeBtn"], v.clear_popup)
	CCBLoader.set_text(o.get("tipTF"), "Use 10 scrolls to learn a Jutsu")
	if o.has("tipTF") and o["tipTF"] is Label:
		o["tipTF"].position = Vector2(138, -178)
		o["tipTF"].size = Vector2(236, 26)
		o["tipTF"].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		o["tipTF"].vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		o["tipTF"].add_theme_font_size_override("font_size", 12)
		o["tipTF"].add_theme_color_override("font_color", Color.WHITE)

	# Collect ALL category 12 & 13 skill scrolls (118 items), sorted by owned qty desc then quality desc!
	var scrolls: Array = []
	for it_v in GameData.items.values():
		var cat: int = int(it_v.get("category", 0))
		if cat == 12 or cat == 13:
			var iid: int = int(it_v.get("id", 0))
			scrolls.append({"id": iid, "meta": it_v, "qty": SaveManager.get_item_qty(iid), "q": int(it_v.get("quality", 1))})
	scrolls.sort_custom(func(a, b):
		if int(a["qty"]) != int(b["qty"]): return int(a["qty"]) > int(b["qty"])
		if int(a["q"]) != int(b["q"]): return int(a["q"]) > int(b["q"])
		return int(a["id"]) < int(b["id"])
	)

	var scr := ScrollContainer.new()
	scr.position = Vector2(-410, -134)
	scr.size = Vector2(820, 386)
	scr.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pr.add_child(scr)

	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	scr.add_child(grid)

	for sc in scrolls:
		var sid: int = int(sc["id"])
		var meta: Dictionary = sc["meta"]
		var qty: int = int(sc["qty"])
		var need: int = maxi(1, int(meta.get("snum", 10)))
		var q: int = clampi(int(sc["q"]), 1, 8)
		var can_use: bool = qty >= need

		var cell := Control.new()
		cell.custom_minimum_size = Vector2(150, 200)
		var b_res := CCBLoader.instantiate("scene/SkillItemBox", Vector2.ZERO)
		var b_root: Control = b_res["root"]
		b_root.position = Vector2(75, 100)
		var bo: Dictionary = b_res["outlets"]
		cell.add_child(b_root)

		var ic_name: String = str(meta.get("icon", ""))
		var ic_tex: Texture2D = GameData.get_skill_tex(ic_name) if ic_name.begins_with("skill_") else GameData.get_item_tex(ic_name)
		if ic_tex == null and int(meta.get("sid", 0)) > 0:
			ic_tex = GameData.get_skill_tex(str(GameData.get_skill(int(meta["sid"])).get("icon", "")))
		if ic_tex == null:
			ic_tex = GameData.get_item_tex(ic_name)
		var ic: Control = v.make_framed_icon(ic_tex, q, 68.0)
		ic.position = Vector2(-34, -84)
		if not can_use:
			ic.modulate = Color(0.55, 0.55, 0.58)
		b_root.add_child(ic)

		CCBLoader.set_text(bo.get("altTF"), str(meta.get("alt", "Scroll")))
		if bo.has("altTF") and bo["altTF"] is Label:
			bo["altTF"].position = Vector2(-70, 0)
			bo["altTF"].size = Vector2(140, 28)
			bo["altTF"].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			bo["altTF"].clip_text = true
			bo["altTF"].add_theme_font_size_override("font_size", 11)
			bo["altTF"].add_theme_color_override("font_color", GameData.get_rank_color(q).darkened(0.28))

		CCBLoader.set_text(bo.get("countTF"), "%d/%d" % [qty, need])
		if bo.has("countTF") and bo["countTF"] is Label:
			bo["countTF"].position = Vector2(-60, 28)
			bo["countTF"].size = Vector2(120, 22)
			bo["countTF"].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			bo["countTF"].add_theme_font_size_override("font_size", 13)
			bo["countTF"].add_theme_color_override("font_color", Color(0.14, 0.56, 0.16) if can_use else Color(0.76, 0.18, 0.14))

		if bo.has("btn0"): bo["btn0"].visible = not can_use
		if bo.has("btn"):
			bo["btn"].visible = can_use
			if can_use:
				var sc_id_c: int = sid
				CCBLoader.bind_click(bo["btn"], func():
					var rr: Dictionary = SaveManager.roll_scroll_skill(_school_hero_key, sc_id_c)
					if bool(rr.get("ok", false)):
						v.clear_popup()
						if school_root and is_instance_valid(school_root):
							_run_school_gacha_anim(school_root, school_o, school_harm, rr)
						else:
							v.refresh_hud()
							if bool(rr.get("replace", false)):
								v.open_skill_replace_new_popup(_school_hero_key, int(rr["sid"]), func(): open_school())
							else:
								v.open_gain_skill_popup(int(rr["sid"]), func(): open_school())
					else:
						v.toast(str(rr.get("msg", "Error")))
				)
		grid.add_child(cell)

# === MAILBOX ===
func open_mail() -> void:
	v.pages.enter(Pages.VIEW, "email", func(): open_mail())
	var list: Array = SaveManager.state["mails"].get("1", [])
	v.open_tabs_modal(["System Mail"], 0, func(_i: int): open_mail())
	if list.is_empty():
		var e := Label.new(); e.text = "No mail yet. Defeat a Tailed Beast or claim a Level Package!"
		e.add_theme_font_size_override("font_size", 16); e.add_theme_color_override("font_color", Color(0.36, 0.22, 0.10))
		v.body_container.add_child(e); return
	for m in list:
		var card := PanelContainer.new(); card.add_theme_stylebox_override("panel", GameData.make_9patch("iRGB32", "RGB_FF_04", 12.0, 12.0, 10.0))
		var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 12)
		var ic := TextureRect.new(); ic.texture = GameData.ui("ibutton", "letterImg"); ic.custom_minimum_size = Vector2(54, 44); ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(ic)
		var vb := VBoxContainer.new(); vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var tt := Label.new(); tt.text = str(m.get("a", "Mail")); tt.add_theme_font_size_override("font_size", 16); tt.add_theme_color_override("font_color", Color(0.28, 0.14, 0.06)); vb.add_child(tt)
		var bx := Label.new(); bx.text = str(m.get("x", "")); bx.autowrap_mode = TextServer.AUTOWRAP_WORD; bx.add_theme_font_size_override("font_size", 13); bx.add_theme_color_override("font_color", Color(0.45, 0.32, 0.18)); vb.add_child(bx)
		row.add_child(vb)
		var mid := int(m.get("id", 0))
		if int(m.get("n", 1)) == 3:
			var cl := TextureRect.new(); cl.texture = GameData.ui("iicon", "yilingqu")
			cl.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; cl.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			cl.custom_minimum_size = Vector2(96, 36); row.add_child(cl)
		else:
			row.add_child(GameData.make_tex_btn(GameData.ui("ibutton", "lingqu"), Vector2(104, 38), func():
				if SaveManager.claim_mail(mid): v.refresh_hud(); v.toast("Claimed!"); open_mail()
			))
		card.add_child(row); v.body_container.add_child(card)
