extends CanvasLayer

func update_health():
	$HealthLabel.text = str(Global.health)
