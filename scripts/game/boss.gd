class_name BossEntity
extends Node2D
## 12 Unique Villain Bosses (6x2 HD sheet) with multi-phase combat,
## telegraph attacks, EMP vulnerability, drone summons & zero-flicker visuals.

signal boss_hp_changed(hp: float, max_hp: float, phase: int)
signal boss_defeated(pos: Vector2)

var boss_id: int = 0
var boss_name: String = "IRON HYDRA"
var pattern: String = "tank"
var hp: float = 800.0
var max_hp: float = 800.0
var phase: int = 1
var is_dead: bool = false
var active: bool = false
var hit_radius: float = 90.0
var hit_offset: Vector2 = Vector2(0, 0)
var world: Node = null

var _sprite: Sprite2D
var _t: float = 0.0
var _atk_timer: float = 1.6
var _atk_index: int = 0
var _home_pos: Vector2 = Vector2.ZERO
var _arena_left: float = 0.0
var _flash_t: float = 0.0
var _stun_t: float = 0.0
var _death_t: float = 0.0
var _death_exp_t: float = 0.0

func setup(stage_def: Dictionary, pos: Vector2, arena_left: float, w: Node) -> void:
	boss_id = clampi(int(stage_def["boss_id"]), 0, 11)
	boss_name = str(stage_def["boss_name"])
	pattern = str(stage_def["boss_pattern"])
	max_hp = float(stage_def["boss_hp"]) * GameState.get_enemy_hp_mult()
	hp = max_hp
	position = pos
	_home_pos = pos
	_arena_left = arena_left
	world = w

func _ready() -> void:
	add_to_group("boss")
	_sprite = Sprite2D.new()
	_sprite.texture = load("res://assets/sprites/bosses_sheet.png")
	_sprite.hframes = 6
	_sprite.vframes = 2
	_sprite.frame = boss_id
	_sprite.scale = Vector2(1.12, 1.12)
	add_child(_sprite)

func activate() -> void:
	active = true
	emit_signal("boss_hp_changed", hp, max_hp, phase)

func get_hurtbox_rect() -> Rect2:
	return Rect2(global_position - Vector2(96.0, 92.0), Vector2(192.0, 184.0))

func apply_emp_stun(duration: float) -> void:
	_stun_t = maxf(_stun_t, duration * 0.45) # Bosses resist part of EMP stun

func _process(delta: float) -> void:
	if is_dead:
		_death_t += delta
		_death_exp_t -= delta
		if _death_exp_t <= 0.0:
			_death_exp_t = 0.18
			if world and world.has_method("spawn_explosion"):
				world.spawn_explosion(global_position + Vector2(randf_range(-85, 85), randf_range(-75, 75)), randf_range(1.1, 1.8))
			AudioManager.play_sfx("sfx_explosion_big", 0.12, 0.8)
		_sprite.modulate.a = maxf(0.0, 1.0 - _death_t * 0.65)
		if _death_t >= 1.55:
			emit_signal("boss_defeated", global_position)
			queue_free()
		return

	if not active:
		return

	if _stun_t > 0.0:
		_stun_t -= delta
		_sprite.modulate = Color(0.45, 0.92, 1.0)
		return

	_t += delta
	# Clamped 0..1 hit tint (prevents Android GLES3 flicker!)
	if _flash_t > 0.0:
		_flash_t -= delta
		_sprite.modulate = Color(1.0, 0.45, 0.45)
	elif phase == 3:
		_sprite.modulate = Color(1.0, 0.82, 0.82)
	else:
		_sprite.modulate = Color.WHITE

	var speed_mult := 1.0 + (phase - 1) * 0.28
	match pattern:
		"tank", "fortress":
			position.x = _home_pos.x - 100.0 + sin(_t * 0.65 * speed_mult) * 130.0
			position.y = _home_pos.y
		"gunship", "reaper", "queen", "satellite":
			position.x = _home_pos.x - 120.0 + sin(_t * 0.9 * speed_mult) * 165.0
			position.y = _home_pos.y - 105.0 + cos(_t * 1.45 * speed_mult) * 75.0
		"walker", "mutant", "titan":
			position.x = _home_pos.x - 130.0 + sin(_t * 0.82 * speed_mult) * 155.0
			position.y = _home_pos.y - absf(sin(_t * 1.3 * speed_mult)) * (85.0 if pattern == "mutant" else 34.0)
		"overlord":
			position.x = _home_pos.x - 140.0 + sin(_t * 1.05 * speed_mult) * 180.0
			position.y = _home_pos.y - 68.0 + sin(_t * 1.65 * speed_mult) * 82.0

	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player and player.get("is_dead") != true:
		if global_position.distance_to(player.global_position + Vector2(0, -40)) < hit_radius + 12.0:
			player.take_damage(18.0 * GameState.get_enemy_dmg_mult(), Vector2(-240, -180))
		_atk_timer -= delta
		if _atk_timer <= 0.0:
			_execute_attack(player)

