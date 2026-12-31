extends Control
## Village.gd — Authentic 1:1 Konoha Village Hub + Full-Screen Scene Layer +
## Authentic Folder-Tab Modals + Skill Tooltip Popup + Full-Screen 3v3 Battle Engine

const FeaturesCore := preload("res://scripts/ui/FeaturesCore.gd")
const FeaturesEconomy := preload("res://scripts/ui/FeaturesEconomy.gd")
const FeaturesPvP := preload("res://scripts/ui/FeaturesPvP.gd")
const BattleScene := preload("res://scripts/ui/BattleScene.gd")

var core
var econ
var pvp

var body_container: VBoxContainer
var sort_by: String = "cp"
var sort_desc: bool = true

var pages: Pages
var home: HomeWorld
var full_root: Control          # drawing target of the page that is being built (set by Pages.enter)
var _hud_layer: CanvasLayer
var _modal_layer: CanvasLayer
var _modal_dim: ColorRect
var _content_panel: PanelContainer
var _modal_tabs_bar: HBoxContainer
var _content_title: Label
var _body_scroll: ScrollContainer
var _popup_layer: CanvasLayer
var popup_root: Control
var _toast_layer: Control
var _in_battle: bool = false
var _loading_battle: bool = false
var _last_battle_args: Dictionary = {}
var _pending_levelup: Dictionary = {}
var _levelup_flush_queued: bool = false

func _ready() -> void:
	if SaveManager.state.is_empty():
		SaveManager.load_slot(1)
	core = FeaturesCore.new(self)
	econ = FeaturesEconomy.new(self)
	pvp = FeaturesPvP.new(self)
	pages = Pages.new(self)
	add_child(DragScroll.new())
	_build_ui()
	refresh_village_chibis()
	if not SaveManager.village_leveled_up.is_connected(_on_village_leveled_up):
		SaveManager.village_leveled_up.connect(_on_village_leveled_up)
	GameData.play_bgm("homeSound0")
	var pname: String = str(SaveManager.get_player().get("name", "")).strip_edges()
	if pname == "":
		pages.go.call_deferred("story") # a new game starts with the opening story
	elif SaveManager.state.has("tiro") and not bool(SaveManager.state["tiro"].get("done", true)):
		pages.go.call_deferred("tiroScene")

func _on_village_leveled_up(info: Dictionary) -> void:
	if _pending_levelup.is_empty():
		_pending_levelup = info.duplicate()
	else:
		_pending_levelup["leveled_up"] = true
		_pending_levelup["new_lv"] = maxi(int(_pending_levelup.get("new_lv", 1)), int(info.get("new_lv", 1)))
		_pending_levelup["new_energy"] = int(info.get("new_energy", _pending_levelup.get("new_energy", 0)))
		_pending_levelup["exp"] = int(info.get("exp", _pending_levelup.get("exp", 0)))
		_pending_levelup["req"] = int(info.get("req", _pending_levelup.get("req", 0)))
	if not _levelup_flush_queued:
		_levelup_flush_queued = true
		flush_pending_levelup.call_deferred()

func flush_pending_levelup() -> void:
	_levelup_flush_queued = false
	if _pending_levelup.is_empty() or _in_battle:
		return
	if pages.top_layer() == Pages.TIP or pages.is_open("gameLoad") or pages.is_open("dialogue"):
		return
	var info: Dictionary = _pending_levelup.duplicate()
	_pending_levelup = {}
	open_village_levelup_popup(info)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if not pages.is_home_only() or popup_root.get_child_count() > 0 or _modal_dim.visible:
			if not _in_battle: pages.back()

func _build_ui() -> void:
	var bg_base := ColorRect.new()
	bg_base.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_base.color = Color.BLACK
	add_child(bg_base)
	home = HomeWorld.new()
	add_child(home)

	# One CanvasLayer per page layer of the web router.
	_hud_layer = CanvasLayer.new(); _hud_layer.layer = 5; add_child(_hud_layer)
	_modal_layer = CanvasLayer.new(); _modal_layer.layer = 11; add_child(_modal_layer)
	_popup_layer = CanvasLayer.new(); _popup_layer.layer = 15; add_child(_popup_layer)
	var hosts: Array = []
	for z in [8, 9, 10, 16, 17]:
		var cl := CanvasLayer.new(); cl.layer = z; add_child(cl)
		var h := Control.new()
		h.size = Vector2(1280, 640); h.visible = false; h.clip_contents = true
		h.mouse_filter = Control.MOUSE_FILTER_STOP
		cl.add_child(h); hosts.append(h)
	full_root = hosts[0]
	pages.setup(hosts)
	home.setup(self)
	_hud_layer.add_child(Hud.new().setup(self, "home"))
	var tl := CanvasLayer.new(); tl.layer = 20; add_child(tl)
	_toast_layer = Control.new(); _toast_layer.size = Vector2(1280, 640); _toast_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl.add_child(_toast_layer)

	# Authentic Folder-Tab Parchment Modal
	_modal_dim = ColorRect.new()
	_modal_dim.visible = false
	_modal_dim.position = Vector2.ZERO; _modal_dim.size = Vector2(1280, 640)
	_modal_dim.color = Color(0.0, 0.0, 0.0, 0.52)
	_modal_layer.add_child(_modal_dim)

	_modal_tabs_bar = HBoxContainer.new()
	_modal_tabs_bar.position = Vector2(144, 14)
	_modal_tabs_bar.size = Vector2(960, 46)
	_modal_tabs_bar.add_theme_constant_override("separation", 6)
	_modal_dim.add_child(_modal_tabs_bar)

	_content_panel = PanelContainer.new()
	_content_panel.position = Vector2(112, 52)
	_content_panel.size = Vector2(1056, 566)
	_content_panel.custom_minimum_size = Vector2(1056, 566)
	_content_panel.add_theme_stylebox_override("panel", GameData.make_9patch("iRGB32", "RGB_FF_05", 22, 18, 16))
	_modal_dim.add_child(_content_panel)

	var mvb := VBoxContainer.new()
	mvb.add_theme_constant_override("separation", 8)
	_content_panel.add_child(mvb)

	_content_title = GameData.make_outline_label("", 19, Color(1.0, 0.90, 0.52), 3, Color(0.28, 0.12, 0.03))
	_content_title.visible = false
	mvb.add_child(_content_title)

	_body_scroll = ScrollContainer.new()
	_body_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mvb.add_child(_body_scroll)

	body_container = VBoxContainer.new()
	body_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_container.add_theme_constant_override("separation", 8)
	_body_scroll.add_child(body_container)

	# Floating X close button pinned to top-right corner of modal frame (exact game style!)
	var close_x := GameData.make_tex_btn(GameData.ui("ibutton", "X"), Vector2(54, 52), close_all_overlays)
	close_x.position = Vector2(1134, 24); close_x.size = Vector2(54, 52)
	_modal_dim.add_child(close_x)

	# Topmost Popup Layer (Skill Tooltip, Stage Detail, Claw Pull Result, UR Picker!)
	popup_root = Control.new()
	popup_root.position = Vector2.ZERO; popup_root.size = Vector2(1280, 640)
	popup_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_popup_layer.add_child(popup_root)

