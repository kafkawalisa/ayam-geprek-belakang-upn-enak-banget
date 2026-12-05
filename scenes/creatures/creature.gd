extends CharacterBody2D
class_name  creature
@onready var ray_cast_player: RayCast2D = $RayCastPlayer
@onready var ray_cast_floor: RayCast2D = $RayCastFloor
@onready var sprite: Sprite2D = $Sprite2D




const SPEED = 100
const JUMP_VELOCITY = -400.0
const gravity = 900
const MINIGAME_FAIL_COOLDOWN := 1.5

## SCRIBBLE = ink over the creature. ERASE = remove the creature.
enum InkType { SCRIBBLE, ERASE }

@export var ink_type: InkType = InkType.ERASE
@export var display_name := "Realism Creature"

var is_roaming: bool = true #idle movement
var dir: Vector2 = Vector2.RIGHT
var direction: int = 1
var is_chase: bool = false #follow player
var dead: bool = false
var health = 100
var damage_to_deal = 1
var player: Player = null
var minigame_active: bool = false
var _minigame_cooldown: float = 0.0


func _ready() -> void:
	add_to_group("creature")


## Called by the player when an attack dash connects.
func can_start_minigame() -> bool:
	return not dead and not minigame_active and _minigame_cooldown <= 0.0


func begin_minigame() -> void:
	minigame_active = true
	velocity = Vector2.ZERO


func finish_minigame(success: bool) -> void:
	minigame_active = false
	if success:
		defeat()
	else:
		# Give the player a moment to get away before the creature can be hit again.
		_minigame_cooldown = MINIGAME_FAIL_COOLDOWN
		velocity = Vector2.ZERO
		modulate = Color(1.0, 0.45, 0.45, 1.0)
		create_tween().tween_property(self, "modulate", Color.WHITE, 0.35)


func get_minigame_type() -> int:
	return int(ink_type)


func get_minigame_title() -> String:
	return display_name


func defeat() -> void:
	if dead:
		return
	dead = true
	remove_from_group("creature")
	set_physics_process(false)
	collision_layer = 0
	collision_mask = 0

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "scale", Vector2.ZERO, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_property(self, "modulate:a", 0.0, 0.25)
	tween.chain().tween_callback(queue_free)


func _physics_process(delta: float) -> void:
	if dead:
		return

	if _minigame_cooldown > 0.0:
		_minigame_cooldown = maxf(_minigame_cooldown - delta, 0.0)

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

func _on_direction_timer_timeout() -> void:
	$DirectionTimer.wait_time = 3
	if !is_chase:
		dir = -dir
		velocity.x = 0
