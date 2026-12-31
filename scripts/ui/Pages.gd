extends RefCounted
class_name Pages
## Page router: same five layers and page names as cocos-web
## (MainView, ContentLayer, ContentView, PromptLayer, PromptView).
## Opening a page on a layer closes every layer above it; closing it returns to the page below.

enum { MAIN, CONTENT, VIEW, PROMPT, TIP }
const W := 1280.0
const H := 640.0
const DIM := 150.0 / 255.0
const TRANSIENT := ["game", "gameLoad", "ninJaRoomSelect", "NinJaCraneSelect", "login"]

const HELP := {
	# name: [ccb, boxes, circles, [text ids]]
	"examHelp": ["ExamHelp", 1, 0, [3097]], "newExamHelp": ["NewExamHelp", 1, 0, [3302]],
	"questHelp": ["QuestHelp", 1, 0, [3107]], "houYuanTuanHelp": ["HouYuanTuanHelp", 1, 2, [3100, 3101]],
	"jingJiChangHelp": ["JingJiChangHelp", 0, 0, [3102, 3226]], "laMianGuanHelp": ["LaMianGuanHelp", 1, 0, [3103, 3104]],
	"paiBingHelp": ["PaiBingHelp", 0, 0, [3105]], "renYingTangHelp": ["RenYingTangHelp", 0, 0, [3110]],
	"roomHelp": ["RoomHelp", 0, 0, [3111]], "craneHelp": ["CraneHelp", 0, 0, [3227]],
	"shiYanShiHelp": ["ShiYanShiHelp", 3, 0, [3113, 3112]], "shiYanShiHelp1": ["ShiYanShiHelp1", 3, 0, [3114, 3115]],
	"shiYanShiHelp2": ["ShiYanShiHelp2", 0, 0, [3116, 3117]], "tongLingHelp": ["TongLingHelp", 0, 0, [3118]],
	"waBaoHelp": ["DuoBaoHelp", 1, 1, [3096, 3095]], "weiShouJiTanHelp": ["WeiShouJiTanHelp", 2, 0, [3119, 3120]],
	"wenQuanHelp": ["WenQuanHelp", 0, 0, [3121]], "hlepXueXi": ["XueXiaoHelp", 0, 0, [3122, 3123, 6001, 6022, 6021]],
	"zuHeJiHelp": ["ZuHeJiHelp", 0, 1, [3124, 3125]], "RanSYZHelp": ["RanSYZHelp", 3, 0, [3108, 3109]],
	"HDWeiShouHelp": ["HDWeiShouHelp", 3, 0, [3098, 3099]], "JuntuanHelp": ["JuntuanHelp", 1, 0, [6128]],
	"JuntuanMainHelp": ["JuntuanMainHelp", 0, 0, [6128]], "JuntuanWarHelp": ["JuntuanWarHelp", 0, 0, [6233]],
}
## Page -> help overlay opened by its "?" button (and automatically on the first visit).
const PAGE_HELP := {"1": "roomHelp", "17": "craneHelp", "2": "hlepXueXi", "3": "laMianGuanHelp", "4": "waBaoHelp", "5": "tongLingHelp",
	"6": "wenQuanHelp", "7": "jingJiChangHelp", "8": "shiYanShiHelp", "9": "examHelp", "16": "newExamHelp", "10": "weiShouJiTanHelp",
	"11": "questHelp", "12": "renYingTangHelp", "15": "renYingTangHelp", "13": "HDWeiShouHelp", "14": "areaHelp", "paibing": "paiBingHelp",
	"RSYZ": "RanSYZHelp", "houyuantuan": "houYuanTuanHelp", "zuheji": "zuHeJiHelp", "juntuan": "JuntuanHelp",
	"juntuanMain": "JuntuanMainHelp", "juntuanWar": "JuntuanWarHelp", "JuntuanWarSceneNoOpen": "JuntuanWarHelp"}

var v
var host: Array[Control] = []
var cur: Array = [{"name": "home"}, {}, {}, {}, {}]
var main_list: Array = [{"name": "home"}]
var texts := {}
var npc_talk := {}
var show_quest_mark := true
var help_anchor: Control = null    # node some helps point at (first deploy button, first arena rival…)
var help_points: Array = []        # claw price boxes for roomHelp / craneHelp
var openers := {}                  # page name -> [layer, Callable(arg)]
var mods: Array = []

func _init(village) -> void:
	v = village
	for r in GameData._read_json_array("res://data/tables/Text.json"):
		texts[int(r["id"])] = str(r["text"])
	for r in GameData._read_json_array("res://data/tables/NpcTalk.json"):
		var k := int(r["id"])
		if not npc_talk.has(k): npc_talk[k] = []
		npc_talk[k].append(r)

## Called by Village once its layers exist.
func setup(layers: Array) -> void:
	host.assign(layers)
	_register_existing()
	for h in HELP: openers[h] = [PROMPT, func(_a): show_help(h)]
	for path in ["PagesPrompt", "PagesStory", "PagesEvent", "PagesArea", "PagesWar", "PagesClan", "PagesBuild", "PagesLab", "PagesCrane", "PagesNinja", "PagesBag", "PagesForge", "PagesAdventure", "PagesSocial", "PagesAid", "PagesMisc", "PagesTiro"]:
		var full := "res://scripts/ui/pages/%s.gd" % path
		if ResourceLoader.exists(full):
			var m = load(full).new(self)
			mods.append(m)
			openers.merge(m.pages(), true)

func _register_existing() -> void:
	openers.merge({
		"home": [MAIN, func(_a): go_home()],
		"1": [MAIN, func(_a): v.econ.open_claw([], false)], "17": [MAIN, func(_a): v.econ.open_claw([], true)],
		"2": [MAIN, func(_a): v.pvp.open_school()], "3": [MAIN, func(_a): v.pvp.open_ramen()],
		"5": [MAIN, func(_a): v.pvp.open_summon_school()], "6": [MAIN, func(_a): v.pvp.open_hotspring()],
		"7": [MAIN, func(_a): v.pvp.open_arena()], "8": [MAIN, func(a): v.econ.open_lab(int(a) if a != null else -1)],
		"9": [MAIN, func(_a): v.pvp.open_towers(false)], "16": [MAIN, func(_a): v.pvp.open_towers(true)],
		"10": [MAIN, func(_a): v.pvp.open_beast_altar()], "12": [MAIN, func(_a): v.pvp.open_halls(false)],
		"15": [MAIN, func(_a): v.pvp.open_halls(true)], "13": [MAIN, func(_a): v.pvp.open_beasts(false)],
		"14": [MAIN, func(_a): v.pvp.open_battleground()],
		"huoban": [VIEW, func(_a): v.core.open_ninjas("")], "costume": [VIEW, func(_a): v.core.open_costumes("")],
		"huodong": [VIEW, func(_a): v.econ.open_events()], "JChuodong": [VIEW, func(_a): v.econ.open_events()],
		"email": [VIEW, func(_a): v.pvp.open_mail()],
	})

# === ROUTER ===
func lv() -> int: return maxi(1, int(SaveManager.get_player().get("lv", 1)))

func go(page: String, arg = null) -> void:
	if page.is_valid_int():
		var b := GameData.get_building_meta(int(page))
		var need := int(str(b.get("upLevel", "1")).split("|")[0])
		if lv() < need:
			v.toast(text(3036, [str(b.get("name", "")), need])); return
	match page:
		"RSYZ": if lv() < 35: v.toast(text(3036, [text(6068), 35])); return
		"houyuantuan", "zuheji": if lv() < 30: v.toast(text(3036, [text(6067), 30])); return
		"paihangbang": if lv() < 6: v.toast(text(6088)); return
		"juntuan": if lv() < 15: v.toast(text(3036, ["Clan", 15])); return
	if not openers.has(page):
		push_warning("[Pages] page not available: " + page); return
	var op: Array = openers[page]
	(op[1] as Callable).call(arg)
	# Auto-help on first visit is disabled (Option A); players open help via the "?" button.

