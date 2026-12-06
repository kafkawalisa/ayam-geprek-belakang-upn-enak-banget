extends CharacterBody2D
class_name Player 
@onready var animated_sprite_2d: AnimatedSprite2D = $AnimatedSprite2D
@onready var jump_sfx: AudioStreamPlayer2D = $Jump
@onready var dash_sfx: AudioStreamPlayer2D = $Dash
@onready var hurt_sfx: AudioStreamPlayer2D = $Hurt


const SPEED = 450.0
const DASH_SPEED = 1350.0 
const MIN_CHARGE_TIME = 1.0
const DASH_DURATION = 0.3
#const COOLDOWN_CHARGE = 1.0
const COOLDOWN_DASH = 1.0 + DASH_DURATION
const JUMP_DURATION = 0.4
const DOUBLE_JUMP_DURATION = 0.2
const JUMP_VELOCITY = -800.0
const JUMP_HOLD_GRAVITY_SCALE := 0.2   # lower = higher/floatier held jump
const JUMP_RELEASE_CUT := 0.5          # lower = shorter tap jump
const GROUND_JUMP_COYOTE := 0.1        # grace window to jump after walking off a ledge
const WALL_SLIDE_SPEED := 160.0        # 0.0 = full cling, no falling
const WALL_SLIDE_ACCEL := 4000.0       # how fast you reach slide speed
const WALL_JUMP_PUSH := 650.0
const WALL_JUMP_LOCK := 0.15           # seconds of ignored air control
const WALL_JUMP_COYOTE := 0.15         # grace window to wall jump after leaving a wall
const INVINCIBLE_DURATION := 1.0
const HURT_KNOCKBACK_X := 380.0
const HURT_KNOCKBACK_Y := -320.0
const HURT_LOCK_TIME := 0.15

#var pencil_unlocked := true
#var wings_unlocked := true
#var claws_unlocked := true

var jump_stopped := false
var wings_used := false
var dash_used := false
var cooldown_dash := 0.0
var charge_time := 0.0
var dash_timer := 0.0
var jump_timer := 0.0
var is_dash := false
var is_charge := false
var is_charge_dash := false
var is_wall_sliding := false
var is_wall_charge := false
var wall_coyote_timer := 0.0
var ground_coyote_timer := 0.0
var wall_normal := Vector2.ZERO
var wall_jump_lock := 0.0
var facing_direction : int = -1
var dash_direction : int = 0
var direction
var invincible_timer := 0.0
var hurt_lock_timer := 0.0

# Creatures already hit by the current attack dash, and the ones the dash is
# currently passing through so a hit does not interrupt it.
var _attack_hit_targets: Dictionary = {}
var _attack_passed_through: Array[Node] = []


var _was_on_floor: bool = false
var _was_on_wall: bool = false
var _was_wall_sliding: bool = false


# The body still moves only in _physics_process (60 TPS). The sprite is drawn
# ahead by the unused part of the current tick so it doesn't lag the camera.
func _process(_delta: float) -> void:
	animated_sprite_2d.global_position = get_visual_position()

func get_visual_position() -> Vector2:
	var ahead := Engine.get_physics_interpolation_fraction() / float(Engine.physics_ticks_per_second)
	var predicted := velocity
	# Don't predict through a floor or wall; that's where extrapolation snaps
	# back hardest on the next physics tick.
	if is_on_floor() and predicted.y > 0.0:
		predicted.y = 0.0
	if is_on_wall():
		predicted = predicted.slide(get_wall_normal())
	return global_position + predicted * ahead

