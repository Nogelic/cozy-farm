extends PanelContainer

signal closed

const CozyTheme = preload("res://scenes/ui/CozyTheme.gd")
const SafeAreaHelper = preload("res://scenes/ui/SafeAreaHelper.gd")
const FILTER_CATEGORIES: Array[String] = ["Semua", "Tanaman", "Ikan", "Tambang", "Resep"]

var _list: VBoxContainer
var _active_filter: String = "Semua"

func _ready() -> void:
	visible = false
	CozyTheme.apply_to_control(self)
	var vp: Viewport = get_viewport() if is_inside_tree() else null
	var m: Dictionary = SafeAreaHelper.get_viewport_safe_margins(vp)
	var vp_size: Vector2 = vp.get_visible_rect().size if vp != null else Vector2(640.0, 360.0)
	SafeAreaHelper.center_panel_in_viewport(self, Vector2(320.0, 220.0), m, vp_size)

	var wrapper := VBoxContainer.new()
	wrapper.add_theme_constant_override("separation", 4)
	var close_btn := Button.new()
	close_btn.text = "Tutup Koleksi (X)"
	close_btn.pressed.connect(func():
		visible = false
		closed.emit()
	)
	wrapper.add_child(close_btn)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(300, 175)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	wrapper.add_child(scroll)
	add_child(wrapper)

func set_category_filter(filter_name: String) -> void:
	if filter_name in FILTER_CATEGORIES:
		_active_filter = filter_name
		rebuild()

static func matches_filter(item_def: Dictionary, filter_name: String) -> bool:
	var cat: String = str(item_def.get("category", ""))
	match filter_name:
		"Tanaman":
			return cat in ["crop", "seed", "forage"]
		"Ikan":
			return cat == "fish"
		"Tambang":
			return cat in ["mineral", "resource"]
		"Resep":
			return cat == "food"
		_:
			return true

const MILESTONES: Array[Dictionary] = [
	{ "pct": 25, "reward": 100, "meta": "catalog_claimed_25" },
	{ "pct": 50, "reward": 250, "meta": "catalog_claimed_50" },
	{ "pct": 75, "reward": 500, "meta": "catalog_claimed_75" },
	{ "pct": 100, "reward": 1000, "meta": "catalog_claimed_100" }
]

