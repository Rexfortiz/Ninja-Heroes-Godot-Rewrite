extends RefCounted
## Daily / hot events, recharge, daily reward, rankings, announcements.
var p: Pages
var v
var gifts: Array = []
const KINDS := ["dengjidalibao", "chaozhitouzi", "shouchongfansanbei", "haolikuanghuan", "tianjiangfuli", "tiantianaichongzhi", "shouchonglingjiang", "huijinrutu", "qitiandenglu", "vippackage", "meiritouzi"]
const IMGS := ["dengjidlb_bg", "chaozhitz_bg", "shouchongfsb_bg", "haolikh_bg", "tianjiangfuli_bg", "tiantianacz_bg", "shouchonglj_bg", "huijinrt_bg", "qitiandenglu_bg", "haolikh_bg", "viplingjiang", "meiritouzi_bg"]
const TITLES := {"dengjidalibao": "dengjidalibao", "chaozhitouzi": "chaozhitouzi", "tianjiangfuli": "tianjiangfuli", "haolikuanghuan": "haolikuangsong", "tiantianaichongzhi": "tiantianaichongzhi", "huijinrutu": "huijinrutu", "meiritouzi": "meiritouzi", "qitiandenglu": "qitiandenglu", "vippackage": "vipdljs"}

func _init(pages_) -> void:
	p = pages_; v = pages_.v
	gifts = GameData._read_json_array("res://data/tables/NewGift.json")

func pages() -> Dictionary:
	return {
		"huodong": [Pages.VIEW, open_daily], "JChuodong": [Pages.VIEW, open_hot], "jingcaihuodong": [Pages.PROMPT, open_event],
		"shouchongad": [Pages.PROMPT, open_first_ad], "shouchongfansanbei": [Pages.PROMPT, open_first_gift],
		"hdGongGao": [Pages.PROMPT, open_announce], "GameNotice": [Pages.PROMPT, open_notice],
		"buyGold": [Pages.VIEW, open_pay], "dailyReward": [Pages.VIEW, open_daily_reward],
		"paihangbang": [Pages.VIEW, open_rank], "zhuarenzhe": [Pages.VIEW, open_claw_rank],
	}

func pic(n: String) -> TextureRect: return CCBLoader.sprite(GameData.load_tex("res://assets/ui_loose/ihuodong/%s.png" % n))
func has_daily_reward() -> bool: return int(SaveManager.get_player().get("dr", 0)) == 1 or _rows(1).any(_reached)

func has_hot_reward() -> bool:
	for g in gifts:
		var gid: int = int(g.get("id", 0))
		if gid >= 200 or int(g["type"]) == 1 or _status(gid) != 0:
			continue
		if _kind(g) == "shouchongfansanbei":
			continue
		if _reached(g):
			return true
	return false

# === GIFT MODEL (UserData) ===
func _status(id: int) -> int: return int(_dict("giftStatus").get(str(id), -1))
func _value(id: int) -> float: return float(_dict("giftValue").get(str(id), 0))
func _dict(k: String) -> Dictionary:
	var pl := SaveManager.get_player()
	if not (pl.get(k) is Dictionary): pl[k] = {}
	return pl[k]
func _row(id: int) -> Dictionary:
	for g in gifts: if int(g["id"]) == id: return g
	return {}
static func _kind_no(t: int) -> int: return 4 if t == 10 else (t - 1 if t >= 11 else t)
func _kind(g: Dictionary) -> String: return KINDS[_kind_no(int(g["type"])) - 1]
## Rows of one event type that are open for this save (a row is hidden once claimed).
func _rows(t: int) -> Array: return gifts.filter(func(g): return int(g["type"]) == t and int(g["id"]) < 200 and _status(int(g["id"])) == 0)
func _reached(g: Dictionary) -> bool:
	var need := float(g.get("value", 0))
	match _kind(g):
		"dengjidalibao": return p.lv() >= need
		"chaozhitouzi": return p.lv() >= need and bool(SaveManager.get_player().get("fund", 0))
		"vippackage": return float(SaveManager.get_player().get("vipLv", 0)) >= need
	return _value(int(g["id"])) >= need