# === SCENE & OVERLAY API ===
func open_ccbi_scene(ccb_rel_path: String, parent_size: Vector2 = Vector2(1280, 640), root_offset: Vector2 = Vector2.ZERO) -> Dictionary:
	_clear_host()
	var dim := ColorRect.new()
	dim.position = Vector2.ZERO; dim.size = Vector2(1280, 640)
	dim.color = Color.BLACK if pages.top_layer() == Pages.MAIN else Color(0, 0, 0, Pages.DIM)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	full_root.add_child(dim)
	var res := CCBLoader.instantiate(ccb_rel_path, parent_size)
	var root_ctrl: Control = res["root"]
	root_ctrl.position += root_offset
	full_root.add_child(root_ctrl)
	var o: Dictionary = res["outlets"]
	if o.has("helpBtn"): CCBLoader.bind_click(o["helpBtn"], func(): pages.help_top())
	return res

func _clear_host() -> void:
	_in_battle = false
	clear_legacy()
	for c in full_root.get_children():
		full_root.remove_child(c); c.queue_free()
	full_root.visible = true

func clear_legacy() -> void:
	_modal_dim.visible = false
	clear_popup()

## Closes an old-style popup/modal if one is open. Returns true when something was closed.
func close_legacy() -> bool:
	if popup_root.get_child_count() > 0:
		clear_popup(); return true
	return false

## MainView changed: buildings that show the top-left HUD in cocos-web get it here.
func on_main_page(page: String) -> void:
	_in_battle = page == "game"
	home.enabled = page == "home"
	_hud_layer.visible = page == "home"
	GameData.play_page_bgm(page)
	if page in ["adventure", "4", "2", "3", "9", "12", "15", "16"]:
		(func():
			if str(pages.cur[Pages.MAIN].get("name", "")) != page: return
			var host: Control = pages.host[Pages.MAIN]
			for c in host.get_children(): if c is Hud: return
			host.add_child(Hud.new().setup(self, "adventure" if page == "adventure" else ""))
		).call_deferred()

func open_full_scene(bg_name: String = "") -> Control:
	_clear_host()
	var bt: Texture2D = GameData.get_bg_tex(bg_name) if not bg_name.is_empty() else null
	if bt:
		var bg := TextureRect.new()
		bg.texture = bt
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg.position = Vector2.ZERO; bg.size = Vector2(1280, 640)
		full_root.add_child(bg)
	return full_root

func add_scene_close_btn(parent: Control, pos: Vector2 = Vector2(1208, 14), show_help: bool = true) -> void:
	if show_help:
		var hb := GameData.make_tex_btn(GameData.ui("ibutton", "helpBtn"), Vector2(54, 52), func(): pages.help_top())
		hb.position = Vector2(pos.x - 62, pos.y); hb.size = Vector2(54, 52)
		parent.add_child(hb)
	var xb := GameData.make_tex_btn(GameData.ui("ibutton", "X"), Vector2(56, 54), close_all_overlays)
	xb.position = pos; xb.size = Vector2(56, 54)
	parent.add_child(xb)

func clear_modal(title: String = "") -> void:
	clear_popup()
	for c in _modal_tabs_bar.get_children():
		c.queue_free()
	for c in body_container.get_children():
		c.queue_free()
	_content_title.text = title
	_content_title.visible = not title.is_empty()
	_modal_dim.visible = true

func open_tabs_modal(tabs: Array, active_idx: int, on_tab: Callable, title: String = "") -> void:
	clear_modal(title)
	for i in range(tabs.size()):
		var is_act := i == active_idx
		var idx := i
		var tb := Button.new()
		tb.text = str(tabs[i])
		tb.custom_minimum_size = Vector2(118, 42)
		tb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tb.add_theme_font_size_override("font_size", (15 if str(tabs[i]).length() > 9 else 17) if is_act else (13 if str(tabs[i]).length() > 9 else 15))
		tb.add_theme_color_override("font_color", Color.WHITE if is_act else Color(0.32, 0.20, 0.10))
		tb.add_theme_stylebox_override("normal", GameData.make_9patch("ibutton", "btn_huangse" if is_act else "btn_b_162x38", 12.0, 12.0, 6.0))
		tb.add_theme_stylebox_override("hover", GameData.make_9patch("ibutton", "btn_huangse", 12.0, 12.0, 6.0))
		tb.add_theme_stylebox_override("pressed", GameData.make_9patch("ibutton", "btn_huangse", 12.0, 12.0, 6.0))
		tb.pressed.connect(func():
			GameData.play_sfx("click")
			on_tab.call(idx)
		)
		_modal_tabs_bar.add_child(tb)

func open_popup_box(sz: Vector2 = Vector2(520, 340)) -> Control:
	clear_popup()
	popup_root.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.position = Vector2.ZERO; dim.size = Vector2(1280, 640)
	dim.color = Color(0, 0, 0, 0.55)
	popup_root.add_child(dim)
	var btn_dismiss := Button.new()
	btn_dismiss.position = Vector2.ZERO; btn_dismiss.size = Vector2(1280, 640)
	btn_dismiss.flat = true
	btn_dismiss.pressed.connect(clear_popup)
	dim.add_child(btn_dismiss)

	var box := PanelContainer.new()
	box.position = Vector2((1280 - sz.x) * 0.5, (640 - sz.y) * 0.5)
	box.size = sz; box.custom_minimum_size = sz
	box.add_theme_stylebox_override("panel", GameData.make_9patch("iRGB32", "RGB_FF_05", 20, 16, 14))
	dim.add_child(box)

	var xb := GameData.make_tex_btn(GameData.ui("ibutton", "X"), Vector2(48, 46), clear_popup)
	xb.position = Vector2((1280 + sz.x) * 0.5 - 26, (640 - sz.y) * 0.5 - 20)
	xb.size = Vector2(48, 46)
	dim.add_child(xb)
	return box

