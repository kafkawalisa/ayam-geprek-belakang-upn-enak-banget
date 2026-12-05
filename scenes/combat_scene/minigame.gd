extends CanvasLayer

## Drawing minigame shown when an attack dash hits a creature.
## SCRIBBLE: cover the creature outline with ink.
## ERASE: remove the pre-drawn creature.
## The caller (Global) connects to `finished` and decides what happens next.

signal finished(success: bool)

const SCRIBBLE := 0
const ERASE := 1
const COMPLETE_AT := 0.85

var _ink_type := ERASE
var _creature_title := "Creature"
var _done := false

var _canvas: InkCanvas
var _title: Label
var _hint: Label
var _progress_bar: ProgressBar


func _ready() -> void:
	_build_ui()


func open(ink_type: int, creature_title: String = "Creature") -> void:
	_ink_type = ink_type
	_creature_title = creature_title
	_done = false

	if _title:
		_title.text = "SCRIBBLE" if _ink_type == SCRIBBLE else "ERASE"
		_title.add_theme_color_override(
			"font_color",
			Color(0.42, 0.88, 1.0) if _ink_type == SCRIBBLE else Color(1.0, 0.45, 0.58)
		)

	if _hint:
		if _ink_type == SCRIBBLE:
			_hint.text = "Hold the left mouse button and drag to scribble over %s.\nCover at least %d%% of the creature." % [
				_creature_title, int(COMPLETE_AT * 100.0)
			]
		else:
			_hint.text = "Hold the left mouse button and drag to erase %s.\nClear at least %d%% of the drawing." % [
				_creature_title, int(COMPLETE_AT * 100.0)
			]

	if _progress_bar:
		_progress_bar.value = 0.0
	if _canvas:
		_canvas.configure(_ink_type)


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.04, 0.8)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var panel := PanelContainer.new()
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.07, 0.08, 0.12, 0.98)
	panel_style.border_color = Color(0.35, 0.78, 1.0, 0.9)
	panel_style.set_border_width_all(3)
	panel_style.set_corner_radius_all(18)
	panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 26)
	margin.add_theme_constant_override("margin_right", 26)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 22)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	margin.add_child(vbox)

	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 38)
	vbox.add_child(_title)

	_hint = Label.new()
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.add_theme_font_size_override("font_size", 18)
	_hint.add_theme_color_override("font_color", Color(0.78, 0.82, 0.9))
	vbox.add_child(_hint)

	_canvas = InkCanvas.new()
	_canvas.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vbox.add_child(_canvas)
	_canvas.progress_changed.connect(_on_canvas_progress)

	_progress_bar = ProgressBar.new()
	_progress_bar.custom_minimum_size = Vector2(0, 24)
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = 100.0
	_progress_bar.show_percentage = false
	vbox.add_child(_progress_bar)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(buttons)

	var cancel := Button.new()
	cancel.text = "Cancel  (Esc)"
	cancel.custom_minimum_size = Vector2(180, 42)
	cancel.pressed.connect(_cancel)
	buttons.add_child(cancel)


func _on_canvas_progress(value: float) -> void:
	if _progress_bar:
		_progress_bar.value = value * 100.0

	if value >= COMPLETE_AT and not _done:
		_done = true
		if _canvas:
			_canvas.enabled = false
		if _hint:
			_hint.text = "Scribbled out!" if _ink_type == SCRIBBLE else "Erased!"
		await get_tree().create_timer(0.35).timeout
		finished.emit(true)


func _cancel() -> void:
	if _done:
		return
	_done = true
	finished.emit(false)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_cancel()