func claim(id: int) -> void:
	var g := _row(id)
	if g.is_empty() or _status(id) == 1: v.toast(p.text(1037)); return
	var list := Pages.rewards(g["items"])
	_dict("giftStatus")[str(id)] = 1
	var t: int = int(g["type"])
	if t == 1:
		var w := {}
		for r in list: w[str(r[0])] = int(w.get(str(r[0]), 0)) + int(r[1])
		SaveManager.push_mail("Level Package Lv.%d" % int(g["value"]), "Congratulations on reaching Village Lv.%d! Claim your Level Package rewards below." % int(g["value"]), w)
		SaveManager.save(); v.refresh_hud()
		var rem1: Array = _rows(1)
		if rem1.is_empty(): p.close(Pages.PROMPT)
		else: open_event(int(rem1[0]["id"]))
		v.toast("Level Package Lv.%d sent to System Mail!" % int(g["value"]))
	else:
		p.grant(list)
		if id == 42:
			open_first_gift()
		else:
			var rem: Array = _rows(t)
			if rem.is_empty(): p.close(Pages.PROMPT)
			else: open_event(int(rem[0]["id"]))
		p.go("gainItem", list)

# === EVENT LISTS ===
func _event_list(page: String, title: String, w: float, items: Array, art: Callable, glow: Callable, on_tap: Callable, reopen: Callable) -> void:
	var res := p.ccb(Pages.VIEW, page, "scene/HuoDongCCB", Vector2(640, 320), reopen)
	var o: Dictionary = res["outlets"]
	CCBLoader.place(o["tittle_text"], pic(title), 0, 0)
	p.click(o, "closeBtn", func(): p.close(Pages.VIEW))
	var ev_sc: ScrollContainer = p.table(p.host[Pages.VIEW], Rect2(640 + 2 - 430, 320 + 5 - 185, 860, 374), Vector2(w, 374), items, func(c, it, _i):
		var on: bool = glow.call(it)
		var s: TextureRect = art.call(it)
		CCBLoader.place(c, s, 0, 4, 0, 0)
		if not on: return
		var g := CCBLoader.instantiate("scene/HoudongGuangCCB" if page == "huodong" else "scene/HoudongGuang2", c.size)
		var gr: Control = g["root"]
		gr.position = Vector2.ZERO
		gr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(gr)
		var anim: Control = g["outlets"].get("animation", null)
		if anim != null:
			anim.mouse_filter = Control.MOUSE_FILTER_IGNORE
			anim.custom_minimum_size = Vector2.ZERO
			anim.size = s.size
			anim.position = s.position
			anim.pivot_offset = anim.size * 0.5
	, func(it, _i): on_tap.call(it), true)
	p.keep_scroll(ev_sc, "event_" + page, true)

const DAILY_ART := {"hdGongGao": "gonggao", "dailyReward": "meirilingjiang", "dengjidalibao": "dengjidlb_bg", "lamianwu": "lamianguan", "duobao": "duobao", "weishaozhinu": "weishouzhinu"}

func _daily_glow(it: String) -> bool:
	match it:
		"dailyReward": return has_daily_reward()
		"dengjidalibao": return _rows(1).any(_reached)
		"lamianwu": return int(SaveManager.get_player().get("ges", 0)) == 1
		"duobao": return int(SaveManager.state.get("buildings", {}).get("4", {}).get("num", 0)) > 0
		"weishaozhinu": return int(SaveManager.get_player().get("beastOpen", 0)) == 1
	return false

func _daily_tap(it: String) -> void:
	GameData.play_sfx("japaneseknock")
	match it:
		"dailyReward": p.go("dailyReward")
		"weishaozhinu":
			if int(SaveManager.get_player().get("beastOpen", 0)) == 1: p.go("13")
			else: v.toast(p.text(3055))
		"lamianwu": p.go("3")
		"duobao": p.go("4")
		"hdGongGao": p.go("hdGongGao")
		_: p.go("jingcaihuodong", 1)

