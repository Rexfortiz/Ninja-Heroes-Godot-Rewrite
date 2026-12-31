extends RefCounted
## Dialogue, reward popup, settings, rename, combat-power tips, mail, chat.
const Social := preload("res://scripts/ui/pages/PagesSocial.gd")
var p: Pages
var v
var chat := {1: [], 2: [], 3: []}

func _init(pages_) -> void: p = pages_; v = pages_.v

func pages() -> Dictionary:
	return {
		"dialogue": [Pages.VIEW, open_dialogue], "gainItem": [Pages.TIP, open_gain], "shezhi": [Pages.PROMPT, open_settings],
		"rename": [Pages.PROMPT, open_rename], "score": [Pages.PROMPT, open_score], "cardCode": [Pages.TIP, open_card],
		"tiroGonggao": [Pages.TIP, open_tiro_notice], "email": [Pages.VIEW, open_mail], "emailInbox": [Pages.VIEW, open_mail],
		"letter": [Pages.TIP, open_letter], "chat": [Pages.VIEW, open_chat],
		"loading": [Pages.TIP, open_loading], "gameLoad": [Pages.PROMPT, open_game_load], "upLevel": [Pages.PROMPT, open_up_level],
		"loginTip": [Pages.TIP, open_login_tip], "register": [Pages.PROMPT, open_register],
		"bindingAccount": [Pages.PROMPT, open_binding_account], "changePwd": [Pages.PROMPT, open_change_pwd],
	}

# === DIALOGUE ===
## a: {id, done: Callable, goto: Callable, rid, cid}
func open_dialogue(a) -> void:
	var d: Dictionary = a if a is Dictionary else {"id": int(a) if a != null else 200101}
	var talk: Array = p.npc_talk.get(int(d.get("id", 0)), [])
	var res := p.ccb(Pages.VIEW, "dialogue", "scene/DialogueScene", Vector2.ZERO, Callable(), 0.0)
	var o: Dictionary = res["outlets"]; var root: Control = res["root"]
	var bg: Control = o["bg"]; var tf: Label = o["txtTF"]
	bg.pivot_offset = Vector2(0, bg.size.y); bg.scale.x = 1280.0 / bg.size.x; bg.z_index = 10
	o["nameBg"].z_index = 11; o["gotoBtn"].z_index = 13; tf.z_index = 12
	o["gotoBtn"].visible = false
	tf.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; tf.custom_minimum_size.x = 1160; tf.size = Vector2(1160, 0)
	var finish := func():
		p.close(Pages.VIEW)
		if d.get("done") is Callable and d["done"].is_valid(): d["done"].call()
	if talk.is_empty(): finish.call(); return
	var st := {"i": 0, "img": null, "nm": null}
	var step := func():
		if st["i"] >= talk.size(): finish.call(); return
		var t: Dictionary = talk[st["i"]]; st["i"] += 1
		if st["i"] == talk.size() and d.get("goto") is Callable: o["gotoBtn"].visible = true
		for k in ["img", "nm"]: if st[k]: st[k].queue_free(); st[k] = null
		tf.text = str(t.get("NpcWords", "")).replace("\\n", "\n")
		var im := ""; var nm := ""
		if d.has("rid") and int(t.get("myRoleId", 0)) == 1:
			nm = str(GameData.get_role(int(d["rid"])).get("xmlfile", "")); im = nm
			var cs: Dictionary = GameData.costumes.get(int(d.get("cid", 0)), {}) if GameData.get("costumes") is Dictionary else {}
			if not cs.is_empty(): im = str(cs.get("xmlfile", im))
		if im == "":
			if str(t.get("url", "")) != "": im = str(t["url"]); nm = str(t.get("name", ""))
			else: nm = str(GameData.get_role(int(t.get("roleId", 0))).get("xmlfile", "")); im = nm
		var tx := GameData.load_tex("res://assets/dialogues/%s_d.png" % im)
		if tx:
			var s := CCBLoader.sprite(tx, 1.5); var left := int(t.get("leftRight", 0)) == 0
			CCBLoader.place(root, s, 64 if left else 1216, 40, 0 if left else 1, 0)
			s.flip_h = not left; s.z_index = 1; s.mouse_filter = Control.MOUSE_FILTER_IGNORE; st["img"] = s
		var nt := GameData.load_tex("res://assets/ui_loose/roleName/%s_n.png" % nm)
		if nt:
			var s2 := CCBLoader.sprite(nt); CCBLoader.place(root, s2, 300, bg.size.y + 5); s2.z_index = 15; st["nm"] = s2
	var b := Button.new(); b.flat = true; b.size = Vector2(1280, 640); b.focus_mode = Control.FOCUS_NONE; b.z_index = 20
	b.pressed.connect(func():
		if o["gotoBtn"].visible: p.close(Pages.VIEW); d["goto"].call()
		else: step.call())
	p.host[Pages.VIEW].add_child(b)
	step.call()

