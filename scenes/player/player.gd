extends CharacterBody2D
@onready var animated_sprite_2d: AnimatedSprite2D = $AnimatedSprite2D


const SPEED = 450.0
const DASH_SPEED = 1350.0 
const MIN_CHARGE_TIME = 2.0
const COOLDOWN_DASH = 1.0
const JUMP_VELOCITY = -800.0
const JUMP_HOLD_GRAVITY_SCALE := 0.2   # lower = higher/floatier held jump
const JUMP_RELEASE_CUT := 0.5          # lower = shorter tap jump

var dash_unlocked := true
var double_jump_unlocked := true

var double_jump_used := false
var dash_duration := 0.3
var cooldown_dash := 0.0
var charge_time := 0.0
var dash_timer := 0.0
var is_dash := false
var is_charge := false
var is_charge_dash := false
var facing_direction : int = -1
var dash_direction : int = 0
var direction


var _was_on_floor: bool = false

func _physics_process(delta: float) -> void:
	# Add the gravity.
	if not is_on_floor():
		var gravity := get_gravity()
		if Input.is_action_pressed("jump") and velocity.y < 0.0:
			gravity *= JUMP_HOLD_GRAVITY_SCALE
		velocity += gravity * delta
	else:
		double_jump_used = false
	
	#dash and charge dash
	
	direction = sign(Input.get_axis("move_left", "move_right"))
	if direction:
		facing_direction = direction
	
	
	if cooldown_dash > 0.0 :
		cooldown_dash -= delta
	
	if is_dash :
		dash_timer -= delta
		velocity.x = dash_direction * DASH_SPEED
		velocity.y = 0.0
		
		if dash_timer <= 0.0 :
			is_dash = false
			is_charge_dash = false
			cooldown_dash = COOLDOWN_DASH
		
	elif is_charge :
		velocity.x = move_toward(velocity.x, 0, SPEED/10)
		velocity.y = 0.0
		if Input.is_action_pressed("dash"):
			charge_time = min(charge_time + delta, MIN_CHARGE_TIME)
		else :
			is_charge = false
			is_dash = true
			dash_timer = dash_duration
			
			if direction != 0 :
				dash_direction = direction
			else :
				dash_direction = facing_direction
			is_charge_dash = charge_time >= MIN_CHARGE_TIME
			velocity.x = dash_direction * DASH_SPEED
		
	else:
		if Input.is_action_just_pressed("dash") and cooldown_dash <= 0.0 and not is_dash and not is_charge:
			is_charge = true
			charge_time = 0.0
			velocity.y = 0
		# Get the input direction and handle the movement/deceleration.
		#var direction di taro ke bagian dash
		
		if direction:
			velocity.x = move_toward(velocity.x, direction * SPEED, SPEED/10)
			if is_on_floor():
				animated_sprite_2d.scale = Vector2(0.07,0.07)
				animated_sprite_2d.animation = "run"
				animated_sprite_2d.offset.y = 16
		else:
			velocity.x = move_toward(velocity.x, 0, SPEED/10)
			if is_on_floor():
				animated_sprite_2d.scale = Vector2(0.07,0.07)
				animated_sprite_2d.animation = "idle"
				animated_sprite_2d.offset.y = 1
	
	
	
	
	# Handle jump.
	if Input.is_action_just_pressed("jump"):
		if is_on_floor():
			jump()
		elif (not double_jump_used) and double_jump_unlocked:
			double_jump_used = true
			jump()
		elif velocity.y < 0.0:
			velocity.y *= JUMP_RELEASE_CUT
	
	if direction == 1:
		animated_sprite_2d.flip_h = true
	elif direction == -1:
		animated_sprite_2d.flip_h = false
	
	
	
	
	
	move_and_slide()
	
	if _was_on_floor and not is_on_floor() and velocity.y >= 0.0:
		animated_sprite_2d.scale = Vector2(1,1)
		animated_sprite_2d.animation = "fall"
	
	
		
		
		
	_was_on_floor = is_on_floor()

func jump() -> void:
	velocity.y = JUMP_VELOCITY
	animated_sprite_2d.scale = Vector2(1,1)
	#animated_sprite_2d.animation = "jump"
	animated_sprite_2d.stop()
	animated_sprite_2d.play("jump")
	animated_sprite_2d.offset = Vector2(direction*17,12)
