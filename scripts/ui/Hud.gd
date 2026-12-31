extends Control
class_name Hud
## 1:1 port of cocos-web UserInfor (top-left) + HomeMenu / HomeUpMenuCCB (right icons and bottom dock).
## Usage: Hud.new().setup(village, "home" | "adventure" | "") ; "" = UserInfor only (building scenes).

const W := 1280.0
const H := 640.0
const GREY := Color(100.0 / 255.0, 100.0 / 255.0, 100.0 / 255.0)
const DOCK := ["juntuan", "haoyou", "beibao", "duanzao", "shiyanshi", "huoban", "buzhen", "paibing", "paihangbang", "costume"]
const DOCK_LV := {"juntuan": 15, "buzhen": 30, "paihangbang": 6, "shiyanshi": 4}

static var menu_open := false # BuildData.menuStatus, closed by default

var v
var ty := ""
var _infor: Control
var _money := {}
var _vip: Control
var _lv: Control
var _dock_pos := {}
var _o := {}
var _up := {}
var _moving := false

func setup(village, p_ty: String = "") -> Hud:
	v = village; ty = p_ty
	name = "Hud"
	size = Vector2(W, H)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_group("hud")
	if ty != "": _build_menu()
	if ty != "adventure": _build_user() # AdventureScene only has the menus
	refresh()
	return self

## NumberBox: digit sprites image/iRGB32/<prefix><digit>.png, `centered` = anchor in the middle.
static func number(num, prefix: String = "n-", centered: bool = true) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var e := 27.0
	match prefix:
		"m-": e = 20.0
		"v": e = 25.0
		"j-": e = 22.0
	var s := str(num)
	var f := -(e * s.length()) / 2.0 + e / 2.0
	for i in range(s.length()):
		var t := GameData.ui("iRGB32", prefix + s[i])
		if t == null: continue
		var sp := CCBLoader.sprite(t)
		if centered: CCBLoader.place(c, sp, e * i + f, 0)
		else: CCBLoader.place(c, sp, e * i, 0, 0, 0)
	c.set_meta("w", e * s.length())
	return c

static func clock(s: int) -> String: return "%02d:%02d:%02d" % [s / 3600, s / 60 % 60, s % 60]

static func money_text(n: int) -> String:
	if n >= 1000000: return "%dM" % int(n / 1000000)
	if n >= 10000: return "%dK" % int(n / 1000)
	return str(n)

func _build_user() -> void:
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.position = Vector2(10, 70) # Cocos (10, h - 70)
	var bg := CCBLoader.sprite(GameData.ui("iicon", "h_infor"))
	CCBLoader.place(root, bg, 0, 0, 0, 0)
	CCBLoader.bind_click(bg, _toggle_infor)
	var bw := bg.size.x
	_lv = Control.new(); _lv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	CCBLoader.place(root, _lv, bw / 2.0 - 12.0, 34.0)
	var tj := CCBLoader.sprite(GameData.ui("ibutton", "h_jian"))
	CCBLoader.place(root, tj, bw / 2.0 + 20.0, -130.0, 0, 0)
	CCBLoader.bind_click(tj, func(): v.pages.go("tujian"))
	var fb := CCBLoader.sprite(GameData.ibg("facebook-like"))
	CCBLoader.place(root, fb, 40, -90)
	CCBLoader.bind_click(fb, func(): v.toast("Facebook is not available offline."))
	_vip = Control.new(); _vip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_vip)
	var bx := bw + 30.0
	var i := 0
	for t in ["gold", "silver", "energy"]:
		_money_box(root, t, Vector2(bx + i * (GameData.ui("iicon", "moneyBg").get_width() + 50.0), bg.size.y / 2.0))
		i += 1
	_money_box(root, "force", Vector2(30, -30))
	_infor = Control.new(); _infor.visible = false
	root.add_child(_infor)
	_infor.position = Vector2(0, 10)

