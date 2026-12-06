extends Node2D

const WORLD_PATH := "res://scenes/tower/world.tscn"
@onready var title: AudioStreamPlayer = $Audio/Title
@onready var fade_rect: ColorRect = $FadeLayer/Fade

func _ready () -> void:
	fade_rect.modulate.a = 1.0
	_fade_to(0.0)

func _on_play_button_pressed() -> void:
	Global.alive = true
	Global.game_over = false
	Global.health = 1
	await _fade_to(1.0)
	get_tree().change_scene_to_file(WORLD_PATH)


func _on_exit_button_pressed() -> void:
	get_tree().quit()

func _process(delta: float) -> void:
	if not title.playing:
		title.play()

func _fade_to(alpha: float) -> void:
	var tween := create_tween()
	tween.tween_property(fade_rect, "modulate:a", alpha, 1.0)
	await tween.finished