func _physics_process(delta: float) -> void:
	if not Global.alive:
		return
	if invincible_timer > 0.0:
		invincible_timer -= delta
		# Efek kedip setiap ~0.08 detik
		animated_sprite_2d.visible = int(invincible_timer * 12.0) % 2 == 0
		if invincible_timer <= 0.0:
			animated_sprite_2d.visible = true
	
	
	
	direction = sign(Input.get_axis("move_left", "move_right"))
	if direction and not is_wall_charge:
		facing_direction = direction
	
	if is_on_floor():
		ground_coyote_timer = GROUND_JUMP_COYOTE
	elif ground_coyote_timer > 0.0:
		ground_coyote_timer = max(ground_coyote_timer - delta, 0.0)
	
	# Remember the last wall touch so jumping right after letting go still counts as a wall jump.
	if not is_on_floor() and is_on_wall() and not is_dash and not is_charge:
		wall_normal = get_wall_normal()
		wall_coyote_timer = WALL_JUMP_COYOTE
	elif wall_coyote_timer > 0.0:
		wall_coyote_timer = max(wall_coyote_timer - delta, 0.0)
	
	# Add the gravity.
	if not is_on_floor():
		is_wall_sliding = not is_dash and is_pressing_into_wall() and velocity.y >= 0.0 and Global.claws_unlocked
		if is_wall_sliding:
			facing_direction = int(wall_normal.x)
			wings_used = false
			velocity.y = move_toward(velocity.y, WALL_SLIDE_SPEED, WALL_SLIDE_ACCEL * delta)
			animated_sprite_2d.scale = Vector2(-0.1,0.1)
			animated_sprite_2d.offset.x = -wall_normal.x*100
			animated_sprite_2d.animation = "wall_cling"
		else:
			if _was_wall_sliding:
				animated_sprite_2d.scale = Vector2(0.07,0.07)
				animated_sprite_2d.offset = Vector2(0,0)
				if Global.claws_unlocked:
					animated_sprite_2d.animation = "fall_pencil_claws"
				else:
					if Global.pencil_unlocked:
						animated_sprite_2d.animation = "fall_pencil"
					else:
						animated_sprite_2d.animation = "fall"
			var gravity := get_gravity()
			if Input.is_action_pressed("jump") and velocity.y < 0.0 and not jump_stopped:
				gravity *= JUMP_HOLD_GRAVITY_SCALE
			velocity += gravity * delta
	else:
		is_wall_sliding = false
		wall_jump_lock = 0.0
		wall_coyote_timer = 0.0
		jump_stopped = false
		wings_used = false
		animated_sprite_2d.offset.x = 0.0
	
	#dash and charge dash
	
	
	
	#print(Input.is_action_pressed("dash"), dash_used, is_dash, is_charge)
	#print(cooldown_dash)
	if cooldown_dash > 0.0 :
		cooldown_dash -= delta
		if cooldown_dash <= 0.0:
			dash_used = false
	if jump_timer > 0.0 :
		jump_timer -= delta
		if jump_timer <= 0.0:
			jump_stopped = true
	#print(jump_timer)
	
	if is_dash :
		dash_timer -= delta
		velocity.x = dash_direction * DASH_SPEED
		velocity.y = 0.0
		
		if dash_timer <= 0.0 :
			stop_dash()
			
			animated_sprite_2d.offset = Vector2(0,0)
			animated_sprite_2d.scale = Vector2(0.07,0.07)
			if Global.claws_unlocked:
				animated_sprite_2d.animation = "fall_pencil_claws"
			else:
				if Global.pencil_unlocked:
					animated_sprite_2d.animation = "fall_pencil"
				else:
					animated_sprite_2d.animation = "fall"
		
	elif is_charge :
		velocity.x = move_toward(velocity.x, 0, SPEED/10)
		velocity.y = move_toward(velocity.y, 0, SPEED/2)
		if Input.is_action_pressed("dash"):
			charge_time = min(charge_time + delta, MIN_CHARGE_TIME)
		else:
			start_dash()

		# Show the player when the dash has become an attack dash.
		var charge_ratio := clampf(charge_time / MIN_CHARGE_TIME, 0.0, 1.0)
		if charge_ratio >= 1.0:
			var pulse := 0.82 + 0.18 * sin(Time.get_ticks_msec() * 0.012)
			animated_sprite_2d.modulate = Color(1.0, 0.65 * pulse, 0.2, 1.0)
		else:
			animated_sprite_2d.modulate = Color.WHITE.lerp(Color(1.0, 0.86, 0.45), charge_ratio * 0.65)
		
	else:
		if Global.pencil_unlocked and Input.is_action_just_pressed("dash") and not dash_used and not is_dash and not is_charge:
			is_charge = true
			charge_time = 0.0
			is_wall_charge = not is_on_floor() and (is_wall_sliding or _was_wall_sliding)
			#velocity.y = 0
			
			animated_sprite_2d.scale = Vector2(1, 1)
			if not is_on_floor() and is_wall_charge:
				is_wall_sliding = false
				_was_wall_sliding = false
				var away_dir : int = sign(wall_normal.x)
				if away_dir == 0:
					away_dir = -facing_direction
				facing_direction = away_dir
				animated_sprite_2d.offset = Vector2(0, 0)
				animated_sprite_2d.flip_h = facing_direction == 1
			animated_sprite_2d.scale = Vector2(0.1,0.1)
			animated_sprite_2d.animation = "charge"
			animated_sprite_2d.offset.y = 200
		# Get the input direction and handle the movement/deceleration.
		#var direction di taro ke bagian dash
		if wall_jump_lock > 0.0 or hurt_lock_timer > 0.0:
			wall_jump_lock = max(wall_jump_lock - delta, 0.0)
			hurt_lock_timer = max(hurt_lock_timer - delta, 0.0)
			velocity.x = move_toward(velocity.x, 0.0, SPEED * 0.25 * delta)
		elif not is_charge:
			if direction:
				if sign(direction) == sign(velocity.x) and abs(velocity.x) > SPEED and not is_on_floor():
					velocity.x = move_toward(velocity.x, direction * SPEED, SPEED/50)
				elif sign(direction) == -sign(velocity.x):
					velocity.x = move_toward(velocity.x, direction * SPEED, SPEED/5)
				else:
					velocity.x = move_toward(velocity.x, direction * SPEED, SPEED/10)
				if is_on_floor():
					animated_sprite_2d.scale = Vector2(0.07,0.07)
					if Global.claws_unlocked:
						animated_sprite_2d.animation = "run_pencil_claws"
					else:
						if Global.pencil_unlocked:
							animated_sprite_2d.animation = "run_pencil"
						else:
							animated_sprite_2d.animation = "run"
					animated_sprite_2d.offset.y = 16
			else:
				velocity.x = move_toward(velocity.x, 0, SPEED/10)
				if is_on_floor():
					animated_sprite_2d.scale = Vector2(0.07,0.07)
					if Global.claws_unlocked:
						animated_sprite_2d.animation = "idle_pencil_claws"
					else:
						if Global.pencil_unlocked:
							animated_sprite_2d.animation = "idle_pencil"
						else:
							animated_sprite_2d.animation = "idle"
					animated_sprite_2d.offset.y = -60
	
	
	
	# Handle jump.
	if Input.is_action_just_pressed("jump") and not is_charge:
		if is_on_floor():
			start_jump()
		elif is_wall_sliding and Global.claws_unlocked:
			wall_jump()
		elif ground_coyote_timer > 0.0:
			start_jump()
		elif Global.claws_unlocked and wall_coyote_timer > 0.0:
			wall_jump()
		elif (not wings_used) and Global.wings_unlocked:
			wings_used = true
			start_jump(true)
		elif velocity.y < 0.0:
			velocity.y *= JUMP_RELEASE_CUT

	if not is_dash and wall_jump_lock <= 0:
		if facing_direction == 1:
			animated_sprite_2d.flip_h = true
		elif facing_direction == -1:
			animated_sprite_2d.flip_h = false
	
	
	
	
	#print(position)
	move_and_slide()

	_check_attack_dash_hit()
	
	if _was_on_floor and not is_on_floor() and velocity.y >= 0.0:
		if not is_charge and not is_dash:
			animated_sprite_2d.offset = Vector2(0,0)
			animated_sprite_2d.scale = Vector2(0.07,0.07)
			if Global.claws_unlocked:
				animated_sprite_2d.animation = "fall_pencil_claws"
			else:
				if Global.pencil_unlocked:
					animated_sprite_2d.animation = "fall_pencil"
				else:
					animated_sprite_2d.animation = "fall"
	
	
		
		
	if not is_charge: _was_wall_sliding = is_wall_sliding
	_was_on_floor = is_on_floor()
	_was_on_wall = is_on_wall()

