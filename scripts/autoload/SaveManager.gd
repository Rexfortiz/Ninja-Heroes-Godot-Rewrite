extends Node
## SaveManager autoload — Full Offline v2.6.4 State Engine (4 independent save slots)
## Slot 1 auto-imports res://data/seed_slot1.json (player's real Lv.75 save).

const SLOTS_DIR := "user://saves"
const MAX_HEROES := 1000
const ALLOW_SEED_SLOT1 := false

signal village_leveled_up(info: Dictionary)

var active_slot: int = 1
var state: Dictionary = {}
var rev: int = 0 # bumped on every save so open pages know when to redraw
var _save_pending: bool = false
var _save_timer: float = 0.0
var _last_saved_gold: int = -1

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(SLOTS_DIR)
	_ensure_slot1_seed()

func _process(delta: float) -> void:
	if _save_pending:
		_save_timer -= delta
		if _save_timer <= 0.0:
			flush_save()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		flush_save()

func _exit_tree() -> void:
	flush_save()

func _slot_path(slot_id: int) -> String:
	return "%s/slot_%d.json" % [SLOTS_DIR, clampi(slot_id, 1, 4)]

func _ensure_slot1_seed() -> void:
	if not ALLOW_SEED_SLOT1:
		return
	var p := _slot_path(1)
	if not FileAccess.file_exists(p) and FileAccess.file_exists("res://data/seed_slot1.json"):
		var raw := FileAccess.get_file_as_string("res://data/seed_slot1.json")
		var parsed = JSON.parse_string(raw)
		if parsed is Dictionary:
			_write_json(p, parsed)

func get_slot_summaries() -> Array:
	var out: Array = []
	for i in range(1, 5):
		var p := _slot_path(i)
		if FileAccess.file_exists(p):
			var data = JSON.parse_string(FileAccess.get_file_as_string(p))
			if data is Dictionary:
				var pl: Dictionary = data.get("player", {})
				var nm := str(pl.get("name", "")).strip_edges()
				out.append({
					"id": i,
					"has_save": true,
					"is_new": nm.is_empty(),
					"name": nm if not nm.is_empty() else "New Game",
					"lv": int(pl.get("lv", 1))
				})
				continue
		out.append({"id": i, "has_save": false, "is_new": true, "name": "Empty Slot", "lv": 0})
	return out

func load_slot(slot_id: int) -> Dictionary:
	flush_save()
	active_slot = clampi(slot_id, 1, 4)
	_last_saved_gold = -1
	var p := _slot_path(active_slot)
	if FileAccess.file_exists(p):
		var data = JSON.parse_string(FileAccess.get_file_as_string(p))
		if data is Dictionary:
			state = data
			_normalize_state()
			return state
	state = _create_new_game_state("")
	_normalize_state()
	save()
	return state

func start_new_game(slot_id: int, player_name: String) -> void:
	flush_save()
	active_slot = clampi(slot_id, 1, 4)
	_last_saved_gold = -1
	state = _create_new_game_state(player_name.strip_edges())
	_normalize_state()
	save()

func reset_slot(slot_id: int) -> void:
	if slot_id == active_slot:
		_save_pending = false
		_save_timer = 0.0
	else:
		flush_save()
	var p := _slot_path(slot_id)
	if ALLOW_SEED_SLOT1 and slot_id == 1 and FileAccess.file_exists("res://data/seed_slot1.json"):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/seed_slot1.json"))
		if parsed is Dictionary:
			_write_json(p, parsed)
			if active_slot == 1:
				state = parsed
				_normalize_state()
			return
	if FileAccess.file_exists(p):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

func export_slot_json(slot_id: int) -> String:
	var sid: int = clampi(slot_id, 1, 4)
	if sid == active_slot:
		flush_save()
	var p := _slot_path(sid)
	if not FileAccess.file_exists(p):
		return ""
	var raw := FileAccess.get_file_as_string(p)
	var parsed = JSON.parse_string(raw)
	if parsed is Dictionary:
		return JSON.stringify(parsed)
	return raw

func import_slot_json(slot_id: int, raw_json: String) -> Dictionary:
	var sid: int = clampi(slot_id, 1, 4)
	var clean := raw_json.strip_edges()
	if clean.is_empty():
		return {"ok": false, "msg": "JSON is empty."}
	var parsed = JSON.parse_string(clean)
	if not (parsed is Dictionary):
		return {"ok": false, "msg": "Invalid JSON format."}
	if not (parsed.get("player", null) is Dictionary) or not (parsed.get("roleData", null) is Dictionary):
		return {"ok": false, "msg": "Save JSON must contain 'player' and 'roleData' objects."}
	if sid == active_slot:
		_save_pending = false
		_save_timer = 0.0
	else:
		flush_save()
	var prev_slot := active_slot
	var prev_state := state
	active_slot = sid
	_last_saved_gold = -1
	state = parsed
	_normalize_state()
	var pl: Dictionary = state.get("player", {})
	var p_name: String = str(pl.get("name", "Player")).strip_edges()
	if p_name.is_empty():
		p_name = "Player"
		pl["name"] = p_name
	var p_lv: int = maxi(1, int(pl.get("lv", 1)))
	save()
	if prev_slot != sid:
		active_slot = prev_slot
		state = prev_state
		_last_saved_gold = int(state.get("player", {}).get("gold", 0))
	return {"ok": true, "name": p_name, "lv": p_lv}

func build_custom_slot(slot_id: int, cfg: Dictionary) -> Dictionary:
	var sid: int = clampi(slot_id, 1, 4)
	var p_name: String = str(cfg.get("name", "Ninja")).strip_edges()
	if p_name.is_empty():
		p_name = "Ninja"
	var p_lv: int = clampi(int(cfg.get("lv", 1)), 1, 120)
	var p_vip: int = clampi(int(cfg.get("vipLv", 0)), 0, 12)
	var p_gold: int = maxi(0, int(cfg.get("gold", 500)))
	var p_silver: int = maxi(0, int(cfg.get("silver", 10000)))
	var p_energy: int = maxi(100, int(cfg.get("energy", 500)))
	var target_ch: int = clampi(int(cfg.get("chapter", 1)), 1, 14)
	var h_lv: int = clampi(int(cfg.get("hero_lv", p_lv)), 1, p_lv)
	var h_qlv: int = clampi(int(cfg.get("hero_qlv", 0)), 0, 20)
	var gear_q: int = int(cfg.get("gear_quality", 0))

	var raw_hids = cfg.get("hero_ids", [])
	var hero_ids: Array[int] = []
	if raw_hids is Array:
		for rid_v in raw_hids:
			var rid: int = int(rid_v)
			if rid > 0 and GameData.roles.has(rid) and hero_ids.size() < 5:
				hero_ids.append(rid)
	if hero_ids.is_empty():
		hero_ids.append(17)

	# Pick starter 4-piece gear matching gear_q (categories 0..3)
	var starter_acc_ids: Array = [0, 0, 0, 0]
	if gear_q >= 4 and gear_q <= 8:
		for cat in range(4):
			var best_id := 0
			var best_lv := 9999
			var fallback_id := 0
			for acc_k in GameData.accessories.keys():
				var acc: Dictionary = GameData.accessories[acc_k]
				if int(acc.get("category", -1)) != cat:
					continue
				if int(acc.get("quality", 0)) != gear_q:
					continue
				var alv: int = int(acc.get("level", 1))
				if fallback_id == 0:
					fallback_id = int(acc_k)
				if alv <= h_lv and alv < best_lv:
					best_lv = alv
					best_id = int(acc_k)
			starter_acc_ids[cat] = best_id if best_id > 0 else fallback_id

	var heros_dict: Dictionary = {}
	var mars: Array = []
	for i in range(hero_ids.size()):
		var hkey_i: int = i + 1
		var rid: int = hero_ids[i]
		var r: Dictionary = GameData.get_role(rid)
		var sks: Array = []
		for tok in str(r.get("skill", "")).split("|"):
			var skill_id := int(tok)
			if skill_id > 0 and GameData.skills.has(skill_id) and not sks.has(skill_id):
				sks.append(skill_id)
		var eq_arr: Array = [null, null, null, null]
		for slot_i in range(4):
			var aid: int = int(starter_acc_ids[slot_i])
			if aid > 0:
				eq_arr[slot_i] = {"id": aid, "c": 1, "idx": slot_i, "hid": hkey_i, "s": 1, "lv": 1, "props": [], "refineProps": []}
		heros_dict[str(hkey_i)] = {
			"id": rid,
			"lv": h_lv,
			"rxp": 0,
			"qlv": h_qlv,
			"slv": 0,
			"pt": 0,
			"costume": 0,
			"skill": [sks.slice(0, 3), [], []],
			"sstar": {},
			"props": [0, 0, 0, 0],
			"equip": eq_arr
		}
		if mars.size() < 3:
			mars.append(hkey_i)

	var adv_arr: Array = []
	for ch in range(1, target_ch + 1):
		var ch_stages: Array = []
		if ch < target_ch:
			for row in GameData.adventures:
				if int(row.get("type", 1)) == 1 and int(row.get("chapter", 0)) == ch:
					var stn: int = int(row.get("stage", 0))
					if stn > 0 and not ch_stages.has(stn):
						ch_stages.append(stn)
			ch_stages.sort()
		else:
			ch_stages = [1]
		adv_arr.append(ch_stages)

	if sid == active_slot:
		_save_pending = false
		_save_timer = 0.0
	else:
		flush_save()
	var prev_slot := active_slot
	var prev_state := state
	active_slot = sid
	_last_saved_gold = -1
	state = _create_new_game_state(p_name)
	state["isNewGame"] = false
	state["nextHeroKey"] = hero_ids.size() + 1
	state["player"]["name"] = p_name
	state["player"]["lv"] = p_lv
	state["player"]["vipLv"] = p_vip
	state["player"]["gold"] = p_gold
	state["player"]["silver"] = p_silver
	state["player"]["energy"] = p_energy
	state["roleData"]["heros"] = heros_dict
	state["roleData"]["mars"] = mars
	state["adventure"] = {"adv": adv_arr, "eadv": []}
	state["tiro"] = {"done": true, "step": 0}
	_normalize_state()
	save()
	if prev_slot != sid:
		active_slot = prev_slot
		state = prev_state
		_last_saved_gold = int(state.get("player", {}).get("gold", 0))
	return {"ok": true, "heroes": hero_ids.size(), "name": p_name, "lv": p_lv}

func _create_new_game_state(player_name: String) -> Dictionary:
	return {
		"isNewGame": true,
		"nextHeroKey": 2,
		"player": {
			"name": player_name,
			"lv": 1,
			"exp": 0,
			"gold": 500,
			"silver": 10000,
			"energy": 100,
			"vipLv": 0,
			"arenapoint": 0,
			"beastOpen": 1
		},
		"roleData": {
			"heros": {
				"1": {"id": 17, "lv": 1, "rxp": 0, "qlv": 0, "slv": 0, "skill": [[1125], [], []], "equip": [null, null, null, null]}
			},
			"mars": [1],
			"aids": [null, null, null, null, null, null, null, null, null, null, null, null, null, null, null],
			"rings": [],
			"max": MAX_HEROES
		},
		"costume": {},
		"beastInvasion": {"activeBeastId": 7008, "hpRate": 0.0, "damage": 0},
		"arena": {"index": 500, "tickets": 10},
		"ring": {"dan": 1, "score": 1000, "index": 0, "counts": 5, "hasReward": 0},
		"exam": {"currPass": 0, "bestPass": 0},
		"newexam": {"currPass": 0, "bestPass": 0},
		"recInfo": {"idx": 0, "progress": 0},
		"newRecInfo": {"idx": 0, "progress": 0, "rewardHero": false},
		"mails": {"1": [], "2": []},
		"itemList": [{"c": 2, "idx": 0, "id": 5421, "s": 2}],
		"adventure": {"adv": [[]], "eadv": []},
		"daily": {"day": 0, "lastClaim": ""},
		"craneFreeBasic": 5,
		"craneFreeAdv": 1,
		"craneGuarantee": 0
	}

