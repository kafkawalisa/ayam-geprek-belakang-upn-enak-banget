extends Node2D

const SCREEN_SIZE := Vector2(1920, 1080)
const TRANSITION_TIME := 0.25
const FOLLOW_SPEED := 14.0
const UNLIMITED := 10000000
const FADE_TIME := 0.2
const FADE_HOLD := 0.05
const GAME_OVER_DELAY := 0.5
const GAME_OVER_FADE := 0.35
const GAME_OVER_HOLD := 2.5
const GAME_OVER_BLACK_FADE := 0.6
# The main menu fades to black before loading this scene, so fade in from black
# a bit slower than a respawn.
const START_FADE_TIME := 0.6
const NO_MARKER := Vector2.INF

# 0 = Right, 1 = Left, 2 = Up, 3 = Down.
const EXIT_DIRECTIONS := {
	0: Vector2.RIGHT,
	1: Vector2.LEFT,
	2: Vector2.UP,
	3: Vector2.DOWN,
}

const ROOMS := {
	&"outside": preload("res://scenes/tower/outside.tscn"),
	&"floor_1": preload("res://scenes/tower/floor_1.tscn"),
	&"floor_2": preload("res://scenes/tower/floor_2.tscn"),
	&"floor_3": preload("res://scenes/tower/floor_3.tscn"),
	&"floor_4": preload("res://scenes/tower/floor_4.tscn"),
	&"floor_5": preload("res://scenes/tower/floor_5.tscn")
}

const MAIN_MENU_PATH := "res://scenes/ui/main_menu.tscn"
const ESCAPE_MUSIC := preload("res://assets/audio/bgm/Escape.ogg")

## How much time the player gets on each floor once the escape starts.
@export var escape_floor_time := 30.0

## How far below the room's bottom edge the player must fall before respawning.
@export var pit_margin := 200.0

@onready var camera: Camera2D = $Camera2D
@onready var world_container: Node2D = $WorldContainer
@onready var player: Player = $WorldContainer/Player
@onready var fade_rect: ColorRect = $Hud/Fade
@onready var hud: CanvasLayer = $Hud
@onready var game_over_overlay: Sprite2D = $GameOverLayer/overlay
@onready var game_over_black: ColorRect = $GameOverLayer/black
@onready var game_over: AudioStreamPlayer = $GameOver


var current_room: Node2D
var _room_size := SCREEN_SIZE
var is_transitioning := false

var _current_room_id: StringName = &""
var _checkpoints: Dictionary = {}
var is_respawning := false

# Escape sequence. Starts when the player attack-dashes into the floor 5 portal.
var escape_active := false
var _escape_time_left := 0.0
var _escape_layer: CanvasLayer
var _escape_timer_label: Label
var _escape_announce_label: Label
var _escape_music: AudioStreamPlayer

func _ready() -> void:
	add_to_group("room_manager")
	_build_escape_ui()
	change_room(&"floor_5", &"from_below")
	# Start fully black (the menu already faded out) and fade the game in.
	fade_rect.modulate.a = 1.0
	await get_tree().process_frame
	await _fade_to(0.0, START_FADE_TIME)

# Celeste-style follow: only moves inside the current room, and never while a
# transition is panning the camera itself.
func _process(delta: float) -> void:
	_update_escape(delta)
	if is_transitioning or is_respawning or current_room == null:
		return
	var target := _camera_target(current_room.position, _room_size, player.get_visual_position())
	camera.position = camera.position.lerp(target, 1.0 - exp(-FOLLOW_SPEED * delta))

# Bottomless pits: if the player drops past the room's bottom edge, reload the
# room and put them back at its respawn marker.
func _physics_process(_delta: float) -> void:
	if is_transitioning or is_respawning or current_room == null:
		return
	var room_bottom := current_room.position.y + _room_size.y
	if player.global_position.y > room_bottom + pit_margin and Global.alive:
		hurt()
		if Global.alive:
			respawn()
	hud.update_hud()

func hurt() -> void:
	Global.health -= 1
	if Global.health <= 0:
		die()