# === VILLAGE LEVEL UP ===
## a: result of SaveManager.add_player_exp
func open_up_level(a = null) -> void:
	var d: Dictionary = a if a is Dictionary else {}
	var pl := SaveManager.get_player(); var new_lv := int(d.get("new_lv", p.lv())); var old := int(d.get("old_lv", new_lv))
	var o: Dictionary = p.ccb(Pages.PROMPT, "upLevel", "scene/UserUpLevelCCB", Vector2(640, 320))["outlets"]
	for i in range(4): p.set_text(o, "t%d" % i, p.text(3138 + i))
	for k in ["lv0", "rLv0"]: p.set_text(o, k, old)
	for k in ["lv1", "rLv1"]: p.set_text(o, k, new_lv)
	var en := int(pl.get("energy", 0)); var used := 0
	var names: Array = []; var ids: Array = []
	for l in range(old + 1, new_lv + 1):
		used += l
		for b in GameData.buildings:
			if int(b.get("show", 1)) != 0 and int(str(b.get("upLevel", "0")).split("|")[0]) == l: names.append(str(b.get("name", ""))); ids.append(int(b["id"])); break
	p.set_text(o, "energy0", int(d.get("old_energy", maxi(0, en - used))))
	p.set_text(o, "energy1", int(d.get("new_energy", en)))
	p.set_text(o, "buildTF", p.text(6051) if names.is_empty() else ",".join(names))
	if o.has("buildTF") and o["buildTF"] is Label and names.size() > 2:
		(o["buildTF"] as Label).add_theme_font_size_override("font_size", 16)
	var home: bool = str(p.cur[Pages.MAIN].get("name", "")) == "home"
	p.show(o, "gotoBtn", not ids.is_empty() and not home); p.show(o, "okBtn", ids.is_empty() or home)
	p.click(o, "okBtn", func():
		p.close(Pages.PROMPT)
		v.refresh_hud())
	p.click(o, "gotoBtn", func(): p.go_home())

# === REWARD POPUP ===
## a: [[id, n]…] or {id: n}, or {list, done, skip} while boxes are opened in a row
func open_gain(a) -> void:
	var list: Array = []; var more: Dictionary = a if a is Dictionary and a.has("list") else {}
	if not more.is_empty(): list = more["list"]
	elif a is Dictionary: for k in a: list.append([k, a[k]])
	elif a is Array: list = a
	if list.is_empty(): return
	var one := list.size() == 1
	var many := list.size() > 6
	var res := p.ccb(Pages.TIP, "gainItem", "scene/GainItemCCB1" if one else "scene/GainItemCCB", Vector2(640, 320))
	var o: Dictionary = res["outlets"]; var root: Control = res["root"]
	if many:
		for i in range(6):
			p.show(o, "item%d" % i, false)
			p.show(o, "alt%d" % i, false)
		var sc := ScrollContainer.new()
		sc.name = "gainScroll"
		sc.position = Vector2(-220.0, -148.0)
		sc.size = Vector2(440.0, 294.0)
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		root.add_child(sc)
		var grid := GridContainer.new()
		grid.columns = 3
		grid.add_theme_constant_override("h_separation", 12)
		grid.add_theme_constant_override("v_separation", 10)
		sc.add_child(grid)
		for entry in list:
			var cell := Control.new()
			cell.custom_minimum_size = Vector2(132.0, 122.0)
			cell.size = Vector2(132.0, 122.0)
			cell.mouse_filter = Control.MOUSE_FILTER_PASS
			grid.add_child(cell)
			p.item_box(cell, entry[0], 1, 66.0, 84.0, 64.0)
			var n_cnt: int = int(entry[1])
			var nm_txt: String = str(p.prop(entry[0])["alt"])
			var lbl := CCBLoader.label("%s X%d" % [nm_txt, n_cnt] if n_cnt > 1 else nm_txt, 14, Color.BLACK, false, 126.0, HORIZONTAL_ALIGNMENT_CENTER)
			lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
			lbl.size = Vector2(126.0, 44.0)
			lbl.position = Vector2(3.0, 74.0)
			cell.add_child(lbl)
	else:
		for i in range(1 if one else 6):
			var at: Vector2 = o["item%d" % i].get_meta("cocos_pos")
			if i >= list.size(): p.set_text(o, "alt%d" % i, ""); continue
			p.item_box(root, list[i][0], 1, at.x, at.y, 96.0 if one else 64.0)
			var n := int(list[i][1]); var nm := str(p.prop(list[i][0])["alt"])
			p.set_text(o, "alt%d" % i, "%s X%d" % [nm, n] if n > 1 else nm)
	p.show(o, "hulueBtn", more.has("skip"))
	if one: p.mv(o["okBtn"], -86 if more.has("skip") else 0, -196)
	p.click(o, "hulueBtn", func(): p.close(Pages.TIP); more["skip"].call())
	p.click(o, "okBtn", func():
		p.close(Pages.TIP)
		if more.has("done"): more["done"].call())

