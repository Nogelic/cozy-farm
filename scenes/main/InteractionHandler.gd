extends RefCounted

const INTERACT_RANGE: float = 28.0

static func get_context_action_label(main: Node2D) -> String:
	if main.has_method("is_in_mine") and main.is_in_mine():
		return "Tambang"
	var p: Vector2 = main.player.global_position
	if main.bed and p.distance_to(main.bed.global_position) <= INTERACT_RANGE:
		return "Rumah" if InventoryManager.house_level >= 2 else "Tidur"
	if (main.npc_aria and p.distance_to(main.npc_aria.global_position) <= INTERACT_RANGE) or (main.npc_bima and p.distance_to(main.npc_bima.global_position) <= INTERACT_RANGE):
		return "Bicara"
	if main.shop_counter and p.distance_to(main.shop_counter.global_position) <= INTERACT_RANGE:
		return "Toko"
	if main.get("notice_board") != null and p.distance_to(main.notice_board.global_position) <= INTERACT_RANGE:
		return "Papan"
	if main.pond_spot and p.distance_to(main.pond_spot.global_position) <= INTERACT_RANGE:
		var active_id_pond: String = str(InventoryManager.get_active_item().get("item_id", ""))
		if _should_refill_at_pond(active_id_pond):
			return "Isi Air"
		return "Mancing"
	if main.coop_spot and p.distance_to(main.coop_spot.global_position) <= INTERACT_RANGE:
		return "Kandang"
	if main.mine_spot and p.distance_to(main.mine_spot.global_position) <= INTERACT_RANGE:
		return "Tambang"
	if main.get("festival_stand") != null and p.distance_to(main.festival_stand.global_position) <= INTERACT_RANGE:
		return "Festival"
	if main.shipping_bin and p.distance_to(main.shipping_bin.global_position) <= INTERACT_RANGE:
		return "Jual"
	var ft: Variant = main.get("farm_tiles")
	if ft != null and main.player and main.player.has_method("get_target_grid_pos"):
		var gpos: Vector2i = main.player.get_target_grid_pos()
		var k: String = "%d,%d" % [gpos.x, gpos.y]
		var state: Dictionary = ft.tiles.get(k, {}) if ft.get("tiles") != null else {}
		var active_id: String = str(InventoryManager.get_active_item().get("item_id", ""))
		if active_id == "tool_hoe":
			var hoe_offsets: Array[Vector2i] = [Vector2i.ZERO]
			if InventoryManager.get_meta("hoe_lv2", false):
				var f_hoe: Vector2 = main.player.facing_dir if "facing_dir" in main.player else Vector2.DOWN
				hoe_offsets = ft.get_lv2_area_offsets(f_hoe) if ft.has_method("get_lv2_area_offsets") else [Vector2i(-1, 0), Vector2i.ZERO, Vector2i(1, 0)]
			for off in hoe_offsets:
				var ok_k: String = "%d,%d" % [gpos.x + off.x, gpos.y + off.y]
				if ft.tiles.get(ok_k, {}).is_empty():
					return "Cangkul"
		if active_id == "tool_watering_can":
			var w_offsets: Array[Vector2i] = [Vector2i.ZERO]
			if InventoryManager.get_meta("watering_lv2", false):
				var f_wat: Vector2 = main.player.facing_dir if "facing_dir" in main.player else Vector2.DOWN
				w_offsets = ft.get_lv2_area_offsets(f_wat) if ft.has_method("get_lv2_area_offsets") else [Vector2i(-1, 0), Vector2i.ZERO, Vector2i(1, 0)]
			for off in w_offsets:
				var wk: String = "%d,%d" % [gpos.x + off.x, gpos.y + off.y]
				var wst: Dictionary = ft.tiles.get(wk, {})
				if wst.get("tilled", false) and not wst.get("watered", false):
					return "Siram"
		if active_id == "tool_scythe" and state.get("withered", false):
			return "Sabit"
		if active_id == "tool_axe" and (state.get("tree", false) or state.get("sprinkler", false) or state.get("sprinkler_lv2", false) or state.get("scarecrow", false)):
			return "Tebang" if state.get("tree", false) else "Ambil"
		if ft.get("machines") != null and ft.machines.has(k):
			var m: Dictionary = ft.machines[k]
			var out_id: String = str(m.get("output_item", ""))
			if out_id != "" and int(m.get("hours_remaining", 0)) <= 0:
				return "Ambil"
			if out_id == "" and active_id in ["tool_axe", "tool_pickaxe"]:
				return "Ambil"
			if out_id == "":
				return "Proses"
			return "Cek"
		if ft.get("decorations") != null and ft.decorations.has(k) and active_id in ["tool_hoe", "tool_axe", "tool_pickaxe"]:
			return "Ambil"
		if active_id.begins_with("deco_") or active_id in ["craft_sprinkler", "craft_scarecrow", "artisan_preserves_jar", "artisan_cheese_press", "sprinkler_lv2"]:
			return "Pasang"
		if active_id.begins_with("seed_") and state.get("tilled", false) and state.get("crop_id", "") == "" and not state.get("tree", false):
			return "Tanam"
		if state.get("ready", false):
			return "Panen"
		var active_def: Dictionary = GameData.get_item(active_id)
		if active_def.get("edible", false) and str(active_def.get("category", "")) == "food":
			return "Makan"
	return "Pakai"