func clear_popup() -> void:
	for c in popup_root.get_children():
		c.queue_free()
	popup_root.mouse_filter = Control.MOUSE_FILTER_IGNORE

func show_skill_tooltip(sk: Dictionary) -> void:
	clear_popup()
	popup_root.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := Button.new()
	dim.position = Vector2.ZERO; dim.size = Vector2(1280, 640); dim.flat = true
	dim.pressed.connect(clear_popup)
	popup_root.add_child(dim)

	var res := CCBLoader.instantiate("scene/SkillShowInfor", Vector2.ZERO)
	var tip_root: Control = res["root"]
	tip_root.position = Vector2(640, 320)
	dim.add_child(tip_root)
	# Authentic rounded parchment frame around SkillShowInfor card
	var frame := Panel.new()
	frame.position = Vector2(-194, -206); frame.size = Vector2(388, 396)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel", GameData.make_9patch("iRGB32", "RGB_FF_05", 18.0, 0.0, 0.0))
	tip_root.add_child(frame); tip_root.move_child(frame, 0)
	var o: Dictionary = res["outlets"]
	var q := int(sk.get("quality", 1))
	# Add skill icon top-left inside SkillShowInfor
	var sk_ic: Control = make_framed_icon(GameData.get_skill_tex(str(sk.get("icon", ""))), q, 68.0)
	sk_ic.position = Vector2(-176, -182)
	sk_ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tip_root.add_child(sk_ic)
	CCBLoader.set_text(o.get("titleTF"), str(sk.get("alt", "Jutsu")))
	if o.has("titleTF") and o["titleTF"] is Label:
		o["titleTF"].position = Vector2(-94, -170)
		o["titleTF"].size = Vector2(266, 52)
		o["titleTF"].horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		o["titleTF"].autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		o["titleTF"].add_theme_color_override("font_color", GameData.get_rank_color(q).darkened(0.32))
		o["titleTF"].add_theme_font_size_override("font_size", 16)
	CCBLoader.set_text(o.get("pingjiatxt"), "Grade:")
	if o.has("pingjiatxt") and o["pingjiatxt"] is Label:
		o["pingjiatxt"].position = Vector2(68, -202); o["pingjiatxt"].size = Vector2(68, 24)
		o["pingjiatxt"].add_theme_color_override("font_color", Color(0.18, 0.14, 0.10))
		o["pingjiatxt"].add_theme_font_size_override("font_size", 16)
	CCBLoader.set_text(o.get("qualityTF"), GameData.get_rank_label(q))
	if o.has("qualityTF") and o["qualityTF"] is Label:
		o["qualityTF"].position = Vector2(130, -204); o["qualityTF"].size = Vector2(56, 26)
		o["qualityTF"].add_theme_color_override("font_color", GameData.get_rank_color(q).darkened(0.20))
		o["qualityTF"].add_theme_font_size_override("font_size", 19)
	var desc_lines := [
		"Type: Ninjutsu (%s)" % GameData.get_rank_label(q),
		"Chakra: %s" % str(sk.get("chakra", "None")),
		"Damage: %s" % str(sk.get("val", sk.get("rate", "125% Strength"))),
		"Effect: %s" % str(sk.get("desc", "Unleashes powerful ninjutsu damage.")),
		"Trigger rate: %s%%" % str(sk.get("trigger", sk.get("prob", "21"))),
	]
	CCBLoader.set_text(o.get("txtTF"), "\n".join(desc_lines))
	if o.has("txtTF") and o["txtTF"] is Label:
		o["txtTF"].position = Vector2(-176, -100)
		o["txtTF"].size = Vector2(352, 265)
		o["txtTF"].add_theme_color_override("font_color", Color(0.14, 0.10, 0.08))
		o["txtTF"].add_theme_font_size_override("font_size", 16)
		o["txtTF"].autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

## X buttons: closes the top page and returns to the one below it.
func close_all_overlays() -> void:
	_in_battle = false
	pages.back()

func open_codex() -> void: pages.go("tujian")

## PromptBox: black bar with an elastic pop-in, 150 px below the top edge, 3 seconds.
func toast(msg: String) -> void:
	if msg == "": return
	for c in _toast_layer.get_children(): c.queue_free()
	GameData.play_sfx("recommend")
	var res := CCBLoader.instantiate("scene/PromptBoxCCB", Vector2(1280, 640))
	var r: Control = res["root"]; var o: Dictionary = res["outlets"]
	_toast_layer.add_child(r)
	var tf: Label = o["txtTF"]; var bg: Control = o["txtBg"]
	CCBLoader.set_text(tf, msg)
	var tx: float = tf.get_meta("cocos_pos").x; var bx: float = bg.get_meta("cocos_pos").x
	var w := tf.size.x + 2.0 * (tx - bx)
	bg.size.x = w
	r.position = Vector2(640.0 - w / 2.0, 150.0)
	var tw := r.create_tween()
	for k in ["mc", "bg"]:
		if not o.has(k): continue
		o[k].scale = Vector2.ZERO
		tw.parallel().tween_property(o[k], "scale", Vector2.ONE, 0.9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC).set_delay(0.0 if k == "mc" else 0.4)
	tw.tween_interval(3.0)
	tw.tween_callback(r.queue_free)

func refresh_hud() -> void:
	for h in get_tree().get_nodes_in_group("hud"):
		if not h.is_queued_for_deletion(): h.refresh()

func refresh_hud_fast() -> void:
	for h in get_tree().get_nodes_in_group("hud"):
		if h.is_queued_for_deletion(): continue
		if h.has_method("refresh_currencies"): h.refresh_currencies()
		else: h.refresh()

func open_village_levelup_popup(info: Dictionary) -> void:
	_pending_levelup = {}
	refresh_hud()
	if home != null and is_instance_valid(home):
		for bid in [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17]:
			home.refresh_building(bid)
	pages.go("upLevel", info)

func refresh_village_chibis() -> void:
	home.refresh()

func get_sorted_heroes() -> Array:
	var heros := SaveManager.get_heros()
	var entries: Array = []
	for k in heros.keys():
		var h: Dictionary = heros[k]
		var r := GameData.get_role(int(h.get("id", 17)))
		var st := GameData.calc_hero_stats(h)
		entries.append({"key": str(k), "hero": h, "name": str(r.get("alt", "")), "cp": int(st["cp"])})
	entries.sort_custom(func(a, b):
		if sort_by == "name": return (a["name"] > b["name"]) if sort_desc else (a["name"] < b["name"])
		return (a["cp"] > b["cp"]) if sort_desc else (a["cp"] < b["cp"])
	)
	return entries

