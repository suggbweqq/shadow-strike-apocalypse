class_name EnemyUnit
extends CharacterBody2D
## Trained Military Enemy AI (8 Archetypes):
## rifle, gunner, sniper, shield, rocket, commander, tactical, turret
## Features: solid terrain/crate collision, patrol, alert, laser telegraph, EMP stun,
## directional riot shield, obstacle-aware turnaround, and difficulty-scaled reaction.

signal defeated(pos: Vector2, score_val: int)

const ARCH_ROW := {
	"rifle": 0, "gunner": 1, "sniper": 2, "shield": 3,
	"rocket": 4, "commander": 5, "tactical": 6, "turret": 7,
	# Backwards-compatible aliases
	"soldier": 0, "heavy": 1, "flyer": 6, "alien": 5, "mech": 4,
}

var kind: String = "rifle"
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
var _state_lbl: Label
var _fire_timer: float = 1.2
var _telegraph_t: float = 0.0
var _telegraph_target: Vector2 = Vector2.ZERO
var _stun_t: float = 0.0
var _anim_t: float = 0.0
var _base_y: float = 0.0
var _patrol_dir: float = -1.0
var _patrol_origin_x: float = 0.0
var _score_val: int = 200
var _flash_t: float = 0.0
var _activated: bool = false
var _face_left: bool = true

func setup(p_kind: String, pos: Vector2, p_miniboss: bool, w: Node, stage_scale: float = 1.0) -> void:
	kind = p_kind
	is_miniboss = p_miniboss
	position = pos - Vector2(0, 2.0) # clean clearance above floor surface
	_patrol_origin_x = position.x
	_base_y = position.y
	world = w

	var diff_hp := GameState.get_enemy_hp_mult() * stage_scale * (2.6 if p_miniboss else 1.0)
	match kind:
		"rifle":     max_hp = 52.0 * diff_hp; _score_val = 200; hit_radius = 30.0
		"gunner":    max_hp = 120.0 * diff_hp; _score_val = 420; hit_radius = 38.0
		"sniper":    max_hp = 64.0 * diff_hp; _score_val = 360; hit_radius = 30.0
		"shield":    max_hp = 115.0 * diff_hp; _score_val = 450; hit_radius = 36.0
		"rocket":    max_hp = 92.0 * diff_hp; _score_val = 460; hit_radius = 34.0
		"commander": max_hp = 145.0 * diff_hp; _score_val = 620; hit_radius = 38.0
		"tactical":  max_hp = 68.0 * diff_hp; _score_val = 340; hit_radius = 32.0; hit_offset = Vector2(0, 0)
		"turret":    max_hp = 96.0 * diff_hp; _score_val = 360; hit_radius = 36.0
		_:           max_hp = 60.0 * diff_hp
	if p_miniboss:
		_score_val *= 4
		hit_radius *= 1.32
	hp = max_hp
	_fire_timer = randf_range(0.6, 1.4) * GameState.get_enemy_cd_mult()

