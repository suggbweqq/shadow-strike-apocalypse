class_name EnemyUnit
extends CharacterBody2D
## Intelligent enemy AI supporting 6 distinct archetypes + mini-boss elites:
## soldier, heavy, flyer, alien, mech, turret

signal defeated(pos: Vector2, score_val: int)

const ARCH_ROW := {
	"soldier": 0, "heavy": 1, "flyer": 2, "alien": 3, "mech": 4, "turret": 5
}

var kind: String = "soldier"
var is_miniboss: bool = false
var hp: float = 60.0
var max_hp: float = 60.0
var is_dead: bool = false
var hit_radius: float = 34.0
var hit_offset: Vector2 = Vector2(0, -44)
var world: Node = null

var _sprite: Sprite2D
var _hp_bar: ColorRect
var _hp_bg: ColorRect
var _fire_timer: float = 1.1
var _anim_t: float = 0.0
var _patrol_origin_x: float = 0.0
var _patrol_dir: float = -1.0
var _base_y: float = 0.0
var _leap_cd: float = 2.0
var _score_val: int = 200
var _flash_t: float = 0.0
var _activated: bool = false

func setup(p_kind: String, pos: Vector2, p_miniboss: bool, w: Node, stage_scale: float = 1.0) -> void:
	kind = p_kind
	is_miniboss = p_miniboss
	position = pos
	_patrol_origin_x = pos.x
	_base_y = pos.y
	world = w

	var diff_hp := GameState.get_enemy_hp_mult() * stage_scale * (2.8 if p_miniboss else 1.0)
	match kind:
		"soldier": max_hp = 48.0 * diff_hp; _score_val = 200; hit_radius = 30.0
		"heavy":   max_hp = 125.0 * diff_hp; _score_val = 450; hit_radius = 40.0
		"flyer":   max_hp = 58.0 * diff_hp; _score_val = 300; hit_radius = 32.0; hit_offset = Vector2(0, 0)
		"alien":   max_hp = 78.0 * diff_hp; _score_val = 350; hit_radius = 34.0
		"mech":    max_hp = 165.0 * diff_hp; _score_val = 600; hit_radius = 44.0
		"turret":  max_hp = 92.0 * diff_hp; _score_val = 320; hit_radius = 36.0
		_:         max_hp = 55.0 * diff_hp
	if p_miniboss:
		_score_val *= 4
		hit_radius *= 1.35
	hp = max_hp
	_fire_timer = randf_range(0.6, 1.5)

func _ready() -> void:
	collision_layer = 4 # Enemies
	collision_mask = 1 if kind != "flyer" else 0
	add_to_group("enemies")

	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(46, 78) * (1.35 if is_miniboss else 1.0)
	col.shape = sh
	col.position = Vector2(0, -39) if kind != "flyer" else Vector2.ZERO
	add_child(col)

	_sprite = Sprite2D.new()
	_sprite.texture = load("res://assets/sprites/enemies_sheet.png")
	_sprite.hframes = 4
	_sprite.vframes = 6
	var sc := 1.42 if is_miniboss else 0.96
	_sprite.scale = Vector2(sc, sc)
	_sprite.position = Vector2(0, -52 * sc) if kind != "flyer" else Vector2.ZERO
	add_child(_sprite)

	_hp_bg = ColorRect.new()
	var bw := 78.0 if is_miniboss else 48.0
	_hp_bg.size = Vector2(bw, 7)
	_hp_bg.position = Vector2(-bw * 0.5, -108 * sc if kind != "flyer" else -52 * sc)
	_hp_bg.color = Color(0.08, 0.08, 0.1, 0.85)
	_hp_bg.visible = is_miniboss
	add_child(_hp_bg)

	_hp_bar = ColorRect.new()
	_hp_bar.size = Vector2(bw - 2, 5)
	_hp_bar.position = Vector2(1, 1)
	_hp_bar.color = Color(1.0, 0.25, 0.2) if is_miniboss else Color(1.0, 0.65, 0.15)
	_hp_bg.add_child(_hp_bar)

