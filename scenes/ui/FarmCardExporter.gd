class_name FarmCardExporter
extends RefCounted

const CozyTheme = preload("res://scenes/ui/CozyTheme.gd")

const CARD_W: int = 640
const CARD_H: int = 360

static func _sanitize_text(raw: String, fallback: String = "Kebun Cozy", max_len: int = 24) -> String:
	var s: String = ""
	if is_instance_valid(SaveManager) and SaveManager.has_method("sanitize_farm_name"):
		s = SaveManager.sanitize_farm_name(raw, fallback)
	else:
		s = raw.replace("\n", " ").replace("\r", " ").replace("\t", " ").strip_edges()
		if s == "":
			s = fallback
	if max_len > 0 and s.length() > max_len:
		s = s.substr(0, max_len).strip_edges()
	return s if s != "" else fallback

static func collect_card_data(slot_idx: int = -1) -> Dictionary:
	var slot: int = slot_idx if slot_idx > 0 else (SaveManager.active_slot if is_instance_valid(SaveManager) else 1)
	var farm_name: String = "Kebun Cozy"
	if is_instance_valid(SaveManager):
		var raw_name: String = ""
		if slot_idx <= 0 or slot == SaveManager.active_slot:
			raw_name = str(SaveManager.active_farm_name)
		if raw_name.strip_edges() == "" and SaveManager.has_method("get_slot_summary"):
			var summary: Dictionary = SaveManager.get_slot_summary(slot)
			if bool(summary.get("exists", false)):
				raw_name = str(summary.get("farm_name", ""))
		if raw_name.strip_edges() == "":
			raw_name = str(SaveManager.active_farm_name)
		farm_name = _sanitize_text(raw_name, "Kebun Cozy")
	var year_n: int = TimeManager.year if is_instance_valid(TimeManager) else 1
	var season_n: String = TimeManager.season_label_id(TimeManager.get_season()) if is_instance_valid(TimeManager) else "Semi"
	var day_n: int = TimeManager.day if is_instance_valid(TimeManager) else 1
	var gold_n: int = InventoryManager.gold if is_instance_valid(InventoryManager) else 0
	var house_lv: int = InventoryManager.house_level if is_instance_valid(InventoryManager) else 1
	var mine_fl: int = int(InventoryManager.get_meta("mine_deepest_floor", 0)) if is_instance_valid(InventoryManager) else 0
	var prog: Dictionary = InventoryManager.get_almanac_progress() if is_instance_valid(InventoryManager) else { "discovered": 0, "total": 0, "pct": 0 }
	var aria_h: int = FriendshipManager.get_hearts("npc_aria") if is_instance_valid(FriendshipManager) else 0
	var bima_h: int = FriendshipManager.get_hearts("npc_bima") if is_instance_valid(FriendshipManager) else 0
	var tree_ok: bool = InventoryManager.ancient_tree_restored if is_instance_valid(InventoryManager) else false
	var app_ver: String = str(ProjectSettings.get_setting("application/config/version", "1.6.1"))
	var crops_n: int = 0
	var machines_n: int = 0
	var animals_n: int = 0
	var found_animal_mgr: bool = false
	if Engine.get_main_loop() is SceneTree:
		var tree := Engine.get_main_loop() as SceneTree
		var ftm := tree.root.find_child("FarmTileManager", true, false)
		if ftm != null:
			if "tiles" in ftm and typeof(ftm.tiles) == TYPE_DICTIONARY:
				for k in ftm.tiles.keys():
					var st: Variant = ftm.tiles[k]
					if typeof(st) == TYPE_DICTIONARY and str((st as Dictionary).get("crop_id", "")) != "":
						crops_n += 1
			if "machines" in ftm and typeof(ftm.machines) == TYPE_DICTIONARY:
				machines_n = (ftm.machines as Dictionary).size()
		var am: Node = null
		if tree.current_scene != null:
			am = tree.current_scene.get_node_or_null("AnimalManager")
		if am == null:
			am = tree.root.find_child("AnimalManager", true, false)
		if am != null and "animals" in am and typeof(am.animals) == TYPE_ARRAY:
			animals_n = (am.animals as Array).size()
			found_animal_mgr = true
	if not found_animal_mgr:
		animals_n = 0
	return {
		"slot": slot,
		"version": app_ver,
		"farm_name": farm_name,
		"year": year_n,
		"season": season_n,
		"day": day_n,
		"gold": gold_n,
		"house_level": house_lv,
		"mine_floor": mine_fl,
		"almanac_discovered": int(prog.get("discovered", 0)),
		"almanac_total": int(prog.get("total", 0)),
		"almanac_pct": clampi(int(prog.get("pct", 0)), 0, 100),
		"aria_hearts": aria_h,
		"bima_hearts": bima_h,
		"ancient_tree_restored": tree_ok,
		"crops_count": crops_n,
		"machines_count": machines_n,
		"animals_count": animals_n,
	}

