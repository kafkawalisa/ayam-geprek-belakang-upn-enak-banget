class_name EscapePortal
extends Area2D

## Starts the tower escape sequence when the player attack-dashes into it.
## The portal itself only draws a soft placeholder glow; swap in real art later.

signal triggered

@export var glow_speed := 3.0

var _used := false
var _time := 0.0
var _visual: Node2D

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	_build_glow()

func _build_glow() -> void:
	_visual = Node2D.new()
	_visual.name = "Visual"
	add_child(_visual)
	_add_ellipse(Vector2(160, 290), Color(0.20, 0.75, 1.0, 0.16))
	_add_ellipse(Vector2(112, 230), Color(0.35, 0.88, 1.0, 0.26))
	_add_ellipse(Vector2(58, 140), Color(0.82, 0.97, 1.0, 0.55))

func _add_ellipse(radii: Vector2, color: Color) -> void:
	var polygon := Polygon2D.new()
	polygon.color = color
	polygon.z_index = -1
	var points := PackedVector2Array()
	for i in 32:
		var angle := TAU * float(i) / 32.0
		points.append(Vector2(cos(angle) * radii.x, sin(angle) * radii.y))
	polygon.polygon = points
	_visual.add_child(polygon)

func _process(delta: float) -> void:
	if _visual == null:
		return
	_time += delta
	var pulse := 1.0 + 0.05 * sin(_time * glow_speed)
	_visual.scale = Vector2(pulse, pulse)
	_visual.modulate.a = 0.8 + 0.2 * sin(_time * glow_speed * 0.8)

func _physics_process(_delta: float) -> void:
	if _used:
		return
	for body in get_overlapping_bodies():
		_on_body_entered(body)

func _on_body_entered(body: Node2D) -> void:
	if _used or not (body is Player):
		return
	# Only a fully charged attack dash opens the portal.
	if not (body.is_dash and body.is_charge_dash):
		return

	_used = true
	set_deferred(&"monitoring", false)
	triggered.emit()

	var manager := get_tree().get_first_node_in_group(&"room_manager")
	if manager and manager.has_method(&"start_escape"):
		manager.call(&"start_escape")
