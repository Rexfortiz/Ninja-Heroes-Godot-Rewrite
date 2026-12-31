extends Control
class_name BanditSlotMachine
## Authentic 1:1 BanditScene + BanditList + BanditBox + BanditData vertical slot reels
## for Summon School (`TongLingXueYuanScene.json` / `tonglingxueyuanbg02.png`).

signal reel_locked(reel_idx: int)
signal all_reels_locked(show_flags: Array)
signal spin_finished(show_flags: Array)

const TLS_ICONS: Array[String] = [
	"tls_icon001",
	"tls_icon002",
	"tls_icon003",
	"tls_icon004",
	"tls_icon005",
	"tls_icon006",
]
const BANDIT_DATA: Array = [
	[1, 1, 1],
	[1, 1, 0],
	[1, 0, 1],
	[0, 1, 1],
	[0, 1, 0],
	[0, 0, 1],
]
const WIN_RECTS: Array[Rect2] = [
	Rect2(131.0, 35.0, 132.0, 184.0),
	Rect2(279.0, 35.0, 132.0, 184.0),
	Rect2(427.0, 35.0, 132.0, 184.0),
]
const CELL_H: float = 127.0
const CELL_SZ: float = 120.0
const MAX_OFFSET_Y: float = 150.0
const FREE_SPIN_SEC: float = 0.95
const HOLD_AFTER_LOCK_SEC: float = 0.90

var _reels: Array = []          # Array of Dictionary
var _spinning: bool = false
var _decelerating: bool = false
var _holding: bool = false
var _phase_timer: float = 0.0
var _show_flags: Array = [false, false, false]
var _icon_tex: Dictionary = {}  # icon_name -> Texture2D

func setup() -> void:
	show_behind_parent = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	position = Vector2.ZERO
	size = Vector2(735.0, 254.0)

	for icon_name in TLS_ICONS:
		_icon_tex[icon_name] = GameData.load_tex("res://assets/ui_loose/itls/%s.png" % icon_name)

	for c in get_children():
		c.queue_free()
	_reels.clear()

	for ri in range(3):
		var wr: Rect2 = WIN_RECTS[ri]
		var win := Control.new()
		win.name = "ReelWindow_%d" % ri
		win.position = wr.position
		win.size = wr.size
		win.clip_contents = true
		win.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(win)

		var drum_bg := ColorRect.new()
		drum_bg.position = Vector2.ZERO
		drum_bg.size = wr.size
		drum_bg.color = Color(0.96, 0.99, 1.0, 1.0)
		drum_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		win.add_child(drum_bg)

		var cells: Array = []
		var cy: float = wr.size.y * 0.5
		var cx: float = (wr.size.x - CELL_SZ) * 0.5
		for ci in range(3):
			var idx: int = (ri * 2 + ci) % TLS_ICONS.size()
			var icon_nm: String = TLS_ICONS[idx]
			var off_y: float = float(ci - 1) * CELL_H
			var tr := TextureRect.new()
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.size = Vector2(CELL_SZ, CELL_SZ)
			tr.position = Vector2(cx, cy + off_y - CELL_SZ * 0.5)
			tr.texture = _icon_tex.get(icon_nm)
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			win.add_child(tr)
			cells.append({
				"node": tr,
				"offset_y": off_y,
				"idx": idx,
				"icon": icon_nm,
			})

		_reels.append({
			"win": win,
			"cy": cy,
			"cx": cx,
			"cells": cells,
			"fx": 0.0,
			"sp": 0.0,
			"mult": 1.0 if ri == 0 else (0.5 / float(ri)),
			"target_tls": TLS_ICONS[0],
			"show": false,
			"stopped": false,
		})

func is_spinning() -> bool:
	return _spinning or _holding

func start_spin(target_img_tls: String, skill_quality: int) -> void:
	var valid_target: String = target_img_tls if _icon_tex.has(target_img_tls) else TLS_ICONS[0]
	var pat_idx: int = clampi(6 - skill_quality, 0, BANDIT_DATA.size() - 1)
	var pattern: Array = BANDIT_DATA[pat_idx]

	var decoys: Array[String] = []
	for nm in TLS_ICONS:
		if nm != valid_target:
			decoys.append(nm)

	_show_flags = [false, false, false]
	for ri in range(3):
		var reel: Dictionary = _reels[ri]
		var mult: float = float(reel["mult"])
		var is_match: bool = int(pattern[ri]) == 1
		var target_nm: String = valid_target
		if not is_match:
			if not decoys.is_empty():
				var pick_i: int = randi() % decoys.size()
				target_nm = decoys[pick_i]
				decoys.remove_at(pick_i)
			else:
				target_nm = TLS_ICONS[(ri + 1) % TLS_ICONS.size()]
		reel["fx"] = -0.5 * mult
		reel["sp"] = 0.1
		reel["target_tls"] = target_nm
		reel["show"] = is_match
		reel["stopped"] = false
		_show_flags[ri] = is_match

	_spinning = true
	_decelerating = false
	_holding = false
	_phase_timer = 0.0