func open_daily(_a = null) -> void:
	_event_list("huodong", "meirihuodong", 170, DAILY_ART.keys(), func(it): return pic(DAILY_ART[it]), _daily_glow, _daily_tap, open_daily)

func _hot_tap(g: Dictionary) -> void:
	match _kind(g):
		"shouchongfansanbei": p.go("shouchongad")
		"shouchonglingjiang": p.go("shouchongfansanbei")
		_: p.go("jingcaihuodong", int(g["id"]))

func open_hot(_a = null) -> void:
	var list: Array = []; var last := -1
	for g in gifts:
		if int(g["id"]) >= 200 or int(g["type"]) == 1 or _status(int(g["id"])) != 0: continue
		var k := _kind_no(int(g["type"]))
		if k != last: list.append(g); last = k
	_event_list("JChuodong", "redianhuodong", 142, list, func(g): return pic(IMGS[int(g["type"]) - 1]),
		func(g): return _kind(g) != "shouchongfansanbei" and _rows(int(g["type"])).any(_reached),
		_hot_tap, open_hot)

func _mini_btn(parent: Control, img: String, x: float, y: float, cb: Callable) -> void:
	var b := CCBLoader.sprite(GameData.ui("ibutton", "btn_h_104x38"))
	CCBLoader.place(parent, b, x, y)
	CCBLoader.place(b, pic(img), 52, 19)
	CCBLoader.bind_click(b, cb)

## Text with a red number in the middle, centred on (x, y) (FontTFUtil.createTTFLabel).
func _mixed(parent: Control, parts: Array, x: float, y: float) -> void:
	var ls: Array = []; var w := 0.0
	for i in range(parts.size()):
		var l := CCBLoader.label(str(parts[i]), 22, Color.RED if i == 1 else Color.BLACK, true)
		ls.append(l); w += l.size.x
	var cx := x - w / 2.0
	for l in ls: CCBLoader.place(parent, l, cx, y, 0, 0.5); cx += l.size.x

func open_event(a) -> void:
	var id := int(a["type"]) if a is Dictionary else int(a if a != null else 1)
	var g := _row(id); var t := int(g.get("type", 1)); var k: String = KINDS[_kind_no(t) - 1]
	var first := {}
	for r in gifts: if int(r["type"]) == t: first = r; break
	var res := p.ccb(Pages.PROMPT, "jingcaihuodong", "scene/HuodongJCCCB", Vector2(640, 320), func(): open_event(id))
	var o: Dictionary = res["outlets"]; var root: Control = res["root"]
	p.click(o, "closeBtn", func(): p.close(Pages.PROMPT))
	p.set_text(o, "desc1", first.get("desc1", "")); p.set_text(o, "desc2", "")
	if k == "meiritouzi":
		var d := Time.get_date_string_from_system()
		p.set_text(o, "desc2", "%s%s 00:00%s%s 23:59" % [p.text(6091), d, p.text(6092), d])
	CCBLoader.place(o["activity_bg"], pic("dengjidlib_bg2" if k == "dengjidalibao" else IMGS[t - 1]), 0, 0)
	CCBLoader.place(o["tittle_bg"], pic(TITLES.get(k, "dengjidalibao")), 0, 0)
	var rows := _rows(t)
	p.table(p.host[Pages.PROMPT], Rect2(640 + 60 - 270, 320 + 30 - 135, 540, 270), Vector2(540, 135), rows, func(c, r, _i):
		var co: Dictionary = p.cell_ccb(c, "scene/HuodongJCItem")["outlets"]
		p.set_text(co, "tip_label", r.get("tip", ""))
		var list := Pages.rewards(r["items"])
		for i in range(4):
			var slot: Control = co["item%d" % (i + 1)]
			slot.visible = i < list.size()
			if slot.visible: p.item_box(slot, list[i][0], list[i][1], slot.size.x / 2.0, slot.size.y / 2.0, 73.0)
		if _reached(r): p.click(co, "btn_item", func(): claim(int(r["id"])))
		else: co["btn_item"].modulate = Color8(100, 100, 100))
	var pay := func(): p.go("buyGold")
	var track_id: int = int(rows[0]["id"]) if not rows.is_empty() else id
	var val := _value(track_id); var nxt := 0.0
	for r in rows:
		if val <= float(r.get("value", 0)): nxt = float(r["value"]); break
	match k:
		"chaozhitouzi":
			var pl := SaveManager.get_player()
			if int(pl.get("vipLv", 0)) > 0 and not bool(pl.get("fund", 0)):
				var cost := int(GameData.get_const_float("FUND_COST", 2000))
				_mini_btn(root, "goumaitouzi", 260, -202, func(): p.tip(p.text(6030, [cost]), func():
					if p.pay("gold", cost): pl["fund"] = 1; SaveManager.save(); open_event(id)))
			else: _mini_btn(root, "tishengvip", 260, -202, pay)
		"tianjiangfuli": _mini_btn(root, "qianquchongzhi", -150, -202, pay)
		"haolikuanghuan", "tiantianaichongzhi", "huijinrutu", "meiritouzi":
			_mini_btn(root, "qianquchongzhi", 260, -202 if k in ["haolikuanghuan", "tiantianaichongzhi"] else -210, pay)
			if k == "tiantianaichongzhi": _mixed(root, [p.text(6039), int(val), p.text(6040)], -213, -190)
			elif nxt > val and k == "haolikuanghuan":
				_mixed(root, [p.text(6035), snappedf(val / 80.0, 0.01), p.text(6036)], -213, -190)
				_mixed(root, [p.text(6037), snappedf((nxt - val) / 80.0, 0.01), p.text(6038)], -213, -215)
			elif nxt > val:
				_mixed(root, [p.text(6042), int(val), p.text(6043)], -213, -190)
				_mixed(root, [p.text(6044), int(nxt - val), p.text(6041)], -213, -215)