static func _make_icon_rect(item_id: String, icon_size: Vector2 = Vector2(20, 20)) -> TextureRect:
	var tr := TextureRect.new()
	tr.custom_minimum_size = icon_size
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if is_instance_valid(ItemIconAtlas) and ItemIconAtlas.has_method("get_icon"):
		tr.texture = ItemIconAtlas.get_icon(item_id)
	return tr

static func build_card_control(data: Dictionary) -> Control:
	var ver: String = str(data.get("version", ProjectSettings.get_setting("application/config/version", "1.6.1")))
	var farm_name: String = _sanitize_text(str(data.get("farm_name", "Kebun Cozy")))
	var year_n: int = int(data.get("year", 1))
	var season_n: String = TimeManager.season_label_id(str(data.get("season", "spring")))
	var day_n: int = int(data.get("day", 1))
	var gold_n: int = int(data.get("gold", 0))
	var house_lv: int = int(data.get("house_level", 1))
	var mine_fl: int = clampi(int(data.get("mine_floor", 0)), 0, 15)
	var alm_disc: int = int(data.get("almanac_discovered", 0))
	var alm_tot: int = int(data.get("almanac_total", 0))
	var alm_pct: int = clampi(int(data.get("almanac_pct", 0)), 0, 100)
	var tree_ok: bool = bool(data.get("ancient_tree_restored", false))
	var crops_n: int = int(data.get("crops_count", 0))
	var machines_n: int = int(data.get("machines_count", 0))
	var animals_n: int = int(data.get("animals_count", 0))

	var root := PanelContainer.new()
	root.name = "FarmCardRoot"
	root.custom_minimum_size = Vector2(CARD_W, CARD_H)
	root.size = Vector2(CARD_W, CARD_H)
	CozyTheme.apply_to_control(root)

	var outer_sb := StyleBoxFlat.new()
	outer_sb.bg_color = Color(0.95, 0.90, 0.78, 1.0)
	outer_sb.border_color = Color(0.36, 0.24, 0.14, 1.0)
	outer_sb.set_border_width_all(6)
	outer_sb.set_corner_radius_all(8)
	outer_sb.set_content_margin_all(14)
	root.add_theme_stylebox_override("panel", outer_sb)

	var main_vb := VBoxContainer.new()
	main_vb.add_theme_constant_override("separation", 10)
	root.add_child(main_vb)

	# Header
	var hdr_panel := PanelContainer.new()
	var hdr_sb := StyleBoxFlat.new()
	hdr_sb.bg_color = Color(0.28, 0.42, 0.24, 1.0)
	hdr_sb.border_color = Color(0.82, 0.65, 0.25, 1.0)
	hdr_sb.set_border_width_all(2)
	hdr_sb.set_corner_radius_all(6)
	hdr_sb.set_content_margin_all(10)
	hdr_panel.add_theme_stylebox_override("panel", hdr_sb)

	var hdr_hb := HBoxContainer.new()
	hdr_hb.add_theme_constant_override("separation", 10)
	hdr_hb.add_child(_make_icon_rect("crop_parsnip", Vector2(28, 28)))

	var title_vb := VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title_lbl := Label.new()
	title_lbl.name = "HeaderTitleLabel"
	title_lbl.text = "COZY FARM v%s" % ver
	title_lbl.add_theme_font_size_override("font_size", 18)
	title_lbl.add_theme_color_override("font_color", Color(0.99, 0.95, 0.80, 1.0))
	title_vb.add_child(title_lbl)

	var sub_lbl := Label.new()
	sub_lbl.name = "FarmMetaLabel"
	sub_lbl.text = "%s • Th.%d %s Hr.%d" % [farm_name, year_n, season_n, day_n]
	sub_lbl.add_theme_font_size_override("font_size", 13)
	sub_lbl.add_theme_color_override("font_color", Color(0.92, 0.96, 0.86, 1.0))
	title_vb.add_child(sub_lbl)
	hdr_hb.add_child(title_vb)

	var gold_lbl := Label.new()
	gold_lbl.name = "GoldLabel"
	gold_lbl.text = "%dG" % gold_n
	gold_lbl.add_theme_font_size_override("font_size", 18)
	gold_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.35, 1.0))
	hdr_hb.add_child(gold_lbl)
	hdr_panel.add_child(hdr_hb)
	main_vb.add_child(hdr_panel)

	# Body two columns
	var body_hb := HBoxContainer.new()
	body_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hb.add_theme_constant_override("separation", 12)

	var card_sb := StyleBoxFlat.new()
	card_sb.bg_color = Color(0.91, 0.84, 0.69, 1.0)
	card_sb.border_color = Color(0.55, 0.38, 0.22, 1.0)
	card_sb.set_border_width_all(2)
	card_sb.set_corner_radius_all(6)
	card_sb.set_content_margin_all(12)

	var left_panel := PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.add_theme_stylebox_override("panel", card_sb)
	var left_vb := VBoxContainer.new()
	left_vb.add_theme_constant_override("separation", 8)

	var alm_row := HBoxContainer.new()
	alm_row.add_theme_constant_override("separation", 8)
	alm_row.add_child(_make_icon_rect("crop_strawberry", Vector2(20, 20)))
	var alm_lbl := Label.new()
	alm_lbl.name = "AlmanacLabel"
	alm_lbl.text = "Almanac: %d%% (%d/%d)" % [alm_pct, alm_disc, alm_tot]
	alm_lbl.add_theme_font_size_override("font_size", 13)
	alm_lbl.add_theme_color_override("font_color", Color(0.24, 0.16, 0.10, 1.0))
	alm_row.add_child(alm_lbl)
	left_vb.add_child(alm_row)

	var tree_row := HBoxContainer.new()
	tree_row.add_theme_constant_override("separation", 8)
	tree_row.add_child(_make_icon_rect("crop_moonberry", Vector2(20, 20)))
	var tree_lbl := Label.new()
	tree_lbl.name = "AncientTreeLabel"
	tree_lbl.text = "Pohon Kuno: Pulih ★" if tree_ok else "Pohon Kuno: Dalam Pemulihan"
	tree_lbl.add_theme_font_size_override("font_size", 13)
	tree_lbl.add_theme_color_override("font_color", Color(0.11, 0.28, 0.09, 1.0) if tree_ok else Color(0.32, 0.24, 0.16, 1.0))
	tree_row.add_child(tree_lbl)
	left_vb.add_child(tree_row)

	var house_row := HBoxContainer.new()
	house_row.add_theme_constant_override("separation", 8)
	house_row.add_child(_make_icon_rect("ore_gold", Vector2(20, 20)))
	var house_lbl := Label.new()
	house_lbl.name = "HouseMineLabel"
	house_lbl.text = "Rumah Lv.%d • Tambang Lt.%d/15" % [house_lv, mine_fl]
	house_lbl.add_theme_font_size_override("font_size", 13)
	house_lbl.add_theme_color_override("font_color", Color(0.24, 0.16, 0.10, 1.0))
	house_row.add_child(house_lbl)
	left_vb.add_child(house_row)
	left_panel.add_child(left_vb)
	body_hb.add_child(left_panel)

	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.add_theme_stylebox_override("panel", card_sb)
	var right_vb := VBoxContainer.new()
	right_vb.add_theme_constant_override("separation", 8)

	var crop_row := HBoxContainer.new()
	crop_row.add_theme_constant_override("separation", 8)
	crop_row.add_child(_make_icon_rect("tool_hoe", Vector2(20, 20)))
	var crop_lbl := Label.new()
	crop_lbl.name = "CropsCountLabel"
	crop_lbl.text = "Tanaman Aktif: %d" % crops_n
	crop_lbl.add_theme_font_size_override("font_size", 13)
	crop_lbl.add_theme_color_override("font_color", Color(0.24, 0.16, 0.10, 1.0))
	crop_row.add_child(crop_lbl)
	right_vb.add_child(crop_row)

	var mach_row := HBoxContainer.new()
	mach_row.add_theme_constant_override("separation", 8)
	mach_row.add_child(_make_icon_rect("artisan_preserves_jar", Vector2(20, 20)))
	var mach_lbl := Label.new()
	mach_lbl.name = "MachinesCountLabel"
	mach_lbl.text = "Mesin Artisan: %d" % machines_n
	mach_lbl.add_theme_font_size_override("font_size", 13)
	mach_lbl.add_theme_color_override("font_color", Color(0.24, 0.16, 0.10, 1.0))
	mach_row.add_child(mach_lbl)
	right_vb.add_child(mach_row)

	var anim_row := HBoxContainer.new()
	anim_row.add_theme_constant_override("separation", 8)
	anim_row.add_child(_make_icon_rect("prod_egg", Vector2(20, 20)))
	var anim_lbl := Label.new()
	anim_lbl.name = "AnimalsCountLabel"
	anim_lbl.text = "Ternak Kandang: %d" % animals_n
	anim_lbl.add_theme_font_size_override("font_size", 13)
	anim_lbl.add_theme_color_override("font_color", Color(0.24, 0.16, 0.10, 1.0))
	anim_row.add_child(anim_lbl)
	right_vb.add_child(anim_row)
	right_panel.add_child(right_vb)
	body_hb.add_child(right_panel)
	main_vb.add_child(body_hb)

	# Footer
	var footer_lbl := Label.new()
	footer_lbl.name = "FooterBadgeLabel"
	footer_lbl.text = "Offline • Tanpa Iklan"
	footer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer_lbl.add_theme_font_size_override("font_size", 12)
	footer_lbl.add_theme_color_override("font_color", Color(0.36, 0.24, 0.14, 1.0))
	main_vb.add_child(footer_lbl)

	return root