func open_loading(_a = null) -> void:
	var h := p.enter(Pages.TIP, "loading")
	p.add_dim(h, 0.4)
	var s := CCBLoader.sprite(GameData.ui("iicon", "loading"))
	CCBLoader.place(h, s, 640, 320)
	s.create_tween().set_loops().tween_property(s, "rotation", TAU, 1.0).from(0.0)

static func build_game_load(parent: Control) -> Control:
	var wrap := Control.new()
	wrap.name = "GameLoadingOverlay"
	wrap.size = Vector2(1280.0, 640.0)
	wrap.mouse_filter = Control.MOUSE_FILTER_STOP
	var b := ColorRect.new()
	b.color = Color.BLACK
	b.size = Vector2(1280.0, 640.0)
	wrap.add_child(b)
	var res := CCBLoader.instantiate("game/GameLoading", Vector2(1280.0, 640.0))
	var root: Control = res["root"]
	var go: Dictionary = res["outlets"]
	wrap.add_child(root)
	# Pick a random deployed hero, falling back to Naruto ("mingren")
	var heros: Dictionary = SaveManager.get_heros()
	var dkeys: Array = SaveManager.get_deploy_keys().filter(func(k): return k != null and heros.has(GameData.hkey(k)))
	var run_xml: String = "mingren"
	if not dkeys.is_empty():
		var hrow: Dictionary = heros[GameData.hkey(dkeys.pick_random())]
		run_xml = GameData.get_hero_display_xml(hrow)
	var bg_node: Control = go.get("bg", null)
	var cpos: Vector2 = bg_node.get_meta("cocos_pos", Vector2(626.67, 320.0)) if bg_node != null else Vector2(626.67, 320.0)
	var runner := ChibiArmature.new()
	runner.name = "loadingRunner"
	runner.z_index = 1
	root.add_child(runner)
	runner.setup(run_xml, -1, 1.0, "paobu")
	runner.rotation_degrees = 15.0
	runner.speed = 1.5
	runner.position = Vector2(cpos.x + 70.0, 640.0 - (cpos.y + 80.0))
	parent.add_child(wrap)
	return wrap

func open_game_load(done = null) -> void:
	var h := p.enter(Pages.PROMPT, "gameLoad")
	var ov := build_game_load(h)
	var cb := Callable()
	var abort_cb := Callable()
	var duration: float = 1.0
	if done is Callable:
		cb = done
	elif done is Dictionary:
		var dcb = done.get("done", null)
		if dcb is Callable:
			cb = dcb
		var acb = done.get("abort", null)
		if acb is Callable:
			abort_cb = acb
		duration = float(done.get("duration", 1.0))
	var finished := [false]
	if abort_cb.is_valid():
		ov.tree_exiting.connect(func():
			if not bool(finished[0]) and abort_cb.is_valid():
				abort_cb.call())
	if cb.is_valid():
		h.get_tree().create_timer(duration).timeout.connect(func():
			if bool(finished[0]) or not p.is_open("gameLoad"):
				return
			finished[0] = true
			cb.call()
			if p.is_open("gameLoad"):
				p.close(Pages.PROMPT))

# === ACCOUNT & LOGIN DIALOGS (local offline user://account.cfg) ===
func _load_account_cfg() -> ConfigFile:
	var c := ConfigFile.new()
	c.load("user://account.cfg")
	return c

func open_login_tip(a = null) -> void:
	var msg: String = str(a.get("text", "")) if a is Dictionary else str(a if a != null else "")
	var done_cb: Callable = a.get("done", Callable()) if a is Dictionary else Callable()
	var res := p.ccb(Pages.TIP, "loginTip", "scene/TipSceneCCB", Vector2(640, 320))
	var to: Dictionary = res["outlets"]
	p.set_text(to, "txtTF", msg)
	p.show(to, "cancelBtn", false)
	var finish := func():
		p.close(Pages.TIP)
		if done_cb.is_valid(): done_cb.call()
	p.click(to, "okBtn", finish)
	p.click(to, "closeBtn", finish)