static func handle_action_pressed(main: Node2D) -> void:
	if TimeManager.is_paused:
		return
	if main.has_method("is_in_mine") and main.is_in_mine():
		var facing: Vector2 = main.player.facing_dir if "facing_dir" in main.player else Vector2.DOWN
		var target_world: Vector2 = main.player.global_position + facing * 16.0
		var res: String = main.mine_controller.interact_at_world(target_world, main.player, main.get_mine_return_pos())
		if res == "descend":
			main.current_mine_floor = main.mine_controller.current_floor
			main.max_mine_floor = maxi(main.max_mine_floor, main.mine_controller.deepest_floor)
		return
	var p: Vector2 = main.player.global_position

	if main.bed and p.distance_to(main.bed.global_position) <= INTERACT_RANGE:
		if InventoryManager.house_level >= 2 and main.get("hud") != null and main.hud.has_method("show_house_choice_modal"):
			main.hud.show_house_choice_modal()
		else:
			EventBus.sleep_requested.emit()
		return

	if main.npc_aria and p.distance_to(main.npc_aria.global_position) <= INTERACT_RANGE:
		main.npc_aria.interact()
		return

	if main.npc_bima and p.distance_to(main.npc_bima.global_position) <= INTERACT_RANGE:
		main.npc_bima.interact()
		return

	if main.shop_counter and p.distance_to(main.shop_counter.global_position) <= INTERACT_RANGE:
		EventBus.shop_requested.emit("seed_shop")
		return

	if main.get("notice_board") != null and p.distance_to(main.notice_board.global_position) <= INTERACT_RANGE:
		if main.get("hud") != null and main.hud.has_method("show_notice_board"):
			main.hud.show_notice_board()
		return

	if main.pond_spot and p.distance_to(main.pond_spot.global_position) <= INTERACT_RANGE:
		_handle_pond(main)
		return

	if main.coop_spot and p.distance_to(main.coop_spot.global_position) <= INTERACT_RANGE:
		_handle_coop(main)
		return

	if main.mine_spot and p.distance_to(main.mine_spot.global_position) <= INTERACT_RANGE:
		_handle_mine(main)
		return

	if main.get("festival_stand") != null and p.distance_to(main.festival_stand.global_position) <= INTERACT_RANGE:
		_handle_festival_stand(main)
		return

	var active_item: Dictionary = InventoryManager.get_active_item()
	var item_id: String = active_item.get("item_id", "")

	if main.shipping_bin and p.distance_to(main.shipping_bin.global_position) <= INTERACT_RANGE:
		if main.get("hud") != null and main.hud.has_method("show_shipping_bin"):
			main.hud.show_shipping_bin(main.shipping_bin)
		else:
			_ship_active_item_to_bin(item_id)
		return

	var item_def: Dictionary = GameData.get_item(item_id)
	if item_def.get("edible", false) and str(item_def.get("category", "")) == "food":
		var gpos_check: Vector2i = main.player.get_target_grid_pos()
		var ft_check: Variant = main.get("farm_tiles")
		var st_check: Dictionary = ft_check.tiles.get("%d,%d" % [gpos_check.x, gpos_check.y], {}) if (ft_check != null and ft_check.get("tiles") != null) else {}
		if not st_check.get("ready", false):
			InventoryManager.eat_item_at(InventoryManager.active_slot)
			return

	var grid_pos: Vector2i = main.player.get_target_grid_pos()
	interact_grid_pos(main, grid_pos)

