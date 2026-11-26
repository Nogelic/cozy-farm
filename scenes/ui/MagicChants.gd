extends Node

signal mana_changed

func cast_rain_chant() -> void:
	if TimeManager.is_paused:
		return
	if not InventoryManager.consume_mana(20):
		AudioManager.play_tone(220.0, 0.1)
		EventBus.toast_requested.emit("Mana tidak cukup! (%d/%d, butuh 20)" % [InventoryManager.mana, InventoryManager.max_mana])
		return
	var scene := get_tree().current_scene
	var player := scene.get_node_or_null("Player")
	var farm_tiles := scene.get_node_or_null("FarmTileManager")
	if not player or not farm_tiles:
		return
	var center: Vector2i = player.get_target_grid_pos()
	var count: int = 0
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			var k := "%d,%d" % [center.x + dx, center.y + dy]
			if farm_tiles.tiles.has(k):
				var t: Dictionary = farm_tiles.tiles[k]
				if typeof(t) == TYPE_DICTIONARY and t.get("tilled", false):
					t["watered"] = true
					count += 1
	if farm_tiles.has_method("mark_dirty"):
		farm_tiles.mark_dirty()
	else:
		farm_tiles.queue_redraw()
	mana_changed.emit()
	AudioManager.play_sfx_named("water")
	EventBus.toast_requested.emit("Mantra Hujan! %d petak tersiram (Mana: %d/%d)" % [count, InventoryManager.mana, InventoryManager.max_mana])

func cast_bloom_song() -> void:
	if TimeManager.is_paused:
		return
	if not InventoryManager.consume_mana(30):
		AudioManager.play_tone(220.0, 0.1)
		EventBus.toast_requested.emit("Mana tidak cukup! (%d/%d, butuh 30)" % [InventoryManager.mana, InventoryManager.max_mana])
		return
	var scene := get_tree().current_scene
	var player := scene.get_node_or_null("Player")
	var farm_tiles := scene.get_node_or_null("FarmTileManager")
	if not player or not farm_tiles:
		return
	var center: Vector2i = player.get_target_grid_pos()
	var count: int = 0
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			var k := "%d,%d" % [center.x + dx, center.y + dy]
			if farm_tiles.tiles.has(k):
				var t: Dictionary = farm_tiles.tiles[k]
				if typeof(t) == TYPE_DICTIONARY and t.get("crop_id", "") != "" and not t.get("withered", false) and not t.get("ready", false):
					t["days_grown"] = int(t.get("days_grown", 0)) + 1
					var crop_def := GameData.get_crop(t["crop_id"])
					if t["days_grown"] >= crop_def.get("total_days", 4):
						t["ready"] = true
					count += 1
	if farm_tiles.has_method("mark_dirty"):
		farm_tiles.mark_dirty()
	else:
		farm_tiles.queue_redraw()
	mana_changed.emit()
	AudioManager.play_sfx_named("plant")
	EventBus.toast_requested.emit("Bloom Song! %d tanaman tumbuh lebih cepat (Mana: %d/%d)" % [count, InventoryManager.mana, InventoryManager.max_mana])

func cast_forest_return() -> void:
	if TimeManager.is_paused:
		return
	if not InventoryManager.consume_mana(15):
		AudioManager.play_tone(220.0, 0.1)
		EventBus.toast_requested.emit("Mana tidak cukup! (%d/%d, butuh 15)" % [InventoryManager.mana, InventoryManager.max_mana])
		return
	var scene := get_tree().current_scene
	var player := scene.get_node_or_null("Player")
	if not player:
		return
	var bed_spot := scene.get_node_or_null("Bed")
	if bed_spot:
		player.global_position = bed_spot.global_position + Vector2(0, 20)
	else:
		player.global_position = Vector2(160, 120)
	mana_changed.emit()
	AudioManager.play_sfx_named("ui_click")
	EventBus.toast_requested.emit("Forest Return! Kembali ke rumah (Mana: %d/%d)" % [InventoryManager.mana, InventoryManager.max_mana])

func cast_harvest_song() -> void:
	if TimeManager.is_paused:
		return
	if not InventoryManager.consume_mana(15):
		AudioManager.play_tone(220.0, 0.1)
		EventBus.toast_requested.emit("Mana tidak cukup! (%d/%d, butuh 15)" % [InventoryManager.mana, InventoryManager.max_mana])
		return
	var scene := get_tree().current_scene
	var player := scene.get_node_or_null("Player")
	var farm_tiles := scene.get_node_or_null("FarmTileManager")
	if not player or not farm_tiles:
		return
	var center: Vector2i = player.get_target_grid_pos()
	var count: int = 0
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			var k := "%d,%d" % [center.x + dx, center.y + dy]
			if farm_tiles.tiles.has(k):
				var t: Dictionary = farm_tiles.tiles[k]
				if typeof(t) == TYPE_DICTIONARY and t.get("ready", false) and t.get("crop_id", "") != "":
					var crop_def := GameData.get_crop(t["crop_id"])
					var out_id: String = str(crop_def.get("harvest_item_id", "crop_parsnip"))
					if InventoryManager.add_item(out_id, 1):
						var regrow: int = int(crop_def.get("regrow_days", 0))
						if regrow > 0:
							t["ready"] = false
							t["days_grown"] = int(crop_def.get("total_days", 4)) - regrow
						else:
							t["crop_id"] = ""
							t["days_grown"] = 0
							t["ready"] = false
							t["withered"] = false
						count += 1
	if farm_tiles.has_method("mark_dirty"):
		farm_tiles.mark_dirty()
	else:
		farm_tiles.queue_redraw()
	mana_changed.emit()
	AudioManager.play_sfx_named("harvest")
	EventBus.toast_requested.emit("Lagu Panen! %d tanaman dipanen (Mana: %d/%d)" % [count, InventoryManager.mana, InventoryManager.max_mana])