func make_hero_card(_hero_key: String, h: Dictionary, badge_text: String = "") -> PanelContainer:
	var rid := int(h.get("id", 17))
	var r := GameData.get_role(rid)
	var q := int(r.get("quality", 1))
	var st := GameData.calc_hero_stats(h)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(158, 184)
	card.add_theme_stylebox_override("panel", GameData.make_9patch("iRGB32", "RGB_FF_01", 14.0, 6.0, 6.0))
	var vb := VBoxContainer.new(); vb.alignment = BoxContainer.ALIGNMENT_CENTER; vb.add_theme_constant_override("separation", 3)
	card.add_child(vb)

	var top := HBoxContainer.new()
	var rk_tex := GameData.get_rank_badge_tex(q)
	if rk_tex:
		var rki := TextureRect.new(); rki.texture = rk_tex; rki.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rki.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; rki.custom_minimum_size = Vector2(36, 20)
		top.add_child(rki)
	var sp := Control.new(); sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL; top.add_child(sp)
	if not badge_text.is_empty():
		var b := Label.new(); b.text = badge_text; b.add_theme_font_size_override("font_size", 11); b.add_theme_color_override("font_color", Color(0.82, 0.20, 0.12))
		top.add_child(b)
	vb.add_child(top)

	var pwrap := Control.new(); pwrap.custom_minimum_size = Vector2(78, 78); pwrap.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var frm := TextureRect.new(); frm.size = Vector2(78, 78); frm.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; frm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frm.texture = GameData.get_quality_frame_tex("item", q); pwrap.add_child(frm)
	var img := TextureRect.new(); img.position = Vector2(6, 6); img.size = Vector2(66, 66); img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; img.texture = GameData.get_head_tex(GameData.get_hero_display_xml(h))
	pwrap.add_child(img)
	vb.add_child(pwrap)

	var nm := Label.new(); nm.text = str(r.get("alt", "Ninja #%d" % rid)); nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.add_theme_font_size_override("font_size", 12); nm.add_theme_color_override("font_color", Color(0.24, 0.14, 0.06)); nm.clip_text = true
	vb.add_child(nm)
	var info := Label.new(); info.text = "Lv.%d • CP %d" % [int(h.get("lv", 1)), int(st["cp"])]; info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_font_size_override("font_size", 11); info.add_theme_color_override("font_color", Color(0.45, 0.30, 0.16))
	vb.add_child(info)
	return card

## ItemBox / RoleHeadBox of the web client: slot, picture at its natural size (0.9455), quality frame on top.
func make_framed_icon(tex: Texture2D, q: int, sz: float = 56.0) -> Control:
	var w := Control.new(); w.custom_minimum_size = Vector2(sz, sz); w.size = Vector2(sz, sz)
	var head := tex != null and (tex.resource_path.contains("/heads/") or tex.get_size() == Vector2(70, 70))
	var k := sz / 64.0
	var add := func(t: Texture2D, s2: Vector2):
		if t == null: return
		var r := TextureRect.new(); r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; r.texture = t
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE; r.size = s2; r.position = (Vector2(sz, sz) - s2) / 2.0
		w.add_child(r)
	if head: add.call(tex, Vector2(sz, sz))
	else:
		add.call(GameData.ui("iicon", "bg_item"), Vector2(sz, sz))
		if tex:
			var ts := tex.get_size()
			add.call(tex, ts * (minf(64.0 / ts.x, 64.0 / ts.y) if ts.x > 64.0 or ts.y > 64.0 else 0.9455) * k)
	if q > 0: add.call(GameData.get_quality_frame_tex("skill" if head else "item", q), Vector2(sz, sz))
	return w

# === FULL-SCREEN 1:1 AUTHENTIC BATTLE SCENE (GameLayerScene + 277 VFX Armatures!) ===
func start_animated_battle(title: String, enemies: Array, rewards: Dictionary, bg_name: String = "shulin", on_finish: Callable = Callable(), opts: Dictionary = {}) -> void:
	if _loading_battle:
		return
	if bool(opts.get("skip_load", false)):
		_launch_battle_now(title, enemies, rewards, bg_name, on_finish, opts)
		return
	_loading_battle = true
	_in_battle = true
	GameData.play_sfx("drums")
	pages.go("gameLoad", {
		"done": func():
			_loading_battle = false
			_launch_battle_now(title, enemies, rewards, bg_name, on_finish, opts),
		"abort": func():
			_loading_battle = false
			_in_battle = false,
	})

func _launch_battle_now(title: String, enemies: Array, rewards: Dictionary, bg_name: String = "shulin", on_finish: Callable = Callable(), opts: Dictionary = {}) -> void:
	pages.enter(Pages.MAIN, "game")
	_last_battle_args = {"title": title, "enemies": enemies, "rewards": rewards, "bg": bg_name}
	_clear_host()
	_in_battle = true
	var bs := BattleScene.new()
	bs.name = "BattleScene"
	bs.battle_closed.connect(func(): _in_battle = false)
	full_root.add_child(bs)
	bs.setup(self, title, enemies, rewards, bg_name, on_finish, opts)

# === SHARED AUTHENTIC SUB-UI POPUPS (GainNinJaCCB / SkillShowInfor / SKillReplaceNew) ===
func open_gain_ninja_popup(role_id: int, on_close: Callable = Callable()) -> void:
	pages.go("gainNinJa", {"rid": role_id, "done": on_close})

