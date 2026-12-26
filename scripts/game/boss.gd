class_name BossEntity
extends Node2D
## 10 Unique Multi-Phase Bosses with phase transitions, varied attack patterns,
## telegraph bursts, minion summons, and multi-explosion defeat sequence!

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
var hit_radius: float = 88.0
var hit_offset: Vector2 = Vector2(0, 0)
var world: Node = null

var _sprite: Sprite2D
var _glow: Sprite2D
var _t: float = 0.0
var _atk_timer: float = 1.6
var _atk_index: int = 0
var _home_pos: Vector2 = Vector2.ZERO
var _arena_left: float = 0.0
var _flash_t: float = 0.0
var _death_t: float = 0.0
var _death_exp_t: float = 0.0

func setup(stage_def: Dictionary, pos: Vector2, arena_left: float, w: Node) -> void:
	boss_id = int(stage_def["boss_id"])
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
	_glow = Sprite2D.new()
	_glow.texture = load("res://assets/vfx/glow_circle.png")
	_glow.scale = Vector2(3.1, 3.1)
	_glow.modulate = Color(1.0, 0.3, 0.18, 0.38)
	_glow.z_index = -1
	add_child(_glow)

	_sprite = Sprite2D.new()
	_sprite.texture = load("res://assets/sprites/bosses_sheet.png")
	_sprite.hframes = 5
	_sprite.vframes = 2
	_sprite.frame = boss_id
	_sprite.scale = Vector2(1.12, 1.12)
	add_child(_sprite)

func activate() -> void:
	active = true
	emit_signal("boss_hp_changed", hp, max_hp, phase)

func _process(delta: float) -> void:
	if is_dead:
		_death_t += delta
		_death_exp_t -= delta
		if _death_exp_t <= 0.0:
			_death_exp_t = 0.18
			if world and world.has_method("spawn_explosion"):
				world.spawn_explosion(global_position + Vector2(randf_range(-85, 85), randf_range(-75, 75)), randf_range(1.1, 1.9))
			AudioManager.play_sfx("sfx_explosion_big", 0.12, 0.85)
		_sprite.modulate.a = maxf(0.0, 1.0 - _death_t * 0.65)
		if _death_t >= 1.55:
			emit_signal("boss_defeated", global_position)
			queue_free()
		return

	if not active:
		return

	_t += delta
	if _flash_t > 0.0:
		_flash_t -= delta
		_sprite.modulate = Color(2.2, 1.1, 1.1)
	else:
		_sprite.modulate = Color(1.0, 0.85, 0.85) if phase == 3 else Color.WHITE

	# Movement unique by boss archetype
	var speed_mult := 1.0 + (phase - 1) * 0.32
	match pattern:
		"tank", "fortress":
			position.x = _home_pos.x - 100.0 + sin(_t * 0.65 * speed_mult) * 140.0
			position.y = _home_pos.y + absf(sin(_t * 4.0)) * -4.0
		"gunship", "reaper", "queen", "satellite":
			position.x = _home_pos.x - 120.0 + sin(_t * 0.9 * speed_mult) * 180.0
			position.y = _home_pos.y - 110.0 + cos(_t * 1.45 * speed_mult) * 85.0
		"walker", "mutant", "titan":
			position.x = _home_pos.x - 130.0 + sin(_t * 0.85 * speed_mult) * 170.0
			position.y = _home_pos.y - absf(sin(_t * 1.35 * speed_mult)) * (95.0 if pattern == "mutant" else 38.0)
		"overlord":
			position.x = _home_pos.x - 150.0 + sin(_t * 1.05 * speed_mult) * 200.0
			position.y = _home_pos.y - 70.0 + sin(_t * 1.7 * speed_mult) * 90.0

	# Contact check against player
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player and player.get("is_dead") != true:
		if global_position.distance_to(player.global_position + Vector2(0, -40)) < hit_radius + 14.0:
			player.take_damage(20.0 * GameState.get_enemy_dmg_mult(), Vector2(-280, -240))

		_atk_timer -= delta
		if _atk_timer <= 0.0:
			_execute_attack(player)

