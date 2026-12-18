extends Node

# Time & World
signal minute_changed(year: int, season: String, day: int, minute: int)
signal day_started(year: int, season: String, day: int, weather: String)
signal location_change_requested(target_loc: String, spawn_x: int, spawn_y: int)

# Player & Inventory
signal stamina_changed(current: int, max_val: int)
signal mana_changed(current: int, max_val: int)
signal water_charge_changed(current: int, max_val: int)
signal gold_changed(new_gold: int, delta: int)
signal inventory_updated()
signal active_hotbar_changed(slot_index: int)
signal house_upgraded(new_level: int)
signal buff_changed(buff: Dictionary)

# Farming & Interaction
signal tile_interacted(grid_pos: Vector2i, tool_or_item_id: String)
signal item_shipped(item_id: String, qty: int, quality: int)

# UI & Dialog
signal dialog_requested(npc_id: String, lines: Array)
signal heart_event_requested(npc_id: String, event_data: Dictionary)
signal toast_requested(message: String)
signal shop_requested(shop_id: String)
signal sleep_requested()
signal passed_out_overnight()
signal sleep_recap_ready(total_gold: int, items: Array)
signal action_button_pressed()
signal tutorial_action(action_name: String)
signal tutorial_updated(step: int, completed: bool)
