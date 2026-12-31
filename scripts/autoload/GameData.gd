extends Node
## GameData autoload — loads all v2.6.4 JSON tables & caches textures from res://assets/

const VIEW_W := 1280.0
const VIEW_H := 640.0

var roles: Dictionary = {}          # int id -> Dictionary
var skills: Dictionary = {}         # int id -> Dictionary
var items: Dictionary = {}          # int id -> Dictionary (Item + Material + Accessory)
var materials: Dictionary = {}      # int id -> Dictionary
var accessories: Dictionary = {}    # int id -> Dictionary
var adventures: Array = []          # raw Adventure.json rows
var adventure_maps: Dictionary = {} # AdventureMapObject_v264.json chapter1..14 matrices
var beasts: Array = []              # Beast.json rows (sorted by num)
var costumes: Dictionary = {}       # int id -> Dictionary
var quality_refs: Dictionary = {}   # int id -> Dictionary
var shop_items: Array = []          # Store stock: Shop.json (type 1, pages 1-5) + the bulk packs of the web server
var buildings: Array = []
var role_groups: Array = []
var trainings: Dictionary = {}
var exam_floors: Array = []
var exam_new_floors: Array = []
var battleground_tiers: Array = []
var recruits: Array = []
var formulas: Array = []
var levels: Array = []
var consts: Dictionary = {}
var skins: Dictionary = {}
var weapon_skins: Dictionary = {}
var _xml_to_weapon: Dictionary = {}
var _weapon_tex: Texture2D = null
var effects: Dictionary = {}
var main_action: Dictionary = {}
var atlases: Dictionary = {}
var _tex_cache: Dictionary = {}
var _raw_sfx_cache: Dictionary = {}
var _audio_bgm: AudioStreamPlayer
var _audio_sfx: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_pool_idx: int = 0
var _current_bgm_name: String = ""
var _sound_lower_map: Dictionary = {}

const RANK_LABELS := {
	1: "D", 2: "C", 3: "B", 4: "A", 5: "S", 6: "SS", 7: "SSS", 8: "UR"
}
const RANK_COLORS := { # qualityCol of the web client
	1: Color8(104, 97, 104), 2: Color8(46, 165, 3), 3: Color8(58, 115, 219), 4: Color8(136, 58, 217),
	5: Color8(205, 23, 23), 6: Color8(245, 171, 19), 7: Color8(233, 111, 230), 8: Color8(47, 220, 225),
}

func _ready() -> void:
	_load_all_tables()
	_build_shop_catalog()
	_setup_audio()
	print("[GameData] Loaded roles=%d skills=%d items=%d beasts=%d costumes=%d skins=%d shop=%d" % [
		roles.size(), skills.size(), items.size(), beasts.size(), costumes.size(), skins.size(), shop_items.size()
	])