func _open_account_box(page_nm: String, mode: String, on_done: Callable = Callable()) -> void:
	var res := p.ccb(Pages.PROMPT, page_nm, "login/RegisterBox", Vector2(0, 0))
	var ao: Dictionary = res["outlets"]
	var cfg: ConfigFile = _load_account_cfg()
	var saved_mail: String = str(cfg.get_value("account", "email", ""))
	var saved_pwd: String = str(cfg.get_value("account", "password", ""))
	var mail_layer: Control = ao["MailTTFLayer"]
	var pwd_layer: Control = ao["PWDTTFLayer"]
	var mail_ed := p.edit_box(mail_layer, 0, 0, 320, 44, "Old password" if mode == "changePwd" else "Email address", 64)
	var pwd_ed := p.edit_box(pwd_layer, 0, 0, 320, 44, "New password" if mode == "changePwd" else "Password", 32)
	pwd_ed.secret = true
	if mode == "changePwd":
		mail_ed.secret = true
	elif not saved_mail.is_empty():
		mail_ed.text = saved_mail
	p.click(ao, "closeBtn", func(): p.close(Pages.PROMPT))
	if mode == "register":
		p.click(ao, "bt_register", func():
			var em: String = mail_ed.text.strip_edges()
			var pw: String = pwd_ed.text
			if em.length() < 3 or not em.contains("@"):
				open_login_tip({"text": "Please enter a valid email address."}); return
			if pw.length() < 4:
				open_login_tip({"text": "Password must be at least 4 characters."}); return
			cfg.set_value("account", "email", em); cfg.set_value("account", "password", pw); cfg.save("user://account.cfg")
			open_login_tip({"text": "Account registered locally for %s." % em, "done": func(): p.close(Pages.PROMPT); if on_done.is_valid(): on_done.call()}))
		p.click(ao, "bt_login", func():
			var em: String = mail_ed.text.strip_edges()
			var pw: String = pwd_ed.text
			if saved_mail.is_empty():
				open_login_tip({"text": "No local account registered yet. Tap Register first."}); return
			if em != saved_mail or pw != saved_pwd:
				open_login_tip({"text": "Email or password does not match the local account."}); return
			open_login_tip({"text": "Logged in as %s." % em, "done": func(): p.close(Pages.PROMPT); if on_done.is_valid(): on_done.call()}))
	elif mode == "bindingAccount":
		p.show(ao, "bt_login", false)
		p.click(ao, "bt_register", func():
			var em: String = mail_ed.text.strip_edges()
			var pw: String = pwd_ed.text
			if em.length() < 3 or not em.contains("@"):
				open_login_tip({"text": "Please enter a valid email address."}); return
			if pw.length() < 4:
				open_login_tip({"text": "Password must be at least 4 characters."}); return
			cfg.set_value("account", "email", em); cfg.set_value("account", "password", pw); cfg.set_value("account", "bound", true); cfg.save("user://account.cfg")
			open_login_tip({"text": "Account bound locally to %s." % em, "done": func(): p.close(Pages.PROMPT); if on_done.is_valid(): on_done.call()}))
	else:
		p.show(ao, "bt_login", false)
		p.click(ao, "bt_register", func():
			var old_pw: String = mail_ed.text
			var new_pw: String = pwd_ed.text
			if not saved_pwd.is_empty() and old_pw != saved_pwd:
				open_login_tip({"text": "Current password is incorrect."}); return
			if new_pw.length() < 4:
				open_login_tip({"text": "New password must be at least 4 characters."}); return
			cfg.set_value("account", "password", new_pw); cfg.save("user://account.cfg")
			open_login_tip({"text": "Password updated locally.", "done": func(): p.close(Pages.PROMPT); if on_done.is_valid(): on_done.call()}))

func open_register(a = null) -> void:
	_open_account_box("register", "register", a.get("done", Callable()) if a is Dictionary else Callable())

func open_binding_account(a = null) -> void:
	_open_account_box("bindingAccount", "bindingAccount", a.get("done", Callable()) if a is Dictionary else Callable())

func open_change_pwd(a = null) -> void:
	_open_account_box("changePwd", "changePwd", a.get("done", Callable()) if a is Dictionary else Callable())

