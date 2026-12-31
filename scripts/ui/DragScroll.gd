class_name DragScroll
extends Node
## Lets the mouse drag every list and map like a finger does (cc.ScrollView),
## plus touchpad two-finger pan gestures and horizontal wheel scrolling.
static var dragged := false      # true from the moment a press turned into a drag until the next press
var _sc: ScrollContainer
var _from := Vector2.ZERO
var _at := Vector2.ZERO
var _touch_active := false
var _touch_idx := -1

func _is_actually_scrollable(sc: ScrollContainer) -> bool:
	var h_ok: bool = sc.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED and sc.get_h_scroll_bar().max_value > sc.get_h_scroll_bar().page + 1.0
	var v_ok: bool = sc.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED and sc.get_v_scroll_bar().max_value > sc.get_v_scroll_bar().page + 1.0
	return h_ok or v_ok

func _find_sc_in(node: Node, pos: Vector2, require_overflow: bool) -> ScrollContainer:
	if node is CanvasItem and not (node as CanvasItem).visible:
		return null
	var count: int = node.get_child_count()
	for i in range(count - 1, -1, -1):
		var found: ScrollContainer = _find_sc_in(node.get_child(i), pos, require_overflow)
		if found != null:
			return found
	if node is ScrollContainer:
		var sc: ScrollContainer = node as ScrollContainer
		var can_h: bool = sc.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED
		var can_v: bool = sc.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED
		if (can_h or can_v) and sc.is_visible_in_tree():
			var local_pt: Vector2 = sc.get_global_transform_with_canvas().affine_inverse() * pos
			if Rect2(Vector2.ZERO, sc.size).has_point(local_pt):
				if not require_overflow or _is_actually_scrollable(sc):
					return sc
	return null

func _find_sc(pos: Vector2) -> ScrollContainer:
	var n: Node = get_viewport().gui_get_hovered_control()
	var fallback: ScrollContainer = null
	while n:
		if n is ScrollContainer:
			var hsc: ScrollContainer = n as ScrollContainer
			if hsc.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED or hsc.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
				if _is_actually_scrollable(hsc):
					return hsc
				if fallback == null:
					fallback = hsc
		n = n.get_parent()
	var found: ScrollContainer = _find_sc_in(get_tree().root, pos, true)
	if found != null:
		return found
	if fallback != null:
		return fallback
	return _find_sc_in(get_tree().root, pos, false)

func _scroll_by_delta(sc: ScrollContainer, pos: Vector2) -> void:
	var sc_scale: Vector2 = sc.get_global_transform_with_canvas().get_scale()
	var d := Vector2((pos.x - _from.x) / maxf(0.01, absf(sc_scale.x)), (pos.y - _from.y) / maxf(0.01, absf(sc_scale.y)))
	if not dragged:
		if d.length() < 10.0:
			return
		dragged = true
		sc.propagate_notification(Control.NOTIFICATION_SCROLL_BEGIN)
	if sc.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
		sc.scroll_horizontal = maxi(0, int(_at.x - d.x))
	if sc.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
		sc.scroll_vertical = maxi(0, int(_at.y - d.y))

func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed:
			if _touch_idx == -1 or e.index == _touch_idx:
				dragged = false; _touch_active = true; _touch_idx = e.index
				_from = e.position; _sc = _find_sc(e.position)
				if _sc: _at = Vector2(_sc.scroll_horizontal, _sc.scroll_vertical)
		else:
			if e.index == _touch_idx:
				_touch_active = false; _touch_idx = -1; _sc = null
		return
	if e is InputEventScreenDrag:
		if e.index != _touch_idx:
			return
		if not is_instance_valid(_sc):
			_sc = _find_sc(_from)
			if _sc: _at = Vector2(_sc.scroll_horizontal, _sc.scroll_vertical)
		if is_instance_valid(_sc):
			_scroll_by_delta(_sc, e.position)
			if dragged:
				get_viewport().set_input_as_handled()
		return
	if e is InputEventPanGesture:
		var psc: ScrollContainer = _find_sc(e.position)
		if psc != null:
			var h_on: bool = psc.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED
			var v_on: bool = psc.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED
			if h_on:
				var dx: float = e.delta.x * 26.0
				if not v_on and absf(e.delta.y) > absf(e.delta.x):
					dx = e.delta.y * 26.0
				psc.scroll_horizontal = maxi(0, psc.scroll_horizontal + int(dx))
			if v_on:
				psc.scroll_vertical = maxi(0, psc.scroll_vertical + int(e.delta.y * 26.0))
			return
	if e is InputEventMouseButton:
		if e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]:
			var wsc: ScrollContainer = _find_sc(e.position)
			if wsc != null and wsc.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED and wsc.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
				var step: int = 72 if (e.button_index == MOUSE_BUTTON_WHEEL_DOWN or e.button_index == MOUSE_BUTTON_WHEEL_RIGHT) else -72
				wsc.scroll_horizontal = maxi(0, wsc.scroll_horizontal + step)
				get_viewport().set_input_as_handled()
				return
		if _touch_active:
			return
		if e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				dragged = false; _sc = null; _from = e.position
				_sc = _find_sc(e.position)
				if _sc: _at = Vector2(_sc.scroll_horizontal, _sc.scroll_vertical)
			else:
				_sc = null
	elif e is InputEventMouseMotion and not _touch_active and is_instance_valid(_sc):
		_scroll_by_delta(_sc, e.position)
