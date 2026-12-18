extends CharacterBody2D

const CharacterSpriteHelper = preload("res://scenes/main/CharacterSpriteHelper.gd")

@export var npc_id: String = "npc_aria"
@export var move_speed: float = 55.0

var npc_def: Dictionary = {}
var target_pos: Vector2 = Vector2.ZERO
var has_target: bool = false
var _facing: Vector2 = Vector2.DOWN
@onready var sprite: AnimatedSprite2D = get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
@onready var interact_bubble: Sprite2D = get_node_or_null("InteractBubble") as Sprite2D

func _ready() -> void:
	npc_def = GameData.npcs.get(npc_id, {})
	if sprite != null and sprite.sprite_frames == null:
		var sheet_path := "res://assets/sprites/npc_bima_sheet.png" if npc_id == "npc_bima" else "res://assets/sprites/npc_aria_sheet.png"
		sprite.sprite_frames = CharacterSpriteHelper.build_character_frames(sheet_path, false)
		sprite.play("idle_down")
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

var _player_ref: Node2D = null

func _physics_process(delta: float) -> void:
	var dt: float = minf(delta, 0.05)
	if interact_bubble != null and is_inside_tree() and get_tree() and get_tree().current_scene:
		if _player_ref == null or not is_instance_valid(_player_ref):
			_player_ref = get_tree().current_scene.get_node_or_null("Player") as Node2D
		interact_bubble.visible = _player_ref != null and _player_ref.global_position.distance_to(global_position) <= 42.0
	if TimeManager.is_paused or not has_target:
		velocity = Vector2.ZERO
		if sprite != null:
			sprite.play("idle_" + CharacterSpriteHelper.dir_suffix(_facing))
		return
	var diff: Vector2 = target_pos - global_position
	if diff.length() <= 4.0:
		velocity = Vector2.ZERO
		has_target = false
		if sprite != null:
			sprite.play("idle_" + CharacterSpriteHelper.dir_suffix(_facing))
	else:
		_facing = diff.normalized()
		velocity = _facing * move_speed * (dt / maxf(0.001, delta))
		if sprite != null:
			sprite.play("walk_" + CharacterSpriteHelper.dir_suffix(_facing))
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
	for entry in sched:
		if int(entry.get("minute", -1)) == minute:
			target_pos = Vector2(float(entry.get("x", 0)) * 16.0, float(entry.get("y", 0)) * 16.0)
			has_target = true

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
	if item_id.begins_with("tool_") or item_id.begins_with("seed_") or item_id.begins_with("craft_") or item_id.begins_with("deco_") or item_id.begins_with("sprinkler") or item_id.begins_with("ore_") or item_id.begins_with("bar_"):
		return false
	if item_id in ["res_wood", "res_stone", "item_hay"]:
		return false
	return true

func interact() -> void:
	EventBus.tutorial_action.emit("talked_npc")
	if FriendshipManager.try_complete_weekly_quest(npc_id):
		var wq: Dictionary = FriendshipManager.get_weekly_quest(npc_id)
		var q_item_name: String = str(GameData.get_item(str(wq.get("item_id", ""))).get("name", str(wq.get("item_id", ""))))
		AudioManager.play_sfx_named("quest_complete")
		_spawn_heart_popup()
		EventBus.dialog_requested.emit(npc_id, [
			"Terima kasih! Ini tepat %dx %s yang aku cari minggu ini." % [int(wq.get("qty", 1)), q_item_name],
			"Hadiah Quest Mingguan: +%dg & +%d Persahabatan!" % [int(wq.get("gold", 0)), int(wq.get("points", 0))]
		])
		return
	var npc_name: String = npc_def.get("name", npc_id)
	var active: Dictionary = InventoryManager.get_active_item()
	var item_id: String = active.get("item_id", "")
	var is_giftable: bool = is_auto_giftable(item_id)
	if is_giftable and not FriendshipManager.has_gifted_today(npc_id):
		if FriendshipManager.give_gift(npc_id, item_id, npc_def):
			FriendshipManager.mark_gifted_today(npc_id)
			InventoryManager.remove_item_at(InventoryManager.active_slot, 1)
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
			return

	FriendshipManager.talk_to_npc(npc_id)
	var talk_milestone: Dictionary = FriendshipManager.check_and_grant_milestone(npc_id)
	if not talk_milestone.is_empty():
		EventBus.toast_requested.emit(str(talk_milestone.get("reward_text", "")))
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
			EventBus.toast_requested.emit("Hadiah Festival: +25g!")
		contest_msg = "Kunjungi Stan Festival di alun-alun untuk mendaftarkan hasil panenmu!"
	var hearts: int = FriendshipManager.get_hearts(npc_id)
	var greeting: String = "Halo! Semoga panenmu hari ini melimpah, ya!"
	if fest != "":
		greeting = "Selamat %s! Senang sekali merayakan hari ini bersamamu." % fest
	elif hearts >= 8:
		greeting = "Kamu sudah seperti keluarga di desa ini. Terima kasih selalu menjaga ladang & warga!"
	elif hearts >= 5:
		greeting = "Aku selalu menantikan obrolan kita! Rahasia kecil: ikan legendaris muncul saat hujan dengan pancing Lv2."
	elif TimeManager.weather_today in ["rain", "storm"]:
		greeting = "Hujan turun deras hari ini, cocok untuk memancing atau menambang!"
	elif hearts >= 2:
		greeting = "Senang melihatmu lagi, sahabat! Ini sedikit tips: masak hasil panenmu untuk stamina ekstra!"
	var dialog_lines: Array[String] = [greeting]
	if contest_msg != "":
		dialog_lines.append(contest_msg)
	dialog_lines.append("(%s — %d Hati)" % [npc_name, hearts])
	EventBus.dialog_requested.emit(npc_id, dialog_lines)