static func interact_grid_pos(main: Node2D, grid_pos: Vector2i) -> void:
	if TimeManager.is_paused or main == null or main.player == null:
		return
	var tile_center := Vector2(float(grid_pos.x) * 16.0 + 8.0, float(grid_pos.y) * 16.0 + 8.0)
	if main.player.global_position.distance_to(tile_center) > 1.0 and "facing_dir" in main.player:
		main.player.facing_dir = (tile_center - main.player.global_position).normalized()
	var active_item: Dictionary = InventoryManager.get_active_item()
	var item_id: String = active_item.get("item_id", "")
	if main.player.has_method("play_action_bump"):
		main.player.play_action_bump()
	InventoryManager.set_meta("daily_action_done", true)
	EventBus.tile_interacted.emit(grid_pos, item_id)
	if main.get("farm_tiles") != null:
		if main.farm_tiles.has_method("set_target_grid_pos"):
			main.farm_tiles.set_target_grid_pos(grid_pos)
		main.farm_tiles.queue_redraw()

static func _find_tapped_landmark(main: Node2D, world_pos: Vector2) -> Node2D:
	var candidates: Array = [
		main.get("bed"),
		main.get("npc_aria"),
		main.get("npc_bima"),
		main.get("shop_counter"),
		main.get("notice_board"),
		main.get("pond_spot"),
		main.get("coop_spot"),
		main.get("mine_spot"),
		main.get("festival_stand"),
		main.get("shipping_bin")
	]
	var best: Node2D = null
	var best_dist: float = 20.0
	for c in candidates:
		if c is Node2D:
			var n := c as Node2D
			var d: float = world_pos.distance_to(n.global_position)
			if d <= best_dist:
				best_dist = d
				best = n
	return best