# === SETTINGS ===
func open_settings(_a = null) -> void:
	var res := p.ccb(Pages.PROMPT, "shezhi", "scene/SetUpScene", Vector2(640, 320), open_settings)
	var o: Dictionary = res["outlets"]
	p.click(o, "closeBtn", func(): p.close(Pages.PROMPT))
	for i in range(4):
		var t: Label = o["t%d" % i]
		var at: Vector2 = t.get_meta("cocos_pos")
		t.text = p.text([3150, 3151, 3152, 3153][i]); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT; t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.size = Vector2(191 if i == 3 else 190, 100); t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		t.position = Vector2(at.x - 95, -at.y - 50)
	p.show(o, "duihuanBtn", false)
	var snd := func():
		var muted: bool = GameData.is_muted()
		p.show(o, "soundBtnTF", not muted); p.show(o, "soundBtnTF0", muted)
	snd.call()
	p.click(o, "soundBtn", func(): GameData.set_muted(not GameData.is_muted()); snd.call())
	p.click(o, "loginBtn", func(): p.tip(p.text(1047), func(): SaveManager.save(); v.get_tree().change_scene_to_file("res://scenes/Main.tscn")))
	var joined := int(SaveManager.get_player().get("isJoint", 0)) == 1 # the web only offers renaming on merged servers
	p.show(o, "channelBtn", joined)
	p.click(o, "channelBtn", func(): p.go("rename", 1))
	var st: Dictionary = SaveManager.state.get_or_add("notice", {"0": 1, "1": 1, "2": 0, "3": 1})
	for i in range(4):
		var on := int(st.get(str(i), 1)) == 1
		p.show(o, "bg%d_1" % i, on); p.show(o, "bg%d_0" % i, not on)
		var flip := func(): st[str(i)] = 0 if on else 1; SaveManager.save(); open_settings()
		p.click(o, "bg%d_1" % i, flip); p.click(o, "bg%d_0" % i, flip)

func open_rename(type = null) -> void:
	var res := p.ccb(Pages.PROMPT, "rename", "scene/RenameScene", Vector2(640, 320))
	var o: Dictionary = res["outlets"]; var me := int(type) == 1 if type != null else true
	for k in ["nickNameTF", "nickNameTipTF"]: p.show(o, k, me)
	for k in ["clanNameTF", "clanNameTipTF"]: p.show(o, k, not me)
	var pl := SaveManager.get_player()
	var cost := 200 if int(pl.get("resetNameCount", 0)) > 0 else 0
	p.set_text(o, "renameCostTF", cost)
	var e := p.edit_box(o["inputRoot"], 0, -25, 340, 50, p.text(7130 if me else 7132), 12)
	var dice := CCBLoader.sprite(GameData.ui("ibutton", "shaizi"), 0.8)
	CCBLoader.place(o["inputRoot"], dice, 390, 0)
	CCBLoader.bind_click(dice, func(): e.text = _random_name())
	p.click(o, "closeBtn", func(): p.close(Pages.PROMPT))
	p.click(o, "rename", func():
		if me and Time.get_unix_time_from_system() < float(pl.get("resetNameTime", 0)) + 432000.0: v.toast(p.text(7129)); return
		if cost > 0 and int(pl.get("gold", 0)) < cost: v.toast(p.text(1020)); return
		var n := e.text.strip_edges()
		if n.length() < 2 or n.length() > 12: v.toast(p.text(1014)); return
		var rx := RegEx.create_from_string("^[0-9A-Za-z]{2,12}$")
		if rx.search(n) == null: v.toast(p.text(1015)); return
		if cost > 0: pl["gold"] = int(pl["gold"]) - cost
		if not me: SaveManager.state["clan"]["name"] = n; SaveManager.save(); v.refresh_hud(); p.close(Pages.PROMPT); p.go("juntuanMain"); return
		pl["name"] = n; pl["resetNameCount"] = int(pl.get("resetNameCount", 0)) + 1; pl["resetNameTime"] = Time.get_unix_time_from_system()
		SaveManager.save(); v.refresh_hud(); p.close(Pages.PROMPT))

func _random_name() -> String:
	var rows := GameData._read_json_array("res://data/tables/Name.json")
	if rows.is_empty(): return "Ninja%d" % (randi() % 9999)
	var out := ""
	for k in rows[0]:
		if k == "id": continue
		out += str((rows.pick_random() as Dictionary).get(k, ""))
	return out.left(12)

# === "HOW TO IMPROVE COMBAT POWER" ===
func open_score(_a = null) -> void:
	var res := p.ccb(Pages.PROMPT, "score", "scene/ScoreCCB", Vector2(640, 0))
	var o: Dictionary = res["outlets"]
	p.click(o, "closeBtn", func(): p.close(Pages.PROMPT))
	var low := _fill_score(o)
	for q in [["doubao", "4", null], ["srks", "9", null], ["duanzao", "enhance", 0], ["compose", "compose", 1], ["rzw", "1", null], ["duihuan", "compose", 2],
		["wenquan", "6", null], ["shaodang", "adventure", null], ["yrt", "12", null], ["shiyanshi", "8", 1], ["rzxx", "2", null], ["tlxy", "5", null],
		["wsjt", "10", null], ["buzhen", "houyuantuan", null], ["zuheji", "zuheji", null]]:
		p.click(o, q[0], func(): p.go(q[1], q[2]))
	p.show(o, "qhGuang", low)

