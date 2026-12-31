extends RefCounted
class_name CCBLoader
## Universal CocosBuilder (.ccbi -> JSON) -> Godot 4.8 Control Translator
## Preserves exact Cocos2d coordinates, anchorPoint, ignoreAnchorPointForPosition,
## CCScale9Sprite insets/sizes, CCLabelTTF fonts/alignment/colors, and CCBFile nesting!

static var _json_cache: Dictionary = {}

## cocos-web has no "Helvetica-Bold" family, so the browser draws those labels in its default serif.
static var _serif: SystemFont
static func serif_font() -> SystemFont:
	if _serif == null:
		_serif = SystemFont.new()
		_serif.font_names = PackedStringArray(["Times New Roman", "Liberation Serif", "Noto Serif"])
	return _serif

static func _load_json(rel_path: String) -> Dictionary:
	var clean := rel_path.replace("\\", "/").trim_prefix("/").trim_prefix("ccb/").trim_suffix(".ccbi").trim_suffix(".ccb").trim_suffix(".json")
	var full := "res://data/ccb/%s.json" % clean
	if _json_cache.has(full):
		return _json_cache[full]
	if not FileAccess.file_exists(full):
		push_warning("[CCBLoader] Missing CCB JSON: " + full)
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(full))
	if parsed is Dictionary:
		_json_cache[full] = parsed
		return parsed
	return {}

static func instantiate(rel_path: String, parent_size: Vector2 = Vector2(1280, 640)) -> Dictionary:
	var data := _load_json(rel_path)
	if data.is_empty() or not data.has("root"):
		var fallback := Control.new()
		fallback.size = parent_size
		return {"root": fallback, "outlets": {}, "sub_outlets": {}}
	var outlets := {}
	var sub_outlets := {}
	var tracks: Array = []
	var root_ctrl := _build_node(data["root"], parent_size, outlets, sub_outlets, tracks)
	if not tracks.is_empty():
		var anim := CCBAnimator.new()
		anim.name = "CCBAnimator"
		anim.setup(data.get("seqs", []), int(data.get("auto", -1)), tracks)
		root_ctrl.add_child(anim)
		root_ctrl.set_meta("ccb_anim", anim)
	return {"root": root_ctrl, "outlets": outlets, "sub_outlets": sub_outlets}

static func _pf(props: Dictionary, key: String, default_val: float = 0.0) -> float:
	var val = _p(props, key, default_val)
	if val is Array and not val.is_empty():
		return float(val[0])
	if val is int or val is float:
		return float(val)
	if val is bool:
		return 1.0 if val else 0.0
	return default_val

static func _p(props: Dictionary, key: String, default_val = null):
	if not props.has(key):
		return default_val
	var entry = props[key]
	if entry is Dictionary and entry.has("v"):
		return entry["v"]
	return default_val

static func _resolve_size(raw: Array, parent_size: Vector2, default_sz: Vector2 = Vector2.ZERO) -> Vector2:
	if raw.size() < 3:
		return default_sz
	var w := float(raw[0])
	var h := float(raw[1])
	var t := int(raw[2])
	match t:
		0: return Vector2(w, h) # ABSOLUTE
		1: return Vector2(parent_size.x * w / 100.0, parent_size.y * h / 100.0) # PERCENT
		2: return Vector2(parent_size.x - w, parent_size.y - h) # RELATIVE_CONTAINER
		3: return Vector2(parent_size.x * w / 100.0, h) # H_PERCENT
		4: return Vector2(w, parent_size.y * h / 100.0) # V_PERCENT
		5: return Vector2(w, h) # MULTIPLY_RES (1x)
	return Vector2(w, h)

static func _resolve_pos(raw: Array, parent_size: Vector2) -> Vector2:
	if raw.size() < 3:
		return Vector2.ZERO
	var x := float(raw[0])
	var y := float(raw[1])
	var t := int(raw[2])
	match t:
		0: return Vector2(x, y) # BOTTOM_LEFT
		1: return Vector2(x, parent_size.y - y) # TOP_LEFT
		2: return Vector2(parent_size.x - x, parent_size.y - y) # TOP_RIGHT
		3: return Vector2(parent_size.x - x, y) # BOTTOM_RIGHT
		4: return Vector2(parent_size.x * x / 100.0, parent_size.y * y / 100.0) # PERCENT
		5: return Vector2(x, y) # MULTIPLY_RES
	return Vector2(x, y)

