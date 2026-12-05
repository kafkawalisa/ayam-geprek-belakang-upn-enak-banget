extends Node

const MINIGAME_SCENE := preload("res://scenes/combat_scene/minigame.tscn")

var game_on = false
var game_over = false

var minigame_active := false
var _minigame: Node = null
var _minigame_target: Node = null


## Opens the attack-dash minigame for a creature and freezes the world until it
## finishes. The creature is responsible for telling us which mode to use.
func start_minigame(target: Node) -> void:
	if minigame_active or not is_instance_valid(target):
		return
	if target.has_method("can_start_minigame") and not target.can_start_minigame():
		return

	minigame_active = true
	_minigame_target = target

	if target.has_method("begin_minigame"):
		target.begin_minigame()

	var ink_type := 1
	if target.has_method("get_minigame_type"):
		ink_type = target.get_minigame_type()

	var title := String(target.name)
	if target.has_method("get_minigame_title"):
		title = target.get_minigame_title()

	get_tree().paused = true

	_minigame = MINIGAME_SCENE.instantiate()
	get_tree().root.add_child(_minigame)
	_minigame.finished.connect(_on_minigame_finished)
	_minigame.open(ink_type, title)


func _on_minigame_finished(success: bool) -> void:
	var target := _minigame_target
	_minigame_target = null

	if is_instance_valid(_minigame):
		_minigame.queue_free()
	_minigame = null

	minigame_active = false
	get_tree().paused = false

	if is_instance_valid(target) and target.has_method("finish_minigame"):
		target.finish_minigame(success)
