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

func _physics_process(_delta: float) -> void:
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
		velocity = _facing * move_speed
		if sprite != null:
			sprite.play("walk_" + CharacterSpriteHelper.dir_suffix(_facing))
		move_and_slide()

func _on_minute_changed(_year: int, _season: String, _day: int, minute: int) -> void:
	var schedules: Dictionary = npc_def.get("schedules", {})
	var sched_key: String = "default"
	if TimeManager.weather_today in ["rain", "storm"]:
		if TimeManager.weather_today == "storm" and schedules.has("storm"):
			sched_key = "storm"
		elif schedules.has("rain"):
			sched_key = "rain"
		elif schedules.has("rainy"):
			sched_key = "rainy"
	var sched: Array = schedules.get(sched_key, [])
	for entry in sched:
		if entry.get("minute", -1) == minute:
			target_pos = Vector2(entry.get("x", 0) * 16, entry.get("y", 0) * 16)
			has_target = true

func interact() -> void:
	var npc_name: String = npc_def.get("name", npc_id)
	var active: Dictionary = InventoryManager.get_active_item()
	var item_id: String = active.get("item_id", "")
	var is_giftable: bool = item_id != "" and not item_id.begins_with("tool_") and not item_id.begins_with("seed_") and not item_id.begins_with("craft_") and not item_id.begins_with("sprinkler")
	if is_giftable:
		if FriendshipManager.give_gift(npc_id, item_id, npc_def):
			InventoryManager.remove_item_at(InventoryManager.active_slot, 1)
			AudioManager.play_sfx_named("quest_complete")
			var hearts_after: int = FriendshipManager.get_hearts(npc_id)
			var item_name: String = GameData.get_item(item_id).get("name", item_id)
			var gifts: Dictionary = npc_def.get("gifts", {})
			var reaction: String = "Terima kasih untuk %s-nya!" % item_name
			if item_id in gifts.get("loved", []):
				reaction = "Wah! %s adalah kesukaanku! Terima kasih banyak!" % item_name
			elif item_id in gifts.get("liked", []):
				reaction = "Wah, terima kasih untuk %s-nya!" % item_name
			elif item_id in gifts.get("disliked", []):
				reaction = "Hmm... aku kurang suka %s, tapi tetap kuhargai niatmu." % item_name
			EventBus.dialog_requested.emit(npc_id, [
				reaction,
				"(%s — %d Hati)" % [npc_name, hearts_after]
			])
			return
		else:
			EventBus.dialog_requested.emit(npc_id, [
				"Maaf, aku sudah menerima cukup banyak hadiah minggu ini!",
				"(%s — %d Hati)" % [npc_name, FriendshipManager.get_hearts(npc_id)]
			])
			return

	FriendshipManager.talk_to_npc(npc_id)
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
		var contest_key: String = "fest_contest_%d_%s_%d" % [TimeManager.year, TimeManager.get_season(), TimeManager.day]
		if not InventoryManager.get_meta(contest_key, false):
			InventoryManager.set_meta(contest_key, true)
			var best_score: int = FriendshipManager.get_hearts(npc_id) * 15
			for slot in InventoryManager.slots:
				if not slot.is_empty():
					var def := GameData.get_item(slot.get("item_id", ""))
					var cat: String = str(def.get("category", ""))
					if cat in ["crop", "fish", "animal_product", "food"]:
						var score: int = int(def.get("sell_price", 0)) + int(slot.get("quality", 0)) * 50
						best_score = maxi(best_score, score)
			var prize: int = 150 if best_score >= 150 else (90 if best_score >= 70 else 45)
			var rank: String = "Juara 1" if prize == 150 else ("Juara 2" if prize == 90 else "Harapan")
			InventoryManager.add_gold(prize)
			FriendshipManager.add_points(npc_id, 20)
			AudioManager.play_sfx_named("quest_complete")
			contest_msg = "Kontes %s: %s! Hadiah +%dg & +20 Persahabatan!" % [fest, rank, prize]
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
