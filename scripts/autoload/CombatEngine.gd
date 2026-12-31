extends Node
## CombatEngine autoload — Full authentic v2.6.4 battle simulator
## Mirrors cocos-web/server/combatSim.js:
## - Deploy chakra links, Active Combos, Costumes, Training props, Gear/Wash/Suit bonuses
## - All skill buckets (Ninjutsu/Passive, Summon, Tailed Beast, Costume skill)
## - Skill Star (+4%/star) + Gear Skill Refine (+refineplus%) + Chakra restraint (1.15x / 0.90x)
## - Opening passives, DoT/HoT/delayed bombs, Stun, Silence, Dodge, Crit, Shield, Reflect,
##   Self-Heal/Recoil/Cleanse/Buffs, Counterattack (2001), Combo Backup, Death & Revive!

const WHEN_OPENING_BUF := 0
const WHEN_ATTACK := 2

var _expr_rx: RegEx

func _ready() -> void:
	_expr_rx = RegEx.new()
	_expr_rx.compile("^([a-zA-Z_][a-zA-Z0-9_]*)\\(([^)]*)\\)$")

func _parse_func_exprs(expr_str: String) -> Array:
	var out: Array = []
	if expr_str.is_empty():
		return out
	for part in expr_str.split("|"):
		var clean: String = part.strip_edges()
		var m := _expr_rx.search(clean)
		if m == null:
			continue
		var params: Dictionary = {}
		var inner: String = m.get_string(2)
		if not inner.is_empty():
			for kv in inner.split(","):
				var eq_pos: int = kv.find("=")
				if eq_pos == -1:
					continue
				params[kv.substr(0, eq_pos).strip_edges()] = kv.substr(eq_pos + 1).strip_edges()
		var ratios: Array = []
		if params.has("ratios"):
			for tok in str(params["ratios"]).split(";"):
				var ts: String = tok.strip_edges()
				if ts.is_valid_float():
					ratios.append(float(ts))
		out.append({
			"fn": m.get_string(1),
			"type": int(params.get("type", 0)),
			"when": int(params.get("when", 0)),
			"turn_num": maxi(1, int(params.get("turn_num", 1))),
			"act": int(params.get("act", 0)),
			"hp": int(params.get("hp", 0)),
			"ratios": ratios
		})
	return out

func _parse_skill(sid: int) -> Dictionary:
	var raw: Dictionary = GameData.get_skill(sid)
	if raw.is_empty():
		return {
			"id": 2000, "name": "Taijutsu Attack", "when": WHEN_ATTACK,
			"prob": 100, "times": 999, "has_hurt_b": true,
			"self_ops": [], "target_ops": [], "type": 0, "quality": 1
		}
	var hurt_b_s: String = str(raw.get("hpHurtB", "")).replace("|", "").strip_edges()
	var times_raw = raw.get("times", raw.get("limit", 999))
	var times_val: int = 999
	if str(times_raw).is_valid_int() and int(times_raw) > 0:
		times_val = int(times_raw)
	var prob_raw = raw.get("probability", raw.get("pro", 25))
	var prob_val: int = int(prob_raw) if str(prob_raw).is_valid_int() else 25
	return {
		"id": sid,
		"name": str(raw.get("alt", "Jutsu")),
		"when": int(raw.get("when", WHEN_ATTACK)),
		"prob": clampi(prob_val, 5, 100),
		"times": times_val,
		"has_hurt_b": not hurt_b_s.is_empty(),
		"self_ops": _parse_func_exprs(str(raw.get("alterSelf", ""))),
		"target_ops": _parse_func_exprs(str(raw.get("alterTarget", ""))),
		"type": int(raw.get("type", 0)),
		"quality": int(raw.get("quality", 1))
	}

func _is_chakra_restrained(a_ch: Array, b_ch: Array) -> bool:
	for ca_v in a_ch:
		var ca: int = int(ca_v)
		if ca <= 0:
			continue
		for cb_v in b_ch:
			var cb: int = int(cb_v)
			if cb <= 0:
				continue
			if ca + 1 == cb or (ca + 1 > 5 and cb == 1):
				return true
	return false

func _blank_buffs() -> Dictionary:
	return {
		"att_pct": 1.0,
		"def_pct": 1.0,
		"agi_pct": 1.0,
		"shield": 0,
		"reflect_pct": 0.0,
		"reflect_turns": 0,
		"reflect_sid": 0,
		"stun_turns": 0,
		"freeze_break": false,
		"silence_turns": 0,
		"revive": {},
		"pending_bomb": {},
		"dots": [],
		"timed": []
	}