static func handle_tile_tap(main: Node2D, world_pos: Vector2) -> String:
	if TimeManager.is_paused or main == null or main.player == null:
		return "ignored"
	if main.has_method("is_in_mine") and main.is_in_mine():
		var dist_mine: float = main.player.global_position.distance_to(world_pos)
		if dist_mine <= INTERACT_RANGE * 1.4:
			var res: String = main.mine_controller.interact_at_world(world_pos, main.player, main.get_mine_return_pos())
			if res == "descend":
				main.current_mine_floor = main.mine_controller.current_floor
				main.max_mine_floor = maxi(main.max_mine_floor, main.mine_controller.deepest_floor)
		elif main.player.has_method("move_to_world"):
			main.player.move_to_world(world_pos, INTERACT_RANGE * 0.85, world_pos, func():
				var res2: String = main.mine_controller.interact_at_world(world_pos, main.player, main.get_mine_return_pos())
				if res2 == "descend":
					main.current_mine_floor = main.mine_controller.current_floor
					main.max_mine_floor = maxi(main.max_mine_floor, main.mine_controller.deepest_floor)
			)
		return "mine"
	var am: Variant = main.get("animal_manager")
	if am != null and am.has_method("find_tapped_animal_index"):
		var a_idx: int = am.find_tapped_animal_index(world_pos, 16.0)
		if a_idx >= 0:
			var animal_pos: Vector2 = am.get_animal_world_pos(a_idx) if am.has_method("get_animal_world_pos") else world_pos
			if animal_pos == Vector2.ZERO:
				animal_pos = world_pos
			var p_dist: float = main.player.global_position.distance_to(animal_pos)
			if p_dist <= INTERACT_RANGE:
				if main.player.has_method("cancel_tap_move"):
					main.player.cancel_tap_move()
				_pet_tapped_animal(am, a_idx)
			elif main.player.has_method("move_to_world"):
				main.player.move_to_world(
					animal_pos,
					INTERACT_RANGE * 0.75,
					animal_pos,
					func():
						if not is_instance_valid(am) or not is_instance_valid(main.player):
							return
						var cur_pos: Vector2 = am.get_animal_world_pos(a_idx) if am.has_method("get_animal_world_pos") else animal_pos
						if cur_pos == Vector2.ZERO:
							cur_pos = animal_pos
						if main.player.global_position.distance_to(cur_pos) <= INTERACT_RANGE * 1.15:
							_pet_tapped_animal(am, a_idx)
				)
			return "animal"
	var landmark: Node2D = _find_tapped_landmark(main, world_pos)
	if landmark != null:
		var p_dist: float = main.player.global_position.distance_to(landmark.global_position)
		if p_dist <= INTERACT_RANGE:
			if "facing_dir" in main.player and p_dist > 1.0:
				main.player.facing_dir = (landmark.global_position - main.player.global_position).normalized()
			if main.player.has_method("cancel_tap_move"):
				main.player.cancel_tap_move()
			handle_action_pressed(main)
		elif main.player.has_method("move_to_world"):
			main.player.move_to_world(
				landmark.global_position,
				INTERACT_RANGE * 0.75,
				landmark.global_position,
				func(): handle_action_pressed(main)
			)
		return "landmark"

	var grid_pos := Vector2i(floori(world_pos.x / 16.0), floori(world_pos.y / 16.0))
	var tile_center := Vector2(float(grid_pos.x) * 16.0 + 8.0, float(grid_pos.y) * 16.0 + 8.0)
	var ft: Variant = main.get("farm_tiles")
	var k := "%d,%d" % [grid_pos.x, grid_pos.y]
	var state: Dictionary = ft.tiles.get(k, {}) if (ft != null and ft.get("tiles") != null) else {}
	var active_id: String = str(InventoryManager.get_active_item().get("item_id", ""))
	if InventoryManager.smart_auto_tool and not state.is_empty():
		var smart_id: String = resolve_smart_tool(state, active_id)
		if smart_id != active_id:
			var smart_slot: int = InventoryManager.find_hotbar_slot(smart_id)
			if smart_slot >= 0:
				InventoryManager.set_active_slot(smart_slot)
				active_id = smart_id
	var dist: float = main.player.global_position.distance_to(tile_center)
	var has_deco: bool = ft != null and ft.get("decorations") != null and ft.decorations.has(k)
	var has_machine: bool = ft != null and ft.get("machines") != null and ft.machines.has(k)
	var can_interact_empty: bool = (active_id in ["tool_hoe", "craft_sprinkler", "sprinkler_lv2", "craft_scarecrow", "artisan_preserves_jar", "artisan_cheese_press"] or active_id.begins_with("deco_")) and dist <= INTERACT_RANGE

	if not state.is_empty() or has_deco or has_machine or can_interact_empty:
		if ft != null and ft.has_method("set_target_grid_pos"):
			ft.set_target_grid_pos(grid_pos)
		if dist <= INTERACT_RANGE:
			if main.player.has_method("cancel_tap_move"):
				main.player.cancel_tap_move()
			interact_grid_pos(main, grid_pos)
		elif main.player.has_method("move_to_world"):
			main.player.move_to_world(
				tile_center,
				20.0,
				tile_center,
				func(): interact_grid_pos(main, grid_pos)
			)
		return "tile_interact"

	if main.player.has_method("move_to_world"):
		main.player.move_to_world(world_pos, 4.0)
	return "walk"