func _read_json_dict(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if data is Dictionary:
		return data
	return {}

func _setup_audio() -> void:
	_audio_bgm = AudioStreamPlayer.new()
	_audio_bgm.finished.connect(_on_bgm_finished)
	add_child(_audio_bgm)
	_audio_sfx = AudioStreamPlayer.new()
	add_child(_audio_sfx)
	_sfx_pool.clear()
	for i in range(8):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_sfx_pool.append(p)
	_build_sound_lower_map()
	var cfg := ConfigFile.new()
	if cfg.load("user://login.cfg") == OK:
		var muted: bool = bool(cfg.get_value("audio", "mute", false))
		var bus_idx: int = AudioServer.get_bus_index("Master")
		if bus_idx >= 0:
			AudioServer.set_bus_mute(bus_idx, muted)

func _build_sound_lower_map() -> void:
	_sound_lower_map.clear()
	var da := DirAccess.open("res://assets/battle_raw/sound")
	if da == null:
		return
	da.list_dir_begin()
	var fn: String = da.get_next()
	while not fn.is_empty():
		if not da.current_is_dir():
			var base: String = fn
			if base.ends_with(".import"):
				base = base.substr(0, base.length() - 7)
			if base.to_lower().ends_with(".mp3"):
				var stem: String = base.get_basename()
				_sound_lower_map[stem.to_lower()] = stem
		fn = da.get_next()
	da.list_dir_end()

func _on_bgm_finished() -> void:
	if not _current_bgm_name.is_empty() and _audio_bgm != null and _audio_bgm.stream != null:
		_audio_bgm.play()

func is_muted() -> bool:
	var bus_idx: int = AudioServer.get_bus_index("Master")
	return AudioServer.is_bus_mute(bus_idx) if bus_idx >= 0 else false

func set_muted(muted: bool) -> void:
	var bus_idx: int = AudioServer.get_bus_index("Master")
	if bus_idx >= 0:
		AudioServer.set_bus_mute(bus_idx, muted)
	var cfg := ConfigFile.new()
	cfg.load("user://login.cfg")
	cfg.set_value("audio", "mute", muted)
	cfg.save("user://login.cfg")

func _next_sfx_player() -> AudioStreamPlayer:
	if _sfx_pool.is_empty():
		return _audio_sfx
	for i in range(_sfx_pool.size()):
		var idx: int = (_sfx_pool_idx + i) % _sfx_pool.size()
		var p: AudioStreamPlayer = _sfx_pool[idx]
		if not p.playing:
			_sfx_pool_idx = idx + 1
			return p
	var fallback: AudioStreamPlayer = _sfx_pool[_sfx_pool_idx % _sfx_pool.size()]
	_sfx_pool_idx += 1
	return fallback

func play_combat_sfx(raw_name: String) -> void:
	var nm: String = raw_name.strip_edges()
	if nm.begins_with("soundWav_"):
		nm = nm.substr(9)
	elif nm.begins_with("soundMp3_"):
		nm = nm.substr(9)
	if nm.ends_with(".mp3") or nm.ends_with(".wav"):
		nm = nm.get_basename()
	if nm.is_empty():
		return
	var stream: AudioStream = null
	if _raw_sfx_cache.has(nm):
		stream = _raw_sfx_cache[nm]
	else:
		stream = _load_audio_res(nm, false)
		_raw_sfx_cache[nm] = stream
	if stream != null:
		var player: AudioStreamPlayer = _next_sfx_player()
		player.stream = stream
		player.volume_db = -7.0
		player.play()

func _load_audio_res(name: String, for_loop: bool = false) -> AudioStream:
	var candidates: Array[String] = []
	var low: String = name.to_lower()
	if _sound_lower_map.has(low):
		candidates.append(str(_sound_lower_map[low]))
	if not candidates.has(name):
		candidates.append(name)
	var st: AudioStream = null
	for cand in candidates:
		for p in ["res://assets/battle_raw/sound/%s.mp3" % cand, "res://assets/audio/%s.mp3" % cand]:
			if ResourceLoader.exists(p):
				st = load(p)
				if st != null:
					break
			elif FileAccess.file_exists(p):
				var bytes: PackedByteArray = FileAccess.get_file_as_bytes(p)
				if bytes.size() > 64:
					var mp3 := AudioStreamMP3.new()
					mp3.data = bytes
					st = mp3
					break
		if st != null:
			break
	if st != null and for_loop and st is AudioStreamMP3:
		var dup: AudioStreamMP3 = (st as AudioStreamMP3).duplicate() as AudioStreamMP3
		dup.loop = true
		return dup
	return st

func play_bgm(name: String) -> void:
	if name.is_empty():
		stop_bgm()
		return
	if _current_bgm_name == name and _audio_bgm.playing:
		return
	var stream: AudioStream = _load_audio_res(name, true)
	if stream != null:
		if stream is AudioStreamMP3:
			(stream as AudioStreamMP3).loop = true
		_current_bgm_name = name
		_audio_bgm.stream = stream
		_audio_bgm.volume_db = -10.0
		_audio_bgm.play()

func stop_bgm() -> void:
	_current_bgm_name = ""
	if _audio_bgm != null:
		_audio_bgm.stop()

func play_page_bgm(page: String) -> void:
	match page:
		"gameLoad":
			stop_bgm()
		"story":
			play_bgm("start01")
		"game":
			play_bgm("gameSound")
		"RSYZ", "13":
			play_bgm("invadeadventure")
		"7", "9", "12", "14", "15", "16":
			play_bgm("specialmusic")
		"1", "17", "2", "5", "ninJaRoomSelect", "NinJaCraneSelect":
			play_bgm("casual")
		"3", "4":
			play_bgm("cute")
		_:
			play_bgm("homeSound0")

func play_sfx(name: String, loop_sfx: bool = false) -> void:
	var stream: AudioStream = _load_audio_res(name, loop_sfx)
	if stream == null:
		play_combat_sfx(name)
		return
	var player: AudioStreamPlayer = _next_sfx_player()
	player.stream = stream
	player.volume_db = -6.0
	player.play()

func stop_sfx() -> void:
	_audio_sfx.stop()
	for pl in _sfx_pool: pl.stop()

func _read_json_array(path: String) -> Array:
	if not FileAccess.file_exists(path):
		return []
	var txt := FileAccess.get_file_as_string(path)
	var data = JSON.parse_string(txt)
	if data is Array:
		return data
	return []

func _load_all_tables() -> void:
	for row in _read_json_array("res://data/tables/Role.json"):
		roles[int(row.get("id", 0))] = row
	for row in _read_json_array("res://data/tables/Skill.json"):
		skills[int(row.get("id", 0))] = row
	for row in _read_json_array("res://data/tables/Item.json"):
		items[int(row.get("id", 0))] = row
	for row in _read_json_array("res://data/tables/Material.json"):
		var id := int(row.get("id", 0))
		materials[id] = row
		items[id] = row
	for row in _read_json_array("res://data/tables/Accessory.json"):
		var id := int(row.get("id", 0))
		accessories[id] = row
		items[id] = row
	adventures = _read_json_array("res://data/tables/Adventure.json")
	adventure_maps = _read_json_dict("res://data/tables/AdventureMapObject.json")
	beasts = _read_json_array("res://data/tables/Beast.json")
	beasts.sort_custom(func(a, b): return int(a.get("num", 0)) < int(b.get("num", 0)))
	for row in _read_json_array("res://data/tables/Costume.json"):
		costumes[int(row.get("id", 0))] = row
	for row in _read_json_array("res://data/tables/QualityRef.json"):
		quality_refs[int(row.get("id", 0))] = row
	buildings = _read_json_array("res://data/tables/Building.json")
	role_groups = _read_json_array("res://data/tables/RoleGroup.json")
	for row in _read_json_array("res://data/tables/Training.json"):
		trainings[int(row.get("quality", 1))] = row
	exam_floors = _read_json_array("res://data/tables/Exam.json")
	exam_new_floors = _read_json_array("res://data/tables/ExamNew.json")
	battleground_tiers = _read_json_array("res://data/tables/Battleground.json")
	recruits = _read_json_array("res://data/tables/Recruit.json")
	formulas = _read_json_array("res://data/tables/Formula.json")
	levels = _read_json_array("res://data/tables/Level.json")
	consts.clear()
	for row in _read_json_array("res://data/tables/Const.json"):
		var cn: String = str(row.get("name", ""))
		if not cn.is_empty():
			consts[cn] = str(row.get("value", ""))
	effects.clear()
	for row in _read_json_array("res://data/tables/Effect.json"):
		effects[int(row.get("id", 0))] = row
	skins = _read_json_dict("res://data/skins.json")
	weapon_skins = _read_json_dict("res://data/weapon_skins.json")
	_xml_to_weapon.clear()
	for r_val in roles.values():
		if r_val is Dictionary:
			var r_xml: String = str(r_val.get("xmlfile", ""))
			var r_wp: String = str(r_val.get("weapon", "")).strip_edges()
			if not r_xml.is_empty():
				_xml_to_weapon[r_xml] = r_wp if not r_wp.is_empty() else "wuqi"
	for c_val in costumes.values():
		if c_val is Dictionary:
			var c_xml: String = str(c_val.get("xmlfile", ""))
			if not c_xml.is_empty() and not _xml_to_weapon.has(c_xml):
				var base_rid: int = int(c_val.get("roleid", c_val.get("roleId", 0)))
				var base_role: Dictionary = roles.get(base_rid, {})
				var c_wp: String = str(base_role.get("weapon", "")).strip_edges()
				_xml_to_weapon[c_xml] = c_wp if not c_wp.is_empty() else "wuqi"
	main_action = _read_json_dict("res://data/main_action.json")
	atlases = _read_json_dict("res://data/atlases.json")

func _load_image_res(res_path: String) -> Image:
	if not FileAccess.file_exists(res_path):
		return null
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(res_path)
	if bytes.is_empty():
		return null
	var img := Image.new()
	var low := res_path.to_lower()
	var err := ERR_FILE_UNRECOGNIZED
	if low.ends_with(".jpg") or low.ends_with(".jpeg") or (bytes.size() >= 3 and bytes[0] == 0xFF and bytes[1] == 0xD8):
		err = img.load_jpg_from_buffer(bytes)
	elif low.ends_with(".webp"):
		err = img.load_webp_from_buffer(bytes)
	else:
		err = img.load_png_from_buffer(bytes)
		if err != OK:
			err = img.load_jpg_from_buffer(bytes)
	if err == OK and not img.is_empty():
		return img
	return null

func get_weapon_tex() -> Texture2D:
	if _weapon_tex != null:
		return _weapon_tex
	var p: String = "res://assets/battle_raw/weapon.png"
	if ResourceLoader.exists(p):
		_weapon_tex = load(p)
	else:
		var img := _load_image_res(p)
		if img != null:
			_weapon_tex = ImageTexture.create_from_image(img)
	return _weapon_tex

func get_role_weapon(xmlfile: String) -> String:
	var wp: String = str(_xml_to_weapon.get(xmlfile, "wuqi")).strip_edges()
	return wp if not wp.is_empty() else "wuqi"

func get_effect(eid: int) -> Dictionary:
	return effects.get(eid, {})

func _gold_price(unit: int, qty: int, explicit: int = -1) -> int:
	if explicit >= 0:
		return explicit
	var mult := 1.0
	if qty >= 100:
		mult = 0.55
	elif qty >= 50:
		mult = 0.65
	elif qty >= 20:
		mult = 0.75
	elif qty >= 10:
		mult = 0.80
	elif qty >= 5:
		mult = 0.875
	return maxi(1, int(round(unit * qty * mult)))

func _parse_price(raw) -> int:
	var s := str(raw)
	if s.begins_with("<gold|") and s.ends_with(">"):
		return int(s.substr(6, s.length() - 7))
	return 50

func _build_shop_catalog() -> void:
	shop_items.clear()
	var seen := {}
	for row in _read_json_array("res://data/tables/Shop.json"):
		if int(row.get("shopType", 1)) != 1:
			continue
		var pg := int(row.get("page", 1))
		var oid := int(row.get("onlyid", 0))
		var id := int(row.get("id", 0))
		var num := int(row.get("num", 1))
		var price := _parse_price(row.get("price", "<gold|50>"))
		if oid == 13:
			price = 360
		shop_items.append({"onlyid": oid, "id": id, "num": num, "gold": price, "price": "<gold|360>" if oid == 13 else str(row.get("price", "<gold|50>")), "page": pg, "order": float(row.get("order", oid))})
		seen[oid] = true

	var extras := [
		# Page 1: Refining Stone bulk tiers
		{"onlyid": 9003, "id": 6011, "num": 50,   "gold": 1600,  "page": 1, "order": 13.05},
		{"onlyid": 9001, "id": 6011, "num": 100,  "gold": 2800,  "page": 1, "order": 13.1},
		{"onlyid": 9002, "id": 6011, "num": 1000, "gold": 22000, "page": 1, "order": 13.2},
		# Page 2: God Refining Stone (UR Equipment Refine) x1..x1000
		{"onlyid": 9040, "id": 6026, "num": 1,    "gold": 120,   "page": 2, "order": 0.10},
		{"onlyid": 9041, "id": 6026, "num": 5,    "gold": 525,   "page": 2, "order": 0.11},
		{"onlyid": 9042, "id": 6026, "num": 10,   "gold": 960,   "page": 2, "order": 0.12},
		{"onlyid": 9043, "id": 6026, "num": 20,   "gold": 1800,  "page": 2, "order": 0.13},
		{"onlyid": 9044, "id": 6026, "num": 50,   "gold": 3900,  "page": 2, "order": 0.14},
		{"onlyid": 9045, "id": 6026, "num": 100,  "gold": 6600,  "page": 2, "order": 0.15},
		{"onlyid": 9046, "id": 6026, "num": 1000, "gold": 60000, "page": 2, "order": 0.16},
		# SSS Gear Box materials x5/x10/x20/x50
		{"onlyid": 9010, "id": 6020, "num": 5,  "gold": 440,  "page": 2, "order": 1.1},
		{"onlyid": 9011, "id": 6020, "num": 10, "gold": 800,  "page": 2, "order": 1.2},
		{"onlyid": 9012, "id": 6020, "num": 20, "gold": 1500, "page": 2, "order": 1.3},
		{"onlyid": 9050, "id": 6020, "num": 50, "gold": 3250, "page": 2, "order": 1.4},
		{"onlyid": 9013, "id": 6021, "num": 5,  "gold": 440,  "page": 2, "order": 2.1},
		{"onlyid": 9014, "id": 6021, "num": 10, "gold": 800,  "page": 2, "order": 2.2},
		{"onlyid": 9015, "id": 6021, "num": 20, "gold": 1500, "page": 2, "order": 2.3},
		{"onlyid": 9051, "id": 6021, "num": 50, "gold": 3250, "page": 2, "order": 2.4},
		{"onlyid": 9016, "id": 6022, "num": 5,  "gold": 220,  "page": 2, "order": 3.1},
		{"onlyid": 9017, "id": 6022, "num": 10, "gold": 400,  "page": 2, "order": 3.2},
		{"onlyid": 9018, "id": 6022, "num": 20, "gold": 750,  "page": 2, "order": 3.3},
		{"onlyid": 9052, "id": 6022, "num": 50, "gold": 1625, "page": 2, "order": 3.35},
		# UR Gear Box materials x1/x5/x10/x20/x50
		{"onlyid": 9020, "id": 6023, "num": 1,  "gold": 150,  "page": 2, "order": 3.40},
		{"onlyid": 9021, "id": 6023, "num": 5,  "gold": 650,  "page": 2, "order": 3.41},
		{"onlyid": 9022, "id": 6023, "num": 10, "gold": 1200, "page": 2, "order": 3.42},
		{"onlyid": 9023, "id": 6023, "num": 20, "gold": 2250, "page": 2, "order": 3.43},
		{"onlyid": 9053, "id": 6023, "num": 50, "gold": 4875, "page": 2, "order": 3.44},
		{"onlyid": 9024, "id": 6024, "num": 1,  "gold": 150,  "page": 2, "order": 3.50},
		{"onlyid": 9025, "id": 6024, "num": 5,  "gold": 650,  "page": 2, "order": 3.51},
		{"onlyid": 9026, "id": 6024, "num": 10, "gold": 1200, "page": 2, "order": 3.52},
		{"onlyid": 9027, "id": 6024, "num": 20, "gold": 2250, "page": 2, "order": 3.53},
		{"onlyid": 9054, "id": 6024, "num": 50, "gold": 4875, "page": 2, "order": 3.54},
		{"onlyid": 9028, "id": 6025, "num": 1,  "gold": 150,  "page": 2, "order": 3.60},
		{"onlyid": 9029, "id": 6025, "num": 5,  "gold": 650,  "page": 2, "order": 3.61},
		{"onlyid": 9030, "id": 6025, "num": 10, "gold": 1200, "page": 2, "order": 3.62},
		{"onlyid": 9031, "id": 6025, "num": 20, "gold": 2250, "page": 2, "order": 3.63},
		{"onlyid": 9055, "id": 6025, "num": 50, "gold": 4875, "page": 2, "order": 3.64},
		# 50x packs of the core materials
		{"onlyid": 9060, "id": 6008, "num": 50, "gold": 6500,  "page": 2, "order": 4.1},
		{"onlyid": 9061, "id": 6001, "num": 50, "gold": 165,   "page": 2, "order": 5.1},
		{"onlyid": 9062, "id": 6005, "num": 50, "gold": 165,   "page": 2, "order": 6.1},
		{"onlyid": 9063, "id": 6016, "num": 50, "gold": 16250, "page": 2, "order": 9.1},
		{"onlyid": 9064, "id": 6017, "num": 50, "gold": 16250, "page": 2, "order": 10.1},
		# UR/SSS Skill Refine Scrolls
		{"onlyid": 9070, "id": 5067, "num": 1,  "gold": 600,   "page": 2, "order": 8.1},
		{"onlyid": 9071, "id": 5067, "num": 10, "gold": 4800,  "page": 2, "order": 8.2},
		{"onlyid": 9072, "id": 5067, "num": 50, "gold": 19500, "page": 2, "order": 8.3},
		{"onlyid": 9073, "id": 5068, "num": 1,  "gold": 900,   "page": 2, "order": 8.4},
		{"onlyid": 9074, "id": 5068, "num": 10, "gold": 7200,  "page": 2, "order": 8.5},
		{"onlyid": 9075, "id": 5068, "num": 50, "gold": 29250, "page": 2, "order": 8.6},
	]
	for e in extras:
		if not seen.has(e["onlyid"]):
			e["price"] = "<gold|%d>" % e["gold"]; shop_items.append(e)
	shop_items.sort_custom(func(a, b):
		if int(a["page"]) != int(b["page"]):
			return int(a["page"]) < int(b["page"])
		return float(a["order"]) < float(b["order"])
	)

func get_role(role_id: int) -> Dictionary:
	return roles.get(int(role_id), {})

func get_skill(skill_id: int) -> Dictionary:
	return skills.get(int(skill_id), {})

func get_item(item_id: int) -> Dictionary:
	return items.get(int(item_id), {})

func get_rank_label(q: int) -> String:
	return str(RANK_LABELS.get(clampi(q, 1, 8), "D"))

func get_rank_color(q: int) -> Color:
	return RANK_COLORS.get(clampi(q, 1, 8), Color.WHITE)

func load_tex(res_path: String) -> Texture2D:
	if _tex_cache.has(res_path):
		return _tex_cache[res_path]
	var tex: Texture2D = null
	if ResourceLoader.exists(res_path):
		tex = load(res_path)
	else:
		var img := _load_image_res(res_path)
		if img != null:
			tex = ImageTexture.create_from_image(img)
	_tex_cache[res_path] = tex
	return tex

func get_head_tex(xmlfile: String) -> Texture2D:
	if xmlfile.is_empty():
		return null
	var t := load_tex("res://assets/heads/%s_h.png" % xmlfile)
	if t == null:
		t = load_tex("res://assets/heads/%s_h_w.png" % xmlfile)
	return t

func get_game_face_tex(xmlfile: String) -> Texture2D:
	if xmlfile.is_empty():
		return null
	var t := load_tex("res://assets/battle_raw/igameFace/%s_g.png" % xmlfile)
	if t == null:
		t = get_head_tex(xmlfile)
	return t

func get_battle_face_asset(fname: String) -> Texture2D:
	return load_tex("res://assets/battle_raw/igameFace/%s.png" % fname)

const PREMIUM_ICON_MAP := {
	"sshead": "acc_033", "ssbody": "acc_034", "ssweapon": "acc_035", "ssboots": "acc_036",
	"ssshead": "acc_037", "sssbody": "acc_038", "sssweapon": "acc_039", "sssboots": "acc_040",
	"urhead": "acc_041", "urbody": "acc_042", "urweapon": "acc_043", "urboots": "acc_044",
}

func get_item_tex(icon: String) -> Texture2D:
	if icon.is_empty():
		return null
	var t := load_tex("res://assets/items/%s.png" % icon)
	if t == null and PREMIUM_ICON_MAP.has(icon):
		t = load_tex("res://assets/items/%s.png" % str(PREMIUM_ICON_MAP[icon]))
	if t == null:
		t = load_tex("res://assets/items/%s.jpg" % icon)
	return t

func resolve_ccb_tex(sheet: String, frame_path: String) -> Texture2D:
	var clean := frame_path.replace("\\", "/").trim_prefix("/")
	if clean.is_empty():
		return null
	if _tex_cache.has("ccb:" + clean):
		return _tex_cache["ccb:" + clean]
	var tex: Texture2D = null
	var base := clean.get_file()
	var parts := clean.split("/")
	# Special fallback aliases from AssetResolver.js
	if clean == "image/ibg/bg_loginscene.png":
		tex = ibg("bg_loginscene_ne")
	elif clean == "image/ibg/bg_loginscene_lyto.png":
		tex = ibg("bg_loginscene_ne_us")
		if tex == null: tex = ibg("bg_loginscene_ne")
	elif clean == "image/ibg/bt_login_register.png":
		tex = ibg("btn_login")
	elif clean == "image/ibg/bt_login_fastEntrance.png":
		tex = ibg("btn_play_now")
	# Check atlas directory `image/<atlas>/<file>`
	if tex == null and parts.size() >= 3 and parts[0] == "image":
		var folder := parts[1]
		tex = load_tex("res://assets/ui/%s/%s" % [folder, base])
		if tex == null and folder == "ibg":
			tex = load_tex("res://assets/bg/ibg/%s" % base)
		if tex == null and folder == "iitem":
			tex = get_item_tex(base.get_basename())
		if tex == null and folder == "iskillicon":
			tex = load_tex("res://assets/skills/%s" % base)
		if tex == null and folder == "iroleHead":
			tex = load_tex("res://assets/heads/%s" % base)
		if tex == null and folder == "idialogue":
			tex = load_tex("res://assets/dialogues/%s" % base)
		if tex == null and folder == "icostume":
			tex = load_tex("res://assets/costumes/%s" % base)
		if tex == null:
			tex = load_tex("res://assets/ui_loose/%s/%s" % [folder, base])
		if tex == null and folder == "gamebg":
			tex = load_tex("res://assets/bg/gamebg/%s" % base)
			if tex == null:
				tex = get_bg_tex(base.get_basename())
	# Fallback by bare filename across common folders
	if tex == null:
		for prefix in [
			"res://assets/ui/iRGB32/", "res://assets/ui/ibutton/", "res://assets/ui/iicon/",
			"res://assets/ui/ibgicon/", "res://assets/ui/ibuilding/", "res://assets/ui/ichuzhan/",
			"res://assets/ui/ienhance/", "res://assets/ui/iexam/", "res://assets/ui/ishop/",
			"res://assets/ui/iadventure/", "res://assets/ui/irenzhewu/", "res://assets/ui/iweishoujitan/",
			"res://assets/ui/ilamianguan/", "res://assets/ui/iquest/", "res://assets/ui/ixuexiao/",
			"res://assets/ui/scoreImg/", "res://assets/bg/ibg/", "res://assets/ui_loose/iarea/",
			"res://assets/items/", "res://assets/skills/", "res://assets/heads/",
		]:
			tex = load_tex(prefix + base)
			if tex != null:
				break
	# Try .jpg background fallback when CCB references a .png background stored as .jpg
	if tex == null and base.ends_with(".png"):
		tex = load_tex("res://assets/bg/ibg/%s.jpg" % base.get_basename())
	# Also try sheet name folder hint if provided
	if tex == null and not sheet.is_empty():
		var sf := sheet.get_file().get_basename()
		tex = load_tex("res://assets/ui/%s/%s" % [sf, base])
	_tex_cache["ccb:" + clean] = tex
	return tex

func get_chakra_icon(chakra_id: int) -> Texture2D:
	# RoleData.getChakraRes: 0 = none, 1 = Fire, 2 = Wind, 3 = Lightning, 4 = Earth, 5 = Water
	var map := {0: "jiaocha1", 1: "ckl_huo1", 2: "ckl_feng1", 3: "ckl_lei1", 4: "ckl_tu1", 5: "ckl_shui1"}
	return ibg(str(map.get(chakra_id, "ckl_huo1")))

## PropertyTools.roleQualifications ("Aptitude")
func calc_hero_quality(hero: Dictionary) -> float:
	var r := get_role(int(hero.get("id", 17)))
	var a := (float(r.get("att", 0)) + float(r.get("def", 0)) + float(r.get("agi", 0)) + float(r.get("hp", 0)) / (4.0 + float(r.get("quality", 1)))) / 4.0
	return int(10.0 * (a + a * float(maxi(0, int(hero.get("qlv", 0))) + maxi(0, int(hero.get("slv", 0)))) / 20.0)) / 10.0

## Role rank after star-ups (RoleData.getQuality).
func hero_rank(hero: Dictionary) -> int:
	return mini(8, int(get_role(int(hero.get("id", 17))).get("quality", 1)) + int(hero.get("slv", 0)) / 5)

func get_skill_tex(icon: String) -> Texture2D:
	if icon.is_empty():
		return null
	return load_tex("res://assets/skills/%s.png" % icon)

func get_costume_tex(xmlfile: String, suffix: String = "f") -> Texture2D:
	if xmlfile.is_empty():
		return null
	var ext := "png" if suffix in ["m", "u"] else "jpg"
	var t := load_tex("res://assets/costumes/%s_%s.%s" % [xmlfile, suffix, ext])
	if t == null:
		t = load_tex("res://assets/costumes/%s_%s.png" % [xmlfile, suffix])
	return t

func get_dialogue_tex(xmlfile: String) -> Texture2D:
	if xmlfile.is_empty():
		return null
	return load_tex("res://assets/dialogues/%s_d.png" % xmlfile)

func hkey(v) -> String:
	if v == null:
		return ""
	if v is int or v is float:
		return str(int(v))
	var s := str(v).strip_edges()
	if s.is_valid_float() and "." in s:
		return str(int(float(s)))
	return s

func ui(atlas: String, frame_name: String) -> Texture2D:
	var fn := frame_name if (frame_name.ends_with(".png") or frame_name.ends_with(".jpg")) else frame_name + ".png"
	return load_tex("res://assets/ui/%s/%s" % [atlas, fn])

func ibg(name: String) -> Texture2D:
	var t := load_tex("res://assets/bg/ibg/%s.png" % name)
	if t == null:
		t = load_tex("res://assets/bg/ibg/%s.jpg" % name)
	return t

func get_bg_tex(name: String) -> Texture2D:
	var t := load_tex("res://assets/bg/ibg/%s.png" % name)
	if t == null:
		t = load_tex("res://assets/bg/ibg/%s.jpg" % name)
	if t == null:
		t = load_tex("res://assets/bg/%s/%s1.png" % [name, name])
	if t == null:
		t = load_tex("res://assets/bg/%s.png" % name)
	if t == null:
		t = load_tex("res://assets/bg/%s.jpg" % name)
	return t

func make_9patch_tex(tex: Texture2D, margin: float = 16.0, pad_h: float = 10.0, pad_v: float = 8.0) -> StyleBoxTexture:
	var t := tex if tex != null else ui("iRGB32", "RGB_FF_05")
	var st := StyleBoxTexture.new()
	st.texture = t
	if t != null:
		var m_x := minf(margin, float(t.get_width()) * 0.42)
		var m_y := minf(margin, float(t.get_height()) * 0.42)
		st.texture_margin_left = m_x
		st.texture_margin_right = m_x
		st.texture_margin_top = m_y
		st.texture_margin_bottom = m_y
	st.content_margin_left = pad_h
	st.content_margin_right = pad_h
	st.content_margin_top = pad_v
	st.content_margin_bottom = pad_v
	return st

func make_9patch(atlas: String, frame_name: String, margin: float = 16.0, pad_h: float = 10.0, pad_v: float = 8.0) -> StyleBoxTexture:
	return make_9patch_tex(ui(atlas, frame_name), margin, pad_h, pad_v)

func make_sprite_btn(variant: String, txt: String, on_click: Callable, min_sz: Vector2 = Vector2(110, 38), fs: int = 14) -> Button:
	var frame := "btn_h_104x38"
	var font_col := Color.WHITE
	var out_col := Color(0.22, 0.08, 0.02)
	var out_sz := 3
	match variant:
		"gold":
			frame = "btn_huangse"
			out_col = Color(0.28, 0.14, 0.02)
		"blue":
			frame = "btn_l_218x58"
			out_col = Color(0.06, 0.12, 0.28)
		"white":
			frame = "btn_b_162x38"
			font_col = Color(0.20, 0.13, 0.06)
			out_col = Color.WHITE
			out_sz = 2
		"grey":
			frame = "btn_huise"
			font_col = Color(0.95, 0.95, 0.95)
			out_col = Color(0.16, 0.16, 0.16)
	var tex := ui("ibutton", frame)
	var st_n := make_9patch_tex(tex, 14.0, 10.0, 4.0)
	var st_h := make_9patch_tex(tex, 14.0, 10.0, 4.0)
	st_h.modulate_color = Color(1.12, 1.10, 1.05)
	var st_p := make_9patch_tex(tex, 14.0, 10.0, 4.0)
	st_p.modulate_color = Color(0.90, 0.88, 0.85)
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = min_sz
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", fs)
	b.add_theme_color_override("font_color", font_col)
	b.add_theme_color_override("font_hover_color", font_col)
	b.add_theme_color_override("font_pressed_color", font_col)
	b.add_theme_color_override("font_outline_color", out_col)
	b.add_theme_constant_override("outline_size", out_sz)
	b.add_theme_stylebox_override("normal", st_n)
	b.add_theme_stylebox_override("hover", st_h)
	b.add_theme_stylebox_override("pressed", st_p)
	b.pressed.connect(func():
		play_sfx("click")
		on_click.call()
	)
	return b

func make_tex_bar(max_val: float, val: float, sz: Vector2, fill_frame: String = "lvse") -> Dictionary:
	var root := Control.new()
	root.size = sz
	root.custom_minimum_size = sz
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := NinePatchRect.new()
	bg.texture = ui("iRGB32", "hei01")
	bg.patch_margin_left = 6; bg.patch_margin_right = 6
	bg.patch_margin_top = 4; bg.patch_margin_bottom = 4
	bg.size = sz
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)
	var max_w := maxf(0.0, sz.x - 4.0)
	var ratio := clampf(val / maxf(1.0, max_val), 0.0, 1.0)
	var clip := Control.new()
	clip.position = Vector2(2, 2)
	clip.size = Vector2(max_w * ratio, maxf(0.0, sz.y - 4.0))
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(clip)
	var fill := NinePatchRect.new()
	fill.texture = ui("iRGB32", fill_frame)
	fill.patch_margin_left = 4; fill.patch_margin_right = 4
	fill.patch_margin_top = 4; fill.patch_margin_bottom = 4
	fill.size = Vector2(max_w, maxf(0.0, sz.y - 4.0))
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.add_child(fill)
	if sz.y >= 16.0:
		var gloss := NinePatchRect.new()
		gloss.texture = ui("iicon", "progressBar")
		gloss.patch_margin_left = 10; gloss.patch_margin_right = 10
		gloss.patch_margin_top = 4; gloss.patch_margin_bottom = 4
		gloss.size = sz
		gloss.modulate = Color(1, 1, 1, 0.35)
		gloss.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(gloss)
	return {"root": root, "clip": clip, "fill": fill, "max_w": max_w}