class InkCanvas extends Control:
	signal progress_changed(value: float)

	const CANVAS_W := 720
	const CANVAS_H := 420
	const BRUSH_RADIUS := 16.0
	const MODE_SCRIBBLE := 0
	const MODE_ERASE := 1

	const INK_COLOR := Color(0.33, 0.84, 1.0, 1.0)
	const ERASE_COLOR := Color(0.92, 0.35, 0.5, 1.0)

	var mode := MODE_SCRIBBLE
	var enabled := true
	var brush_radius := BRUSH_RADIUS

	var _ink: Image
	var _ink_texture: ImageTexture
	var _guide: Image
	var _guide_texture: ImageTexture
	var _mask := PackedByteArray()
	var _counted := PackedByteArray()
	var _total := 0
	var _covered := 0
	var _dirty := false
	var _drawing := false
	var _has_last := false
	var _last_pos := Vector2.ZERO
	var _cursor := Vector2.ZERO
	var _cursor_visible := false


	func _ready() -> void:
		custom_minimum_size = Vector2(CANVAS_W, CANVAS_H)
		mouse_filter = Control.MOUSE_FILTER_STOP
		clip_contents = true
		_build_creature_mask()
		_build_guide()
		_reset_canvas()


	func configure(new_mode: int) -> void:
		mode = new_mode
		enabled = true
		_reset_canvas()


	func get_progress() -> float:
		if _total <= 0:
			return 0.0
		return float(_covered) / float(_total)


	func _reset_canvas() -> void:
		_counted.resize(CANVAS_W * CANVAS_H)
		_counted.fill(0)
		_covered = 0

		_ink = Image.create_empty(CANVAS_W, CANVAS_H, false, Image.FORMAT_RGBA8)
		if mode == MODE_ERASE:
			for y in range(CANVAS_H):
				for x in range(CANVAS_W):
					if _mask[y * CANVAS_W + x] == 1:
						_ink.set_pixel(x, y, ERASE_COLOR)

		_ink_texture = ImageTexture.create_from_image(_ink)
		_dirty = false
		_drawing = false
		_has_last = false
		_cursor_visible = false
		queue_redraw()
		progress_changed.emit(0.0)


	func _process(_delta: float) -> void:
		if _dirty and _ink_texture:
			_ink_texture.update(_ink)
			_dirty = false
			queue_redraw()


	func _build_creature_mask() -> void:
		_mask.resize(CANVAS_W * CANVAS_H)
		_mask.fill(0)

		# A simple art-independent creature silhouette: body, head, ears and feet.
		_mask_ellipse(CANVAS_W * 0.50, CANVAS_H * 0.60, CANVAS_W * 0.22, CANVAS_H * 0.29)
		_mask_ellipse(CANVAS_W * 0.50, CANVAS_H * 0.32, CANVAS_W * 0.15, CANVAS_H * 0.18)
		_mask_ellipse(CANVAS_W * 0.41, CANVAS_H * 0.15, CANVAS_W * 0.055, CANVAS_H * 0.09)
		_mask_ellipse(CANVAS_W * 0.59, CANVAS_H * 0.15, CANVAS_W * 0.055, CANVAS_H * 0.09)
		_mask_ellipse(CANVAS_W * 0.41, CANVAS_H * 0.86, CANVAS_W * 0.095, CANVAS_H * 0.055)
		_mask_ellipse(CANVAS_W * 0.59, CANVAS_H * 0.86, CANVAS_W * 0.095, CANVAS_H * 0.055)

		_total = 0
		for i in range(_mask.size()):
			if _mask[i] == 1:
				_total += 1


	func _mask_ellipse(cx: float, cy: float, rx: float, ry: float) -> void:
		var x0 := maxi(int(floor(cx - rx)), 0)
		var x1 := mini(int(ceil(cx + rx)), CANVAS_W - 1)
		var y0 := maxi(int(floor(cy - ry)), 0)
		var y1 := mini(int(ceil(cy + ry)), CANVAS_H - 1)
		var inv_rx := 1.0 / (rx * rx)
		var inv_ry := 1.0 / (ry * ry)

		for y in range(y0, y1 + 1):
			var dy := float(y) + 0.5 - cy
			var dy2 := dy * dy * inv_ry
			var row := y * CANVAS_W
			for x in range(x0, x1 + 1):
				var dx := float(x) + 0.5 - cx
				if dx * dx * inv_rx + dy2 <= 1.0:
					_mask[row + x] = 1


	func _build_guide() -> void:
		_guide = Image.create_empty(CANVAS_W, CANVAS_H, false, Image.FORMAT_RGBA8)

		for y in range(CANVAS_H):
			for x in range(CANVAS_W):
				var idx := y * CANVAS_W + x
				if _mask[idx] == 0:
					continue

				var edge := x == 0 or y == 0 or x == CANVAS_W - 1 or y == CANVAS_H - 1
				if not edge:
					edge = (
						_mask[idx - 1] == 0
						or _mask[idx + 1] == 0
						or _mask[idx - CANVAS_W] == 0
						or _mask[idx + CANVAS_W] == 0
					)

				if edge:
					_guide.set_pixel(x, y, Color(0.78, 0.93, 1.0, 0.9))
				else:
					_guide.set_pixel(x, y, Color(0.35, 0.62, 0.95, 0.13))

		_guide_texture = ImageTexture.create_from_image(_guide)


	func _gui_input(event: InputEvent) -> void:
		if not enabled:
			return

		if event is InputEventMouseButton:
			var mouse_button := event as InputEventMouseButton
			if mouse_button.button_index != MOUSE_BUTTON_LEFT:
				return

			_cursor = mouse_button.position
			_cursor_visible = true
			if mouse_button.pressed:
				_drawing = true
				_has_last = true
				_last_pos = mouse_button.position
				_stamp(mouse_button.position)
				_dirty = true
			else:
				_drawing = false
				_has_last = false

			queue_redraw()
			accept_event()

		elif event is InputEventMouseMotion:
			var mouse_motion := event as InputEventMouseMotion
			_cursor = mouse_motion.position
			_cursor_visible = true

			if _drawing:
				if _has_last:
					_stamp_line(_last_pos, mouse_motion.position)
				else:
					_stamp(mouse_motion.position)
					_has_last = true
				_last_pos = mouse_motion.position
				_dirty = true

			queue_redraw()
			accept_event()


	func _stamp_line(from: Vector2, to: Vector2) -> void:
		var distance := from.distance_to(to)
		var step := maxf(brush_radius * 0.45, 2.0)
		var steps := maxi(1, int(ceil(distance / step)))

		for i in range(1, steps + 1):
			_stamp(from.lerp(to, float(i) / float(steps)))


	func _stamp(center: Vector2) -> void:
		var radius := brush_radius
		var radius_sq := radius * radius
		var x0 := maxi(int(floor(center.x - radius)), 0)
		var x1 := mini(int(ceil(center.x + radius)), CANVAS_W - 1)
		var y0 := maxi(int(floor(center.y - radius)), 0)
		var y1 := mini(int(ceil(center.y + radius)), CANVAS_H - 1)
		if x0 > x1 or y0 > y1:
			return

		var changed := false
		for y in range(y0, y1 + 1):
			var dy := float(y) + 0.5 - center.y
			if dy * dy > radius_sq:
				continue

			var row := y * CANVAS_W
			for x in range(x0, x1 + 1):
				var dx := float(x) + 0.5 - center.x
				if dx * dx + dy * dy > radius_sq:
					continue

				var idx := row + x
				if _mask[idx] == 0 or _counted[idx] == 1:
					continue

				_counted[idx] = 1
				if mode == MODE_ERASE:
					_ink.set_pixel(x, y, Color(0, 0, 0, 0))
				else:
					_ink.set_pixel(x, y, INK_COLOR)

				_covered += 1
				changed = true

		if changed:
			progress_changed.emit(get_progress())


	func _draw() -> void:
		var rect := Rect2(Vector2.ZERO, Vector2(CANVAS_W, CANVAS_H))
		draw_rect(rect, Color(0.03, 0.04, 0.07, 1.0))

		var grid := Color(1, 1, 1, 0.035)
		for gx in range(0, CANVAS_W, 40):
			draw_line(Vector2(gx, 0), Vector2(gx, CANVAS_H), grid, 1.0)
		for gy in range(0, CANVAS_H, 40):
			draw_line(Vector2(0, gy), Vector2(CANVAS_W, gy), grid, 1.0)

		if _guide_texture:
			draw_texture_rect(_guide_texture, rect, false)
		if _ink_texture:
			draw_texture_rect(_ink_texture, rect, false)

		var eye_y := CANVAS_H * 0.30
		for eye_x in [CANVAS_W * 0.44, CANVAS_W * 0.56]:
			draw_circle(Vector2(eye_x, eye_y), 10.0, Color(0.04, 0.06, 0.1, 0.95))
			draw_circle(Vector2(eye_x + 3.0, eye_y - 2.0), 3.0, Color(0.8, 0.95, 1.0, 0.9))

		draw_rect(rect, Color(0.5, 0.85, 1.0, 0.4), false, 2.0)

		if _cursor_visible:
			draw_arc(_cursor, brush_radius, 0.0, TAU, 40, Color(1, 1, 1, 0.65), 2.0)


	func _notification(what: int) -> void:
		if what == NOTIFICATION_MOUSE_EXIT:
			_cursor_visible = false
			queue_redraw()
