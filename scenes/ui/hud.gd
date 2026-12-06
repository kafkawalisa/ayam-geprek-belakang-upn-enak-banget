extends CanvasLayer
@onready var pencil: Sprite2D = $Abilities/pencil
@onready var wings: Sprite2D = $Abilities/wings
@onready var claws: Sprite2D = $Abilities/claws

func update_hud():
	$HealthLabel.text = str(Global.health)
	if Global.pencil_unlocked:
		pencil.visible = true
	else:
		pencil.visible = false
	if Global.wings_unlocked:
		wings.visible = true
	else:
		wings.visible = false
	if Global.claws_unlocked:
		claws.visible = true
	else:
		claws.visible = false
