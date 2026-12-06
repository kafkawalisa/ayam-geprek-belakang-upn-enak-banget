class_name RoomExit
extends Area2D

@export_enum("Right", "Left", "Up", "Down") var direction: int = 0

# Room id matching a key in world.gd's ROOMS dictionary.
@export var target_room: StringName
@export var target_entry: StringName = &"default"

## How the target room lines up on the axis perpendicular to this exit.
## Auto = snap to the chunk containing the player (old behavior).
## Start = align top/left edges. Center = align middles. End = align bottom/right edges.
@export_enum("Auto", "Start", "Center", "End") var target_align: int = 0

## Extra pixel shift for the target room, applied after alignment.
## For a Left/Right exit use Y: negative moves the next room up, positive down.
## For an Up/Down exit use X: negative moves it left, positive right.
@export var target_offset: Vector2 = Vector2.ZERO

# 0 = Right, 1 = Left, 2 = Up, 3 = Down.
const DIRECTION_VECTORS := {
	0: Vector2.RIGHT,
	1: Vector2.LEFT,
	2: Vector2.UP,
	3: Vector2.DOWN,
}

var _players_inside: Array[Player] = []

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _on_body_entered(body: Node2D) -> void:
	if body is Player and not _players_inside.has(body):
		_players_inside.append(body)

func _on_body_exited(body: Node2D) -> void:
	if body is Player:
		_players_inside.erase(body)

# Check every frame rather than only on body_entered: a player can enter the
# trigger while moving the wrong way (e.g. jumping up into the exit that leads
# back down). If they then fall back before leaving the trigger, body_entered
# never fires again, so the return transition would be lost.
func _physics_process(_delta: float) -> void:
	if _players_inside.is_empty():
		return

	var travel: Vector2 = DIRECTION_VECTORS[direction]
	for player in _players_inside:
		if player.velocity.dot(travel) > 0.0:
			var manager := get_tree().get_first_node_in_group("room_manager")
			if manager and not manager.is_transitioning:
				manager.change_room(target_room, target_entry, direction, target_align, target_offset)
			return