func _build_player_fighter(hero: Dictionary, deploy_bonus: Dictionary) -> Dictionary:
	var rid: int = int(hero.get("id", 17))
	var r: Dictionary = GameData.get_role(rid)
	var st: Dictionary = GameData.calc_hero_stats(hero, deploy_bonus)
	var skill_ids: Array = []
	var sstar_map: Dictionary = {}
	var sstar_raw = hero.get("sstar", {})
	var sstar_dict: Dictionary = sstar_raw if sstar_raw is Dictionary else {}
	var sm = hero.get("skill", [])
	if sm is Array:
		for cat_i in range(sm.size()):
			var bkt = sm[cat_i]
			if not (bkt is Array):
				continue
			for slot_i in range(bkt.size()):
				var sv = bkt[slot_i]
				if sv == null:
					continue
				var sid: int = int(sv)
				if sid > 0 and sid != 2000 and GameData.skills.has(sid):
					if not skill_ids.has(sid):
						skill_ids.append(sid)
					var sk_star: int = int(sstar_dict.get("%d-%d" % [cat_i, slot_i], 0))
					sstar_map[sid] = maxi(int(sstar_map.get(sid, 0)), sk_star)

	# Add equipped costume skill if any
	var cid: int = int(hero.get("costume", 0))
	if cid > 0 and GameData.costumes.has(cid):
		var c_sid: int = int(GameData.costumes[cid].get("skill", 0))
		if c_sid > 0 and GameData.skills.has(c_sid) and not skill_ids.has(c_sid):
			skill_ids.push_front(c_sid)

	if skill_ids.is_empty():
		for tok in str(r.get("skill", "2000")).split("|"):
			if tok.strip_edges().is_valid_int():
				var sid2: int = int(tok.strip_edges())
				if sid2 > 0 and GameData.skills.has(sid2) and not skill_ids.has(sid2):
					skill_ids.append(sid2)
	if skill_ids.is_empty():
		skill_ids.append(2000)

	var chakras: Array = []
	var ch_raw = hero.get("chakra", null)
	if ch_raw is Array:
		for cv in ch_raw:
			if int(cv) > 0:
				chakras.append(int(cv))
	if chakras.is_empty():
		for tok in str(r.get("chakra", "1")).split("|"):
			if tok.strip_edges().is_valid_int() and int(tok.strip_edges()) > 0:
				chakras.append(int(tok.strip_edges()))

	var combo_raw = deploy_bonus.get("comboSkills", [])
	var combo_arr: Array = combo_raw if combo_raw is Array else []

	return {
		"id": rid,
		"name": str(r.get("alt", "Ninja #%d" % rid)),
		"xmlfile": GameData.get_hero_display_xml(hero),
		"lv": maxi(1, int(hero.get("lv", 1))),
		"att": int(st["att"]),
		"def": int(st["def"]),
		"max_hp": int(st["hp"]),
		"curr_hp": int(st["hp"]),
		"agi": int(st["agi"]),
		"chakras": chakras,
		"skills": skill_ids,
		"sstar_map": sstar_map,
		"refine_map": st.get("refine_map", {}),
		"combo_skills": combo_arr,
		"used_counts": {},
		"buffs": _blank_buffs()
	}

func _build_enemy_fighter(spec: Dictionary) -> Dictionary:
	var rid: int = int(spec.get("id", 9))
	var r: Dictionary = GameData.get_role(rid)
	var lv: int = maxi(1, int(spec.get("lv", 1)))
	var has_custom_gear: bool = spec.has("equip") or spec.has("qlv")
	var att: int = 12
	var def_v: int = 6
	var hp: int = 120
	var agi: int = 10
	if has_custom_gear:
		var est: Dictionary = GameData.calc_hero_stats(spec, {}, false)
		att = int(est["att"])
		def_v = int(est["def"])
		hp = int(est["hp"])
		agi = int(est["agi"])
	else:
		var scale: float = maxf(0.1, 1.0 + 0.1 * float(lv))
		att = maxi(10, int(round(float(r.get("att", 20)) * scale)))
		def_v = maxi(5, int(round(float(r.get("def", 20)) * scale)))
		hp = maxi(60, int(round(float(r.get("hp", 120)) * scale)))
		agi = maxi(8, int(round(float(r.get("agi", 20)) * scale)))

	var skill_ids: Array = []
	for tok in str(r.get("skill", "2000")).split("|"):
		if tok.strip_edges().is_valid_int():
			var sid: int = int(tok.strip_edges())
			if sid > 0 and GameData.skills.has(sid) and not skill_ids.has(sid):
				skill_ids.append(sid)
	if lv >= 20:
		var eskill_s: String = str(r.get("eskill", ""))
		var max_extra: int = mini(4, 1 + int(lv / 40))
		var added: int = 0
		for tok in eskill_s.split("|"):
			if added >= max_extra:
				break
			if tok.strip_edges().is_valid_int():
				var eid: int = int(tok.strip_edges())
				if eid > 0 and GameData.skills.has(eid) and not skill_ids.has(eid):
					skill_ids.append(eid)
					added += 1
	if skill_ids.is_empty():
		skill_ids.append(2000)

	var chakras: Array = []
	for tok in str(r.get("chakra", "1")).split("|"):
		if tok.strip_edges().is_valid_int() and int(tok.strip_edges()) > 0:
			chakras.append(int(tok.strip_edges()))

	return {
		"id": rid,
		"name": str(r.get("alt", "Enemy #%d" % rid)),
		"xmlfile": str(r.get("xmlfile", "mingren")),
		"lv": lv,
		"att": att,
		"def": def_v,
		"max_hp": hp,
		"curr_hp": hp,
		"agi": agi,
		"chakras": chakras,
		"skills": skill_ids,
		"sstar_map": {},
		"refine_map": {},
		"combo_skills": [],
		"used_counts": {},
		"buffs": _blank_buffs()
	}

func _buff_summary(buffs: Dictionary) -> Dictionary:
	return {
		"shield": int(buffs.get("shield", 0)) > 0,
		"reflect": int(buffs.get("reflect_turns", 0)) > 0,
		"stun": int(buffs.get("stun_turns", 0)) > 0,
		"silence": int(buffs.get("silence_turns", 0)) > 0,
		"dots": not (buffs.get("dots", []) as Array).is_empty(),
		"att_up": float(buffs.get("att_pct", 1.0)) > 1.01,
		"def_up": float(buffs.get("def_pct", 1.0)) > 1.01,
		"agi_up": float(buffs.get("agi_pct", 1.0)) > 1.01,
		"revive": not (buffs.get("revive", {}) as Dictionary).is_empty(),
	}