func _execute_attack(player: Node2D) -> void:
	if world == null or not world.has_method("spawn_projectile"):
		return
	var dmg := 16.0 * GameState.get_enemy_dmg_mult() * (1.0 + (phase - 1) * 0.16)
	var target := player.global_position + Vector2(0, -38)
	var base_ang := (target - global_position).angle()
	var col := Color(1.0, 0.25, 0.2)
	match boss_id:
		3, 7, 8: col = Color(0.0, 0.92, 1.0)
		4: col = Color(0.45, 1.0, 0.25)
		6: col = Color(0.9, 0.3, 1.0)
		2, 5: col = Color(1.0, 0.58, 0.15)
		_: col = Color(1.0, 0.24, 0.18)

	_atk_index = (_atk_index + 1) % 3
	if _atk_index == 0:
		# Aimed fan barrage
		var count := 3 + phase * 2
		for i in count:
			var a := base_ang + lerpf(-0.55, 0.55, float(i) / maxf(1.0, float(count - 1)))
			world.spawn_projectile({
				"pos": global_position + Vector2(-42, 0),
				"vel": Vector2(cos(a), sin(a)) * (410.0 + phase * 45.0),
				"damage": dmg, "friendly": false, "kind": "boss", "color": col,
				"radius": 12.0, "life": 3.0,
			})
	elif _atk_index == 1:
		# Radial plasma curtain (denser in phase 2 & 3!)
		var ring := 6 + phase * 3
		for i in ring:
			var a := (TAU * i) / ring + _t * 0.7
			world.spawn_projectile({
				"pos": global_position,
				"vel": Vector2(cos(a), sin(a)) * 310.0,
				"damage": dmg * 0.9, "friendly": false, "kind": "boss_orb", "color": col,
				"radius": 11.0, "life": 3.2,
			})
	else:
		# Heavy arcing mortar / summon drone on Phase 2+
		for i in (2 + phase):
			world.spawn_projectile({
				"pos": global_position + Vector2(-30, -40),
				"vel": Vector2(-randf_range(240.0, 560.0), -randf_range(260.0, 440.0)),
				"damage": dmg * 1.15, "friendly": false, "kind": "mortar", "color": Color(1.0, 0.72, 0.15),
				"radius": 14.0, "life": 3.2, "gravity": 740.0,
			})
		if phase >= 2 and get_tree().get_nodes_in_group("enemies").size() < 2 and world.has_method("spawn_enemy"):
			world.spawn_enemy("flyer", global_position + Vector2(-90, -80), false)

	AudioManager.play_sfx("sfx_enemy_shoot", 0.12, 0.75)
	_atk_timer = maxf(0.85, 2.05 - phase * 0.36)

func take_damage(amount: float) -> void:
	if is_dead or not active:
		return
	hp = maxf(0.0, hp - amount)
	_flash_t = 0.06
	var frac := hp / max_hp
	var new_phase := 3 if frac <= 0.33 else (2 if frac <= 0.66 else 1)
	if new_phase > phase:
		phase = new_phase
		AudioManager.play_sfx("sfx_boss_warn", 0.05, 0.85)
		if world and world.has_method("add_shake"): world.add_shake(14.0)
		if world and world.has_method("show_toast"): world.show_toast("%s — PHASE %d!" % [boss_name, phase])
	emit_signal("boss_hp_changed", hp, max_hp, phase)
	if hp <= 0.0:
		is_dead = true
		_death_t = 0.0
		_death_exp_t = 0.0
		GameState.register_kill(true)
		GameState.add_score(5000 + boss_id * 1000)
		if world and world.has_method("add_shake"): world.add_shake(18.0)
		if world and world.has_method("clear_enemy_bullets"): world.clear_enemy_bullets()
