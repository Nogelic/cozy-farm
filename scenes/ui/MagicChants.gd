extends Node

signal mana_changed

func _resolve_scene_root() -> Node:
	if is_inside_tree() and get_tree().current_scene != null:
		var cs: Node = get_tree().current_scene
		if cs.get_node_or_null("Player") != null or cs.get_node_or_null("FarmTileManager") != null:
			return cs
	var cur: Node = get_parent()
	while cur != null:
		if cur.get_node_or_null("Player") != null or cur.get_node_or_null("FarmTileManager") != null:
			return cur
		cur = cur.get_parent()
	if is_inside_tree():
		return get_tree().current_scene
	return null

func _find_world_node(scene: Node, node_name: String) -> Node:
	if scene == null:
		return null
	var n: Node = scene.get_node_or_null("YSortRoot/" + node_name)
	if n != null:
		return n
	return scene.get_node_or_null(node_name)

func cast_rain_chant() -> void:
	if TimeManager.is_paused:
		return
	var scene := _resolve_scene_root()
	if not scene:
		return
	var player := _find_world_node(scene, "Player")
	var farm_tiles := scene.get_node_or_null("FarmTileManager")
	if not player or not farm_tiles:
		return
	var center: Vector2i = player.get_target_grid_pos()
	var valid_tiles: Array[Dictionary] = []
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			var k := "%d,%d" % [center.x + dx, center.y + dy]
			if farm_tiles.tiles.has(k):
				var t: Variant = farm_tiles.tiles[k]
				if typeof(t) == TYPE_DICTIONARY and t.get("tilled", false) and not t.get("watered", false) and not t.get("withered", false):
					valid_tiles.append(t)
	if valid_tiles.is_empty():
		AudioManager.play_tone(220.0, 0.08)
		EventBus.toast_requested.emit("Tidak ada petak tanah kering di sekitar!")
		return
	if not InventoryManager.consume_mana(20):
		AudioManager.play_tone(220.0, 0.1)
		EventBus.toast_requested.emit("Mana tidak cukup! (%d/%d, butuh 20)" % [InventoryManager.mana, InventoryManager.max_mana])
		return
	for t in valid_tiles:
		t["watered"] = true
	var count: int = valid_tiles.size()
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
	var scene := _resolve_scene_root()
	if not scene:
		return
	var player := _find_world_node(scene, "Player")
	var farm_tiles := scene.get_node_or_null("FarmTileManager")
	if not player or not farm_tiles:
		return
	var center: Vector2i = player.get_target_grid_pos()
	var valid_tiles: Array[Dictionary] = []
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			var k := "%d,%d" % [center.x + dx, center.y + dy]
			if farm_tiles.tiles.has(k):
				var t: Variant = farm_tiles.tiles[k]
				if typeof(t) == TYPE_DICTIONARY and str(t.get("crop_id", "")) != "" and not t.get("withered", false) and not t.get("ready", false):
					valid_tiles.append(t)
	if valid_tiles.is_empty():
		AudioManager.play_tone(220.0, 0.08)
		EventBus.toast_requested.emit("Tidak ada tanaman tumbuh di sekitar!")
		return
	if not InventoryManager.consume_mana(30):
		AudioManager.play_tone(220.0, 0.1)
		EventBus.toast_requested.emit("Mana tidak cukup! (%d/%d, butuh 30)" % [InventoryManager.mana, InventoryManager.max_mana])
		return
	for t in valid_tiles:
		t["days_grown"] = int(t.get("days_grown", 0)) + 1
		var crop_def := GameData.get_crop(t["crop_id"])
		if t["days_grown"] >= crop_def.get("total_days", 4):
			t["ready"] = true
	var count: int = valid_tiles.size()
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
	var scene := _resolve_scene_root()
	var player := _find_world_node(scene, "Player")
	if not player:
		return
	var bed_spot := _find_world_node(scene, "Bed")
	var target_pos: Vector2 = bed_spot.global_position + Vector2(0, 20) if bed_spot else Vector2(160, 120)
	if scene != null:
		var mine_ctrl: Variant = scene.get("mine_controller")
		if mine_ctrl != null and bool(mine_ctrl.get("active")):
			mine_ctrl.exit_mine(player, target_pos)
		else:
			player.global_position = target_pos
	else:
		player.global_position = target_pos
	mana_changed.emit()
	AudioManager.play_sfx_named("ui_click")
	EventBus.toast_requested.emit("Forest Return! Kembali ke rumah (Mana: %d/%d)" % [InventoryManager.mana, InventoryManager.max_mana])

func cast_harvest_song() -> void:
	if TimeManager.is_paused:
		return
	var scene := _resolve_scene_root()
	if not scene:
		return
	var player := _find_world_node(scene, "Player")
	var farm_tiles := scene.get_node_or_null("FarmTileManager")
	if not player or not farm_tiles:
		return
	var center: Vector2i = player.get_target_grid_pos()
	var ready_tiles: Array[Dictionary] = []
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			var k := "%d,%d" % [center.x + dx, center.y + dy]
			if farm_tiles.tiles.has(k):
				var t: Variant = farm_tiles.tiles[k]
				if typeof(t) == TYPE_DICTIONARY and t.get("ready", false) and str(t.get("crop_id", "")) != "" and not t.get("withered", false):
					ready_tiles.append({ "state": t, "pos": Vector2i(center.x + dx, center.y + dy) })
	if ready_tiles.is_empty():
		AudioManager.play_tone(220.0, 0.08)
		EventBus.toast_requested.emit("Tidak ada tanaman siap panen!")
		return
	if not InventoryManager.consume_mana(15):
		AudioManager.play_tone(220.0, 0.1)
		EventBus.toast_requested.emit("Mana tidak cukup! (%d/%d, butuh 15)" % [InventoryManager.mana, InventoryManager.max_mana])
		return
	var count: int = 0
	for entry in ready_tiles:
		var t: Dictionary = entry["state"]
		var gpos: Vector2i = entry["pos"]
		var got: int = farm_tiles._harvest_tile(t, gpos, true)
		if got > 0:
			count += 1
	if farm_tiles.has_method("mark_dirty"):
		farm_tiles.mark_dirty()
	else:
		farm_tiles.queue_redraw()
	mana_changed.emit()
	AudioManager.play_sfx_named("harvest")
	EventBus.toast_requested.emit("Lagu Panen! %d tanaman dipanen (Mana: %d/%d)" % [count, InventoryManager.mana, InventoryManager.max_mana])
