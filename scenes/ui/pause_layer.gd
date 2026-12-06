extends CanvasLayer

## Freezes the game when Escape is pressed. A pause screen can be shown/hidden
## later by listening to `pause_changed`.
signal pause_changed(paused: bool)

const OVERLAY_FADE_TIME := 0.15

@onready var overlay: ColorRect = $Overlay

func _ready() -> void:
	overlay.modulate.a = 0.0
	pause_changed.connect(_on_pause_changed)

func _unhandled_input(event: InputEvent) -> void:
	# ui_cancel is Escape by default. This node uses PROCESS_MODE_ALWAYS, so it
	# still receives input while the rest of the tree is frozen.
	# Leave Escape alone while a minigame owns the frozen game.
	if Global.minigame_active:
		return
	if event.is_action_pressed("ui_cancel"):
		set_paused(not get_tree().paused)
		get_viewport().set_input_as_handled()

func set_paused(paused: bool) -> void:
	get_tree().paused = paused
	pause_changed.emit(paused)

func _on_pause_changed(paused: bool) -> void:
	var tween := create_tween()
	tween.tween_property(overlay, "modulate:a", 1.0 if paused else 0.0, OVERLAY_FADE_TIME)

func _exit_tree() -> void:
	# Don't leave the next scene frozen if we switch scenes while paused.
	if get_tree():
		get_tree().paused = false
