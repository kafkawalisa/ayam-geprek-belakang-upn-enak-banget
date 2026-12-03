extends Node2D

const SCREEN_SIZE := Vector2(1920, 1080)
const TRANSITION_TIME := 0.25

# 0 = Right, 1 = Left, 2 = Up, 3 = Down.
const EXIT_DIRECTIONS := {
	0: Vector2.RIGHT,
	1: Vector2.LEFT,
	2: Vector2.UP,
	3: Vector2.DOWN,
}

const ROOMS := {
	&"floor_1": preload("res://scenes/tower/floor_1.tscn"),
	&"floor_2": preload("res://scenes/tower/floor_2.tscn"),
}

@onready var camera: Camera2D = $Camera2D
@onready var world_container: Node2D = $WorldContainer
@onready var player: Player = $WorldContainer/Player

var current_room: Node2D
var is_transitioning := false

func _ready() -> void:
	add_to_group("room_manager")
	change_room(&"floor_1", &"start")

func change_room(room_id: StringName, entry: StringName, direction: int = -1) -> void:
	if is_transitioning or not ROOMS.has(room_id):
		return
	is_transitioning = true
	player.set_physics_process(false)
	player.visible = false

	# Place the incoming room one screen away in the exit direction so both
	# rooms are visible while the camera slides across.
	var next_room: Node2D = (ROOMS[room_id] as PackedScene).instantiate()
	var offset := Vector2.ZERO
	if EXIT_DIRECTIONS.has(direction):
		var dir: Vector2 = EXIT_DIRECTIONS[direction]
		offset = Vector2(dir.x * SCREEN_SIZE.x, dir.y * SCREEN_SIZE.y)
	next_room.position = offset
	world_container.add_child(next_room)

	# Remember where to spawn, relative to the room (before it moves back).
	var spawn_local := Vector2.ZERO
	var found_entry := false
	for marker in next_room.find_children("*", "EntryPoint", true, true):
		if marker.entry_id == entry:
			spawn_local = marker.global_position - next_room.global_position
			found_entry = true
			break
	if not found_entry:
		push_warning("No EntryPoint '%s' in %s" % [entry, next_room.name])

	if offset == Vector2.ZERO:
		_finish_room_swap(next_room, spawn_local, camera.position)
		return

	var camera_home := camera.position
	var tween := create_tween()
	tween.set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(camera, "position", camera_home + offset, TRANSITION_TIME)
	await tween.finished

	_finish_room_swap(next_room, spawn_local, camera_home)

func _finish_room_swap(next_room: Node2D, spawn_local: Vector2, camera_home: Vector2) -> void:
	if current_room:
		current_room.visible = false # avoid a one-frame overlap at the origin
		current_room.queue_free()

	next_room.position = Vector2.ZERO
	camera.position = camera_home
	player.global_position = spawn_local
	player.velocity = Vector2.ZERO
	player.visible = true
	player.set_physics_process(true)

	current_room = next_room
	is_transitioning = false
