extends RefCounted
## Persistent, non-blocking, live-tracking beginner tutorial controller.
## Uses a 4-strip dark spotlight cutout around the real target Control's global rect
## so clicks always pass through directly to the authentic UI underneath, and
## progresses strictly from real game-state/page transitions across 4 guided phases.

var p: Pages
var v
var _layer: CanvasLayer = null
var _overlay: TiroOverlay = null

func _init(pages_) -> void:
	p = pages_
	v = pages_.v

func pages() -> Dictionary:
	return {"tiroScene": [Pages.TIP, open_tiro]}

func get_state() -> Dictionary:
	if not SaveManager.state.has("tiro") or not (SaveManager.state["tiro"] is Dictionary):
		SaveManager.state["tiro"] = {"done": true, "phase": 0, "studied": false, "seen_dlgs": []}
	return SaveManager.state["tiro"]

func ensure_overlay() -> TiroOverlay:
	if _overlay != null and is_instance_valid(_overlay):
		return _overlay
	if v == null or not is_instance_valid(v):
		return null
	var existing: Node = v.get_node_or_null("TiroLayer")
	if existing is CanvasLayer:
		_layer = existing as CanvasLayer
		var ov: Node = _layer.get_node_or_null("TiroOverlay")
		if ov is TiroOverlay:
			_overlay = ov as TiroOverlay
			return _overlay
	_layer = CanvasLayer.new()
	_layer.name = "TiroLayer"
	_layer.layer = 19
	v.add_child(_layer)
	_overlay = TiroOverlay.new()
	_overlay.name = "TiroOverlay"
	_overlay.setup(self)
	_layer.add_child(_overlay)
	return _overlay

func start_if_needed() -> void:
	var st: Dictionary = get_state()
	if not bool(st.get("done", true)):
		var ov: TiroOverlay = ensure_overlay()
		if ov != null:
			ov.sync_now()

func skip_all() -> void:
	var st: Dictionary = get_state()
	st["done"] = true
	st["phase"] = 0
	SaveManager.save()
	if _overlay != null and is_instance_valid(_overlay):
		_overlay.hide_all()
	if v != null and is_instance_valid(v):
		v.toast("Tutorial skipped.")

func open_tiro(_a = null) -> void:
	var ov: TiroOverlay = ensure_overlay()
	if ov != null:
		ov.sync_now()


