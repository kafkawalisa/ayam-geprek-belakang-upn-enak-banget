extends CanvasLayer

const HEART_HEIGHT := 104.0
const BEAT_AMPLITUDE := 0.12
## Beats per minute for each health level. Lower health beats faster.
const BEAT_BPM := { 1: 150.0, 2: 110.0, 3: 80.0 }

## One heart texture per health level, in order: hp 1, hp 2, hp 3.
@export var heart_textures: Array[Texture2D] = []

@onready var pencil: Sprite2D = $Abilities/pencil
@onready var wings: Sprite2D = $Abilities/wings
@onready var claws: Sprite2D = $Abilities/claws
@onready var heart: Sprite2D = $Heart

var _last_health := -1
var _base_scale := Vector2.ONE
var _beat_time := 0.0

func _ready() -> void:
	_update_heart()

func update_hud():
	_update_heart()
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

func _update_heart() -> void:
	var hp := clampi(Global.health, 0, heart_textures.size())
	if hp == _last_health:
		return
	_last_health = hp
	_beat_time = 0.0
	heart.visible = hp > 0
	if hp == 0:
		return
	var texture := heart_textures[hp - 1]
	if texture == null:
		heart.visible = false
		return
	heart.texture = texture
	# Keep every heart the same height even though the crops differ in size.
	_base_scale = Vector2.ONE * (HEART_HEIGHT / float(texture.get_height()))
	heart.scale = _base_scale

func _process(delta: float) -> void:
	if not heart.visible:
		return
	_beat_time += delta
	var hp := clampi(Global.health, 1, 3)
	var bpm: float = BEAT_BPM.get(hp, 90.0)
	var phase := fmod(_beat_time * bpm / 60.0, 1.0)
	# Lub-dub: two quick thumps per beat, the first larger than the second.
	var thump := exp(-pow((phase - 0.08) / 0.055, 2.0)) \
		+ 0.55 * exp(-pow((phase - 0.26) / 0.07, 2.0))
	heart.scale = _base_scale * (1.0 + BEAT_AMPLITUDE * thump)
