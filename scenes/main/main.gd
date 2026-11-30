extends Node

const main_menu = preload("res://scenes/ui/main_menu.tscn")

func _ready() -> void:
	get_tree().change_scene_to_packed(main_menu)
