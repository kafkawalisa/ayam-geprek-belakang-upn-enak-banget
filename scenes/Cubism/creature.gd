extends CharacterBody2D
class_name  creature
@onready var ray_cast_player: RayCast2D = $RayCastPlayer
@onready var ray_cast_floor: RayCast2D = $RayCastFloor
@onready var sprite: Sprite2D = $Sprite2D
@onready var hitbox: Area2D = $Hitbox




const SPEED = 100
const DASH_SPEED = 1000
const JUMP_VELOCITY = -400.0
const gravity = 900
const DASH_DURATION = 0.3
const COOLDOWN_DASH = 4 + DASH_DURATION

var is_roaming: bool = true #idle movement
var direction: int = 1
var is_chase: bool = false #follow player
var dead: bool = false
var health = 1.0
var damage_to_deal = 1
var player: Player = null
var is_dash := false
var dash_timer := 0.0
var cooldown_dash := 4.0

## Sprite shown in the scribble/erase minigame.
## `full_texture` defaults to the creature's own sprite; `simple_texture` is the
## barebones sprite revealed in ERASE mode and defaults to `full_texture`.
@export var full_texture: Texture2D
@export var simple_texture: Texture2D
@export var minigame_mode: Minigame.Mode = Minigame.Mode.SCRIBBLE








func _physics_process(delta: float) -> void:
	
	if dead :
		velocity.x = 0
		if not is_on_floor():
			velocity.y  += gravity * delta
		move_and_slide()
		return
	
		# Add the gravity.
	if not is_on_floor():
		velocity.y += gravity * delta
	
	
	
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
		is_roaming = false
		
		var dir_to_player = player.global_position.x - global_position.x
		if abs(dir_to_player) > 5.0:
			var new_dir = sign(dir_to_player)
			if new_dir != direction:
				flip_direction(new_dir)
		velocity.x = direction * SPEED
		
		
		#dash to player
		if cooldown_dash > 0.0:
			cooldown_dash -= delta
			
		if is_dash:
			dash_timer -= delta
			velocity.x = direction * DASH_SPEED
			velocity.y = 0.0
			
			if dash_timer <= 0.0:
				is_dash = false
		
		if cooldown_dash <= 0.0:
			start_dash()
		
		
		ray_cast_player.target_position = to_local(player.global_position)
	else:
		is_roaming = true
		is_dash = false
		
		if is_on_floor():
			if not ray_cast_floor.is_colliding() or is_on_wall():
				flip_direction(-direction)
			velocity.x = direction * SPEED
		else:
			velocity.x = 0
	move_and_slide()
	_check_player_hit()
	
func flip_direction(new_dir:int) -> void:
	direction = new_dir
	sprite.flip_h = (direction < 0)
	ray_cast_floor.position.x = abs(ray_cast_floor.position.x) * direction
	ray_cast_floor.force_raycast_update()

func _check_player_hit() -> void:
	if dead:
		return

	for body in hitbox.get_overlapping_bodies():
		if body is Player:
			# Jangan lukai player jika player sedang menyerang pakai Charge Dash
			if body.is_dash and body.is_charge_dash:
				continue
			
			body.take_damage(damage_to_deal, global_position)
			break

func start_dash() -> void:
	is_dash = true
	dash_timer = DASH_DURATION
	cooldown_dash = COOLDOWN_DASH

func _on_direction_timer_timeout() -> void:
	$DirectionTimer.wait_time = 4
	if !is_chase:
		flip_direction(-direction)
		velocity.x = 0




func _on_hitbox_body_entered(body: Node2D) -> void:
	_check_player_hit()
