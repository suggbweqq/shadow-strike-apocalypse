class_name DestructibleProp
extends StaticBody2D
## Destructible crate, chain-reacting explosive barrel, or cracked secret wall.
## Fixed: clamped non-HDR hit tint eliminates Android GLES3 flash flicker.

var kind: String = "crate"
var theme: String = "jungle"
var hp: float = 35.0
var is_dead: bool = false
var drop_kind: String = ""
var hit_radius: float = 34.0
var hit_offset: Vector2 = Vector2(0, -32)
var world: Node = null
var _sprite: Sprite2D

func setup(p_kind: String, p_theme: String, pos: Vector2, p_drop: String, w: Node) -> void:
	kind = p_kind
	theme = p_theme
	position = pos
	drop_kind = p_drop
	world = w

func _ready() -> void:
	collision_layer = 128 # Destructibles
	collision_mask = 0
	add_to_group("destructibles")

	_sprite = Sprite2D.new()
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()

	if kind == "barrel":
		hp = 26.0; hit_radius = 28.0
		_sprite.texture = load("res://assets/tiles/barrel_explosive.png")
		_sprite.position = Vector2(0, -32)
		sh.size = Vector2(44, 62); col.position = Vector2(0, -31)
	elif kind == "secret_wall":
		hp = 85.0; hit_radius = 48.0; hit_offset = Vector2(0, -64)
		_sprite.texture = load("res://assets/tiles/secret_wall.png")
		_sprite.position = Vector2(0, -64)
		sh.size = Vector2(88, 126); col.position = Vector2(0, -63)
	else:
		hp = 32.0
		_sprite.texture = load("res://assets/tiles/crate_%s.png" % theme)
		_sprite.position = Vector2(0, -30)
		sh.size = Vector2(58, 58); col.position = Vector2(0, -29)

	col.shape = sh
	add_child(_sprite)
	add_child(col)

func get_hurtbox_rect() -> Rect2:
	if kind == "barrel":
		return Rect2(global_position.x - 22.0, global_position.y - 62.0, 44.0, 62.0)
	if kind == "secret_wall":
		return Rect2(global_position.x - 44.0, global_position.y - 126.0, 88.0, 126.0)
	return Rect2(global_position.x - 29.0, global_position.y - 58.0, 58.0, 58.0)

func take_damage(amount: float) -> void:
	if is_dead:
		return
	hp -= amount
	_sprite.modulate = Color(1.0, 0.58, 0.42)
	var tw := create_tween()
	tw.tween_property(_sprite, "modulate", Color.WHITE, 0.09)
	if hp <= 0.0:
		_destroy()

func _destroy() -> void:
	is_dead = true
	if kind == "barrel":
		AudioManager.play_sfx("sfx_explosion_big", 0.06, 0.85)
		if world and world.has_method("spawn_explosion"):
			world.spawn_explosion(position + Vector2(0, -34), 1.65)
		if world and world.has_method("add_shake"):
			world.add_shake(8.0)
		for grp in ["enemies", "boss", "destructibles"]:
			for e in get_tree().get_nodes_in_group(grp):
				if e == self or not is_instance_valid(e) or e.get("is_dead") == true:
					continue
				if global_position.distance_to(e.global_position) <= 175.0:
					e.take_damage(120.0)
	elif kind == "secret_wall":
		AudioManager.play_sfx("sfx_secret", 0.04, 0.9)
		if world and world.has_method("spawn_explosion"):
			world.spawn_explosion(position + Vector2(0, -64), 1.35)
		if world and world.has_method("show_toast"):
			world.show_toast("SECRET ROOM UNCOVERED!")
		if world and world.has_method("spawn_pickup"):
			world.spawn_pickup("relic", position + Vector2(0, -52))
	else:
		AudioManager.play_sfx("sfx_explosion", 0.1, 0.55)
		if world and world.has_method("spawn_explosion"):
			world.spawn_explosion(position + Vector2(0, -28), 0.78)
		if drop_kind != "" and world and world.has_method("spawn_pickup"):
			world.spawn_pickup(drop_kind, position + Vector2(0, -36))
	GameState.add_score(120)
	queue_free()