func _normalize_state() -> void:
	if not state.has("player"):
		state["player"] = {"name": "Player", "lv": 1, "exp": 0, "gold": 500, "silver": 10000, "energy": 100}
	if not state.has("roleData"):
		state["roleData"] = {"heros": {}, "mars": [], "aids": [], "rings": [], "max": MAX_HEROES}
	state["roleData"]["max"] = MAX_HEROES
	if not state["roleData"].has("mars"):
		state["roleData"]["mars"] = []
	else:
		var m_norm: Array = []
		for mk in state["roleData"]["mars"]:
			m_norm.append(null if mk == null else int(mk))
		state["roleData"]["mars"] = m_norm
	if not state["roleData"].has("aids"):
		state["roleData"]["aids"] = []
	else:
		var a_norm: Array = []
		for ak in state["roleData"]["aids"]:
			a_norm.append(null if ak == null else int(ak))
		state["roleData"]["aids"] = a_norm
	while state["roleData"]["aids"].size() < 15:
		state["roleData"]["aids"].append(null)
	if not state["roleData"].has("rings"):
		state["roleData"]["rings"] = []
	else:
		var r_norm: Array = []
		for rk in state["roleData"]["rings"]:
			r_norm.append(null if rk == null else int(rk))
		state["roleData"]["rings"] = r_norm
	if not state.has("inventory") or not (state["inventory"] is Dictionary):
		state["inventory"] = {}
	var inv_d: Dictionary = state["inventory"]
	for sk in ["slot1", "slot2", "slot3"]:
		if not inv_d.has(sk) or int(inv_d[sk]) < 80:
			inv_d[sk] = 80
	if not inv_d.has("cd"): inv_d["cd"] = 0
	if not inv_d.has("cmpoh") or not (inv_d["cmpoh"] is Dictionary): inv_d["cmpoh"] = {}
	if not state.has("itemList") or not (state["itemList"] is Array): state["itemList"] = []
	var equipped_pairs := {}
	var heros_eq_map: Dictionary = state["roleData"].get("heros", {})
	for hk_e in heros_eq_map.keys():
		var h_e = heros_eq_map[hk_e]
		if not (h_e is Dictionary) or not (h_e.get("equip", null) is Array): continue
		var eq_arr_e: Array = h_e["equip"]
		for si_e in range(eq_arr_e.size()):
			var eq_it = eq_arr_e[si_e]
			if eq_it is Dictionary and int(eq_it.get("id", 0)) > 0:
				equipped_pairs["%d-%d" % [int(hk_e), si_e]] = true
	var seat := {} # two items on one bag place: the second would stay hidden
	var need_idx: Array = []
	for it in state["itemList"]:
		if not (it is Dictionary) or int(it.get("id", 0)) <= 0: continue
		var iid: int = int(it.get("id", 0))
		var cur_c: int = int(it.get("c", 2))
		if cur_c == 0:
			var ep_key: String = "%d-%d" % [int(it.get("hid", -1)), int(it.get("idx", -1))]
			if equipped_pairs.has(ep_key):
				continue
			# Orphaned c==0 mirror: return it to the equipment bag so it is never lost
			it["c"] = 1 if GameData.accessories.has(iid) else (3 if GameData.materials.has(iid) else 2)
			it.erase("hid")
			it["idx"] = -1
		else:
			var true_c: int = 1 if GameData.accessories.has(iid) else (3 if GameData.materials.has(iid) else 2)
			it["c"] = true_c
		var bag_c: int = int(it["c"])
		var cur_idx: int = int(it.get("idx", -1))
		var at: String = "%d-%d" % [bag_c, cur_idx]
		if cur_idx < 0 or seat.has(at):
			need_idx.append(it)
		else:
			seat[at] = true
	for it in need_idx:
		var bag_c: int = int(it["c"])
		var nxt_i: int = 0
		while seat.has("%d-%d" % [bag_c, nxt_i]):
			nxt_i += 1
		it["idx"] = nxt_i
		seat["%d-%d" % [bag_c, nxt_i]] = true
	if not state.has("costume"): state["costume"] = {}
	if not state.has("beastInvasion"): state["beastInvasion"] = {"activeBeastId": 7008, "hpRate": 0.0, "damage": 0}
	if not state.has("arena"): state["arena"] = {"index": 12, "tickets": 10}
	if not state.has("ring"): state["ring"] = {"dan": 1, "score": 1000, "index": 0, "counts": 5, "hasReward": 0}
	if not state.has("exam"): state["exam"] = {"currPass": 0, "bestPass": 0}
	if not state.has("newexam"): state["newexam"] = {"currPass": 0, "bestPass": 0}
	if not state.has("recInfo"): state["recInfo"] = {"idx": 0, "progress": 0}
	if not state.has("newRecInfo"): state["newRecInfo"] = {"idx": 0, "progress": 0, "rewardHero": false}
	if not state.has("mails"): state["mails"] = {"1": [], "2": []}
	if not state.has("itemList"): state["itemList"] = []
	if not state.has("adventure"): state["adventure"] = {"adv": [[]], "eadv": []}
	if not state.has("daily"): state["daily"] = {"day": 0, "lastClaim": ""}
	if not state.has("craneFreeBasic"): state["craneFreeBasic"] = 5
	if not state.has("craneFreeAdv"): state["craneFreeAdv"] = 1
	if not state.has("buildings") or not (state["buildings"] is Dictionary):
		state["buildings"] = {}
	for bid in [1, 2, 3, 5, 6, 7, 9, 10, 12, 14, 15, 16, 17]:
		var bk := str(bid)
		if not state["buildings"].has(bk) or not (state["buildings"][bk] is Dictionary):
			state["buildings"][bk] = {"lv": 1, "silverReady": true}
		elif not state["buildings"][bk].has("silverReady"):
			state["buildings"][bk]["silverReady"] = true
	# Free tries are refilled to their starting value once a day.
	var today := Time.get_date_string_from_system(); var fresh: bool = str(state.get("numDay", "")) != today
	state["numDay"] = today
	var vip_rows: Array = GameData._read_json_array("res://data/tables/Vip.json")
	var v_lv: int = clampi(int(state["player"].get("vipLv", 0)), 0, maxi(0, vip_rows.size() - 1))
	var v_times: PackedStringArray = str(vip_rows[v_lv].get("times", "1|3|1")).split("|") if not vip_rows.is_empty() else PackedStringArray(["1", "3", "1"])
	var ramen_init: int = int(v_times[1]) if v_times.size() > 1 else 3
	var exam_init: int = int(v_times[2]) if v_times.size() > 2 else 1
	var daily_inits: Dictionary = {"1": 5, "2": 5, "3": ramen_init, "4": 5, "5": 1, "7": 10, "9": exam_init, "11": 15, "12": 10, "14": 10, "15": 10, "16": exam_init}
	for bk in state["buildings"]:
		var b: Dictionary = state["buildings"][bk]
		var init: int = int(daily_inits.get(str(bk), 0))
		if not b.has("cd") or not (b["cd"] is Array): b["cd"] = [0, 0, 0, 0]
		if fresh or not b.has("num"): b["num"] = maxi(int(b.get("num", 0)), init)
	if not state.has("tiro") or not (state["tiro"] is Dictionary):
		var is_new_pl: bool = int(state["player"].get("lv", 1)) <= 1 and str(state["player"].get("name", "")).is_empty()
		state["tiro"] = {"done": not is_new_pl, "step": 1 if is_new_pl else 0}
	var pl: Dictionary = state["player"]
	if not pl.has("drawsCount"): pl["drawsCount"] = 0
	if not pl.has("drawsNewCount"): pl["drawsNewCount"] = int(state.get("craneGuarantee", 0))
	if not state.has("schoolFreeBasic"): state["schoolFreeBasic"] = 5
	if not state.has("summonFreeBasic"): state["summonFreeBasic"] = 5
	if not state.has("pendingStudySkill") or not (state["pendingStudySkill"] is Dictionary):
		state["pendingStudySkill"] = {}
	var sp_sync: int = int(state["player"].get("spoint", state.get("spoint", 1876)))
	state["player"]["spoint"] = sp_sync
	state["spoint"] = sp_sync
	var heros_n: Dictionary = state["roleData"].get("heros", {})
	for hk_n in heros_n.keys():
		var hh = heros_n[hk_n]
		if not (hh is Dictionary):
			continue
		if not (hh.get("props", null) is Array):
			hh["props"] = [0, 0, 0, 0]
		while hh["props"].size() < 4:
			hh["props"].append(0)
		if not (hh.get("sstar", null) is Dictionary):
			hh["sstar"] = {}
		if hh.has("skillLv") and hh["skillLv"] is Dictionary:
			for old_k in hh["skillLv"].keys():
				var new_k: String = str(old_k).replace("_", "-")
				var old_lv: int = maxi(1, int(hh["skillLv"][old_k]))
				if not hh["sstar"].has(new_k) and old_lv > 1:
					hh["sstar"][new_k] = old_lv - 1
		if hh.get("equip", null) is Array:
			for eq_n in hh["equip"]:
				if eq_n is Dictionary:
					if not (eq_n.get("props", null) is Array): eq_n["props"] = []
					if not (eq_n.get("refineProps", null) is Array): eq_n["refineProps"] = []
	for it_n in state["itemList"]:
		if it_n is Dictionary and int(it_n.get("c", 2)) <= 1:
			if not (it_n.get("props", null) is Array): it_n["props"] = []
			if not (it_n.get("refineProps", null) is Array): it_n["refineProps"] = []
	# Base events (NewGift id < 200: 30 Level Packages + 10 Hot Events), Daily Sign-In & 7-Day Login
	var gs: Dictionary = pl.get_or_add("giftStatus", {})
	var gv: Dictionary = pl.get_or_add("giftValue", {})
	for grow in GameData._read_json_array("res://data/tables/NewGift.json"):
		var gid: int = int(grow.get("id", 0))
		if gid > 0 and gid < 200 and not gs.has(str(gid)):
			gs[str(gid)] = 0
	if not pl.has("days"):
		pl["days"] = 1
	if fresh or not pl.has("dr"):
		pl["dr"] = 1
	if not pl.has("loginDays"):
		pl["loginDays"] = 1
	elif fresh:
		pl["loginDays"] = mini(7, int(pl["loginDays"]) + 1)
	for lid in range(50, 57):
		gv[str(lid)] = maxi(int(gv.get(str(lid), 0)), int(pl["loginDays"]))
	sync_vip_mails()
	_last_saved_gold = int(pl.get("gold", 0))

func _track_gold_spent() -> void:
	var pl: Dictionary = state.get("player", {})
	if pl.is_empty():
		return
	var cur_gold: int = int(pl.get("gold", 0))
	if _last_saved_gold >= 0 and cur_gold < _last_saved_gold:
		record_gold_spent(_last_saved_gold - cur_gold)
	_last_saved_gold = cur_gold

func record_gold_spent(amt: int) -> void:
	if amt <= 0:
		return
	var pl: Dictionary = get_player()
	var gv: Dictionary = pl.get_or_add("giftValue", {})
	for gid in range(43, 50):
		gv[str(gid)] = int(gv.get(str(gid), 0)) + amt

func sync_vip_mails() -> int:
	var pl: Dictionary = get_player()
	if pl.is_empty():
		return 0
	var vip_lv: int = int(pl.get("vipLv", 0))
	if vip_lv <= 0:
		return 0
	var vips: Array = GameData._read_json_array("res://data/tables/Vip.json")
	var sent: Dictionary = pl.get_or_add("vipMailSent", {})
	var added: int = 0
	for lv in range(1, mini(vip_lv + 1, vips.size())):
		var key: String = str(lv)
		if sent.has(key):
			continue
		var rew_str: String = str(vips[lv].get("reward", "")).strip_edges()
		sent[key] = true
		if rew_str.is_empty():
			continue
		var w: Dictionary = {}
		for r in Pages.rewards(rew_str):
			var rk: String = str(r[0])
			w[rk] = int(w.get(rk, 0)) + int(r[1])
		if not w.is_empty():
			push_mail("VIP %d Reward" % lv, "Congratulations on reaching VIP %d! Claim your VIP %d rewards below." % [lv, lv], w, false)
			added += 1
	if added > 0:
		save()
	return added

func _write_json(path: String, data: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))
		f.close()

func save() -> void:
	if state.is_empty():
		return
	_track_gold_spent()
	_save_pending = false
	_save_timer = 0.0
	rev += 1
	state["lastSavedAt"] = int(Time.get_unix_time_from_system() * 1000.0)
	_write_json(_slot_path(active_slot), state)

func save_deferred() -> void:
	if state.is_empty():
		return
	_track_gold_spent()
	rev += 1
	state["lastSavedAt"] = int(Time.get_unix_time_from_system() * 1000.0)
	_save_pending = true
	_save_timer = 0.35

func flush_save() -> void:
	if not _save_pending or state.is_empty():
		return
	_track_gold_spent()
	_save_pending = false
	_save_timer = 0.0
	_write_json(_slot_path(active_slot), state)

func get_player() -> Dictionary: return state.get("player", {})
func get_heros() -> Dictionary: return state.get("roleData", {}).get("heros", {})
func get_deploy_keys() -> Array: return state.get("roleData", {}).get("mars", [])
func get_aid_keys() -> Array: return state.get("roleData", {}).get("aids", [])
func get_ring_keys() -> Array: return state.get("roleData", {}).get("rings", [])
func get_items() -> Array: return state.get("itemList", [])

func get_spoint() -> int:
	return int(get_player().get("spoint", state.get("spoint", 0)))

func add_spoint(delta: int) -> int:
	var nxt: int = maxi(0, get_spoint() + delta)
	get_player()["spoint"] = nxt
	state["spoint"] = nxt
	return nxt

func get_costume_stat_pcts(hero: Dictionary = {}) -> Dictionary:
	var owned: Dictionary = state.get("costume", {})
	var pcts: Dictionary = {"att": 0.0, "def": 0.0, "hp": 0.0, "agi": 0.0}
	for cid_s in owned.keys():
		var cid: int = int(cid_s)
		var cm: Dictionary = GameData.costumes.get(cid, {})
		if cm.is_empty():
			continue
		var clv: float = float(maxi(0, int(owned[cid_s].get("lv", 1)) - 1))
		for st in ["att", "def", "hp", "agi"]:
			pcts[st] = float(pcts[st]) + float(cm.get(st, 0)) + float(cm.get(st + "up", 0)) * clv
	var eq_cid: int = int(hero.get("costume", 0)) if not hero.is_empty() else 0
	if eq_cid > 0 and GameData.costumes.has(eq_cid):
		var eq_cm: Dictionary = GameData.costumes[eq_cid]
		var eq_entry = owned.get(str(eq_cid), {})
		var eq_clv: float = float(maxi(0, int(eq_entry.get("lv", 1)) - 1)) if eq_entry is Dictionary else 0.0
		for st in ["att", "def", "hp", "agi"]:
			pcts[st] = float(pcts[st]) + float(eq_cm.get(st, 0)) + float(eq_cm.get(st + "up", 0)) * eq_clv
	return pcts

func get_costume_stat_mults(hero: Dictionary = {}) -> Dictionary:
	var pcts: Dictionary = get_costume_stat_pcts(hero)
	return {
		"att": 1.0 + float(pcts["att"]) / 100.0,
		"def": 1.0 + float(pcts["def"]) / 100.0,
		"hp": 1.0 + float(pcts["hp"]) / 100.0,
		"agi": 1.0 + float(pcts["agi"]) / 100.0,
	}

func get_costume_bonus_mult() -> float:
	var m: Dictionary = get_costume_stat_mults()
	return (float(m["att"]) + float(m["def"]) + float(m["hp"]) + float(m["agi"])) * 0.25

func get_deploy_stat_bonuses() -> Dictionary:
	var links: Dictionary = get_aid_chakra_bonuses()
	var counts: Array = links.get("counts", [0, 0, 0, 0])
	var aid_inc: Array = GameData.get_const_int_array("AID_INC", [10, 10, 50, 10])
	var att_flat: int = int(counts[0]) * int(aid_inc[0])
	var def_flat: int = int(counts[1]) * int(aid_inc[1])
	var hp_flat: int = int(counts[2]) * int(aid_inc[2])
	var agi_flat: int = int(counts[3]) * int(aid_inc[3])
	var att_pct: float = 1.0
	var def_pct: float = 1.0
	var hp_pct: float = 1.0
	var agi_pct: float = 1.0
	var combo_skills: Array = []

	var rx := RegEx.new()
	rx.compile("alter\\(([^)]*)\\)")
	for rg in get_active_combos():
		var csid: int = int(rg.get("skill", 0))
		if csid > 0 and GameData.skills.has(csid) and not combo_skills.has(csid):
			combo_skills.append(csid)
		var alter_s: String = str(rg.get("alterSelf", ""))
		if not alter_s.is_empty():
			for m in rx.search_all(alter_s):
				var params: Dictionary = {}
				for kv in m.get_string(1).split(","):
					var eq_i: int = kv.find("=")
					if eq_i >= 0:
						params[kv.substr(0, eq_i).strip_edges()] = kv.substr(eq_i + 1).strip_edges()
				var t: int = int(params.get("type", 0))
				var r_parts: PackedStringArray = str(params.get("ratios", "")).split(";")
				var val: float = float(r_parts[r_parts.size() - 1]) if r_parts.size() > 0 and r_parts[r_parts.size() - 1].is_valid_float() else 0.0
				if t == 11 and val > 100.0: att_pct *= val / 100.0
				elif t == 12 and val > 100.0: def_pct *= val / 100.0
				elif t == 14 and val > 100.0: agi_pct *= val / 100.0
				elif t == 3 and val < 0.0: hp_pct *= 1.0 + absf(val) / 100.0

	return {
		"attFlat": att_flat, "defFlat": def_flat, "hpFlat": hp_flat, "agiFlat": agi_flat,
		"attPct": att_pct, "defPct": def_pct, "hpPct": hp_pct, "agiPct": agi_pct,
		"comboSkills": combo_skills
	}

## RoleData.getPower: role + equipment stats with the costume percentages.
func hero_power(hero) -> int:
	if not (hero is Dictionary) or hero.is_empty(): return 0
	var r := GameData.get_role(int(hero.get("id", 0)))
	var k := (1.0 + 0.1 * float(hero.get("lv", 1))) * (1.0 + GameData.get_const_float("PER_LV_INC", 0.1) * float(maxi(0, int(hero.get("qlv", 0))) + maxi(0, int(hero.get("slv", 0)))))
	var total := 0.0
	var cpcts: Dictionary = get_costume_stat_pcts(hero)
	for st in ["att", "def", "hp", "agi"]:
		var n := roundf(k * float(r.get(st, 0)))
		for e in hero.get("equip", []):
			if e is Dictionary and int(e.get("id", 0)) > 0: n += float(GameData.calc_equip_stats(e)[st])
		var pct: float = float(cpcts.get(st, 0.0))
		total += n * (1.0 + pct / 100.0) / (10.0 if st == "hp" else 1.0)
	return int(total)

## RoleData.getAllPower: three heroes + support-grid links + combo percentages. `keys` empty = deployed team.
func get_total_cp(keys: Array = []) -> int:
	var total := 0.0
	for hk in (keys if not keys.is_empty() else get_deploy_keys()):
		if hk != null: total += hero_power(get_heros().get(GameData.hkey(hk)))
	if total == 0.0: return 0
	var counts: Array = get_aid_chakra_bonuses().get("counts", [0, 0, 0, 0])
	var inc: Array = GameData.get_const_int_array("AID_INC", [10, 10, 50, 10])
	for i in range(4): total += float(counts[i]) * float(inc[i]) / (10.0 if i == 2 else 1.0)
	var pct := 0.0
	for g in get_active_combos():
		for t in str(g.get("alterSelf", "")).split("|", false):
			var c := t.find(")"); var b := t.rfind(";")
			if b > 0: pct += float(int(t.substr(b + 1, c - b - 1))) / 100.0
			else: b = t.rfind("="); pct += absf(float(int(t.substr(b + 1, c - b - 1))))
	return int(total * (1.0 + pct / 100.0))

func recharge_gold(amount: int) -> void:
	get_player()["gold"] = int(get_player().get("gold", 0)) + amount
	save()

func buy_stamina() -> bool:
	var pl := get_player()
	if int(pl.get("gold", 0)) < 250: return false
	pl["gold"] = int(pl["gold"]) - 250
	pl["energy"] = int(pl.get("energy", 0)) + 500
	save()
	return true