func open_first_ad(_a = null) -> void:
	var res := p.ccb(Pages.PROMPT, "shouchongad", "scene/HuodongShongchongAD", Vector2(640, 320))
	var o: Dictionary = res["outlets"]; var root: Control = res["root"]
	p.click(o, "closeBtn", func(): p.close(Pages.PROMPT)); p.click(o, "btn_item", func(): p.go("buyGold"))
	var i := 0
	for r in GameData._read_json_array("res://data/tables/Recharge.json"):
		if str(r["id"]).contains("costume") or int(r.get("fistGive", 0)) == int(r.get("give", 0)): continue
		for q in [["rmb_1", int(r["rmb"])], ["rmb_2", int(r["gold"]) + int(r["fistGive"])]]:
			var at: Vector2 = o[q[0]].get_meta("cocos_pos")
			var s := str(q[1])
			for d in range(s.length()):
				CCBLoader.place(root, CCBLoader.sprite(GameData.ui("iRGB32", "v" + s[d]), 0.75), at.x - 25 * 0.75 * (s.length() - d) + 9, at.y - 46 * i + 12)
		i += 1

func open_first_gift(_a = null) -> void:
	var g := _row(42)
	var res := p.ccb(Pages.PROMPT, "shouchongfansanbei", "scene/HuodongShouChong", Vector2(640, 320), open_first_gift)
	var o: Dictionary = res["outlets"]
	p.click(o, "closeBtn", func(): p.close(Pages.PROMPT))
	var list := Pages.rewards(g.get("items", ""))
	if _status(42) != 1:
		for i in range(mini(4, list.size())):
			var s: Control = o["item%d" % (i + 1)]
			p.item_box(s, list[i][0], list[i][1], s.size.x / 2.0, s.size.y / 2.0)
	if _status(42) == 1: o["btn_item"].visible = false
	elif _value(42) >= 1.0: p.click(o, "btn_item", func(): claim(42))
	else: o["btn_item"].modulate = Color8(100, 100, 100)

# === ANNOUNCEMENTS ===
func open_announce(_a = null) -> void:
	var res := p.ccb(Pages.PROMPT, "hdGongGao", "scene/HuoDongGongGaoCCB", Vector2(640, 320))
	var o: Dictionary = res["outlets"]
	p.set_text(o, "tipTTF", p.text(6083))
	p.click(o, "closeBtn", func(): p.close(Pages.PROMPT))

