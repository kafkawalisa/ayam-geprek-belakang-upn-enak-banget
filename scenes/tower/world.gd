extends Node2D

@onready var world_container: Node2D = $WorldContainer
@onready var ui_layer: CanvasLayer = $UILayer

const floor_1 = preload("res://scenes/tower/floor_1.tscn")

func _ready() -> void:
	show_world()

func show_world() -> void:
	var stage = floor_1.instantiate()
	ui_layer.add_child(stage)