func set_tex_bar(bar_dict: Dictionary, val: float, max_val: float) -> void:
	if bar_dict.is_empty():
		return
	var clip = bar_dict.get("clip", null)
	if clip is Control:
		var mw := float(bar_dict.get("max_w", 100.0))
		clip.size.x = clampf(val / maxf(1.0, max_val), 0.0, 1.0) * mw

func make_lr_pager(page_idx: int, total_pages: int, on_prev: Callable, on_next: Callable) -> Control:
	var res := CCBLoader.instantiate("scene/LRMenuCCB", Vector2.ZERO)
	var root: Control = res["root"]
	var o: Dictionary = res["outlets"]
	if o.has("tf") and o["tf"] is Label:
		var tf: Label = o["tf"]
		tf.text = "%d / %d" % [page_idx + 1, maxi(1, total_pages)]
		tf.position = Vector2(-52, -14)
		tf.size = Vector2(104, 28)
		tf.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tf.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tf.add_theme_font_size_override("font_size", 16)
		tf.add_theme_color_override("font_color", Color.WHITE)
		tf.add_theme_color_override("font_outline_color", Color(0.16, 0.06, 0.02))
		tf.add_theme_constant_override("outline_size", 3)
	if o.has("l_Btn") and o["l_Btn"] is Control:
		var lb: Control = o["l_Btn"]
		CCBLoader.bind_click(lb, on_prev)
	if o.has("r_Btn") and o["r_Btn"] is Control:
		var rb: Control = o["r_Btn"]
		if rb is TextureRect:
			rb.flip_h = true
		CCBLoader.bind_click(rb, on_next)
	return root

