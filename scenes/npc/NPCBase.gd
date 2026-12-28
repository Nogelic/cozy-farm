extends CharacterBody2D

const CharacterSpriteHelper = preload("res://scenes/main/CharacterSpriteHelper.gd")

@export var npc_id: String = "npc_aria"
@export var move_speed: float = 55.0

var npc_def: Dictionary = {}
var target_pos: Vector2 = Vector2.ZERO
var has_target: bool = false
var _waypoints: PackedVector2Array = PackedVector2Array()
var _waypoint_idx: int = 0
var _pathfinder: RefCounted = null
var _last_sched_dest: Vector2 = Vector2.INF
var _facing: Vector2 = Vector2.DOWN
var _last_anim_name: String = ""
var _player_ref: Node2D = null
var _player_lookup_done: bool = false
@onready var sprite: AnimatedSprite2D = get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
@onready var interact_bubble: Sprite2D = get_node_or_null("InteractBubble") as Sprite2D

func _ready() -> void:
	npc_def = GameData.npcs.get(npc_id, {})
	if sprite != null and sprite.sprite_frames == null:
		var sheet_path := "res://assets/sprites/npc_bima_sheet.png" if npc_id == "npc_bima" else "res://assets/sprites/npc_aria_sheet.png"
		sprite.sprite_frames = CharacterSpriteHelper.build_character_frames(sheet_path, false)
		_play_anim_if_changed("idle_down")
	if not EventBus.minute_changed.is_connected(_on_minute_changed):
		EventBus.minute_changed.connect(_on_minute_changed)
	var name_lbl: Label = get_node_or_null("NameLabel") as Label
	if name_lbl == null:
		name_lbl = Label.new()
		name_lbl.name = "NameLabel"
		name_lbl.position = Vector2(-36, -24)
		name_lbl.custom_minimum_size = Vector2(72, 14)
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(name_lbl)
	else:
		name_lbl.offset_left = -36.0
		name_lbl.offset_top = -24.0
		name_lbl.offset_right = 36.0
		name_lbl.offset_bottom = -10.0
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.text = str(npc_def.get("name", npc_id))
	name_lbl.add_theme_font_size_override("font_size", 10)

func set_pathfinder(pf: RefCounted) -> void:
	_pathfinder = pf

func _play_anim_if_changed(anim_name: String) -> void:
	if sprite == null or anim_name == _last_anim_name:
		return
	_last_anim_name = anim_name
	sprite.play(anim_name)

func _resolve_player_ref() -> void:
	if _player_ref != null and is_instance_valid(_player_ref):
		return
	var p: Node = get_parent()
	if p != null:
		_player_ref = p.get_node_or_null("Player") as Node2D
		if _player_ref != null:
			_player_lookup_done = true
			return
	if is_inside_tree() and get_tree() != null and get_tree().current_scene != null:
		_player_ref = get_tree().current_scene.get_node_or_null("YSortRoot/Player") as Node2D
		if _player_ref == null:
			_player_ref = get_tree().current_scene.get_node_or_null("Player") as Node2D
	_player_lookup_done = true

func _physics_process(delta: float) -> void:
	var dt: float = minf(delta, 0.05)
	if interact_bubble != null:
		if not _player_lookup_done or (_player_ref != null and not is_instance_valid(_player_ref)):
			_resolve_player_ref()
		var show_bubble: bool = _player_ref != null and _player_ref.global_position.distance_squared_to(global_position) <= 1764.0
		if interact_bubble.visible != show_bubble:
			interact_bubble.visible = show_bubble
	if TimeManager.is_paused or not has_target:
		velocity = Vector2.ZERO
		_play_anim_if_changed("idle_" + CharacterSpriteHelper.dir_suffix(_facing))
		return
	var active_wp: Vector2 = _waypoints[_waypoint_idx] if _waypoint_idx < _waypoints.size() else target_pos
	var diff: Vector2 = active_wp - global_position
	var is_last_wp: bool = _waypoint_idx >= _waypoints.size() - 1
	var stop_dist_sq: float = 16.0 if is_last_wp else 36.0
	if diff.length_squared() <= stop_dist_sq:
		if not is_last_wp:
			_waypoint_idx += 1
		else:
			velocity = Vector2.ZERO
			has_target = false
			_waypoints = PackedVector2Array()
			_waypoint_idx = 0
			_play_anim_if_changed("idle_" + CharacterSpriteHelper.dir_suffix(_facing))
	else:
		_facing = diff.normalized()
		velocity = _facing * move_speed * (dt / maxf(0.001, delta))
		_play_anim_if_changed("walk_" + CharacterSpriteHelper.dir_suffix(_facing))
		move_and_slide()

