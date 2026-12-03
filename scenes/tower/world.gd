extends Node2D

const TRANSITION_TIME := 0.15

@onready var world_container: Node2D = $WorldContainer
@onready var ui_layer: CanvasLayer = $UILayer
@onready var player: Player = $WorldContainer/Player

const floor_1 = preload("res://scenes/tower/floor_1.tscn")

var current_room: Node2D
var is_transitioning := false
var fade: ColorRect

func _ready() -> void:
	add_to_group("room_manager")
	fade = ColorRect.new()
	fade.color = Color.BLACK
	fade.anchor_right = 1.0
	fade.anchor_bottom = 1.0
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.modulate.a = 0.0
	ui_layer.add_child(fade)

	change_room(floor_1, &"start")

func change_room(room_scene: PackedScene, entry: StringName) -> void:
	if is_transitioning or room_scene == null:
		return
	is_transitioning = true
	player.set_physics_process(false)

	var tween := create_tween()
	tween.tween_property(fade, "modulate:a", 1.0, TRANSITION_TIME)
	await tween.finished

	if current_room:
		current_room.queue_free()
	current_room = room_scene.instantiate()
	world_container.add_child(current_room)

	# Spawn the player at the matching entry marker in the new room.
	for marker in current_room.find_children("*", "EntryPoint", true, true):
		if marker.entry_id == entry:
			player.global_position = marker.global_position
			break
		else:
			push_warning("No EntryPoint '%s' in %s" % [entry, current_room.name])

	player.velocity = Vector2.ZERO

	var out := create_tween()
	out.tween_property(fade, "modulate:a", 0.0, TRANSITION_TIME)
	await out.finished

	player.set_physics_process(true)
	is_transitioning = false