func start_jump(double: bool = false) -> void:
	stop_dash()
	jump_stopped = false
	wall_coyote_timer = 0.0
	ground_coyote_timer = 0.0
	velocity.y = JUMP_VELOCITY
	if double:
		jump_timer = DOUBLE_JUMP_DURATION
	else:
		jump_timer = JUMP_DURATION
	
	animated_sprite_2d.scale = Vector2(0.07,0.07)
	#animated_sprite_2d.animation = "jump"
	animated_sprite_2d.stop()
	if double:
		animated_sprite_2d.play("double_jump")
	else:
		if Global.claws_unlocked:
			animated_sprite_2d.play("jump_pencil_claws")
		else:
			if Global.pencil_unlocked:
				animated_sprite_2d.play("jump_pencil")
			else:
				animated_sprite_2d.play("jump")
	animated_sprite_2d.offset = Vector2(direction*17,12)
	
	jump_sfx.play()
	
func start_dash() -> void:
	dash_used = true
	is_charge = false
	is_dash = true
	dash_timer = DASH_DURATION
	cooldown_dash = COOLDOWN_DASH
	_attack_hit_targets.clear()
	_clear_attack_exceptions()
	
	if is_wall_charge or (not is_on_floor() and is_pressing_into_wall()):
		# Clinging to a wall: dash away from it.
		dash_direction = sign(wall_normal.x)
		if dash_direction == 0:
			dash_direction = -facing_direction
	elif direction != 0 :
		dash_direction = direction
	else :
		dash_direction = facing_direction
	is_wall_charge = false
	wall_coyote_timer = 0.0
	ground_coyote_timer = 0.0
	facing_direction = dash_direction
	is_charge_dash = charge_time >= MIN_CHARGE_TIME
	velocity.x = dash_direction * DASH_SPEED

	animated_sprite_2d.modulate = Color(1.0, 0.65, 0.2, 1.0) if is_charge_dash else Color.WHITE

	animated_sprite_2d.scale = Vector2(0.125, 0.125)
	animated_sprite_2d.flip_h = dash_direction == 1
	if Global.pencil_unlocked:
		animated_sprite_2d.animation = "dash_pencil"
	else:
		animated_sprite_2d.animation = "dash"
	animated_sprite_2d.offset.y = 230.0
	
	dash_sfx.play()