func _ready() -> void:
	collision_layer = 4 # Enemies
	# Solid World + OneWay platforms + Destructibles (fixes walking through crates/walls!)
	collision_mask = (1 | 64 | 128) if kind != "tactical" else 1
	safe_margin = 0.08
	floor_snap_length = 6.0
	z_index = 4 # Always renders crisply in front of platform ledges!
	add_to_group("enemies")

	var sc := 1.34 if is_miniboss else 0.96
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(40, 78) * sc
	col.shape = sh
	col.position = Vector2(0, -39 * sc) if kind != "tactical" else Vector2.ZERO
	add_child(col)

	_sprite = Sprite2D.new()
	_sprite.texture = load("res://assets/sprites/enemies_sheet.png")
	_sprite.hframes = 4
	_sprite.vframes = 8
	_sprite.scale = Vector2(sc, sc)
	_sprite.position = Vector2(0, -52 * sc) if kind != "tactical" else Vector2.ZERO
	add_child(_sprite)

	_hp_bg = ColorRect.new()
	var bw := 78.0 if is_miniboss else 48.0
	_hp_bg.size = Vector2(bw, 7)
	_hp_bg.position = Vector2(-bw * 0.5, -108 * sc if kind != "tactical" else -52 * sc)
	_hp_bg.color = Color(0.08, 0.08, 0.1, 0.85)
	_hp_bg.visible = is_miniboss
	add_child(_hp_bg)

	_hp_bar = ColorRect.new()
	_hp_bar.size = Vector2(bw - 2, 5)
	_hp_bar.position = Vector2(1, 1)
	_hp_bar.color = Color(1.0, 0.25, 0.2) if is_miniboss else Color(1.0, 0.65, 0.15)
	_hp_bg.add_child(_hp_bar)

	_state_lbl = Label.new()
	_state_lbl.position = Vector2(-12, -132 * sc if kind != "tactical" else -76 * sc)
	_state_lbl.add_theme_font_size_override("font_size", 16)
	_state_lbl.modulate = Color(1.0, 0.88, 0.2)
	_state_lbl.visible = false
	add_child(_state_lbl)

func get_hurtbox_rect() -> Rect2:
	var sc := 1.34 if is_miniboss else 0.96
	if kind == "tactical":
		return Rect2(global_position - Vector2(30 * sc, 24 * sc), Vector2(60 * sc, 48 * sc))
	var w := 42.0 * sc
	var h := 82.0 * sc
	return Rect2(global_position.x - w * 0.5, global_position.y - h, w, h)

func apply_emp_stun(duration: float) -> void:
	_stun_t = maxf(_stun_t, duration)
	_telegraph_t = 0.0
	_state_lbl.text = "EMP"
	_state_lbl.modulate = Color(0.0, 0.95, 1.0)
	_state_lbl.visible = true
	queue_redraw()

func try_block_bullet(bullet_pos: Vector2, bullet_kind: String) -> bool:
	if kind != "shield" or _stun_t > 0.0:
		return false
	# Explosive, rocket, laser, and flame pierce ballistic shield!
	if bullet_kind in ["rocket", "explosive", "grenade", "laser", "flame", "mini_bomb", "plasma"]:
		return false
	# Only block attacks from the front side the Shield Soldier is facing
	var from_left := bullet_pos.x < global_position.x
	return from_left == _face_left