func open_skill_info_popup(skill_id: int, hero_key: String = "", slot_cat: int = 0, slot_idx: int = -1, on_changed: Callable = Callable()) -> void:
	if skill_id <= 0 or not GameData.skills.has(skill_id):
		return
	var sk := GameData.get_skill(skill_id)
	clear_popup()
	popup_root.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.position = Vector2.ZERO; dim.size = Vector2(1280, 640)
	dim.color = Color(0, 0, 0, 0.42)
	popup_root.add_child(dim)
	var bg_dismiss := Button.new(); bg_dismiss.position = Vector2.ZERO; bg_dismiss.size = Vector2(1280, 640); bg_dismiss.flat = true
	bg_dismiss.pressed.connect(clear_popup); dim.add_child(bg_dismiss)

	# Authentic dark translucent web Tooltip (`image/iRGB32/RGB32_01.png`)!
	var wrap := CenterContainer.new()
	wrap.position = Vector2.ZERO; wrap.size = Vector2(1280, 640)
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.add_child(wrap)

	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(404, 0)
	box.add_theme_stylebox_override("panel", GameData.make_9patch("iRGB32", "RGB32_01", 14.0, 18.0, 16.0))
	wrap.add_child(box)

	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 7); box.add_child(vb)
	var has_slot: bool = (not hero_key.is_empty() and slot_idx >= 0)
	var cur_sstar: int = SaveManager.get_hero_skill_star(hero_key, slot_cat, slot_idx) if has_slot else 0
	var uinfo: Dictionary = GameData.get_skill_upgrade_info(skill_id, cur_sstar)
	var eff_q: int = int(uinfo["eff_q"])
	var stars_cnt: int = int(uinfo["stars"])
	var sp_have: int = SaveManager.get_spoint()
	var cost_sp: int = int(uinfo["cost_sp"])
	var can_up: bool = bool(uinfo["can_upgrade"])

	var ref_bonus: int = 0
	if not hero_key.is_empty() and SaveManager.get_heros().has(hero_key):
		var h_st: Dictionary = GameData.calc_hero_stats(SaveManager.get_heros()[hero_key])
		ref_bonus = int(h_st.get("refine_map", {}).get(skill_id, 0))

	# Header: Icon + Name + Grade + Star row (`createXingXing`)
	var top := HBoxContainer.new(); top.add_theme_constant_override("separation", 10)
	top.add_child(make_framed_icon(GameData.get_skill_tex(str(sk.get("icon", ""))), eff_q, 54.0))
	var tvb := VBoxContainer.new(); tvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tvb.add_theme_constant_override("separation", 2)
	var nm := Label.new()
	nm.text = "%s  [%s]" % [str(sk.get("alt", "Jutsu")), GameData.get_rank_label(eff_q)]
	nm.custom_minimum_size = Vector2(280, 0)
	nm.add_theme_font_size_override("font_size", 18)
	nm.add_theme_color_override("font_color", GameData.get_rank_color(eff_q))
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tvb.add_child(nm)
	var st_row := HBoxContainer.new(); st_row.add_theme_constant_override("separation", 2)
	var max_disp_stars: int = 3 if eff_q >= 8 else 4
	for si in range(max_disp_stars):
		var s_ic := TextureRect.new()
		s_ic.texture = GameData.ui("iicon", "quality_xx_%d" % (eff_q if si < stars_cnt else 0))
		s_ic.custom_minimum_size = Vector2(18, 18); s_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		st_row.add_child(s_ic)
	tvb.add_child(st_row)
	top.add_child(tvb); vb.add_child(top)

	# Helper for authentic 2-column dark-tooltip rows (warm yellow label, crisp white value)
	var add_kv := func(k_txt: String, v_txt: String, v_col: Color = Color.WHITE):
		var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 8)
		var kl := Label.new(); kl.text = k_txt; kl.custom_minimum_size = Vector2(92, 0)
		kl.add_theme_font_size_override("font_size", 14)
		kl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.44))
		row.add_child(kl)
		var vl := Label.new(); vl.text = v_txt; vl.custom_minimum_size = Vector2(260, 0)
		vl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vl.add_theme_font_size_override("font_size", 14)
		vl.add_theme_color_override("font_color", v_col)
		row.add_child(vl)
		vb.add_child(row)

	var type_map := {0: "Ninjutsu", 1: "Summon", 2: "Secret", 3: "Tailed Beast", 4: "Passive"}
	add_kv.call("Type:", str(type_map.get(int(sk.get("type", 0)), "Jutsu")))
	var ch_names := {1: "Fire", 2: "Wind", 3: "Lightning", 4: "Earth", 5: "Water"}
	var ch_raw: String = str(sk.get("chakra", ""))
	if not ch_raw.is_empty():
		var ch_list: Array = []
		for tok in ch_raw.split("|"):
			if tok.strip_edges().is_valid_int():
				var cn: String = str(ch_names.get(int(tok.strip_edges()), ""))
				if not cn.is_empty(): ch_list.append(cn)
		if not ch_list.is_empty():
			add_kv.call("Chakra:", ", ".join(ch_list))

	var dmg_raw: String = str(sk.get("descDmg", ""))
	var dmg_disp: String = dmg_raw
	var base_pct: int = 0
	var dmg_suffix: String = ""
	if dmg_raw.contains("%"):
		var parts: PackedStringArray = dmg_raw.split("%")
		if parts[0].strip_edges().is_valid_int():
			base_pct = int(parts[0].strip_edges())
			dmg_suffix = " " + parts[1].strip_edges() if parts.size() > 1 else ""
			dmg_disp = "%d%%%s" % [base_pct + int(uinfo["bonus_pct"]), dmg_suffix]
	if not dmg_disp.is_empty():
		add_kv.call("Damage:", dmg_disp)

	var trig_v: int = int(float(sk.get("probability", sk.get("pro", 25))))
	if trig_v < 0: trig_v = 100
	add_kv.call("Trigger:", "%d%%" % trig_v)
	var lim_v: int = int(float(sk.get("limit", sk.get("times", 0))))
	if lim_v > 0:
		add_kv.call("Limit:", "%d %s" % [lim_v, "time" if lim_v == 1 else "times"])
	if ref_bonus > 0:
		add_kv.call("Gear Refine:", "+%d%%" % ref_bonus, Color(0.45, 0.94, 1.0))
	add_kv.call("Effect:", str(sk.get("desc", "Executes a powerful shinobi technique.")))

	# Authentic Star Upgrade footer (`show_skill_btn`)
	if has_slot:
		var div := ColorRect.new(); div.custom_minimum_size = Vector2(0, 2)
		div.color = Color(1.0, 1.0, 1.0, 0.45); vb.add_child(div)
		if can_up:
			if eff_q < 8:
				var nxt_lbl := Label.new()
				nxt_lbl.text = "4 stars to upgrade to %s" % GameData.get_rank_label(mini(8, eff_q + 1))
				nxt_lbl.add_theme_font_size_override("font_size", 13)
				nxt_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.50))
				vb.add_child(nxt_lbl)
			if base_pct > 0:
				var b_prev := Label.new()
				b_prev.text = "Upgrade: %d%% -> %d%%%s" % [base_pct + int(uinfo["bonus_pct"]), base_pct + int(uinfo["next_bonus_pct"]), dmg_suffix]
				b_prev.add_theme_font_size_override("font_size", 13)
				b_prev.add_theme_color_override("font_color", Color(0.55, 1.0, 0.58))
				vb.add_child(b_prev)
			var act_row := HBoxContainer.new(); act_row.add_theme_constant_override("separation", 8)
			var sp_ic := TextureRect.new(); sp_ic.texture = GameData.ui("iicon", "spoint")
			sp_ic.custom_minimum_size = Vector2(26, 26); sp_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			sp_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			act_row.add_child(sp_ic)
			var sp_lbl := Label.new(); sp_lbl.text = "%d / %d" % [sp_have, cost_sp]
			sp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			sp_lbl.add_theme_font_size_override("font_size", 15)
			sp_lbl.add_theme_color_override("font_color", Color.WHITE if sp_have >= cost_sp else Color(1.0, 0.45, 0.42))
			act_row.add_child(sp_lbl)
			var spacer := Control.new(); spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			act_row.add_child(spacer)

			var can_afford: bool = sp_have >= cost_sp
			var up_btn := GameData.make_tex_btn(GameData.ui("ibutton", "btn_h_104x38" if can_afford else "btn_huise"), Vector2(108, 38), func():
				toast(SaveManager.upgrade_hero_skill(hero_key, slot_cat, slot_idx))
				refresh_hud()
				if on_changed.is_valid(): on_changed.call()
				open_skill_info_popup(skill_id, hero_key, slot_cat, slot_idx, on_changed)
			)
			var up_txt := TextureRect.new(); up_txt.texture = GameData.ui("ibutton", "upstar")
			up_txt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; up_txt.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			up_txt.position = Vector2(10, 9); up_txt.size = Vector2(88, 20)
			up_txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
			up_btn.add_child(up_txt)
			act_row.add_child(up_btn)
			vb.add_child(act_row)
		else:
			var max_l := Label.new(); max_l.text = "MAX STAR REACHED"
			max_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			max_l.add_theme_font_size_override("font_size", 14)
			max_l.add_theme_color_override("font_color", Color(1.0, 0.88, 0.25))
			vb.add_child(max_l)

	# Auto-centered cleanly inside 1136x640 by CenterContainer!

