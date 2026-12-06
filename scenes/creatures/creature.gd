extends CharacterBody2D
class_name  creature
@onready var ray_cast_player: RayCast2D = $RayCastPlayer
@onready var ray_cast_floor: RayCast2D = $RayCastFloor
@onready var sprite: Sprite2D = $Sprite2D




const SPEED = 100
const DASH_SPEED = 1000
const JUMP_VELOCITY = -400.0
const gravity = 900
const DASH_DURATION = 0.3
const COOLDOWN_DASH = 4 + DASH_DURATION

var is_roaming: bool = true #idle movement
var dir: Vector2 = Vector2.RIGHT
var direction: int = 1
var is_chase: bool = false #follow player
var dead: bool = false
var health = 100
var damage_to_deal = 1
var player: Player = null
var is_dash := false
var dash_timer := 0.0
var cooldown_dash := 0.0
var dash_used := false







func _ready() -> void:
	add_to_group("creature")


func _physics_process(delta: float) -> void:
	
		# Add the gravity.
	if not is_on_floor():
		velocity.y += gravity * delta
		velocity.x = 0
	else:
		move()
	move_and_slide()
	
	
	
	if ray_cast_player.is_colliding():
		var collider = ray_cast_player.get_collider()
		
		if collider is Player:
			player = collider
			is_chase = true
		else:
			is_chase = false
	else:
		is_chase = false
	
	if  is_chase and player != null:
		var dir_to_player = player.global_position.x - global_position.x
		if abs(dir_to_player) > 5.0:
			var new_dir = sign(dir_to_player)
			if new_dir != direction:
				flip_direction(new_dir)
		if ray_cast_floor.is_colliding() and not is_on_wall():
			velocity.x = direction * SPEED
		
		#dash to player
		if cooldown_dash > 0.0:
			cooldown_dash -= delta
			if cooldown_dash <= 0.0:
				dash_used = false
			
		if is_dash:
			dash_timer -= delta
			velocity.x = direction * DASH_SPEED
			velocity.y = 0.0
			
			if dash_timer <= 0.0:
				is_dash = false
		
		if cooldown_dash <= 0.0 and not dash_used:
			start_dash()
		
		
		ray_cast_player.target_position = to_local(player.global_position)
	
	
func flip_direction(new_dir:int) -> void:
	direction = new_dir
	sprite.flip_h = (direction < 0)
	ray_cast_floor.position.x = abs(ray_cast_floor.position.x) * direction

func move():
	if !dead:
		if !is_chase:
			velocity.x = dir.x * SPEED
			
			
		is_roaming = true
	elif dead:
		velocity.x = 0

func start_dash() -> void:
	dash_used = true
	is_dash = true
	dash_timer = DASH_DURATION
	cooldown_dash = COOLDOWN_DASH

func _on_direction_timer_timeout() -> void:
	$DirectionTimer.wait_time = 3
	if !is_chase:
		dir = -dir
		velocity.x = 0