func is_open(page: String) -> bool:
	for c in cur:
		if str(c.get("name", "")) == page: return true
	return false

func is_home_only() -> bool:
	if str(cur[MAIN].get("name", "")) != "home": return false
	for l in range(1, 5):
		if not cur[l].is_empty(): return false
	return true

func top_layer() -> int:
	for l in range(4, 0, -1):
		if not cur[l].is_empty(): return l
	return MAIN

## Every page calls this first. Empties its layer and everything above, and makes it the drawing target.
func enter(layer: int, page: String, reopen: Callable = Callable()) -> Control:
	for l in range(4, layer - 1, -1): _wipe(l)
	cur[layer] = {"name": page, "reopen": reopen, "rev": SaveManager.rev}
	if layer == MAIN:
		for i in range(main_list.size()):
			if str(main_list[i]["name"]) == page: main_list.resize(i); break
		if page == "home": main_list = [cur[MAIN]]
		elif not TRANSIENT.has(page): main_list.append(cur[MAIN])
		v.on_main_page(page)
	host[layer].visible = page != "home"
	v.full_root = host[layer]
	match page:
		"upLevel":
			GameData.play_sfx("levelup")
		"gameLoad":
			GameData.stop_bgm()
			GameData.play_sfx("drums")
		"gainItem", "gainNinJa", "gainSKill", "gainUpSKill", "sKillReplace", "sKillReplaceNew":
			GameData.play_sfx("reward")
		"adventureStage", "ninJaRoomSelect", "NinJaCraneSelect":
			GameData.play_sfx("japaneseknock")
	return host[layer]

func _wipe(l: int) -> void:
	if l < PROMPT: v.clear_legacy()
	for c in host[l].get_children():
		host[l].remove_child(c); c.queue_free()
	host[l].visible = false
	cur[l] = {}

func close(layer: int) -> void:
	if layer == MAIN: back_main(); return
	for l in range(4, layer - 1, -1): _wipe(l)
	var t := top_layer()
	v.full_root = host[t]
	_refresh(t)
	if layer >= VIEW and v.has_method("flush_pending_levelup"):
		v.flush_pending_levelup.call_deferred()

## X button / Escape: closes the top page only.
func back() -> void:
	if v.close_legacy(): return
	var t := top_layer()
	if t == MAIN: back_main()
	else: close(t)

func back_main() -> void:
	var n := main_list.size()
	var on_list: bool = n > 0 and str(main_list[n - 1]["name"]) == str(cur[MAIN].get("name", ""))
	var i := n - 2 if on_list else n - 1
	if i < 0 or str(main_list[i]["name"]) == "home": go_home()
	else: (main_list[i]["reopen"] as Callable).call()

func go_home() -> void:
	enter(MAIN, "home")
	v.refresh_hud(); v.refresh_village_chibis()

## Redraw a page that became visible again if the save changed while something covered it.
func _refresh(l: int) -> void:
	v.refresh_hud()
	var c: Dictionary = cur[l]
	if str(c.get("name", "")) == "home": v.refresh_village_chibis(); return
	var r: Callable = c.get("reopen", Callable())
	if r.is_valid() and int(c.get("rev", 0)) != SaveManager.rev: r.call()

# === TEXT / ITEMS ===
func text(id: int, args: Array = []) -> String:
	var s := str(texts.get(id, ""))
	for i in range(args.size()): s = s.replace("{%d}" % i, str(args[i]))
	return s

## "<6000|3><gold|50>" or "<6006;1>" -> [["6000", 3], ["gold", 50]]
static func rewards(s) -> Array:
	var out: Array = []
	for part in str(s).split("<", false):
		var kv := part.replace(">", "").replace(";", "|").split("|")
		if kv.size() >= 2: out.append([kv[0], int(kv[1])])
	return out

const CUR := {"silver": [3191, 2, 3192], "gold": [3193, 5, 3194], "energy": [3195, 3, 3195], "rxp": [3196, 3, 3196], "exp": [3197, 3, 3198],
	"arenapoint": [7093, 5, 7094], "coin": [3199, 3, 3200], "spoint": [6019, 5, 6120], "contribute": [7136, 5, 7137]}

## PropertyTools.getProperty: {alt, quality, tip, tex, type}
func prop(id) -> Dictionary:
	var k := str(id)
	if CUR.has(k):
		return {"id": k, "type": "icon", "alt": text(CUR[k][0]), "quality": CUR[k][1], "tip": text(CUR[k][2]), "tex": GameData.ui("iicon", k)}
	var clean := k.trim_prefix("h")
	if k.begins_with("h") and clean.is_valid_int() and GameData.roles.has(int(clean)):
		var rh: Dictionary = GameData.roles[int(clean)]
		return {"id": int(clean), "type": "role", "alt": str(rh.get("alt", "")), "quality": int(rh.get("quality", 1)), "tip": str(rh.get("tip", "")), "tex": GameData.get_head_tex(str(rh.get("xmlfile", "")))}
	var n := int(clean)
	if GameData.items.has(n):
		var it: Dictionary = GameData.items[n]
		var t := "material" if GameData.materials.has(n) else ("accessory" if GameData.accessories.has(n) else "item")
		var tx := GameData.get_skill_tex(str(it.get("icon", ""))) if int(it.get("category", 0)) == 13 and t == "item" else GameData.get_item_tex(str(it.get("icon", "")))
		return {"id": n, "type": t, "alt": str(it.get("alt", "")), "quality": int(it.get("quality", 1)), "tip": str(it.get("tip", "")), "tex": tx}
	if GameData.skills.has(n):
		var s: Dictionary = GameData.skills[n]
		return {"id": n, "type": "skill", "alt": str(s.get("alt", "")), "quality": int(s.get("quality", 1)), "tip": str(s.get("tip", "")), "tex": GameData.get_skill_tex(str(s.get("icon", "")))}
	if GameData.roles.has(n):
		var r: Dictionary = GameData.roles[n]
		return {"id": n, "type": "role", "alt": str(r.get("alt", "")), "quality": int(r.get("quality", 1)), "tip": str(r.get("tip", "")), "tex": GameData.get_head_tex(str(r.get("xmlfile", "")))}
	return {"id": k, "type": "", "alt": k, "quality": 1, "tip": "", "tex": null}

## Add a reward list to the save.
func grant(list: Array) -> void:
	var pl := SaveManager.get_player()
	for r in list:
		var k := str(r[0]); var clean := k.trim_prefix("h"); var n := int(r[1])
		match k:
			"gold", "silver", "energy", "coin", "arenapoint", "contribute": pl[k] = int(pl.get(k, 0)) + n
			"spoint": SaveManager.add_spoint(n)
			"exp": SaveManager.add_player_exp(n)
			"rxp": SaveManager.grant_team_battle_exp(n)
			_:
				var clean_ok: bool = clean.is_valid_float()
				var clean_id: int = int(round(float(clean))) if clean_ok else -1
				if k.begins_with("h") and clean_ok and GameData.roles.has(clean_id):
					for _i in range(maxi(1, n)): SaveManager.add_hero(clean_id)
				elif clean_ok and GameData.items.has(clean_id):
					SaveManager.add_item(clean_id, n)
				elif clean_ok and GameData.roles.has(clean_id):
					for _i in range(maxi(1, n)): SaveManager.add_hero(clean_id)
	SaveManager.save(); v.refresh_hud()

