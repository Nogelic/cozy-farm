extends CharacterBody2D

@export var npc_id: String = "npc_aria"
@export var move_speed: float = 55.0

var npc_def: Dictionary = {}
var target_pos: Vector2 = Vector2.ZERO
var has_target: bool = false

func _ready() -> void:
	npc_def = GameData.npcs.get(npc_id, {})
	EventBus.minute_changed.connect(_on_minute_changed)

func _physics_process(_delta: float) -> void:
	if not has_target:
		return
	var diff: Vector2 = target_pos - global_position
	if diff.length() <= 4.0:
		velocity = Vector2.ZERO
		has_target = false
	else:
		velocity = diff.normalized() * move_speed
		move_and_slide()

func _on_minute_changed(_year: int, _season: String, _day: int, minute: int) -> void:
	var sched: Array = npc_def.get("schedules", {}).get("default", [])
	for entry in sched:
		if entry.get("minute", -1) == minute:
			target_pos = Vector2(entry.get("x", 0) * 16, entry.get("y", 0) * 16)
			has_target = true

func interact() -> void:
	var npc_name: String = npc_def.get("name", npc_id)
	FriendshipManager.talk_to_npc(npc_id)
	var hearts: int = FriendshipManager.get_hearts(npc_id)
	EventBus.dialog_requested.emit(npc_id, [
		"Halo! Semoga panenmu hari ini melimpah, ya!",
		"(%s — %d Hati)" % [npc_name, hearts]
	])