func open_notice(a = null) -> void:
	var res := p.ccb(Pages.PROMPT, "GameNotice", "scene/GameNotice", Vector2(640, 320))
	var d: Dictionary = a if a is Dictionary else {}
	p.set_text(res["outlets"], "noticeTitleLabel", d.get("title", "Notice"))
	var l := CCBLoader.label(str(d.get("text", p.text(6083))), 25, Color8(114, 184, 0), true, 600)
	CCBLoader.place(res["root"], l, 20, 140, 0.5, 1)
	var b := CCBLoader.sprite(GameData.ui("ibutton", "colseBtn"))
	CCBLoader.place(res["root"], b, 0, -190)
	CCBLoader.bind_click(b, func(): p.close(Pages.PROMPT))

# === RECHARGE ===
func open_pay(page = null) -> void:
	SaveManager.sync_vip_mails()
	var pl := SaveManager.get_player()
	var vips: Array = GameData._read_json_array("res://data/tables/Vip.json")
	var vl := int(pl.get("vipLv", 0)); var top := vips.size() - 1
	var pg := clampi(int(page) if page != null else vl + 1, 1, top)
	var res := p.ccb(Pages.VIEW, "buyGold", "scene/Pay", Vector2.ZERO, func(): open_pay(pg))
	var o: Dictionary = res["outlets"]
	p.click(o, "closeBtn", func(): p.close(Pages.VIEW))
	var nxt := int(vips[mini(vl + 1, top)]["score"]); var sr := int(pl.get("vipSr", 0))
	var n := Hud.number(vl, "v", false)
	CCBLoader.place(o["lvIconLayer"], n, 2, 0, 0, 0.5)
	p.set_text(o, "percentTTF", "%d/%d" % [sr, nxt]); o["percentTTF"].add_theme_color_override("font_color", Color8(104, 38, 43))
	var ld: Control = o["loading"]
	var bar := Vector2(clampf(float(sr) / maxf(1, nxt), 0, 1), 1)
	ld.pivot_offset = Vector2(0, ld.size.y / 2.0); ld.scale = bar
	if vl < top:
		var l := CCBLoader.label(p.text(2109, [maxi(0, nxt - sr), vl + 1]), 18, Color8(104, 38, 43))
		CCBLoader.place(o["lvTipLayer"], l, 140, 8)
	# VipInfo
	var V: Control = o["vipLayer"]; var brown := Color8(104, 38, 43); var row: Dictionary = vips[pg]
	CCBLoader.place(V, CCBLoader.label("VIP%d %s" % [pg, p.text(2110)], 22, brown, true), 10, 355, 0, 0.5)
	var ds := str(row.get("desc", "")).split("\n", false)
	for i in range(mini(6, ds.size())):
		var t := CCBLoader.label("%d. %s" % [i + 1, ds[i].strip_edges()], 16, brown, false, 342)
		CCBLoader.place(V, t, 10, 334 - 38 * i, 0, 1)
	var line := ColorRect.new(); line.color = Color8(143, 136, 143, 150); line.size = Vector2(310, 2)
	CCBLoader.place(V, line, 5, 140, 0, 0)
	CCBLoader.place(V, CCBLoader.label("VIP%d %s" % [pg, p.text(2111)], 22, brown, true), 20, 110, 0, 0.5)
	var slots: Array = []
	for r in Pages.rewards(row.get("reward", "")):
		var id := str(r[0]).trim_prefix("h")
		if id.is_valid_int() and GameData.roles.has(int(id)):
			for i in range(int(r[1])): slots.append([id, 1, 57.0])
		else: slots.append([id, int(r[1]), 64.0])
	for i in range(mini(5, slots.size())): p.item_box(V, slots[i][0], slots[i][1], 55 + 70 * i, 65, slots[i][2])
	var vip_mail_lbl := CCBLoader.label("Sent to System Mail" if vl >= pg else "Reach VIP %d to receive in Mail" % pg, 14, Color8(26, 134, 48) if vl >= pg else brown, true)
	CCBLoader.place(V, vip_mail_lbl, 190, 26, 0.5, 0.5)
	p.lr_menu(V, 150, 5, pg, top, func(x): open_pay(x))
	# packs
	var packs: Array = GameData._read_json_array("res://data/tables/Recharge.json").filter(func(r): return not str(r["id"]).contains("costume"))
	var paid: Array = pl.get("fpaid", [])
	var pay_sc: ScrollContainer = p.table(o["itemLayer"], Rect2(0, 11, 538, 380), Vector2(167, 358), packs, func(c, r, i):
		var b: Dictionary = p.cell_ccb(c, "scene/PayBox"); var bo: Dictionary = b["outlets"]; var R: Control = b["root"]
		var days := int(r.get("days", 0)) > 0
		var first: bool = not days and int(r.get("fistGive", 0)) != int(r.get("give", 0)) and not (i - 1 < paid.size() and int(paid[i - 1]) == 1)
		p.show(bo, "label_firstPay", first); p.show(bo, "label_payM", days); p.show(bo, "bg_payM", days)
		var ln := str(int(r["rmb"])).length()
		CCBLoader.place(R, CCBLoader.sprite(GameData.ui("iicon", "gold_%d" % (4 if days else (1 if ln < 3 else (2 if ln < 4 else 3))))), 84, 265)
		CCBLoader.place(R, CCBLoader.sprite(GameData.ui("ibgicon", "ttfc_%d" % i)), 84, 168 if days else 180)
		if not days: CCBLoader.place(R, CCBLoader.sprite(GameData.ui("ibgicon", "ttf_song")), 84, 115)
		CCBLoader.place(R, CCBLoader.sprite(GameData.ui("ibgicon", ("ttfb_f_%d" if first else "ttfb_%d") % i)), 84, 83 if days else 80)
		var buy := CCBLoader.sprite(GameData.ui("ibutton", "bt_buy"))
		CCBLoader.place(R, buy, 85, 40)
		CCBLoader.bind_click(buy, func(): recharge(r, i, vips); open_pay(pg)), Callable(), true)
	p.keep_scroll(pay_sc, "pay_packs", true)