func make_vip_badge(vip_lv: int) -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 1)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vip_t := ui("iRGB32", "vip")
	if vip_t:
		var vt := TextureRect.new()
		vt.texture = vip_t
		vt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		vt.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		vt.custom_minimum_size = Vector2(56, 26)
		vt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(vt)
	var s := str(maxi(0, vip_lv))
	for i in range(s.length()):
		var dt := ui("iRGB32", "v%s" % s[i])
		if dt:
			var dr := TextureRect.new()
			dr.texture = dt
			dr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			dr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			dr.custom_minimum_size = Vector2(18, 26)
			dr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hb.add_child(dr)
	return hb

func make_tex_btn(tex: Texture2D, min_sz: Vector2, on_click: Callable, label_txt: String = "", font_sz: int = 13, font_col: Color = Color.WHITE) -> TextureButton:
	var b := TextureButton.new()
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	b.custom_minimum_size = min_sz
	b.texture_normal = tex
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pivot_offset = min_sz * 0.5
	b.pressed.connect(func():
		play_sfx("click")
		on_click.call()
	)
	b.mouse_entered.connect(func(): b.modulate = Color(1.12, 1.10, 1.05))
	b.mouse_exited.connect(func(): b.modulate = Color.WHITE)
	if not label_txt.is_empty():
		var lbl := Label.new()
		lbl.text = label_txt
		lbl.set_anchors_preset(Control.PRESET_CENTER)
		lbl.grow_horizontal = Control.GROW_DIRECTION_BOTH
		lbl.grow_vertical = Control.GROW_DIRECTION_BOTH
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_size_override("font_size", font_sz)
		lbl.add_theme_color_override("font_color", font_col)
		lbl.add_theme_color_override("font_outline_color", Color(0.12, 0.06, 0.02))
		lbl.add_theme_constant_override("outline_size", 4)
		b.add_child(lbl)
	return b