static func _build_node(nd: Dictionary, parent_size: Vector2, outlets: Dictionary, sub_outlets: Dictionary, tracks: Array = []) -> Control:
	var cls := str(nd.get("cls", "CCNode"))
	var var_name := str(nd.get("var", ""))
	var props: Dictionary = nd.get("props", {})

	var node: Control = null
	var tex: Texture2D = null
	var explicit_size := Vector2.ZERO
	var has_explicit_size := false

	# Determine base node size & control type
	if cls == "CCSprite":
		var sf = _p(props, "displayFrame", null)
		if sf is Array and sf.size() >= 2:
			tex = GameData.resolve_ccb_tex(str(sf[0]), str(sf[1]))
		var tr := TextureRect.new()
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if tex:
			tr.texture = tex
			explicit_size = tex.get_size()
			has_explicit_size = true
		var flip = _p(props, "flip", null)
		if flip is Array and flip.size() >= 2:
			tr.flip_h = bool(flip[0])
			tr.flip_v = bool(flip[1])
		node = tr
	elif cls == "CCScale9Sprite":
		var sf = _p(props, "spriteFrame", null)
		if sf is Array and sf.size() >= 2:
			tex = GameData.resolve_ccb_tex(str(sf[0]), str(sf[1]))
		var np := NinePatchRect.new()
		np.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if tex:
			np.texture = tex
			var tw := float(tex.get_width())
			var th := float(tex.get_height())
			var il := float(_p(props, "insetLeft", 0.0))
			var ir := float(_p(props, "insetRight", 0.0))
			var it := float(_p(props, "insetTop", 0.0))
			var ib := float(_p(props, "insetBottom", 0.0))
			if il == 0.0 and ir == 0.0 and it == 0.0 and ib == 0.0:
				var def_m_x := tw / 3.0
				var def_m_y := th / 3.0
				il = def_m_x; ir = def_m_x; it = def_m_y; ib = def_m_y
			np.patch_margin_left = int(minf(il, tw * 0.44))
			np.patch_margin_right = int(minf(ir, tw * 0.44))
			np.patch_margin_top = int(minf(it, th * 0.44))
			np.patch_margin_bottom = int(minf(ib, th * 0.44))
			explicit_size = Vector2(tw, th)
			has_explicit_size = true
		var pref = _p(props, "preferedSize", null)
		if pref is Array and pref.size() >= 3:
			explicit_size = _resolve_size(pref, parent_size, explicit_size)
			has_explicit_size = true
		node = np
	elif cls == "CCLabelTTF" or cls == "CCLabelBMFont":
		var lbl := Label.new()
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var txt := str(_p(props, "string", ""))
		if txt == "Sample Text":
			txt = ""
		lbl.text = txt
		var bm := cls == "CCLabelBMFont"
		var fsz := 32 if bm else int(round(_pf(props, "fontSize", 16.0)))
		if bm: lbl.add_theme_font_override("font", load("res://assets/fonts/22.fnt"))
		lbl.add_theme_font_size_override("font_size", maxi(8, fsz))
		if str(_p(props, "fontName", "")).ends_with("-Bold"):
			lbl.add_theme_font_override("font", serif_font())
		var col = _p(props, "color", null)
		if col is Array and col.size() >= 3:
			lbl.add_theme_color_override("font_color", Color(float(col[0]) / 255.0, float(col[1]) / 255.0, float(col[2]) / 255.0, 1.0))
		else:
			lbl.add_theme_color_override("font_color", Color.WHITE)
		var ha := int(_p(props, "horizontalAlignment", 0))
		var va := int(_p(props, "verticalAlignment", 0))
		lbl.horizontal_alignment = ha as HorizontalAlignment
		lbl.vertical_alignment = va as VerticalAlignment
		var dim = _p(props, "dimensions", null)
		if dim is Array and dim.size() >= 3:
			var dsz := _resolve_size(dim, parent_size, Vector2.ZERO)
			if dsz.x > 0.5:
				explicit_size.x = dsz.x
				lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				has_explicit_size = true
			if dsz.y > 0.5:
				explicit_size.y = dsz.y
				has_explicit_size = true
		if not has_explicit_size:
			explicit_size = lbl.get_minimum_size()
			var lbl_ap_raw = _p(props, "anchorPoint", [0.5, 0.5])
			var lax: float = float(lbl_ap_raw[0]) if (lbl_ap_raw is Array and lbl_ap_raw.size() >= 2) else 0.5
			var lay: float = float(lbl_ap_raw[1]) if (lbl_ap_raw is Array and lbl_ap_raw.size() >= 2) else 0.5
			if lax >= 0.4 and lax <= 0.6:
				lbl.grow_horizontal = Control.GROW_DIRECTION_BOTH
				lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			elif lax > 0.6:
				lbl.grow_horizontal = Control.GROW_DIRECTION_BEGIN
				lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			if lay >= 0.4 and lay <= 0.6:
				lbl.grow_vertical = Control.GROW_DIRECTION_BOTH
				lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			elif lay < 0.4:
				lbl.grow_vertical = Control.GROW_DIRECTION_BEGIN
		lbl.set_meta("cocos_parent_h", parent_size.y)
		lbl.set_meta("cocos_fixed_dim", has_explicit_size)
		node = lbl
	elif cls == "CCLayerColor" or cls == "CCLayerGradient":
		var cr := ColorRect.new()
		cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var c = _p(props, "color", _p(props, "startColor", [0, 0, 0]))
		var op := _pf(props, "opacity", _pf(props, "startOpacity", 255.0))
		if c is Array and c.size() >= 3:
			cr.color = Color(float(c[0]) / 255.0, float(c[1]) / 255.0, float(c[2]) / 255.0, clampf(op / 255.0, 0.0, 1.0))
		node = cr
		var ec = _p(props, "endColor", null)
		if ec is Array and ec.size() >= 3:
			var vec: Array = _p(props, "vector", [0.0, -1.0])
			var gt := GradientTexture2D.new(); gt.gradient = Gradient.new(); gt.width = 64; gt.height = 64
			gt.gradient.colors = PackedColorArray([cr.color, Color(float(ec[0]) / 255.0, float(ec[1]) / 255.0, float(ec[2]) / 255.0, clampf(_pf(props, "endOpacity", 255.0) / 255.0, 0.0, 1.0))])
			var dir := Vector2(float(vec[0]), -float(vec[1])) * 0.5
			gt.fill_from = Vector2(0.5, 0.5) - dir; gt.fill_to = Vector2(0.5, 0.5) + dir
			var tr := TextureRect.new(); tr.texture = gt; tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; tr.stretch_mode = TextureRect.STRETCH_SCALE; tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cr.free(); node = tr
	elif cls == "CCBFile":
		var sub_path := str(_p(props, "ccbFile", ""))
		if not sub_path.is_empty():
			var sub_res := instantiate(sub_path, parent_size)
			var sub_root: Control = sub_res["root"]
			sub_root.set_meta("outlets", sub_res["outlets"])
			if not var_name.is_empty():
				sub_outlets[var_name] = sub_res["outlets"]
				for k in sub_res["sub_outlets"]: sub_outlets["%s/%s" % [var_name, k]] = sub_res["sub_outlets"][k]
			node = sub_root
			# The loaded root keeps its own size and anchor: its children were laid out inside it.
			if sub_root.size.x > 0.5 and sub_root.size.y > 0.5:
				explicit_size = sub_root.size
				has_explicit_size = true
		else:
			node = Control.new()
			node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	else:
		node = Control.new()
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Override size if contentSize is explicitly present (for layers/nodes/containers)
	var cs = _p(props, "contentSize", null)
	if cs is Array and cs.size() >= 3 and cls != "CCScale9Sprite" and cls != "CCSprite":
		explicit_size = _resolve_size(cs, parent_size, explicit_size)
		has_explicit_size = true
	elif cs is Array and cs.size() >= 3 and cls == "CCSprite" and not has_explicit_size:
		explicit_size = _resolve_size(cs, parent_size, explicit_size)
		has_explicit_size = true

	var node_sz := explicit_size
	if cls == "CCLabelTTF" and (node_sz.x < 1.0 or node_sz.y < 1.0):
		var ms := node.get_minimum_size()
		if node_sz.x < 1.0: node_sz.x = ms.x
		if node_sz.y < 1.0: node_sz.y = ms.y
	node.size = node_sz
	node.custom_minimum_size = node_sz if (cls == "CCScale9Sprite" or cls == "CCSprite") else Vector2.ZERO

	# Anchor & Position conversion (Cocos Y-up -> Godot Y-down)
	# CocosBuilder v5 omits anchorPoint when it matches class default:
	# CCLayer/CCLayerColor/CCLayerGradient/CCScrollView/CCScale9Sprite default to (0,0), CCSprite/CCLabelTTF to (0.5,0.5)
	var is_layer_default := cls in ["CCLayer", "CCLayerColor", "CCLayerGradient", "CCScrollView"]
	var is_origin_anchor := is_layer_default or cls == "CCScale9Sprite"
	var ignore_anchor := bool(_p(props, "ignoreAnchorPointForPosition", is_layer_default))
	var ap_raw = _p(props, "anchorPoint", [0.0, 0.0] if is_origin_anchor else [0.5, 0.5])
	var ax := float(ap_raw[0]) if (ap_raw is Array and ap_raw.size() >= 2) else 0.5
	var ay := float(ap_raw[1]) if (ap_raw is Array and ap_raw.size() >= 2) else 0.5
	if cls == "CCBFile" and not props.has("anchorPoint") and node.has_meta("cocos_anchor"):
		var sa: Vector2 = node.get_meta("cocos_anchor")
		ax = sa.x; ay = sa.y
	if ignore_anchor:
		ax = 0.0
		ay = 0.0

	var pos_raw = _p(props, "position", [0, 0, 0])
	var cpos := _resolve_pos(pos_raw, parent_size) if (pos_raw is Array and pos_raw.size() >= 3) else Vector2.ZERO

	# Godot top-left = (cx - ax*w, (parent_h - cy) - (1-ay)*h)
	node.position = Vector2(cpos.x - ax * node_sz.x, (parent_size.y - cpos.y) - (1.0 - ay) * node_sz.y)
	node.pivot_offset = Vector2(ax * node_sz.x, (1.0 - ay) * node_sz.y)

	# Scale, Rotation, Visibility, Opacity, Color tint
	var sc = _p(props, "scale", null)
	if sc is Array and sc.size() >= 2:
		node.scale = Vector2(float(sc[0]), float(sc[1]))
	if props.has("rotation"):
		node.rotation_degrees = _pf(props, "rotation", 0.0)
	if props.has("visible"):
		node.visible = bool(_p(props, "visible", true))
	if cls != "CCLabelTTF" and cls != "CCLabelBMFont" and cls != "CCLayerColor" and cls != "CCLayerGradient":
		var mod := Color.WHITE
		if props.has("color"):
			var c = _p(props, "color", [255, 255, 255])
			if c is Array and c.size() >= 3:
				mod = Color(float(c[0]) / 255.0, float(c[1]) / 255.0, float(c[2]) / 255.0, 1.0)
		if props.has("opacity"):
			mod.a = clampf(_pf(props, "opacity", 255.0) / 255.0, 0.0, 1.0)
		node.self_modulate = Color(mod, 1.0) # cocos colour does not reach the children
		node.modulate.a = mod.a
	elif cls == "CCLabelTTF" and props.has("opacity"):
		node.modulate.a = clampf(_pf(props, "opacity", 255.0) / 255.0, 0.0, 1.0)

	if props.has("tag"):
		node.set_meta("tag", int(_p(props, "tag", -1)))
	node.set_meta("cocos_anchor", Vector2(ax, ay))
	node.set_meta("cocos_pos", cpos)
	if not var_name.is_empty():
		node.name = var_name
		outlets[var_name] = node

	if nd.has("anim"):
		tracks.append({"node": node, "seqs": nd["anim"], "parent": parent_size,
			"pos_t": int(pos_raw[2]) if (pos_raw is Array and pos_raw.size() >= 3) else 0})

	# Build children relative to this node's size (if node has 0x0 size, children use node origin (0,0)!)
	var child_parent_sz := node_sz if (node_sz.x > 0.5 and node_sz.y > 0.5) else Vector2.ZERO
	var ch_arr: Array = nd.get("ch", [])
	for child_nd in ch_arr:
		var ch_ctrl := _build_node(child_nd, child_parent_sz, outlets, sub_outlets, tracks)
		node.add_child(ch_ctrl)

	return node