## UserData.moneyEnough: when short, offers to buy more instead.
func afford(kind: String, n: int) -> bool:
	if int(SaveManager.get_player().get(kind, 0)) >= n: return true
	match kind:
		"gold": tip(text(1020), func(): go("pay"), {"cancel": false})
		"silver": buy_silver()
		"energy": buy_energy()
		_: v.toast("Not enough %s." % prop(kind)["alt"])
	return false

func pay(kind: String, n: int) -> bool:
	var pl := SaveManager.get_player()
	if not afford(kind, n): return false
	pl[kind] = int(pl[kind]) - n
	SaveManager.save(); v.refresh_hud()
	return true

# === BUILD KIT ===
## New page: dimmed full-screen host + CCB centred on (cx, cy from the bottom).
func ccb(layer: int, page: String, path: String, pos: Vector2, reopen: Callable = Callable(), dim: float = DIM) -> Dictionary:
	var h := enter(layer, page, reopen)
	if dim > 0.0: add_dim(h, dim)
	return add_ccb(h, path, pos)

func add_dim(h: Control, a: float = DIM) -> ColorRect:
	var d := ColorRect.new()
	d.size = Vector2(W, H); d.color = Color(0, 0, 0, a)
	d.mouse_filter = Control.MOUSE_FILTER_STOP
	h.add_child(d)
	return d

func add_ccb(h: Control, path: String, pos: Vector2, parent_size: Vector2 = Vector2(W, H)) -> Dictionary:
	var res := CCBLoader.instantiate(path, parent_size)
	var r: Control = res["root"]
	h.add_child(r)
	r.position = Vector2(pos.x, H - pos.y - (r.size.y if r.size.y > 0.5 else 0.0))
	return res

var _scroll_mem: Dictionary = {}

## Restores and persists scroll position for a ScrollContainer across rebuilds.
func keep_scroll(sc: ScrollContainer, key: String, horizontal: bool = false) -> void:
	if sc == null or key.is_empty():
		return
	var saved: int = int(_scroll_mem.get(key, 0))
	var ready := [false]
	var bar: ScrollBar = sc.get_h_scroll_bar() if horizontal else sc.get_v_scroll_bar()
	bar.value_changed.connect(func(val: float):
		if bool(ready[0]):
			_scroll_mem[key] = int(val)
	)
	sc.get_tree().process_frame.connect(_apply_keep_scroll.bind(sc, bar, horizontal, saved, ready, 2), CONNECT_ONE_SHOT)

func _apply_keep_scroll(sc_obj: Variant, bar_obj: Variant, horizontal: bool, saved: int, ready: Array, tries_left: int) -> void:
	if not is_instance_valid(sc_obj) or not is_instance_valid(bar_obj):
		return
	var sc: ScrollContainer = sc_obj as ScrollContainer
	var bar: ScrollBar = bar_obj as ScrollBar
	if sc == null or bar == null:
		return
	if bar.max_value <= 0.0 and tries_left > 0:
		sc.get_tree().process_frame.connect(_apply_keep_scroll.bind(sc_obj, bar_obj, horizontal, saved, ready, tries_left - 1), CONNECT_ONE_SHOT)
		return
	var max_pos: int = maxi(0, int(bar.max_value - bar.page))
	var target: int = clampi(saved, 0, max_pos)
	if horizontal:
		sc.scroll_horizontal = target
	else:
		sc.scroll_vertical = target
	ready[0] = true

## Clickable vertical list (TableViewLabel).
func table(parent: Control, rect: Rect2, cell: Vector2, items: Array, build: Callable, on_tap: Callable = Callable(), horizontal := false) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.position = rect.position; sc.size = rect.size
	sc.follow_focus = false
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER if horizontal else ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED if horizontal else ScrollContainer.SCROLL_MODE_SHOW_NEVER
	parent.add_child(sc)
	var inner := Control.new()
	inner.mouse_filter = Control.MOUSE_FILTER_PASS
	inner.custom_minimum_size = Vector2(cell.x * items.size(), cell.y) if horizontal else Vector2(cell.x, cell.y * items.size())
	sc.add_child(inner)
	# Only the rows that have been on screen are built, like cc.TableView: some lists have hundreds of ninjas.
	var cells: Array = []
	for i in range(items.size()):
		var c := Control.new()
		c.size = cell; c.mouse_filter = Control.MOUSE_FILTER_PASS
		c.position = Vector2(cell.x * i, 0) if horizontal else Vector2(0, cell.y * i)
		inner.add_child(c); cells.append(c)
		if on_tap.is_valid():
			c.gui_input.connect(func(e):
				if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed and not DragScroll.dragged:
					GameData.play_sfx("click"); on_tap.call(items[i], i))
	var done := {}
	var fill := func(at: float):
		var step: float = cell.x if horizontal else cell.y; var view: float = rect.size.x if horizontal else rect.size.y
		for i in range(maxi(0, int(at / step) - 1), mini(items.size(), int((at + view) / step) + 2)):
			if done.has(i): continue
			done[i] = true; build.call(cells[i], items[i], i)
	fill.call(0.0)
	(sc.get_h_scroll_bar() if horizontal else sc.get_v_scroll_bar()).value_changed.connect(fill)
	return sc

## CCB inside a cell: cocos origin = bottom-left of the cell + offset.
func cell_ccb(c: Control, path: String, off: Vector2 = Vector2.ZERO) -> Dictionary:
	var res := CCBLoader.instantiate(path, c.size)
	var r: Control = res["root"]
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(r)
	r.position = Vector2(off.x, c.size.y - off.y - (r.size.y if r.size.y > 0.5 else 0.0))
	return res

func set_text(o: Dictionary, k: String, t) -> void:
	if o.has(k): CCBLoader.set_text(o[k], str(t))

func click(o: Dictionary, k: String, cb: Callable) -> void:
	if o.has(k) and o[k] is Control: CCBLoader.bind_click(o[k], cb)

func show(o: Dictionary, k: String, on: bool) -> void:
	if o.has(k): o[k].visible = on

## ItemBox with amount; tapping shows the item's name and description.
## `it` = the owned item (level, refinement) shown in the bubble; opts go to InfoTip, plus pre (Callable run on tap) and make (Callable that returns the opts on tap).
func item_box(parent: Control, id, n: int, x: float, y: float, sz: float = 64.0, it := {}, opts := {}) -> Control:
	var p := prop(id)
	var b: Control = v.make_framed_icon(p["tex"], int(p["quality"]) if str(p["type"]) != "" else 0, sz)
	b.size = Vector2(sz, sz)
	CCBLoader.place(parent, b, x, y)
	if n > 1:
		var l := GameData.make_outline_label("x" + Hud.money_text(n), 14, Color.WHITE, 3, Color.BLACK)
		l.size = l.get_minimum_size()
		b.add_child(l); l.position = Vector2(sz - l.size.x - 4, sz - l.size.y - 1)
	if int(it.get("lv", 0)) > 0 and str(p["type"]) == "accessory":
		var l := CCBLoader.label("+%d" % int(it["lv"]), 14, Color8(34, 139, 34), true); l.add_theme_color_override("font_outline_color", Color.WHITE); l.add_theme_constant_override("outline_size", 3)
		b.add_child(l); l.position = Vector2(sz - l.size.x, 0)
	CCBLoader.bind_click(b, func():
		if opts.has("pre"): opts["pre"].call()
		InfoTip.open(self, b, it if it.has("id") else {"id": id}, opts["make"].call() if opts.has("make") else opts))
	return b

