extends Control
## LoginScene: the last used server with PLAY, or the list of the four servers (= save slots).
const PagesPrompt := preload("res://scripts/ui/pages/PagesPrompt.gd")
const W := 1280.0
const H := 640.0
var _o: Dictionary = {}
var _slot := 1
var _host: Control
var _entering := false

func _ready() -> void:
	_host = Control.new(); _host.size = Vector2(W, H); add_child(_host)
	var res := CCBLoader.instantiate("login/LoginScene", Vector2(W, H)); _host.add_child(res["root"]); _o = res["outlets"]
	var ver := CCBLoader.label("v2.6.4", 20, Color.BLACK); ver.size = ver.get_minimum_size(); CCBLoader.place(_host, ver, W * 19 / 20, 30)
	_slot = _last_slot()
	CCBLoader.bind_click(_o["bt_enterGame"], _play); CCBLoader.bind_click(_o["ServerNameLayer"], _show_list); CCBLoader.bind_click(_o["bt_currentServer"], _show_entrance)
	_reset_button(); _account_button(); _save_tools_button(); GameData.play_bgm("start01"); _show_entrance()

func _slots() -> Array: return SaveManager.get_slot_summaries()

## The server played last; before that the first one that has a save.
func _last_slot() -> int:
	var c := ConfigFile.new()
	if c.load("user://login.cfg") == OK: return clampi(int(c.get_value("login", "slot", 1)), 1, 4)
	for s in _slots():
		if s["has_save"] and not s["is_new"]: return int(s["id"])
	return 4

func _layer(k: String) -> void:
	for n in ["EntranceLayer", "ServerListLayer"]: _show_tree(_o[n], n == k)

## switchLayer: shows or hides a layer together with its direct children, which the layout keeps hidden.
func _show_tree(n: Control, on: bool) -> void:
	n.visible = on
	for c in n.get_children():
		if c is Control: c.visible = on

func _show_entrance() -> void:
	_layer("EntranceLayer"); var s: Dictionary = _slots()[_slot - 1]
	CCBLoader.set_text(_o["SIdTTF"], str(_slot))
	var l: Label = _o["SNameTTF"]; l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.add_theme_font_size_override("font_size", 18)
	CCBLoader.set_text(l, "New Game" if s["is_new"] else "%s  Lv.%d" % [s["name"], s["lv"]])

func _show_list() -> void:
	_layer("ServerListLayer"); var last: Control = _o["LastServerLayer"]; var all: Control = _o["AllServersLayer"]
	for l in [last, all]:
		for c in l.get_children():
			if c.has_meta("row"): c.queue_free()
	_line(last, _slot, 0.0)
	for id in range(4, 0, -1):
		var c := _line(all, id, all.size.y - 7.0 - 60.0 * (5 - id) + 14.0)
		CCBLoader.bind_click(c, func(): _slot = id; _show_entrance())

## ServerLine with the colours and texts of the web version's save slots.
func _line(parent: Control, id: int, y: float) -> Control:
	var s: Dictionary = _slots()[id - 1]; var used: bool = s["has_save"] and not s["is_new"]; var fresh: bool = s["has_save"] and s["is_new"]
	var c := Control.new(); c.size = Vector2(400, 60); c.set_meta("row", true); parent.add_child(c); c.position = Vector2(0, parent.size.y - y - 60.0)
	var r := CCBLoader.instantiate("login/ServerLine", c.size); c.add_child(r["root"]); var o: Dictionary = r["outlets"]
	r["root"].position = Vector2(0, c.size.y - (r["root"].size.y if r["root"].size.y > 0.5 else 0.0))
	if parent == _o["LastServerLayer"] and o.has("loginedTTF"): o["loginedTTF"].visible = false
	var col := Color8(255, 224, 120) if used else Color8(134, 239, 172)
	for e in [["SServerIdTTF", str(id), 22, col], ["SServerNameTTF", str(s["name"]) if used else ("New Game" if fresh else "Empty Slot"), 18, col],
		["STipTTF", "Lv.%d" % s["lv"] if s["has_save"] else "New", 20, Color8(253, 224, 71) if used else Color8(110, 231, 183)]]:
		var l: Label = o[e[0]]; l.add_theme_font_size_override("font_size", e[2]); l.add_theme_color_override("font_color", e[3]); CCBLoader.set_text(l, e[1])
	o["STipTTF"].horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; o["STipTTF"].position.x -= 5.0; o["STipTTF"].size.x = 90.0
	return c