func stop_dash() -> void:
	is_dash = false
	is_charge_dash = false
	animated_sprite_2d.modulate = Color.WHITE
	_clear_attack_exceptions()

## Clears movement/combat state after a respawn. Unlocks are left untouched.
func reset_for_respawn() -> void:
	stop_dash()
	velocity = Vector2.ZERO
	is_charge = false
	is_wall_charge = false
	is_wall_sliding = false
	dash_used = false
	wings_used = false
	jump_stopped = false
	cooldown_dash = 0.0
	charge_time = 0.0
	dash_timer = 0.0
	jump_timer = 0.0
	wall_coyote_timer = 0.0
	ground_coyote_timer = 0.0
	wall_jump_lock = 0.0
	_was_on_floor = false
	_was_on_wall = false
	_was_wall_sliding = false
	_attack_hit_targets.clear()
	animated_sprite_2d.offset = Vector2.ZERO
	animated_sprite_2d.scale = Vector2(0.07, 0.07)
	if Global.claws_unlocked:
		animated_sprite_2d.animation = "idle_pencil_claws"
	else:
		if Global.pencil_unlocked:
			animated_sprite_2d.animation = "idle_pencil"
		else:
			animated_sprite_2d.animation = "idle"
	animated_sprite_2d.flip_h = facing_direction == 1
	
	invincible_timer = 0.0
	hurt_lock_timer = 0.0
	animated_sprite_2d.visible = true

func wall_jump() -> void:
	stop_dash()
	jump_stopped = false
	wings_used = false

	var push_dir : int = sign(wall_normal.x)
	if push_dir == 0:
		push_dir = -facing_direction

	velocity.x = push_dir * WALL_JUMP_PUSH
	velocity.y = JUMP_VELOCITY
	jump_timer = JUMP_DURATION
	wall_jump_lock = WALL_JUMP_LOCK
	facing_direction = push_dir
	is_wall_sliding = false
	wall_coyote_timer = 0.0
	ground_coyote_timer = 0.0

	animated_sprite_2d.flip_h = push_dir == 1
	animated_sprite_2d.scale = Vector2(0.07, 0.07)
	animated_sprite_2d.stop()
	if Global.claws_unlocked:
		animated_sprite_2d.play("jump_pencil_claws")
	else:
		if Global.pencil_unlocked:
			animated_sprite_2d.play("jump_pencil")
		else:
			animated_sprite_2d.play("jump")
	animated_sprite_2d.offset = Vector2(push_dir * 17, 12)
	
	jump_sfx.play()

func is_pressing_into_wall() -> bool:
	if not is_on_wall() or is_charge:
		return false
	wall_normal = get_wall_normal()
	return direction != 0 and sign(direction) == -sign(wall_normal.x)

