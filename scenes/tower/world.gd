extends Node2D

const SCREEN_SIZE := Vector2(1920, 1080)
const TRANSITION_TIME := 0.25
const FOLLOW_SPEED := 14.0
const UNLIMITED := 10000000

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

# Room size in world pixels. A room exactly one screen big keeps the camera
# locked; anything larger scrolls, clamped to the room edges.
# Change FLOOR_3_SIZE to make that room wider or narrower.
const FLOOR_3_SIZE := Vector2(SCREEN_SIZE.x * 2, SCREEN_SIZE.y)
const ROOM_SIZES := {
	&"floor_1": SCREEN_SIZE,
	&"floor_2": SCREEN_SIZE,
	&"floor_3": FLOOR_3_SIZE,
}

@onready var camera: Camera2D = $Camera2D
@onready var world_container: Node2D = $WorldContainer
@onready var player: Player = $WorldContainer/Player

var current_room: Node2D
var _room_size := SCREEN_SIZE
var is_transitioning := false

func _ready() -> void:
	add_to_group("room_manager")
	change_room(&"floor_1", &"start")

# Celeste-style follow: only moves inside the current room, and never while a
# transition is panning the camera itself.
func _process(delta: float) -> void:
	if is_transitioning or current_room == null:
		return
	var target := _camera_target(current_room.position, _room_size, player.global_position)
	camera.position = camera.position.lerp(target, 1.0 - exp(-FOLLOW_SPEED * delta))

func change_room(room_id: StringName, entry: StringName, direction: int = -1) -> void:
	if is_transitioning or not ROOMS.has(room_id):
		return
	is_transitioning = true

	var next_room: Node2D = (ROOMS[room_id] as PackedScene).instantiate()
	var next_size: Vector2 = ROOM_SIZES[room_id]
	var is_directional := EXIT_DIRECTIONS.has(direction)

	# Rooms live at permanent world slots. For directional exits the slot is
	# chosen so the player's current position lands inside the next room, which
	# also handles rooms of different sizes.
	var next_pos: Vector2
	if is_directional:
		next_pos = _next_room_position(room_id, direction, next_size)
	else:
		next_pos = current_room.position if current_room else Vector2.ZERO
	next_room.position = next_pos
	world_container.add_child(next_room)

	# Let the camera cross the seam during the pan; limits are restored on swap.
	_clear_camera_limits()

	# The outgoing room's collision would block the player at the seam.
	if current_room:
		for body in current_room.find_children("*", "CollisionObject2D", true, true):
			body.collision_layer = 0
			body.collision_mask = 0

	# A direction-less change is a spawn or scripted warp, so use a marker.
	if not is_directional:
		player.global_position = _find_spawn(next_room, entry)
		player.velocity = Vector2.ZERO
		_finish_room_swap(next_room, next_size)
		return

	# Directional transition: pan to a position that shows the player inside the
	# new room. The player keeps moving; their world position is already right.
	var camera_target := _camera_target(next_pos, next_size, player.global_position)
	var tween := create_tween()
	tween.set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(camera, "position", camera_target, TRANSITION_TIME)
	await tween.finished

	_finish_room_swap(next_room, next_size)

# Align the edge we leave through, and snap the other axis to the chunk of the
# next room that contains the player. This keeps transitions correct when the
# two rooms have different widths/heights.
func _next_room_position(room_id: StringName, direction: int, next_size: Vector2) -> Vector2:
	var source_pos := current_room.position if current_room else Vector2.ZERO
	var source_size := _room_size
	var pos := source_pos
	match direction:
		0: # Right
			pos.x = source_pos.x + source_size.x
			pos.y = _aligned_axis(player.global_position.y, source_pos.y, next_size.y)
		1: # Left
			pos.x = source_pos.x - next_size.x
			pos.y = _aligned_axis(player.global_position.y, source_pos.y, next_size.y)
		2: # Up
			pos.y = source_pos.y - next_size.y
			pos.x = _aligned_axis(player.global_position.x, source_pos.x, next_size.x)
		3: # Down
			pos.y = source_pos.y + source_size.y
			pos.x = _aligned_axis(player.global_position.x, source_pos.x, next_size.x)
	return pos

func _aligned_axis(player_coord: float, source_start: float, next_size: float) -> float:
	return source_start + floor((player_coord - source_start) / next_size) * next_size

func _camera_target(room_pos: Vector2, room_size: Vector2, focus: Vector2) -> Vector2:
	var half := SCREEN_SIZE * 0.5
	var min_pos := room_pos + half
	var max_pos := room_pos + room_size - half
	if room_size.x <= SCREEN_SIZE.x:
		min_pos.x = room_pos.x + room_size.x * 0.5
		max_pos.x = min_pos.x
	if room_size.y <= SCREEN_SIZE.y:
		min_pos.y = room_pos.y + room_size.y * 0.5
		max_pos.y = min_pos.y
	return focus.clamp(min_pos, max_pos)

func _clear_camera_limits() -> void:
	camera.limit_left = -UNLIMITED
	camera.limit_top = -UNLIMITED
	camera.limit_right = UNLIMITED
	camera.limit_bottom = UNLIMITED

func _apply_camera_limits(room_pos: Vector2, room_size: Vector2) -> void:
	camera.limit_left = int(room_pos.x)
	camera.limit_top = int(room_pos.y)
	camera.limit_right = int(room_pos.x + room_size.x)
	camera.limit_bottom = int(room_pos.y + room_size.y)

func _find_spawn(room: Node2D, entry: StringName) -> Vector2:
	for marker in room.find_children("*", "EntryPoint", true, true):
		if marker.entry_id == entry:
			return marker.global_position
	push_warning("No EntryPoint '%s' in %s" % [entry, room.name])
	return Vector2.ZERO

func _finish_room_swap(next_room: Node2D, next_size: Vector2) -> void:
	if current_room:
		current_room.visible = false
		current_room.queue_free()

	current_room = next_room
	_room_size = next_size
	_apply_camera_limits(next_room.position, next_size)
	camera.position = camera.position.clamp(
		next_room.position + SCREEN_SIZE * 0.5,
		next_room.position + next_size - SCREEN_SIZE * 0.5)
	is_transitioning = false