func _play() -> void:
	if _entering: return
	_entering = true
	GameData.play_sfx("japaneseknock")
	var c := ConfigFile.new(); c.set_value("login", "slot", _slot); c.save("user://login.cfg")
	if _slots()[_slot - 1]["has_save"]: SaveManager.load_slot(_slot)
	else: SaveManager.start_new_game(_slot, "")
	var ov := PagesPrompt.build_game_load(_host)
	ov.z_index = 80
	GameData.stop_bgm()
	GameData.play_sfx("drums")
	get_tree().create_timer(0.9).timeout.connect(func():
		get_tree().change_scene_to_file("res://scenes/Village.tscn"))

## Offline account dialog using login/RegisterBox and user://account.cfg.
func _account_button() -> void:
	var ab := Button.new(); ab.text = "Account"; ab.focus_mode = Control.FOCUS_NONE; ab.add_theme_font_size_override("font_size", 13); ab.modulate.a = 0.85
	ab.size = Vector2(90, 28); ab.position = Vector2(W - 218, 8); _host.add_child(ab)
	ab.pressed.connect(_open_account_dialog)

func _open_account_dialog() -> void:
	if _host.has_node("AccountModal"): return
	var modal := Control.new(); modal.name = "AccountModal"; modal.size = Vector2(W, H); modal.z_index = 40; _host.add_child(modal)
	var dim := ColorRect.new(); dim.color = Color(0, 0, 0, 0.55); dim.size = Vector2(W, H); modal.add_child(dim)
	var res := CCBLoader.instantiate("login/RegisterBox", Vector2(W, H)); modal.add_child(res["root"])
	var ao: Dictionary = res["outlets"]
	var cfg := ConfigFile.new(); cfg.load("user://account.cfg")
	var mail_ed := LineEdit.new(); mail_ed.size = Vector2(320, 44); mail_ed.placeholder_text = "Email address"; mail_ed.text = str(cfg.get_value("account", "email", ""))
	ao["MailTTFLayer"].add_child(mail_ed)
	var pwd_ed := LineEdit.new(); pwd_ed.size = Vector2(320, 44); pwd_ed.placeholder_text = "Password"; pwd_ed.secret = true
	ao["PWDTTFLayer"].add_child(pwd_ed)
	var tip := func(msg: String, close_all: bool = false):
		var tr_res := CCBLoader.instantiate("scene/TipSceneCCB", Vector2.ZERO)
		var troot: Control = tr_res["root"]; troot.position = Vector2(640, 320); troot.z_index = 60; modal.add_child(troot)
		var to: Dictionary = tr_res["outlets"]
		CCBLoader.set_text(to["txtTF"], msg)
		if to.has("cancelBtn"): to["cancelBtn"].visible = false
		var ok_cb := func():
			troot.queue_free()
			if close_all and is_instance_valid(modal): modal.queue_free()
		CCBLoader.bind_click(to["okBtn"], ok_cb)
		if to.has("closeBtn"): CCBLoader.bind_click(to["closeBtn"], ok_cb)
	CCBLoader.bind_click(ao["closeBtn"], modal.queue_free)
	CCBLoader.bind_click(ao["bt_register"], func():
		var em: String = mail_ed.text.strip_edges(); var pw: String = pwd_ed.text
		if em.length() < 3 or not em.contains("@"): tip.call("Please enter a valid email address."); return
		if pw.length() < 4: tip.call("Password must be at least 4 characters."); return
		cfg.set_value("account", "email", em); cfg.set_value("account", "password", pw); cfg.save("user://account.cfg")
		tip.call("Account registered locally for %s." % em, true))
	CCBLoader.bind_click(ao["bt_login"], func():
		var saved_em: String = str(cfg.get_value("account", "email", "")); var saved_pw: String = str(cfg.get_value("account", "password", ""))
		if saved_em.is_empty(): tip.call("No local account registered yet. Tap Register first."); return
		if mail_ed.text.strip_edges() != saved_em or pwd_ed.text != saved_pw: tip.call("Email or password does not match."); return
		tip.call("Logged in as %s." % saved_em, true))

## "Save Tools" button: Import/Export Save JSON + Account Builder for creating custom offline saves.
func _save_tools_button() -> void:
	var sb := Button.new(); sb.text = "Save Tools"; sb.focus_mode = Control.FOCUS_NONE; sb.add_theme_font_size_override("font_size", 13); sb.modulate.a = 0.88
	sb.size = Vector2(102, 28); sb.position = Vector2(W - 328, 8); _host.add_child(sb)
	sb.pressed.connect(_open_save_tools_modal)

