class_name Minigame
extends Control

signal progress_changed(value: float)
signal finished(success: bool)

enum Mode { SCRIBBLE, ERASE }

@export var brush_radius := 18        # in texture pixels
@export var cell_size := 12           # progress grid, in texture pixels
@export var win_threshold := 0.85

@onready var canvas: Control = $Canvas
@onready var under: TextureRect = $Canvas/Under
@onready var top: TextureRect = $Canvas/Top
@onready var pencil: Sprite2D = $Pencil

var mode := Mode.SCRIBBLE
var mask: Image
var mask_tex: ImageTexture
var brush: Image
var drawing := false
var last_pos := Vector2.INF
var valid_cells := {}   # Vector2i -> true (cells that overlap the sprite)
var hit_cells := {}     # Vector2i -> true
var done := false


func setup(full_tex: Texture2D, simple_tex: Texture2D, new_mode: Mode) -> void:
	mode = new_mode
	top.texture = full_tex
	under.texture = simple_tex
	under.visible = (mode == Mode.ERASE)

	var img := full_tex.get_image()
	mask = Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
	mask.fill(Color(1, 1, 1, 0))
	mask_tex = ImageTexture.create_from_image(mask)

	var mat := top.material as ShaderMaterial
	mat.set_shader_parameter("mask", mask_tex)
	mat.set_shader_parameter("erase_mode", mode == Mode.ERASE)

	_make_brush()
	_build_cells(img)

	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


func _make_brush() -> void:
	var d := brush_radius * 2
	brush = Image.create(d, d, false, Image.FORMAT_RGBA8)
	var center := Vector2(brush_radius, brush_radius)
	for y in d:
		for x in d:
			var dist := Vector2(x, y).distance_to(center)
			var a := clampf(1.0 - (dist - brush_radius * 0.6) / (brush_radius * 0.4), 0.0, 1.0)
			brush.set_pixel(x, y, Color(1, 1, 1, a))


func _build_cells(img: Image) -> void:
	valid_cells.clear()
	hit_cells.clear()
	var w := img.get_width()
	var h := img.get_height()
	for cy in range(0, h, cell_size):
		for cx in range(0, w, cell_size):
			var px := Vector2i(mini(cx + cell_size / 2, w - 1), mini(cy + cell_size / 2, h - 1))
			if img.get_pixelv(px).a > 0.5:
				valid_cells[Vector2i(cx, cy) / cell_size] = true


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		pencil.global_position = event.position
		if drawing and not done:
			_paint_to(_mouse_to_mask())
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		drawing = event.pressed
		last_pos = Vector2.INF
		if drawing and not done:
			_paint_to(_mouse_to_mask())


func _mouse_to_mask() -> Vector2:
	var local := top.get_local_mouse_position()
	return local / top.size * Vector2(mask.get_size())


func _paint_to(p: Vector2) -> void:
	if last_pos == Vector2.INF:
		_stamp(p)
	else:
		var step := maxf(brush_radius * 0.3, 1.0)
		var n := int(last_pos.distance_to(p) / step)
		if n == 0:
			return  # tiny move, wait until we've travelled further
		for i in range(1, n + 1):
			_stamp(last_pos.lerp(p, float(i) / n))
	last_pos = p
	mask_tex.update(mask)
	_check_progress()


func _stamp(p: Vector2) -> void:
	var d := brush_radius * 2
	mask.blend_rect(brush, Rect2i(0, 0, d, d), Vector2i(p) - Vector2i(brush_radius, brush_radius))

	var c0 := Vector2i((p - Vector2(brush_radius, brush_radius)) / cell_size)
	var c1 := Vector2i((p + Vector2(brush_radius, brush_radius)) / cell_size)
	for cy in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			var c := Vector2i(cx, cy)
			if valid_cells.has(c):
				var center := (Vector2(c) + Vector2(0.5, 0.5)) * cell_size
				if center.distance_to(p) <= brush_radius:
					hit_cells[c] = true


func _check_progress() -> void:
	var p := float(hit_cells.size()) / maxf(valid_cells.size(), 1.0)
	progress_changed.emit(p)
	if p >= win_threshold:
		_win()


func _win() -> void:
	done = true
	drawing = false
	var tw := create_tween()
	if mode == Mode.ERASE:
		tw.tween_property(top, "modulate:a", 0.0, 0.3)  # finish revealing
	else:
		tw.tween_interval(0.3)
	tw.tween_callback(_close.bind(true))


func _close(success: bool) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	finished.emit(success)
	queue_free()
