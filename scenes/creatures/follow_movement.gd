extends Node

@onready var parent: CharacterBody2D = get_parent()

const SPEED = 200
var start_position
var target: Player
var overshoot_limit = 2

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	start_position = get_parent().position

func update_velocity() -> void:
	if !target: 
		var direction_to_start = start_position - parent.global_position
		if direction_to_start.length() < overshoot_limit:
			parent.global_position = start_position
			return
		parent.velocity = direction_to_start.normalized() * SPEED
		return
	
	var direction = target.global_position - parent.global_position
	var new_velocity = direction.normalized() * SPEED
	parent.velocity = new_velocity

func _physics_process(delta: float) -> void:
	update_velocity()
	parent.move_and_slide()

func disable() -> void:
	process_mode = ProcessMode.PROCESS_MODE_DISABLED

func _on_follow_area_body_entered(body: Node2D) -> void:
	if body is Player:
		target = body


func _on_follow_area_body_exited(body: Node2D) -> void:
	if body == target:
		target = null
