extends CanvasLayer

## Freezes the game and shows a short, single-button reaction prompt.
## Emits `finished(true)` when the button is pressed in time, `false` on timeout.
signal finished(success: bool)

@export var time_limit := 3.0
@export var prompt_text := "ATTACK!"

var is_active := false

var _time_left := 0.0
var _root: Control
var _bar: ProgressBar

# Music keeps playing while the tree is frozen for the minigame.
var _music_players: Array[AudioStreamPlayer] = []
var _music_modes: Dictionary = {}

func _ready() -> void:
	add_to_group(&"minigame")
	_build_ui()
	_root.visible = false

func start() -> void:
	if is_active:
		return
	is_active = true
	Global.minigame_active = true
	_time_left = time_limit
	_bar.max_value = time_limit
	_bar.value = time_limit
	_root.visible = true
	_keep_music_playing()
	get_tree().paused = true

func _process(delta: float) -> void:
	if not is_active:
		return
	_time_left = maxf(_time_left - delta, 0.0)
	_bar.value = _time_left
	if _time_left <= 0.0:
		_finish(false)

func _input(event: InputEvent) -> void:
	if not is_active:
		return
	var pressed := false
	if event is InputEventMouseButton:
		pressed = event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	elif event.is_action_pressed("ui_accept") \
			or event.is_action_pressed("jump") \
			or event.is_action_pressed("dash"):
		pressed = true
	if pressed:
		get_viewport().set_input_as_handled()
		_finish(true)

func _finish(success: bool) -> void:
	if not is_active:
		return
	is_active = false
	_time_left = 0.0
	_root.visible = false
	Global.minigame_active = false
	get_tree().paused = false
	_restore_music()
	finished.emit(success)

func _exit_tree() -> void:
	if is_active and get_tree():
		get_tree().paused = false
	Global.minigame_active = false
	_restore_music()

## The room music normally pauses with the tree, so exempt it while frozen.
## Any "Music" player is kept going, plus the world's escape track.
func _keep_music_playing() -> void:
	_music_players.clear()
	_music_modes.clear()
	_collect_music(get_parent())
	for music in _music_players:
		_music_modes[music] = music.process_mode
		music.process_mode = Node.PROCESS_MODE_ALWAYS

func _restore_music() -> void:
	for music in _music_players:
		if is_instance_valid(music):
			music.process_mode = _music_modes[music]
	_music_players.clear()
	_music_modes.clear()

func _collect_music(node: Node) -> void:
	if node is AudioStreamPlayer and (node.name == &"Music" or node.name == &"EscapeMusic"):
		_music_players.append(node)
	for child in node.get_children():
		_collect_music(child)

func _build_ui() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	_root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 24)
	center.add_child(box)

	var prompt := Label.new()
	prompt.text = prompt_text
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_font_size_override("font_size", 110)
	box.add_child(prompt)

	var hint := Label.new()
	hint.text = "Click or press SPACE!"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 44)
	box.add_child(hint)

	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(640, 42)
	_bar.max_value = time_limit
	_bar.value = time_limit
	_bar.show_percentage = false
	box.add_child(_bar)