func _execute_attack(player: Node2D) -> void:
	if world == null or not world.has_method("spawn_projectile"):
		return
	var dmg := 15.0 * GameState.get_enemy_dmg_mult() * (1.0 + (phase - 1) * 0.14)
	var cd_mult := GameState.get_enemy_cd_mult()
	var spd_mult := GameState.get_enemy_bullet_spd_mult()
	var base_ang := ((player.global_position + Vector2(0, -38)) - global_position).angle()
	var col := Color(1.0, 0.25, 0.2)
	match boss_id:
		3, 7, 8, 10: col = Color(0.0, 0.92, 1.0)
		4: col = Color(0.45, 1.0, 0.25)
		6: col = Color(0.9, 0.3, 1.0)
		2, 5, 11: col = Color(1.0, 0.65, 0.15)
		_: col = Color(1.0, 0.24, 0.18)

	_atk_index = (_atk_index + 1) % 3
	if _atk_index == 0:
		var count := 3 + phase * 2 + (2 if GameState.get_difficulty() == 2 else 0)
		for i in count:
			var a := base_ang + lerpf(-0.56, 0.56, float(i) / maxf(1.0, float(count - 1)))
			world.spawn_projectile({
				"pos": global_position + Vector2(-42, 0),
				"vel": Vector2(cos(a), sin(a)) * ((410.0 + phase * 40.0) * spd_mult),
				"damage": dmg, "friendly": false, "kind": "boss", "color": col,
				"radius": 11.0, "life": 3.0,
			})
	elif _atk_index == 1:
		var ring := 6 + phase * 3 + (4 if GameState.get_difficulty() == 2 else 0)
		for i in ring:
			var a := (TAU * i) / ring + _t * 0.7
			world.spawn_projectile({
				"pos": global_position,
				"vel": Vector2(cos(a), sin(a)) * (310.0 * spd_mult),
				"damage": dmg * 0.9, "friendly": false, "kind": "boss_orb", "color": col,
				"radius": 10.0, "life": 3.2,
			})
	else:
		for i in (2 + phase):
			world.spawn_projectile({
				"pos": global_position + Vector2(-30, -40),
				"vel": Vector2(-randf_range(240.0, 520.0), -randf_range(240.0, 420.0)),
				"damage": dmg * 1.15, "friendly": false, "kind": "mortar", "color": Color(1.0, 0.72, 0.15),
				"radius": 13.0, "life": 3.2, "gravity": 740.0,
			})
		if phase >= 2 and get_tree().get_nodes_in_group("enemies").size() < 2 and world.has_method("spawn_enemy"):
			world.spawn_enemy("tactical", global_position + Vector2(-90, -80), false)

	AudioManager.play_sfx("sfx_enemy_shoot", 0.12, 0.7)
	_atk_timer = maxf(0.85, (2.1 - phase * 0.34) * cd_mult)

func take_damage(amount: float) -> void:
	if is_dead or not active:
		return
	hp = maxf(0.0, hp - amount)
	_flash_t = 0.06
	if world and world.has_method("spawn_damage_number"):
		world.spawn_damage_number(global_position + Vector2(randf_range(-40, 40), -30), amount, Color(1.0, 0.55, 0.20))
	var frac := hp / max_hp
	var new_phase := 3 if frac <= 0.33 else (2 if frac <= 0.66 else 1)
	if new_phase > phase:
		phase = new_phase
		AudioManager.play_sfx("sfx_boss_warn", 0.05, 0.85)
		if world and world.has_method("add_shake"): world.add_shake(8.0)
		if world and world.has_method("show_toast"): world.show_toast("%s — PHASE %d!" % [boss_name, phase])
	emit_signal("boss_hp_changed", hp, max_hp, phase)
	if hp <= 0.0:
		is_dead = true
		_death_t = 0.0
		_death_exp_t = 0.0
		GameState.register_kill(true)
		GameState.add_score(5000 + boss_id * 1000)
		if world and world.has_method("add_shake"): world.add_shake(10.0)
		if world and world.has_method("clear_enemy_bullets"): world.clear_enemy_bullets()