func _open_save_tools_modal() -> void:
	if _host.has_node("SaveToolsModal"): return
	var modal := Control.new(); modal.name = "SaveToolsModal"; modal.size = Vector2(W, H); modal.z_index = 45; _host.add_child(modal)
	var dim := ColorRect.new(); dim.color = Color(0, 0, 0, 0.65); dim.size = Vector2(W, H); modal.add_child(dim)
	var panel := PanelContainer.new(); panel.size = Vector2(880, 540); panel.position = Vector2((W - 880.0) * 0.5, (H - 540.0) * 0.5); modal.add_child(panel)
	var bg_st := StyleBoxFlat.new(); bg_st.bg_color = Color8(42, 34, 28); bg_st.border_color = Color8(212, 168, 76)
	bg_st.set_border_width_all(2); bg_st.set_corner_radius_all(10); bg_st.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", bg_st)
	var root_v := VBoxContainer.new(); root_v.add_theme_constant_override("separation", 10); panel.add_child(root_v)

	# Header
	var hdr := HBoxContainer.new(); root_v.add_child(hdr)
	var title := Label.new(); title.text = "Save Tools (Offline)"; title.add_theme_font_size_override("font_size", 20); title.add_theme_color_override("font_color", Color8(255, 224, 120))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL; hdr.add_child(title)
	var slot_lbl := Label.new(); slot_lbl.text = "Target Slot:"; slot_lbl.add_theme_color_override("font_color", Color.WHITE); hdr.add_child(slot_lbl)
	var slot_opt := OptionButton.new()
	for si in range(1, 5): slot_opt.add_item("Slot %d" % si, si)
	slot_opt.select(clampi(_slot - 1, 0, 3)); hdr.add_child(slot_opt)
	var close_btn := Button.new(); close_btn.text = "Close"; close_btn.custom_minimum_size = Vector2(76, 32); close_btn.pressed.connect(modal.queue_free); hdr.add_child(close_btn)

	# Tabs
	var tabs := TabContainer.new(); tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL; root_v.add_child(tabs)

	# --- TAB 1: Import / Export JSON ---
	var ie_tab := VBoxContainer.new(); ie_tab.name = "Import / Export JSON"; ie_tab.add_theme_constant_override("separation", 8); tabs.add_child(ie_tab)
	var ie_note := Label.new(); ie_note.text = "Export a slot as JSON to back up/share, or paste a save JSON below and tap Import."
	ie_note.add_theme_font_size_override("font_size", 13); ie_note.add_theme_color_override("font_color", Color8(220, 210, 195)); ie_tab.add_child(ie_note)
	var ie_bar := HBoxContainer.new(); ie_bar.add_theme_constant_override("separation", 8); ie_tab.add_child(ie_bar)
	var json_box := TextEdit.new(); json_box.size_flags_vertical = Control.SIZE_EXPAND_FILL; json_box.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	json_box.placeholder_text = "Paste save JSON here, or tap Export to fill this box..."
	var ie_status := Label.new(); ie_status.text = ""; ie_status.add_theme_color_override("font_color", Color8(134, 239, 172))
	var exp_btn := Button.new(); exp_btn.text = "Export to Clipboard"; exp_btn.custom_minimum_size = Vector2(170, 34)
	exp_btn.pressed.connect(func():
		var tid := slot_opt.get_selected_id()
		var js := SaveManager.export_slot_json(tid)
		if js.is_empty():
			ie_status.add_theme_color_override("font_color", Color8(252, 165, 165))
			ie_status.text = "Slot %d is empty." % tid
			return
		json_box.text = js
		DisplayServer.clipboard_set(js)
		ie_status.add_theme_color_override("font_color", Color8(134, 239, 172))
		ie_status.text = "Exported Slot %d (%d chars) to clipboard." % [tid, js.length()])
	var paste_btn := Button.new(); paste_btn.text = "Paste from Clipboard"; paste_btn.custom_minimum_size = Vector2(170, 34)
	paste_btn.pressed.connect(func():
		json_box.text = DisplayServer.clipboard_get()
		ie_status.add_theme_color_override("font_color", Color8(253, 224, 71))
		ie_status.text = "Pasted %d chars from clipboard." % json_box.text.length())
	var imp_btn := Button.new(); imp_btn.text = "Import JSON into Slot"; imp_btn.custom_minimum_size = Vector2(180, 34)
	imp_btn.pressed.connect(func():
		var tid := slot_opt.get_selected_id()
		var res := SaveManager.import_slot_json(tid, json_box.text)
		if not bool(res.get("ok", false)):
			ie_status.add_theme_color_override("font_color", Color8(252, 165, 165))
			ie_status.text = str(res.get("msg", "Import failed."))
			return
		_slot = tid; _show_entrance()
		ie_status.add_theme_color_override("font_color", Color8(134, 239, 172))
		ie_status.text = "Imported '%s' (Lv.%d) into Slot %d!" % [str(res["name"]), int(res["lv"]), tid])
	ie_bar.add_child(exp_btn); ie_bar.add_child(paste_btn); ie_bar.add_child(imp_btn)
	ie_tab.add_child(json_box); ie_tab.add_child(ie_status)

	# --- TAB 2: Account Builder ---
	var ab_tab := VBoxContainer.new(); ab_tab.name = "Account Builder"; ab_tab.add_theme_constant_override("separation", 8); tabs.add_child(ab_tab)
	var row1 := HBoxContainer.new(); row1.add_theme_constant_override("separation", 10); ab_tab.add_child(row1)
	var nm_ed := LineEdit.new(); nm_ed.placeholder_text = "Player Name"; nm_ed.text = "Shinobi"; nm_ed.custom_minimum_size = Vector2(180, 32)
	var lv_sp := SpinBox.new(); lv_sp.min_value = 1; lv_sp.max_value = 120; lv_sp.value = 50; lv_sp.prefix = "Lv."; lv_sp.custom_minimum_size = Vector2(100, 32)
	var vip_sp := SpinBox.new(); vip_sp.min_value = 0; vip_sp.max_value = 12; vip_sp.value = 0; vip_sp.prefix = "VIP "; vip_sp.custom_minimum_size = Vector2(100, 32)
	var ch_sp := SpinBox.new(); ch_sp.min_value = 1; ch_sp.max_value = 14; ch_sp.value = 1; ch_sp.prefix = "Ch."; ch_sp.custom_minimum_size = Vector2(96, 32)
	var hlv_sp := SpinBox.new(); hlv_sp.min_value = 1; hlv_sp.max_value = 120; hlv_sp.value = 50; hlv_sp.prefix = "HeroLv "; hlv_sp.custom_minimum_size = Vector2(120, 32)
	var qlv_sp := SpinBox.new(); qlv_sp.min_value = 0; qlv_sp.max_value = 20; qlv_sp.value = 0; qlv_sp.prefix = "+"; qlv_sp.custom_minimum_size = Vector2(88, 32)
	row1.add_child(nm_ed); row1.add_child(lv_sp); row1.add_child(vip_sp); row1.add_child(ch_sp); row1.add_child(hlv_sp); row1.add_child(qlv_sp)

	var row2 := HBoxContainer.new(); row2.add_theme_constant_override("separation", 10); ab_tab.add_child(row2)
	var gold_sp := SpinBox.new(); gold_sp.min_value = 0; gold_sp.max_value = 99999999; gold_sp.step = 500; gold_sp.value = 5000; gold_sp.prefix = "Gold "; gold_sp.custom_minimum_size = Vector2(165, 32)
	var sil_sp := SpinBox.new(); sil_sp.min_value = 0; sil_sp.max_value = 999999999; sil_sp.step = 10000; sil_sp.value = 500000; sil_sp.prefix = "Silver "; sil_sp.custom_minimum_size = Vector2(190, 32)
	var gear_opt := OptionButton.new(); gear_opt.custom_minimum_size = Vector2(170, 32)
	for gpair in [["Gear: None", 0], ["Gear: A", 4], ["Gear: S", 5], ["Gear: SS", 6], ["Gear: SSS", 7], ["Gear: UR", 8]]:
		gear_opt.add_item(str(gpair[0]), int(gpair[1]))
	gear_opt.select(0)
	var search_ed := LineEdit.new(); search_ed.placeholder_text = "Search ninja name..."; search_ed.size_flags_horizontal = Control.SIZE_EXPAND_FILL; search_ed.custom_minimum_size = Vector2(160, 32)
	row2.add_child(gold_sp); row2.add_child(sil_sp); row2.add_child(gear_opt); row2.add_child(search_ed)

	var sel_ids: Array[int] = []
	var sel_lbl := Label.new(); sel_lbl.text = "Selected (0/5): (defaults to Naruto)"; sel_lbl.add_theme_font_size_override("font_size", 13); sel_lbl.add_theme_color_override("font_color", Color8(253, 224, 71)); ab_tab.add_child(sel_lbl)
	var update_sel := func():
		if sel_ids.is_empty():
			sel_lbl.text = "Selected (0/5): (defaults to Naruto)"
			return
		var names: Array[String] = []
		for rid in sel_ids: names.append(str(GameData.get_role(rid).get("alt", "#%d" % rid)))
		sel_lbl.text = "Selected (%d/5): %s" % [sel_ids.size(), ", ".join(names)]

	var sc := ScrollContainer.new(); sc.size_flags_vertical = Control.SIZE_EXPAND_FILL; sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; ab_tab.add_child(sc)
	var grid := GridContainer.new(); grid.columns = 3; grid.add_theme_constant_override("h_separation", 8); grid.add_theme_constant_override("v_separation", 6); grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sc.add_child(grid)

	var role_list: Array = []
	for rk in GameData.roles.keys():
		var r: Dictionary = GameData.roles[rk]
		role_list.append({"id": int(rk), "name": str(r.get("alt", "Ninja")), "q": int(r.get("quality", 1))})
	role_list.sort_custom(func(a, b): return a["q"] > b["q"] if a["q"] != b["q"] else a["name"] < b["name"])

	var fill_roles := func(flt: String):
		for ch in grid.get_children(): ch.queue_free()
		var q_low := flt.strip_edges().to_lower()
		var shown := 0
		for entry in role_list:
			var rnm: String = str(entry["name"])
			if not q_low.is_empty() and not rnm.to_lower().contains(q_low): continue
			var rid: int = int(entry["id"])
			var rk_lbl := GameData.get_rank_label(int(entry["q"]))
			var btn := Button.new(); btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL; btn.custom_minimum_size = Vector2(240, 32)
			btn.text = "%s[%s] %s" % ["✓ " if sel_ids.has(rid) else "", rk_lbl, rnm]
			btn.add_theme_color_override("font_color", GameData.get_rank_color(int(entry["q"])))
			btn.pressed.connect(func():
				if sel_ids.has(rid): sel_ids.erase(rid)
				elif sel_ids.size() < 5: sel_ids.append(rid)
				btn.text = "%s[%s] %s" % ["✓ " if sel_ids.has(rid) else "", rk_lbl, rnm]
				update_sel.call())
			grid.add_child(btn)
			shown += 1
			if shown >= 90: break
	fill_roles.call("")
	search_ed.text_changed.connect(func(nt: String): fill_roles.call(nt))

	var b_foot := HBoxContainer.new(); b_foot.add_theme_constant_override("separation", 10); ab_tab.add_child(b_foot)
	var ab_status := Label.new(); ab_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL; ab_status.add_theme_color_override("font_color", Color8(134, 239, 172)); b_foot.add_child(ab_status)
	var build_btn := Button.new(); build_btn.text = "Create Save in Slot"; build_btn.custom_minimum_size = Vector2(180, 36)
	build_btn.pressed.connect(func():
		var tid := slot_opt.get_selected_id()
		var res := SaveManager.build_custom_slot(tid, {
			"name": nm_ed.text,
			"lv": int(lv_sp.value),
			"vipLv": int(vip_sp.value),
			"chapter": int(ch_sp.value),
			"hero_lv": int(hlv_sp.value),
			"hero_qlv": int(qlv_sp.value),
			"gold": int(gold_sp.value),
			"silver": int(sil_sp.value),
			"gear_quality": gear_opt.get_selected_id(),
			"hero_ids": sel_ids
		})
		if bool(res.get("ok", false)):
			_slot = tid; _show_entrance()
			modal.queue_free()
		else:
			ab_status.text = "Failed to build save.")
	b_foot.add_child(build_btn)

## "Reset Save" of the bar above the web game: clears the chosen server after a second tap.
func _reset_button() -> void:
	var b := Button.new(); b.text = "Reset Save"; b.focus_mode = Control.FOCUS_NONE; b.add_theme_font_size_override("font_size", 13); b.modulate.a = 0.75
	b.size = Vector2(110, 28); b.position = Vector2(W - 120, 8); _host.add_child(b)
	b.pressed.connect(func():
		if b.text == "Reset Save": b.text = "Reset server %d?" % _slot; get_tree().create_timer(3.0).timeout.connect(func(): if is_instance_valid(b): b.text = "Reset Save"); return
		SaveManager.reset_slot(_slot); b.text = "Reset Save"; _show_entrance())
