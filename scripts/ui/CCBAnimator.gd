extends Node
class_name CCBAnimator
## Plays the keyframe timelines stored in a CocosBuilder file (visible, rotation, opacity,
## color, position, scale, displayFrame), including easing and chained/looping sequences.

signal sequence_finished(seq_name: String)

var _seqs: Dictionary = {}
var _tracks: Array = []
var _cur: Dictionary = {}
var _t := 0.0

func setup(seqs: Array, auto_id: int, tracks: Array) -> void:
	for s in seqs:
		_seqs[int(s["id"])] = s
	_tracks = tracks
	if _seqs.has(auto_id):
		_start(_seqs[auto_id])
	else:
		set_process(false)

func run(seq_name: String) -> void:
	for s in _seqs.values():
		if str(s["name"]) == seq_name:
			_start(s)
			return

func _start(s: Dictionary) -> void:
	_cur = s
	_t = 0.0
	set_process(true)
	_apply()

func _process(delta: float) -> void:
	_t += delta
	var dur := float(_cur.get("dur", 0.0))
	if _t < dur:
		_apply()
		return
	_t = dur
	_apply()
	var done := _cur
	sequence_finished.emit(str(done["name"]))
	if not is_same(_cur, done) or _t != dur: return # a listener started another sequence
	var nxt := int(done.get("chain", -1))
	if _seqs.has(nxt):
		_start(_seqs[nxt])
	else:
		set_process(false)

func _apply() -> void:
	var sid := str(int(_cur["id"]))
	for tr in _tracks:
		var props: Dictionary = tr["seqs"].get(sid, {})
		for pname in props:
			_set_prop(tr, str(pname), props[pname]["k"])

func _set_prop(tr: Dictionary, pname: String, keys: Array) -> void:
	if keys.is_empty() or not is_instance_valid(tr["node"]):
		return
	var i := 0
	while i + 1 < keys.size() and float(keys[i + 1]["t"]) <= _t:
		i += 1
	var a: Dictionary = keys[i]
	var v = a["v"]
	if i + 1 < keys.size() and _t > float(a["t"]) and pname not in ["visible", "displayFrame"]:
		var b: Dictionary = keys[i + 1]
		var f := _ease((_t - float(a["t"])) / maxf(0.0001, float(b["t"]) - float(a["t"])), int(a["e"]), float(a.get("o", 2.0)))
		if v is Array:
			var m: Array = []
			for k in range(v.size()):
				m.append(lerpf(float(v[k]), float(b["v"][k]), f))
			v = m
		else:
			v = lerpf(float(v), float(b["v"]), f)
	var n: Control = tr["node"]
	match pname:
		"visible":
			n.visible = bool(v)
		"rotation":
			n.rotation_degrees = float(v)
		"opacity":
			n.modulate.a = clampf(float(v) / 255.0, 0.0, 1.0)
		"color":
			n.modulate = Color(float(v[0]) / 255.0, float(v[1]) / 255.0, float(v[2]) / 255.0, n.modulate.a)
		"scale":
			n.scale = Vector2(float(v[0]), float(v[1]))
		"position":
			var ps: Vector2 = tr["parent"]
			var c := CCBLoader._resolve_pos([v[0], v[1], tr["pos_t"]], ps)
			var ap: Vector2 = n.get_meta("cocos_anchor", Vector2(0.5, 0.5))
			n.position = Vector2(c.x - ap.x * n.size.x, (ps.y - c.y) - (1.0 - ap.y) * n.size.y)
		"displayFrame":
			CCBLoader.set_sprite(n, GameData.resolve_ccb_tex(str(v[0]), str(v[1])))

func _ease(x: float, kind: int, opt: float) -> float:
	x = clampf(x, 0.0, 1.0)
	match kind:
		0: return 0.0
		2: return pow(x, opt)
		3: return pow(x, 1.0 / opt)
		4: return 0.5 * pow(x * 2.0, opt) if x < 0.5 else 1.0 - 0.5 * pow(2.0 - x * 2.0, opt)
		5, 6, 7: return Tween.interpolate_value(0.0, 1.0, x, 1.0, Tween.TRANS_ELASTIC, ([Tween.EASE_IN, Tween.EASE_OUT, Tween.EASE_IN_OUT] as Array)[kind - 5])
		8, 9, 10: return Tween.interpolate_value(0.0, 1.0, x, 1.0, Tween.TRANS_BOUNCE, ([Tween.EASE_IN, Tween.EASE_OUT, Tween.EASE_IN_OUT] as Array)[kind - 8])
		11, 12, 13: return Tween.interpolate_value(0.0, 1.0, x, 1.0, Tween.TRANS_BACK, ([Tween.EASE_IN, Tween.EASE_OUT, Tween.EASE_IN_OUT] as Array)[kind - 11])
	return x