func _physics_process(delta: float) -> void:
	if is_dead:
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var dist := global_position.distance_to(player.global_position)
	if not _activated:
		if dist < 960.0:
			_activated = true
		else:
			return

	_anim_t += delta
	if _flash_t > 0.0:
		_flash_t -= delta
		_sprite.modulate = Color(2.0, 1.3, 1.3)
	else:
		_sprite.modulate = Color(1.0, 0.88, 0.88) if is_miniboss else Color.WHITE

	var to_p := player.global_position - global_position
	var face_left := to_p.x < 0.0
	_sprite.flip_h = not face_left # sprites face left by default

	var row: int = ARCH_ROW.get(kind, 0)
	_sprite.frame = row * 4 + (int(_anim_t * 6.0) % 4)

	match kind:
		"soldier":
			if absf(to_p.x) > 360.0:
				velocity.x = signf(to_p.x) * 115.0
			elif absf(to_p.x) < 160.0:
				velocity.x = -signf(to_p.x) * 75.0
			else:
				velocity.x = sin(_anim_t * 1.8) * 65.0
			velocity.y = minf(velocity.y + 1400.0 * delta, 900.0)
			move_and_slide()
		"heavy":
			velocity.x = signf(to_p.x) * 62.0 if absf(to_p.x) > 180.0 else 0.0
			velocity.y = minf(velocity.y + 1400.0 * delta, 900.0)
			move_and_slide()
		"mech":
			velocity.x = signf(to_p.x) * 85.0 if absf(to_p.x) > 260.0 else 0.0
			velocity.y = minf(velocity.y + 1400.0 * delta, 900.0)
			move_and_slide()
		"alien":
			_leap_cd -= delta
			velocity.x = signf(to_p.x) * 185.0
			if is_on_floor() and _leap_cd <= 0.0 and absf(to_p.x) < 420.0:
				velocity.y = -520.0
				_leap_cd = randf_range(1.8, 3.0)
			velocity.y = minf(velocity.y + 1350.0 * delta, 900.0)
			move_and_slide()
		"flyer":
			var target_x := player.global_position.x + (260.0 if global_position.x > player.global_position.x else -260.0)
			position.x = lerpf(position.x, target_x, delta * 0.9)
			position.y = _base_y + sin(_anim_t * 2.8) * 44.0
		"turret":
			velocity = Vector2.ZERO

	# Combat firing AI
	if dist < 780.0:
		_fire_timer -= delta
		if _fire_timer <= 0.0:
			_shoot_at(player)

	# Contact damage
	if player.get("is_dead") != true and dist < hit_radius + 22.0:
		if player.has_method("take_damage"):
			var k := signf(player.global_position.x - global_position.x)
			player.take_damage(16.0 * GameState.get_enemy_dmg_mult(), Vector2(k * 240.0, -220.0))

func _shoot_at(player: Node2D) -> void:
	if world == null or not world.has_method("spawn_projectile"):
		return
	var origin := global_position + hit_offset
	var target := player.global_position + Vector2(0, -40)
	var dir := (target - origin).normalized()
	var dmg := 14.0 * GameState.get_enemy_dmg_mult()
	var col := Color(1.0, 0.25, 0.22)
	var spd := 430.0
	var count := 1
	match kind:
		"soldier": _fire_timer = randf_range(1.3, 2.1); spd = 420.0
		"heavy":   _fire_timer = randf_range(1.5, 2.2); count = 3; col = Color(1.0, 0.55, 0.12); dmg *= 1.25
		"flyer":   _fire_timer = randf_range(1.2, 1.9); count = 2; col = Color(0.2, 0.9, 1.0); spd = 480.0
		"alien":   _fire_timer = randf_range(1.4, 2.2); col = Color(0.55, 1.0, 0.2); spd = 390.0
		"mech":    _fire_timer = randf_range(1.6, 2.4); count = 3; col = Color(1.0, 0.35, 0.15); dmg *= 1.35; spd = 470.0
		"turret":  _fire_timer = randf_range(1.1, 1.6); count = 2 if is_miniboss else 1; col = Color(1.0, 0.18, 0.18); spd = 510.0

	if is_miniboss:
		_fire_timer *= 0.72
		count = maxi(count, 3)

	var base_ang := dir.angle()
	for i in count:
		var spread := lerpf(-0.22, 0.22, float(i) / maxf(1.0, float(count - 1))) if count > 1 else 0.0
		var a := base_ang + spread
		world.spawn_projectile({
			"pos": origin + Vector2(cos(a), sin(a)) * 28.0,
			"vel": Vector2(cos(a), sin(a)) * spd,
			"damage": dmg,
			"friendly": false,
			"kind": "enemy",
			"color": col,
			"radius": 10.0 if is_miniboss else 8.0,
			"life": 2.4,
		})
	AudioManager.play_sfx("sfx_enemy_shoot", 0.08, 0.45)

func take_damage(amount: float) -> void:
	if is_dead:
		return
	hp -= amount
	_flash_t = 0.08
	_hp_bg.visible = true
	var bw := 76.0 if is_miniboss else 46.0
	_hp_bar.size.x = maxf(0.0, bw * (hp / max_hp))
	if hp <= 0.0:
		_die()

func _die() -> void:
	is_dead = true
	GameState.register_kill(false)
	GameState.add_score(_score_val)
	AudioManager.play_sfx("sfx_death_enemy", 0.08, 0.72)
	if world and world.has_method("spawn_explosion"):
		world.spawn_explosion(global_position + hit_offset, 1.55 if is_miniboss else 0.95)
	if world and world.has_method("spawn_pickup"):
		if is_miniboss:
			world.spawn_pickup("upgrade", global_position + Vector2(-24, -40))
			world.spawn_pickup("medkit", global_position + Vector2(24, -40))
		elif randf() < 0.22:
			var roll := randf()
			var pk := "medkit" if roll < 0.35 else ("grenade" if roll < 0.6 else ("shield" if roll < 0.8 else "surge"))
			world.spawn_pickup(pk, global_position + Vector2(0, -34))
	emit_signal("defeated", global_position, _score_val)
	queue_free()