func _build_skill_show_infor(sid: int, title_txt: String = "") -> Control:
	var res := CCBLoader.instantiate("scene/SkillShowInfor", Vector2.ZERO)
	var root: Control = res["root"]
	var o: Dictionary = res["outlets"]
	var sk: Dictionary = GameData.get_skill(sid)
	var q: int = clampi(int(sk.get("quality", 1)), 1, 8)
	var icon_c: Control = make_framed_icon(GameData.get_skill_tex(str(sk.get("icon", ""))), q, 72.0)
	icon_c.position = Vector2(-36, -164)
	icon_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(icon_c)
	var rk := GameData.make_outline_label(GameData.get_rank_label(q), 14, GameData.get_rank_color(q), 3)
	rk.position = Vector2(-34, -114); rk.size = Vector2(68, 18); rk.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(rk)

	CCBLoader.set_text(o.get("titleTF"), title_txt)
	if o.has("titleTF") and o["titleTF"] is Label:
		o["titleTF"].position = Vector2(-175, -210)
		o["titleTF"].size = Vector2(200, 26)
		o["titleTF"].horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		o["titleTF"].add_theme_font_size_override("font_size", 16)
		o["titleTF"].add_theme_color_override("font_color", Color(0.24, 0.14, 0.06))
	CCBLoader.set_text(o.get("pingjiatxt"), "Quality:")
	if o.has("pingjiatxt") and o["pingjiatxt"] is Label:
		o["pingjiatxt"].position = Vector2(60, -207)
		o["pingjiatxt"].size = Vector2(64, 24)
		o["pingjiatxt"].horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		o["pingjiatxt"].add_theme_font_size_override("font_size", 14)
		o["pingjiatxt"].add_theme_color_override("font_color", Color(0.22, 0.14, 0.08))
	CCBLoader.set_text(o.get("qualityTF"), GameData.get_rank_label(q))
	if o.has("qualityTF") and o["qualityTF"] is Label:
		o["qualityTF"].position = Vector2(124, -210)
		o["qualityTF"].size = Vector2(46, 28)
		o["qualityTF"].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		o["qualityTF"].add_theme_font_size_override("font_size", 19)
		o["qualityTF"].add_theme_color_override("font_color", GameData.get_rank_color(q).darkened(0.18))
	var ch_names := {1: "Fire", 2: "Wind", 3: "Lightning", 4: "Earth", 5: "Water"}
	var lines: Array = ["Jutsu: %s" % str(sk.get("alt", "Jutsu"))]
	var ch_raw: String = str(sk.get("chakra", ""))
	if not ch_raw.is_empty():
		var ch_list: Array = []
		for tok in ch_raw.split("|"):
			if tok.strip_edges().is_valid_int():
				var cn: String = str(ch_names.get(int(tok.strip_edges()), ""))
				if not cn.is_empty(): ch_list.append(cn)
		if not ch_list.is_empty():
			lines.append("Chakra: %s" % ", ".join(ch_list))
	var dmg_s: String = str(sk.get("descDmg", ""))
	if not dmg_s.is_empty():
		lines.append("Damage: %s" % dmg_s)
	lines.append("Effect: %s" % str(sk.get("desc", "")))
	CCBLoader.set_text(o.get("txtTF"), "\n".join(lines))
	if o.has("txtTF") and o["txtTF"] is Label:
		o["txtTF"].position = Vector2(-172, -74)
		o["txtTF"].size = Vector2(344, 240)
		o["txtTF"].autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		o["txtTF"].add_theme_font_size_override("font_size", 15)
		o["txtTF"].add_theme_color_override("font_color", Color(0.18, 0.12, 0.08))
	return root

func _build_skill_show_infor1(sid: int) -> Control:
	var res := CCBLoader.instantiate("scene/SkillShowInfor1", Vector2.ZERO)
	var root: Control = res["root"]
	var o: Dictionary = res["outlets"]
	var sk: Dictionary = GameData.get_skill(sid)
	var q: int = clampi(int(sk.get("quality", 1)), 1, 8)
	var icon_c: Control = make_framed_icon(GameData.get_skill_tex(str(sk.get("icon", ""))), q, 76.0)
	icon_c.position = Vector2(-140, -124)
	icon_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(icon_c)
	var rk := GameData.make_outline_label(GameData.get_rank_label(q), 14, GameData.get_rank_color(q), 3)
	rk.position = Vector2(-138, -70); rk.size = Vector2(72, 18); rk.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(rk)

	var ch_names := {1: "Fire", 2: "Wind", 3: "Lightning", 4: "Earth", 5: "Water"}
	var lines: Array = ["Jutsu: %s" % str(sk.get("alt", "Jutsu"))]
	var ch_raw: String = str(sk.get("chakra", ""))
	if not ch_raw.is_empty():
		var ch_list: Array = []
		for tok in ch_raw.split("|"):
			if tok.strip_edges().is_valid_int():
				var cn: String = str(ch_names.get(int(tok.strip_edges()), ""))
				if not cn.is_empty(): ch_list.append(cn)
		if not ch_list.is_empty():
			lines.append("Chakra: %s" % ", ".join(ch_list))
	var dmg_s: String = str(sk.get("descDmg", ""))
	if not dmg_s.is_empty():
		lines.append("Damage: %s" % dmg_s)
	lines.append("Effect: %s" % str(sk.get("desc", "")))
	CCBLoader.set_text(o.get("txtTF"), "\n".join(lines))
	if o.has("txtTF") and o["txtTF"] is Label:
		o["txtTF"].position = Vector2(-46, -138)
		o["txtTF"].size = Vector2(440, 140)
		o["txtTF"].autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		o["txtTF"].add_theme_font_size_override("font_size", 15)
		o["txtTF"].add_theme_color_override("font_color", Color(0.18, 0.12, 0.08))
	return root