func _physics_process(delta: float) -> void:
	if is_dead:
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return

	if _stun_t > 0.0:
		_stun_t -= delta
		_sprite.modulate = Color(0.4, 0.92, 1.0)
		if _stun_t <= 0.0:
			_state_lbl.visible = false
		return

	var dist := global_position.distance_to(player.global_position)
	if not _activated:
		if dist < 900.0:
			_activated = true
			_state_lbl.text = "!"
			_state_lbl.modulate = Color(1.0, 0.85, 0.2)
			_state_lbl.visible = true
		else:
			# Calm patrol before detecting player
			if kind != "turret" and kind != "sniper" and kind != "tactical":
				velocity.x = _patrol_dir * 45.0
				if absf(position.x - _patrol_origin_x) > 95.0 or is_on_wall():
					_patrol_dir = -_patrol_dir
				velocity.y = minf(velocity.y + 1400.0 * delta, 900.0)
				move_and_slide()
			return

	_anim_t += delta
	if _anim_t > 0.9:
		_state_lbl.visible = false

	# Clamped 0..1 hit tint (prevents Android GLES3 HDR flicker!)
	if _flash_t > 0.0:
		_flash_t -= delta
		_sprite.modulate = Color(1.0, 0.45, 0.45)
	elif is_miniboss:
		_sprite.modulate = Color(1.0, 0.88, 0.88)
	else:
		_sprite.modulate = Color.WHITE

	var to_p := player.global_position - global_position
	_face_left = to_p.x < 0.0
	_sprite.flip_h = not _face_left

	var row: int = ARCH_ROW.get(kind, 0)
	_sprite.frame = row * 4 + (int(_anim_t * 6.0) % 4)

	var speed_mult := 1.15 if GameState.get_difficulty() == 2 else (0.85 if GameState.get_difficulty() == 0 else 1.0)
	match kind:
		"rifle":
			if absf(to_p.x) > 390.0: velocity.x = signf(to_p.x) * 115.0 * speed_mult
			elif absf(to_p.x) < 170.0: velocity.x = -signf(to_p.x) * 80.0 * speed_mult
			else: velocity.x = sin(_anim_t * 1.6) * 60.0
			if is_on_wall() and is_on_floor(): velocity.y = -430.0
			velocity.y = minf(velocity.y + 1400.0 * delta, 900.0)
			move_and_slide()
		"gunner":
			velocity.x = signf(to_p.x) * 52.0 * speed_mult if absf(to_p.x) > 250.0 else 0.0
			velocity.y = minf(velocity.y + 1400.0 * delta, 900.0)
			move_and_slide()
		"sniper":
			velocity.x = 0.0
			velocity.y = minf(velocity.y + 1400.0 * delta, 900.0)
			move_and_slide()
		"shield":
			velocity.x = signf(to_p.x) * 68.0 * speed_mult if absf(to_p.x) > 130.0 else 0.0
			velocity.y = minf(velocity.y + 1400.0 * delta, 900.0)
			move_and_slide()
		"rocket":
			velocity.x = signf(to_p.x) * 58.0 * speed_mult if absf(to_p.x) > 420.0 else 0.0
			velocity.y = minf(velocity.y + 1400.0 * delta, 900.0)
			move_and_slide()
		"commander":
			if absf(to_p.x) > 340.0: velocity.x = signf(to_p.x) * 135.0 * speed_mult
			elif absf(to_p.x) < 180.0: velocity.x = -signf(to_p.x) * 100.0 * speed_mult
			else: velocity.x = cos(_anim_t * 2.0) * 90.0
			if is_on_wall() and is_on_floor(): velocity.y = -480.0
			velocity.y = minf(velocity.y + 1400.0 * delta, 900.0)
			move_and_slide()
		"tactical":
			var tx := player.global_position.x + (250.0 if global_position.x > player.global_position.x else -250.0)
			var ty := _base_y + sin(_anim_t * 2.8) * 42.0
			velocity = Vector2((tx - global_position.x) * 1.4 * speed_mult, (ty - global_position.y) * 3.0)
			move_and_slide()
		"turret":
			velocity = Vector2.ZERO

	# Sniper & Turret laser telegraph before firing!
	if _telegraph_t > 0.0:
		_telegraph_t -= delta
		_telegraph_target = player.global_position + Vector2(0, -40)
		queue_redraw()
		if _telegraph_t <= 0.0:
			_fire_projectile(_telegraph_target)
			queue_redraw()
	elif dist < 820.0:
		_fire_timer -= delta
		if _fire_timer <= 0.0:
			if kind == "sniper" or kind == "turret":
				_telegraph_t = 0.72 * GameState.get_enemy_cd_mult()
				_telegraph_target = player.global_position + Vector2(0, -40)
				AudioManager.play_sfx("sfx_sniper_warn", 0.04, 0.5)
				queue_redraw()
			else:
				_fire_projectile(player.global_position + Vector2(0, -40))

	if player.get("is_dead") != true and dist < hit_radius + 20.0:
		if player.has_method("take_damage"):
			var k := signf(player.global_position.x - global_position.x)
			player.take_damage(14.0 * GameState.get_enemy_dmg_mult(), Vector2(k * 180.0, -160.0))