func add_player_exp(amt: int, emit_popup: bool = true) -> Dictionary:
	var pl := get_player()
	var old_lv: int = maxi(1, int(pl.get("lv", 1)))
	var old_energy: int = int(pl.get("energy", 0))
	var lv: int = old_lv
	var exp_val: int = maxi(0, int(pl.get("exp", 0)) + amt)
	var max_lv: int = maxi(1, GameData.levels.size() - 1)
	while lv < max_lv:
		var need: int = GameData.get_village_exp_req(lv)
		if need <= 0 or exp_val < need:
			break
		exp_val -= need
		lv += 1
		pl["energy"] = int(pl.get("energy", 0)) + lv
	pl["exp"] = exp_val
	pl["lv"] = lv
	var info := {
		"leveled_up": lv > old_lv,
		"old_lv": old_lv,
		"new_lv": lv,
		"old_energy": old_energy,
		"new_energy": int(pl.get("energy", 0)),
		"exp": exp_val,
		"req": GameData.get_village_exp_req(lv)
	}
	if bool(info["leveled_up"]) and emit_popup:
		village_leveled_up.emit(info)
	return info

func add_hero_exp(hero_key: String, exp_amt: int) -> Dictionary:
	var h = get_heros().get(hero_key, null)
	if not (h is Dictionary):
		return {"ok": false, "leveled_up": false}
	var max_lv: int = clampi(int(get_player().get("lv", 1)), 1, maxi(1, GameData.levels.size() - 1))
	var old_lv: int = maxi(1, int(h.get("lv", 1)))
	var lv: int = old_lv
	var rxp: int = maxi(0, int(h.get("rxp", 0)) + exp_amt)
	while lv < max_lv:
		var need: int = GameData.get_hero_exp_req(lv)
		if need <= 0 or rxp < need:
			break
		rxp -= need
		lv += 1
	if lv >= max_lv:
		var cap_rxp: int = GameData.get_hero_exp_req(lv)
		if cap_rxp > 0 and rxp > cap_rxp:
			rxp = cap_rxp
	h["lv"] = lv
	h["rxp"] = rxp
	save()
	return {
		"ok": true,
		"hero_key": hero_key,
		"old_lv": old_lv,
		"new_lv": lv,
		"rxp": rxp,
		"req": GameData.get_hero_exp_req(lv),
		"leveled_up": lv > old_lv,
		"capped": lv >= max_lv
	}

func grant_team_battle_exp(rxp_amt: int) -> Array:
	var heros: Dictionary = get_heros()
	var ups: Array = []
	for hk in get_deploy_keys():
		if hk == null:
			continue
		var ks: String = GameData.hkey(hk)
		var h = heros.get(ks, null)
		if not (h is Dictionary):
			continue
		var res: Dictionary = add_hero_exp(ks, rxp_amt)
		if bool(res.get("leveled_up", false)):
			var rr: Dictionary = GameData.get_role(int(h.get("id", 17)))
			ups.append({"name": str(rr.get("alt", "Ninja")), "old_lv": int(res["old_lv"]), "new_lv": int(res["new_lv"])})
	return ups

func use_exp_item_on_hero(hero_key: String, item_id: int, qty: int = 1) -> Dictionary:
	var h = get_heros().get(hero_key, null)
	if not (h is Dictionary):
		return {"ok": false, "msg": "Ninja not found!"}
	var v_lv: int = maxi(1, int(get_player().get("lv", 1)))
	var cur_lv: int = maxi(1, int(h.get("lv", 1)))
	var cap_rxp: int = GameData.get_hero_exp_req(cur_lv)
	if cur_lv >= v_lv and int(h.get("rxp", 0)) >= cap_rxp:
		return {"ok": false, "msg": "Already at Village Lv.%d cap!" % v_lv}
	var have: int = get_item_qty(item_id)
	var use_n: int = clampi(qty, 1, maxi(1, have))
	if have < use_n:
		return {"ok": false, "msg": "Not enough EXP items!"}
	var exp_each: int = GameData.get_item_exp_value(item_id)
	if not consume_item(item_id, use_n):
		return {"ok": false, "msg": "Failed to consume item!"}
	var gain: int = exp_each * use_n
	var res: Dictionary = add_hero_exp(hero_key, gain)
	var nm: String = str(GameData.get_role(int(h.get("id", 17))).get("alt", "Ninja"))
	var msg: String = "%s +%d EXP (Lv.%d -> Lv.%d)!" % [nm, gain, int(res["old_lv"]), int(res["new_lv"])] if bool(res["leveled_up"]) else "%s +%d EXP!" % [nm, gain]
	res["exp_gained"] = gain
	res["msg"] = msg
	return res

func get_item_qty(item_id: int) -> int:
	var total := 0
	for it in get_items():
		if int(it.get("id", 0)) == item_id:
			total += int(it.get("s", 1))
	return total

func consume_item(item_id: int, qty: int) -> bool:
	if get_item_qty(item_id) < qty:
		return false
	var remain := qty
	var list := get_items()
	for i in range(list.size() - 1, -1, -1):
		if int(list[i].get("id", 0)) != item_id:
			continue
		var have := int(list[i].get("s", 1))
		if have <= remain:
			remain -= have
			list.remove_at(i)
		else:
			list[i]["s"] = have - remain
			remain = 0
		if remain <= 0:
			break
	save()
	return true

## First unused place of a bag (1 equipment, 2 items, 3 materials).
func free_idx(c: int, from := 0) -> int:
	var used := {}
	for it in get_items(): if it is Dictionary and int(it.get("c", 2)) == c: used[int(it.get("idx", -1))] = true
	while used.has(from): from += 1
	return from

func get_bag_open_slots(c: int) -> int:
	var inv_d: Dictionary = state.get("inventory", {})
	return maxi(80, int(inv_d.get("slot%d" % c, 80)))

func get_bag_used_slots(c: int) -> int:
	var cnt: int = 0
	for it in get_items():
		if it is Dictionary and int(it.get("c", 2)) == c:
			cnt += 1
	return cnt

func has_bag_space_for(item_id: int) -> bool:
	var is_acc: bool = GameData.accessories.has(item_id)
	var cat: int = 1 if is_acc else (3 if GameData.materials.has(item_id) else 2)
	if not is_acc:
		for it in get_items():
			if it is Dictionary and int(it.get("c", 2)) == cat and int(it.get("id", 0)) == item_id:
				return true
	return get_bag_used_slots(cat) < get_bag_open_slots(cat)

var bag_sort_mode: int = 0 # 0=Grade, 1=Level, 2=Part, 3=Name

func compare_bag_items(a: Dictionary, b: Dictionary, mode: int = -1) -> bool:
	var m: int = bag_sort_mode if mode < 0 else mode
	var x: Dictionary = GameData.get_item(int(a.get("id", 0)))
	var y: Dictionary = GameData.get_item(int(b.get("id", 0)))
	var qa: int = int(x.get("quality", 0)); var qb: int = int(y.get("quality", 0))
	var la: int = int(a.get("lv", 0)); var lb: int = int(b.get("lv", 0))
	var ca: int = int(x.get("category", 0)); var cb: int = int(y.get("category", 0))
	match m:
		1: # Level high->low
			if la != lb: return la > lb
			if qa != qb: return qa > qb
			if ca != cb: return ca < cb
		2: # Part (weapon/head/armor/boots)
			if ca != cb: return ca < cb
			if qa != qb: return qa > qb
			if la != lb: return la > lb
		3: # Name A->Z
			var na: String = str(x.get("alt", ""))
			var nb: String = str(y.get("alt", ""))
			var cmp: int = na.naturalnocasecmp_to(nb)
			if cmp != 0: return cmp < 0
			if qa != qb: return qa > qb
			if la != lb: return la > lb
		_: # Grade UR->D
			if qa != qb: return qa > qb
			if la != lb: return la > lb
			if ca != cb: return ca < cb
	return int(a.get("id", 0)) < int(b.get("id", 0))

func tidy_bag(c: int = 1, mode: int = -1) -> void:
	if mode >= 0:
		bag_sort_mode = mode % 4
	var bucket: Array = []
	for it in get_items():
		if it is Dictionary and int(it.get("c", 2)) == c:
			bucket.append(it)
	bucket.sort_custom(func(a, b): return compare_bag_items(a, b, bag_sort_mode))
	for i in range(bucket.size()):
		bucket[i]["idx"] = i
	save()

func add_item(item_id: int, qty: int) -> Dictionary:
	var list := get_items()
	var n: int = maxi(1, qty)
	var is_acc := GameData.accessories.has(item_id)
	var cat := 1 if is_acc else (3 if GameData.materials.has(item_id) else 2)
	if not is_acc:
		for it in list:
			if it is Dictionary and int(it.get("c", 2)) == cat and int(it.get("id", 0)) == item_id:
				it["s"] = int(it.get("s", 0)) + n
				save()
				return it
		var entry := {"c": cat, "idx": free_idx(cat), "id": item_id, "s": n}
		list.append(entry)
		state["itemList"] = list
		save()
		return entry
	var last_entry: Dictionary = {}
	for _i in range(n):
		var entry := {"c": 1, "idx": free_idx(1), "id": item_id, "lv": 0, "props": [], "refineProps": []}
		list.append(entry)
		last_entry = entry
	state["itemList"] = list
	save()
	return last_entry

func buy_shop_item(entry: Dictionary) -> bool:
	var pl := get_player()
	var cost := int(entry.get("gold", 0))
	if int(pl.get("gold", 0)) < cost: return false
	pl["gold"] = int(pl["gold"]) - cost
	add_item(int(entry["id"]), int(entry["num"]))
	save()
	return true

# === DEPLOY & HEROES ===
func set_deploy_slot(slot_idx: int, hero_key: String) -> void:
	var mars: Array = state["roleData"]["mars"]
	var aids: Array = state["roleData"]["aids"]
	while mars.size() <= slot_idx:
		mars.append(null)
	while aids.size() < 15:
		aids.append(null)
	var hk_int := int(hero_key)
	var old_hk = mars[slot_idx]
	var prev_mars_idx := -1
	for i in range(mars.size()):
		if mars[i] != null and int(mars[i]) == hk_int:
			prev_mars_idx = i
			break
	if prev_mars_idx >= 0 and prev_mars_idx != slot_idx:
		mars[prev_mars_idx] = old_hk
		aids[6 + prev_mars_idx] = old_hk
	# Ensure hero is never duplicated in non-main Aid slots
	for ai in range(aids.size()):
		if ai >= 6 and ai <= 8:
			continue
		if aids[ai] != null and int(aids[ai]) == hk_int:
			aids[ai] = null
	mars[slot_idx] = hk_int
	aids[6 + slot_idx] = hk_int
	save()

func set_aid_slot(slot_idx: int, hero_key: String) -> void:
	var aids: Array = state["roleData"]["aids"]
	while aids.size() < 15:
		aids.append(null)
	if slot_idx < 0 or slot_idx >= 15 or (slot_idx >= 6 and slot_idx <= 8):
		return
	if hero_key.is_empty():
		aids[slot_idx] = null
		save()
		return
	var hk_int := int(hero_key)
	# Disallow placing a ninja already deployed in main team into an Aid slot
	for mk in get_deploy_keys():
		if mk != null and int(mk) == hk_int:
			return
	# Move hero out of any other Aid slot so each ninja appears at most once
	for ai in range(aids.size()):
		if ai >= 6 and ai <= 8:
			continue
		if aids[ai] != null and int(aids[ai]) == hk_int:
			aids[ai] = null
	aids[slot_idx] = hk_int
	save()

func get_effective_aid_grid() -> Array:
	var mars := get_deploy_keys()
	var aids := get_aid_keys()
	var mars_set := {}
	for mi in range(3):
		if mi < mars.size() and mars[mi] != null:
			mars_set[int(mars[mi])] = true
	var grid: Array = []
	grid.resize(15)
	for i in range(15):
		if i >= 6 and i <= 8:
			var mi := i - 6
			grid[i] = mars[mi] if mi < mars.size() else null
		else:
			var ak = aids[i] if i < aids.size() else null
			if ak != null and mars_set.has(int(ak)):
				grid[i] = null
			else:
				grid[i] = ak
	return grid

func get_aid_chakra_bonuses() -> Dictionary:
	var grid := get_effective_aid_grid()
	var heros := get_heros()
	var counts := [0, 0, 0, 0]
	var h_links: Array = []
	var v_links: Array = []
	var roles_grid: Array = []
	roles_grid.resize(15)
	for i in range(15):
		var hk = grid[i]
		var hh = heros.get(GameData.hkey(hk), null) if hk != null else null
		roles_grid[i] = GameData.get_role(int(hh.get("id", 0))) if hh is Dictionary else {}
	var wnum := 5
	var hnum := 3
	for c in range(15):
		var d: Dictionary = roles_grid[c]
		if d.is_empty():
			continue
		var r := int(c / wnum)
		var col := int(c % wnum)
		if col != wnum - 1:
			var g: Dictionary = roles_grid[c + 1]
			var dr := int(d.get("right", -1))
			if not g.is_empty() and dr >= 1 and dr <= 4 and dr == int(g.get("left", -1)):
				counts[dr - 1] += 1
				h_links.append({"r": r, "c": col, "color": dr})
		if r != hnum - 1:
			var b: Dictionary = roles_grid[c + wnum]
			var db := int(d.get("bottom", -1))
			if not b.is_empty() and db >= 1 and db <= 4 and db == int(b.get("top", -1)):
				counts[db - 1] += 1
				v_links.append({"r": r, "c": col, "color": db})
	var mults: Array = GameData.get_const_int_array("AID_INC", [10, 10, 50, 10])
	var bonuses := [counts[0] * mults[0], counts[1] * mults[1], counts[2] * mults[2], counts[3] * mults[3]]
	return {"counts": counts, "bonuses": bonuses, "h_links": h_links, "v_links": v_links}

func add_hero(role_id: int) -> String:
	var rd: Dictionary = state["roleData"]
	var next_key := int(state.get("nextHeroKey", 1000))
	while rd["heros"].has(str(next_key)):
		next_key += 1
	state["nextHeroKey"] = next_key + 1
	var r := GameData.get_role(role_id)
	var skill_ids: Array = []
	for tok in str(r.get("skill", "")).split("|"):
		var sid := int(tok)
		if sid > 0 and GameData.skills.has(sid):
			skill_ids.append(sid)
	var h := {
		"id": role_id, "lv": 1, "rxp": 0, "qlv": 0, "slv": 0, "pt": 0, "costume": 0,
		"skill": [skill_ids.slice(0, 3), [], []],
		"equip": [null, null, null, null]
	}
	rd["heros"][str(next_key)] = h
	gallery(h)
	save()
	return str(next_key)

## Ids of every ninja and skill the player has ever owned, for the gallery (StoreConst.haveRole / haveSkill of the web client).
func gallery(only = null) -> Dictionary:
	var out := {}
	for id in state.get_or_add("gallery", []): out[int(id)] = true
	for h in ([only] if only != null else get_heros().values()):
		if not h is Dictionary: continue
		out[int(h.get("id", 0))] = true
		for row in h.get("skill", []):
			if row is Array:
				for id in row: if id != null and int(id) > 0: out[int(id)] = true
	state["gallery"] = out.keys()
	return out

func level_up_hero(hero_key: String, delta: int = 1) -> bool:
	var h = get_heros().get(hero_key, null)
	if not (h is Dictionary): return false
	var max_lv: int = maxi(1, int(get_player().get("lv", 1)))
	var cur_lv: int = maxi(1, int(h.get("lv", 1)))
	if cur_lv >= max_lv: return false
	var actual_d: int = mini(delta, max_lv - cur_lv)
	var cost: int = 1000 * cur_lv * actual_d
	var pl := get_player()
	if int(pl.get("silver", 0)) < cost: return false
	pl["silver"] = int(pl["silver"]) - cost
	h["lv"] = cur_lv + actual_d
	h["rxp"] = 0
	save()
	return true

# === COSTUMES ===
func buy_costume(cid: int) -> String:
	if state["costume"].has(str(cid)): return "Already owned."
	var cost := GameData.get_costume_gold_price(cid)
	var pl := get_player()
	if int(pl.get("gold", 0)) < cost: return "Need %d Gold!" % cost
	pl["gold"] = int(pl["gold"]) - cost
	state["costume"][str(cid)] = {"lv": 1}
	save()
	return "OK"

func upgrade_costume(cid: int) -> String:
	if not state["costume"].has(str(cid)): return "Not owned."
	var lv := int(state["costume"][str(cid)].get("lv", 1))
	var cost := lv * 150
	var pl := get_player()
	if int(pl.get("gold", 0)) < cost: return "Need %d Gold!" % cost
	pl["gold"] = int(pl["gold"]) - cost
	state["costume"][str(cid)]["lv"] = lv + 1
	save_deferred()
	return "OK"

func equip_costume(hero_key: String, cid: int) -> void:
	var h = get_heros().get(hero_key, null)
	if h is Dictionary and state["costume"].has(str(cid)):
		h["costume"] = cid
		save()