## Move/resize-free placement with Cocos coordinates (origin bottom-left of `parent`, Y up).
static func place(parent: Control, child: Control, x: float, y: float, ax: float = 0.5, ay: float = 0.5) -> Control:
	if child.get_parent() == null:
		parent.add_child(child)
	var ph := parent.size.y if parent.size.x > 0.5 and parent.size.y > 0.5 else 0.0
	child.position = Vector2(x - ax * child.size.x, (ph - y) - (1.0 - ay) * child.size.y)
	child.pivot_offset = Vector2(ax * child.size.x, (1.0 - ay) * child.size.y)
	child.set_meta("cocos_pos", Vector2(x, y)); child.set_meta("cocos_anchor", Vector2(ax, ay))
	return child

## Placement in Godot coordinates (Y down) under any CanvasItem; `anchor` is relative to the child's own size.
static func place_free(parent: Node, child: Control, at: Vector2, anchor: Vector2 = Vector2(0.5, 0.5)) -> Control:
	parent.add_child(child)
	child.pivot_offset = child.size * anchor
	child.position = at - child.size * anchor
	return child

static func sprite(tex: Texture2D, scale: float = 1.0) -> TextureRect:
	var tr := TextureRect.new()
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.texture = tex
	if tex: tr.size = tex.get_size()
	tr.scale = Vector2(scale, scale)
	return tr

