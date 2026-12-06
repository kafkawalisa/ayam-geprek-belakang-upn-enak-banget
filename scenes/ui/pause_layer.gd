extends CanvasLayer

## Freezes the game when Escape is pressed. A pause screen can be shown/hidden
## later by listening to `pause_changed`.
signal pause_changed(paused: bool)

const OVERLAY_FADE_TIME := 0.15
const MAIN_MENU_PATH := "res://scenes/ui/main_menu.tscn"

@onready var overlay: Sprite2D = $overlay
@onready var bg: ColorRect = $bg
@onready var continue_button: Area2D = $Continue
@onready var exit_button: Area2D = $Exit
@onready var hover_continue: AnimatedSprite2D = $hover_continue
@onready var hover_exit: AnimatedSprite2D = $hover_exit

func _ready() -> void:
	overlay.modulate.a = 0.0
	bg.modulate.a = 0.0
	pause_changed.connect(_on_pause_changed)

	# Arrows only appear while hovering a button.
	_set_arrow(hover_continue, false)
	_set_arrow(hover_exit, false)
	continue_button.mouse_entered.connect(_set_arrow.bind(hover_continue, true))
	continue_button.mouse_exited.connect(_set_arrow.bind(hover_continue, false))
	exit_button.mouse_entered.connect(_set_arrow.bind(hover_exit, true))
	exit_button.mouse_exited.connect(_set_arrow.bind(hover_exit, false))
	continue_button.input_event.connect(_on_continue_input)
	exit_button.input_event.connect(_on_exit_input)

	# The hitboxes start disabled so gameplay clicks can't hit them.
	_set_menu_active(false)

func _set_arrow(arrow: AnimatedSprite2D, shown: bool) -> void:
	arrow.visible = shown
	if shown:
		arrow.play()
	else:
		arrow.stop()

func _set_menu_active(active: bool) -> void:
	continue_button.input_pickable = active
	exit_button.input_pickable = active
	if not active:
		_set_arrow(hover_continue, false)
		_set_arrow(hover_exit, false)

func _is_click(event: InputEvent) -> bool:
	return event is InputEventMouseButton and event.pressed \
		and event.button_index == MOUSE_BUTTON_LEFT

func _on_continue_input(_viewport: Node, event: InputEvent, _shape_idx: int) -> void:
	if not _is_click(event):
		return
	get_viewport().set_input_as_handled()
	set_paused(false)

func _on_exit_input(_viewport: Node, event: InputEvent, _shape_idx: int) -> void:
	if not _is_click(event):
		return
	get_viewport().set_input_as_handled()
	await _fade_to_main_menu()

func _fade_to_main_menu() -> void:
	var tween := create_tween()
	tween.tween_property(bg, "modulate:a", 1.0, OVERLAY_FADE_TIME)
	await tween.finished
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN_MENU_PATH)

func _unhandled_input(event: InputEvent) -> void:
	# ui_cancel is Escape by default. This node uses PROCESS_MODE_ALWAYS, so it
	# still receives input while the rest of the tree is frozen.
	# Leave Escape alone while a minigame owns the frozen game or during the
	# game-over sequence (pausing there would stall the hands-off transition).
	if Global.minigame_active or not Global.alive:
		return
	if event.is_action_pressed("ui_cancel"):
		set_paused(not get_tree().paused)
		get_viewport().set_input_as_handled()

func set_paused(paused: bool) -> void:
	get_tree().paused = paused
	pause_changed.emit(paused)

func _on_pause_changed(paused: bool) -> void:
	_set_menu_active(paused)
	var tween := create_tween()
	tween.tween_property(overlay, "modulate:a", 1.0 if paused else 0.0, OVERLAY_FADE_TIME)
	tween.tween_property(bg, "modulate:a", 1.0 if paused else 0.0, OVERLAY_FADE_TIME)

func _exit_tree() -> void:
	# Don't leave the next scene frozen if we switch scenes while paused.
	if get_tree():
		get_tree().paused = false
