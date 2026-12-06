extends Node

var alive = true
var game_over = false
## True while a minigame popup is freezing the game.
var minigame_active := false
var pencil_unlocked := false
var wings_unlocked := false
var claws_unlocked := false
const MAX_HEALTH := 3
var health : int = MAX_HEALTH

## Clears all progress so the Play button always starts a brand-new run.
func reset_run() -> void:
	alive = true
	game_over = false
	minigame_active = false
	pencil_unlocked = false
	wings_unlocked = false
	claws_unlocked = false
	health = MAX_HEALTH