func rebuild() -> void:
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	var orders_hdr := Label.new()
	orders_hdr.text = "── Pesanan Harian ──"
	orders_hdr.add_theme_color_override("font_color", Color(0.95, 0.85, 0.45))
	_list.add_child(orders_hdr)
	for i in range(InventoryManager.daily_orders.size()):
		var o: Dictionary = InventoryManager.daily_orders[i]
		var iid: String = str(o.get("item_id", ""))
		var req: int = int(o.get("required", 1))
		var have: int = InventoryManager.count_item(iid)
		var raw_npc: String = str(o.get("npc_id", ""))
		var npc_label: String = "Aria" if raw_npc in ["npc_aria", "aria"] else ("Bima" if raw_npc in ["npc_bima", "bima"] else raw_npc.capitalize())
		var btn := Button.new()
		if bool(o.get("completed", false)):
			btn.text = "✓ %s (%s) [Selesai]" % [str(o.get("item_name", iid)), npc_label]
			btn.disabled = true
		else:
			btn.text = "Kirim %dx %s (%d/%d) → +%dg +❤️%s" % [req, str(o.get("item_name", iid)), mini(have, req), req, int(o.get("reward_gold", 0)), npc_label]
			btn.disabled = (have < req)
			var idx: int = i
			btn.pressed.connect(func():
				if InventoryManager.fulfill_daily_order(idx):
					rebuild()
			)
		_list.add_child(btn)

	var wq_hdr := Label.new()
	wq_hdr.text = "── Quest Mingguan Warga ──"
	wq_hdr.add_theme_color_override("font_color", Color(0.95, 0.85, 0.45))
	_list.add_child(wq_hdr)
	for entry in [["npc_aria", "Aria"], ["npc_bima", "Bima"]]:
		var nid: String = entry[0]
		var nlabel: String = entry[1]
		var wq: Dictionary = FriendshipManager.get_weekly_quest(nid)
		var wq_iid: String = str(wq.get("item_id", ""))
		var wq_name: String = str(GameData.get_item(wq_iid).get("name", wq_iid))
		var wq_qty: int = int(wq.get("qty", 1))
		var wq_done: bool = bool(wq.get("completed", false))
		var wq_lbl := Label.new()
		if wq_done:
			wq_lbl.text = "✓ %s: %dx %s [Selesai]" % [nlabel, wq_qty, wq_name]
		else:
			wq_lbl.text = "• %s butuh %dx %s (+%dg)" % [nlabel, wq_qty, wq_name, int(wq.get("gold", 0))]
		_list.add_child(wq_lbl)

	var trophy_hdr := Label.new()
	trophy_hdr.text = "── Trofi Festival Musim ──"
	trophy_hdr.add_theme_color_override("font_color", Color(0.95, 0.85, 0.45))
	_list.add_child(trophy_hdr)
	if InventoryManager.festival_trophies.is_empty():
		var empty_t := Label.new()
		empty_t.text = "(Belum ada trofi — ikuti Festival Panen Hari 28)"
		_list.add_child(empty_t)
	else:
		for tk in InventoryManager.festival_trophies.keys():
			var tr: Dictionary = InventoryManager.festival_trophies[tk]
			var t_lbl := Label.new()
			t_lbl.text = "★ %s Y%d: %s (%s)" % [str(tr.get("season", "")).capitalize(), int(tr.get("year", 1)), str(tr.get("rank", "Bronze")), str(tr.get("item_name", ""))]
			_list.add_child(t_lbl)

	var rec_hdr := Label.new()
	rec_hdr.text = "── Resep Masakan ──"
	rec_hdr.add_theme_color_override("font_color", Color(0.95, 0.85, 0.45))
	_list.add_child(rec_hdr)
	for rec in GameData.recipes:
		if str(rec.get("type", "")) != "cooking":
			continue
		var rid: String = str(rec.get("id", ""))
		var out_id: String = str(rec.get("output_item_id", ""))
		var out_name: String = str(GameData.get_item(out_id).get("name", out_id))
		var unlock_rule: String = str(rec.get("unlock", "starter"))
		var unlocked: bool = InventoryManager.house_level >= 2 and InventoryManager.is_recipe_unlocked(rid, unlock_rule)
		var r_lbl := Label.new()
		r_lbl.text = "✓ %s" % out_name if unlocked else "🔒 %s (%s)" % [out_name, unlock_rule]
		_list.add_child(r_lbl)

	var total: int = GameData.items.size()
	var found: int = InventoryManager.discovered_items.size()
	var pct: int = int(floor((float(found) / maxf(1.0, float(total))) * 100.0))
	var title := Label.new()
	title.text = "Koleksi Item (%d / %d — %d%%)" % [found, total, pct]
	_list.add_child(title)
	for m in MILESTONES:
		var m_pct: int = int(m["pct"])
		var m_reward: int = int(m["reward"])
		var m_key: String = str(m["meta"])
		var claimed: bool = bool(InventoryManager.get_meta(m_key, false))
		var m_btn := Button.new()
		if claimed:
			m_btn.text = "Milestone %d%% (+%dg) [Sudah Diklaim]" % [m_pct, m_reward]
			m_btn.disabled = true
		elif pct >= m_pct:
			m_btn.text = "Klaim Milestone %d%% (+%dg)!" % [m_pct, m_reward]
			m_btn.pressed.connect(func():
				InventoryManager.set_meta(m_key, true)
				InventoryManager.add_gold(m_reward)
				AudioManager.play_sfx_named("quest_complete")
				EventBus.toast_requested.emit("Milestone Koleksi %d%%: +%dg!" % [m_pct, m_reward])
				rebuild()
			)
		else:
			m_btn.text = "Milestone %d%% (+%dg) [Terkunci]" % [m_pct, m_reward]
			m_btn.disabled = true
		_list.add_child(m_btn)
	var prog: Dictionary = InventoryManager.get_almanac_progress()
	var next_m: Dictionary = InventoryManager.get_next_almanac_milestone()
	var milestone_bar := HBoxContainer.new()
	milestone_bar.name = "AlmanacMilestoneBar"
	milestone_bar.add_theme_constant_override("separation", 6)
	var m_lbl := Label.new()
	m_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m_lbl.add_theme_font_size_override("font_size", 9)
	m_lbl.add_theme_color_override("font_color", Color(0.24, 0.16, 0.10))
	if next_m.is_empty():
		m_lbl.text = "Almanac: %d/%d • %d%% (Semua Milestone Terklaim!)" % [int(prog.get("discovered", 0)), int(prog.get("total", 0)), int(prog.get("pct", 0))]
	else:
		m_lbl.text = "Almanac: %d/%d • %d%% | Target %d%%: %s" % [int(prog.get("discovered", 0)), int(prog.get("total", 0)), int(prog.get("pct", 0)), int(next_m.get("pct", 0)), str(next_m.get("desc", ""))]
	milestone_bar.add_child(m_lbl)
	if not next_m.is_empty():
		var claim_btn := Button.new()
		claim_btn.name = "AlmanacClaimBtn"
		claim_btn.text = "Klaim"
		claim_btn.add_theme_font_size_override("font_size", 9)
		claim_btn.disabled = int(prog.get("pct", 0)) < int(next_m.get("pct", 0))
		var mid: String = str(next_m.get("id", ""))
		claim_btn.pressed.connect(func():
			var res: Dictionary = InventoryManager.claim_almanac_milestone(mid)
			if res.get("ok", false):
				rebuild()
		)
		milestone_bar.add_child(claim_btn)
	var card_btn := Button.new()
	card_btn.name = "FarmCardBtn"
	card_btn.text = "Kartu Kebun (PNG)"
	card_btn.add_theme_font_size_override("font_size", 9)
	card_btn.pressed.connect(func(): FarmCardExporter.export_and_notify())
	milestone_bar.add_child(card_btn)
	_list.add_child(milestone_bar)

	var filter_row := HBoxContainer.new()
	filter_row.name = "FilterRow"
	filter_row.add_theme_constant_override("separation", 3)
	for cat_name in FILTER_CATEGORIES:
		var fbtn := Button.new()
		fbtn.text = cat_name
		fbtn.add_theme_font_size_override("font_size", 8)
		if cat_name == _active_filter:
			fbtn.modulate = Color(1.15, 1.05, 0.72)
		var chosen: String = cat_name
		fbtn.pressed.connect(func(): set_category_filter(chosen))
		filter_row.add_child(fbtn)
	_list.add_child(filter_row)

	var grid := GridContainer.new()
	grid.name = "AlmanacGrid"
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	_list.add_child(grid)

	var cell_sb := StyleBoxFlat.new()
	cell_sb.bg_color = Color(0.95, 0.90, 0.78, 0.92)
	cell_sb.border_color = Color(0.58, 0.42, 0.24, 0.8)
	cell_sb.set_border_width_all(1)
	cell_sb.set_corner_radius_all(3)
	cell_sb.set_content_margin_all(3)

	for item_id in GameData.items.keys():
		var item_def: Dictionary = GameData.items[item_id]
		if not matches_filter(item_def, _active_filter):
			continue
		var known: bool = InventoryManager.discovered_items.has(item_id)
		var cnt: int = InventoryManager.get_almanac_count(item_id)
		var cell := PanelContainer.new()
		cell.custom_minimum_size = Vector2(92, 34)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_stylebox_override("panel", cell_sb)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		var icon: TextureRect = ItemIconAtlas.create_icon_rect(item_id, 16)
		if not known:
			icon.modulate = Color(0.18, 0.15, 0.14, 0.75)
		row.add_child(icon)
		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.add_theme_font_size_override("font_size", 8)
		if known:
			var iname: String = str(item_def.get("name", item_id))
			lbl.text = ("%s (%dx)" % [iname, cnt]) if cnt > 0 else iname
		else:
			lbl.text = "???"
		row.add_child(lbl)
		cell.add_child(row)
		grid.add_child(cell)