static func build_summary_text(slot_idx: int = -1) -> String:
	var d: Dictionary = collect_card_data(slot_idx)
	return "COZY FARM v%s | %s | Th.%d %s Hr.%d | %dG | Rumah Lv%d | Tambang Lt.%d/15 | Almanac %d/%d (%d%%) | Aria %d♥ Bima %d♥%s" % [
		str(d["version"]), str(d["farm_name"]), int(d["year"]), str(d["season"]), int(d["day"]),
		int(d["gold"]), int(d["house_level"]), int(d["mine_floor"]),
		int(d["almanac_discovered"]), int(d["almanac_total"]), int(d["almanac_pct"]),
		int(d["aria_hearts"]), int(d["bima_hearts"]),
		" | Berkah Pohon Kuno ★" if bool(d["ancient_tree_restored"]) else ""
	]

static func _render_procedural_fallback(data: Dictionary) -> Image:
	var img: Image = Image.create(CARD_W, CARD_H, false, Image.FORMAT_RGBA8)
	var bg_parchment := Color(0.95, 0.90, 0.78, 1.0)
	var border_dark := Color(0.36, 0.24, 0.14, 1.0)
	var border_gold := Color(0.82, 0.65, 0.25, 1.0)
	var header_bg := Color(0.28, 0.42, 0.24, 1.0)
	var card_panel := Color(0.91, 0.84, 0.69, 1.0)
	var accent_green := Color(0.35, 0.62, 0.30, 1.0)
	var accent_amber := Color(0.86, 0.60, 0.18, 1.0)

	img.fill(bg_parchment)
	img.fill_rect(Rect2i(0, 0, CARD_W, 8), border_dark)
	img.fill_rect(Rect2i(0, CARD_H - 8, CARD_W, 8), border_dark)
	img.fill_rect(Rect2i(0, 0, 8, CARD_H), border_dark)
	img.fill_rect(Rect2i(CARD_W - 8, 0, 8, CARD_H), border_dark)
	img.fill_rect(Rect2i(12, 12, CARD_W - 24, 4), border_gold)
	img.fill_rect(Rect2i(12, CARD_H - 16, CARD_W - 24, 4), border_gold)
	img.fill_rect(Rect2i(20, 22, CARD_W - 40, 56), header_bg)
	img.fill_rect(Rect2i(20, 74, CARD_W - 40, 4), border_gold)
	img.fill_rect(Rect2i(24, 92, 288, 228), card_panel)
	img.fill_rect(Rect2i(328, 92, 288, 228), card_panel)

	var pct: int = clampi(int(data.get("almanac_pct", 0)), 0, 100)
	img.fill_rect(Rect2i(40, 260, 256, 18), border_dark)
	if pct > 0:
		img.fill_rect(Rect2i(42, 262, int(252.0 * float(pct) / 100.0), 14), accent_green)

	var mine_fl: int = clampi(int(data.get("mine_floor", 0)), 0, 15)
	img.fill_rect(Rect2i(344, 260, 256, 18), border_dark)
	if mine_fl > 0:
		img.fill_rect(Rect2i(346, 262, int(252.0 * float(mine_fl) / 15.0), 14), accent_amber)

	if bool(data.get("ancient_tree_restored", false)):
		img.fill_rect(Rect2i(CARD_W - 68, 32, 36, 36), border_gold)
		img.fill_rect(Rect2i(CARD_W - 62, 38, 24, 24), accent_green)
	return img

