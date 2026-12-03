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

	var next_room: Node2D = (ROOMS[room_id] as PackedScene).instantiate()
	var offset := Vector2.ZERO
	if EXIT_DIRECTIONS.has(direction):
		var dir: Vector2 = EXIT_DIRECTIONS[direction]
		offset = Vector2(dir.x * SCREEN_SIZE.x, dir.y * SCREEN_SIZE.y)
	next_room.position = offset
	world_container.add_child(next_room)

	# The outgoing room's collision would block the player at the seam.
	if current_room:
		for body in current_room.find_children("*", "CollisionObject2D", true, true):
			body.collision_layer = 0
			body.collision_mask = 0

	# A direction-less change is a spawn or scripted warp, so use a marker.
	if offset == Vector2.ZERO:
		player.global_position = _find_spawn(next_room, entry)
		player.velocity = Vector2.ZERO
		_finish_room_swap(next_room, offset)
		return

	# Directional transition: the player keeps moving, and their world position
	# is already correct relative to the adjacent room. Just pan the camera.
	var camera_home := camera.position
	var tween := create_tween()
	tween.set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(camera, "position", camera_home + offset, TRANSITION_TIME)
	await tween.finished

	_finish_room_swap(next_room, offset)

func _find_spawn(room: Node2D, entry: StringName) -> Vector2:
	for marker in room.find_children("*", "EntryPoint", true, true):
		if marker.entry_id == entry:
			return marker.global_position
	push_warning("No EntryPoint '%s' in %s" % [entry, room.name])
	return Vector2.ZERO

func _finish_room_swap(next_room: Node2D, offset: Vector2) -> void:
	if current_room:
		current_room.visible = false # avoid a one-frame overlap at the origin
		current_room.queue_free()

	next_room.position = Vector2.ZERO
	camera.position -= offset
	# Shift the player with the room so their on-screen position never changes.
	# Velocity and all ability state are untouched.
	player.global_position -= offset

	current_room = next_room
	is_transitioning = false
