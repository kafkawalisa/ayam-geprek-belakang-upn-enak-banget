extends Node

@onready var world_container: Node2D = $WorldContainer
@onready var ui_layer: CanvasLayer = $UILayer

const main_menu_scene = preload("res://scenes/ui/main_menu.tscn")
#const hud_scene = preload("res://scenes/ui/hud.tscn")
#const player_scene = preload("res://scenes/player/player.tscn")
#const minigame_scene = preload("res://scenes/combat_scene/minigame.tscn")

#var floors: Array[PackedScene] = [
	#preload("res://scenes/tower/floor_1.tscn"),
	#preload("res://scenes/tower/floor_2.tscn")
#]

#var current_floor: Node2D
#var player: CharacterBody2D
#var hud: Control

func _ready() -> void:
	#SignalBus.combat_triggered.connect(_on_combat_triggered)
	#SignalBus.combat_ended.connect(_on_combat_ended)
	show_main_menu()

func show_main_menu() -> void:
	var menu = main_menu_scene.instantiate()
	ui_layer.add_child(menu)