static func render_card_image(slot_idx: int = -1, data_override: Dictionary = {}) -> Image:
	var data: Dictionary = collect_card_data(slot_idx)
	for k in data_override.keys():
		data[k] = data_override[k]

	if DisplayServer.get_name() != "headless" and Engine.get_main_loop() is SceneTree:
		var tree := Engine.get_main_loop() as SceneTree
		if tree.root != null:
			var vp := SubViewport.new()
			vp.size = Vector2i(CARD_W, CARD_H)
			vp.disable_3d = true
			vp.transparent_bg = false
			vp.render_target_update_mode = SubViewport.UPDATE_ONCE
			var card: Control = build_card_control(data)
			vp.add_child(card)
			tree.root.add_child(vp)
			RenderingServer.force_draw(false)
			var vp_tex := vp.get_texture()
			var gpu_img: Image = vp_tex.get_image() if vp_tex != null else null
			if vp.get_parent() != null:
				vp.get_parent().remove_child(vp)
			if card.get_parent() == vp:
				vp.remove_child(card)
			card.free()
			vp.free()
			if gpu_img != null and not gpu_img.is_empty() and gpu_img.get_width() == CARD_W and gpu_img.get_height() == CARD_H:
				return gpu_img

	return _render_procedural_fallback(data)

static func export_card(slot_idx: int = -1) -> Dictionary:
	var slot: int = slot_idx if slot_idx > 0 else (SaveManager.active_slot if is_instance_valid(SaveManager) else 1)
	var dir_path: String = "user://farm_cards"
	var abs_dir: String = ProjectSettings.globalize_path(dir_path)
	DirAccess.make_dir_recursive_absolute(abs_dir)

	var file_name: String = "cozy_farm_card_slot%d.png" % slot
	var target_path: String = "%s/%s" % [dir_path, file_name]
	var tmp_path: String = "%s.tmp.png" % target_path
	var img: Image = render_card_image(slot)
	var err: Error = img.save_png(tmp_path)
	if err != OK:
		return { "ok": false, "reason": "save_failed", "error": err }

	var abs_tmp: String = ProjectSettings.globalize_path(tmp_path)
	var abs_target: String = ProjectSettings.globalize_path(target_path)
	var rename_err: Error = DirAccess.rename_absolute(abs_tmp, abs_target)
	if rename_err != OK:
		return { "ok": false, "reason": "rename_failed", "error": rename_err }

	var bytes: int = 0
	var f := FileAccess.open(target_path, FileAccess.READ)
	if f != null:
		bytes = f.get_length()
		f.close()
	return { "ok": true, "path": target_path, "file_name": file_name, "bytes": bytes, "summary": build_summary_text(slot) }

static func export_and_notify(slot_idx: int = -1) -> Dictionary:
	var res: Dictionary = export_card(slot_idx)
	if res.get("ok", false):
		if DisplayServer.get_name() != "headless":
			DisplayServer.clipboard_set(str(res.get("summary", "")))
		if is_instance_valid(EventBus):
			EventBus.toast_requested.emit("Kartu kebun disimpan! (%s)" % str(res.get("file_name", "")))
	return res