func _fill_score(o: Dictionary) -> bool:
	var L := float(p.lv()); var row := {}
	for r in GameData._read_json_array("res://data/tables/Power.json"):
		row = r
		if int(r["level"]) > int(L): break
	var hs: Array = []
	for k in SaveManager.get_deploy_keys():
		var h = SaveManager.get_heros().get(GameData.hkey(k))
		if h is Dictionary: hs.append(h)
	var sum := func(f: Callable) -> float: return hs.reduce(func(a, h): return a + float(f.call(h)), 0.0)
	var eq := func(k: String): return sum.call(func(h):
		var t := 0.0
		for e in h.get("equip", []): if e is Dictionary and int(e.get("id", 0)) > 0: t += float(e.get("lv", 0)) if k == "lv" else float(GameData.get_item(int(e["id"])).get("quality", 0))
		return t)
	var sk := func(cat: int): return sum.call(func(h):
		var t := 0.0; var s: Array = h.get("skill", [])
		if cat < s.size() and s[cat] is Array:
			for e in s[cat]:
				var sid := int(e.get("id", 0)) if e is Dictionary else (int(e) if e != null else 0)
				t += float(GameData.get_skill(sid).get("quality", 0)) if sid > 0 else 0.0
		return t)
	var rec := GameData._read_json_array("res://data/tables/Recruit.json")
	var ri: Dictionary = SaveManager.state.get("recInfo", {})
	var rn := int(ri.get("idx", 0)) - (0 if int(ri.get("progress", 0)) == 100 else 1)
	# buzhenScore: matching neighbours in the 5x3 support grid (same index arithmetic as the web)
	var ids: Array = SaveManager.get_aid_keys().map(func(k): return GameData.get_role(int(SaveManager.get_heros().get(GameData.hkey(k), {}).get("id", 0))) if k != null else {})
	var links := 0.0
	for i in range(ids.size()):
		if i % 5 != 4 and i + 1 < ids.size():
			var r1 := int(ids[i].get("right", -1)); if r1 != -1 and r1 == int(ids[i + 1].get("left", -1)): links += 1
			if i % 5 != 4 and int(ids[i].get("bottom", -1)) != -1 and int(ids[i].get("bottom", -1)) == int(ids[i + 1].get("top", -1)): links += 1
	var vals := [
		["zb0", "zhuangbei2", 5004, eq.call("lv") / 12.0 / L], ["zb1", "zhuangbei1", 5001, eq.call("quality") / 12.0],
		["rz0", "renzhe1", 5007, sum.call(func(h): return GameData.calc_hero_quality(h)) / 3.0], ["rz1", "renzhe4", 5014, sum.call(func(h): return h.get("lv", 1)) / 3.0 / L],
		["rz2", "renzhe2", 5010, float(rec[rn].get("needLv", 0)) if rn >= 0 and rn < rec.size() else 0.0], ["rz3", "renzhe3", 5032, sum.call(func(h): return h.get("qlv", 0)) / 3.0],
		["jn0", "jineng1", 5017, sk.call(0) / 9.0], ["jn1", "jineng2", 5020, sk.call(1) / 3.0], ["jn2", "jineng3", 5023, sk.call(3) / 3.0],
		["bz0", "buzhen1", 5026, links], ["bz1", "buzhen2", 5029, float(SaveManager.get_active_combos().size())]]
	var low := false
	for q in vals:
		var th := str(row.get(q[1], "0|0")).split("|")
		var i := 0 if q[3] < float(th[0]) else (1 if q[3] < float(th[1]) else 2)
		if q[0] == "zb0": low = i == 0
		var parts := p.text(q[2] + i).split("|")
		for j in range(3):
			var l: Label = o["%s_%d" % [q[0], j]]
			CCBLoader.set_text(l, parts[j] if j < parts.size() else "")
			if j == 1: l.add_theme_color_override("font_color", [Color.RED, Color.BLACK, Color8(34, 85, 209)][i])
			if j > 0:
				var b: Label = o["%s_%d" % [q[0], j - 1]]
				l.position = Vector2(b.position.x + b.get_minimum_size().x, b.position.y)
	return low

# === SMALL PROMPTS ===
func open_card(_a = null) -> void:
	var res := p.ccb(Pages.TIP, "cardCode", "scene/CardCodeScene", Vector2(640, 320))
	var o: Dictionary = res["outlets"]
	var e := p.edit_box(res["root"], -195, 0, 430, 50, "请输入兑换码", 16)
	p.click(o, "closeBtn", func(): p.close(Pages.TIP))
	p.click(o, "duihuan", func(): v.toast(p.text(6009, [16]) if e.text.length() != 16 else p.text(1037)); e.text = "")

func open_tiro_notice(_a = null) -> void:
	var res := p.ccb(Pages.TIP, "tiroGonggao", "scene/TiroGonggao", Vector2(640, 320))
	p.click(res["outlets"], "okBtn", func(): p.close(Pages.TIP))