## Scale9 picture with cocos' default insets (one third on every side).
static func nine(tex: Texture2D, size: Vector2) -> NinePatchRect:
	var np := NinePatchRect.new(); np.texture = tex; np.mouse_filter = Control.MOUSE_FILTER_IGNORE; np.size = size
	if tex:
		np.patch_margin_left = int(minf(tex.get_width() / 3.0, size.x / 2.0 - 1.0)); np.patch_margin_right = np.patch_margin_left
		np.patch_margin_top = int(minf(tex.get_height() / 3.0, size.y / 2.0 - 1.0)); np.patch_margin_bottom = np.patch_margin_top
	np.size = size
	return np

static func label(txt: String, fs: int, col: Color = Color.WHITE, serif: bool = false, wrap_w: float = 0.0, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.text = txt
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	if serif: l.add_theme_font_override("font", serif_font())
	l.horizontal_alignment = align as HorizontalAlignment
	if wrap_w > 0.0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = wrap_w
		l.size.x = wrap_w
	l.size = Vector2(maxf(wrap_w, l.get_minimum_size().x), l.get_minimum_size().y)
	return l

static func get_global_center(node: Control) -> Vector2:
	return node.global_position + node.size * 0.5

static func set_text(node: Node, txt: String) -> void:
	if node is Label:
		var lbl: Label = node
		lbl.text = txt
		if not bool(lbl.get_meta("cocos_fixed_dim", true)) and lbl.has_meta("cocos_pos"):
			var sz: Vector2 = lbl.get_minimum_size()
			lbl.size = sz
			var cpos: Vector2 = lbl.get_meta("cocos_pos")
			var ap: Vector2 = lbl.get_meta("cocos_anchor", Vector2(0.5, 0.5))
			var ph: float = float(lbl.get_meta("cocos_parent_h", 0.0))
			lbl.position = Vector2(cpos.x - ap.x * sz.x, (ph - cpos.y) - (1.0 - ap.y) * sz.y)

static func set_sprite(node: Node, tex: Texture2D) -> void:
	if node is TextureRect:
		node.texture = tex
	elif node is NinePatchRect:
		node.texture = tex

static func bind_click(node: Control, cb: Callable) -> Button:
	var btn := Button.new()
	btn.flat = true
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.position = Vector2.ZERO
	btn.size = node.size if (node.size.x > 4 and node.size.y > 4) else Vector2(60, 60)
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_filter = Control.MOUSE_FILTER_STOP
	node.mouse_filter = Control.MOUSE_FILTER_PASS
	btn.mouse_entered.connect(func(): node.modulate = Color(1.12, 1.09, 1.04, node.modulate.a))
	btn.mouse_exited.connect(func(): node.modulate = Color(1.0, 1.0, 1.0, node.modulate.a))
	btn.pressed.connect(func():
		if DragScroll.dragged:
			return
		GameData.play_sfx("click")
		cb.call()
	)
	node.add_child(btn)
	return btn