# === HEROES ===
## A save key, or the hero Dictionary itself (ninjas of other players).
func hero(key) -> Dictionary:
	if key is Dictionary: return key
	var h = SaveManager.get_heros().get(GameData.hkey(key)) if key != null else null
	return h if h is Dictionary else {}

## RoleHeadBox: head picture + quality frame, centred on (x, y).
func head_box(parent: Control, xml: String, q: int, x: float, y: float, sz: float = 60.0) -> Control:
	var b: Control = v.make_framed_icon(GameData.get_head_tex(xml), q, sz)
	b.size = Vector2(sz, sz); b.mouse_filter = Control.MOUSE_FILTER_IGNORE # taps belong to the row or box around it
	for n in b.find_children("*", "Control", true, false): n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return CCBLoader.place(parent, b, x, y)

## `key` adds the "deployed" / "support" ribbon like RoleHeadBox.createChuzhan.
func hero_head(parent: Control, h: Dictionary, x: float, y: float, sz: float = 60.0, key = null) -> Control:
	var q := GameData.hero_rank(h)
	var b := head_box(parent, GameData.get_hero_display_xml(h), q, x, y, sz)
	var n := int(h.get("slv", 0)) % 5
	for i in range(n): CCBLoader.place(b, CCBLoader.sprite(GameData.ui("iicon", "quality_xx_%d" % q), 0.5), 0, sz / 2.0 + (i - n / 2.0) * 14.5, 1, 0)
	if key != null:
		var has := func(l: Array): return l.any(func(k): return k != null and GameData.hkey(k) == GameData.hkey(key))
		var ic: Texture2D = GameData.ui("iicon", "c_z_icon") if has.call(SaveManager.get_deploy_keys()) else (GameData.ibg("b_z_icon") if has.call(SaveManager.get_aid_keys()) else null)
		if ic: CCBLoader.place(b, CCBLoader.sprite(ic, 0.8), sz / 2.0, 0)
	return b

## RoleStopBox: living figure standing at (x, y) of `parent` (feet), with the fusion glow. `who` = hero Dictionary or role id.
func role_stand(parent: Control, who, x: float, y: float, facing := 1, scale := 1.0, anim := "daiji") -> Node2D:
	var h: Dictionary = who if who is Dictionary else {"id": int(who)}
	var n := Node2D.new()
	if h.is_empty() or int(h.get("id", 0)) <= 0: parent.add_child(n); return n
	n.position = Vector2(x, parent.size.y - y); parent.add_child(n)
	var a := ChibiArmature.new(); a.name = "arm"; n.add_child(a)
	a.setup(GameData.get_hero_display_xml(h), facing, scale, anim)
	var q := int(h.get("qlv", 0))
	if q >= 11:
		var g := EffectArmature.new(); n.add_child(g)
		g.setup_effect("glow", "glow30" if q >= 26 else ("glow25" if q >= 21 else ("glow20" if q >= 16 else "glow15")), -1, 1.0, false)
	return n

## gainItem.plist: soft coloured lights drifting around a reward panel.
func glitter(parent: Control, at: Vector2) -> void:
	var c := CPUParticles2D.new(); c.position = Vector2(at.x, parent.size.y - at.y); c.show_behind_parent = true
	var g := GradientTexture2D.new(); g.width = 32; g.height = 32; g.fill = GradientTexture2D.FILL_RADIAL; g.fill_from = Vector2(0.5, 0.5); g.fill_to = Vector2(1.0, 0.5)
	g.gradient = Gradient.new(); g.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	c.texture = g; c.amount = 40; c.lifetime = 2.0; c.preprocess = 1.0; c.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE; c.emission_rect_extents = Vector2(260, 160)
	c.gravity = Vector2.ZERO; c.spread = 180.0; c.initial_velocity_min = 10.0; c.initial_velocity_max = 60.0; c.scale_amount_min = 0.4; c.scale_amount_max = 1.8
	c.hue_variation_min = -1.0; c.hue_variation_max = 1.0; c.color = Color(1.0, 0.75, 0.55, 0.7)
	var m := CanvasItemMaterial.new(); m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD; c.material = m; parent.add_child(c)

## enhanceEffect.plist: a short flash of sparks around a piece of equipment.
func burst(parent: Control, at: Vector2) -> void:
	var c := CPUParticles2D.new(); c.position = Vector2(at.x, parent.size.y - at.y); c.z_index = 3
	var g := GradientTexture2D.new(); g.width = 32; g.height = 32; g.fill = GradientTexture2D.FILL_RADIAL; g.fill_from = Vector2(0.5, 0.5); g.fill_to = Vector2(1.0, 0.5)
	g.gradient = Gradient.new(); g.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	c.texture = g; c.amount = 60; c.lifetime = 0.7; c.one_shot = true; c.explosiveness = 0.75; c.gravity = Vector2.ZERO; c.spread = 180.0; c.initial_velocity_min = 130.0; c.initial_velocity_max = 250.0
	c.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE; c.emission_rect_extents = Vector2(2, 30); c.scale_amount_min = 1.5; c.scale_amount_max = 5.0
	var k := Curve.new(); k.add_point(Vector2(0, 1)); k.add_point(Vector2(1, 0.05)); c.scale_amount_curve = k
	c.color_ramp = Gradient.new(); c.color_ramp.colors = PackedColorArray([Color(1, 1, 1, 0.8), Color(1, 0.52, 0, 0.0)])
	var m := CanvasItemMaterial.new(); m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD; c.material = m; parent.add_child(c); c.finished.connect(c.queue_free)

func cloud(parent: Node, at: Vector2, scale := 1.0) -> void:
	var e := EffectArmature.new(); parent.add_child(e); e.position = at; e.scale = Vector2.ONE * scale
	e.setup_effect("yun", "", 1, 1.0, true)

func sorted_heroes(min_lv := 0, deployed_first := true) -> Array:
	var ks: Array = SaveManager.get_heros().keys().filter(func(k): return int(hero(k).get("lv", 1)) >= min_lv and int(hero(k).get("hstates", 0)) != 2)
	var mars: Array = SaveManager.get_deploy_keys().map(func(k): return GameData.hkey(k))
	var pw := {}
	for k in ks: pw[k] = SaveManager.hero_power(hero(k))
	ks.sort_custom(func(a, b):
		if deployed_first:
			var i := mars.find(a); var j := mars.find(b)
			if i < 0: i = 100
			if j < 0: j = 100
			if i != j: return i < j
		return pw[a] > pw[b])
	return ks

## Row of the ninja lists (SelectRoleBox); `current` = selected key.
func role_cell(c: Control, k, current = null, off := Vector2.ZERO) -> Dictionary:
	var h := hero(k); var o: Dictionary = cell_ccb(c, "scene/SelectRoleBox", off)["outlets"]
	var col := GameData.get_rank_color(GameData.hero_rank(h))
	show(o, "over", GameData.hkey(k) == GameData.hkey(current) if current != null else false)
	show(o, "out", not o["over"].visible)
	set_text(o, "t0", text(3132)); set_text(o, "zhiziTF", str(GameData.calc_hero_quality(h)).trim_suffix(".0")); set_text(o, "lvTF", "Lv.%d" % int(h.get("lv", 1)))
	set_text(o, "nameTF", str(GameData.get_role(int(h["id"])).get("alt", "")) + (" +%d" % int(h["qlv"]) if int(h.get("qlv", 0)) > 0 else ""))
	set_text(o, "powerTF", SaveManager.hero_power(h))
	for t in ["nameTF", "zhiziTF"]: o[t].add_theme_color_override("font_color", col)
	hero_head(c, h, 45 + off.x, 39 + off.y, 60, k)
	return o