func open_gain_skill_popup(sid: int, on_done: Callable = Callable()) -> void:
	if sid <= 0 or not GameData.skills.has(sid):
		return
	clear_popup()
	popup_root.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.position = Vector2.ZERO; dim.size = Vector2(1280, 640)
	dim.color = Color(0, 0, 0, 0.62)
	popup_root.add_child(dim)

	var res := CCBLoader.instantiate("scene/GainSKill", Vector2.ZERO)
	var gr: Control = res["root"]
	gr.position = Vector2(640, 320)
	dim.add_child(gr)
	var o: Dictionary = res["outlets"]

	var card := _build_skill_show_infor(sid, "New Skill")
	card.position = Vector2(0, 20)
	gr.add_child(card)

	var done_fn := func():
		clear_popup()
		refresh_hud()
		if on_done.is_valid(): on_done.call()
	if o.has("okBtn") and o["okBtn"] is Control:
		o["okBtn"].z_index = 20
		CCBLoader.bind_click(o["okBtn"], done_fn)
	else:
		var ob := GameData.make_tex_btn(GameData.ui("ibutton", "queren"), Vector2(138, 44), done_fn)
		ob.position = Vector2(-69, 232); ob.z_index = 20
		gr.add_child(ob)

func open_skill_replace_new_popup(hero_key: String, new_sid: int, on_done: Callable = Callable()) -> void:
	var h: Dictionary = SaveManager.get_heros().get(hero_key, {})
	if h.is_empty() or not GameData.skills.has(new_sid):
		return
	var new_sk: Dictionary = GameData.get_skill(new_sid)
	var new_q: int = clampi(int(new_sk.get("quality", 1)), 1, 8)
	var qref: Dictionary = GameData.quality_refs.get(new_q, {})
	var sp_parts: PackedStringArray = str(qref.get("sp", "")).split("|")
	var sp_gain: int = int(sp_parts[0]) if sp_parts.size() > 0 and sp_parts[0].strip_edges().is_valid_int() else 0
	sp_gain = maxi(sp_gain, maxi(10, new_q * 20))

	clear_popup()
	popup_root.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.position = Vector2.ZERO; dim.size = Vector2(1280, 640)
	dim.color = Color(0, 0, 0, 0.65)
	popup_root.add_child(dim)

	var res := CCBLoader.instantiate("scene/SKillReplaceNew", Vector2.ZERO)
	var rr: Control = res["root"]
	rr.position = Vector2(640, 320)
	dim.add_child(rr)
	var o: Dictionary = res["outlets"]

	var info1 := _build_skill_show_infor1(new_sid)
	info1.position = Vector2(-210, 22)
	info1.z_index = 10
	rr.add_child(info1)

	CCBLoader.set_text(o.get("infoTF"), "Give up to get +%d" % sp_gain)
	if o.has("infoTF") and o["infoTF"] is Label:
		o["infoTF"].position = Vector2(-115, 256)
		o["infoTF"].size = Vector2(280, 26)
		o["infoTF"].horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		o["infoTF"].add_theme_font_size_override("font_size", 15)
		o["infoTF"].add_theme_color_override("font_color", Color(0.24, 0.14, 0.06))
		o["infoTF"].z_index = 10

	var finish_cb := func(msg: String):
		toast(msg); clear_popup(); refresh_hud()
		if on_done.is_valid(): on_done.call()

	if o.has("giveupBtn") and o["giveupBtn"] is Control:
		o["giveupBtn"].z_index = 20
		CCBLoader.bind_click(o["giveupBtn"], func():
			finish_cb.call(SaveManager.giveup_pending_skill(true))
		)
		var g_tex: Texture2D = GameData.ui("ibutton", "giveup")
		if g_tex:
			var g_lbl := TextureRect.new()
			g_lbl.texture = g_tex
			g_lbl.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			g_lbl.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			g_lbl.size = Vector2(74, 42)
			g_lbl.position = o["giveupBtn"].position + (o["giveupBtn"].size - g_lbl.size) * 0.5
			g_lbl.z_index = 22
			g_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rr.add_child(g_lbl)

	var sm = h.get("skill", [[], [], []])
	var nj: Array = sm[0] if (sm is Array and sm.size() > 0 and sm[0] is Array) else []
	for c in range(5):
		var cur_sid: int = int(nj[c]) if c < nj.size() and nj[c] != null else 0
		if cur_sid <= 0 or not GameData.skills.has(cur_sid):
			continue
		var cs: Dictionary = GameData.get_skill(cur_sid)
		var cur_star: int = SaveManager.get_hero_skill_star(hero_key, 0, c)
		var uinfo: Dictionary = GameData.get_skill_upgrade_info(cur_sid, cur_star)
		var eff_q: int = int(uinfo["eff_q"])
		var x_pos: float = -290.0 + 140.0 * float(c)

		var nm_l := Label.new()
		var raw_nm: String = str(cs.get("alt", "Jutsu"))
		nm_l.text = raw_nm if raw_nm.length() <= 18 else (raw_nm.substr(0, 16) + "..")
		nm_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm_l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		nm_l.clip_text = true
		nm_l.add_theme_font_size_override("font_size", 11)
		nm_l.add_theme_color_override("font_color", Color(0.18, 0.12, 0.08))
		nm_l.z_index = 10
		rr.add_child(nm_l)
		nm_l.position = Vector2(x_pos - 62.0, 68.0)
		nm_l.size = Vector2(124.0, 34.0)

		var ic: Control = make_framed_icon(GameData.get_skill_tex(str(cs.get("icon", ""))), eff_q, 70.0)
		ic.position = Vector2(x_pos - 35.0, 108.0)
		ic.z_index = 10
		rr.add_child(ic)
		if cur_star > 0:
			var sb_l := GameData.make_outline_label("★%d" % cur_star, 11, Color(1.0, 0.90, 0.25), 3)
			sb_l.position = Vector2(4, 3); sb_l.size = Vector2(54, 16); ic.add_child(sb_l)
		var rkl := GameData.make_outline_label(GameData.get_rank_label(eff_q), 13, GameData.get_rank_color(eff_q), 3)
		rkl.position = Vector2(4, 49); rkl.size = Vector2(62, 18); rkl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; ic.add_child(rkl)
		var cid_c: int = cur_sid
		var idx_c: int = c
		var ib := Button.new(); ib.position = Vector2.ZERO; ib.size = Vector2(70, 70); ib.flat = true
		ib.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		ib.pressed.connect(func(): open_skill_info_popup(cid_c, hero_key, 0, idx_c))
		ic.add_child(ib)

		var rep_b := GameData.make_tex_btn(GameData.ui("ibutton", "btnReplace"), Vector2(114, 38), func():
			finish_cb.call(SaveManager.replace_pending_skill(idx_c))
		)
		rep_b.position = Vector2(x_pos - 57.0, 194.0)
		rep_b.size = Vector2(114, 38)
		rep_b.z_index = 15
		rr.add_child(rep_b)