func _on_minute_changed(_year: int, _season: String, _day: int, minute: int) -> void:
	apply_schedule_for_minute(minute)

func apply_schedule_for_minute(minute: int) -> void:
	var schedules: Dictionary = npc_def.get("schedules", {})
	var sched_key: String = "default"
	if TimeManager.get_today_festival() != "" and schedules.has("festival"):
		sched_key = "festival"
	elif TimeManager.weather_today in ["rain", "storm"]:
		if TimeManager.weather_today == "storm" and schedules.has("storm"):
			sched_key = "storm"
		elif schedules.has("rain"):
			sched_key = "rain"
		elif schedules.has("rainy"):
			sched_key = "rainy"
	var sched: Array = schedules.get(sched_key, [])
	if sched.is_empty():
		return
	var chosen: Dictionary = {}
	var chosen_min: int = -1
	for entry in sched:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var em: int = int(entry.get("minute", -1))
		if em <= minute and em >= chosen_min:
			chosen_min = em
			chosen = entry
	if chosen.is_empty():
		chosen = sched[0] if typeof(sched[0]) == TYPE_DICTIONARY else {}
	if chosen.is_empty():
		return
	var dest := Vector2(float(chosen.get("x", 0)) * 16.0, float(chosen.get("y", 0)) * 16.0)
	if dest.is_equal_approx(_last_sched_dest) and (has_target or global_position.distance_to(dest) <= 6.0):
		return
	_last_sched_dest = dest
	target_pos = dest
	_waypoint_idx = 0
	if _pathfinder != null and _pathfinder.has_method("get_world_path"):
		_waypoints = _pathfinder.get_world_path(global_position, dest)
		if _waypoints.is_empty():
			_waypoints = PackedVector2Array([dest])
		target_pos = _waypoints[_waypoints.size() - 1]
	else:
		_waypoints = PackedVector2Array([dest])
	has_target = global_position.distance_to(target_pos) > 4.0

func _spawn_heart_popup() -> void:
	var tex_path: String = "res://assets/sprites/animals_and_decor.png"
	if not is_inside_tree() or not ResourceLoader.exists(tex_path):
		return
	var heart := Sprite2D.new()
	heart.texture = load(tex_path) as Texture2D
	heart.region_enabled = true
	heart.region_rect = Rect2(96, 0, 16, 16)
	heart.position = Vector2(0, -24)
	heart.z_index = 20
	add_child(heart)
	var tw: Tween = create_tween()
	tw.set_parallel(true)
	tw.tween_property(heart, "position", Vector2(0, -36), 0.75)
	tw.tween_property(heart, "modulate:a", 0.0, 0.75)
	tw.chain().tween_callback(heart.queue_free)

static func is_auto_giftable(item_id: String) -> bool:
	if item_id == "":
		return false
	if item_id.begins_with("tool_") or item_id.begins_with("seed_") or item_id.begins_with("craft_") or item_id.begins_with("deco_") or item_id.begins_with("sprinkler") or item_id.begins_with("ore_") or item_id.begins_with("bar_") or item_id.begins_with("trophy_"):
		return false
	if item_id in ["res_wood", "res_stone", "item_hay", "artisan_preserves_jar", "artisan_cheese_press"]:
		return false
	return true

func _find_hud() -> Node:
	if not is_inside_tree():
		return null
	var tree: SceneTree = get_tree()
	if tree != null and tree.current_scene != null:
		var h: Node = tree.current_scene.get_node_or_null("HUD")
		if h != null:
			return h
	var cur: Node = get_parent()
	while cur != null:
		var sh: Node = cur.get_node_or_null("HUD")
		if sh != null:
			return sh
		cur = cur.get_parent()
	return null