## Offline purchase, same bookkeeping as localRecharge in nadHandler.js.
func recharge(r: Dictionary, idx: int, vips: Array) -> void:
	var pl := SaveManager.get_player()
	var paid: Array = pl.get_or_add("fpaid", [])
	while paid.size() < 10: paid.append(0)
	var gain := 0
	if int(r.get("days", 0)) > 0:
		if int(pl.get("mCard", 0)) >= 3: v.toast(p.text(6033, ["3"])); return
		pl["gold"] = int(pl.get("gold", 0)) + int(r["gold"]) + int(r.get("dayGive", 100)) * int(r["days"])
		pl["mCard"] = int(pl.get("mCard", 0)) + 1; gain = 300
	else:
		var first: bool = idx > 0 and int(paid[idx - 1]) == 0
		pl["gold"] = int(pl.get("gold", 0)) + int(r["gold"]) + int(r["fistGive"] if first else r["give"])
		if idx > 0: paid[idx - 1] = 1
		gain = int(r["gold"])
	pl["vipSr"] = int(pl.get("vipSr", 0)) + gain
	while int(pl.get("vipLv", 0)) < vips.size() - 1 and int(pl["vipSr"]) >= int(vips[int(pl.get("vipLv", 0)) + 1]["score"]): pl["vipLv"] = int(pl.get("vipLv", 0)) + 1
	var top := int(r["gold"]) if int(r["gold"]) > 0 else maxi(60, int(r["rmb"]) * 60)
	var gv := _dict("giftValue")
	gv["42"] = int(gv.get("42", 0)) + top
	for i in range(30, 35): gv[str(i)] = maxi(int(gv.get(str(i), 0)), top)
	for i in range(35, 42): gv[str(i)] = mini(7, int(gv.get(str(i), 0)) + 1)
	for i in range(57, 64): gv[str(i)] = int(gv.get(str(i), 0)) + top
	for i in range(72, 79): gv[str(i)] = int(gv.get(str(i), 0)) + top
	SaveManager.save()
	var sent_n: int = SaveManager.sync_vip_mails()
	v.refresh_hud()
	v.toast("Recharge successful! VIP reward sent to System Mail." if sent_n > 0 else p.text(1067))