class TiroOverlay extends Node:
	const W: float = Pages.W
	const H: float = Pages.H
	const PAD: float = 6.0
	const MASK_COLOR := Color(0.0, 0.0, 0.0, 0.36)
	const HIDE_MAIN_PAGES := ["story", "tiroGameOver", "game", "gameLoad", "ninJaRoomSelect", "NinJaCraneSelect"]

	var ctrl
	var p: Pages
	var v

	var root: Control
	var mask_top: ColorRect
	var mask_bottom: ColorRect
	var mask_left: ColorRect
	var mask_right: ColorRect
	var yuan: Control
	var head: Control
	var npc_root: Control
	var npc_sp: TextureRect
	var bub_sp: TextureRect
	var caption_lbl: Label
	var badge_lbl: Label
	var skip_btn: Button

	var _last_caption: String = ""
	var _last_npc_right: bool = true
	var _scrolled_phase: int = 0
	var _last_phase: int = 0

	func setup(controller) -> void:
		ctrl = controller
		p = controller.p
		v = controller.v
		_build_ui()

	func _build_ui() -> void:
		root = Control.new()
		root.name = "TiroRoot"
		root.position = Vector2.ZERO
		root.size = Vector2(W, H)
		root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.visible = false
		add_child(root)

		mask_top = _make_mask("mask_top")
		mask_bottom = _make_mask("mask_bottom")
		mask_left = _make_mask("mask_left")
		mask_right = _make_mask("mask_right")

		# Authentic TiroYuanCCB pulsing ring (driven by its native CCBAnimator).
		var yuan_res: Dictionary = CCBLoader.instantiate("scene/TiroYuanCCB", Vector2.ZERO)
		yuan = yuan_res["root"] as Control
		yuan.name = "TiroYuan"
		_set_mouse_ignore_recursive(yuan)
		root.add_child(yuan)

		# Authentic TiroHeadCCB pointing hand (driven by its native CCBAnimator).
		var head_res: Dictionary = CCBLoader.instantiate("scene/TiroHeadCCB", Vector2.ZERO)
		head = head_res["root"] as Control
		head.name = "TiroHead"
		_set_mouse_ignore_recursive(head)
		root.add_child(head)

		# Authentic TiroTextScene speech bubble (help_npc.png + r_maopao.png).
		npc_root = Control.new()
		npc_root.name = "tiroTextScene"
		npc_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		npc_root.position = Vector2(1150.0, H)
		root.add_child(npc_root)

		var npc_tex: Texture2D = GameData.load_tex("res://assets/dialogues/help_npc.png")
		if npc_tex == null:
			npc_tex = GameData.load_tex("res://assets/dialogues/mingren_d.png")
		if npc_tex != null:
			npc_sp = CCBLoader.sprite(npc_tex, 1.0)
			npc_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
			npc_root.add_child(npc_sp)

		var bub_tex: Texture2D = GameData.ui("iicon", "r_maopao")
		if bub_tex != null:
			bub_sp = CCBLoader.sprite(bub_tex, 1.3)
			bub_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
			npc_root.add_child(bub_sp)
			caption_lbl = CCBLoader.label("", 16, Color.BLACK, true, 196.0, HORIZONTAL_ALIGNMENT_CENTER)
			caption_lbl.name = "tiroCaption"
			caption_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			caption_lbl.position = Vector2((bub_sp.size.x - 196.0) * 0.5, 20.0)
			caption_lbl.size = Vector2(196.0, 112.0)
			caption_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			caption_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bub_sp.add_child(caption_lbl)

		badge_lbl = GameData.make_outline_label("Tutorial 1 / 4", 16, Color(1.0, 0.92, 0.45), 3, Color.BLACK)
		badge_lbl.name = "tiroBadge"
		badge_lbl.position = Vector2(18.0, 196.0)
		badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(badge_lbl)

		skip_btn = GameData.make_sprite_btn("red", "Skip Tutorial", Callable(ctrl, "skip_all"), Vector2(146, 36), 15)
		skip_btn.name = "tiroSkipBtn"
		skip_btn.position = Vector2(18.0, 224.0)
		skip_btn.mouse_filter = Control.MOUSE_FILTER_STOP
		root.add_child(skip_btn)

		_layout_npc(true)

	func _make_mask(n: String) -> ColorRect:
		var m := ColorRect.new()
		m.name = n
		m.color = MASK_COLOR
		m.mouse_filter = Control.MOUSE_FILTER_STOP
		root.add_child(m)
		return m

	func _set_mouse_ignore_recursive(node: Node) -> void:
		if node is Control:
			(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		for c in node.get_children():
			_set_mouse_ignore_recursive(c)

	func hide_all() -> void:
		if root != null and is_instance_valid(root):
			root.visible = false

	func _process(_dt: float) -> void:
		sync_now()

	func _stage_beaten(st_num: int) -> bool:
		var adv_var: Variant = SaveManager.state.get("adventure", {})
		if not (adv_var is Dictionary):
			return false
		var adv_list_var: Variant = (adv_var as Dictionary).get("adv", [])
		if not (adv_list_var is Array):
			return false
		var adv_list: Array = adv_list_var as Array
		if adv_list.is_empty():
			return false
		var ch1_var: Variant = adv_list[0]
		if ch1_var is Array:
			for x in (ch1_var as Array):
				if int(x) == -1 or int(x) == st_num:
					return true
		elif int(ch1_var) == -1 or int(ch1_var) == st_num:
			return true
		return false

	func _stage_1_1_beaten() -> bool:
		return _stage_beaten(1)

	func _deployed_count() -> int:
		var cnt: int = 0
		var hs: Dictionary = SaveManager.get_heros()
		for k in SaveManager.get_deploy_keys():
			if k != null and hs.has(GameData.hkey(k)):
				cnt += 1
		return cnt

	func _find_active_hud(main_page: String) -> Hud:
		if main_page == "home":
			if v != null and v._hud_layer != null:
				var h: Node = v._hud_layer.get_node_or_null("Hud")
				if h is Hud:
					return h as Hud
		else:
			var h2: Node = p.host[Pages.MAIN].get_node_or_null("Hud")
			if h2 is Hud:
				return h2 as Hud
		return null

	func _find_visible_ctrl(par: Node, node_name: String) -> Control:
		if par == null or not is_instance_valid(par):
			return null
		var n: Node = par.find_child(node_name, true, false)
		if n is Control and is_instance_valid(n) and (n as Control).is_visible_in_tree():
			return n as Control
		return null

	func _find_undeployed_cell(picker: Control) -> Control:
		if picker == null or not is_instance_valid(picker):
			return null
		var deployed: Array = []
		for k in SaveManager.get_deploy_keys():
			if k != null:
				deployed.append(GameData.hkey(k))
		var sc: ScrollContainer = null
		for n in picker.find_children("*", "ScrollContainer", true, false):
			if n is ScrollContainer:
				sc = n as ScrollContainer
				break
		var view_rect: Rect2 = sc.get_global_rect() if sc != null else Rect2(0, 0, W, H)
		var stack: Array[Node] = [picker]
		while not stack.is_empty():
			var cur_n: Node = stack.pop_back()
			if cur_n is Control and cur_n.has_meta("tiro_hero_key"):
				var hk: String = str(cur_n.get_meta("tiro_hero_key"))
				var c: Control = cur_n as Control
				if not deployed.has(hk) and c.is_visible_in_tree():
					var gr: Rect2 = c.get_global_rect()
					if gr.size.x > 4.0 and gr.size.y > 4.0 and view_rect.intersects(gr):
						return c
			for ch in cur_n.get_children():
				stack.append(ch)
		return null

	func _ensure_home_dlg(st: Dictionary, dlg_id: int) -> bool:
		var seen: Array = st.get_or_add("seen_dlgs", [])
		if seen.has(dlg_id):
			return false
		seen.append(dlg_id)
		SaveManager.save()
		p.go("dialogue", {"id": dlg_id})
		return true

	func _should_hide_globally(main_page: String) -> bool:
		if v == null or not is_instance_valid(v) or p == null:
			return true
		if not SaveManager.state.has("tiro"):
			return true
		var st: Dictionary = ctrl.get_state()
		if bool(st.get("done", true)):
			return true
		if bool(v._in_battle) or bool(v._loading_battle):
			return true
		if HIDE_MAIN_PAGES.has(main_page):
			return true
		if p.is_open("dialogue"):
			return true
		if not p.cur[Pages.PROMPT].is_empty() or not p.cur[Pages.TIP].is_empty():
			return true
		if v.popup_root != null and v.popup_root.get_child_count() > 0:
			return true
		if v._modal_dim != null and v._modal_dim.visible:
			return true
		var hud: Hud = _find_active_hud(main_page)
		if hud != null and bool(hud._moving):
			return true
		return false

	func _resolve_target() -> Dictionary:
		var main_page: String = str(p.cur[Pages.MAIN].get("name", "home"))
		var content_page: String = str(p.cur[Pages.CONTENT].get("name", ""))
		var view_page: String = str(p.cur[Pages.VIEW].get("name", ""))
		var st: Dictionary = ctrl.get_state()

		var stage1_done: bool = _stage_1_1_beaten()
		var hero_count: int = SaveManager.get_heros().size()
		var dep_count: int = _deployed_count()

		# Auto-complete guard for veteran or already-completed saves.
		if stage1_done and dep_count >= 2:
			st["done"] = true
			st["phase"] = 0
			SaveManager.save()
			hide_all()
			v.toast("Tutorial complete! Have fun, Hokage!")
			return {}

		var school_num: int = int(p.building(2).get("num", 5))
		var studied: bool = bool(st.get("studied", false)) or school_num < 5

		var phase: int = 1
		if not stage1_done:
			phase = 1
		elif not studied:
			phase = 2
		elif hero_count < 2:
			phase = 3
		else:
			phase = 4

		if int(st.get("phase", 0)) != phase:
			st["phase"] = phase
			SaveManager.save()
		if main_page != "home":
			_scrolled_phase = 0
		_last_phase = phase

		var hud: Hud = _find_active_hud(main_page)

		# === Phase 1: First Story Mission (Stage 1-1) ===
		if phase == 1:
			if main_page == "home":
				var adv_btn: Control = hud._up.get("adventure") as Control if hud != null else null
				return _pack_ctrl(1, adv_btn, "Tap World Map to start your first mission!")
			if main_page == "adventure":
				if view_page == "adventureStage":
					return _pack_ctrl(1, _find_visible_ctrl(p.host[Pages.VIEW], "gotoGameBtn"), "Tap Fight to battle!")
				if content_page == "adventureChapter":
					var st_node: Control = _find_visible_ctrl(p.host[Pages.CONTENT], "tiro_stage_1_1")
					return _pack_ctrl(1, st_node, "Select Stage 1-1.")
				if content_page == "" and view_page == "":
					var ch1: Control = _find_visible_ctrl(p.host[Pages.MAIN], "adven_1")
					if ch1 != null:
						var map_sc: ScrollContainer = p.host[Pages.MAIN].find_child("tiro_map_sc", true, false) as ScrollContainer
						if map_sc != null and not map_sc.get_global_rect().encloses(ch1.get_global_rect()):
							map_sc.scroll_horizontal = maxi(0, int(map_sc.scroll_horizontal + ch1.get_global_rect().get_center().x - W * 0.5))
					return _pack_ctrl(1, ch1, "Enter Konoha Village (Chapter 1).")
			return {}

		# === Phase 2: Ninjutsu School (Learn a Skill) ===
		if phase == 2:
			if main_page == "adventure":
				if view_page == "adventureStage":
					return _pack_ctrl(2, _find_visible_ctrl(p.host[Pages.VIEW], "closeBtn"), "Close the stage window.")
				if content_page == "adventureChapter":
					return _pack_ctrl(2, _find_visible_ctrl(p.host[Pages.CONTENT], "closeBtn"), "Return to World Map.")
				var home_btn: Control = hud._up.get("homeBtn") as Control if hud != null else null
				return _pack_ctrl(2, home_btn, "Return to your Village!")
			if main_page == "home":
				if _ensure_home_dlg(st, 200006):
					return {}
				if _scrolled_phase != 2 and v.home != null:
					v.home.scroll_to_building(2)
					_scrolled_phase = 2
				if v.home != null and v.home._menu.visible and int(v.home._menu_bid) == 2:
					return _pack_ctrl(2, _find_visible_ctrl(v.home._menu, "tiro_enter_btn"), "Tap Enter to visit Ninjutsu School!")
				if v.home != null:
					var rect: Rect2 = v.home.get_building_rect(2)
					if rect.size.x > 1.0 and rect.size.y > 1.0:
						var bd: Dictionary = v.home._buildings.get(2, {})
						var silver_ic: Control = bd.get("icon") as Control if bd.has("icon") else null
						var cap: String = "Collect Silver, then tap Ninjutsu School!" if (silver_ic != null and silver_ic.visible) else "Tap the Ninjutsu School!"
						var center := Vector2(rect.get_center().x, minf(rect.get_center().y, 380.0))
						return _pack_rect(2, rect, center, cap)
				return {}
			if main_page == "2":
				return _pack_ctrl(2, _find_visible_ctrl(p.host[Pages.MAIN], "chujixuexi"), "Tap Basic Study to learn a new jutsu!")
			return {}

		# === Phase 3: Unlock Lv.3 -> Ninja Hut (Free Claw Recruit) ===
		if phase == 3:
			if p.lv() < 3:
				if main_page == "2":
					return _pack_ctrl(3, _find_visible_ctrl(p.host[Pages.MAIN], "closeBtn"), "Close Ninjutsu School to continue!")
				if main_page == "home":
					var adv_btn3: Control = hud._up.get("adventure") as Control if hud != null else null
					return _pack_ctrl(3, adv_btn3, "Reach Village Lv.3 on the World Map to unlock Ninja Hut!")
				if main_page == "adventure":
					if view_page == "adventureStage":
						return _pack_ctrl(3, _find_visible_ctrl(p.host[Pages.VIEW], "gotoGameBtn"), "Tap Fight to earn Village EXP!")
					if content_page == "adventureChapter":
						var next_st: int = 2 if not _stage_beaten(2) else (3 if not _stage_beaten(3) else 1)
						var st_node3: Control = _find_visible_ctrl(p.host[Pages.CONTENT], "tiro_stage_1_%d" % next_st)
						return _pack_ctrl(3, st_node3, "Clear this stage to reach Lv.3!")
					var ch1_btn3: Control = _find_visible_ctrl(p.host[Pages.MAIN], "adven_1")
					return _pack_ctrl(3, ch1_btn3, "Enter Konoha Village (Chapter 1).")
				return {}
			if main_page == "adventure":
				if view_page == "adventureStage":
					return _pack_ctrl(3, _find_visible_ctrl(p.host[Pages.VIEW], "closeBtn"), "Close the stage window.")
				if content_page == "adventureChapter":
					return _pack_ctrl(3, _find_visible_ctrl(p.host[Pages.CONTENT], "closeBtn"), "Return to World Map.")
				var home_btn3: Control = hud._up.get("homeBtn") as Control if hud != null else null
				return _pack_ctrl(3, home_btn3, "Return to your Village!")
			if main_page == "2":
				return _pack_ctrl(3, _find_visible_ctrl(p.host[Pages.MAIN], "closeBtn"), "Close Ninjutsu School to return to Village.")
			if main_page == "home":
				if _ensure_home_dlg(st, 200007):
					return {}
				if _scrolled_phase != 3 and v.home != null:
					v.home.scroll_to_building(1)
					_scrolled_phase = 3
				if v.home != null and v.home._menu.visible and int(v.home._menu_bid) == 1:
					return _pack_ctrl(3, _find_visible_ctrl(v.home._menu, "tiro_enter_btn"), "Tap Enter to visit Ninja Hut!")
				if v.home != null:
					var rect1: Rect2 = v.home.get_building_rect(1)
					if rect1.size.x > 1.0 and rect1.size.y > 1.0:
						var bd1: Dictionary = v.home._buildings.get(1, {})
						var silver_ic1: Control = bd1.get("icon") as Control if bd1.has("icon") else null
						var cap1: String = "Collect Silver, then tap Ninja Hut!" if (silver_ic1 != null and silver_ic1.visible) else "Tap Ninja Hut to recruit a new ninja!"
						var center1 := Vector2(rect1.get_center().x, minf(rect1.get_center().y, 380.0))
						return _pack_rect(3, rect1, center1, cap1)
				return {}
			if main_page == "1":
				return _pack_ctrl(3, _find_visible_ctrl(p.host[Pages.MAIN], "tiro_claw_basic"), "Tap Free Capture to recruit your new ninja!")
			return {}

		# === Phase 4: Deploy Your New Ninja ===
		if main_page == "1":
			return _pack_ctrl(4, _find_visible_ctrl(p.host[Pages.MAIN], "tiro_claw_close"), "Close Ninja Hut.")
		if main_page == "home":
			if hud != null:
				if not Hud.menu_open:
					return _pack_ctrl(4, hud._o.get("jia") as Control, "Tap the menu button at the bottom-right.")
				return _pack_ctrl(4, hud._o.get("paibing") as Control, "Tap Deploy to add your new ninja to the team!")
			return {}
		if main_page == "paibing":
			var picker: Control = _find_visible_ctrl(p.host[Pages.MAIN], "tiro_role_picker")
			if picker != null:
				return _pack_ctrl(4, _find_undeployed_cell(picker), "Select your new ninja to deploy them!")
			var mars: Array = SaveManager.get_deploy_keys()
			var slot_idx: int = 1
			for i in range(3):
				if i >= mars.size() or mars[i] == null:
					slot_idx = i
					break
			return _pack_ctrl(4, _find_visible_ctrl(p.host[Pages.MAIN], "xuanzheBtn%d" % slot_idx), "Tap an empty slot to deploy your new ninja!")
		return {}

	func _pack_ctrl(phase: int, node: Control, caption: String) -> Dictionary:
		if node == null or not is_instance_valid(node) or not node.is_visible_in_tree():
			return {}
		var gr: Rect2 = node.get_global_rect()
		if gr.size.x < 1.0 or gr.size.y < 1.0:
			return {}
		return {"phase": phase, "rect": gr, "center": gr.get_center(), "caption": caption, "node": node}

	func _pack_rect(phase: int, rect: Rect2, center: Vector2, caption: String) -> Dictionary:
		return {"phase": phase, "rect": rect, "center": center, "caption": caption, "node": null}

	func _layout_npc(on_right: bool) -> void:
		_last_npc_right = on_right
		npc_root.position = Vector2(1150.0 if on_right else 130.0, H)
		if npc_sp != null:
			npc_sp.flip_h = on_right
			npc_sp.position = Vector2(-npc_sp.size.x * 0.5, -npc_sp.size.y)
		if bub_sp != null:
			bub_sp.flip_h = on_right
			bub_sp.position = Vector2(-bub_sp.size.x - 10.0 if on_right else 10.0, -205.0 - bub_sp.size.y)

	func sync_now() -> void:
		if root == null or not is_instance_valid(root):
			return
		var main_page: String = str(p.cur[Pages.MAIN].get("name", "home"))
		if _should_hide_globally(main_page):
			root.visible = false
			return
		var info: Dictionary = _resolve_target()
		if info.is_empty():
			root.visible = false
			return

		var phase: int = int(info["phase"])
		var raw_rect: Rect2 = info["rect"] as Rect2
		var center: Vector2 = info["center"] as Vector2
		var caption: String = str(info["caption"])

		var screen_rect := Rect2(0.0, 0.0, W, H)
		var hole: Rect2 = raw_rect.grow(PAD).intersection(screen_rect)
		if hole.size.x < 4.0 or hole.size.y < 4.0:
			root.visible = false
			return

		root.visible = true

		# 4 mask strips frame the open cutout hole (nothing blocks clicks inside the hole).
		mask_top.position = Vector2(0.0, 0.0)
		mask_top.size = Vector2(W, hole.position.y)

		mask_bottom.position = Vector2(0.0, hole.end.y)
		mask_bottom.size = Vector2(W, maxf(0.0, H - hole.end.y))

		mask_left.position = Vector2(0.0, hole.position.y)
		mask_left.size = Vector2(hole.position.x, hole.size.y)

		mask_right.position = Vector2(hole.end.x, hole.position.y)
		mask_right.size = Vector2(maxf(0.0, W - hole.end.x), hole.size.y)

		# Keep ring & pointing hand centered on the live target point.
		yuan.position = center
		head.position = center

		# Speech bubble sits opposite the target horizontally.
		var on_right: bool = center.x < W * 0.55
		if on_right != _last_npc_right:
			_layout_npc(on_right)
		if caption != _last_caption and caption_lbl != null:
			_last_caption = caption
			caption_lbl.text = caption

		badge_lbl.text = "Tutorial %d / 4" % phase
		var top_left_zone := Rect2(0.0, 180.0, 185.0, 90.0)
		if hole.intersects(top_left_zone):
			badge_lbl.position = Vector2(540.0, 14.0)
			skip_btn.position = Vector2(540.0, 42.0)
		else:
			badge_lbl.position = Vector2(18.0, 196.0)
			skip_btn.position = Vector2(18.0, 224.0)
