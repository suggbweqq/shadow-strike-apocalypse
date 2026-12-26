class_name ExplosionVFX
extends Node2D
## Pooled multi-frame fiery explosion sprite with smooth scale & fade.

var _sprite: Sprite2D
var _elapsed: float = 0.0
var _duration: float = 0.42
var active: bool = false

func _ready() -> void:
	_sprite = Sprite2D.new()
	_sprite.texture = load("res://assets/vfx/explosion_sheet.png")
	_sprite.hframes = 8
	_sprite.vframes = 1
	_sprite.z_index = 12
	add_child(_sprite)
	visible = false

func trigger(pos: Vector2, scale_val: float = 1.0) -> void:
	position = pos
	scale = Vector2(scale_val, scale_val)
	_elapsed = 0.0
	_duration = 0.36 + scale_val * 0.06
	active = true
	visible = true
	_sprite.frame = 0

func _process(delta: float) -> void:
	if not active:
		return
	_elapsed += delta
	var p := _elapsed / _duration
	if p >= 1.0:
		active = false
		visible = false
		return
	_sprite.frame = clampi(int(p * 8.0), 0, 7)