static func _ship_active_item_to_bin(item_id: String) -> void:
	if item_id != "" and not item_id.begins_with("tool_"):
		var item_def: Dictionary = GameData.get_item(item_id)
		var item_name: String = item_def.get("name", item_id)
		if int(item_def.get("sell_price", 0)) <= 0:
			EventBus.toast_requested.emit("%s tidak bisa dijual ke kotak." % item_name)
			return
		var active_slot_dict: Dictionary = InventoryManager.get_active_item()
		var quality: int = active_slot_dict.get("quality", 0)
		var p_ovr: int = maxi(0, int(active_slot_dict.get("sell_price_override", 0)))
		if InventoryManager.remove_item_at(InventoryManager.active_slot, 1):
			InventoryManager.set_meta("daily_action_done", true)
			if p_ovr > 0:
				InventoryManager.set_meta("_pending_ship_price_override", p_ovr)
			EventBus.item_shipped.emit(item_id, 1, quality)
			AudioManager.play_tone(580.0, 0.08, 0.16)
			EventBus.toast_requested.emit("Dijual ke kotak: %s" % item_name)

static func _get_pond_candidates(season: String, weather: String, rod_lv2: bool) -> Array[String]:
	var s: String = season.to_lower()
	var w: String = weather.to_lower()
	var pool: Array[String] = ["fish_carp"]
	if w == "rain" or w == "storm":
		pool.append("fish_catfish")
	match s:
		"spring", "fall":
			pool.append("fish_salmon")
		"summer":
			pool.append("fish_tuna")
		"winter":
			pool.append("fish_ice_perch")
	if (w == "rain" or w == "storm") and rod_lv2:
		match s:
			"spring": pool.append("fish_legend_spring")
			"summer": pool.append("fish_legend_summer")
			"fall": pool.append("fish_legend_fall")
			"winter": pool.append("fish_legend_winter")
	return pool

static func _should_refill_at_pond(active_id: String) -> bool:
	if InventoryManager.get_watering_can_charge() >= InventoryManager.get_watering_can_max():
		return false
	if active_id == "tool_watering_can":
		return true
	if InventoryManager.smart_auto_tool and active_id != "tool_rod" and InventoryManager.find_hotbar_slot("tool_watering_can") >= 0:
		return true
	return false

static func resolve_smart_tool(state: Dictionary, active_id: String) -> String:
	if not InventoryManager.smart_auto_tool or state.is_empty():
		return active_id
	if state.get("ready", false) and not state.get("withered", false):
		if InventoryManager.find_hotbar_slot("tool_scythe") >= 0:
			return "tool_scythe"
		return active_id
	if state.get("withered", false) and InventoryManager.find_hotbar_slot("tool_scythe") >= 0:
		return "tool_scythe"
	if state.get("tree", false) and InventoryManager.find_hotbar_slot("tool_axe") >= 0:
		return "tool_axe"
	if (state.get("rock", false) or state.get("stone", false)) and InventoryManager.find_hotbar_slot("tool_pickaxe") >= 0:
		return "tool_pickaxe"
	if state.get("tilled", false) and not state.get("watered", false):
		if active_id.begins_with("seed_") and str(state.get("crop_id", "")) == "":
			return active_id
		if InventoryManager.find_hotbar_slot("tool_watering_can") >= 0:
			return "tool_watering_can"
	return active_id