## Empty "Choose" window of SelectRoleBox / SelectItem, bottom left corner at (x, y) of `parent`. Freeing its parent closes it.
func pick_window(parent: Control, x: float, y: float) -> Control:
	var shield := Button.new(); shield.flat = true; shield.focus_mode = Control.FOCUS_NONE; shield.size = Vector2(W, H)
	shield.z_index = 30; parent.add_child(shield); shield.global_position = Vector2.ZERO
	shield.pressed.connect(shield.queue_free)
	var box := NinePatchRect.new(); box.texture = GameData.ui("iRGB32", "RGB_FF_05")
	for m in ["left", "right", "top", "bottom"]: box.set("patch_margin_" + m, 14)
	box.size = Vector2(375, 570); box.mouse_filter = Control.MOUSE_FILTER_STOP; shield.add_child(box)
	box.global_position = parent.get_global_transform() * Vector2(x, parent.size.y - y - 570.0)
	CCBLoader.place(box, CCBLoader.sprite(GameData.ui("iRGB32", "tal")), 92, 576)
	CCBLoader.place(box, CCBLoader.sprite(GameData.ui("iicon", "xuanren")), 92, 580)
	CCBLoader.place(box, CCBLoader.sprite(GameData.ui("iicon", "jiantou-up")), 187.5, 530)
	var dn := CCBLoader.sprite(GameData.ui("iicon", "jiantou-up")); dn.flip_v = true
	CCBLoader.place(box, dn, 187.5, 40)
	var xb := CCBLoader.sprite(GameData.ui("ibutton", "x_close")); CCBLoader.place(box, xb, 375, 570, 1, 1)
	CCBLoader.bind_click(xb, shield.queue_free)
	return box

## SelectRole: scrolling hero picker (375x570), bottom-left at (x, y) of `parent`. Tapping outside closes it.
func select_role(parent: Control, x: float, y: float, keys: Array, current, on_pick: Callable, dead: Callable = Callable()) -> void:
	var box := pick_window(parent, x, y); var shield: Control = box.get_parent()
	shield.name = "tiro_role_picker"
	if keys.is_empty(): CCBLoader.place(box, GameData.make_outline_label(text(6049), 26, Color.WHITE, 4, Color.BLACK), 187.5, 285); return
	var L := {"t": null}
	var fill := func():
		if L["t"]: L["t"].queue_free()
		L["t"] = table(box, Rect2(27.5, 100, 320, 410), Vector2(320, 90), sort_keys(keys), func(c, k, _i):
			c.set_meta("tiro_hero_key", GameData.hkey(k))
			role_cell(c, k, current)
			if dead.is_valid() and dead.call(k): CCBLoader.place(c, CCBLoader.sprite(GameData.ui("iicon", "deadicon")), 154, 39)
		, func(k, _i):
			if dead.is_valid() and dead.call(k): return
			shield.queue_free(); on_pick.call(k))
		keep_scroll(L["t"], "select_role")
	fill.call(); sort_bar(box, 27.5, 474, 320, fill)

# === BUILDING KIT ===
## Ninja currently chosen in the buildings (RoleData.currentKey), shared with the older screens.
var cur_key: String:
	get: return v.pvp._school_hero_key
	set(k): v.pvp._school_hero_key = k

func key() -> String:
	v.pvp._ensure_school_hero(); return cur_key

## BuildData.getFuncCost: ["silver", 30000]
func cost(bid: int, i: int) -> Array:
	var list := rewards(GameData.get_building_meta(bid).get("funcCost", ""))
	return list[clampi(i, 0, list.size() - 1)] if not list.is_empty() else ["gold", 0]

func vip_row() -> Dictionary:
	var vips: Array = GameData._read_json_array("res://data/tables/Vip.json")
	return vips[clampi(int(SaveManager.get_player().get("vipLv", 0)), 0, vips.size() - 1)]

func vip_times(i: int) -> int:
	var t := str(vip_row().get("times", "")).split("|"); return int(t[i]) if i < t.size() else 0

func last_skill_locked() -> bool: return int(SaveManager.get_player().get("vipLv", 0)) < 3

## Move a layout node to cocos coordinates of its parent, keeping its own anchor.
func mv(n: Control, x: float, y: float) -> void:
	var a: Vector2 = n.get_meta("cocos_anchor", Vector2(0.5, 0.5)); CCBLoader.place(n.get_parent(), n, x, y, a.x, a.y)

## SkillBox: slot, icon, rank letter, stars, upgrade arrow. opts: frame, lock, locked_tip, changed(Callable)
func skill_box(parent: Control, sid: int, cat: int, idx: int, x: float, y: float, hkey := "", opts := {}) -> Control:
	var b := Control.new(); b.size = Vector2(89, 89) if opts.get("frame", false) else Vector2(63, 63); CCBLoader.place(parent, b, x, y)
	var c := b.size.x / 2.0
	if opts.get("frame", false): CCBLoader.place(b, CCBLoader.sprite(GameData.ui("iRGB32", "RGB_FF_07")), c, c)
	CCBLoader.place(b, CCBLoader.sprite(GameData.ui("iicon", "bg_skill")), c, c)
	if sid > 0 and GameData.skills.has(sid):
		var sk := GameData.get_skill(sid); var q := int(sk.get("quality", 1)); var info := {}
		CCBLoader.place(b, CCBLoader.sprite(GameData.get_skill_tex(str(sk.get("icon", "skill_icon001")))), c, c)
		if cat == 0 and hkey != "":
			info = GameData.get_skill_upgrade_info(sid, SaveManager.get_hero_skill_star(hkey, 0, idx)); q = int(info["eff_q"])
		var rank := GameData.get_rank_label(q)
		CCBLoader.place(b, CCBLoader.sprite(GameData.ui("iicon", "quality_skill_" + rank)), c, c)
		var l := CCBLoader.label(rank, 30, GameData.get_rank_color(q), true)
		l.add_theme_color_override("font_outline_color", Color.WHITE); l.add_theme_constant_override("outline_size", 4); CCBLoader.place(b, l, c + 30, c - 30)
		if not info.is_empty():
			var n := int(info["stars"]); var tx: Texture2D = GameData.ui("iicon", "quality_xx_%d" % q)
			for i in range(n):
				var sh := tx.get_height() * 0.5 if tx else 14.0; CCBLoader.place(b, CCBLoader.sprite(tx, 0.5), c - 30, c - (n * sh - 20.0) / 2.0 - 20.0 + i * sh, 1, 0)
			if opts.get("arrow", true) and bool(info["can_upgrade"]) and SaveManager.get_spoint() >= int(info["cost_sp"]):
				var up := CCBLoader.sprite(GameData.ui("iicon", "jiantou2")); CCBLoader.place(b, up, c - 33, c + 35); up.rotation_degrees = 270
	if opts.get("lock", false): CCBLoader.place(b, CCBLoader.sprite(GameData.ui("iicon", "look")), c, c)
	CCBLoader.bind_click(b, func():
		if opts.has("on_tap"): opts["on_tap"].call()
		if opts.get("lock", false):
			if opts.has("locked_tip"): v.toast(opts["locked_tip"])
			else: tip(text(6053), func(): go("pay"))
		elif sid > 0: InfoTip.open(self, b, {"id": sid, "key": hkey, "type": cat, "idx": idx}, {"up": hkey != "" and bool(opts.get("arrow", true)), "changed": opts.get("changed", Callable())}))
	return b

