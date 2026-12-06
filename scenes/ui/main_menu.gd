extends Node2D

const WORLD_PATH := "res://scenes/tower/world.tscn"

@onready var title: AudioStreamPlayer = $Audio/Title
@onready var fade_rect: ColorRect = $FadeLayer/Fade
@onready var play_button: Button = $Buttons/PlayButton
@onready var exit_button: Button = $Buttons/ExitButton
@onready var boundary: Sprite2D = $Boundary
@onready var title_sprite: Sprite2D = $Sprite2D

## Icon tints for each button state. Change these on the MainMenu node.
@export var normal_tint := Color.WHITE
@export var hover_tint := Color(1.0, 0.86, 0.55)
@export var pressed_tint := Color(0.72, 0.55, 0.32)

@export_group("Button Scale")
## How much the icon grows on hover (1 = none).
@export var hover_scale := 1.12
## How much it shrinks while held.
@export var press_scale := 0.9
@export var scale_time := 0.12

@export_group("Background Motion")
## Zoom applied so the drift/rotation never reveals the screen edges.
@export var bg_overscan := 1.08
@export var bg_drift := Vector2(16, 10)
@export var bg_rotation_degrees := 0.5
@export var bg_speed := 0.35

@export_group("Title Motion")
@export var title_drift := Vector2(8, 5)
@export var title_rotation_degrees := 1.0
@export var title_speed := 0.8

var _boundary_home := Vector2.ZERO
var _title_home := Vector2.ZERO
var _motion_time := 0.0
var _scale_tweens: Dictionary = {}

func _ready () -> void:
	fade_rect.modulate.a = 1.0
	_fade_to(0.0)

	_boundary_home = boundary.position
	_title_home = title_sprite.position
	boundary.scale = Vector2.ONE * bg_overscan

	# Let the Controls resolve their size so pivot_offset is correct.
	await get_tree().process_frame
	_setup_button(play_button)
	_setup_button(exit_button)

func _setup_button(button: Button) -> void:
	# Hide the default hover/focus rectangle and tint the sprite instead.
	var empty := StyleBoxEmpty.new()
	for state in [&"normal", &"hover", &"pressed", &"disabled", &"focus"]:
		button.add_theme_stylebox_override(state, empty)
	button.add_theme_color_override(&"icon_normal_color", normal_tint)
	button.add_theme_color_override(&"icon_hover_color", hover_tint)
	button.add_theme_color_override(&"icon_pressed_color", pressed_tint)
	button.add_theme_color_override(&"icon_hover_pressed_color", pressed_tint)
	button.add_theme_color_override(&"icon_focus_color", hover_tint)
	button.add_theme_color_override(&"icon_disabled_color", Color(0.5, 0.5, 0.5, 0.5))

	# Grow/shrink around the center of each button.
	button.pivot_offset = button.size * 0.5
	button.set_meta(&"base_scale", button.scale)
	button.set_meta(&"hovered", false)
	button.set_meta(&"held", false)
	button.mouse_entered.connect(_on_button_hover_changed.bind(button, true))
	button.mouse_exited.connect(_on_button_hover_changed.bind(button, false))
	button.button_down.connect(_on_button_down.bind(button))
	button.button_up.connect(_on_button_up.bind(button))

func _process(delta: float) -> void:
	if not title.playing:
		title.play()
	_animate_menu(delta)

func _animate_menu(delta: float) -> void:
	_motion_time += delta
	var t := _motion_time

	# Background: slow drift plus a gentle tilt.
	boundary.position = _boundary_home + Vector2(
		sin(t * bg_speed * 0.9) * bg_drift.x,
		cos(t * bg_speed * 1.3) * bg_drift.y)
	boundary.rotation = deg_to_rad(bg_rotation_degrees) * sin(t * bg_speed * 0.7)

	# Title: a lighter, slightly faster float so it doesn't match the background.
	title_sprite.position = _title_home + Vector2(
		sin(t * title_speed * 1.1 + 1.7) * title_drift.x,
		cos(t * title_speed * 0.8 + 0.4) * title_drift.y)
	title_sprite.rotation = deg_to_rad(title_rotation_degrees) * sin(t * title_speed * 0.6 + 0.9)

func _on_button_hover_changed(button: Button, entered: bool) -> void:
	button.set_meta(&"hovered", entered)
	if button.get_meta(&"held"):
		return
	var target: Vector2 = button.get_meta(&"base_scale")
	if entered:
		target *= hover_scale
	_tween_button_scale(button, target)

func _on_button_down(button: Button) -> void:
	button.set_meta(&"held", true)
	var base: Vector2 = button.get_meta(&"base_scale")
	_tween_button_scale(button, base * press_scale)

func _on_button_up(button: Button) -> void:
	button.set_meta(&"held", false)
	var target: Vector2 = button.get_meta(&"base_scale")
	if button.get_meta(&"hovered"):
		target *= hover_scale
	_tween_button_scale(button, target)

func _tween_button_scale(button: Button, target: Vector2) -> void:
	var old: Tween = _scale_tweens.get(button)
	if old and old.is_valid():
		old.kill()
	var tween := button.create_tween()
	tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(button, "scale", target, scale_time)
	_scale_tweens[button] = tween

func _on_play_button_pressed() -> void:
	Global.alive = true
	Global.game_over = false
	Global.health = 1
	await _fade_to(1.0)
	get_tree().change_scene_to_file(WORLD_PATH)

func _on_exit_button_pressed() -> void:
	get_tree().quit()

func _fade_to(alpha: float) -> void:
	var tween := create_tween()
	tween.tween_property(fade_rect, "modulate:a", alpha, 1.0)
	await tween.finished