static func _handle_pond(main: Node2D) -> void:
	var active_id: String = str(InventoryManager.get_active_item().get("item_id", ""))
	if _should_refill_at_pond(active_id):
		if active_id != "tool_watering_can":
			var w_slot: int = InventoryManager.find_hotbar_slot("tool_watering_can")
			if w_slot >= 0:
				InventoryManager.set_active_slot(w_slot)
		InventoryManager.refill_watering_can()
		AudioManager.play_sfx_named("water_refill")
		if main.get("farm_tiles") != null and main.get("pond_spot") != null:
			var pond_pos: Vector2 = main.pond_spot.global_position
			var gpos := Vector2i(floori(pond_pos.x / 16.0), floori(pond_pos.y / 16.0))
			if main.farm_tiles.has_method("_spawn_vfx"):
				main.farm_tiles._spawn_vfx(gpos, Color(0.35, 0.78, 1.0))
			if main.farm_tiles.has_method("_spawn_floating_text"):
				main.farm_tiles._spawn_floating_text(gpos, "Terisi Penuh!", Color(0.55, 0.90, 1.0))
		EventBus.toast_requested.emit("Penyiram terisi penuh! (%d/%d)" % [InventoryManager.get_watering_can_charge(), InventoryManager.get_watering_can_max()])
		return
	var rod_lv2: bool = InventoryManager.get_meta("rod_lv2", false)
	var rod_lv3: bool = InventoryManager.get_meta("rod_lv3", false)
	var using_rod: bool = InventoryManager.get_active_item().get("item_id", "") == "tool_rod"
	var fishing_logic: Node = main.get("fishing_logic")
	if not fishing_logic:
		var any_pond_space: bool = false
		for fid in _get_pond_candidates(TimeManager.get_season(), TimeManager.weather_today, rod_lv2):
			if InventoryManager.can_add_item(fid, 1):
				any_pond_space = true
				break
		if not any_pond_space:
			EventBus.toast_requested.emit("Tas penuh! Kosongkan 1 slot untuk memancing.")
		return
	var fish_id: String = fishing_logic.pick_fish_for_conditions(TimeManager.get_season(), TimeManager.weather_today)
	if not InventoryManager.can_add_item(fish_id, 1):
		EventBus.toast_requested.emit("Tas penuh! Kosongkan 1 slot untuk memancing.")
		return
	var fish_cost: int = InventoryManager.get_effective_stamina_cost(3 if rod_lv3 else (5 if rod_lv2 else 8))
	if not InventoryManager.consume_stamina(fish_cost):
		EventBus.toast_requested.emit("Stamina habis! Makan atau tidur.")
		return
	InventoryManager.set_meta("daily_action_done", true)
	var bonus_bar: float = (18.0 if using_rod else 0.0) + (18.0 if rod_lv2 else 0.0) + (18.0 if rod_lv3 else 0.0)
	fishing_logic.start_minigame(fish_id, bonus_bar)

static func _handle_coop(main: Node2D) -> void:
	if main.animal_manager:
		var active_id: String = str(InventoryManager.get_active_item().get("item_id", ""))
		if active_id == "item_hay":
			if main.animal_manager.has_method("add_hay_to_trough") and main.animal_manager.add_hay_to_trough(1):
				InventoryManager.remove_item_at(InventoryManager.active_slot, 1)
				AudioManager.play_sfx_named("deco_place")
				EventBus.toast_requested.emit("Jerami diisi ke palung (%d/12)!" % main.animal_manager.trough_hay)
			else:
				EventBus.toast_requested.emit("Palung jerami sudah penuh!")
			return
	if main.animal_manager and main.animal_manager.animals.size() > 0:
		var has_uncared: bool = false
		for a in main.animal_manager.animals:
			if not (a.get("petted_today", false) and a.get("fed_today", false)):
				has_uncared = true
				break
		var coop_cost: int = InventoryManager.get_effective_stamina_cost(2)
		if has_uncared and not InventoryManager.consume_stamina(coop_cost):
			EventBus.toast_requested.emit("Stamina habis! Makan atau tidur.")
			return
		var names: Array[String] = []
		var newly_cared: int = 0
		var missing_hay: bool = false
		var is_rainy: bool = TimeManager.weather_today in ["rain", "storm", "snow"]
		var can_graze: bool = (not is_rainy) and main.animal_manager.pasture_open
		for i in range(main.animal_manager.animals.size()):
			var a: Dictionary = main.animal_manager.animals[i]
			var was_cared: bool = a.get("petted_today", false) and a.get("fed_today", false)
			main.animal_manager.pet_animal(i)
			if not bool(a.get("fed_today", false)):
				if can_graze:
					main.animal_manager.feed_animal(i)
				elif main.animal_manager.trough_hay > 0:
					main.animal_manager.trough_hay -= 1
					main.animal_manager.feed_animal(i)
				else:
					missing_hay = true
			if not was_cared and a.get("petted_today", false) and a.get("fed_today", false):
				newly_cared += 1
			if i < 4:
				var hearts: int = main.animal_manager.get_animal_hearts(i)
				names.append("%s (♥%d)" % [a.get("name", "Hewan"), hearts])
		if main.animal_manager.has_method("_update_trough_visual"):
			main.animal_manager._update_trough_visual()
		if missing_hay:
			EventBus.toast_requested.emit("Tambahkan Jerami di palung!")
		AudioManager.play_tone(520.0, 0.08, 0.18)
		var summary: String = ", ".join(names)
		if main.animal_manager.animals.size() > 4:
			summary += " +%d lainnya" % (main.animal_manager.animals.size() - 4)
		var msg: String = "Hewan disayang! Tambahkan Jerami di palung untuk memberi makan saat hujan/salju." if missing_hay else ("Semua %d hewan sudah diberi makan & disayang! Besok pagi ada hasil ternak." % main.animal_manager.animals.size() if newly_cared > 0 else "Semua %d hewan sudah dirawat hari ini." % main.animal_manager.animals.size())
		EventBus.dialog_requested.emit("Kandang", [
			msg,
			summary
		])