## BubbleBox: small speech balloon above a figure (y counts upwards from `parent`'s origin).
func bubble(parent: Node, x: float, y: float, txt: String, n := 5, fs := 20) -> Control:
	var b := CCBLoader.sprite(GameData.ui("iicon", "duihua%d" % n)); CCBLoader.place_free(parent, b, Vector2(x, -y))
	var l := CCBLoader.label(txt, fs, Color.WHITE, true); l.add_theme_color_override("font_shadow_color", Color.BLACK); b.add_child(l); l.position = (b.size - l.size) / 2.0
	return b

## Ten silver coins flying from `at` to the silver counter.
func coins(root: Control, at: Vector2) -> void:
	for i in range(10):
		var s := CCBLoader.sprite(GameData.ui("iicon", "silver")); CCBLoader.place_free(root, s, at + Vector2(randf_range(-40, 40), randf_range(-30, 30)))
		var t := s.create_tween(); t.tween_interval(i * 0.05); t.tween_property(s, "position", Vector2(700, 10), 0.6).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD); t.tween_callback(s.queue_free)

func hero_name(h: Dictionary) -> String:
	return str(GameData.get_role(int(h.get("id", 0))).get("alt", "")) + (" +%d" % int(h["qlv"]) if int(h.get("qlv", 0)) > 0 else "")

# === NINJA LIST ORDER (sort bar of game_patches.js) ===
var sort_by := "cp"
var sort_desc := true

func sort_keys(keys: Array) -> Array:
	var cp := {}; var nm := {}
	for k in keys: cp[k] = SaveManager.hero_power(hero(k)); nm[k] = str(GameData.get_role(int(hero(k).get("id", 0))).get("alt", "")).strip_edges().to_lower()
	var out := keys.duplicate()
	out.sort_custom(func(a, b):
		if sort_by == "name" and nm[a] != nm[b]: return (nm[a] > nm[b]) == sort_desc
		if cp[a] != cp[b]: return (cp[a] > cp[b]) if sort_by == "name" else ((cp[a] > cp[b]) == sort_desc)
		return nm[a] < nm[b] if nm[a] != nm[b] else int(a) < int(b))
	return out

## 36 px high bar, bottom-left at (x, y) of `parent`; `changed` is called after a new order was chosen.
func sort_bar(parent: Control, x: float, y: float, w: float, changed: Callable) -> Control:
	var bar := Control.new(); bar.size = Vector2(w, 36); bar.name = "SortBar"; CCBLoader.place(parent, bar, x, y, 0, 0)
	var bg := CCBLoader.nine(GameData.ui("iRGB32", "RGB_FF_08"), Vector2(w, 34)); bg.self_modulate = Color8(232, 214, 184, 235); bar.add_child(bg)
	for ln in [[0, 1, Color8(255, 248, 232, 180)], [34, 2, Color8(168, 128, 82, 200)]]:
		var r := ColorRect.new(); r.color = ln[2]; r.size = Vector2(w - 10, ln[1]); r.position = Vector2(5, ln[0]); r.mouse_filter = Control.MOUSE_FILTER_IGNORE; bar.add_child(r)
	CCBLoader.place(bar, CCBLoader.label("Sort:", 16, Color8(96, 60, 30), true), 10, 19, 0, 0.5)
	var bw := minf(138, floorf(maxf(120, w - 64) / 2.0))
	for i in range(2):
		var by: String = ["cp", "name"][i]; var on := sort_by == by
		var txt: String = ["CP", "Name"][i] + ("" if not on else ([" ▲", " ▼"][int(sort_desc)] if i == 0 else [" A-Z", " Z-A"][int(sort_desc)]))
		var f := CCBLoader.nine(GameData.ui("ibutton", "btn_h_104x38" if on else "btn_b_162x38"), Vector2(bw, 26))
		if not on: f.self_modulate = Color8(238, 224, 198)
		CCBLoader.place(bar, f, w - 8 - (bw * 2 + 6) + i * (bw + 6), 6, 0, 0)
		var l := CCBLoader.label(txt, 15, Color.WHITE if on else Color8(96, 62, 32), true); CCBLoader.place(f, l, bw / 2.0, 14)
		if on: l.add_theme_color_override("font_outline_color", Color8(108, 52, 12)); l.add_theme_constant_override("outline_size", 3)
		CCBLoader.bind_click(f, func():
			if sort_by == by: sort_desc = not sort_desc
			else: sort_by = by; sort_desc = by == "cp"
			bar.queue_free(); sort_bar(parent, x, y, w, changed); changed.call())
	return bar

## makeNativeCraneBtn of game_patches.js. style: gold | active | neutral | muted
func crane_btn(par: Control, w: float, h: float, txt: String, style: String, fs: int, x: float, y: float, cb: Callable) -> void:
	var st: Array = {"gold": ["huangse_c", Color.WHITE, Color.WHITE], "active": ["btn_h_104x38", Color.WHITE, Color.WHITE],
		"neutral": ["btn_b_162x38", Color8(238, 224, 198), Color8(96, 62, 32)], "muted": ["btn_b_162x38", Color8(226, 218, 206), Color8(140, 122, 104)]}[style]
	var b := CCBLoader.nine(GameData.ui("ibutton", st[0]), Vector2(w, h)); b.self_modulate = st[1]; CCBLoader.place(par, b, x, y)
	var l := CCBLoader.label(txt, fs, st[2], true)
	if st[2] == Color.WHITE: l.add_theme_color_override("font_outline_color", Color8(118, 58, 4)); l.add_theme_constant_override("outline_size", 4)
	CCBLoader.place(b, l, w / 2.0, h / 2.0 + 1.0); CCBLoader.bind_click(b, cb)

func building(id: int) -> Dictionary:
	var b: Dictionary = SaveManager.state.get_or_add("buildings", {})
	return b.get_or_add(str(id), {"lv": 1, "cd": [0, 0, 0, 0], "num": int(GameData.get_building_meta(id).get("initValue", 0))})

func pic(path: String, scale := 1.0) -> TextureRect: return CCBLoader.sprite(GameData.load_tex("res://assets/" + path + ".png"), scale)

## NumberBox: picture digits centred on (x, y).
func number(parent: Control, n: int, style: String, x: float, y: float) -> void:
	var t := str(n); var w: float = {"m-": 20, "v": 25, "j-": 22}.get(style, 27)
	for i in range(t.length()): CCBLoader.place(parent, CCBLoader.sprite(GameData.ui("iRGB32", style + t[i])), x + w * (i - t.length() / 2.0 + 0.5), y)

## BuZhenRole: figure on a numbered stand, bottom-centre at (x, y). hp < 0 hides the HP bar.
func squad_role(parent: Control, x: float, y: float, idx: int, who, scale := 1.0, hp := -1.0) -> Control:
	var b := Control.new(); b.size = Vector2(200, 280); b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	CCBLoader.place(parent, b, x, y, 0.5, 0); b.scale = Vector2.ONE * scale
	if who is Dictionary and not who.is_empty(): role_stand(b, who, 100, 47, -1)
	CCBLoader.place(b, CCBLoader.sprite(GameData.ui("ichuzhan", "%dhaowei" % (idx + 1))), 100, 22)
	if hp >= 0.0:
		for t in [["hei01", 120.0], ["lvse01", 120.0 * hp]]:
			if t[1] < 7.0 and t[0] == "lvse01": continue
			var n := NinePatchRect.new(); n.texture = GameData.ui("iRGB32", t[0]); n.size = Vector2(t[1], 10)
			for m in ["left", "right", "top", "bottom"]: n.set("patch_margin_" + m, 3)
			CCBLoader.place(b, n, 40, 240, 0, 0.5)
		CCBLoader.place(b, CCBLoader.label("%d%%" % maxi(int(hp * 100.0), 1 if hp > 0.0 else 0), 24, Color.WHITE, true), 100, 260)
		if hp <= 0.0: CCBLoader.place(b, CCBLoader.sprite(GameData.ui("iicon", "deadicon")), 100, 100)
	return b