func get_rank_badge_tex(q: int) -> Texture2D:
	return ui("iicon", "q_%s.png" % get_rank_label(q))

func get_quality_frame_tex(kind: String, q: int) -> Texture2D:
	# kind: "item", "equip", "skill", "merge"
	var rk := get_rank_label(q)
	return ui("iicon", "quality_%s_%s.png" % [kind, rk])

func make_outline_label(txt: String, fs: int = 13, col: Color = Color.WHITE, outline_sz: int = 4, outline_col: Color = Color(0, 0, 0)) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", outline_col)
	l.add_theme_constant_override("outline_size", outline_sz)
	return l

func get_atlas_tex(atlas_name: String, frame_name: String) -> Texture2D:
	var cache_key := "atlas:%s:%s" % [atlas_name, frame_name]
	if _tex_cache.has(cache_key):
		return _tex_cache[cache_key]
	var a_dict: Dictionary = atlases.get(atlas_name, {})
	var fn := frame_name if frame_name.ends_with(".png") else frame_name + ".png"
	var fr = a_dict.get(fn, a_dict.get(frame_name, null))
	if not (fr is Dictionary):
		return null
	var atlas_png := load_tex("res://assets/atlases/%s.png" % atlas_name)
	if atlas_png == null:
		return null
	var rect_arr: Array = fr.get("frame", [])
	if rect_arr.size() < 4:
		return null
	var rot := bool(fr.get("rotated", false))
	var fw := float(rect_arr[2])
	var fh := float(rect_arr[3])
	var at := AtlasTexture.new()
	at.atlas = atlas_png
	at.region = Rect2(float(rect_arr[0]), float(rect_arr[1]), fh if rot else fw, fw if rot else fh)
	_tex_cache[cache_key] = at
	return at