# === MAIL ===
func open_mail(a = null) -> void:
	var box: Dictionary = SaveManager.state.get_or_add("mails", {"1": [], "2": []})
	var tab := 0; var sel := -1
	if a is Dictionary: tab = int(a["tab"]); sel = int(a["sel"])
	if tab == 0:
		for t in [1, 2]:
			if tab == 0 and (box.get(str(t), []) as Array).any(func(m): return int(m.get("n", 1)) == 1): tab = t
		if tab == 0: tab = 2 if (box.get("1", []) as Array).is_empty() and not (box.get("2", []) as Array).is_empty() else 1
	var list: Array = box.get(str(tab), [])
	if sel < 0 or sel >= list.size(): sel = list.size() - 1
	var res := p.ccb(Pages.VIEW, "email", "scene/EmailInbox", Vector2.ZERO, func(): open_mail({"tab": tab, "sel": sel}))
	var o: Dictionary = res["outlets"]; var root: Control = res["root"]
	p.show(o, "tab_g1", tab == 1); p.show(o, "tab_g2", tab == 2)
	p.click(o, "tab_b1", func(): open_mail({"tab": 1, "sel": -1})); p.click(o, "tab_b2", func(): open_mail({"tab": 2, "sel": -1}))
	p.click(o, "close_b", func(): p.close(Pages.VIEW))
	var m: Dictionary = list[sel] if sel >= 0 else {}
	p.click(o, "write_b", func(): p.go("letter", str(m.get("a", "")) if tab == 2 else null))
	var tb: Control = o["titleBg"]
	p.table(root, Rect2(tb.position + Vector2(10, 0), tb.size - Vector2(10, 0)), Vector2(tb.size.x - 20, 65), list, func(c, it, i):
		for q in ([["emtitle02"], ["emtitle01"]] if i == sel else [["emtitle02"]]):
			var s := CCBLoader.sprite(GameData.ui("ibutton", q[0]))
			s.size.x *= tb.size.x / 300.0; CCBLoader.place(c, s, 0, 0, 0, 0)
		CCBLoader.place(c, CCBLoader.label(str(it.get("a", "System")), 24, Color.BLACK, true), 85, 32, 0, 0.5),
		func(_it, i): open_mail({"tab": tab, "sel": i}))
	var tf: Label = o["txtTF"]; var at := tf.position; var sz := tf.size
	tf.visible = false
	for k in ["del_b", "lq_b", "ylq_b"]: p.show(o, k, false)
	p.set_text(o, "timeTF", "")
	if m.is_empty(): return
	if int(m.get("n", 1)) == 1 and not m.get("w"): m["n"] = 2; SaveManager.save()
	var body := str(m.get("x", ""))
	if m.has("t") and int(m["t"]) > 0: body = p.text(int(m["t"]), str(m.get("x", "")).split("|"))
	var sc := ScrollContainer.new(); sc.position = at; sc.size = sz; root.add_child(sc)
	sc.add_child(CCBLoader.label(body, 26, Color.BLACK, true, sz.x - 10))
	if m.has("m"): p.set_text(o, "timeTF", Time.get_datetime_string_from_unix_time(int(m["m"]), true).left(16))
	p.show(o, "del_b", true)
	var w: Dictionary = m.get("w", {}) if m.get("w") is Dictionary else {}
	if not w.is_empty():
		var got := int(m.get("n", 1)) == 3
		p.show(o, "lq_b", not got); p.show(o, "ylq_b", got)
		var q: Control = o["lq_b"]; var i := 0
		for k in w:
			if k == "rxp": continue
			p.item_box(root, str(k).trim_prefix("h"), int(w[k]), 0, 0).position = Vector2(q.position.x + q.size.x / 2.0 - 90 - 70 * i - 32, q.position.y + q.size.y / 2.0 - 32); i += 1
		p.click(o, "lq_b", func():
			var hero_cnt: int = 0
			for k in w:
				var ks: String = str(k)
				var clean: String = ks.trim_prefix("h")
				if clean.is_valid_int() and GameData.roles.has(int(clean)):
					hero_cnt += maxi(1, int(w[k]))
			if hero_cnt > 0 and SaveManager.get_heros().size() + hero_cnt > SaveManager.MAX_HEROES:
				v.toast(p.text(3014))
				return
			var g: Array = []
			for k in w: g.append([str(k), int(w[k])])
			m["n"] = 3; p.grant(g); open_mail({"tab": tab, "sel": sel}); p.go("gainItem", g))
	var rm := func(): list.remove_at(sel); SaveManager.save(); v.refresh_hud(); open_mail({"tab": tab, "sel": mini(sel, list.size() - 1)})
	p.click(o, "del_b", func():
		if not w.is_empty() and int(m.get("n", 1)) != 3: p.tip(p.text(1042), rm)
		else: rm.call())