func _set_cell_icon(cell: Dictionary, icon_nm: String, idx: int) -> void:
	cell["idx"] = idx
	cell["icon"] = icon_nm
	var tr: TextureRect = cell["node"]
	tr.texture = _icon_tex.get(icon_nm)

func _place_cell(reel: Dictionary, cell: Dictionary) -> void:
	var tr: TextureRect = cell["node"]
	var cy: float = float(reel["cy"])
	var cx: float = float(reel["cx"])
	tr.position = Vector2(cx, cy + float(cell["offset_y"]) - CELL_SZ * 0.5)

func _snap_reel_to_target(reel: Dictionary, hit_ci: int) -> void:
	var cells: Array = reel["cells"]
	var hit_cell: Dictionary = cells[hit_ci]
	var prev_cell: Dictionary = cells[(hit_ci + 2) % 3]
	var next_cell: Dictionary = cells[(hit_ci + 1) % 3]
	hit_cell["offset_y"] = 0.0
	prev_cell["offset_y"] = -CELL_H
	next_cell["offset_y"] = CELL_H
	_place_cell(reel, hit_cell)
	_place_cell(reel, prev_cell)
	_place_cell(reel, next_cell)
	reel["sp"] = 0.0
	reel["stopped"] = true

func force_lock_for_audit() -> void:
	if not _spinning:
		return
	for ri in range(3):
		var reel: Dictionary = _reels[ri]
		if bool(reel["stopped"]):
			continue
		var cells: Array = reel["cells"]
		var t_nm: String = str(reel["target_tls"])
		var t_idx: int = maxi(0, TLS_ICONS.find(t_nm))
		_set_cell_icon(cells[1], t_nm, t_idx)
		_snap_reel_to_target(reel, 1)
	_spinning = false
	_holding = true
	_phase_timer = 0.0
	emit_signal("all_reels_locked", _show_flags.duplicate())

func _process(delta: float) -> void:
	if _holding:
		_phase_timer += delta
		if _phase_timer >= HOLD_AFTER_LOCK_SEC:
			_holding = false
			emit_signal("spin_finished", _show_flags.duplicate())
		return

	if not _spinning:
		return

	var dt_ticks: float = minf(delta * 60.0, 2.5)
	_phase_timer += delta
	if not _decelerating and _phase_timer >= FREE_SPIN_SEC:
		_decelerating = true
		for ri in range(3):
			var r_d: Dictionary = _reels[ri]
			r_d["fx"] = 0.5 * float(r_d["mult"])

	var stopped_count: int = 0
	for ri in range(3):
		var reel: Dictionary = _reels[ri]
		if bool(reel["stopped"]):
			stopped_count += 1
			continue

		var fx: float = float(reel["fx"])
		var sp: float = float(reel["sp"])
		if sp != 0.0:
			sp += fx * dt_ticks
		if fx < 0.0 and sp < -30.0:
			sp = -30.0
		elif fx > 0.0 and sp > -5.0:
			sp = -10.0
		reel["sp"] = sp

		var step: float = sp * dt_ticks
		var cells: Array = reel["cells"]
		var locked_now: bool = false
		var target_tls: String = str(reel["target_tls"])

		for ci in range(3):
			var cell: Dictionary = cells[ci]
			var off_y: float = float(cell["offset_y"])

			if _decelerating and fx > 0.0 and sp > -10.5 and str(cell["icon"]) == target_tls:
				if absf(off_y) <= absf(step) + 1.0:
					_snap_reel_to_target(reel, ci)
					GameData.play_sfx("gamblehit")
					emit_signal("reel_locked", ri)
					locked_now = true
					stopped_count += 1
					break

			off_y += step
			if off_y < -MAX_OFFSET_Y:
				var highest_y: float = -9999.0
				for oj in range(3):
					if oj != ci:
						highest_y = maxf(highest_y, float(cells[oj]["offset_y"]))
				off_y = highest_y + CELL_H
				var new_idx: int = (int(cell["idx"]) + 3) % TLS_ICONS.size()
				_set_cell_icon(cell, TLS_ICONS[new_idx], new_idx)

			cell["offset_y"] = off_y
			_place_cell(reel, cell)

		if locked_now:
			continue

	if stopped_count >= 3:
		_spinning = false
		_holding = true
		_phase_timer = 0.0
		emit_signal("all_reels_locked", _show_flags.duplicate())