func get_building_meta(bid: int) -> Dictionary:
	for b in buildings:
		if int(b.get("id", 0)) == bid:
			return b
	return {}

func get_hero_display_xml(hero: Dictionary) -> String:
	var cid := int(hero.get("costume", 0))
	if cid > 0 and costumes.has(cid):
		var cxml := str(costumes[cid].get("xmlfile", ""))
		if not cxml.is_empty():
			return cxml
	var r := get_role(int(hero.get("id", 17)))
	return str(r.get("xmlfile", "mingren"))

func get_story_chapters(adv_type: int) -> Array:
	var chs := {}
	for row in adventures:
		if int(row.get("type", 1)) == adv_type:
			var ch := int(row.get("chapter", 1))
			chs[ch] = true
	var out := chs.keys()
	out.sort()
	return out

func get_story_stages_in_chapter(adv_type: int, chapter: int) -> Array:
	var out: Array = []
	for row in adventures:
		if int(row.get("type", 1)) == adv_type and int(row.get("chapter", 1)) == chapter:
			out.append(row)
	out.sort_custom(func(a, b): return int(a.get("stage", 1)) < int(b.get("stage", 1)))
	return out

func get_costume_gold_price(cid: int) -> int:
	var c: Dictionary = costumes.get(cid, {})
	return maxi(100, int(round(float(c.get("usdprice", 1.99)) * 200.0)))