func interact() -> void:
	EventBus.tutorial_action.emit("talked_npc")
	if FriendshipManager.try_complete_weekly_quest(npc_id):
		var wq: Dictionary = FriendshipManager.get_weekly_quest(npc_id)
		var q_item_name: String = str(GameData.get_item(str(wq.get("item_id", ""))).get("name", str(wq.get("item_id", ""))))
		AudioManager.play_sfx_named("quest_complete")
		_spawn_heart_popup()
		EventBus.dialog_requested.emit(npc_id, [
			"Terima kasih! Ini tepat %dx %s yang aku cari minggu ini." % [int(wq.get("qty", 1)), q_item_name],
			"Hadiah Quest Mingguan: +%dG & +%d Persahabatan!" % [int(wq.get("gold", 0)), int(wq.get("points", 0))]
		])
		return

	# Check eligible Heart Events BEFORE gift-handling so milestones are never swallowed by held items
	var heart_ev: Dictionary = FriendshipManager.get_next_unseen_heart_event(npc_id)
	if not heart_ev.is_empty() and EventBus.has_signal("heart_event_requested") and EventBus.heart_event_requested.get_connections().size() > 0:
		EventBus.heart_event_requested.emit(npc_id, heart_ev)
		return

	# Prevent accidental instant auto-gift when holding harvest/food: prompt player explicitly
	var active: Dictionary = InventoryManager.get_active_item()
	var item_id: String = str(active.get("item_id", ""))
	if is_auto_giftable(item_id) and not FriendshipManager.has_gifted_today(npc_id):
		var hud: Node = _find_hud()
		if hud != null and hud.has_method("show_npc_gift_prompt"):
			hud.show_npc_gift_prompt(self, item_id, InventoryManager.active_slot)
			return

	talk_only()

func confirm_give_gift(expected_item_id: String, slot_index: int) -> bool:
	if FriendshipManager.has_gifted_today(npc_id):
		talk_only()
		return false
	if slot_index < 0 or slot_index >= InventoryManager.slots.size():
		talk_only()
		return false
	var slot: Dictionary = InventoryManager.slots[slot_index]
	var item_id: String = str(slot.get("item_id", ""))
	if item_id == "" or item_id != expected_item_id or not is_auto_giftable(item_id):
		talk_only()
		return false
	var npc_name: String = npc_def.get("name", npc_id)
	if FriendshipManager.give_gift(npc_id, item_id, npc_def):
		FriendshipManager.mark_gifted_today(npc_id)
		InventoryManager.remove_item_at(slot_index, 1)
		AudioManager.play_sfx_named("gift_love")
		_spawn_heart_popup()
		var hearts_after: int = FriendshipManager.get_hearts(npc_id)
		var item_name: String = GameData.get_item(item_id).get("name", item_id)
		var tier: String = FriendshipManager.get_gift_tier(item_id, npc_def)
		var reactions: Dictionary = npc_def.get("reactions", {})
		var reaction_tpl: String = str(reactions.get(tier, "Terima kasih untuk %s-nya!"))
		var reaction: String = reaction_tpl % item_name if "%s" in reaction_tpl else reaction_tpl
		var lines: Array[String] = [reaction]
		var milestone: Dictionary = FriendshipManager.check_and_grant_milestone(npc_id)
		if not milestone.is_empty():
			lines.append(str(milestone.get("reward_text", "")))
			EventBus.toast_requested.emit(str(milestone.get("reward_text", "")))
		lines.append("(%s — %d Hati)" % [npc_name, hearts_after])
		EventBus.dialog_requested.emit(npc_id, lines)
		return true
	talk_only()
	return false

func talk_only() -> void:
	var npc_name: String = npc_def.get("name", npc_id)
	FriendshipManager.talk_to_npc(npc_id)
	var talk_milestone: Dictionary = FriendshipManager.check_and_grant_milestone(npc_id)
	if not talk_milestone.is_empty():
		EventBus.toast_requested.emit(str(talk_milestone.get("reward_text", "")))
	var heart_ev: Dictionary = FriendshipManager.get_next_unseen_heart_event(npc_id)
	if not heart_ev.is_empty() and EventBus.has_signal("heart_event_requested") and EventBus.heart_event_requested.get_connections().size() > 0:
		EventBus.heart_event_requested.emit(npc_id, heart_ev)
		return
	var fest: String = TimeManager.get_today_festival()
	var contest_msg: String = ""
	if fest != "":
		var talk_key: String = "fest_talk_%s_%d_%s_%d" % [npc_id, TimeManager.year, TimeManager.get_season(), TimeManager.day]
		if not InventoryManager.get_meta(talk_key, false):
			InventoryManager.set_meta(talk_key, true)
			FriendshipManager.add_points(npc_id, 10)
		var gift_key: String = "fest_gift_%d_%s_%d" % [TimeManager.year, TimeManager.get_season(), TimeManager.day]
		if not InventoryManager.get_meta(gift_key, false):
			InventoryManager.set_meta(gift_key, true)
			InventoryManager.add_gold(25)
			AudioManager.play_sfx_named("coin")
			EventBus.toast_requested.emit("Hadiah Festival: +25G!")
		contest_msg = "Kunjungi Stan Festival di alun-alun untuk mendaftarkan hasil panenmu!"
	var hearts: int = FriendshipManager.get_hearts(npc_id)
	var greeting: String = _pick_character_dialogue(hearts, fest)
	var dialog_lines: Array[String] = [greeting]
	if contest_msg != "":
		dialog_lines.append(contest_msg)
	dialog_lines.append("(%s — %d Hati)" % [npc_name, hearts])
	EventBus.dialog_requested.emit(npc_id, dialog_lines)