func _apply_opening_passives(f: Dictionary, side: int, idx: int, opp_idx: int, opp: Dictionary, log: Array) -> void:
	var buffs: Dictionary = f["buffs"]
	var triggered_names: Array = []
	var first_sid: int = 0
	for sid_v in f["skills"]:
		var sid: int = int(sid_v)
		var sk: Dictionary = _parse_skill(sid)
		if int(sk["when"]) != WHEN_OPENING_BUF:
			continue
		var did_effect: bool = false
		for op in sk["self_ops"]:
			var fn: String = str(op["fn"])
			var ratios: Array = op["ratios"]
			if fn == "recover":
				var hp_pct: int = int(op["hp"])
				if hp_pct <= 0 and ratios.size() > 1:
					hp_pct = int(ratios[1])
				buffs["revive"] = {"sid": sid, "name": sk["name"], "hp_pct": clampi(hp_pct if hp_pct > 0 else 20, 10, 100)}
				did_effect = true
			elif fn == "reflect":
				var turns: int = maxi(1, int(ratios[0]) if ratios.size() > 0 else 2)
				buffs["reflect_pct"] = (float(ratios[1]) if ratios.size() > 1 else 50.0) / 100.0
				buffs["reflect_turns"] = turns
				buffs["reflect_sid"] = sid
				did_effect = true
			elif fn == "alter":
				var t: int = int(op["type"])
				var last_r: float = float(ratios[ratios.size() - 1]) if not ratios.is_empty() else 120.0
				if t == 11:
					buffs["att_pct"] = float(buffs["att_pct"]) * (last_r / 100.0)
					did_effect = true
				elif t == 12:
					buffs["def_pct"] = float(buffs["def_pct"]) * (last_r / 100.0)
					did_effect = true
				elif t == 14:
					buffs["agi_pct"] = float(buffs["agi_pct"]) * (last_r / 100.0)
					did_effect = true
				elif t == 2:
					buffs["shield"] = int(buffs["shield"]) + maxi(100, int(round(float(f["max_hp"]) * 0.15)))
					did_effect = true
				elif t == 3 and int(op["when"]) == 1:
					var first_r: float = float(ratios[0]) if not ratios.is_empty() else 5.0
					buffs["dots"].append({"sid": sid, "pct_max_hp": -first_r, "turns": maxi(1, ratios.size()), "delay_only": false})
					did_effect = true
		for op in sk["target_ops"]:
			if str(op["fn"]) == "alter" and int(op["type"]) == 4:
				var ratios: Array = op["ratios"]
				var last_r: float = float(ratios[ratios.size() - 1]) if not ratios.is_empty() else 15.0
				buffs["pending_bomb"] = {"sid": sid, "pct_curr_hp": last_r, "turns": maxi(2, ratios.size())}
				did_effect = true
		if did_effect:
			if first_sid == 0:
				first_sid = sid
			triggered_names.append(str(sk["name"]))
	if not triggered_names.is_empty():
		log.append({
			"kind": "passive",
			"side": side,
			"sid": first_sid,
			"skill_type": 4,
			"skill_quality": int(GameData.get_skill(first_sid).get("quality", 1)),
			"status": 1,
			"a_idx": idx,
			"d_idx": opp_idx,
			"skill_name": "Passive: " + ", ".join(triggered_names),
			"dmg": 0, "crit": false, "dodge": false, "heal": 0, "reflect_dmg": 0, "reflect_sid": 0,
			"applied_buf_a": first_sid, "applied_buf_b": 0,
			"buffs_a": _buff_summary(buffs), "buffs_b": _buff_summary(opp["buffs"]),
			"a_hp": int(f["curr_hp"]), "a_max": int(f["max_hp"]),
			"d_hp": int(opp["curr_hp"]), "d_max": int(opp["max_hp"]),
			"ko": false
		})

func _tick_start_of_turn(f: Dictionary, side: int, idx: int, opp_idx: int, opp: Dictionary, log: Array) -> void:
	var buffs: Dictionary = f["buffs"]
	var dots: Array = buffs["dots"]
	if not dots.is_empty():
		var total_delta: int = 0
		var rem: Array = []
		for d in dots:
			d["turns"] = int(d["turns"]) - 1
			var delta: int = 0
			if (not bool(d.get("delay_only", false))) or int(d["turns"]) <= 0:
				if d.has("pct_curr_hp"):
					delta = -maxi(15, int(round(float(f["curr_hp"]) * float(d["pct_curr_hp"]) / 100.0)))
				elif d.has("pct_max_hp"):
					delta = int(round(float(f["max_hp"]) * float(d["pct_max_hp"]) / 100.0))
					if delta < 0: delta = mini(-10, delta)
					elif delta > 0: delta = maxi(10, delta)
			total_delta += delta
			if int(d["turns"]) > 0:
				rem.append(d)
		buffs["dots"] = rem
		if total_delta != 0:
			f["curr_hp"] = clampi(int(f["curr_hp"]) + total_delta, 0, int(f["max_hp"]))
			log.append({
				"kind": "dot" if total_delta < 0 else "hot",
				"side": 1 - side,
				"sid": 0, "skill_type": 0, "skill_quality": 1, "status": 1,
				"a_idx": opp_idx,
				"d_idx": idx,
				"skill_name": "Burn / Poison" if total_delta < 0 else "Regeneration",
				"dmg": -total_delta if total_delta < 0 else 0,
				"heal": total_delta if total_delta > 0 else 0,
				"crit": false, "dodge": false, "reflect_dmg": 0, "reflect_sid": 0,
				"applied_buf_a": 0, "applied_buf_b": 0,
				"buffs_a": _buff_summary(opp["buffs"]), "buffs_b": _buff_summary(buffs),
				"a_hp": int(opp["curr_hp"]), "a_max": int(opp["max_hp"]),
				"d_hp": int(f["curr_hp"]), "d_max": int(f["max_hp"]),
				"ko": int(f["curr_hp"]) <= 0
			})

	var next_timed: Array = []
	for tb in buffs["timed"]:
		tb["turns"] = int(tb["turns"]) - 1
		if int(tb["turns"]) <= 0:
			var k: String = str(tb["kind"])
			if k == "att": buffs["att_pct"] = 1.0
			elif k == "def": buffs["def_pct"] = 1.0
			elif k == "agi": buffs["agi_pct"] = 1.0
			elif k == "silence": buffs["silence_turns"] = 0
		else:
			next_timed.append(tb)
	buffs["timed"] = next_timed
	if int(buffs["reflect_turns"]) > 0:
		buffs["reflect_turns"] = int(buffs["reflect_turns"]) - 1
		if int(buffs["reflect_turns"]) <= 0:
			buffs["reflect_pct"] = 0.0

