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
	&"floor_3": preload("res://scenes/tower/floor_3.tscn")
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

	# Rooms live at permanent world slots. The player is already at the right
	# world position after walking through the seam, so nothing gets teleported
	# at the end of the transition.
	var base := current_room.position if current_room else Vector2.ZERO
	next_room.position = base + offset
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
		_finish_room_swap(next_room)
		return

	# Directional transition: pan the camera to the next room. The player keeps
	# moving, and their world position is already correct in the adjacent room.
	var tween := create_tween()
	tween.set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(camera, "position", camera.position + offset, TRANSITION_TIME)
	await tween.finished

	_finish_room_swap(next_room)

func _find_spawn(room: Node2D, entry: StringName) -> Vector2:
	for marker in room.find_children("*", "EntryPoint", true, true):
		if marker.entry_id == entry:
			return marker.global_position
	push_warning("No EntryPoint '%s' in %s" % [entry, room.name])
	return Vector2.ZERO

func _finish_room_swap(next_room: Node2D) -> void:
	if current_room:
		current_room.visible = false
		current_room.queue_free()

	current_room = next_room
	is_transitioning = false