func _money_box(root: Control, t: String, pos: Vector2) -> void:
	var box := Control.new(); box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(box); box.position = Vector2(pos.x, -pos.y)
	var bg := CCBLoader.sprite(GameData.ui("iicon", "moneyBg"))
	CCBLoader.place(box, bg, 0, 0, 0, 0.5)
	var cb := func():
		match t:
			"gold": v.pages.go("buyGold")
			"silver": v.pages.buy_silver()
			"energy": v.pages.buy_energy()
			"force": v.pages.go("score")
	CCBLoader.bind_click(bg, cb)
	var plus_w: float = 0.0
	if t != "force":
		var plus := CCBLoader.sprite(GameData.ui("ibutton", "pay" if t == "gold" else "lvsejia"))
		CCBLoader.place(box, plus, bg.size.x, 0)
		CCBLoader.bind_click(plus, cb)
		plus_w = plus.size.x * 0.5 + 4.0
	var ic := CCBLoader.sprite(GameData.ui("iicon", t))
	CCBLoader.place(box, ic, 0, 0)
	CCBLoader.bind_click(ic, cb)
	var left_pad: float = ic.size.x * 0.5 + 4.0
	var right_edge: float = bg.size.x - (plus_w if t != "force" else 14.0)
	var lw: float = maxf(40.0, right_edge - left_pad)
	var l := CCBLoader.label("", 22, Color.BLACK)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.clip_text = true
	l.custom_minimum_size = Vector2(lw, bg.size.y)
	l.size = Vector2(lw, bg.size.y)
	l.position = Vector2(left_pad, -bg.size.y * 0.5)
	box.add_child(l)
	_money[t] = {"l": l, "w": lw}

func _toggle_infor() -> void:
	_infor.visible = not _infor.visible
	_vip.visible = not _infor.visible

func _build_infor() -> void:
	for c in _infor.get_children(): c.queue_free()
	var pl := SaveManager.get_player()
	var req := GameData.get_village_exp_req(int(pl.get("lv", 1)))
	var tf := CCBLoader.label("%s\n%s%d\n%s%s" % [str(pl.get("name", "")), v.pages.text(3142), int(pl.get("lv", 1)), v.pages.text(3143), ("%d/%d" % [int(pl.get("exp", 0)), req]) if req > 0 else "MAX"], 24, Color8(186, 149, 88), true)
	var btn_bg := CCBLoader.sprite(GameData.ui("ibutton", "btn_b_162x38"))
	var h := 10.0 + tf.size.y + 4.0 + btn_bg.size.y
	var np := NinePatchRect.new()
	np.texture = GameData.ui("iRGB32", "RGB32_01")
	var ts := np.texture.get_size()
	np.patch_margin_left = int(ts.x / 3.0); np.patch_margin_right = np.patch_margin_left
	np.patch_margin_top = int(ts.y / 3.0); np.patch_margin_bottom = np.patch_margin_top
	np.size = Vector2(maxf(tf.size.x, btn_bg.size.x) + 20.0, h + 10.0)
	_infor.add_child(np)
	tf.position = Vector2(10, 10); _infor.add_child(tf)
	btn_bg.position = Vector2(10, 14.0 + tf.size.y); _infor.add_child(btn_bg)
	var g := CCBLoader.sprite(GameData.ui("iicon", "xitongshezhi"))
	g.position = (btn_bg.size - g.size) * 0.5; btn_bg.add_child(g)
	CCBLoader.bind_click(btn_bg, func(): _toggle_infor(); v.pages.go("shezhi"))

func refresh() -> void:
	if ty != "": _refresh_menu()
	if _lv == null: return
	var pl := SaveManager.get_player()
	for c in _lv.get_children(): c.queue_free()
	_lv.add_child(number(maxi(1, int(pl.get("lv", 1)))))
	for c in _vip.get_children(): c.queue_free()
	var vi := CCBLoader.sprite(GameData.ui("iRGB32", "vip"))
	var vn := number(int(pl.get("vipLv", 0)), "v", false)
	var vw: float = vi.size.x + 4.0 + float(vn.get_meta("w"))
	_vip.size = Vector2(vw, vi.size.y); _vip.pivot_offset = Vector2(vw / 2.0, 0)
	_vip.scale = Vector2(0.8, 0.8)
	_vip.position = Vector2(GameData.ui("iicon", "h_infor").get_width() + 80.0 - vw / 2.0, 10.0)
	_vip.add_child(vi); vn.position = Vector2(vi.size.x + 4.0, vi.size.y); _vip.add_child(vn)
	CCBLoader.bind_click(_vip, func(): v.pages.go("buyGold"))
	refresh_currencies()
	_build_infor()

func refresh_currencies() -> void:
	if _lv == null or _money.is_empty(): return
	var pl := SaveManager.get_player()
	var vals := {"gold": str(int(pl.get("gold", 0))), "silver": money_text(int(pl.get("silver", 0))),
		"energy": "%d/100" % int(pl.get("energy", 0)), "force": str(SaveManager.get_total_cp())}
	for t in vals:
		var l: Label = _money[t]["l"]
		var max_w: float = float(_money[t]["w"])
		var txt: String = vals[t]
		var fsz: int = 22
		var fnt: Font = l.get_theme_default_font()
		while fsz > 12 and fnt.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x > max_w - 2.0:
			fsz -= 1
		l.add_theme_font_size_override("font_size", fsz)
		l.text = txt