## Opponents of the offline server (nadHandler._buildBotPool): [name, role, qlv]
const BOTS := [["ShinobiKai", 17, 4], ["KazeRai", 27, 5], ["ShadowHana", 24, 5], ["KonohaSora", 18, 4], ["AkatsukiRen", 105, 6], ["CloudKira", 90, 6], ["MistZabu", 70, 7],
	["LeafItachi", 105, 8], ["StormMinato", 154, 8], ["FlameMadara", 173, 9], ["SageJiraiya", 148, 7], ["SandGaara", 144, 6], ["UchihaShisui", 159, 8], ["LightningKakashi", 116, 7], ["HashiramaBot", 155, 9]]

## p-1st / p-2nd / p-3rd or a drawn number.
func rank_badge(parent: Control, n: int, x: float, y: float) -> void:
	CCBLoader.place(parent, CCBLoader.sprite(GameData.ui("iRGB32", "p-%dst" % n)) if n >= 1 and n <= 3 else Hud.number(n, "p-", true), x, y)

## EditBox: white scale9 field, cocos bottom-left (x, y) inside `parent`.
func edit_box(parent: Control, x: float, y: float, w: float, h: float, hint := "", max_len := 0, col := Color.BLACK, bg := "RGB_ff_03") -> LineEdit:
	var e := LineEdit.new()
	var sb := GameData.make_9patch("iRGB32", bg, 8.0, 10.0, 0.0)
	for k in ["normal", "focus", "read_only"]: e.add_theme_stylebox_override(k, sb)
	e.add_theme_font_override("font", ThemeDB.fallback_font); e.add_theme_font_size_override("font_size", 22)
	e.add_theme_color_override("font_color", col); e.add_theme_color_override("caret_color", col)
	e.add_theme_color_override("font_placeholder_color", Color8(169, 169, 169))
	e.placeholder_text = hint; e.max_length = max_len
	e.custom_minimum_size = Vector2(w, h); e.size = Vector2(w, h)
	CCBLoader.place(parent, e, x, y, 0, 0)
	return e

## LRMenu: "< page / max >" with wrap-around, centred on (x, y).
func lr_menu(parent: Control, x: float, y: float, page: int, count: int, on_page: Callable) -> void:
	var c := Control.new(); c.size = Vector2(138, 31)
	CCBLoader.place(parent, c, x, y)
	var res := cell_ccb(c, "scene/LRMenuCCB", Vector2(69, 15))
	var o: Dictionary = res["outlets"]
	set_text(o, "tf", "%d / %d" % [page, maxi(1, count)])
	click(o, "l_Btn", func(): on_page.call(count if page <= 1 else page - 1))
	click(o, "r_Btn", func(): on_page.call(1 if page >= count else page + 1))

# === PROMPTS ===
## PromptView "tip" (TipSceneCCB). opts: list, cancel, close(false = hide X), on_cancel, icon
func tip(txt: String, on_ok: Callable = Callable(), opts: Dictionary = {}) -> void:
	var res := ccb(TIP, "tip", "scene/TipSceneCCB", Vector2(W / 2, H / 2))
	var o: Dictionary = res["outlets"]
	var cancel := bool(opts.get("cancel", true))
	o["cancelBtn"].visible = cancel
	o["closeBtn"].visible = bool(opts.get("close", true))
	var tf: Label = o["txtTF"]
	tf.autowrap_mode = TextServer.AUTOWRAP_OFF
	tf.text = txt
	var w := tf.get_minimum_size().x
	var maxw := w if w <= 360.0 else (360.0 if w / 2.0 <= 360.0 else 440.0)
	var wrapped := w > maxw
	if wrapped: tf.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tf.custom_minimum_size = Vector2(maxw if wrapped else w, 0)
	tf.size = Vector2(maxw if wrapped else w, 0)
	tf.size.y = tf.get_minimum_size().y
	tf.position = -tf.size / 2.0
	var bw := maxf(360.0, 50.0 + tf.size.x)
	var bh := maxf(140.0, 80.0 + tf.size.y)
	var bg: Control = o["bg"]
	bg.size = Vector2(bw, bh); bg.position = -bg.size / 2.0
	_center(o["closeBtn"], bw / 2.0 - 10.0, bh / 2.0 - 10.0)
	_center(o["okBtn"], 80.0 if cancel else 0.0, -bh / 2.0 + 8.0)
	_center(o["cancelBtn"], -80.0, -bh / 2.0 + 8.0)
	if o.has("tal"): _center(o["tal"], -bw / 2.0 + 62.0, bh / 2.0 + 4.0)
	var no := func():
		close(TIP)
		var c: Callable = opts.get("on_cancel", Callable())
		if c.is_valid(): c.call()
	click(o, "closeBtn", no); click(o, "cancelBtn", no)
	click(o, "okBtn", func():
		close(TIP)
		if on_ok.is_valid(): on_ok.call())

func _center(n: Control, x: float, y: float) -> void:
	var a: Vector2 = n.get_meta("cocos_anchor", Vector2(0.5, 0.5))
	n.position = Vector2(x - a.x * n.size.x, -y - (1.0 - a.y) * n.size.y)

func _step_cost(cname: String, used: int) -> int:
	var a: Array = GameData.get_const_int_array(cname, [50])
	return int(a[mini(used, a.size() - 1)])

func buy_silver() -> void:
	var pl := SaveManager.get_player()
	var cost := _step_cost("SILVER_COST", int(pl.get("sbet", 0)))
	var n := int(GameData.get_const_float("BUY_SILVER_NUM", 50000))
	tip(text(3005, [cost, n]), func():
		if pay("gold", cost):
			pl["sbet"] = int(pl.get("sbet", 0)) + 1
			grant([["silver", n]]); v.toast("%s +%d" % [text(3191), n]))

func buy_energy() -> void:
	var pl := SaveManager.get_player()
	var cost: int = 250
	var n: int = 500
	tip(text(3006, [cost, n]), func():
		if pay("gold", cost):
			pl["bet"] = int(pl.get("bet", 0)) + 1
			grant([["energy", n]]); v.toast("%s +%d" % [text(3195), n]))

# === HELP OVERLAYS ===
func help_for(page: String) -> void:
	var h := str(PAGE_HELP.get(page, ""))
	if page == "8": h = ["shiYanShiHelp", "shiYanShiHelp1", "shiYanShiHelp2"][clampi(int(v.econ.get("_lab_tab") if v.econ.get("_lab_tab") != null else 0), 0, 2)]
	if h != "" and openers.has(h): (openers[h][1] as Callable).call(null)

func help_top() -> void:
	for l in range(4, -1, -1):
		var n := str(cur[l].get("name", ""))
		if PAGE_HELP.has(n): help_for(n); return

const _SPOT := "shader_type canvas_item;
uniform vec4 r[8]; uniform int n = 0; uniform int c = 0; varying vec2 p;
void vertex(){ p = VERTEX; }
void fragment(){ float a = 0.588;
 for (int i = 0; i < 8; i++) { if (i >= n) break; vec2 d = abs(p - r[i].xy);
  if (i < c) { if (length(d / max(r[i].zw, vec2(1.0))) < 1.0) a = 0.0; }
  else { vec2 q = max(d - r[i].zw + vec2(8.0), vec2(0.0)); if (length(q) < 8.0) a = 0.0; } }
 COLOR = vec4(0.0, 0.0, 0.0, a); }"

