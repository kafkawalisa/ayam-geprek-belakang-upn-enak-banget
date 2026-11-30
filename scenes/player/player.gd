extends CharacterBody2D
@onready var animated_sprite_2d: AnimatedSprite2D = $AnimatedSprite2D


const SPEED = 450.0
const JUMP_VELOCITY = -800.0
const JUMP_HOLD_GRAVITY_SCALE := 0.2   # lower = higher/floatier held jump
const JUMP_RELEASE_CUT := 0.5          # lower = shorter tap jump


var _was_on_floor: bool = false

func _physics_process(delta: float) -> void:
	
	# Add the gravity.
	if not is_on_floor():
		var gravity := get_gravity()
		if Input.is_action_pressed("jump") and velocity.y < 0.0:
			gravity *= JUMP_HOLD_GRAVITY_SCALE
		velocity += gravity * delta
	
	# Get the input direction and handle the movement/deceleration.
	var direction := Input.get_axis("move_left", "move_right")
	
	if direction:
		velocity.x = move_toward(velocity.x, direction * SPEED, SPEED/10)
		if is_on_floor():
			animated_sprite_2d.animation = "run"
			animated_sprite_2d.offset.y = 16
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED/10)
		if is_on_floor():
			animated_sprite_2d.animation = "idle"
			animated_sprite_2d.offset.y = 1
	
	# Handle jump.
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = JUMP_VELOCITY
		animated_sprite_2d.animation = "jump"
		animated_sprite_2d.offset = Vector2(direction*17,12)
	elif Input.is_action_just_released("jump") and velocity.y < 0.0:
		velocity.y *= JUMP_RELEASE_CUT
	
	if direction == 1:
		animated_sprite_2d.flip_h = true
	elif direction == -1:
		animated_sprite_2d.flip_h = false
	
	move_and_slide()
	
	if _was_on_floor and not is_on_floor() and velocity.y >= 0.0:
		animated_sprite_2d.animation = "fall"

	_was_on_floor = is_on_floor()
