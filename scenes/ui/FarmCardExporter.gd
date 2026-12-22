class_name FarmCardExporter
extends RefCounted

const CARD_W: int = 640
const CARD_H: int = 360

static func build_summary_text(slot_idx: int = -1) -> String:
	var slot: int = slot_idx if slot_idx > 0 else (SaveManager.active_slot if is_instance_valid(SaveManager) else 1)
	var farm_name: String = "Kebun Cozy"
	if is_instance_valid(SaveManager) and SaveManager.has_method("get_slot_meta"):
		var meta: Dictionary = SaveManager.get_slot_meta(slot)
		var fn: String = str(meta.get("farm_name", "")).strip_edges()
		if fn != "":
			farm_name = fn
	var year_n: int = TimeManager.year if is_instance_valid(TimeManager) else 1
	var season_n: String = TimeManager.get_season().capitalize() if is_instance_valid(TimeManager) else "Spring"
	var day_n: int = TimeManager.day if is_instance_valid(TimeManager) else 1
	var gold_n: int = InventoryManager.gold if is_instance_valid(InventoryManager) else 0
	var house_lv: int = InventoryManager.house_level if is_instance_valid(InventoryManager) else 1
	var mine_fl: int = int(InventoryManager.get_meta("mine_deepest_floor", 0)) if is_instance_valid(InventoryManager) else 0
	var prog: Dictionary = InventoryManager.get_almanac_progress() if is_instance_valid(InventoryManager) else { "discovered": 0, "total": 0, "pct": 0 }
	var aria_h: int = FriendshipManager.get_hearts("npc_aria") if is_instance_valid(FriendshipManager) else 0
	var bima_h: int = FriendshipManager.get_hearts("npc_bima") if is_instance_valid(FriendshipManager) else 0
	var tree_ok: bool = InventoryManager.ancient_tree_restored if is_instance_valid(InventoryManager) else false
	var app_ver: String = str(ProjectSettings.get_setting("application/config/version", "1.5.1"))
	return "COZY FARM v%s | %s | Th.%d %s Hr.%d | %dg | Rumah Lv%d | Tambang Lt.%d/15 | Almanac %d/%d (%d%%) | Aria %d♥ Bima %d♥%s" % [
		app_ver, farm_name, year_n, season_n, day_n, gold_n, house_lv, mine_fl,
		int(prog.get("discovered", 0)), int(prog.get("total", 0)), int(prog.get("pct", 0)),
		aria_h, bima_h, " | Berkah Pohon Kuno ★" if tree_ok else ""
	]

static func render_card_image(slot_idx: int = -1) -> Image:
	var img: Image = Image.create(CARD_W, CARD_H, false, Image.FORMAT_RGBA8)
	var bg_parchment := Color(0.95, 0.90, 0.78, 1.0)
	var border_dark := Color(0.36, 0.24, 0.14, 1.0)
	var border_gold := Color(0.82, 0.65, 0.25, 1.0)
	var header_bg := Color(0.28, 0.42, 0.24, 1.0)
	var card_panel := Color(0.91, 0.84, 0.69, 1.0)
	var accent_green := Color(0.35, 0.62, 0.30, 1.0)
	var accent_amber := Color(0.86, 0.60, 0.18, 1.0)

	img.fill(bg_parchment)
	# Outer & inner parchment frame
	img.fill_rect(Rect2i(0, 0, CARD_W, 8), border_dark)
	img.fill_rect(Rect2i(0, CARD_H - 8, CARD_W, 8), border_dark)
	img.fill_rect(Rect2i(0, 0, 8, CARD_H), border_dark)
	img.fill_rect(Rect2i(CARD_W - 8, 0, 8, CARD_H), border_dark)
	img.fill_rect(Rect2i(12, 12, CARD_W - 24, 4), border_gold)
	img.fill_rect(Rect2i(12, CARD_H - 16, CARD_W - 24, 4), border_gold)

	# Header band
	img.fill_rect(Rect2i(20, 22, CARD_W - 40, 56), header_bg)
	img.fill_rect(Rect2i(20, 74, CARD_W - 40, 4), border_gold)

	# Two stat panels
	img.fill_rect(Rect2i(24, 92, 288, 228), card_panel)
	img.fill_rect(Rect2i(328, 92, 288, 228), card_panel)

	# Progress bar for Almanac & Mine
	var prog: Dictionary = InventoryManager.get_almanac_progress() if is_instance_valid(InventoryManager) else { "pct": 0 }
	var pct: int = clampi(int(prog.get("pct", 0)), 0, 100)
	img.fill_rect(Rect2i(40, 260, 256, 18), border_dark)
	if pct > 0:
		img.fill_rect(Rect2i(42, 262, int(252.0 * float(pct) / 100.0), 14), accent_green)

	var mine_fl: int = clampi(int(InventoryManager.get_meta("mine_deepest_floor", 0)) if is_instance_valid(InventoryManager) else 0, 0, 15)
	img.fill_rect(Rect2i(344, 260, 256, 18), border_dark)
	if mine_fl > 0:
		img.fill_rect(Rect2i(346, 262, int(252.0 * float(mine_fl) / 15.0), 14), accent_amber)

	# Ancient Tree Restoration badge
	if is_instance_valid(InventoryManager) and InventoryManager.ancient_tree_restored:
		img.fill_rect(Rect2i(CARD_W - 68, 32, 36, 36), border_gold)
		img.fill_rect(Rect2i(CARD_W - 62, 38, 24, 24), accent_green)

	return img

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
