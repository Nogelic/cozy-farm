extends PanelContainer

signal closed

var _list: VBoxContainer

func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_CENTER)
	custom_minimum_size = Vector2(320, 220)
	offset_left = -160.0
	offset_top = -110.0
	offset_right = 160.0
	offset_bottom = 110.0
	var wrapper := VBoxContainer.new()
	var close_btn := Button.new()
	close_btn.text = "Tutup Koleksi (X)"
	close_btn.pressed.connect(func():
		visible = false
		closed.emit()
	)
	wrapper.add_child(close_btn)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(300, 185)
	_list = VBoxContainer.new()
	scroll.add_child(_list)
	wrapper.add_child(scroll)
	add_child(wrapper)

const MILESTONES: Array[Dictionary] = [
	{ "pct": 25, "reward": 100, "meta": "catalog_claimed_25" },
	{ "pct": 50, "reward": 250, "meta": "catalog_claimed_50" },
	{ "pct": 75, "reward": 500, "meta": "catalog_claimed_75" },
	{ "pct": 100, "reward": 1000, "meta": "catalog_claimed_100" }
]

func rebuild() -> void:
	for c in _list.get_children():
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
	for item_id in GameData.items.keys():
		var item_def: Dictionary = GameData.items[item_id]
		var known: bool = InventoryManager.discovered_items.has(item_id)
		var cnt: int = InventoryManager.get_almanac_count(item_id)
		var lbl := Label.new()
		if known:
			lbl.text = ("[✓] %s (%dx)" % [item_def.get("name", item_id), cnt]) if cnt > 0 else ("[✓] %s" % item_def.get("name", item_id))
		else:
			lbl.text = "[ ] ???"
		_list.add_child(lbl)