## A fully charged dash is an attack. Hitting a creature registers the hit but
## does not interrupt the dash: the player passes through it and keeps moving.
## The hit effect can be added here later.
func _check_attack_dash_hit() -> void:
	if not is_dash or not is_charge_dash:
		return

	for i in range(get_slide_collision_count()):
		var body = get_slide_collision(i).get_collider()
		# Detect by class as well as group: creature.gd is maintained separately
		# and may not add itself to the "creature" group.
		if not (body is creature or (body is Node and body.is_in_group(&"creature"))):
			continue
		if _attack_hit_targets.has(body):
			continue

		_attack_hit_targets[body] = true

		# Let the rest of this dash move through the creature we just hit.
		if body is PhysicsBody2D:
			add_collision_exception_with(body)
			_attack_passed_through.append(body)

		_open_minigame(body)
		return


## Freezes the game and shows the minigame popup. Winning defeats the creature.
@export var minigame_scene: PackedScene = preload("res://scenes/minigame/minigame.tscn")

func _open_minigame(creature_node: Node) -> void:
	if Global.minigame_active:
		return

	var full_tex := _creature_full_texture(creature_node)
	if full_tex == null:
		return
	var simple_tex := _creature_simple_texture(creature_node, full_tex)
	var mode: Minigame.Mode = _creature_minigame_mode(creature_node)

	# Instantiate per attack (the minigame frees itself on close); keep it on a
	# top CanvasLayer so full-rect anchoring maps to the viewport, not this Node2D.
	var mg: Minigame = minigame_scene.instantiate()
	var layer := CanvasLayer.new()
	layer.name = &"MinigameLayer"
	layer.layer = 100
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	layer.add_child(mg)

	Global.minigame_active = true
	mg.setup(full_tex, simple_tex, mode)
	mg.finished.connect(_on_minigame_finished.bind(creature_node, layer), CONNECT_ONE_SHOT)

func _creature_full_texture(creature_node: Node) -> Texture2D:
	var tex: Texture2D = creature_node.get(&"full_texture")
	if tex != null:
		return tex
	# Fall back to the creature's own sprite texture.
	var sprite_node = creature_node.get(&"sprite")
	if sprite_node is Sprite2D and sprite_node.texture != null:
		return sprite_node.texture
	if creature_node.has_node("Sprite2D"):
		var sprite: Sprite2D = creature_node.get_node("Sprite2D")
		return sprite.texture
	return null

func _creature_simple_texture(creature_node: Node, full_tex: Texture2D) -> Texture2D:
	var tex: Texture2D = creature_node.get(&"simple_texture")
	if tex != null:
		return tex
	return full_tex

func _creature_minigame_mode(creature_node: Node) -> Minigame.Mode:
	var value = creature_node.get(&"minigame_mode")
	if value == null:
		return Minigame.Mode.SCRIBBLE
	return value

func _on_minigame_finished(success: bool, creature_node: Node, layer: CanvasLayer) -> void:
	Global.minigame_active = false
	if is_instance_valid(layer):
		layer.queue_free()
	if not success or not is_instance_valid(creature_node):
		return
	# Leave creature.gd untouched: flip its own `dead` flag if it has one, then
	# remove it from the scene. Any death effect can live in creature.gd later.
	if &"dead" in creature_node:
		creature_node.set(&"dead", true)
	creature_node.queue_free()

func take_damage(amount: int, source_position: Vector2) -> void:
	if invincible_timer > 0.0 or not Global.alive:
		return
	invincible_timer = INVINCIBLE_DURATION
	hurt_lock_timer = HURT_LOCK_TIME
	is_charge = false
	stop_dash()
	# Mental menjauh dari posisi enemy
	var push_dir := signf(global_position.x - source_position.x)
	if push_dir == 0.0:
		push_dir = -float(facing_direction)
	velocity.x = push_dir * HURT_KNOCKBACK_X
	velocity.y = HURT_KNOCKBACK_Y
	hurt_sfx.play()

	# Kurangi HP lewat room_manager (otomatis memicu die() jika HP <= 0)
	var room_manager := get_tree().get_first_node_in_group("room_manager")
	if room_manager:
		for i in range(amount):
			room_manager.hurt()

func _clear_attack_exceptions() -> void:
	for body in _attack_passed_through:
		if is_instance_valid(body):
			remove_collision_exception_with(body)
	_attack_passed_through.clear()