func die() -> void:
	if not Global.alive:
		return
	_stop_escape()
	Global.alive = false
	Global.game_over = true
	game_over.play()
	

	# Let the death moment land before covering the screen.
	await get_tree().create_timer(GAME_OVER_DELAY).timeout
	await _fade_game_over(1.0)
	await get_tree().create_timer(GAME_OVER_HOLD).timeout
	await _fade_game_over_to_black()

	# Load by path instead of preloading: main_menu preloads the world, so a
	# preload here would be a circular reference and produce an empty scene.
	get_tree().change_scene_to_file(MAIN_MENU_PATH)

func _fade_game_over(alpha: float) -> void:
	var tween := create_tween()
	tween.tween_property(game_over_overlay, "modulate:a", alpha, GAME_OVER_FADE)
	await tween.finished

func _fade_game_over_to_black() -> void:
	var tween := create_tween()
	tween.tween_property(game_over_black, "modulate:a", 1.0, GAME_OVER_BLACK_FADE)
	await tween.finished

## Fade to black, rebuild the current room, and place the player at the
## EntryPoint closest to where they died. Pass an id to force a specific one.
## The music keeps playing (it is not restarted).
## Works as the respawn command for spikes too:
##   get_tree().get_first_node_in_group("room_manager").respawn()
func respawn(entry: StringName = &"") -> void:
	if is_respawning or is_transitioning or current_room == null:
		return
	is_respawning = true

	await _fade_to(1.0)
	_reload_current_room()

	var spawn := _respawn_position(entry)
	player.global_position = spawn
	player.reset_for_respawn()
	player.animated_sprite_2d.global_position = spawn
	camera.position = _camera_target(current_room.position, _room_size, spawn)

	await get_tree().create_timer(FADE_HOLD).timeout
	await _fade_to(0.0)
	is_respawning = false

## Stores a respawn point for a room. Call it from a checkpoint Area2D if you
## want the point to move as the player progresses.
func set_checkpoint(room_id: StringName, world_position: Vector2) -> void:
	_checkpoints[room_id] = world_position

func _fade_to(alpha: float, duration: float = FADE_TIME) -> void:
	var tween := create_tween()
	tween.tween_property(fade_rect, "modulate:a", alpha, duration)
	await tween.finished

func _reload_current_room() -> void:
	if not ROOMS.has(_current_room_id):
		return

	var room_pos := current_room.position
	var old_room := current_room
	var old_music: AudioStreamPlayer = old_room.get_node_or_null("Music")

	var next_room: Room = (ROOMS[_current_room_id] as PackedScene).instantiate()
	next_room.position = room_pos
	# Tell the fresh room not to start its own track; we carry the playing one
	# over below so a respawn never restarts the music.
	next_room.skip_autoplay = old_music != null or escape_active
	world_container.add_child(next_room)

	if old_music:
		var silent_music: AudioStreamPlayer = next_room.get_node_or_null("Music")
		if silent_music:
			next_room.remove_child(silent_music)
			silent_music.free()
		old_music.reparent(next_room)
		next_room.music = old_music

	current_room = next_room
	_room_size = next_room.room_size
	_apply_camera_limits(room_pos, _room_size)

	old_room.visible = false
	old_room.queue_free()

func _respawn_position(entry: StringName) -> Vector2:
	# An explicit id always wins, e.g. respawn(&"checkpoint") from a hazard.
	if entry != &"":
		var explicit := _marker_position(current_room, entry)
		if explicit != NO_MARKER:
			return explicit

	# Otherwise use whichever marker is closest to where the player died.
	var from := player.global_position
	var best := NO_MARKER
	var best_dist := INF
	for marker in current_room.find_children("*", "EntryPoint", true, true):
		var dist := from.distance_squared_to(marker.global_position)
		if dist < best_dist:
			best_dist = dist
			best = marker.global_position

	# Stored checkpoints (set_checkpoint) are just extra candidate points.
	if _checkpoints.has(_current_room_id):
		var stored: Vector2 = _checkpoints[_current_room_id]
		var dist := from.distance_squared_to(stored)
		if dist < best_dist:
			best_dist = dist
			best = stored

	if best != NO_MARKER:
		return best

	push_warning("No respawn marker in %s" % current_room.name)
	return current_room.position + _room_size * 0.5