func _pick_character_dialogue(hearts: int, fest: String) -> String:
	var season: String = TimeManager.get_season().to_lower()
	var weather: String = str(TimeManager.weather_today).to_lower()
	if fest != "":
		if npc_id == "npc_bima":
			return "Haha! Selamat %s! Tempaan terbaik pun tak bisa menandingi meriahnya alun-alun hari ini!" % fest
		return "Selamat %s! Pohon-pohon pun ikut berbisik gembira merayakan hari ini bersamamu." % fest

	var pool: Array[String] = []
	if npc_id == "npc_bima":
		if weather in ["rain", "storm"]:
			pool.append("Hujan deras di luar, cocok sekali menyalakan tungku dan menempa bijih di tambang!")
			pool.append("Air hujan mendinginkan paronku terlalu cepat. Ayo berteduh atau turun ke tambang!")
		else:
			match season:
				"spring":
					pool.append("Musim semi tiba! Tanah mulai lunak, saatnya menggali batu pertama!")
				"summer":
					pool.append("Panas musim panas tak ada apa-apanya dibanding bara tungku pandai besiku!")
				"fall":
					pool.append("Angin gugur terasa sejuk—pas untuk mengangkut bijih emas dari lantai dalam.")
				"winter":
					pool.append("Salju membekukan permukaan, tapi di dasar tambang selalu hangat oleh api lentera!")
		if hearts >= 8:
			pool.append("Kau sudah kuanggap saudara seperjuangan, kawan! Palu dan beliungku selalu siap membantumu.")
		elif hearts >= 5:
			pool.append("Rahasia penambang: lantai dalam menyimpan kristal langka—tingkatkan beliungmu sebelum turun jauh!")
		elif hearts >= 2:
			pool.append("Kerja bagus di ladang! Kalau butuh logam kuat, bawakan saja bijih besi atau emas ke bengkel.")
		else:
			pool.append("Yo! Aku Bima. Kalau beliungmu tumpul atau butuh bijih tambang, kita bisa ngobrol!")
	else:
		if weather in ["rain", "storm"]:
			pool.append("Dengarlah rintik hujan membasahi daun—hari ini benih-benihmu tak perlu disiram manual.")
			pool.append("Saat hujan turun, roh air di kolam sering memanggil ikan legendaris untuk pancing Lv2.")
		else:
			match season:
				"spring":
					pool.append("Musim semi selalu membangunkan tunas baru. Rawatlah lobak dan stroberi dengan penuh kasih.")
				"summer":
					pool.append("Cahaya musim panas membuat melon tumbuh manis sekali! Jangan lupa siram setiap pagi.")
				"fall":
					pool.append("Daun-daun gugur menyuburkan tanah ladangmu. Labu dan moonberry sangat menyukai musim ini.")
				"winter":
					pool.append("Meski salju turun, akar-akar purba tetap bernapas tenang di bawah tanah hingga semi tiba.")
		if hearts >= 8:
			pool.append("Hutan dan ladangmu kini bernyanyi dalam harmoni yang sama. Terima kasih selalu menjaga alam desa ini.")
		elif hearts >= 5:
			pool.append("Bisikan angin memberitahuku: memasak hasil panen segar bisa memulihkan stamina lebih banyak.")
		elif hearts >= 2:
			pool.append("Senang melihatmu lagi! Biji bunga liar dan buah hutan selalu membuatku bersemangat.")
		else:
			pool.append("Salam hangat dari penjaga benih! Semoga tunas di ladangmu tumbuh subur hari ini.")

	if pool.is_empty():
		return "Halo! Semoga harimu menyenangkan."
	var idx: int = absi(TimeManager.day + hearts + int(TimeManager.minute_of_day / 60)) % pool.size()
	return pool[idx]
