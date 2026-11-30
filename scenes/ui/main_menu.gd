extends Node2D

const world = preload("res://scenes/tower/world.tscn")

func _on_play_button_pressed() -> void:
	get_tree().change_scene_to_packed(world)


func _on_exit_button_pressed() -> void:
	get_tree().quit()