func get_story_stage(adv_type: int, chapter: int, stage: int) -> Dictionary:
	for row in adventures:
		if int(row.get("type", 1)) == adv_type and int(row.get("chapter", 1)) == chapter and int(row.get("stage", 1)) == stage:
			return row
	return {}

func get_roles_by_min_quality(min_q: int) -> Array:
	var out: Array = []
	for r in roles.values():
		if int(r.get("quality", 1)) >= min_q:
			out.append(r)
	return out

func get_const_float(cname: String, fallback: float) -> float:
	if consts.has(cname):
		var raw: String = str(consts[cname])
		if raw.is_valid_float():
			return float(raw)
	return fallback

func get_const_int_array(cname: String, fallback: Array) -> Array:
	if consts.has(cname):
		var parts: PackedStringArray = str(consts[cname]).split("|")
		var out: Array = []
		for p in parts:
			var s: String = p.strip_edges()
			if s.is_valid_int():
				out.append(int(s))
			elif s.is_valid_float():
				out.append(int(float(s)))
		if not out.is_empty():
			return out
	return fallback.duplicate()

func get_village_exp_req(cur_lv: int) -> int:
	if cur_lv >= 1 and cur_lv < levels.size():
		return int(levels[cur_lv].get("exp", 0))
	return 0

func get_hero_exp_req(cur_lv: int) -> int:
	if cur_lv >= 1 and cur_lv < levels.size():
		return int(levels[cur_lv].get("rxp", 0))
	return 0

func get_hero_total_exp(hero: Dictionary) -> int:
	var lv: int = maxi(1, int(hero.get("lv", 1)))
	var total: int = maxi(0, int(hero.get("rxp", 0)))
	for i in range(mini(lv, levels.size())):
		total += int(levels[i].get("rxp", 0))
	return total

func get_item_exp_value(item_id: int) -> int:
	var meta: Dictionary = get_item(item_id)
	var eff: String = str(meta.get("useEffects", ""))
	if eff.contains("add_exp(exp="):
		var rx := RegEx.new()
		rx.compile("add_exp\\(exp=(\\d+)\\)")
		var m := rx.search(eff)
		if m:
			return int(m.get_string(1))
	var fallback_map := {5424: 50, 5425: 300, 5426: 1500, 5427: 7500, 5429: 80000, 5430: 500000}
	return int(fallback_map.get(item_id, 500))

func get_enhance_silver_cost(from_lv: int, to_lv: int, quality: int) -> int:
	var qref: Dictionary = quality_refs.get(quality, {})
	var base: float = float(qref.get("ecsilver", 200))
	var ratio: float = float(qref.get("eratio", 0.2))
	var total: int = 0
	for lv in range(from_lv + 1, to_lv + 1):
		total += int(base * (1.0 + float(lv) * ratio))
	return total

func get_wash_stone_cost(quality: int, unlocked_count: int) -> Dictionary:
	var stone_id: int = 6026 if quality >= 8 else 6011
	var slot_num: int = clampi(unlocked_count + 1, 1, 3)
	var qref: Dictionary = quality_refs.get(quality, {})
	var need: int = maxi(1, int(qref.get("wash%d" % slot_num, 1)))
	return {
		"stone_id": stone_id,
		"need": need,
		"stone_name": "God Refining Stone" if quality >= 8 else "Refining Stone"
	}

func get_stat_label(stat_idx: int) -> String:
	match stat_idx:
		0: return "Attack"
		1: return "Defense"
		2: return "HP"
		3: return "Agility"
	return "Stat"

func get_skill_upgrade_info(skill_id: int, cur_sstar: int) -> Dictionary:
	var sk: Dictionary = get_skill(skill_id)
	var base_q: int = clampi(int(sk.get("quality", 1)), 1, 8)
	var max_sstar: int = (8 - base_q) * 4 + 4
	var eff_q: int = mini(8, base_q + int(cur_sstar / 4))
	var stars_in_tier: int = cur_sstar % 4
	var next_q: int = eff_q
	var next_star: int = stars_in_tier + 1
	if next_star % 4 == 0:
		next_q = mini(8, next_q + 1)
		next_star = 0
	var qref: Dictionary = quality_refs.get(next_q, {})
	var spv_parts: PackedStringArray = str(qref.get("spV", "10")).split("|")
	var cost_sp: int = 10
	if next_star < spv_parts.size() and spv_parts[next_star].strip_edges().is_valid_int():
		cost_sp = int(spv_parts[next_star].strip_edges())
	if cost_sp <= 0:
		cost_sp = maxi(10, next_q * 25)
	var star_rate: float = get_const_float("SKILL_STAR_UP_RATE", 0.04)
	return {
		"base_q": base_q,
		"eff_q": eff_q,
		"stars": stars_in_tier,
		"sstar": cur_sstar,
		"max_sstar": max_sstar,
		"can_upgrade": cur_sstar < max_sstar,
		"cost_sp": cost_sp,
		"bonus_pct": int(round(float(cur_sstar) * star_rate * 100.0)),
		"next_bonus_pct": int(round(float(cur_sstar + 1) * star_rate * 100.0))
	}

