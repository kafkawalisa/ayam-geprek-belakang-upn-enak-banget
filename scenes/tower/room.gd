class_name Room
extends Node2D

enum Tool { none, pencil, wings, claws }

@export var room_id: StringName
@export var room_size: Vector2 = Vector2(1920, 1080)
@export var unlock_tool: Tool = Tool.none
@onready var music: AudioStreamPlayer = $Music

func _ready() -> void:
	music.play()
	match unlock_tool:
		Tool.pencil:
			Global.pencil_unlocked = true
		Tool.wings:
			Global.wings_unlocked = true
		Tool.claws:
			Global.claws_unlocked = true