func unequip_costume(hero_key: String) -> void:
	var h = get_heros().get(hero_key, null)
	if h is Dictionary:
		h["costume"] = 0
		save()

# === FORGE / WASH / REFINE / SYNTHESIZE ===
func _sync_equipped_mirror(item_dict: Dictionary) -> void:
	if not item_dict.has("hid"):
		return
	var hid_v: int = int(item_dict.get("hid", -1))
	var idx_v: int = int(item_dict.get("idx", -1))
	for it in get_items():
		if it is Dictionary and int(it.get("c", 2)) == 0 and int(it.get("hid", -2)) == hid_v and int(it.get("idx", -2)) == idx_v:
			it["lv"] = int(item_dict.get("lv", 0))
			it["props"] = item_dict.get("props", []).duplicate()
			it["refineProps"] = item_dict.get("refineProps", []).duplicate(true)
			break

func enhance_acc(item_dict: Dictionary, steps: int = 1) -> String:
	var acc: Dictionary = GameData.get_item(int(item_dict.get("id", 0)))
	var q: int = int(acc.get("quality", 1))
	var max_lv: int = mini(150, maxi(1, int(get_player().get("lv", 1))))
	var cur_lv: int = maxi(0, int(item_dict.get("lv", 0)))
	if cur_lv >= max_lv:
		return "Max Level reached (Village Lv.%d)!" % max_lv
	var target_cap: int = mini(max_lv, cur_lv + maxi(1, steps))
	var pl := get_player()
	var silver: int = int(pl.get("silver", 0))
	var affordable_lv: int = cur_lv
	var total_cost: int = 0
	for nxt in range(cur_lv + 1, target_cap + 1):
		var step_cost: int = GameData.get_enhance_silver_cost(nxt - 1, nxt, q)
		if total_cost + step_cost > silver:
			break
		total_cost += step_cost
		affordable_lv = nxt
	if affordable_lv <= cur_lv:
		var need_one: int = GameData.get_enhance_silver_cost(cur_lv, cur_lv + 1, q)
		return "Need %d Silver!" % need_one
	pl["silver"] = silver - total_cost
	item_dict["lv"] = affordable_lv
	_sync_equipped_mirror(item_dict)
	save()
	return "Enhanced +%d -> +%d (-%d Silver)!" % [cur_lv, affordable_lv, total_cost]

func wash_acc(item_dict: Dictionary) -> String:
	const ACCESSORY_PROPS := [[0, 3, 2, 1], [1, 2, 3, 0], [2, 0, 1, 3], [3, 1, 0, 2]]
	var acc: Dictionary = GameData.get_item(int(item_dict.get("id", 0)))
	var q: int = int(acc.get("quality", 1))
	var cat: int = clampi(int(acc.get("category", 0)), 0, 3)
	var props_raw = item_dict.get("props", [])
	var props: Array = []
	if props_raw is Array:
		for pv in props_raw:
			var pi: int = int(pv)
			if pi >= 0 and pi <= 3 and pi != cat and not props.has(pi):
				props.append(pi)
	if props.size() >= 3:
		return "All 3 Wash attributes already unlocked!"
	var cost_info: Dictionary = GameData.get_wash_stone_cost(q, props.size())
	var stone_id: int = int(cost_info["stone_id"])
	var need: int = int(cost_info["need"])
	var sname: String = str(cost_info["stone_name"])
	if not consume_item(stone_id, need):
		return "Need %dx %s!" % [need, sname]
	var order: Array = ACCESSORY_PROPS[cat]
	var new_prop: int = int(order[props.size() + 1])
	props.append(new_prop)
	item_dict["props"] = props
	_sync_equipped_mirror(item_dict)
	save()
	return "Unlocked %s attribute! (%d/3)" % [GameData.get_stat_label(new_prop), props.size()]

func roll_refine_acc_skill(item_dict: Dictionary, scroll_item_id: int) -> Dictionary:
	var generic_map := {
		5065: {"q": 2, "cost": 50000},
		5061: {"q": 3, "cost": 70000},
		5062: {"q": 4, "cost": 90000},
		5063: {"q": 5, "cost": 110000},
		5064: {"q": 6, "cost": 130000},
		5067: {"q": 7, "cost": 160000},
		5068: {"q": 8, "cost": 200000},
	}
	var scroll_meta: Dictionary = GameData.get_item(scroll_item_id)
	var have: int = get_item_qty(scroll_item_id)
	if have < 10:
		return {"ok": false, "msg": "Need 10x %s!" % str(scroll_meta.get("alt", "Scroll"))}
	var skill_id: int = 0
	var effect_pct: int = 5
	var silver_cost: int = 50000
	var meta_sid: int = int(scroll_meta.get("sid", 0))
	if meta_sid > 0 and GameData.skills.has(meta_sid) and int(GameData.skills[meta_sid].get("refine", 0)) == 1:
		var sk_m: Dictionary = GameData.skills[meta_sid]
		skill_id = meta_sid
		effect_pct = int(sk_m.get("refineplus", 5))
		silver_cost = int(sk_m.get("refinecost", 50000))
	else:
		var gspec: Dictionary = generic_map.get(scroll_item_id, {"q": 4, "cost": 90000})
		silver_cost = int(gspec["cost"])
		var target_q: int = int(gspec["q"])
		var all_ref: Array = []
		var q_ref: Array = []
		for sk_v in GameData.skills.values():
			if int(sk_v.get("refine", 0)) == 1:
				all_ref.append(sk_v)
				if int(sk_v.get("quality", 0)) == target_q:
					q_ref.append(sk_v)
		var pool: Array = q_ref if not q_ref.is_empty() else all_ref
		if not pool.is_empty():
			var pick: Dictionary = pool[randi() % pool.size()]
			skill_id = int(pick.get("id", 0))
			effect_pct = int(pick.get("refineplus", 5))
	if skill_id <= 0:
		return {"ok": false, "msg": "No refinable skill available!"}
	var pl := get_player()
	if int(pl.get("silver", 0)) < silver_cost:
		return {"ok": false, "msg": "Need %d Silver!" % silver_cost}
	if not consume_item(scroll_item_id, 10):
		return {"ok": false, "msg": "Failed to consume scrolls!"}
	pl["silver"] = int(pl.get("silver", 0)) - silver_cost
	save()
	var sk_obj: Dictionary = GameData.get_skill(skill_id)
	return {
		"ok": true,
		"id": skill_id,
		"effect": effect_pct,
		"skill_name": str(sk_obj.get("alt", "Skill #%d" % skill_id)),
		"quality": int(sk_obj.get("quality", 1)),
		"cost": silver_cost
	}

func apply_refine_acc_skill(item_dict: Dictionary, rolled: Dictionary) -> String:
	var sid: int = int(rolled.get("id", 0))
	var eff: int = int(rolled.get("effect", 5))
	item_dict["refineProps"] = [{"id": sid, "effect": eff}]
	_sync_equipped_mirror(item_dict)
	save()
	return "Saved Refine: %s +%d%%!" % [str(rolled.get("skill_name", "Skill")), eff]

func synthesize_formula(formula_row: Dictionary) -> String:
	var costs_str := str(formula_row.get("cost", ""))
	var rx := RegEx.new()
	rx.compile("<([^|>]+)\\|(\\d+)>")
	var reqs: Array = []
	for m in rx.search_all(costs_str):
		reqs.append({"k": m.get_string(1), "v": int(m.get_string(2))})
	for req in reqs:
		var k := str(req["k"])
		var v := int(req["v"])
		if k == "silver" and int(get_player().get("silver", 0)) < v: return "Need %d Silver!" % v
		elif k == "gold" and int(get_player().get("gold", 0)) < v: return "Need %d Gold!" % v
		elif k.is_valid_int() and get_item_qty(int(k)) < v:
			return "Need %dx %s!" % [v, str(GameData.get_item(int(k)).get("alt", k))]
	for req in reqs:
		var k := str(req["k"])
		var v := int(req["v"])
		if k == "silver": get_player()["silver"] -= v
		elif k == "gold": get_player()["gold"] -= v
		elif k.is_valid_int(): consume_item(int(k), v)
	var prod := int(formula_row.get("product", 0))
	if GameData.roles.has(prod):
		add_hero(prod)
		return "Synthesized Ninja: %s!" % str(GameData.get_role(prod).get("alt", prod))
	add_item(prod, 1)
	return "Synthesized: %s!" % str(GameData.get_item(prod).get("alt", prod))

# === LAB: MULTI-SELECT SOUL FUSION & SKILL TRANSFER ===
func _get_pt_up_val(role_q: int, slv: int) -> int:
	var next_slv: int = slv + 1
	var q: int = mini(7, role_q + int(next_slv / 5))
	var qref: Dictionary = GameData.quality_refs.get(q, {})
	var parts: PackedStringArray = str(qref.get("upVals", "0")).split("|")
	var idx: int = next_slv % 5
	if idx < parts.size() and parts[idx].strip_edges().is_valid_int():
		return int(parts[idx].strip_edges())
	return 50

func _calc_whole_star_point(hero: Dictionary) -> int:
	var role: Dictionary = GameData.get_role(int(hero.get("id", 17)))
	var base_q: int = maxi(1, int(role.get("quality", 1)))
	var slv: int = maxi(0, int(hero.get("slv", 0)))
	var qlv: int = maxi(0, int(hero.get("qlv", 0)))
	var base_ref: Dictionary = GameData.quality_refs.get(base_q, {})
	var base_pts: PackedStringArray = str(base_ref.get("points", "1")).split("|")
	var q_bonus: int = qlv * (int(base_pts[0]) if base_pts.size() > 0 else 1)
	var eff_q: int = mini(8, base_q + int(slv / 5))
	var eff_ref: Dictionary = GameData.quality_refs.get(eff_q, base_ref)
	var eff_pts: PackedStringArray = str(eff_ref.get("points", "1")).split("|")
	var idx: int = slv % 5
	var e_val: int = int(eff_pts[idx]) if idx < eff_pts.size() else 1
	return e_val + q_bonus

func _get_max_qlv(quality: int) -> int:
	var arr: Array = GameData.get_const_int_array("MAX_QUALITY_LV", [20, 20, 20, 25, 25, 30, 30, 30])
	var idx: int = clampi(quality - 1, 0, arr.size() - 1)
	return int(arr[idx])

func multi_soul_fusion(target_key: String, fodder_keys: Array) -> String:
	var heros := get_heros()
	var target = heros.get(target_key, null)
	if not (target is Dictionary) or fodder_keys.is_empty():
		return "Select a target & fodder ninjas!"
	var t_q: int = maxi(1, int(GameData.get_role(int(target.get("id", 17))).get("quality", 1)))
	var max_qlv: int = _get_max_qlv(t_q)
	var add_qlv: int = 0
	var add_pt: int = 0
	for fk in fodder_keys:
		if str(fk) == target_key: continue
		var fh = heros.get(str(fk), null)
		if fh is Dictionary:
			add_qlv += int(fh.get("qlv", 0)) + 1
			add_pt += maxi(1, _calc_whole_star_point(fh))
			heros.erase(str(fk))
	target["qlv"] = mini(max_qlv, int(target.get("qlv", 0)) + add_qlv)
	target["pt"] = int(target.get("pt", 0)) + add_pt
	var max_slv: int = maxi(4, (8 - t_q) * 5 + 4)
	while int(target.get("slv", 0)) < max_slv:
		var need_pt: int = _get_pt_up_val(t_q, int(target.get("slv", 0)))
		if need_pt <= 0 or int(target["pt"]) < need_pt:
			break
		target["pt"] = int(target["pt"]) - need_pt
		target["slv"] = int(target.get("slv", 0)) + 1
	save()
	return "Fused +%d Qlv (max %d) & +%d Star Pts!" % [add_qlv, max_qlv, add_pt]

# === NINJUTSU SCHOOL: SCROLL -> TIER-MATCHED JUTSU ===
func study_skill_scroll(hero_key: String, scroll_id: int) -> String:
	var h = get_heros().get(hero_key, null)
	if not (h is Dictionary): return "Invalid ninja!"
	var meta := GameData.get_item(scroll_id)
	var need := maxi(1, int(meta.get("snum", 10)))
	if not consume_item(scroll_id, need):
		return "Need %dx %s!" % [need, str(meta.get("alt", "Scroll"))]
	var sid := int(meta.get("sid", 0))
	if sid == 0 or not GameData.skills.has(sid):
		var q := int(meta.get("quality", 2))
		var pool: Array = []
		for sk in GameData.skills.values():
			if int(sk.get("type", 0)) == 0 and int(sk.get("quality", 0)) == q:
				pool.append(int(sk["id"]))
		if pool.is_empty():
			sid = 1125
		else:
			sid = int(pool[randi() % pool.size()])
	if not (h.get("skill", null) is Array) or h["skill"].size() < 3:
		h["skill"] = [[], [], []]
	h["skill"][0].append(sid)
	save()
	return "Learned: %s!" % str(GameData.get_skill(sid).get("alt", "Skill #%d" % sid))

# === WAREHOUSE: OPEN CHESTS ===
func open_chest(item_id: int, count: int = 1) -> String:
	if not consume_item(item_id, count):
		return "Not enough boxes!"
	var rewards := {}
	for _i in range(count):
		var pool := [6011, 6016, 6017, 6020, 6021, 6022, 6023, 6024, 6025, 6026, 5062, 5063, 5064]
		if item_id == 5428: pool = [6023, 6024, 6025, 6026]
		elif item_id == 5421: pool = [6000, 6001, 6003, 6004, 6012, 6013]
		elif item_id == 5422: pool = [6001, 6005, 6006, 6016, 6017, 5062]
		var pick_id := int(pool[randi() % pool.size()])
		rewards[pick_id] = int(rewards.get(pick_id, 0)) + 1
		add_item(pick_id, 1)
	var parts: Array = []
	for k in rewards.keys():
		parts.append("%dx %s" % [int(rewards[k]), str(GameData.get_item(int(k)).get("alt", str(k)))])
	save()
	return "Opened %dx: %s" % [count, ", ".join(parts)]

# === SPECIAL CLAW CRANE ===
## Free tries and cooldown of the Ninja Hut boxes: 0 basic (5 a day, 5 min apart), 1 advanced (one every 24 h).
func claw_state(kind: int) -> Dictionary:
	var bs: Dictionary = state.get_or_add("buildings", {})
	var b: Dictionary = bs.get_or_add("1", {"lv": 1, "silverReady": true, "cd": [0, 0, 0, 0], "num": 5})
	if not b.has("cd") or not (b["cd"] is Array):
		b["cd"] = [0, 0, 0, 0]
	while (b["cd"] as Array).size() < 4: (b["cd"] as Array).append(0)
	var wait := maxi(0, int(float(b["cd"][kind + 1]) - Time.get_unix_time_from_system()))
	var num := int(b.get("num", 0)) if kind == 0 else 1
	return {"num": num, "max": maxi(num, 5) if kind == 0 else 1, "wait": wait, "free": kind < 2 and wait == 0 and num > 0}

## Authentic gacha tier weights (out of 10,000 = 100.00%, matching Catchninja.json high-tier rates)
const GACHA_RATES_BASIC := {1: 4500, 2: 3500, 3: 1500, 4: 400, 5: 100}
const GACHA_RATES_ADV := {3: 4000, 4: 3200, 5: 1640, 6: 900, 7: 200, 8: 60}
const GACHA_RATES_ADV_GUARANTEE_A := {4: 4000, 5: 4840, 6: 900, 7: 200, 8: 60}
const GACHA_RATES_SPECIAL := {5: 8840, 6: 900, 7: 200, 8: 60}
## Progressive UR weight (out of 10,000) by building level 1..10: 0.06% at Lv.1 -> 0.60% at Lv.10 (+0.06%/lv)
const GACHA_UR_WEIGHT_BY_LV := [6, 12, 18, 24, 30, 36, 42, 48, 54, 60]

func get_ur_rate_weight_for_lv(lv: int) -> int:
	return int(GACHA_UR_WEIGHT_BY_LV[clampi(lv, 1, 10) - 1])

func get_ur_rate_pct(bid: int, lv_override: int = -1) -> float:
	var lv: int = lv_override if lv_override > 0 else get_building_lv(bid)
	return float(get_ur_rate_weight_for_lv(lv)) / 100.0

func get_scaled_gacha_rates(base_rates: Dictionary, bid: int) -> Dictionary:
	var out: Dictionary = base_rates.duplicate()
	if not out.has(8):
		return out
	var base_ur: int = int(out[8])
	var ur_w: int = get_ur_rate_weight_for_lv(get_building_lv(bid))
	var delta: int = base_ur - ur_w
	out[8] = ur_w
	var keys: Array = out.keys()
	keys.sort()
	var min_k: int = int(keys[0])
	out[min_k] = int(out[min_k]) + delta
	return out