func _pick_attack_skill(f: Dictionary) -> Dictionary:
	if f.has("force_sid"): return _parse_skill(int(f["force_sid"]))
	var buffs: Dictionary = f["buffs"]
	if int(buffs["silence_turns"]) > 0:
		buffs["silence_turns"] = int(buffs["silence_turns"]) - 1
		return _parse_skill(2000)

	var eligible: Array = []
	var used: Dictionary = f["used_counts"]
	for sid_v in f["skills"]:
		var sid: int = int(sid_v)
		var sk: Dictionary = _parse_skill(sid)
		if int(sk["when"]) != WHEN_ATTACK:
			continue
		if int(used.get(sid, 0)) >= int(sk["times"]):
			continue
		# Guard pure heal skills until HP < 85%
		var is_pure_heal: bool = false
		if not bool(sk["has_hurt_b"]):
			for op in sk["self_ops"]:
				if str(op["fn"]) == "alter" and int(op["type"]) == 3 and not op["ratios"].is_empty() and float(op["ratios"][0]) < 0.0:
					is_pure_heal = true
					break
		if is_pure_heal and float(f["curr_hp"]) >= float(f["max_hp"]) * 0.85:
			continue
		eligible.append(sk)

	if not eligible.is_empty() and randf() < 0.72:
		var total_w: int = 0
		for sk in eligible:
			total_w += maxi(10, int(sk["prob"]))
		var r_pick: int = randi() % total_w
		var acc_w: int = 0
		for sk in eligible:
			acc_w += maxi(10, int(sk["prob"]))
			if r_pick < acc_w:
				return sk
		return eligible[0]
	return _parse_skill(2000)

func _handle_death_or_revive(f: Dictionary, side: int, idx: int, opp_idx: int, opp: Dictionary, log: Array) -> bool:
	if int(f["curr_hp"]) > 0:
		return false
	var buffs: Dictionary = f["buffs"]
	var rev: Dictionary = buffs["revive"]
	if not rev.is_empty():
		buffs["revive"] = {}
		var rev_hp: int = maxi(30, int(round(float(f["max_hp"]) * float(rev.get("hp_pct", 20)) / 100.0)))
		f["curr_hp"] = mini(int(f["max_hp"]), rev_hp)
		log.append({
			"kind": "revive",
			"side": side,
			"sid": int(rev.get("sid", 0)), "skill_type": 4, "skill_quality": 6, "status": 1,
			"a_idx": idx,
			"d_idx": opp_idx,
			"skill_name": "REVIVE: " + str(rev.get("name", "Rebirth")),
			"dmg": 0, "heal": rev_hp, "crit": false, "dodge": false, "reflect_dmg": 0, "reflect_sid": 0,
			"applied_buf_a": 0, "applied_buf_b": 0,
			"buffs_a": _buff_summary(buffs), "buffs_b": _buff_summary(opp["buffs"]),
			"a_hp": int(f["curr_hp"]), "a_max": int(f["max_hp"]),
			"d_hp": int(opp["curr_hp"]), "d_max": int(opp["max_hp"]),
			"ko": false
		})
		return false
	return true