func calc_equip_stats(eq: Dictionary, lv_delta: int = 0) -> Dictionary:
	var acc_id: int = int(eq.get("id", 0))
	var acc: Dictionary = accessories.get(acc_id, get_item(acc_id))
	var q: int = int(acc.get("quality", 1))
	var cat: int = int(acc.get("category", 0))
	var qref: Dictionary = quality_refs.get(q, {})
	var enh: float = float(qref.get("enhance", 1))
	var elv: int = maxi(0, int(eq.get("lv", 0)) + lv_delta)
	var att: float = 0.0
	var def_v: float = 0.0
	var hp: float = 0.0
	var agi: float = 0.0
	if cat == 0:
		att += float(acc.get("att", acc.get("def", 0))) + enh * float(elv)
	elif cat == 1:
		def_v += float(acc.get("def", 0)) + enh * float(elv)
	elif cat == 2:
		var base_hp: float = float(acc.get("hp", 0))
		if base_hp <= 0.0:
			base_hp = float(acc.get("def", 0)) * 10.0
		hp += base_hp + enh * float(elv) * 10.0
	elif cat == 3:
		agi += float(acc.get("agi", acc.get("def", 0))) + enh * float(elv)

	var props_raw = eq.get("props", [])
	var props_arr: Array = props_raw if props_raw is Array else []
	var base_val: float = 0.0
	if cat == 0:
		base_val = float(acc.get("att", 0))
	elif cat == 1:
		base_val = float(acc.get("def", 0))
	elif cat == 2:
		base_val = float(acc.get("hp", 0)) / 10.0
	else:
		base_val = float(acc.get("agi", 0))
	for p_item in props_arr:
		var p_idx: int = int(p_item)
		if p_idx == 0:
			att += base_val + enh * float(elv)
		elif p_idx == 1:
			def_v += base_val + enh * float(elv)
		elif p_idx == 2:
			hp += 10.0 * (base_val + enh * float(elv))
		elif p_idx == 3:
			agi += base_val + enh * float(elv)

	var ref_raw = eq.get("refineProps", [])
	var ref_arr: Array = ref_raw if ref_raw is Array else []
	return {
		"att": int(round(att)),
		"def": int(round(def_v)),
		"hp": int(round(hp)),
		"agi": int(round(agi)),
		"category": cat,
		"lv": elv,
		"props": props_arr,
		"refineProps": ref_arr
	}

func calc_hero_stats(hero: Dictionary, deploy_bonus: Dictionary = {}, include_costume: bool = true) -> Dictionary:
	var r: Dictionary = get_role(int(hero.get("id", 17)))
	var per_lv_inc: float = get_const_float("PER_LV_INC", 0.05)
	var lv: int = maxi(1, int(hero.get("lv", 1)))
	var qlv: int = maxi(0, int(hero.get("qlv", 0)))
	var slv: int = maxi(0, int(hero.get("slv", 0)))
	var scale: float = (1.0 + 0.1 * float(lv)) * (1.0 + per_lv_inc * float(qlv + slv))
	var att: float = round(float(r.get("att", 20)) * scale)
	var def_v: float = round(float(r.get("def", 20)) * scale)
	var hp: float = round(float(r.get("hp", 120)) * scale)
	var agi: float = round(float(r.get("agi", 20)) * scale)

	# Add hero Training bonuses (props[0..3]: att, def, hp, agi)
	var h_props = hero.get("props", [])
	if h_props is Array:
		if h_props.size() > 0: att += float(h_props[0])
		if h_props.size() > 1: def_v += float(h_props[1])
		if h_props.size() > 2: hp += float(h_props[2])
		if h_props.size() > 3: agi += float(h_props[3])

	# 4-slot Equipment + Wash + 4-piece Suit Bonus + Skill Refine map
	var suit_ids: Array = []
	var suit_quality: int = 0
	var first_suit_str: String = ""
	var refine_map: Dictionary = {}
	var eq_list = hero.get("equip", [])
	if eq_list is Array:
		for eq in eq_list:
			if not (eq is Dictionary):
				continue
			var eq_id: int = int(eq.get("id", 0))
			var acc: Dictionary = accessories.get(eq_id, {})
			if acc.is_empty():
				continue
			suit_ids.append(eq_id)
			if suit_quality == 0:
				suit_quality = int(acc.get("quality", 0))
				first_suit_str = str(acc.get("suitId", ""))
			var est: Dictionary = calc_equip_stats(eq, 0)
			att += float(est["att"])
			def_v += float(est["def"])
			hp += float(est["hp"])
			agi += float(est["agi"])
			var ref_arr: Array = est["refineProps"]
			for rp in ref_arr:
				if rp is Dictionary and int(rp.get("id", 0)) > 0:
					var sid: int = int(rp["id"])
					refine_map[sid] = int(refine_map.get(sid, 0)) + int(rp.get("effect", 0))

	var suit_active: bool = false
	if suit_ids.size() == 4 and not first_suit_str.is_empty():
		var req_parts: PackedStringArray = first_suit_str.split("|")
		var req_ids: Array = []
		for tok in req_parts:
			if tok.strip_edges().is_valid_int():
				req_ids.append(int(tok.strip_edges()))
		if req_ids.size() == 4:
			var all_match: bool = true
			for rid in req_ids:
				if not suit_ids.has(rid):
					all_match = false
					break
			if all_match:
				var set_pct: float = 1.15 if suit_quality >= 8 else (1.12 if suit_quality == 7 else (1.09 if suit_quality == 6 else 1.0))
				if set_pct > 1.0:
					suit_active = true
					att = round(att * set_pct)
					def_v = round(def_v * set_pct)
					hp = round(hp * set_pct)
					agi = round(agi * set_pct)

	if include_costume and SaveManager != null:
		var cpcts: Dictionary = SaveManager.get_costume_stat_pcts(hero)
		att = round(att * (1.0 + float(cpcts["att"]) / 100.0))
		def_v = round(def_v * (1.0 + float(cpcts["def"]) / 100.0))
		hp = round(hp * (1.0 + float(cpcts["hp"]) / 100.0))
		agi = round(agi * (1.0 + float(cpcts["agi"]) / 100.0))

	if not deploy_bonus.is_empty():
		att = round((att + float(deploy_bonus.get("attFlat", 0))) * float(deploy_bonus.get("attPct", 1.0)))
		def_v = round((def_v + float(deploy_bonus.get("defFlat", 0))) * float(deploy_bonus.get("defPct", 1.0)))
		hp = round((hp + float(deploy_bonus.get("hpFlat", 0))) * float(deploy_bonus.get("hpPct", 1.0)))
		agi = round((agi + float(deploy_bonus.get("agiFlat", 0))) * float(deploy_bonus.get("agiPct", 1.0)))

	var final_att: int = maxi(12, int(round(att)))
	var final_def: int = maxi(6, int(round(def_v)))
	var final_hp: int = maxi(120, int(round(hp)))
	var final_agi: int = maxi(10, int(round(agi)))

	return {
		"att": final_att,
		"def": final_def,
		"hp": final_hp,
		"agi": final_agi,
		"cp": SaveManager.hero_power(hero),
		"suit_active": suit_active,
		"refine_map": refine_map
	}