func _build_menu() -> void:
	var dn := CCBLoader.instantiate("home/HomeMenu", Vector2(W, H))
	var dr: Control = dn["root"]
	add_child(dr); dr.position = Vector2(W - 60.0, H - 60.0)
	_o = dn["outlets"]
	for k in ["act_jia", "act_juntuan"]:
		if _o.has(k): _o[k].visible = false
	var acts := {"juntuan": "juntuan", "haoyou": "haoyou", "beibao": "beibao", "duanzao": "enhance", "shiyanshi": "8", "huoban": "huoban",
		"buzhen": "houyuantuan", "paibing": "paibing", "paihangbang": "paihangbang", "costume": "costume"}
	for k in DOCK:
		var n: Control = _o[k]
		_dock_pos[k] = n.position
		CCBLoader.bind_click(n, func(): v.pages.go(acts[k]))
	CCBLoader.bind_click(_o["jia"], _toggle_dock)
	_place_dock()
	var up := CCBLoader.instantiate("home/HomeUpMenuCCB", Vector2(W, H))
	var ur: Control = up["root"]
	add_child(ur); ur.position = Vector2(W - 10.0, 10.0)
	_up = up["outlets"]
	_up["homeBtn"].visible = ty == "adventure"
	_up["adventure"].visible = ty == "home"
	var ua := {"adventure": "adventure", "homeBtn": "home", "jiangli": "huodong", "redian": "JChuodong", "duihuan": "compose2",
		"xuanshang": "11", "wsznBtn": "13", "RSYZ_btn": "RSYZ", "shangBtn": "shopping", "email": "email"}
	for k in ua:
		CCBLoader.bind_click(_up[k], func(): v.pages.go(ua[k]))
	CCBLoader.bind_click(_up["quest"], func(): v.pages.open_quest_dialogue())

func _refresh_menu() -> void:
	var lv := int(SaveManager.get_player().get("lv", 1))
	for k in DOCK_LV:
		_o[k].self_modulate = GREY if lv < int(DOCK_LV[k]) else Color.WHITE
	_up["RSYZ_btn"].self_modulate = GREY if lv < 35 else Color.WHITE
	if _o.has("duanzaoTip"): _o["duanzaoTip"].visible = v.pages.can_forge()
	_up["emailGuang"].visible = v.pages.has_new_mail()
	_up["jiangliGuang"].visible = v.pages.has_daily_reward()
	_up["redianGuang"].visible = v.pages.has_hot_reward()
	_up["xuanshangGuang"].visible = lv > 3 and v.pages.has_quest_ready()
	_up["duihuanGuang"].visible = v.pages.can_compose_hero()
	_up["wsznBtn"].visible = lv >= 5 and int(SaveManager.get_player().get("beastOpen", 0)) == 1
	# Story NPC of the current stage (quest button)
	var npc: String = v.pages.current_npc_xml()
	_up["quest"].visible = npc != ""
	var old: Node = _up["quest"].get_node_or_null("npc")
	if old: old.free()
	if npc != "":
		var h := CCBLoader.sprite(GameData.get_head_tex(npc))
		h.name = "npc"; h.flip_h = true
		var ku: Control = _up["kuang"]
		_up["quest"].add_child(h); _up["quest"].move_child(h, ku.get_index())
		h.position = ku.position + (ku.size - h.size) * 0.5
	_up["gantanhao"].visible = v.pages.show_quest_mark

## HomeMenu.showBtn: an open chapter hides these three, its own menu takes their place.
func show_btn(on: bool) -> void:
	for k in ["jiangli", "duihuan", "homeBtn"]: _up[k].visible = on

func _place_dock() -> void:
	var home: Vector2 = _o["jia"].position
	for k in DOCK:
		var n: Control = _o[k]
		n.visible = menu_open
		n.position = _dock_pos[k] if menu_open else home
	_o["jia"].rotation_degrees = 45.0 if menu_open else 0.0

func _toggle_dock() -> void:
	if _moving: return
	_moving = true
	menu_open = not menu_open
	var tw := create_tween().set_parallel(true)
	for k in DOCK:
		_o[k].visible = true
		tw.tween_property(_o[k], "position", _dock_pos[k] if menu_open else _o["jia"].position, 0.1)
	tw.tween_property(_o["jia"], "rotation_degrees", -45.0 if menu_open else 0.0, 0.1)
	tw.chain().tween_callback(func(): _moving = false; _place_dock())
	for h in get_tree().get_nodes_in_group("chat_box"): h.visible = not menu_open
