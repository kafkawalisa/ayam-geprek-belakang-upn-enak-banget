class_name RoomExit
extends Area2D

@export_enum("Right", "Left", "Up", "Down") var direction: int = 0

# Room id matching a key in world.gd's ROOMS dictionary.
@export var target_room: StringName
@export var target_entry: StringName = &"default"

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		var manager := get_tree().get_first_node_in_group("room_manager")
		if manager:
			manager.call.call_deferred("change_room", target_room, target_entry, direction)