func show_help(h: String) -> void:
	var d: Array = HELP[h]
	var root := enter(PROMPT, h)
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.588)
	dim.size = Vector2(W, H); dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)
	var x0 := W / 2 if h in ["houYuanTuanHelp", "zuHeJiHelp"] else 0.0
	var res := add_ccb(root, "help/" + str(d[0]), Vector2(x0, 0))
	var o: Dictionary = res["outlets"]
	var boxes: Array = []; var circles: Array = []
	match h:
		"jingJiChangHelp", "paiBingHelp":
			if help_anchor != null and is_instance_valid(help_anchor) and help_anchor.is_inside_tree() and o.has("buluo"):
				var c := help_anchor.get_global_transform() * (help_anchor.size / 2.0)
				if h == "paiBingHelp": o["buluo"].global_position = c
				else: o["buluo"].global_position.x = c.x
			if h == "paiBingHelp":
				if o.has("yuan0"): circles.append(_spot(o["yuan0"]))
			else:
				if o.has("clipper") and o.has("buluo"):
					var s: Vector2 = o["clipper"].size
					boxes.append(Vector4(o["buluo"].global_position.x, o["buluo"].global_position.y, s.x / 2.0, s.y / 2.0))
		"roomHelp", "craneHelp":
			for i in range(help_points.size()):
				var q: Vector2 = help_points[i]
				boxes.append(Vector4(q.x + 140.0, q.y + 80.0, 138.0, 78.0))
				if o.has("box%d" % i): o["box%d" % i].global_position = q + Vector2(-5, -5)
			if o.has("buluo"): o["buluo"].global_position.y = 200.0
		"weiShouJiTanHelp":
			if o.has("yuan0"): circles.append(_spot(o["yuan0"]))
		"hlepXueXi":
			for k in ["box0", "box2", "box3"]:
				if o.has(k): boxes.append(_spot(o[k]))
			if o.has("buluo1"): o["buluo1"].visible = false
			if help_anchor != null and is_instance_valid(help_anchor) and help_anchor.is_inside_tree():
				var c := help_anchor.get_global_transform() * (help_anchor.size / 2.0)
				boxes.append(Vector4(c.x, c.y, 49, 49))
				if o.has("box1"): o["box1"].global_position = c - o["box1"].size / 2.0
	for i in range(int(d[1])):
		if o.has("clipper%d" % i): boxes.append(_spot(o["clipper%d" % i]))
	for i in range(int(d[2])):
		if o.has("circle%d" % i): circles.append(_spot(o["circle%d" % i]))
	var sh := Shader.new(); sh.code = _SPOT
	var m := ShaderMaterial.new(); m.shader = sh
	var arr: Array = circles + boxes
	m.set_shader_parameter("n", arr.size()); m.set_shader_parameter("c", circles.size())
	while arr.size() < 8: arr.append(Vector4(-99, -99, 1, 1))
	m.set_shader_parameter("r", arr)
	dim.material = m
	var ids: Array = d[3]
	for i in range(ids.size()):
		if not o.has("tf%d" % i): continue
		CCBLoader.set_text(o["tf%d" % i], text(ids[i]))
		var bg: Control = o.get("tfbg%d" % i)
		if bg:
			var tf: Control = o["tf%d" % i]
			var ts := Vector2(maxf(tf.size.x, 1.0), tf.get_minimum_size().y)
			bg.size = ts + Vector2(80, 80)
			var a: Vector2 = bg.get_meta("cocos_anchor")
			var at: Vector2 = tf.get_meta("cocos_anchor")
			var anchor_pt := tf.position + Vector2(at.x * tf.size.x, (1.0 - at.y) * tf.size.y)
			bg.pivot_offset = Vector2(a.x * bg.size.x, (1.0 - a.y) * bg.size.y)
			bg.position = anchor_pt - bg.pivot_offset
	var b := Button.new(); b.flat = true; b.size = Vector2(W, H); b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func(): close(PROMPT))
	root.add_child(b)

func _spot(n: Control) -> Vector4:
	var t := n.get_global_transform()
	var c := t * (n.size / 2.0)
	var s := n.size * t.get_scale().abs() / 2.0
	return Vector4(c.x, c.y, s.x - 2.0, s.y - 2.0)

# === STATUS USED BY THE HUD ===
func current_chapter() -> int:
	return maxi(1, (SaveManager.state.get("adventure", {}).get("adv", []) as Array).size())

func current_stage_row() -> Dictionary:
	for m in mods:
		if m.has_method("current_stage_row"): return m.current_stage_row()
	return {}

func current_npc_xml() -> String:
	var row := current_stage_row()
	var talk: Array = npc_talk.get(int(row.get("village", 0)), [])
	if talk.is_empty(): return ""
	var t: Dictionary = talk[0]
	if int(t.get("roleId", 0)) > 0: return str(GameData.get_role(int(t["roleId"])).get("xmlfile", ""))
	return str(t.get("url", ""))

func open_quest_dialogue() -> void:
	var row := current_stage_row()
	go("dialogue", {"id": int(row.get("village", 0)), "done": func():
		show_quest_mark = false
		go("adventureChapter", {"ch": int(row.get("chapter", current_chapter())), "type": 1})})

## InforTip.gotoMaterial_Adventure: opens the best stage already reached out of the ones that drop a material.
func goto_stage(chs: Array, sts: Array) -> void:
	for i in range(chs.size() - 1, -1, -1):
		if stage_open(int(chs[i]), int(sts[i])) > 0:
			go("adventureChapter", {"ch": int(chs[i]), "type": 1}); go("adventureStage", {"stage": int(sts[i])}); return
	v.toast(text(3054, [chs[0], sts[0]]))

## 0 = locked, 1 = beaten, 2 = open.
func stage_open(ch: int, st: int) -> int:
	for m in mods:
		if m.has_method("open_num"): return m.open_num(1, ch, st)
	return 0

func has_new_mail() -> bool:
	for m in SaveManager.state.get("mails", {}).get("1", []):
		if m is Dictionary and int(m.get("n", 1)) == 1: return true
	return false

func can_forge() -> bool:
	var pl := SaveManager.get_player()
	for k in SaveManager.get_deploy_keys():
		var h = SaveManager.get_heros().get(GameData.hkey(k))
		if not (h is Dictionary): continue
		for e in h.get("equip", []):
			if e is Dictionary and int(e.get("lv", 0)) < lv():
				var q := int(GameData.get_item(int(e.get("id", 0))).get("quality", 1))
				if GameData.get_enhance_silver_cost(int(e.get("lv", 0)), int(e.get("lv", 0)) + 1, q) <= int(pl.get("silver", 0)): return true
	return false

func can_compose_hero() -> bool:
	for f in GameData.formulas:
		if not GameData.roles.has(int(f.get("product", 0))) or int(f.get("show", 0)) != 1: continue
		var ok := true
		for c in rewards(f.get("cost", "")):
			if SaveManager.get_item_qty(int(c[0])) < int(c[1]): ok = false; break
		if ok: return true
	return false

func has_daily_reward() -> bool:
	for m in mods:
		if m.has_method("has_daily_reward"): return m.has_daily_reward()
	return false

func has_hot_reward() -> bool:
	for m in mods:
		if m.has_method("has_hot_reward"): return m.has_hot_reward()
	return false

## FriendTip with the data of another player: {name, lv, id (ninja shown), cp, rank, clan, qlv, heros}. (x, y) = its bottom left corner, cocos style.
func player_card(parent: Control, d: Dictionary, x: float, y: float, changed := Callable()) -> void:
	for m in mods:
		if m.has_method("open_player_card"): m.open_player_card(parent, d, x, y, changed)

func has_quest_ready() -> bool:
	for m in mods:
		if m.has_method("has_quest_ready"): return m.has_quest_ready()
	return false
