class_name Room
extends Node2D

@export var room_id: StringName
@export var room_size: Vector2 = Vector2(1920, 1080)
@onready var music: AudioStreamPlayer = $Music

func _ready() -> void:
	music.play()