func _marker_position(room: Node2D, entry: StringName) -> Vector2:
	for marker in room.find_children("*", "EntryPoint", true, true):
		if marker.entry_id == entry:
			return marker.global_position
	return NO_MARKER

func change_room(room_id: StringName, entry: StringName, direction: int = -1, target_align: int = 0, target_offset: Vector2 = Vector2.ZERO) -> void:
	if is_transitioning or is_respawning or not ROOMS.has(room_id):
		return
	is_transitioning = true
	var previous_room_id := _current_room_id
	_current_room_id = room_id

	# Escape rule: entering a lower floor resets the countdown, and reaching the
	# outside means the player made it out of the tower.
	if room_id == &"floor_1":
		$Camera2D/StaticBackground.hide()
		$Background.hide()
		$Background2.hide()
	elif room_id == &"outside":
		$Camera2D/StaticBackground.show()
		$Background.show()
		$Background2.show()
	if escape_active:
		if room_id == &"outside":
			_finish_escape()
		elif _floor_index(room_id) < _floor_index(previous_room_id):
			_reset_escape_timer()

	var next_room: Room = (ROOMS[room_id] as PackedScene).instantiate()
	# While escaping, the per-room tracks must not cut over the escape music.
	if escape_active:
		next_room.skip_autoplay = true
	var next_size: Vector2 = next_room.room_size
	var is_directional := EXIT_DIRECTIONS.has(direction)

	# Rooms live at permanent world slots. For directional exits the slot is
	# chosen so the player's current position lands inside the next room, which
	# also handles rooms of different sizes.
	var next_pos: Vector2
	if is_directional:
		next_pos = _next_room_position(room_id, direction, next_size, target_align)
		next_pos += target_offset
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
	var camera_target := _camera_target(next_pos, next_size, player.get_visual_position())
	var tween := create_tween()
	tween.set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(camera, "position", camera_target, TRANSITION_TIME)
	await tween.finished

	_finish_room_swap(next_room, next_size)

# Align the edge we leave through, and snap the other axis to the chunk of the
# next room that contains the player. This keeps transitions correct when the
# two rooms have different widths/heights.
func _next_room_position(room_id: StringName, direction: int, next_size: Vector2, target_align: int) -> Vector2:
	var source_pos := current_room.position if current_room else Vector2.ZERO
	var source_size := _room_size
	var pos := source_pos
	match direction:
		0: # Right
			pos.x = source_pos.x + source_size.x
			pos.y = _perpendicular_axis(target_align, source_pos.y, source_size.y, next_size.y, player.global_position.y)
		1: # Left
			pos.x = source_pos.x - next_size.x
			pos.y = _perpendicular_axis(target_align, source_pos.y, source_size.y, next_size.y, player.global_position.y)
		2: # Up
			pos.y = source_pos.y - next_size.y
			pos.x = _perpendicular_axis(target_align, source_pos.x, source_size.x, next_size.x, player.global_position.x)
		3: # Down
			pos.y = source_pos.y + source_size.y
			pos.x = _perpendicular_axis(target_align, source_pos.x, source_size.x, next_size.x, player.global_position.x)
	return pos

# Places the next room on the axis that is not fixed by the exit direction.
# 0 = Auto (chunk containing the player), 1 = Start (top/left),
# 2 = Center, 3 = End (bottom/right).
func _perpendicular_axis(align: int, source_start: float, source_length: float, next_length: float, player_coord: float) -> float:
	match align:
		1:
			return source_start
		2:
			return source_start + (source_length - next_length) * 0.5
		3:
			return source_start + source_length - next_length
		_:
			return source_start + floor((player_coord - source_start) / next_length) * next_length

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

# --- Escape sequence -------------------------------------------------------

## Starts the timed escape. Called by the floor 5 portal on a charged dash.
func start_escape() -> void:
	if escape_active or not Global.alive:
		return
	escape_active = true
	_escape_time_left = escape_floor_time
	_escape_timer_label.visible = true
	_escape_layer.visible = true
	_update_escape_timer_label()
	_stop_current_music()
	_escape_music.play()
	_show_escape_announce("ESCAPE!", Color(1.0, 0.45, 0.25))