func _fire_projectile(target: Vector2) -> void:
	if world == null or not world.has_method("spawn_projectile"):
		return
	var origin := global_position + hit_offset
	var dir := (target - origin).normalized()
	var dmg := 13.0 * GameState.get_enemy_dmg_mult()
	var cd_mult := GameState.get_enemy_cd_mult()
	var col := Color(1.0, 0.25, 0.22)
	var spd := 420.0
	var count := 1
	var grav := 0.0
	match kind:
		"rifle":     _fire_timer = randf_range(1.4, 2.2) * cd_mult; spd = 430.0
		"gunner":    _fire_timer = randf_range(0.85, 1.35) * cd_mult; count = 2; col = Color(1.0, 0.62, 0.12); spd = 440.0
		"sniper":    _fire_timer = randf_range(2.2, 3.0) * cd_mult; spd = 820.0; dmg *= 1.6; col = Color(1.0, 0.15, 0.25)
		"shield":    _fire_timer = randf_range(1.6, 2.3) * cd_mult; spd = 390.0; col = Color(1.0, 0.72, 0.2)
		"rocket":    _fire_timer = randf_range(2.1, 2.8) * cd_mult; spd = 390.0; grav = 240.0; dmg *= 1.5; col = Color(1.0, 0.42, 0.1)
		"commander": _fire_timer = randf_range(1.2, 1.8) * cd_mult; count = 3; spd = 480.0; dmg *= 1.25; col = Color(1.0, 0.85, 0.2)
		"tactical":  _fire_timer = randf_range(1.3, 2.0) * cd_mult; count = 2; spd = 470.0; col = Color(0.2, 0.92, 1.0)
		"turret":    _fire_timer = randf_range(1.6, 2.2) * cd_mult; spd = 560.0; col = Color(1.0, 0.18, 0.18)

	if is_miniboss:
		_fire_timer *= 0.75
		count = maxi(count, 3)

	var base_ang := dir.angle()
	var spd_mult := GameState.get_enemy_bullet_spd_mult()
	for i in count:
		var spread := lerpf(-0.22, 0.22, float(i) / maxf(1.0, float(count - 1))) if count > 1 else 0.0
		var a := base_ang + spread
		world.spawn_projectile({
			"origin": origin,
			"pos": origin + Vector2(cos(a), sin(a)) * 22.0,
			"vel": Vector2(cos(a), sin(a)) * (spd * spd_mult),
			"damage": dmg, "friendly": false, "kind": "enemy", "color": col,
			"radius": 10.0 if (is_miniboss or kind == "rocket") else 8.0,
			"life": 2.4, "gravity": grav,
		})
	AudioManager.play_sfx("sfx_enemy_shoot", 0.08, 0.42)

func take_damage(amount: float) -> void:
	if is_dead:
		return
	hp -= amount
	_flash_t = 0.08
	_hp_bg.visible = true
	var bw := 76.0 if is_miniboss else 46.0
	_hp_bar.size.x = maxf(0.0, bw * (hp / max_hp))
	if world and world.has_method("spawn_damage_number"):
		world.spawn_damage_number(global_position + hit_offset, amount, Color(1.0, 0.90, 0.30))
	if hp <= 0.0:
		_die()

func _die() -> void:
	is_dead = true
	GameState.register_kill(false)
	GameState.add_score(_score_val)
	AudioManager.play_sfx("sfx_death_enemy", 0.08, 0.68)
	if world and world.has_method("spawn_explosion"):
		world.spawn_explosion(global_position + hit_offset, 1.5 if is_miniboss else 0.92)
	if world and world.has_method("spawn_pickup"):
		var diff := GameState.get_difficulty()
		var drop_chance := 0.36 if diff == 0 else (0.16 if diff == 1 else 0.09)
		if is_miniboss:
			world.spawn_pickup("upgrade", global_position + Vector2(-24, -40))
			world.spawn_pickup("medkit", global_position + Vector2(24, -40))
		elif randf() < drop_chance:
			var roll := randf()
			var pk := "medkit" if roll < 0.42 else ("grenade" if roll < 0.68 else "shield")
			world.spawn_pickup(pk, global_position + Vector2(0, -34))
	emit_signal("defeated", global_position, _score_val)
	queue_free()

func _draw() -> void:
	if _telegraph_t > 0.0:
		var local_tgt := to_local(_telegraph_target)
		draw_line(hit_offset, local_tgt, Color(1.0, 0.15, 0.18, 0.72), 2.0)