func _roll_gacha_tier(weights: Dictionary) -> int:
	var total: int = 0
	var keys: Array = weights.keys()
	keys.sort()
	for k in keys:
		total += int(weights[k])
	if total <= 0:
		return 1
	var r: int = randi() % total
	var acc: int = 0
	for k in keys:
		acc += int(weights[k])
		if r < acc:
			return int(k)
	return int(keys[keys.size() - 1])

func _pick_role_of_tier(tier: int) -> int:
	var pool: Array = GameData.roles.values().filter(func(r): return int(r.get("quality", 1)) == tier and int(r.get("gacha", 1)) == 1)
	if pool.is_empty():
		pool = GameData.roles.values().filter(func(r): return int(r.get("quality", 1)) == tier)
	if pool.is_empty():
		pool = GameData.roles.values()
	var pick: Dictionary = pool[randi() % pool.size()]
	return int(pick.get("id", 17))

## Authentic Catchninja.json / Text.json gacha rules. kind 0 basic, 1 advanced, 2 ten, 5 fifty, 50 guaranteed UR claim. Returns role ids ([] = cannot pay).
func raffle(special: bool, kind: int, rid := 0) -> Array:
	var pl := get_player(); var ck := "drawsNewCount" if special else "drawsCount"
	var ids: Array = []
	if kind == 50:
		if int(pl.get(ck, 0)) < 50: return []
		ids = [rid if (special and rid > 0) else _pick_role_of_tier(8)]
		pl[ck] = int(pl[ck]) - 50
	else:
		var st := claw_state(kind) if not special and kind < 2 else {"free": false}
		var cur := "silver" if kind == 0 else "gold"; var cost: int = {0: 30000, 1: 298, 2: 2980, 5: 14900}[kind]
		if bool(st["free"]):
			var b: Dictionary = state["buildings"]["1"]; b["cd"][kind + 1] = Time.get_unix_time_from_system() + (300 if kind == 0 else 86400)
			if kind == 0: b["num"] = int(b["num"]) - 1
		elif int(pl.get(cur, 0)) < cost: return []
		else: pl[cur] = int(pl[cur]) - cost
		var n: int = {2: 10, 5: 50}.get(kind, 1)
		var adv_rates: Dictionary = get_scaled_gacha_rates(GACHA_RATES_ADV, 1)
		var adv_gua_rates: Dictionary = get_scaled_gacha_rates(GACHA_RATES_ADV_GUARANTEE_A, 1)
		var sp_rates: Dictionary = get_scaled_gacha_rates(GACHA_RATES_SPECIAL, 17)
		var got_a_plus: bool = false
		for i in range(n):
			var tier: int = 1
			if kind == 0:
				tier = _roll_gacha_tier(GACHA_RATES_BASIC)
			elif special:
				if kind == 5 and i < 5:
					tier = 8
				else:
					tier = _roll_gacha_tier(sp_rates)
			else:
				if kind == 2 and i == 9 and not got_a_plus:
					tier = _roll_gacha_tier(adv_gua_rates)
				else:
					tier = _roll_gacha_tier(adv_rates)
			if tier >= 4:
				got_a_plus = true
			ids.append(_pick_role_of_tier(tier))
		pl[ck] = int(pl.get(ck, 0)) + n
	for id in ids: add_hero(id)
	save()
	return ids

func roll_special_claw(count: int, mode: String = "special") -> Array:
	var pl := get_player()
	if mode == "basic":
		if int(state.get("craneFreeBasic", 0)) > 0:
			state["craneFreeBasic"] = int(state["craneFreeBasic"]) - 1
		elif int(pl.get("silver", 0)) >= 30000:
			pl["silver"] = int(pl["silver"]) - 30000
		else:
			return []
		var r1: int = _pick_role_of_tier(_roll_gacha_tier(GACHA_RATES_BASIC))
		add_hero(r1)
		return [r1]
	if mode == "adv":
		if int(state.get("craneFreeAdv", 0)) > 0:
			state["craneFreeAdv"] = int(state["craneFreeAdv"]) - 1
		elif int(pl.get("gold", 0)) >= 298:
			pl["gold"] = int(pl["gold"]) - 298
		else:
			return []
		var r2: int = _pick_role_of_tier(_roll_gacha_tier(get_scaled_gacha_rates(GACHA_RATES_ADV, 1)))
		add_hero(r2)
		state["craneGuarantee"] = int(state.get("craneGuarantee", 0)) + 1
		save()
		return [r2]

	var cost := 14900 if count >= 50 else 2980
	if int(pl.get("gold", 0)) < cost or get_heros().size() + count > MAX_HEROES:
		return []
	pl["gold"] = int(pl["gold"]) - cost
	var results: Array = []
	var guaranteed_ur := 5 if count >= 50 else 0
	var sp_rates2: Dictionary = get_scaled_gacha_rates(GACHA_RATES_SPECIAL, 17)
	for i in range(count):
		var tier: int = 8 if i < guaranteed_ur else _roll_gacha_tier(sp_rates2)
		var rid: int = _pick_role_of_tier(tier)
		add_hero(rid)
		results.append(rid)
	state["craneGuarantee"] = int(state.get("craneGuarantee", 0)) + count
	save()
	return results

func claim_guaranteed_ur(role_id: int) -> bool:
	if int(state.get("craneGuarantee", 0)) < 50:
		return false
	state["craneGuarantee"] = int(state["craneGuarantee"]) - 50
	add_hero(role_id)
	save()
	return true

# === TOWER / TRIAL FAST BATTLE ===
func fast_climb_tower(is_new: bool, max_floors: int = 150) -> String:
	var key := "newexam" if is_new else "exam"
	var obj: Dictionary = state[key]
	var cur := int(obj.get("currPass", 0))
	var start_f := cur
	var silver_gain := 0
	var boxes := 0
	for _i in range(max_floors):
		if cur >= 150: break
		cur += 1
		silver_gain += 2000 + cur * 20
		if cur % 10 == 0:
			var bid := 5428 if is_new else (5421 if cur <= 30 else (5422 if cur <= 90 else 5423))
			add_item(bid, 1)
			boxes += 1
	obj["currPass"] = cur
	obj["bestPass"] = maxi(int(obj.get("bestPass", 0)), cur)
	get_player()["silver"] = int(get_player().get("silver", 0)) + silver_gain
	save()
	return "Climbed Floor %d -> %d! +%d Silver, +%d Boxes" % [start_f, cur, silver_gain, boxes]

# === DAILY SIGN-IN & LEVEL PACKAGE (TO MAIL) ===
func claim_daily_signin() -> String:
	var d: Dictionary = state["daily"]
	var today := Time.get_date_string_from_system()
	if str(d.get("lastClaim", "")) == today:
		return "Already signed in today!"
	d["lastClaim"] = today
	d["day"] = int(d.get("day", 0)) + 1
	var day_n := int(d["day"])
	var g := 200 + (day_n % 7) * 50
	get_player()["gold"] = int(get_player().get("gold", 0)) + g
	add_item(6011, 10)
	save()
	return "Day %d Sign-In: +%d Gold & +10 Refining Stone!" % [day_n, g]

func claim_level_package(req_lv: int) -> String:
	if int(get_player().get("lv", 1)) < req_lv:
		return "Reach Lv.%d first!" % req_lv
	var claimed_key := "pkg_%d" % req_lv
	if bool(state["daily"].get(claimed_key, false)):
		return "Already sent to Mail!"
	state["daily"][claimed_key] = true
	push_mail("Level %d Package" % req_lv, "Congrats reaching Lv.%d! Claim your bonus pack." % req_lv, {"gold": req_lv * 25, "6026": 5, "5423": 3})
	return "Level %d Package sent to Mail!" % req_lv

func push_mail(title: String, body: String, rewards: Dictionary, do_save: bool = true) -> void:
	var mails: Dictionary = state.get_or_add("mails", {"1": [], "2": []})
	var list: Array = mails.get_or_add("1", [])
	var max_id := 1000
	for m in list:
		if int(m.get("id", 0)) > max_id: max_id = int(m["id"])
	list.append({"id": max_id + 1, "a": title, "x": body, "n": 1, "m": int(Time.get_unix_time_from_system()), "w": rewards.duplicate()})
	mails["1"] = list
	if do_save:
		save()

func claim_mail(mail_id: int) -> bool:
	var list: Array = state.get("mails", {}).get("1", [])
	for m in list:
		if int(m.get("id", 0)) == mail_id and int(m.get("n", 1)) != 3:
			m["n"] = 3
			var rw: Dictionary = m.get("w", {})
			for k in rw.keys():
				var ks: String = str(k)
				var clean: String = ks.trim_prefix("h")
				var amt: int = int(rw[k])
				var clean_ok: bool = clean.is_valid_float()
				var clean_id: int = int(round(float(clean))) if clean_ok else -1
				if ks in ["silver", "gold", "energy"]:
					get_player()[ks] = int(get_player().get(ks, 0)) + amt
				elif ks.begins_with("h") and clean_ok and GameData.roles.has(clean_id):
					for _i in range(maxi(1, amt)):
						add_hero(clean_id)
				elif clean_ok and GameData.items.has(clean_id):
					add_item(clean_id, amt)
				elif clean_ok and GameData.roles.has(clean_id):
					for _i in range(maxi(1, amt)):
						add_hero(clean_id)
			save()
			return true
	return false

# === BUILDINGS (SILVER CLAIM + UPGRADE) ===
func get_building_lv(bid: int) -> int:
	var bd: Dictionary = state.get("buildings", {}).get(str(bid), {})
	return maxi(1, int(bd.get("lv", 1)))

func is_building_silver_ready(bid: int) -> bool:
	var bd: Dictionary = state.get("buildings", {}).get(str(bid), {})
	return bool(bd.get("silverReady", true))

## BuildData.getProduce: base * (1 + upValue% per level above 1)
func get_building_produce(bid: int, lv: int = -1) -> int:
	var m := GameData.get_building_meta(bid)
	var base := 2000
	for p in Pages.rewards(m.get("produce", "<silver|2000>")): base = int(p[1]); break
	var l := (get_building_lv(bid) if lv < 0 else lv) - 1
	return int(base + base * float(str(m.get("upValue", "0")).split("|")[0]) * l / 100.0)

func claim_building_silver(bid: int) -> int:
	var bd: Dictionary = state.get_or_add("buildings", {}).get_or_add(str(bid), {"lv": 1, "silverReady": true})
	if not bool(bd.get("silverReady", true)): return 0
	var amt := get_building_produce(bid)
	bd["silverReady"] = false
	get_player()["silver"] = int(get_player().get("silver", 0)) + amt
	save()
	return amt

## Costs come from BuildingRef.upItem: first entry silver, the rest materials.
func upgrade_building(bid: int, cost: Array) -> void:
	for c in cost:
		if str(c[0]) == "silver": get_player()["silver"] = int(get_player().get("silver", 0)) - int(c[1])
		elif str(c[0]).is_valid_int(): consume_item(int(c[0]), int(c[1]))
	var bd: Dictionary = state.get_or_add("buildings", {}).get_or_add(str(bid), {"lv": 1})
	bd["lv"] = int(bd.get("lv", 1)) + 1
	bd["silverReady"] = true
	save()

# === HERO EQUIPMENT / TRAINING / MERGING ===
func equip_acc_on_hero(hero_key: String, acc_item: Dictionary) -> String:
	var h = get_heros().get(hero_key, null)
	if not (h is Dictionary): return "Select a ninja first!"
	var meta := GameData.get_item(int(acc_item.get("id", 0)))
	var part := int(meta.get("type", meta.get("part", 0)))
	var slot_idx := clampi(part - 1 if part >= 1 and part <= 4 else 0, 0, 3)
	if not (h.get("equip", null) is Array) or h["equip"].size() < 4:
		h["equip"] = [null, null, null, null]
	var old_eq = h["equip"][slot_idx]
	var list := get_items()
	var pos := list.find(acc_item)
	if pos >= 0: list.remove_at(pos)
	var new_eq := acc_item.duplicate(true)
	new_eq["hid"] = int(hero_key)
	h["equip"][slot_idx] = new_eq
	if old_eq is Dictionary:
		var back: Dictionary = old_eq.duplicate(true)
		back.erase("hid")
		list.append(back)
	state["itemList"] = list
	save()
	return "Equipped %s!" % str(meta.get("alt", "Gear"))

func unequip_acc_from_hero(hero_key: String, slot_idx: int) -> String:
	var h = get_heros().get(hero_key, null)
	if not (h is Dictionary) or not (h.get("equip", null) is Array) or slot_idx >= h["equip"].size():
		return "Nothing to unequip."
	var eq = h["equip"][slot_idx]
	if not (eq is Dictionary): return "Slot is empty."
	var back: Dictionary = eq.duplicate(true)
	back["c"] = 1
	back["idx"] = free_idx(1)
	back.erase("hid")
	get_items().append(back)
	h["equip"][slot_idx] = null
	save()
	return "Unequipped %s!" % str(GameData.get_item(int(eq.get("id", 0))).get("alt", "Gear"))

func roll_hero_training(hero_key: String) -> Dictionary:
	var h = get_heros().get(hero_key, null)
	if not (h is Dictionary): return {"ok": false, "msg": "Invalid ninja!"}
	var r := GameData.get_role(int(h.get("id", 17)))
	var q := int(r.get("quality", 1))
	var tr: Dictionary = GameData.trainings.get(q, {"trainSilver": 50000})
	var cost := int(tr.get("trainSilver", 50000))
	var pl := get_player()
	if int(pl.get("silver", 0)) < cost: return {"ok": false, "msg": "Need %d Silver!" % cost}
	pl["silver"] = int(pl["silver"]) - cost
	var stat_keys := ["atk", "def", "hp", "dex"]
	var deltas: Array = []
	for sk in stat_keys:
		var red_p: PackedStringArray = str(tr.get("%sReduce" % sk, "1|2")).split("|")
		var rai_p: PackedStringArray = str(tr.get("%sRaise" % sk, "2|3")).split("|")
		var lo: int = -int(red_p[red_p.size() - 1]) if red_p.size() > 0 else -2
		var hi: int = int(rai_p[rai_p.size() - 1]) if rai_p.size() > 0 else 4
		deltas.append(randi_range(lo, hi))
	save()
	return {"ok": true, "deltas": deltas, "cost": cost}

func apply_hero_training(hero_key: String, deltas: Array) -> void:
	var h = get_heros().get(hero_key, null)
	if not (h is Dictionary): return
	var r := GameData.get_role(int(h.get("id", 17)))
	var q := int(r.get("quality", 1))
	var tr: Dictionary = GameData.trainings.get(q, {})
	var maxes := [
		int(tr.get("attMax", 500)),
		int(tr.get("defMax", 500)),
		int(tr.get("hpMax", 2500)),
		int(tr.get("agiMax", 300))
	]
	var cur: Array = h.get("props", [0, 0, 0, 0])
	while cur.size() < 4: cur.append(0)
	for i in range(4):
		cur[i] = clampi(int(cur[i]) + int(deltas[i]), 0, int(maxes[i]))
	h["props"] = cur
	save()

func merge_three_heroes(keys: Array) -> String:
	if keys.size() < 3: return "Select 3 ninjas of the same quality!"
	var heros := get_heros()
	var mars_s := {}
	for mk in get_deploy_keys():
		if mk != null: mars_s[GameData.hkey(mk)] = true
	var q0 := -1
	for k in keys:
		if mars_s.has(str(k)): return "Cannot merge a deployed ninja!"
		if not heros.has(str(k)): return "Ninja not found!"
		var q := int(GameData.get_role(int(heros[str(k)].get("id", 17))).get("quality", 1))
		if q0 < 0: q0 = q
		elif q != q0: return "All 3 ninjas must have the same quality!"
	var cost := q0 * 10000
	var pl := get_player()
	if int(pl.get("silver", 0)) < cost: return "Need %d Silver!" % cost
	pl["silver"] = int(pl["silver"]) - cost
	for k in keys: heros.erase(str(k))
	var next_q := mini(8, q0 + 1)
	var pool := GameData.get_roles_by_min_quality(next_q).filter(func(r): return int(r.get("quality", 1)) == next_q)
	if pool.is_empty(): pool = GameData.get_roles_by_min_quality(q0)
	var pick := int(pool[randi() % pool.size()]["id"])
	add_hero(pick)
	return "Merged into %s (%s)!" % [str(GameData.get_role(pick).get("alt", "Ninja")), GameData.get_rank_label(next_q)]

