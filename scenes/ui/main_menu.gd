extends Node2D

const world = preload("res://scenes/tower/world.tscn")
@onready var title: AudioStreamPlayer = $Audio/Title

func _on_play_button_pressed() -> void:
	Global.alive = true
	Global.game_over = false
	get_tree().change_scene_to_packed(world)


func _on_exit_button_pressed() -> void:
	get_tree().quit()

func _process(delta: float) -> void:
	if not title.playing:
		title.play()