static func _handle_mine(main: Node2D) -> void:
	if main.get("hud") != null and main.hud.has_method("show_mine_elevator") and main.has_method("enter_mine"):
		main.hud.show_mine_elevator(main.max_mine_floor, main.current_mine_floor, func(target_floor: int):
			main.enter_mine(target_floor)
		)
		return
	var pick_lv2: bool = InventoryManager.get_meta("pickaxe_lv2", false)
	var pick_lv3: bool = InventoryManager.get_meta("pickaxe_lv3", false)
	var using_pickaxe: bool = InventoryManager.get_active_item().get("item_id", "") == "tool_pickaxe"
	if main.max_mine_floor >= 5 and not using_pickaxe and main.get("hud") != null and main.hud.has_method("show_mine_elevator"):
		main.hud.show_mine_elevator(main.max_mine_floor, main.current_mine_floor, func(target_floor: int):
			main.current_mine_floor = target_floor
			main._cached_floor_layout.clear()
			EventBus.toast_requested.emit("Elevator ke Lantai %d" % main.current_mine_floor)
		)
		return
	var mine_gen: Node = main.get("mine_generator")
	if not mine_gen:
		return
	if main._cached_mine_floor != main.current_mine_floor or main._cached_floor_layout.is_empty():
		main._cached_mine_floor = main.current_mine_floor
		main._cached_floor_layout = mine_gen.generate_floor(main.current_mine_floor)
	var picked_key: String = ""
	var got_item: String = "res_stone"
	var fallback_ladder: bool = false
	if main._cached_floor_layout.is_empty():
		var fallback_res: Dictionary = mine_gen.mine_at_floor(main.current_mine_floor)
		got_item = str(fallback_res.get("item_id", "res_stone"))
		fallback_ladder = bool(fallback_res.get("found_ladder", false))
	else:
		var keys: Array = main._cached_floor_layout.keys()
		picked_key = str(keys[randi() % keys.size()])
		var node: Dictionary = main._cached_floor_layout[picked_key]
		match str(node.get("type", "rock")):
			"slime":
				got_item = "prod_slime_jelly"
			"copper":
				got_item = "ore_copper"
			"iron":
				got_item = "ore_iron"
			"gold":
				got_item = "ore_gold"
	var bonus_ore: bool = pick_lv3 and randf() < 0.5
	var qty: int = 3 if bonus_ore else (2 if (using_pickaxe or pick_lv2 or pick_lv3) else 1)
	var has_mining_buff: bool = false
	var inv_buff: Variant = InventoryManager.get_meta("active_buff", {})
	if typeof(inv_buff) == TYPE_DICTIONARY and str((inv_buff as Dictionary).get("type", "")) == "mining":
		has_mining_buff = true
	elif main.get("player") != null and main.player.has_meta("active_buff"):
		var player_buff: Variant = main.player.get_meta("active_buff", {})
		if typeof(player_buff) == TYPE_DICTIONARY and str((player_buff as Dictionary).get("type", "")) == "mining":
			has_mining_buff = true
	if has_mining_buff:
		qty += 1
	if not InventoryManager.can_add_item(got_item, qty):
		EventBus.toast_requested.emit("Tas penuh! Hasil tambang tidak muat.")
		return
	var mine_cost: int = InventoryManager.get_effective_stamina_cost(1 if pick_lv3 else (2 if pick_lv2 else 4))
	if not InventoryManager.consume_stamina(mine_cost):
		EventBus.toast_requested.emit("Stamina habis! Makan atau tidur.")
		return
	InventoryManager.set_meta("daily_action_done", true)
	var found_ladder: bool = fallback_ladder
	if picked_key != "":
		main._cached_floor_layout.erase(picked_key)
		found_ladder = main._cached_floor_layout.is_empty() or randf() < 0.35
	InventoryManager.add_item(got_item, qty)
	AudioManager.play_sfx_named("bonus" if bonus_ore else "mine_hit")
	if main.get("player") != null and is_instance_valid(main.player):
		var pl_sp: Node2D = main.player.get_node_or_null("AnimatedSprite2D") as Node2D
		if pl_sp != null:
			var prev_tw: Variant = pl_sp.get_meta("_squash_tween") if pl_sp.has_meta("_squash_tween") else null
			if prev_tw is Tween and (prev_tw as Tween).is_valid():
				(prev_tw as Tween).kill()
			pl_sp.scale = Vector2(1.15, 0.88)
			var tw := pl_sp.create_tween()
			tw.tween_property(pl_sp, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			pl_sp.set_meta("_squash_tween", tw)
	if bonus_ore:
		EventBus.toast_requested.emit("★ Beliung Lv.3: Bonus Bijih!")
	var item_def := GameData.get_item(got_item)
	var msg := "Lantai %d (%d batu tersisa): dapat %s x%d!" % [main.current_mine_floor, main._cached_floor_layout.size(), item_def.get("name", got_item), qty]
	if found_ladder:
		main.current_mine_floor += 1
		main.max_mine_floor = maxi(main.max_mine_floor, main.current_mine_floor)
		if is_instance_valid(InventoryManager):
			InventoryManager.set_meta("mine_deepest_floor", clampi(maxi(int(InventoryManager.get_meta("mine_deepest_floor", 0)), main.max_mine_floor), 0, 15))
		main._cached_floor_layout.clear()
		msg += " Menemukan tangga ke lantai %d!" % main.current_mine_floor
	EventBus.dialog_requested.emit("Tambang", [msg])

static func _pet_tapped_animal(am: Variant, a_idx: int) -> void:
	if am == null or a_idx < 0 or a_idx >= am.animals.size():
		return
	var a_name: String = str(am.animals[a_idx].get("name", "Ternak"))
	if am.pet_animal(a_idx):
		AudioManager.play_sfx_named("animal_happy")
		EventBus.toast_requested.emit("♥ %s senang disayang!" % a_name)
	else:
		EventBus.toast_requested.emit("%s sudah disayang hari ini." % a_name)

static func _handle_festival_stand(main: Node2D) -> void:
	if not TimeManager.is_end_of_season_festival():
		EventBus.dialog_requested.emit("Stan Festival", [
			"Pameran Panen digelar setiap akhir musim (Hari %d)!" % TimeManager.DAYS_PER_SEASON,
			"Siapkan hasil panen, ternak, atau ikan terbaikmu!"
		])
		return
	if main.get("hud") != null and main.hud.has_method("show_festival_modal"):
		main.hud.show_festival_modal()
	else:
		EventBus.dialog_requested.emit("Stan Festival", ["Selamat datang di %s!" % TimeManager.get_today_festival()])