# === COMBO SKILLS (ALL 266 ROLE GROUPS) ===
func get_active_combos() -> Array:
	var heros := get_heros()
	var active_ids := {}
	for mk in get_deploy_keys():
		if mk != null and heros.has(GameData.hkey(mk)):
			active_ids[int(heros[GameData.hkey(mk)].get("id", 0))] = true
	for ak in get_aid_keys():
		if ak != null and heros.has(GameData.hkey(ak)):
			active_ids[int(heros[GameData.hkey(ak)].get("id", 0))] = true
	var out: Array = []
	for rg in GameData.role_groups:
		var req := str(rg.get("roles", "")).split("|")
		if req.is_empty(): continue
		var ok := true
		for rs in req:
			if rs.is_valid_int() and not active_ids.has(int(rs)):
				ok = false; break
		if ok: out.append(rg)
	return out

# === LAB: COMBINE (EXP TRANSFER) & SKILL TRANSFER ===
## Laboratory (`exchange` of the web server). kind 0 combine, 1 soul fusion, 2 skill transfer. res 0 = done, otherwise a text id.
func lab_exchange(kind: int, tar: String, srcs: Array, src_idx := 0, tar_idx := 0) -> Dictionary:
	var heros := get_heros(); var t = heros.get(tar, null)
	if not (t is Dictionary): return {"res": 6029}
	var base_q := maxi(1, int(GameData.get_role(int(t["id"])).get("quality", 1)))
	srcs = srcs.map(func(k): return GameData.hkey(k)).filter(func(k): return k != tar and heros.get(k) is Dictionary and (kind != 1 or int(heros[k]["id"]) == int(t["id"])))
	if srcs.is_empty(): return {"res": 3009}
	if kind == 2:
		var s: Dictionary = heros[srcs[0]]
		for h in [s, t]:
			if not (h.get("skill") is Array) or h["skill"].size() < 3: h["skill"] = [[], [], []]
			while h["skill"][0].size() < 5: h["skill"][0].append(null)
			if not (h.get("sstar") is Dictionary): h["sstar"] = {}
		var sid = s["skill"][0][src_idx]
		if sid == null or int(sid) <= 0: return {"res": 3042}
		var sk := "0-%d" % src_idx; var tk := "0-%d" % tar_idx; var star := int(s["sstar"].get(sk, 0))
		var costs: Array = Pages.rewards(GameData.get_building_meta(8).get("funcCost", "")); var q := mini(8, int(GameData.get_skill(int(sid)).get("quality", 1)) + star / 4)
		var gold := int(costs[clampi(q - 1, 0, costs.size() - 1)][1]); var pl := get_player()
		if int(pl.get("gold", 0)) < gold: return {"res": 1020}
		pl["gold"] = int(pl["gold"]) - gold
		t["skill"][0][tar_idx] = int(sid); s["skill"][0][src_idx] = null; s["sstar"].erase(sk); t["sstar"].erase(tk)
		if star > 0: t["sstar"][tk] = star
		save(); return {"res": 0, "sid": int(sid)}
	var ex := 0; var pt := 0; var cap := _get_max_qlv(base_q); var n := 0
	for k in srcs:
		if kind == 1:
			if int(t.get("qlv", 0)) >= cap: break
			t["qlv"] = mini(cap, int(t.get("qlv", 0)) + int(heros[k].get("qlv", 0)) + 1)
		ex += GameData.get_hero_total_exp(heros[k]); pt += _calc_whole_star_point(heros[k]); n += 1
		heros.erase(k)
		for f in ["mars", "aids", "rings"]:
			var arr: Array = state.get("roleData", {}).get(f, [])
			for i in range(arr.size()): if arr[i] != null and GameData.hkey(arr[i]) == k: arr[i] = null
	if n == 0: return {"res": 3048, "param": cap}
	add_hero_exp(tar, ex)
	t["pt"] = int(t.get("pt", 0)) + pt
	while int(t.get("slv", 0)) < maxi(4, (8 - base_q) * 5 + 4):
		var need := _get_pt_up_val(base_q, int(t.get("slv", 0)))
		if need <= 0 or int(t["pt"]) < need: break
		t["pt"] = int(t["pt"]) - need; t["slv"] = int(t.get("slv", 0)) + 1
	save(); return {"res": 0, "exp": ex, "pt": pt}

func combine_heroes(target_key: String, fodder_keys: Array) -> String:
	var heros := get_heros()
	var target = heros.get(target_key, null)
	if not (target is Dictionary) or fodder_keys.is_empty():
		return "Choose Target & Source ninjas!"
	var total_exp_gain: int = 0
	for fk in fodder_keys:
		if str(fk) == target_key: continue
		var fh = heros.get(str(fk), null)
		if fh is Dictionary:
			total_exp_gain += maxi(100, int(round(float(GameData.get_hero_total_exp(fh)) * 0.8)))
			heros.erase(str(fk))
	var res: Dictionary = add_hero_exp(target_key, total_exp_gain)
	return "Combined! +%d EXP (Lv.%d -> Lv.%d)!" % [total_exp_gain, int(res.get("old_lv", 1)), int(res.get("new_lv", 1))]

func transfer_skill(from_key: String, to_key: String) -> String:
	var heros := get_heros()
	var fh = heros.get(from_key, null)
	var th = heros.get(to_key, null)
	if not (fh is Dictionary) or not (th is Dictionary) or from_key == to_key:
		return "Choose different Source & Target!"
	var fsk: Array = fh.get("skill", [[], [], []])[0]
	if fsk.is_empty(): return "Source has no Ninjutsu!"
	var sid := int(fsk[0])
	if not (th.get("skill", null) is Array) or th["skill"].size() < 3:
		th["skill"] = [[], [], []]
	th["skill"][0].append(sid)
	fsk.remove_at(0)
	save()
	return "Transferred %s!" % str(GameData.get_skill(sid).get("alt", "Jutsu"))

# === FORGE: REINFORCE / DISASSEMBLE / REFORGE / SELL ===
func reinforce_acc(acc: Dictionary) -> String:
	var q := int(GameData.get_item(int(acc.get("id", 0))).get("quality", 1))
	var cost := maxi(5000, q * 8000)
	var pl := get_player()
	if int(pl.get("silver", 0)) < cost: return "Need %d Silver!" % cost
	pl["silver"] = int(pl["silver"]) - cost
	acc["reinforce"] = int(acc.get("reinforce", 0)) + 1
	save()
	return "Reinforced to +%d%% bonus!" % (int(acc["reinforce"]) * 5)

func disassemble_acc(acc: Dictionary) -> String:
	var list := get_items()
	var pos := list.find(acc)
	if pos < 0: return "Unequip gear before disassembling!"
	var meta := GameData.get_item(int(acc.get("id", 0)))
	var q := int(meta.get("quality", 1))
	var silver_gain := 2000 + q * 3000 + int(acc.get("lv", 0)) * 500
	list.remove_at(pos)
	state["itemList"] = list
	get_player()["silver"] = int(get_player().get("silver", 0)) + silver_gain
	add_item(6026 if q >= 7 else 6011, maxi(1, q - 2))
	save()
	return "Disassembled! +%d Silver & Stones!" % silver_gain

func reforge_three_accs(accs: Array) -> String:
	if accs.size() < 3: return "Select 3 unequipped gears!"
	var list := get_items()
	var q0 := -1
	for a in accs:
		if list.find(a) < 0: return "Only unequipped gear can be reforged!"
		var q := int(GameData.get_item(int(a.get("id", 0))).get("quality", 1))
		if q0 < 0: q0 = q
		elif q != q0: return "All 3 gears must share the same grade!"
	var cost := q0 * 10000
	if int(get_player().get("silver", 0)) < cost: return "Need %d Silver!" % cost
	get_player()["silver"] = int(get_player()["silver"]) - cost
	for a in accs:
		var idx := list.find(a)
		if idx >= 0: list.remove_at(idx)
	state["itemList"] = list
	var next_q := mini(8, q0 + 1)
	var pool: Array = []
	for id_k in GameData.accessories.keys():
		if int(GameData.accessories[id_k].get("quality", 1)) == next_q:
			pool.append(int(id_k))
	var new_id := int(pool[randi() % pool.size()]) if not pool.is_empty() else 3166
	add_item(new_id, 1)
	return "Reforged into %s (%s)!" % [str(GameData.get_item(new_id).get("alt", "Gear")), GameData.get_rank_label(next_q)]

func sell_item(it: Dictionary) -> String:
	var list := get_items()
	var pos := list.find(it)
	if pos < 0: return "Item not found!"
	var qty := int(it.get("s", 1))
	var q := int(GameData.get_item(int(it.get("id", 0))).get("quality", 1))
	var gain := qty * q * 1500
	list.remove_at(pos)
	state["itemList"] = list
	get_player()["silver"] = int(get_player()["silver"]) + gain
	save()
	return "Sold for +%d Silver!" % gain

# === NINJUTSU SCHOOL: FREE BASIC / 298 GOLD TRAIN ===
func train_school_skill(hero_key: String, is_adv: bool) -> String:
	var h = get_heros().get(hero_key, null)
	if not (h is Dictionary): return "Choose a ninja first!"
	var pl := get_player()
	if is_adv:
		if int(pl.get("gold", 0)) < 298: return "Need 298 Gold!"
		pl["gold"] = int(pl["gold"]) - 298
	else:
		if int(state.get("schoolFreeBasic", 0)) > 0:
			state["schoolFreeBasic"] = int(state["schoolFreeBasic"]) - 1
		elif int(pl.get("silver", 0)) >= 30000:
			pl["silver"] = int(pl["silver"]) - 30000
		else:
			return "Need 30,000 Silver!"
	var min_q := 4 if is_adv else 2
	var pool: Array = []
	for sk in GameData.skills.values():
		if int(sk.get("type", 0)) == 0 and int(sk.get("quality", 0)) >= min_q:
			pool.append(int(sk["id"]))
	if pool.is_empty(): return "No skills available!"
	var sid := int(pool[randi() % pool.size()])
	if not (h.get("skill", null) is Array) or h["skill"].size() < 3:
		h["skill"] = [[], [], []]
	if h["skill"][0].size() < 5:
		h["skill"][0].append(sid)
	else:
		h["skill"][0][randi() % 5] = sid
	add_spoint(15 if is_adv else 5)
	save()
	return "Learned %s (%s)!" % [str(GameData.get_skill(sid).get("alt", "Jutsu")), GameData.get_rank_label(int(GameData.get_skill(sid).get("quality", 2)))]

# === SUMMON SCHOOL / BEAST ALTAR / RAMEN / HOT SPRING ===
func train_summon_skill(hero_key: String, is_adv: bool) -> String:
	var h = get_heros().get(hero_key, null)
	if not (h is Dictionary): return "Choose a ninja first!"
	var pl := get_player()
	if is_adv:
		if int(pl.get("gold", 0)) < 298: return "Need 298 Gold!"
		pl["gold"] = int(pl["gold"]) - 298
	else:
		var free_s := int(state.get("summonFreeBasic", 3))
		if free_s > 0:
			state["summonFreeBasic"] = free_s - 1
		elif int(pl.get("gold", 0)) >= 98:
			pl["gold"] = int(pl["gold"]) - 98
		else:
			return "Need 98 Gold!"
	var min_q := 5 if is_adv else 1
	var pool: Array = []
	for sk in GameData.skills.values():
		if int(sk.get("type", -1)) == 1 and int(sk.get("quality", 0)) >= min_q:
			pool.append(int(sk["id"]))
	if pool.is_empty():
		for sk in GameData.skills.values():
			if int(sk.get("type", -1)) == 1:
				pool.append(int(sk["id"]))
	if pool.is_empty(): return "No summon skills available!"
	var sid := int(pool[randi() % pool.size()])
	if not (h.get("skill", null) is Array) or h["skill"].size() < 3:
		h["skill"] = [[], [], []]
	h["skill"][1] = [sid]
	add_spoint(15 if is_adv else 5)
	save()
	return "Summon Learned: %s (%s)!" % [str(GameData.get_skill(sid).get("alt", "Summon")), GameData.get_rank_label(int(GameData.get_skill(sid).get("quality", 4)))]

func infuse_beast_skill(hero_key: String, beast_row: Dictionary) -> String:
	var h = get_heros().get(hero_key, null)
	if not (h is Dictionary): return "Choose a ninja first!"
	var cid := int(beast_row.get("itemId", 5049))
	var cname := str(GameData.get_item(cid).get("alt", "Tailed Beast Chakra"))
	var pl := get_player()
	if not consume_item(cid, 10):
		if int(pl.get("gold", 0)) >= 200:
			pl["gold"] = int(pl["gold"]) - 200
		else:
			return "Need 10x %s (or 200 Gold)!" % cname
	var b_num := int(beast_row.get("num", 1))
	var word_map := {1: "One", 2: "Two", 3: "Three", 4: "Four", 5: "Five", 6: "Six", 7: "Seven", 8: "Eight", 9: "Nine"}
	var match_word := str(word_map.get(b_num, "")).to_lower()
	var matched: Array = []
	var all_b: Array = []
	for sk in GameData.skills.values():
		if int(sk.get("type", -1)) == 3:
			all_b.append(sk)
			if not match_word.is_empty() and str(sk.get("alt", "")).to_lower().find(match_word) >= 0:
				matched.append(sk)
	var pick_pool: Array = matched if not matched.is_empty() else all_b
	if pick_pool.is_empty(): return "No Tailed Beast skills found!"
	pick_pool.sort_custom(func(a, b): return int(a.get("quality", 0)) > int(b.get("quality", 0)))
	var top_n := mini(pick_pool.size(), 3)
	var sid := int(pick_pool[randi() % top_n]["id"])
	if not (h.get("skill", null) is Array) or h["skill"].size() < 3:
		h["skill"] = [[], [], []]
	h["skill"][2] = [sid]
	save()
	return "Infused %s (%s)!" % [str(GameData.get_skill(sid).get("alt", "Beast Jutsu")), GameData.get_rank_label(int(GameData.get_skill(sid).get("quality", 6)))]

func eat_ramen(bowl_idx: int) -> String:
	var eaten: Array = state.get("ramenEaten", [])
	if not (eaten is Array): eaten = []
	var pl := get_player()
	if not eaten.has(bowl_idx) and eaten.size() < 3:
		eaten.append(bowl_idx)
		state["ramenEaten"] = eaten
		pl["energy"] = int(pl.get("energy", 0)) + 50
		save()
		return "Delicious Ramen! +50 Stamina (Free Bowl)"
	if int(pl.get("gold", 0)) < 50:
		return "Need 50 Gold for extra Ramen!"
	pl["gold"] = int(pl["gold"]) - 50
	pl["energy"] = int(pl.get("energy", 0)) + 500
	save()
	return "Extra Ramen Bowl! +500 Stamina (50g)"

func use_hotspring(hero_key: String, is_luxury: bool) -> String:
	var h = get_heros().get(hero_key, null)
	if not (h is Dictionary): return "Choose a ninja first!"
	var pl := get_player()
	if is_luxury:
		if int(pl.get("gold", 0)) < 50: return "Need 50 Gold for Luxury Bath!"
		pl["gold"] = int(pl["gold"]) - 50
		var r_lux: Dictionary = add_hero_exp(hero_key, 25000)
		add_player_exp(250)
		save()
		return "Luxury Bath! Hero +25,000 EXP (Lv.%d->%d) & Village +250 EXP!" % [int(r_lux["old_lv"]), int(r_lux["new_lv"])]
	if int(pl.get("silver", 0)) < 1000: return "Need 1,000 Silver for Basic Bath!"
	pl["silver"] = int(pl["silver"]) - 1000
	var r_bas: Dictionary = add_hero_exp(hero_key, 5000)
	add_player_exp(60)
	save()
	return "Basic Bath! Hero +5,000 EXP (Lv.%d->%d) & Village +60 EXP!" % [int(r_bas["old_lv"]), int(r_bas["new_lv"])]

# === WEB-EXACT SKILL GACHA APIs (Ninjutsu / Scroll / Summon / Beast Altar) ===
func _find_first_empty_skill_slot(arr: Array, max_slots: int = 5) -> int:
	for i in range(max_slots):
		if i >= arr.size() or arr[i] == null or int(arr[i]) <= 0:
			return i
	return -1