## opts: squad = hero keys fighting instead of the deployed team, hp0 / hp1 = starting HP rates (0..1).
## The fixed fight of the opening story (TiroData.setCombat 1). `rows`: [side, sid, damage] a hit, ["talk", id] a dialogue, ["swap", side] the next ninja steps in.
func scripted_battle(teams: Array, rows: Array, rewards: Dictionary = {}) -> Dictionary:
	var t: Array = teams.map(func(l): return l.map(func(m):
		var f := _build_player_fighter({"id": m[0], "lv": 1, "qlv": 0, "skill": [[2000], [], []]}, {}); f["max_hp"] = m[1]; f["curr_hp"] = m[1]; return f))
	var at := [0, 0]; var log: Array = []; var none := _buff_summary(_blank_buffs())
	for r in rows:
		if r[0] is String: log.append({"kind": r[0], "side": 0 if r[0] == "talk" else int(r[1]), "tid": int(r[1])})
		if r[0] is String and r[0] == "swap": at[r[1]] += 1
		if r[0] is String: continue
		var s: int = r[0]; var d := 1 - s; var a: Dictionary = t[s][at[s]]; var e: Dictionary = t[d][at[d]]; var sk := _parse_skill(r[1])
		e["curr_hp"] = maxi(0, int(e["curr_hp"]) - int(r[2]))
		log.append({"kind": "attack", "side": s, "sid": r[1], "skill_type": int(sk["type"]), "skill_quality": int(sk["quality"]), "status": 3, "turn_num": 0, "a_idx": at[s], "d_idx": at[d], "skill_name": str(sk["name"]),
			"dmg": r[2], "crit": true, "dodge": false, "heal": 0, "recoil": 0, "reflect_dmg": 0, "reflect_sid": 0, "applied_buf_a": 0, "applied_buf_b": 0, "buffs_a": none, "buffs_b": none,
			"a_hp": int(a["curr_hp"]), "a_max": int(a["max_hp"]), "d_hp": int(e["curr_hp"]), "d_max": int(e["max_hp"]), "ko": int(e["curr_hp"]) <= 0})
		if int(e["curr_hp"]) <= 0 and at[d] < t[d].size() - 1: at[d] += 1
	return {"win": true, "team0": t[0], "team1": t[1], "log": log, "rewards": rewards.duplicate(true)}