func open_skill_replace_compare_popup(hero_key: String, new_sid: int, old_sid: int, on_done: Callable = Callable()) -> void:
	if new_sid <= 0 or not GameData.skills.has(new_sid):
		return
	if old_sid <= 0 or not GameData.skills.has(old_sid):
		open_gain_skill_popup(new_sid, on_done)
		return
	clear_popup()
	popup_root.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.position = Vector2.ZERO; dim.size = Vector2(1280, 640)
	dim.color = Color(0, 0, 0, 0.65)
	popup_root.add_child(dim)

	var res := CCBLoader.instantiate("scene/SKillReplace", Vector2.ZERO)
	var rr: Control = res["root"]
	rr.position = Vector2(640, 320)
	dim.add_child(rr)
	var o: Dictionary = res["outlets"]

	var new_card := _build_skill_show_infor(new_sid, "New Skill")
	new_card.position = Vector2(-230, 14); new_card.z_index = 10
	rr.add_child(new_card)
	var old_card := _build_skill_show_infor(old_sid, "Current Skill")
	old_card.position = Vector2(230, 14); old_card.z_index = 10
	rr.add_child(old_card)

	var arr_ic := TextureRect.new()
	arr_ic.texture = GameData.ui("iicon", "jiantou3")
	arr_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	arr_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	arr_ic.position = Vector2(-27, -14); arr_ic.size = Vector2(54, 42); arr_ic.z_index = 12
	rr.add_child(arr_ic)

	var finish_cb := func(msg: String):
		toast(msg); clear_popup(); refresh_hud()
		if on_done.is_valid(): on_done.call()
	if o.has("okBtn") and o["okBtn"] is Control:
		o["okBtn"].z_index = 20
		CCBLoader.bind_click(o["okBtn"], func(): finish_cb.call(SaveManager.replace_pending_skill(0)))
	if o.has("closeBtn") and o["closeBtn"] is Control:
		o["closeBtn"].z_index = 20
		CCBLoader.bind_click(o["closeBtn"], func(): finish_cb.call(SaveManager.giveup_pending_skill(false)))

func open_skill_codex(filter_type: int = 0) -> void:
	var tab_types := [0, 1, 3]
	var active_tab: int = 0
	for i in range(tab_types.size()):
		if tab_types[i] == filter_type:
			active_tab = i
	open_tabs_modal(["Ninjutsu", "Summon", "Tailed Beast"], active_tab, func(idx: int):
		open_skill_codex(tab_types[idx])
	)
	var t_want: int = tab_types[active_tab]
	var list: Array = []
	for sk_v in GameData.skills.values():
		if int(sk_v.get("type", -1)) == t_want:
			list.append(sk_v)
	list.sort_custom(func(a, b): return int(a.get("quality", 1)) > int(b.get("quality", 1)))
	var grid := GridContainer.new(); grid.columns = 6
	grid.add_theme_constant_override("h_separation", 10); grid.add_theme_constant_override("v_separation", 10)
	for sk_o in list:
		var sid: int = int(sk_o.get("id", 0))
		var q: int = clampi(int(sk_o.get("quality", 1)), 1, 8)
		var card := PanelContainer.new(); card.custom_minimum_size = Vector2(168, 128)
		card.add_theme_stylebox_override("panel", GameData.make_9patch("iRGB32", "RGB_FF_01", 10.0, 6.0, 6.0))
		var cvb := VBoxContainer.new(); cvb.alignment = BoxContainer.ALIGNMENT_CENTER; cvb.add_theme_constant_override("separation", 4)
		var ic := make_framed_icon(GameData.get_skill_tex(str(sk_o.get("icon", ""))), q, 60.0)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var clk := Button.new(); clk.position = Vector2.ZERO; clk.size = Vector2(60, 60); clk.flat = true
		clk.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		clk.pressed.connect(func(): open_skill_info_popup(sid))
		ic.add_child(clk)
		cvb.add_child(ic)
		var nl := Label.new(); nl.text = "%s [%s]" % [str(sk_o.get("alt", "Jutsu")), GameData.get_rank_label(q)]
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nl.clip_text = true; nl.custom_minimum_size = Vector2(150, 34)
		nl.add_theme_font_size_override("font_size", 11); nl.add_theme_color_override("font_color", GameData.get_rank_color(q).darkened(0.28))
		cvb.add_child(nl)
		card.add_child(cvb); grid.add_child(card)
	body_container.add_child(grid)

func open_skill_replace_popup(hero_key: String, new_sid: int, slot_cat: int, on_done: Callable = Callable()) -> void:
	if slot_cat == 0:
		open_skill_replace_new_popup(hero_key, new_sid, on_done)
		return
	var h: Dictionary = SaveManager.get_heros().get(hero_key, {})
	var sm = h.get("skill", [[], [], []])
	var cur_arr: Array = sm[slot_cat] if (sm is Array and sm.size() > slot_cat and sm[slot_cat] is Array) else []
	var old_sid: int = int(cur_arr[0]) if not cur_arr.is_empty() and cur_arr[0] != null else 0
	if old_sid > 0:
		open_skill_replace_compare_popup(hero_key, new_sid, old_sid, on_done)
	else:
		open_gain_skill_popup(new_sid, on_done)