func _update_escape(delta: float) -> void:
	if not escape_active:
		return
	if not Global.alive:
		_stop_escape()
		return
	_escape_time_left = maxf(_escape_time_left - delta, 0.0)
	_update_escape_timer_label()
	if _escape_time_left <= 0.0:
		_fail_escape()

func _fail_escape() -> void:
	if not escape_active:
		return
	_escape_time_left = 0.0
	_update_escape_timer_label()
	die()

func _stop_escape() -> void:
	escape_active = false
	_escape_time_left = 0.0
	_escape_timer_label.visible = true
	_escape_layer.visible = false
	if is_instance_valid(_escape_music):
		_escape_music.stop()

func _reset_escape_timer() -> void:
	_escape_time_left = escape_floor_time
	_update_escape_timer_label()

## Success: entering the outside again means the player escaped the tower.
func _finish_escape() -> void:
	if not escape_active:
		return
	escape_active = false
	_escape_time_left = 0.0
	_escape_music.stop()
	_escape_timer_label.visible = false
	_show_escape_announce("ESCAPED!", Color(0.45, 1.0, 0.55))
	var tween := create_tween()
	tween.tween_interval(2.5)
	tween.tween_callback(_escape_layer.set.bind("visible", false))

func _update_escape_timer_label() -> void:
	var seconds := int(ceil(_escape_time_left))
	var minutes := seconds / 60
	_escape_timer_label.text = "ESCAPE  %d:%02d" % [minutes, seconds % 60]
	var low := _escape_time_left <= 5.0
	_escape_timer_label.add_theme_color_override(
		&"font_color", Color(1.0, 0.25, 0.18) if low else Color(1.0, 0.86, 0.35))

func _show_escape_announce(text: String, color: Color) -> void:
	_escape_announce_label.text = text
	_escape_announce_label.add_theme_color_override(&"font_color", color)
	_escape_announce_label.modulate.a = 1.0
	var tween := create_tween()
	tween.tween_interval(0.9)
	tween.tween_property(_escape_announce_label, "modulate:a", 0.0, 0.6)

func _stop_current_music() -> void:
	if current_room == null:
		return
	var music: AudioStreamPlayer = current_room.get_node_or_null("Music")
	if music:
		music.stop()

func _floor_index(room_id: StringName) -> int:
	match room_id:
		&"outside":
			return 0
		&"floor_1":
			return 1
		&"floor_2":
			return 2
		&"floor_3":
			return 3
		&"floor_4":
			return 4
		&"floor_5":
			return 5
	return -1

func _build_escape_ui() -> void:
	_escape_layer = CanvasLayer.new()
	_escape_layer.name = "EscapeLayer"
	_escape_layer.layer = 5
	add_child(_escape_layer)

	_escape_timer_label = Label.new()
	_escape_timer_label.name = "Timer"
	_escape_layer.add_child(_escape_timer_label)
	_escape_timer_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_escape_timer_label.offset_top = 22
	_escape_timer_label.offset_bottom = 132
	_escape_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_escape_timer_label.add_theme_font_size_override(&"font_size", 76)
	_escape_timer_label.add_theme_color_override(&"font_color", Color(1.0, 0.86, 0.35))
	_escape_timer_label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	_escape_timer_label.add_theme_constant_override(&"outline_size", 14)

	_escape_announce_label = Label.new()
	_escape_announce_label.name = "Announce"
	_escape_layer.add_child(_escape_announce_label)
	_escape_announce_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_escape_announce_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_escape_announce_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_escape_announce_label.add_theme_font_size_override(&"font_size", 150)
	_escape_announce_label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	_escape_announce_label.add_theme_constant_override(&"outline_size", 20)
	_escape_announce_label.modulate.a = 0.0
	_escape_announce_label.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_escape_layer.visible = false

	_escape_music = AudioStreamPlayer.new()
	_escape_music.name = "EscapeMusic"
	_escape_music.stream = ESCAPE_MUSIC
	_escape_music.volume_db = -4.0
	add_child(_escape_music)

func _exit_tree() -> void:
	if is_instance_valid(_escape_music):
		_escape_music.stop()