# === DAILY REWARD ===
func open_daily_reward(_a = null) -> void:
	var pl := SaveManager.get_player()
	var res := p.ccb(Pages.VIEW, "dailyReward", "scene/DailyReward", Vector2.ZERO, open_daily_reward, 0.0)
	var o: Dictionary = res["outlets"]
	p.click(o, "closeBtn", func(): p.go("huodong"))
	var L := Control.new(); L.mouse_filter = Control.MOUSE_FILTER_IGNORE
	CCBLoader.place(o["viewbg"], L, 40, 40, 0, 0)
	var ready := int(pl.get("dr", 0)) == 1
	var cur := int(pl.get("days", 1)) - 1 - (0 if ready else 1)
	var rows := GameData._read_json_array("res://data/tables/DayReward.json")
	var left := -1; var hero := 0
	for b in range(mini(28, rows.size())):
		var x := 93.0 * (b % 7); var y := 93.0 * (3 - b / 7)
		var it: Array = Pages.rewards(rows[b]["item"])[0]
		if b == cur: CCBLoader.place(L, CCBLoader.sprite(GameData.ui("iicon", "dr_box_today")), x + 5, y + 7)
		var is_role := str(it[0]).is_valid_int() and GameData.roles.has(int(it[0]))
		if is_role and left < 0:
			left = (b - cur + (1 if ready else 0)) if cur < b else ((0 if ready else -1) if cur == b else b - cur)
			hero = int(it[0])
		var bx := p.item_box(L, it[0], it[1], x + 5, y + 8, 75.0 if is_role else 77.0)
		if b < cur or (b == cur and not ready):
			var sh := ColorRect.new(); sh.color = Color(0, 0, 0, 100 / 255.0); sh.size = Vector2(93, 93); sh.mouse_filter = Control.MOUSE_FILTER_IGNORE
			CCBLoader.place(L, sh, x - 42, y - 39, 0, 0)
			CCBLoader.place(L, CCBLoader.sprite(GameData.ui("iicon", "dr_checked")), x + 13, y - 13)
		if b == cur and ready:
			var g := CCBLoader.sprite(GameData.ui("iicon", "dr_get"))
			CCBLoader.place(L, g, x - 16, y + 24)
			for q in [[g, 1.2], [bx, 1.1]]:
				var tw: Tween = q[0].create_tween().set_loops()
				q[0].pivot_offset = q[0].size / 2.0
				tw.tween_property(q[0], "scale", Vector2.ONE * q[1], 0.5); tw.tween_interval(0.25); tw.tween_property(q[0], "scale", Vector2.ONE, 0.5)
			CCBLoader.bind_click(bx, func(): _claim_day(rows))
		elif int(rows[b].get("v2", 0)) == 1:
			CCBLoader.place(L, CCBLoader.sprite(GameData.ui("iicon", "dr_get_double")), x - 20, y + 29)
	if hero > 0:
		var n2 := Node2D.new(); L.add_child(n2); n2.position = Vector2(-125, 70)
		var arm := ChibiArmature.new(); n2.add_child(arm)
		arm.setup(str(GameData.get_role(hero).get("xmlfile", "")), 1, 1.2, "daiji")
	if left >= 0:
		var nt := GameData.ui("iicon", "dr_nt_%d" % hero) if left > 0 else GameData.ui("iicon", "dr_nt_0")
		if nt:
			var s := CCBLoader.sprite(nt)
			CCBLoader.place(L, s, -120, 230)
			if ready: CCBLoader.bind_click(s, func(): _claim_day(rows))
	if left > 0:
		var t := str(left)
		for i in range(t.length()): CCBLoader.place(L, CCBLoader.sprite(GameData.ui("iRGB32", "lv-" + t[i])), -165 if t.length() == 1 else -175 + 20 * i, 295)