func simulate_battle(enemy_specs: Array, rewards: Dictionary = {}, opts: Dictionary = {}) -> Dictionary:
	var deploy_bonus: Dictionary = SaveManager.get_deploy_stat_bonuses()
	var heros: Dictionary = SaveManager.get_heros()
	var team0: Array = []
	for hk in opts.get("squad", SaveManager.get_deploy_keys()):
		if hk == null:
			continue
		var h = heros.get(GameData.hkey(hk), null)
		if h is Dictionary:
			team0.append(_build_player_fighter(h, deploy_bonus))
	for h in opts.get("heroes", []): team0.append(_build_player_fighter(h, {}))
	if team0.is_empty():
		team0.append(_build_player_fighter({"id": 17, "lv": 1, "qlv": 0, "skill": [[1125], [], []]}, deploy_bonus))

	var team1: Array = []
	for spec in enemy_specs:
		if spec is Dictionary:
			team1.append(_build_enemy_fighter(spec))
	if team1.is_empty():
		team1.append(_build_enemy_fighter({"id": 9, "lv": 1}))

	for pair in [[team0, opts.get("hp0", [])], [team1, opts.get("hp1", [])]]:
		for k in range(mini(pair[0].size(), pair[1].size())):
			pair[0][k]["curr_hp"] = maxi(1, int(float(pair[0][k]["max_hp"]) * float(pair[1][k])))

	if bool(opts.get("preview", false)): # costume demonstration: one use of the skill, one plain hit
		for t in [team0[0], team1[0]]: t["max_hp"] = 2000; t["curr_hp"] = 2000
		team0[0]["agi"] = int(team1[0]["agi"]) + 1; team1[0]["skills"] = [2000]; team0[0]["force_sid"] = int(team0[0]["skills"][0])

	var log: Array = []
	var i0: int = 0
	var i1: int = 0
	var star_rate: float = GameData.get_const_float("SKILL_STAR_UP_RATE", 0.04)

	_apply_opening_passives(team0[0], 0, 0, 0, team1[0], log)
	_apply_opening_passives(team1[0], 1, 0, 0, team0[0], log)

	var turn: int = 0 if int(team0[0]["agi"]) >= int(team1[0]["agi"]) else 1
	var steps: int = 0

	while i0 < team0.size() and i1 < team1.size() and steps < 150:
		steps += 1
		var atk: Dictionary = team0[i0] if turn == 0 else team1[i1]
		var def_f: Dictionary = team1[i1] if turn == 0 else team0[i0]
		var a_idx: int = i0 if turn == 0 else i1
		var d_idx: int = i1 if turn == 0 else i0
		var a_buffs: Dictionary = atk["buffs"]
		var d_buffs: Dictionary = def_f["buffs"]

		_tick_start_of_turn(atk, turn, a_idx, d_idx, def_f, log)
		if _handle_death_or_revive(atk, turn, a_idx, d_idx, def_f, log):
			if turn == 0:
				i0 += 1
				if i0 < team0.size():
					_apply_opening_passives(team0[i0], 0, i0, i1, team1[i1], log)
			else:
				i1 += 1
				if i1 < team1.size():
					_apply_opening_passives(team1[i1], 1, i1, i0, team0[i0], log)
			turn = 1 - turn
			continue

		if int(a_buffs["stun_turns"]) > 0:
			a_buffs["stun_turns"] = int(a_buffs["stun_turns"]) - 1
			log.append({
				"kind": "stun", "side": turn, "a_idx": a_idx, "d_idx": d_idx,
				"sid": 0, "skill_type": 0, "skill_quality": 1, "status": 1, "turn_num": steps,
				"skill_name": "Stunned!", "dmg": 0, "heal": 0, "crit": false, "dodge": false, "reflect_dmg": 0, "reflect_sid": 0,
				"applied_buf_a": 0, "applied_buf_b": 0,
				"buffs_a": _buff_summary(a_buffs), "buffs_b": _buff_summary(d_buffs),
				"a_hp": int(atk["curr_hp"]), "a_max": int(atk["max_hp"]),
				"d_hp": int(def_f["curr_hp"]), "d_max": int(def_f["max_hp"]),
				"ko": false
			})
			turn = 1 - turn
			continue

		var sk: Dictionary = _pick_attack_skill(atk)
		var sid: int = int(sk["id"])
		var used: Dictionary = atk["used_counts"]
		used[sid] = int(used.get(sid, 0)) + 1

		var eff_att: float = float(atk["att"]) * float(a_buffs["att_pct"])
		var eff_def: float = float(def_f["def"]) * float(d_buffs["def_pct"])
		var eff_agi_a: float = float(atk["agi"]) * float(a_buffs["agi_pct"])
		var eff_agi_b: float = float(def_f["agi"]) * float(d_buffs["agi_pct"])

		var can_dodge: bool = bool(sk["has_hurt_b"])
		var dodge_ch: float = clampf(0.08 + (eff_agi_b - eff_agi_a) / maxf(100.0, eff_agi_a + eff_agi_b) * 0.2, 0.04, 0.28)
		var is_dodge: bool = can_dodge and randf() < dodge_ch

		var crit_ch: float = clampf(0.18 + maxf(0.0, eff_agi_a - eff_agi_b) / maxf(100.0, eff_agi_a + eff_agi_b) * 0.25, 0.12, 0.45)
		var is_crit: bool = (not is_dodge) and randf() < crit_ch

		var target_dmg: int = 0
		var self_hp_delta: int = 0
		var reflect_dmg: int = 0

		var applied_buf_a: int = 0
		var applied_buf_b: int = 0
		var reflect_sid_hit: int = 0

		if not is_dodge:
			var star_lv: int = int(atk["sstar_map"].get(sid, 0))
			var ref_pct: float = float(atk["refine_map"].get(sid, 0)) / 100.0
			var skill_mult: float = (1.0 + star_rate * float(star_lv)) * (1.0 + ref_pct)
			var ch_mult: float = 1.0
			if _is_chakra_restrained(atk["chakras"], def_f["chakras"]):
				ch_mult = 1.15
			elif _is_chakra_restrained(def_f["chakras"], atk["chakras"]):
				ch_mult = 0.90

			var t_ops: Array = sk["target_ops"]
			if t_ops.is_empty() and bool(sk["has_hurt_b"]):
				target_dmg = maxi(15, int(round((eff_att * 1.85 - eff_def * 0.45) * skill_mult * ch_mult * (1.45 if is_crit else 1.0) * randf_range(0.92, 1.08))))
			for op in t_ops:
				var fn: String = str(op["fn"])
				var ratios: Array = op["ratios"]
				var r0: float = float(ratios[0]) if not ratios.is_empty() else 100.0
				var r_last: float = float(ratios[ratios.size() - 1]) if not ratios.is_empty() else r0
				if fn == "alter":
					var t: int = int(op["type"])
					if t == 0 or t == 1:
						target_dmg += maxi(15, int(round((eff_att * 1.85 - eff_def * 0.45) * (r0 / 100.0) * skill_mult * ch_mult * (1.45 if is_crit else 1.0) * randf_range(0.92, 1.08))))
					elif t == 21:
						target_dmg += maxi(20, int(round(eff_att * 1.85 * ((r0 if r0 > 0.0 else 200.0) / 100.0) * skill_mult * ch_mult * (1.45 if is_crit else 1.0) * randf_range(0.92, 1.08))))
					elif t == 3:
						var pct3: float = maxf(1.0, r0 if r0 > 0.0 else 4.0)
						if int(op["when"]) == 1:
							d_buffs["dots"].append({"sid": sid, "pct_max_hp": -pct3, "turns": maxi(2, ratios.size()), "delay_only": false})
						else:
							target_dmg += maxi(15, int(round(float(def_f["max_hp"]) * pct3 / 100.0)))
					elif t == 4:
						var pct4: float = maxf(2.0, r_last if r_last > 0.0 else 15.0)
						if int(op["when"]) == 1:
							d_buffs["dots"].append({"sid": sid, "pct_curr_hp": pct4, "turns": maxi(2, ratios.size()), "delay_only": true})
						else:
							target_dmg += maxi(15, int(round(float(def_f["curr_hp"]) * pct4 / 100.0)))
					elif t == 11:
						d_buffs["att_pct"] = minf(float(d_buffs["att_pct"]), (r0 if r0 > 0.0 else 75.0) / 100.0)
						d_buffs["timed"].append({"sid": sid, "turns": maxi(2, ratios.size()), "kind": "att"})
					elif t == 14:
						d_buffs["agi_pct"] = minf(float(d_buffs["agi_pct"]), (r0 if r0 > 0.0 else 60.0) / 100.0)
						d_buffs["timed"].append({"sid": sid, "turns": maxi(2, ratios.size()), "kind": "agi"})
				elif fn == "ban_action":
					d_buffs["stun_turns"] = maxi(int(d_buffs["stun_turns"]), int(op["turn_num"]))
					d_buffs["freeze_break"] = int(op["act"]) == 1
				elif fn == "ban_skill":
					d_buffs["silence_turns"] = maxi(int(d_buffs["silence_turns"]), int(op["turn_num"]))
					d_buffs["timed"].append({"sid": sid, "turns": int(op["turn_num"]), "kind": "silence"})

			var pb: Dictionary = a_buffs["pending_bomb"]
			if not pb.is_empty():
				a_buffs["pending_bomb"] = {}
				d_buffs["dots"].append({"sid": int(pb["sid"]), "pct_curr_hp": float(pb["pct_curr_hp"]), "turns": int(pb["turns"]), "delay_only": true})

			if target_dmg > 0:
				if int(d_buffs["shield"]) > 0:
					var absorbed: int = mini(int(d_buffs["shield"]), target_dmg)
					d_buffs["shield"] = int(d_buffs["shield"]) - absorbed
					target_dmg -= absorbed
				var actual_dmg: int = mini(int(def_f["curr_hp"]), maxi(10, target_dmg))
				def_f["curr_hp"] = int(def_f["curr_hp"]) - actual_dmg
				target_dmg = actual_dmg
				if bool(d_buffs["freeze_break"]) and int(d_buffs["stun_turns"]) > 0:
					d_buffs["stun_turns"] = 0
					d_buffs["freeze_break"] = false
				if float(d_buffs["reflect_pct"]) > 0.0 and int(def_f["curr_hp"]) > 0 and int(atk["curr_hp"]) > 0:
					reflect_dmg = mini(int(atk["curr_hp"]), maxi(1, int(round(float(actual_dmg) * float(d_buffs["reflect_pct"]) * 0.4))))
					atk["curr_hp"] = int(atk["curr_hp"]) - reflect_dmg
					reflect_sid_hit = int(d_buffs.get("reflect_sid", 0))

			# Self operations (Heal, Cleanse, Buffs, Shield, Reflect, Recoil)
			for op in sk["self_ops"]:
				var fn: String = str(op["fn"])
				var ratios: Array = op["ratios"]
				var r0: float = float(ratios[0]) if not ratios.is_empty() else -10.0
				if fn == "alter":
					var t: int = int(op["type"])
					if t == 3:
						if r0 < 0.0:
							self_hp_delta += maxi(20, int(round(float(atk["max_hp"]) * absf(r0) / 100.0)))
						else:
							self_hp_delta -= maxi(10, int(round(float(atk["max_hp"]) * r0 / 100.0)))
					elif t == 4:
						self_hp_delta -= int(round(float(atk["curr_hp"]) * clampf(r0 if r0 > 0.0 else 50.0, 5.0, 95.0) / 100.0))
					elif t == 11:
						a_buffs["att_pct"] = maxf(float(a_buffs["att_pct"]), (r0 if r0 > 0.0 else 130.0) / 100.0)
						a_buffs["timed"].append({"sid": sid, "turns": maxi(2, ratios.size()), "kind": "att"})
					elif t == 12:
						a_buffs["def_pct"] = maxf(float(a_buffs["def_pct"]), (r0 if r0 > 0.0 else 130.0) / 100.0)
						a_buffs["timed"].append({"sid": sid, "turns": maxi(2, ratios.size()), "kind": "def"})
					elif t == 14:
						a_buffs["agi_pct"] = maxf(float(a_buffs["agi_pct"]), (r0 if r0 > 0.0 else 200.0) / 100.0)
						a_buffs["timed"].append({"sid": sid, "turns": maxi(2, ratios.size()), "kind": "agi"})
					elif t == 2:
						a_buffs["shield"] = int(a_buffs["shield"]) + maxi(80, int(round(float(atk["max_hp"]) * 0.12)))
				elif fn == "debuff":
					var kept: Array = []
					for d in a_buffs["dots"]:
						if float(d.get("pct_max_hp", 0.0)) > 0.0:
							kept.append(d)
					a_buffs["dots"] = kept
					a_buffs["silence_turns"] = 0
				elif fn == "reflect":
					a_buffs["reflect_pct"] = (float(ratios[1]) if ratios.size() > 1 else 50.0) / 100.0
					a_buffs["reflect_turns"] = maxi(1, int(ratios[0]) if not ratios.is_empty() else 2)
					a_buffs["reflect_sid"] = sid

			if self_hp_delta > 0:
				var actual_heal: int = mini(int(atk["max_hp"]) - int(atk["curr_hp"]), self_hp_delta)
				atk["curr_hp"] = int(atk["curr_hp"]) + maxi(0, actual_heal)
				self_hp_delta = maxi(0, actual_heal)
			elif self_hp_delta < 0:
				var recoil: int = mini(maxi(0, int(atk["curr_hp"]) - 1), abs(self_hp_delta))
				atk["curr_hp"] = int(atk["curr_hp"]) - recoil
				self_hp_delta = -recoil

		var raw_sk_ref: Dictionary = GameData.get_skill(sid)
		if not is_dodge:
			if not str(raw_sk_ref.get("bufA", "")).is_empty(): applied_buf_a = sid
			if not str(raw_sk_ref.get("bufB", "")).is_empty(): applied_buf_b = sid
		var label_prefix: String = ""
		var sk_type: int = int(sk["type"])
		if sk_type == 1: label_prefix = "[Summon] "
		elif sk_type == 3: label_prefix = "[Beast] "
		log.append({
			"kind": "attack",
			"side": turn,
			"sid": sid,
			"skill_type": sk_type,
			"skill_quality": int(sk["quality"]),
			"status": 2 if is_dodge else (3 if is_crit else 1),
			"turn_num": steps,
			"a_idx": a_idx,
			"d_idx": d_idx,
			"skill_name": label_prefix + str(sk["name"]),
			"dmg": target_dmg,
			"crit": is_crit,
			"dodge": is_dodge,
			"heal": self_hp_delta if self_hp_delta > 0 else 0,
			"recoil": -self_hp_delta if self_hp_delta < 0 else 0,
			"reflect_dmg": reflect_dmg,
			"reflect_sid": reflect_sid_hit,
			"applied_buf_a": applied_buf_a,
			"applied_buf_b": applied_buf_b,
			"buffs_a": _buff_summary(a_buffs),
			"buffs_b": _buff_summary(d_buffs),
			"a_hp": int(atk["curr_hp"]),
			"a_max": int(atk["max_hp"]),
			"d_hp": int(def_f["curr_hp"]),
			"d_max": int(def_f["max_hp"]),
			"ko": int(def_f["curr_hp"]) <= 0
		})

		# Counterattack or Deploy Combo Backup Skill
		if (not is_dodge) and int(def_f["curr_hp"]) > 0 and int(atk["curr_hp"]) > 0 and int(d_buffs["stun_turns"]) <= 0:
			var roll: float = randf()
			var c_skills: Array = def_f["combo_skills"]
			if not c_skills.is_empty() and roll < 0.14:
				var c_sid: int = int(c_skills[randi() % c_skills.size()])
				var c_sk: Dictionary = _parse_skill(c_sid)
				var c_ratio: float = 1.30
				if not c_sk["target_ops"].is_empty() and not c_sk["target_ops"][0]["ratios"].is_empty():
					c_ratio = float(c_sk["target_ops"][0]["ratios"][0]) / 100.0
				var c_dmg: int = mini(int(atk["curr_hp"]), maxi(15, int(round((float(def_f["att"]) * 1.4 - float(atk["def"]) * 0.4) * c_ratio))))
				atk["curr_hp"] = int(atk["curr_hp"]) - c_dmg
				log.append({
					"kind": "combo", "side": 1 - turn, "a_idx": d_idx, "d_idx": a_idx,
					"sid": c_sid, "skill_type": int(c_sk["type"]), "skill_quality": int(c_sk["quality"]), "status": 1, "turn_num": steps,
					"skill_name": "COMBO: " + str(c_sk["name"]),
					"dmg": c_dmg, "crit": false, "dodge": false, "heal": 0, "reflect_dmg": 0, "reflect_sid": 0,
					"applied_buf_a": 0, "applied_buf_b": 0,
					"buffs_a": _buff_summary(d_buffs), "buffs_b": _buff_summary(a_buffs),
					"a_hp": int(def_f["curr_hp"]), "a_max": int(def_f["max_hp"]),
					"d_hp": int(atk["curr_hp"]), "d_max": int(atk["max_hp"]),
					"ko": int(atk["curr_hp"]) <= 0
				})
			elif roll < 0.18:
				var cnt_dmg: int = mini(int(atk["curr_hp"]), maxi(10, int(round((float(def_f["att"]) * 1.2 - float(atk["def"]) * 0.5) * 0.5))))
				atk["curr_hp"] = int(atk["curr_hp"]) - cnt_dmg
				log.append({
					"kind": "counter", "side": 1 - turn, "a_idx": d_idx, "d_idx": a_idx,
					"sid": 2001, "skill_type": 0, "skill_quality": 1, "status": 1, "turn_num": steps,
					"skill_name": "COUNTER: Strike Back",
					"dmg": cnt_dmg, "crit": false, "dodge": false, "heal": 0, "reflect_dmg": 0, "reflect_sid": 0,
					"applied_buf_a": 0, "applied_buf_b": 0,
					"buffs_a": _buff_summary(d_buffs), "buffs_b": _buff_summary(a_buffs),
					"a_hp": int(def_f["curr_hp"]), "a_max": int(def_f["max_hp"]),
					"d_hp": int(atk["curr_hp"]), "d_max": int(atk["max_hp"]),
					"ko": int(atk["curr_hp"]) <= 0
				})

		# Handle Death / Revive
		if _handle_death_or_revive(def_f, 1 - turn, d_idx, a_idx, atk, log):
			if turn == 0:
				i1 += 1
				if i1 < team1.size():
					_apply_opening_passives(team1[i1], 1, i1, i0, team0[i0], log)
			else:
				i0 += 1
				if i0 < team0.size():
					_apply_opening_passives(team0[i0], 0, i0, i1, team1[i1], log)

		if _handle_death_or_revive(atk, turn, a_idx, d_idx, def_f, log):
			if turn == 0:
				i0 += 1
				if i0 < team0.size():
					_apply_opening_passives(team0[i0], 0, i0, i1, team1[i1], log)
			else:
				i1 += 1
				if i1 < team1.size():
					_apply_opening_passives(team1[i1], 1, i1, i0, team0[i0], log)

		turn = 1 - turn

	var win: bool = false
	if i1 >= team1.size():
		win = true
	elif i0 >= team0.size():
		win = false
	else:
		var pct0: float = 0.0
		var pct1: float = 0.0
		for k in range(i0, team0.size()):
			pct0 += float(team0[k]["curr_hp"]) / maxf(1.0, float(team0[k]["max_hp"]))
		for k in range(i1, team1.size()):
			pct1 += float(team1[k]["curr_hp"]) / maxf(1.0, float(team1[k]["max_hp"]))
		win = pct0 >= pct1

	var rw: Dictionary = rewards.duplicate()
	if not rw.has("rxp"):
		rw["rxp"] = maxi(60, int(rw.get("exp", 30)) * 8)

	if bool(opts.get("preview", false)):
		var demo: Array = []
		for side in [0, 1]:
			for ev in log:
				if str(ev.get("kind", "attack")) == "attack" and int(ev.get("side", 0)) == side: demo.append(ev); break
		log = demo; win = true
	return {
		"win": win,
		"team0": team0,
		"team1": team1,
		"log": log,
		"rewards": rw
	}