func open_letter(to = null) -> void:
	var res := p.ccb(Pages.TIP, "letter", "scene/EmailWriteLetter", Vector2.ZERO)
	var o: Dictionary = res["outlets"]; var root: Control = res["root"]
	p.set_text(o, "sjrTF", p.text(2017)); p.set_text(o, "contentTF", p.text(2018)); p.set_text(o, "xiexinTF", p.text(2019))
	var mk := func(k: String, w: float, mx: int) -> LineEdit:
		var l: Control = o[k]
		var e := p.edit_box(root, 0, 0, w, 70, "", mx)
		e.position = Vector2(190, l.position.y + l.size.y / 2.0 - 42); return e
	var e1: LineEdit = mk.call("sjrTF", 400, 10); var e2: LineEdit = mk.call("contentTF", 800, 80)
	if to != null: e1.max_length = 0; e1.text = str(to["name"] if to is Dictionary else to)
	p.click(o, "close_b", func(): p.close(Pages.TIP))
	p.click(o, "write_b", func(): p.close(Pages.TIP))

# === CHAT ===
func open_chat(tab = null) -> void:
	var t := int(tab) if tab != null else 3
	if t == 3 and (chat[3] as Array).is_empty():
		var sample_msgs: Array = [
			"Anyone ready for Tailed Beast Invasion?",
			"Just pulled an UR ninja from Special Claw!",
			"Looking for strong clanmates for Clan War.",
		]
		for bi in range(mini(3, Pages.BOTS.size())):
			var bot: Array = Pages.BOTS[bi]
			chat[3].append([str(bot[0]), str(sample_msgs[bi]), int(bot[1]), int(bot[2])])
	var res := p.ccb(Pages.VIEW, "chat", "home/ChatScene", Vector2.ZERO, func(): open_chat(t))
	var o: Dictionary = res["outlets"]; var root: Control = res["root"]
	for i in [1, 2, 3]:
		p.show(o, "tab_g%d" % i, i == t); p.show(o, "tab_b%d" % i, i != t)
		p.click(o, "tab_b%d" % i, func(): open_chat(i))
	p.click(o, "close_b", func(): p.close(Pages.VIEW))
	var tb: Control = o["tf_bg"]
	var my_name: String = str(SaveManager.get_player().get("name", ""))
	var sc := p.table(root, Rect2(tb.position + Vector2(20, 2), tb.size - Vector2(40, 4)), Vector2(tb.size.x - 40, 52), chat[t], func(c, m, _i):
		var sender: String = str(m[0])
		var msg_txt: String = str(m[1])
		var s_rid: int = int(m[2]) if m.size() > 2 else 17
		var s_qlv: int = int(m[3]) if m.size() > 3 else 0
		var n := CCBLoader.label(sender + ": ", 26, Color8(125, 213, 7), true)
		n.name = "chatSenderBtn"
		n.mouse_filter = Control.MOUSE_FILTER_STOP
		CCBLoader.place(c, n, 0, 26, 0, 0.5)
		CCBLoader.bind_click(n, func():
			var is_self: bool = sender == my_name
			var use_rid: int = s_rid
			var use_cp: int = 0
			if is_self:
				var dkeys: Array = SaveManager.get_deploy_keys()
				var lead_h: Dictionary = p.hero(dkeys[0]) if not dkeys.is_empty() and dkeys[0] != null else {}
				use_rid = int(lead_h.get("id", 17))
				use_cp = SaveManager.get_team_power()
			else:
				use_cp = SaveManager.hero_power(Social.rival(use_rid, p.lv(), s_qlv))
			var card_d: Dictionary = {"name": sender, "id": use_rid, "qlv": s_qlv, "lv": p.lv(), "rank": 1, "cp": use_cp}
			p.player_card(p.host[Pages.VIEW], card_d, Social.card_x(n.global_position.x), Social.card_y(Pages.H - n.global_position.y)))
		CCBLoader.place(c, CCBLoader.label(msg_txt, 26, Color.WHITE, true), n.size.x + 6.0, 26, 0, 0.5))
	sc.set_deferred("scroll_vertical", 99999)
	if t == 2: return
	var e := p.edit_box(root, 26, 20, 680, 49, "Chat :", 60)
	var b := CCBLoader.sprite(GameData.ui("ibutton", "fasong"))
	CCBLoader.place(root, b, 779, 45)
	var send := func():
		if e.text.strip_edges() == "": return
		var dkeys: Array = SaveManager.get_deploy_keys()
		var lead_h: Dictionary = p.hero(dkeys[0]) if not dkeys.is_empty() and dkeys[0] != null else {}
		chat[t].append([my_name, e.text.strip_edges(), int(lead_h.get("id", 17)), int(lead_h.get("qlv", 0))]); open_chat(t)
	CCBLoader.bind_click(b, send)
	e.text_submitted.connect(func(_x): send.call())