func roll_ninjutsu_skill(hero_key: String, is_adv: bool = false) -> Dictionary:
	var h = get_heros().get(hero_key, null)
	if not (h is Dictionary): return {"ok": false, "msg": "Choose a ninja first!"}
	var pl := get_player()
	var study_type: int = 1 if is_adv else 0
	var free: Dictionary = state.get("buildings", {}).get("2", {}) # the web keeps the free tries in the building's `num`
	if not is_adv and int(free.get("num", 0)) > 0:
		free["num"] = int(free["num"]) - 1
		study_type = 0
	else:
		if int(pl.get("gold", 0)) < 50:
			return {"ok": false, "msg": "Need 50 Gold!"}
		pl["gold"] = int(pl["gold"]) - 50
		study_type = 1

	var tier: int = _roll_gacha_tier(get_scaled_gacha_rates(GACHA_RATES_ADV, 2) if study_type == 1 else GACHA_RATES_BASIC)
	var pool: Array = []
	for sk in GameData.skills.values():
		var q: int = int(sk.get("quality", 0))
		if int(sk.get("type", -1)) == 0 and q == tier:
			pool.append(int(sk["id"]))
	if pool.is_empty():
		for sk in GameData.skills.values():
			if int(sk.get("type", -1)) == 0:
				pool.append(int(sk["id"]))
	if pool.is_empty(): return {"ok": false, "msg": "No skills available!"}

	if not (h.get("skill", null) is Array) or h["skill"].size() < 3:
		h["skill"] = [[], [], []]
	var arr: Array = h["skill"][0]
	var equipped := {}
	for sv in arr:
		if sv != null and int(sv) > 0:
			equipped[int(sv)] = true
	var non_dup: Array = []
	for sid_c in pool:
		if not equipped.has(sid_c):
			non_dup.append(sid_c)
	var final_pool: Array = non_dup if not non_dup.is_empty() else pool
	var sid: int = int(final_pool[randi() % final_pool.size()])

	add_spoint(15 if study_type == 1 else 5)
	var empty_idx: int = _find_first_empty_skill_slot(arr, 5)
	if empty_idx >= 0:
		while arr.size() <= empty_idx:
			arr.append(null)
		arr[empty_idx] = sid
		h["skill"][0] = arr
		if not h.has("sstar") or not (h["sstar"] is Dictionary):
			h["sstar"] = {}
		h["sstar"]["0-%d" % empty_idx] = 0
		state["pendingStudySkill"] = {}
		save()
		return {"ok": true, "sid": sid, "replace": false, "slot_idx": empty_idx, "item_cat": 0, "msg": "Learned %s!" % str(GameData.get_skill(sid).get("alt", "Jutsu"))}

	state["pendingStudySkill"] = {"hid": hero_key, "type": 0, "idx": 0, "sid": sid}
	save()
	return {"ok": true, "sid": sid, "replace": true, "slot_idx": -1, "item_cat": 0, "msg": "Rolled %s!" % str(GameData.get_skill(sid).get("alt", "Jutsu"))}

func roll_scroll_skill(hero_key: String, scroll_id: int) -> Dictionary:
	var h = get_heros().get(hero_key, null)
	if not (h is Dictionary): return {"ok": false, "msg": "Choose a ninja first!"}
	var meta: Dictionary = GameData.get_item(scroll_id)
	if meta.is_empty(): return {"ok": false, "msg": "Invalid scroll!"}
	var item_cat: int = int(meta.get("category", 12))
	var need: int = maxi(1, int(meta.get("snum", 1)))
	if not consume_item(scroll_id, need):
		return {"ok": false, "msg": "Need %dx %s!" % [need, str(meta.get("alt", "Scroll"))]}

	if not (h.get("skill", null) is Array) or h["skill"].size() < 3:
		h["skill"] = [[], [], []]
	var arr: Array = h["skill"][0]
	var equipped := {}
	for sv in arr:
		if sv != null and int(sv) > 0:
			equipped[int(sv)] = true

	var sid: int = 0
	if item_cat == 13:
		var m_sid: int = int(meta.get("sid", 0))
		if m_sid > 0 and GameData.skills.has(m_sid):
			sid = m_sid
		if sid == 0:
			var base_nm: String = str(meta.get("alt", "")).replace(" Scroll", "").replace(" scroll", "").strip_edges().to_lower()
			for sk in GameData.skills.values():
				if int(sk.get("type", -1)) == 0 and str(sk.get("alt", "")).strip_edges().to_lower() == base_nm:
					sid = int(sk["id"])
					break
		if sid == 0:
			var q13: int = int(meta.get("quality", 1))
			var qpool13: Array = []
			for sk in GameData.skills.values():
				if int(sk.get("type", -1)) == 0 and int(sk.get("quality", 0)) == q13:
					qpool13.append(int(sk["id"]))
			if not qpool13.is_empty():
				sid = int(qpool13[randi() % qpool13.size()])
	else:
		var target_q: int = int(meta.get("quality", 1))
		var tier_pool: Array = []
		for sk in GameData.skills.values():
			if int(sk.get("type", -1)) == 0 and int(sk.get("quality", 0)) == target_q:
				tier_pool.append(int(sk["id"]))
		var non_dup: Array = []
		for sc_id in tier_pool:
			if not equipped.has(sc_id):
				non_dup.append(sc_id)
		var fpool: Array = non_dup if not non_dup.is_empty() else tier_pool
		if not fpool.is_empty():
			sid = int(fpool[randi() % fpool.size()])

	if sid <= 0 or not GameData.skills.has(sid):
		sid = 1125

	var empty_idx: int = _find_first_empty_skill_slot(arr, 5)
	if empty_idx >= 0:
		while arr.size() <= empty_idx:
			arr.append(null)
		arr[empty_idx] = sid
		h["skill"][0] = arr
		if not h.has("sstar") or not (h["sstar"] is Dictionary):
			h["sstar"] = {}
		h["sstar"]["0-%d" % empty_idx] = 0
		state["pendingStudySkill"] = {}
		save()
		return {"ok": true, "sid": sid, "replace": false, "slot_idx": empty_idx, "item_cat": item_cat, "msg": "Learned %s!" % str(GameData.get_skill(sid).get("alt", "Jutsu"))}

	state["pendingStudySkill"] = {"hid": hero_key, "type": 0, "idx": 0, "sid": sid}
	save()
	return {"ok": true, "sid": sid, "replace": true, "slot_idx": -1, "item_cat": item_cat, "msg": "Scroll revealed %s!" % str(GameData.get_skill(sid).get("alt", "Jutsu"))}

func roll_summon_skill(hero_key: String, is_adv: bool) -> Dictionary:
	var h = get_heros().get(hero_key, null)
	if not (h is Dictionary): return {"ok": false, "msg": "Choose a ninja first!"}
	var pl := get_player()
	var free: Dictionary = state.get("buildings", {}).get("5", {})
	if not is_adv and int(free.get("num", 0)) > 0:
		free["num"] = int(free["num"]) - 1
	else:
		var cost_g: int = 298 if is_adv else 98
		if int(pl.get("gold", 0)) < cost_g:
			return {"ok": false, "msg": "Need %d Gold!" % cost_g}
		pl["gold"] = int(pl["gold"]) - cost_g

	var pool_all: Array = []
	var pool_tls: Array = []
	for sk in GameData.skills.values():
		if int(sk.get("type", -1)) == 1:
			pool_all.append(sk)
			if not str(sk.get("imgTls", "")).is_empty():
				pool_tls.append(sk)
	var base_pool: Array = pool_tls if not pool_tls.is_empty() else pool_all
	if base_pool.is_empty(): return {"ok": false, "msg": "No summon skills available!"}

	var weighted: Array = []
	if is_adv:
		var min_q: int = 4 if randf() < 0.7 else 3
		for sk in base_pool:
			if int(sk.get("quality", 1)) >= min_q: weighted.append(sk)
	else:
		var want_hi: bool = randf() < 0.2
		for sk in base_pool:
			var sq: int = int(sk.get("quality", 1))
			if (want_hi and sq >= 4) or (not want_hi and sq <= 4):
				weighted.append(sk)
	var fpool: Array = weighted if not weighted.is_empty() else base_pool

	if not (h.get("skill", null) is Array) or h["skill"].size() < 3:
		h["skill"] = [[], [], []]
	var cur_arr: Array = h["skill"][1] if h["skill"][1] is Array else []
	var cur_sid: int = int(cur_arr[0]) if not cur_arr.is_empty() and cur_arr[0] != null else 0
	var non_dup: Array = []
	for sk in fpool:
		if int(sk["id"]) != cur_sid:
			non_dup.append(sk)
	var pick_pool: Array = non_dup if not non_dup.is_empty() else fpool
	var sid: int = int(pick_pool[randi() % pick_pool.size()]["id"])
	add_spoint(15 if is_adv else 5)

	if cur_sid <= 0:
		h["skill"][1] = [sid]
		if not h.has("sstar") or not (h["sstar"] is Dictionary):
			h["sstar"] = {}
		h["sstar"]["1-0"] = 0
		state["pendingStudySkill"] = {}
		save()
		return {"ok": true, "sid": sid, "replace": false, "old_sid": 0, "msg": "Learned %s!" % str(GameData.get_skill(sid).get("alt", "Summon"))}

	state["pendingStudySkill"] = {"hid": hero_key, "type": 1, "idx": 0, "sid": sid}
	save()
	return {"ok": true, "sid": sid, "replace": true, "old_sid": cur_sid, "msg": "Summon rolled %s!" % str(GameData.get_skill(sid).get("alt", "Summon"))}

func roll_beast_skill(hero_key: String, beast_row: Dictionary) -> Dictionary:
	var h = get_heros().get(hero_key, null)
	if not (h is Dictionary): return {"ok": false, "msg": "Choose a ninja first!"}
	var cid: int = int(beast_row.get("itemId", 5041))
	var cname: String = str(GameData.get_item(cid).get("alt", "Tailed Beast Chakra"))
	var pl := get_player()
	if not consume_item(cid, 1):
		if int(pl.get("gold", 0)) >= 200:
			pl["gold"] = int(pl["gold"]) - 200
		else:
			return {"ok": false, "msg": "Need 1x %s (or 200 Gold)!" % cname}

	if not (h.get("skill", null) is Array) or h["skill"].size() < 3:
		h["skill"] = [[], [], []]
	var cur_arr: Array = h["skill"][2] if h["skill"][2] is Array else []
	var cur_sid: int = int(cur_arr[0]) if not cur_arr.is_empty() and cur_arr[0] != null else 0
	var pool: Array = []
	for tok in str(beast_row.get("skills", "")).split("|"):
		if tok.is_valid_int() and GameData.skills.has(int(tok)):
			pool.append(int(tok))
	if pool.is_empty():
		for sk in GameData.skills.values():
			if int(sk.get("type", -1)) == 3:
				pool.append(int(sk["id"]))
	if pool.is_empty(): return {"ok": false, "msg": "No Tailed Beast skills found!"}
	var non_dup: Array = []
	for ps in pool:
		if ps != cur_sid: non_dup.append(ps)
	var fpool: Array = non_dup if not non_dup.is_empty() else pool
	var sid: int = int(fpool[randi() % fpool.size()])

	if cur_sid <= 0:
		h["skill"][2] = [sid]
		if not h.has("sstar") or not (h["sstar"] is Dictionary):
			h["sstar"] = {}
		h["sstar"]["2-0"] = 0
		state["pendingStudySkill"] = {}
		save()
		return {"ok": true, "sid": sid, "replace": false, "old_sid": 0, "msg": "Infused %s!" % str(GameData.get_skill(sid).get("alt", "Beast Jutsu"))}

	state["pendingStudySkill"] = {"hid": hero_key, "type": 2, "idx": 0, "sid": sid}
	save()
	return {"ok": true, "sid": sid, "replace": true, "old_sid": cur_sid, "msg": "Beast Chakra infused %s!" % str(GameData.get_skill(sid).get("alt", "Beast Jutsu"))}

func replace_pending_skill(slot_idx: int = 0) -> String:
	var pend: Dictionary = state.get("pendingStudySkill", {})
	if pend.is_empty() or int(pend.get("sid", 0)) <= 0:
		return "No pending skill to replace."
	var hk: String = str(pend.get("hid", ""))
	var cat: int = int(pend.get("type", 0))
	var sid: int = int(pend.get("sid", 0))
	var t_idx: int = 0 if (cat == 1 or cat == 2) else clampi(slot_idx, 0, 4)
	state["pendingStudySkill"] = {}
	return apply_hero_skill(hk, cat, t_idx, sid)

func giveup_pending_skill(grant_sp: bool = false) -> String:
	var pend: Dictionary = state.get("pendingStudySkill", {})
	var sid: int = int(pend.get("sid", 0))
	state["pendingStudySkill"] = {}
	if grant_sp and sid > 0:
		return discard_rolled_skill(sid)
	save()
	return "Kept current skill."

func forget_hero_skill(hero_key: String, slot_cat: int, slot_idx: int) -> String:
	var h = get_heros().get(hero_key, null)
	if not (h is Dictionary): return "Invalid ninja!"
	var sm = h.get("skill", [[], [], []])
	if sm is Array and slot_cat < sm.size() and sm[slot_cat] is Array and slot_idx < sm[slot_cat].size():
		sm[slot_cat][slot_idx] = null
		if h.has("sstar") and h["sstar"] is Dictionary:
			h["sstar"]["%d-%d" % [slot_cat, slot_idx]] = 0
		save()
		return "Forgot skill."
	return "Slot already empty."

func apply_hero_skill(hero_key: String, slot_cat: int, slot_idx: int, sid: int) -> String:
	var h = get_heros().get(hero_key, null)
	if not (h is Dictionary): return "Invalid ninja!"
	if not (h.get("skill", null) is Array) or h["skill"].size() < 3:
		h["skill"] = [[], [], []]
	if slot_cat == 1 or slot_cat == 2:
		h["skill"][slot_cat] = [sid]
		slot_idx = 0
	else:
		var arr: Array = h["skill"][0]
		while arr.size() <= slot_idx:
			arr.append(null)
		arr[slot_idx] = sid
		h["skill"][0] = arr
	if not h.has("sstar") or not (h["sstar"] is Dictionary):
		h["sstar"] = {}
	h["sstar"]["%d-%d" % [slot_cat, slot_idx]] = 0
	save()
	return "Equipped %s!" % str(GameData.get_skill(sid).get("alt", "Jutsu"))

func discard_rolled_skill(sid: int) -> String:
	var sk := GameData.get_skill(sid)
	var q := clampi(int(sk.get("quality", 1)), 1, 8)
	var qref: Dictionary = GameData.quality_refs.get(q, {})
	var sp_parts: PackedStringArray = str(qref.get("sp", "")).split("|")
	var gain: int = int(sp_parts[0]) if sp_parts.size() > 0 and sp_parts[0].strip_edges().is_valid_int() else 0
	gain = maxi(gain, maxi(10, q * 20))
	add_spoint(gain)
	save()
	return "Converted to +%d Skill Points!" % gain

func get_hero_skill_star(hero_key: String, slot_cat: int, slot_idx: int) -> int:
	var h = get_heros().get(hero_key, null)
	if not (h is Dictionary): return 0
	var sstar_raw = h.get("sstar", {})
	if not (sstar_raw is Dictionary): return 0
	return maxi(0, int(sstar_raw.get("%d-%d" % [slot_cat, slot_idx], 0)))

func get_hero_skill_lv(hero_key: String, slot_cat: int, slot_idx: int) -> int:
	return get_hero_skill_star(hero_key, slot_cat, slot_idx) + 1

func upgrade_hero_skill(hero_key: String, slot_cat: int, slot_idx: int) -> String:
	var h = get_heros().get(hero_key, null)
	if not (h is Dictionary): return "Invalid ninja!"
	var sm = h.get("skill", [[], [], []])
	if not (sm is Array) or slot_cat >= sm.size() or not (sm[slot_cat] is Array) or slot_idx >= sm[slot_cat].size():
		return "No skill equipped in slot!"
	var sid: int = int(sm[slot_cat][slot_idx])
	if sid <= 0 or not GameData.skills.has(sid):
		return "Invalid skill!"
	var cur_sstar: int = get_hero_skill_star(hero_key, slot_cat, slot_idx)
	var info: Dictionary = GameData.get_skill_upgrade_info(sid, cur_sstar)
	if not bool(info["can_upgrade"]):
		return "Skill already Max Star!"
	var cost_sp: int = int(info["cost_sp"])
	if get_spoint() < cost_sp:
		return "Need %d Skill Points!" % cost_sp
	add_spoint(-cost_sp)
	if not h.has("sstar") or not (h["sstar"] is Dictionary):
		h["sstar"] = {}
	var new_sstar: int = cur_sstar + 1
	h["sstar"]["%d-%d" % [slot_cat, slot_idx]] = new_sstar
	save()
	var new_info: Dictionary = GameData.get_skill_upgrade_info(sid, new_sstar)
	return "Upgraded %s to ★%d (%s, +%d%%)!" % [
		str(GameData.get_skill(sid).get("alt", "Skill")),
		new_sstar,
		GameData.get_rank_label(int(new_info["eff_q"])),
		int(new_info["bonus_pct"])
	]

