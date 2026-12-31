extends RefCounted
## Building upgrade and other small pages.
var p: Pages
var v

func _init(pages) -> void: p = pages; v = pages.v

func pages() -> Dictionary:
	return {"upgrade": [Pages.VIEW, open_upgrade]}

func open_upgrade(bid = null) -> void:
	var id: int = 1
	if bid is int or bid is float:
		id = int(bid)
	elif bid != null and str(bid).strip_edges().is_valid_float():
		id = int(round(float(str(bid).strip_edges())))
	var m: Dictionary = GameData.get_building_meta(id)
	if m.is_empty():
		p.close(Pages.VIEW)
		return
	var lv := SaveManager.get_building_lv(id)
	var res := p.ccb(Pages.VIEW, "upgrade", "scene/UpgradeInterface", Vector2.ZERO, func(): open_upgrade(id), 0.0)
	var o: Dictionary = res["outlets"]
	var icon_tex: Texture2D = GameData.ui("ibuilding", str(m.get("icon", "")))
	if icon_tex != null:
		var icon := CCBLoader.sprite(icon_tex, 0.5)
		CCBLoader.place(o["bgContainer"], icon, -200, 110, 0.5, 0)
	var reqs := str(m.get("upLevel", "")).split("|")
	var need := int(reqs[lv]) if lv < reqs.size() else -1
	var cost: Array = []
	for r in GameData._read_json_array("res://data/tables/BuildingRef.json"):
		if int(r["id"]) == id and int(r["level"]) == lv + 1: cost = Pages.rewards(r["upItem"])
	if cost.is_empty(): need = -1
	var desc_txt: String = str(m.get("desc", ""))
	if id in [1, 2, 17]:
		var cur_ur: float = SaveManager.get_ur_rate_pct(id, lv)
		if need >= 0:
			var next_ur: float = SaveManager.get_ur_rate_pct(id, lv + 1)
			desc_txt += "\nUR Rate: %.2f%% -> %.2f%% (Lv.10: 0.60%%)" % [cur_ur, next_ur]
		else:
			desc_txt += "\nUR Rate: %.2f%% (MAX)" % cur_ur
	p.set_text(o, "titleTF", m.get("name", "")); p.set_text(o, "txtTF", desc_txt)
	p.set_text(o, "lv0", "LV.%d" % lv); p.set_text(o, "lv1", "LV.MAX" if need < 0 else "LV.%d" % (lv + 1))
	for k in ["lv0", "lv1"]: o[k].add_theme_color_override("font_color", Color.WHITE); o[k].add_theme_constant_override("outline_size", 4); o[k].add_theme_color_override("font_outline_color", Color.BLACK)
	var ds := str(m.get("upDesc", "Silver Bonus|Duration")).split("|")
	p.set_text(o, "cTF0", "%s: %d" % [ds[0], SaveManager.get_building_produce(id, lv)])
	p.set_text(o, "uTF0", "%s: %s" % [ds[0], "MAX" if need < 0 else str(SaveManager.get_building_produce(id, lv + 1))])
	var mins := int(str(m.get("cd", "60")).split("|")[0])
	p.show(o, "cTF1", mins > 0 and ds.size() > 1); p.show(o, "uTF1", mins > 0 and ds.size() > 1)
	if ds.size() > 1:
		p.set_text(o, "cTF1", "%s: %d%s" % [ds[1], mins, p.text(6055)])
		p.set_text(o, "uTF1", "%s: %s" % [ds[1], "MAX" if need < 0 else "%d%s" % [mins, p.text(6055)]])
	p.set_text(o, "moneyTF", str(cost[0][1]) if need >= 0 else "0")
	var locked := need > p.lv()
	o["buzuContainer"].visible = need < 0 or locked
	p.show(o, "lock", locked); p.show(o, "gantanhao", need < 0)
	if need < 0: p.set_text(o, "upTF", p.text(3015))
	elif locked: p.set_text(o, "upTF", p.text(3008, [need]))
	var can := need >= 0 and not locked
	o["upleveBtn"].visible = can; o["gotoBtn"].visible = can
	p.click(o, "closeBtn", func(): p.close(Pages.VIEW))
	p.click(o, "gotoBtn", func(): p.go("4"))
	var short := false
	if can:
		for i in range(1, cost.size()):
			var c: Array = cost[i]
			if not str(c[0]).is_valid_int(): continue
			var x := -186.0 + 120.0 * (i - 1)
			var b := p.item_box(o["bgContainer"], c[0], 1, x, -180)
			var have := SaveManager.get_item_qty(int(c[0]))
			if have < int(c[1]): short = true
			var l := CCBLoader.label("%d/%d" % [have, int(c[1])], 18, Color8(156, 34, 29) if have < int(c[1]) else Color8(49, 145, 55), true)
			CCBLoader.place(o["bgContainer"], l, x, -224)
	p.click(o, "upleveBtn", func():
		if short: v.toast(p.text(3016)); return
		if int(SaveManager.get_player().get("silver", 0)) < int(cost[0][1]): v.toast("Not enough Silver."); return
		SaveManager.upgrade_building(id, cost)
		GameData.play_sfx("build")
		v.refresh_hud(); v.home.refresh_building(id)
		v.toast(p.text(3031, [m["name"], lv + 1])); open_upgrade(id))