func _claim_day(rows: Array) -> void:
	var pl := SaveManager.get_player()
	if int(pl.get("dr", 0)) != 1: return
	var day := int(pl.get("days", 1))
	var list := Pages.rewards(rows[(day - 1) % rows.size()]["item"])
	pl["dr"] = 0; pl["days"] = day + 1
	p.grant(list); open_daily_reward(); p.go("gainItem", list)

# === RANKINGS ===
func _rank_cell(c: Control, r: Array, i: int, type: int) -> void:
	var b := p.cell_ccb(c, "scene/PaihangbangCell"); var o: Dictionary = b["outlets"]
	p.set_text(o, "nameTF2", r[0])
	var hd: Control = p.item_box(c, r[1] if type == 6 else r[2], 1, 106, 30, 60.0) if GameData.roles.has(int(r[1] if type == 6 else r[2])) else null
	if hd == null: pass
	p.rank_badge(c, i + 1, 39, 30)
	var x := 446.0; var t := str(r[3])
	match type:
		1: CCBLoader.place(c, CCBLoader.sprite(GameData.ui("iicon", "force")), 406, 30)
		2, 3: x = 390; t = "%s %s" % [p.text(6094), str(r[6]) if r.size() > 6 else str(r[3])]
		4: x = 416; t = "Lv.%s" % str(r[1])
		6: x = 396; t = "Score %s" % str(r[2])
	p.set_text(o, "tal2", t); o["tal2"].position.x = x

func _top_list(type: int) -> Array:
	# offline list of nadHandler.getTopList: [name, level, role shown, value]
	var pl := SaveManager.get_player()
	return [["MadaraUchiha", 60, 60, 120000], ["Hashirama", 58, 58, 110000], [str(pl.get("name", "")), p.lv(), p.lv(), 15000]].map(func(r): return r)

func open_rank(tab = null) -> void:
	var t := int(tab) if tab != null else 1
	var res := p.ccb(Pages.VIEW, "paihangbang", "scene/PaihangbangLayer", Vector2(180, 0), func(): open_rank(t))
	var o: Dictionary = res["outlets"]
	p.click(o, "closeBtn", func(): p.close(Pages.VIEW))
	for q in [["normal_index0", 1], ["normal_index2", 2], ["normal_index3", 3], ["normal_index4", 4]]:
		p.click(o, q[0], func(): open_rank(q[1]))
		if q[1] == t: o["sele_index"].position = o[q[0]].position + (o[q[0]].size - o["sele_index"].size) / 2.0
	p.show(o, "time_label", false)
	p.set_text(o, "paiming", int(SaveManager.get_player().get("myOrder", 12)))
	p.table(p.host[Pages.VIEW], Rect2(490, 70, 672, 480), Vector2(672, 66), _top_list(t), func(c, r, i): _rank_cell(c, r, i, t),
		func(r, i): p.player_card(p.host[Pages.VIEW], {"name": r[0], "lv": int(r[1]), "id": int(r[2]) if GameData.roles.has(int(r[2])) else 17, "cp": int(r[3]), "rank": i + 1}, 870, 230))

func open_claw_rank(_a = null) -> void:
	var res := p.ccb(Pages.VIEW, "zhuarenzhe", "scene/HuoDongPaiHang", Vector2(640, 320))
	var o: Dictionary = res["outlets"]
	p.click(o, "closeBtn", func(): p.close(Pages.VIEW))
	p.show(o, "joinBtn", str(p.cur[Pages.MAIN].get("name", "")) != "1")
	p.click(o, "joinBtn", func(): p.close(Pages.VIEW); p.go("1"))
	p.set_text(o, "RankingLabel", 3); p.set_text(o, "PointLabel", SaveManager.get_player().get("name", ""))
	p.table(p.host[Pages.VIEW], Rect2(355, 115, 580, 390), Vector2(580, 66), [["MadaraUchiha", 0, 60, 0], ["Hashirama", 0, 58, 0]], func(c, r, i): _rank_cell(c, r, i, 6))