func buy_arena_market_item(item_id: int, qty: int, cost_pts: int) -> String:
	var pl := get_player()
	var have := int(pl.get("arenapoint", 0))
	if have < cost_pts:
		return "Need %d Arena Points!" % cost_pts
	pl["arenapoint"] = have - cost_pts
	add_item(item_id, qty)
	save()
	return "Bought %dx %s!" % [qty, str(GameData.get_item(item_id).get("alt", "Item"))]

func claim_battleground_daily() -> String:
	var rg: Dictionary = state.get("ring", {})
	var today := Time.get_date_string_from_system()
	if str(rg.get("lastDaily", "")) == today:
		return "Daily Battleground reward already claimed today!"
	var dan := clampi(int(rg.get("dan", 1)), 1, 6)
	rg["lastDaily"] = today
	var pl := get_player()
	var sil := dan * 15000
	var gld := dan * 80
	pl["silver"] = int(pl.get("silver", 0)) + sil
	pl["gold"] = int(pl.get("gold", 0)) + gld
	add_item(6011, dan * 5)
	save()
	return "Claimed Dan %d Daily: +%d Silver, +%d Gold, +%d Refining Stones!" % [dan, sil, gld, dan * 5]

func start_hotspring_bath(hero_key: String, is_luxury: bool) -> String:
	var h = get_heros().get(hero_key, null)
	if not (h is Dictionary): return "Choose a ninja first!"
	var cur: Dictionary = state.get("hotspring", {})
	if bool(cur.get("active", false)):
		return "A bath is already active! Click End now to collect."
	var pl := get_player()
	if is_luxury:
		if int(pl.get("gold", 0)) < 50: return "Need 50 Gold for Luxury Bath!"
		pl["gold"] = int(pl["gold"]) - 50
	else:
		if int(pl.get("silver", 0)) < 1000: return "Need 1,000 Silver for Basic Bath!"
		pl["silver"] = int(pl["silver"]) - 1000
	state["hotspring"] = {"heroKey": hero_key, "luxury": is_luxury, "active": true}
	save()
	return "Started %s Bath! Click End now to collect EXP." % ("Luxury" if is_luxury else "Basic")

func collect_hotspring_bath() -> Dictionary:
	var cur: Dictionary = state.get("hotspring", {})
	if not bool(cur.get("active", false)):
		return {"ok": false, "msg": "Start a Basic or Luxury bath first!"}
	var hk := str(cur.get("heroKey", ""))
	var is_lux := bool(cur.get("luxury", false))
	var h = get_heros().get(hk, null)
	state["hotspring"] = {"heroKey": "", "luxury": false, "active": false}
	if not (h is Dictionary):
		save()
		return {"ok": false, "msg": "Bath cleared."}
	var old_lv: int = maxi(1, int(h.get("lv", 1)))
	var h_exp: int = 25000 if is_lux else 5000
	var v_exp: int = 250 if is_lux else 60
	var res_h: Dictionary = add_hero_exp(hk, h_exp)
	var res_v: Dictionary = add_player_exp(v_exp)
	save()
	return {
		"ok": true,
		"old_lv": old_lv,
		"new_lv": int(res_h.get("new_lv", old_lv)),
		"hero_exp": h_exp,
		"village_exp": v_exp,
		"village_leveled_up": bool(res_v.get("leveled_up", false)),
		"msg": "Collected +%d Hero EXP (Lv.%d->%d) & +%d Village EXP!" % [h_exp, old_lv, int(res_h.get("new_lv", old_lv)), v_exp]
	}

# === BAG (nadHandler useItem / moveItem / sellItem) ===
func _drop_mirror(hid: int, slot: int) -> void:
	state["itemList"] = get_items().filter(func(x): return not (x is Dictionary and int(x.get("c", 2)) == 0 and int(x.get("hid", -2)) == hid and int(x.get("idx", -2)) == slot))

func _slots(h: Dictionary) -> Array:
	if not (h.get("equip") is Array): h["equip"] = []
	while h["equip"].size() < 4: h["equip"].append(null)
	return h["equip"]

## Put a piece of equipment from the bag on a ninja; what was worn takes its place in the bag.
func wear(hero_key: String, it: Dictionary) -> bool:
	var h = get_heros().get(hero_key); var pos := get_items().find(it)
	if not (h is Dictionary) or pos < 0: return false
	var slot := clampi(int(GameData.accessories.get(int(it["id"]), {}).get("category", 0)), 0, 3); var eq := _slots(h); var old = eq[slot]
	get_items().remove_at(pos)
	if old is Dictionary:
		old["c"] = 1; old["idx"] = int(it.get("idx", 0)); old.erase("hid"); get_items().append(old)
	_drop_mirror(int(hero_key), slot)
	it["c"] = 0; it["idx"] = slot; it["hid"] = int(hero_key); eq[slot] = it; get_items().append(it)
	save(); return true

func take_off(hero_key: String, slot: int, to_idx := 0) -> bool:
	var h = get_heros().get(hero_key)
	if not (h is Dictionary) or not (_slots(h)[slot] is Dictionary): return false
	var it: Dictionary = h["equip"][slot]; h["equip"][slot] = null; _drop_mirror(int(hero_key), slot)
	it["c"] = 1; it["idx"] = free_idx(1, maxi(0, to_idx)); it.erase("hid"); get_items().append(it)
	save(); return true

func move_item(it: Dictionary, to_idx: int) -> void:
	for x in get_items():
		if x is Dictionary and int(x.get("c", 2)) == int(it["c"]) and int(x.get("idx", -1)) == to_idx: x["idx"] = it["idx"]; break
	it["idx"] = to_idx; save()

## Take a worn or carried piece out of the game for good.
func _drop_acc(it: Dictionary) -> void:
	if int(it.get("c", 1)) == 0:
		var h = get_heros().get(str(int(it.get("hid", -1))))
		if h is Dictionary: _slots(h)[int(it["idx"])] = null
		_drop_mirror(int(it.get("hid", -1)), int(it["idx"]))
	else:
		for i in range(get_items().size()): if is_same(get_items()[i], it): get_items().remove_at(i); break

## Gives back the silver spent on levels and one of each material of the quality.
func disassemble(it: Dictionary) -> void:
	var q := int(GameData.accessories.get(int(it["id"]), {}).get("quality", 1))
	_drop_acc(it); get_player()["silver"] = int(get_player().get("silver", 0)) + GameData.get_enhance_silver_cost(0, int(it.get("lv", 0)), q)
	for m in str(GameData.quality_refs.get(q, {}).get("item", "")).split("|", false): add_item(int(m), 1)
	save()

## Three carried pieces of one quality -> one new piece; the odds are the ones the page shows.
func reforge(trio: Array) -> Dictionary:
	var q := int(GameData.accessories.get(int(trio[0]["id"]), {}).get("quality", 1)); var ref: Dictionary = GameData.quality_refs.get(q, {}); var pre := false
	for t in trio: pre = pre or int(GameData.accessories.get(int(t["id"]), {}).get("suit", 0)) == 6; _drop_acc(t)
	get_player()["silver"] = int(get_player().get("silver", 0)) - int(ref.get("reforgeSilver", 0)); get_player()["gold"] = int(get_player().get("gold", 0)) - int(ref.get("reforgeGold", 0))
	var r := randf() * 100.0; var out: Array = []
	for d in preload("res://scripts/ui/pages/PagesForge.gd").reforge_odds(q, pre):
		out = d; r -= d[0]
		if r < 0.0: break
	var all: Array = GameData.accessories.values().filter(func(a): return int(a.get("quality", 1)) == out[1] and (int(a.get("suit", 0)) == 6) == out[2])
	var low := all.filter(func(a): return int(a.get("level", 1)) == 1); var pool := low if not low.is_empty() else all
	var id := int(pool.pick_random()["id"]) if not pool.is_empty() else int(trio[0]["id"])
	var it := {"c": 1, "idx": free_idx(1), "id": id, "lv": 0, "props": [], "refineProps": []}; get_items().append(it); save(); return it

## Price of one piece: ["silver", 100]
func sell_price(id: int) -> Array:
	var l := Pages.rewards(GameData.get_item(id).get("sell", "")); return l[0] if not l.is_empty() else ["silver", 1000]

func sell(it: Dictionary, count: int) -> Array:
	var n := 1 if int(it.get("c", 2)) == 1 else mini(int(it.get("s", 1)), count); var pr := sell_price(int(it["id"])); var gain: int = int(pr[1]) * n
	if int(it.get("c", 2)) == 1 or int(it.get("s", 1)) <= n: get_items().erase(it)
	else: it["s"] = int(it["s"]) - n
	get_player()[pr[0]] = int(get_player().get(pr[0], 0)) + gain; save()
	return [pr[0], gain]

## Open `count` boxes. Returns the rewards [[id, n]] (not granted yet) and removes the boxes.
func open_box(it: Dictionary, count: int) -> Array:
	var eff := str(GameData.get_item(int(it["id"])).get("useEffects", "")); var got := {}
	if int(it.get("s", 1)) <= count: get_items().erase(it)
	else: it["s"] = int(it["s"]) - count
	var add := func(k, n: int):
		if k == null: return
		var key_s: String = str(int(round(float(k)))) if (k is int or k is float) else str(k)
		if key_s.is_valid_float() and key_s.contains("."):
			key_s = str(int(round(float(key_s))))
		got[key_s] = int(got.get(key_s, 0)) + n
	var rx := RegEx.create_from_string("items=([^,)]+)"); var gx := RegEx.create_from_string("drop_groups=([0-9;]+)")
	for m in rx.search_all(eff): for r in Pages.rewards(m.get_string(1)): add.call(r[0], int(r[1]) * count)
	for m in gx.search_all(eff):
		for i in range(count): for g in m.get_string(1).split(";", false): _roll_group(int(g), add)
	save()
	return got.keys().map(func(k): return [k, got[k]])

func _roll_group(g: int, add: Callable) -> void:
	var by := func(t: Dictionary, q: int, lo := 0):
		var l: Array = t.values().filter(func(x): return int(x.get("quality", 1)) == q and int(x["id"]) >= lo)
		return l.pick_random()["id"] if not l.is_empty() else null
	var ac := GameData.accessories; var mt := GameData.materials; var ro := GameData.roles
	var pick := func(w: Array):
		var sum := 0.0
		for x in w: sum += x[0]
		var r := randf() * sum
		for x in w:
			r -= x[0]
			if r <= 0.0: return x[1]
		return w[-1][1]
	var card := {91: 3, 92: 4, 93: 5, 254: 6, 255: 7, 257: 8}; var ninja := {150: 1, 151: 2, 152: 3, 153: 4, 154: 5, 155: 6, 256: 7, 259: 8}
	if g >= 81 and g <= 88: add.call(by.call(ac, g - 80), 1); return
	if card.has(g): add.call(by.call(mt, card[g], 6100), 1); return
	if ninja.has(g): add.call(by.call(ro, ninja[g]), 1); return
	match g:
		156: add.call(by.call(ro, pick.call([[55.0, 1], [30.0, 2], [15.0, 3]])), 1)
		160: for i in range(5): add.call(randi_range(5041, 5049), 1)
		243, 244, 245:
			# [weight, list of ids | [table, quality]]
			var t: Array = {243: [[25.0, [6003, 6004, 6012, 6013]], [22.0, [6000, 6004, 6012, 6013]], [18.0, [6000, 6005, 6006, 6014, 6015]], [14.0, ["a", 2]], [9.0, ["a", 3]], [8.0, ["r", 2]], [4.0, ["r", 3]]],
				244: [[20.0, [6014, 6015, 6016, 6017]], [20.0, [6001, 6005, 6006, 6016, 6017]], [16.0, [5062]], [12.0, [5081, 5082, 5083]], [8.0, [5063]], [8.0, ["a", 4]], [8.0, ["m", 5]], [5.0, ["r", 4]], [3.0, ["gold", randi_range(10, 50)]]],
				245: [[0.01, ["gold", 1000]], [15.0, [6016, 6017]], [18.0, [6001, 6002, 6005, 6006, 6007, 6008]], [14.0, [5995, 5996, 5997, 5998, 5999]], [15.0, [5062, 5063]], [7.0, [5064]], [10.0, [6009, 6010, 6020, 6021, 6022]],
					[6.0, ["a", 4]], [6.0, ["m", 5]], [4.0, ["m", 6]], [3.0, ["r", 4]], [1.5, ["r", 5]], [0.49, ["r", 6]]]}[g]
			var x: Array = pick.call(t)
			if x[0] is String:
				if x[0] == "gold": add.call("gold", x[1])
				else: add.call(by.call({"a": ac, "m": mt, "r": ro}[x[0]], x[1], 6100 if x[0] == "m" else 0), 1)
			else: add.call(x.pick_random(), 1)
		246: add.call([6023, 6024, 6025].pick_random(), 1)
		_: add.call([6000, 6001, 6002, 5425].pick_random(), 1)

# === NINJA TRAINING / MERGING ===
## Highest training bonus [atk, def, hp, agi] at the ninja's level.
func train_caps(h: Dictionary) -> Array:
	var t: Dictionary = GameData.trainings.get(int(GameData.get_role(int(h.get("id", 0))).get("quality", 1)), {}); var n := int((int(h.get("lv", 1)) - 1) / float(maxi(1, int(t.get("trainLv", 1))))) + 1
	return ["atkLvUp", "defLvUp", "hpLvUp", "dexLvUp"].map(func(k): return int(t.get(k, 0)) * n)

## Uses `trainItem` scrolls and `trainSilver`. Scrolls 5996-5999 lower attack / defence / HP / agility and raise the rest, 5995 is random.
func train_hero(hero_key: String, item_id: int) -> bool:
	var h = get_heros().get(hero_key)
	if not (h is Dictionary): return false
	var t: Dictionary = GameData.trainings.get(int(GameData.get_role(int(h["id"])).get("quality", 1)), {})
	if int(get_player().get("silver", 0)) < int(t.get("trainSilver", 0)) or not consume_item(item_id, int(t.get("trainItem", 1))): return false
	get_player()["silver"] = int(get_player()["silver"]) - int(t.get("trainSilver", 0))
	var d: Array = []; var low := item_id - 5996
	for i in range(4):
		var down := i == low if low >= 0 else randi() % 2 == 0
		var r := str(t.get(["atk", "def", "hp", "dex"][i] + ("Reduce" if down else "Raise"), "1|2")).split("|")
		d.append(randi_range(int(r[0]), int(r[-1])) * (-1 if down else 1))
	h["tmptrainprops"] = d; save(); return true

func train_commit(hero_key: String, accept: bool) -> void:
	var h = get_heros().get(hero_key)
	if not (h is Dictionary): return
	var d = h.get("tmptrainprops", [])
	if accept and d is Array and d.size() >= 4:
		var cur: Array = h["props"] if h.get("props") is Array else []; var cap := train_caps(h)
		while cur.size() < 4: cur.append(0)
		for i in range(4): cur[i] = clampi(int(cur[i]) + int(d[i]), 0, maxi(int(cap[i]), int(cur[i])))
		h["props"] = cur
	h["tmptrainprops"] = []; save()

## Three ninjas of one quality become a random better one. Returns the new role id.
func merge_heroes(keys: Array) -> Dictionary:
	var q := 1
	for k in keys: q = maxi(q, int(GameData.get_role(int(get_heros()[k]["id"])).get("quality", 1)))
	var ref: Dictionary = GameData.quality_refs.get(q, {})
	for c in [["silver", "mergeSilver"], ["gold", "mergeGold"]]: get_player()[c[0]] = maxi(0, int(get_player().get(c[0], 0)) - int(ref.get(c[1], 0)))
	for k in keys: get_heros().erase(k)
	var ids := GameData.get_roles_by_min_quality(mini(8, q + 1)); var rid := int(ids.pick_random()["id"])
	var before := get_heros().keys(); add_hero(rid); save()
	return {"rid": rid, "key": get_heros().keys().filter(func(k): return not before.has(k))[0]}
