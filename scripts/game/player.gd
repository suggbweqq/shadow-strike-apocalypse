class_name PlayerController
extends CharacterBody2D
## Playable Hero VEX-09 "Specter" — responsive run-and-gun arcade physics & 8-dir aiming.

signal hp_changed(hp: float, max_hp: float, shield: float)
signal died
signal muzzle_fired(pos: Vector2, dir: Vector2, weapon_id: String)

const GRAVITY := 1480.0
const LOW_GRAVITY := 980.0
const MOVE_SPEED := 345.0
const JUMP_VEL := -595.0
const DOUBLE_JUMP_VEL := -535.0
const COYOTE_TIME := 0.12
const JUMP_BUFFER := 0.12
const DASH_SPEED := 760.0
const DASH_DURATION := 0.22

var facing: int = 1
var aim_dir: Vector2 = Vector2.RIGHT
var is_crouching: bool = false
var is_dead: bool = false
var is_dashing: bool = false
var low_gravity: bool = false

var _coyote: float = 0.0
var _jump_buf: float = 0.0
var _jumps_left: int = 2
var _fire_cd: float = 0.0
var _invuln: float = 0.0
var _dash_timer: float = 0.0
var _drop_through_timer: float = 0.0
var _anim_time: float = 0.0
var _recoil_offset: float = 0.0
var _flash_timer: float = 0.0

var touch_move: Vector2 = Vector2.ZERO
var touch_fire: bool = false
var touch_jump_pressed: bool = false
var touch_crouch: bool = false

var _sprite: Sprite2D
var _muzzle: Sprite2D
var _glow: Sprite2D
var _col: CollisionShape2D
var _shape: RectangleShape2D
var _muzzle_timer: float = 0.0
var world: Node = null

func _ready() -> void:
	collision_layer = 2 # Player
	collision_mask = 1 | 64 | 128 # World, OneWay, Destructibles
	add_to_group("player")

	_col = CollisionShape2D.new()
	_shape = RectangleShape2D.new()
	_shape.size = Vector2(38, 84)
	_col.shape = _shape
	_col.position = Vector2(0, -42)
	add_child(_col)

	_glow = Sprite2D.new()
	_glow.texture = load("res://assets/vfx/glow_circle.png")
	_glow.modulate = Color(0.0, 0.9, 1.0, 0.22)
	_glow.position = Vector2(0, -48)
	_glow.scale = Vector2(1.15, 1.15)
	_glow.z_index = -1
	add_child(_glow)

	_sprite = Sprite2D.new()
	_sprite.texture = load("res://assets/sprites/hero_sheet.png")
	_sprite.hframes = 8
	_sprite.vframes = 4
	_sprite.position = Vector2(0, -56)
	_sprite.scale = Vector2(0.95, 0.95)
	add_child(_sprite)

	_muzzle = Sprite2D.new()
	_muzzle.texture = load("res://assets/vfx/muzzle_flash.png")
	_muzzle.visible = false
	_muzzle.scale = Vector2(0.75, 0.75)
	_muzzle.z_index = 4
	add_child(_muzzle)

func _physics_process(delta: float) -> void:
	if is_dead:
		velocity.x = lerpf(velocity.x, 0.0, delta * 5.0)
		velocity.y += GRAVITY * delta
		move_and_slide()
		_anim_time += delta
		var df := clampi(4 + int(_anim_time * 8.0), 4, 7)
		_sprite.frame = 24 + df
		return

	if _invuln > 0.0:
		_invuln -= delta
		_sprite.modulate.a = 0.45 if int(_invuln * 20.0) % 2 == 0 else 1.0
	else:
		_sprite.modulate.a = 1.0

	if _flash_timer > 0.0:
		_flash_timer -= delta
		_sprite.modulate = Color(1.6, 0.4, 0.4, _sprite.modulate.a)
	else:
		_sprite.modulate = Color(1, 1, 1, _sprite.modulate.a)

	if _fire_cd > 0.0:
		_fire_cd -= delta
	if _muzzle_timer > 0.0:
		_muzzle_timer -= delta
		_muzzle.visible = _muzzle_timer > 0.0
	_recoil_offset = lerpf(_recoil_offset, 0.0, delta * 18.0)

	# Gather combined touch + keyboard input
	var move_x := touch_move.x
	var move_y := touch_move.y
	if Input.is_action_pressed("move_left"): move_x -= 1.0
	if Input.is_action_pressed("move_right"): move_x += 1.0
	if Input.is_action_pressed("aim_up"): move_y -= 1.0
	if Input.is_action_pressed("crouch") or touch_crouch: move_y += 1.0
	move_x = clampf(move_x, -1.0, 1.0)
	move_y = clampf(move_y, -1.0, 1.0)

	if Input.is_action_just_pressed("weapon_next"):
		switch_weapon(1)
	if Input.is_action_just_pressed("special"):
		trigger_special()

	# Drop-through one-way platform
	if _drop_through_timer > 0.0:
		_drop_through_timer -= delta
		if _drop_through_timer <= 0.0:
			collision_mask |= 64

	# Coyote & jump buffer
	if is_on_floor():
		_coyote = COYOTE_TIME
		_jumps_left = 2
	else:
		_coyote = maxf(0.0, _coyote - delta)

	if Input.is_action_just_pressed("jump") or touch_jump_pressed:
		_jump_buf = JUMP_BUFFER
		touch_jump_pressed = false
	else:
		_jump_buf = maxf(0.0, _jump_buf - delta)

	# Dashing / Shadow Surge
	if is_dashing:
		_dash_timer -= delta
		velocity.x = facing * DASH_SPEED
		velocity.y = 0.0
		if _dash_timer <= 0.0:
			is_dashing = false
	else:
		is_crouching = is_on_floor() and move_y > 0.55 and absf(move_x) < 0.45
		if is_crouching:
			_shape.size = Vector2(38, 52)
			_col.position = Vector2(0, -26)
			velocity.x = lerpf(velocity.x, 0.0, delta * 18.0)
		else:
			_shape.size = Vector2(38, 84)
			_col.position = Vector2(0, -42)
			var target_vx := move_x * MOVE_SPEED
			var accel := 18.0 if is_on_floor() else 11.0
			velocity.x = lerpf(velocity.x, target_vx, delta * accel)

		if absf(move_x) > 0.12:
			facing = 1 if move_x > 0.0 else -1

		# Execute jump or drop-through
		if _jump_buf > 0.0:
			if is_on_floor() and move_y > 0.65:
				# Drop through one-way platform
				collision_mask &= ~64
				_drop_through_timer = 0.24
				position.y += 4.0
				_jump_buf = 0.0
			elif _coyote > 0.0:
				velocity.y = JUMP_VEL * (0.86 if low_gravity else 1.0)
				_coyote = 0.0
				_jump_buf = 0.0
				_jumps_left = 1
				AudioManager.play_sfx("sfx_jump", 0.05)
			elif _jumps_left > 0:
				velocity.y = DOUBLE_JUMP_VEL * (0.86 if low_gravity else 1.0)
				_jump_buf = 0.0
				_jumps_left = 0
				AudioManager.play_sfx("sfx_double_jump", 0.05)

		var g := LOW_GRAVITY if low_gravity else GRAVITY
		velocity.y = minf(velocity.y + g * delta, 980.0)

	# 8-directional aim vector
	var ax := move_x
	var ay := move_y
	if absf(ax) < 0.2 and absf(ay) < 0.2:
		aim_dir = Vector2(facing, 0.0)
	elif is_on_floor() and ay > 0.55 and absf(ax) < 0.45:
		aim_dir = Vector2(facing, 0.0) # crouch shoots straight ahead
	else:
		# Snap cleanly to 8 directions
		var ang := atan2(ay, ax)
		var snapped := roundf(ang / (PI * 0.25)) * (PI * 0.25)
		aim_dir = Vector2(cos(snapped), sin(snapped)).normalized()

	var was_floor := is_on_floor()
	move_and_slide()
	if not was_floor and is_on_floor() and velocity.y >= 0.0:
		AudioManager.play_sfx("sfx_land", 0.08, 0.55)

	# Keep inside stage horizontal bounds
	position.x = maxf(position.x, 40.0)
	if world and position.y > 760.0:
		take_damage(30.0, Vector2.ZERO)
		if not is_dead:
			position = Vector2(maxf(120.0, position.x - 120.0), 340.0)
			velocity = Vector2.ZERO

	# Shooting
	var firing := Input.is_action_pressed("fire") or touch_fire
	if firing and _fire_cd <= 0.0:
		_fire_weapon()

	_update_animation(delta, move_x, firing)

func _fire_weapon() -> void:
	var wid := GameState.get_current_weapon()
	var lv := int(GameState.weapon_levels.get(wid, 1))
	var def := WeaponDB.get_def(wid)
	if not bool(def["infinite"]) and int(GameState.weapon_ammo.get(wid, 0)) <= 0:
		wid = "assault"
		def = WeaponDB.get_def(wid)
		lv = int(GameState.weapon_levels.get(wid, 1))
	else:
		GameState.consume_ammo(wid, 1)

	var fr := float(WeaponDB.get_stat(wid, "fire_rate", lv))
	var dmg := float(WeaponDB.get_stat(wid, "damage", lv))
	var spd := float(WeaponDB.get_stat(wid, "speed", lv))
	var pellets := int(WeaponDB.get_stat(wid, "pellets", lv))
	var spread := float(WeaponDB.get_stat(wid, "spread_deg", lv))
	var pierce := bool(WeaponDB.get_stat(wid, "pierce", lv))
	var splash := float(WeaponDB.get_stat(wid, "splash", lv))
	var homing := bool(WeaponDB.get_stat(wid, "homing", lv))
	var bounce := bool(WeaponDB.get_stat(wid, "bounce", lv))
	var grav := float(WeaponDB.get_stat(wid, "gravity", lv))
	var life := float(WeaponDB.get_stat(wid, "life", lv))
	var rad := float(WeaponDB.get_stat(wid, "radius", lv))
	var col: Color = def["color"]

	_fire_cd = fr
	_recoil_offset = float(def["recoil"])

	var muzzle_origin := Vector2(position.x, position.y - (32.0 if is_crouching else 58.0))
	var spawn_pos := muzzle_origin + aim_dir * 38.0
	var base_ang := aim_dir.angle()

	if world and world.has_method("spawn_projectile"):
		for i in pellets:
			var offset_deg := 0.0
			if pellets > 1:
				offset_deg = lerpf(-spread * 0.5, spread * 0.5, float(i) / float(pellets - 1))
			elif spread > 0.0:
				offset_deg = randf_range(-spread * 0.5, spread * 0.5)
			var ang := base_ang + deg_to_rad(offset_deg)
			var pdir := Vector2(cos(ang), sin(ang))
			world.spawn_projectile({
				"pos": spawn_pos,
				"vel": pdir * spd,
				"damage": dmg,
				"friendly": true,
				"kind": wid,
				"color": col,
				"radius": rad,
				"life": life,
				"pierce": pierce,
				"splash": splash,
				"homing": homing,
				"bounce": bounce,
				"gravity": grav,
			})

	_muzzle.position = to_local(spawn_pos)
	_muzzle.rotation = base_ang
	_muzzle.modulate = col.lerp(Color.WHITE, 0.5)
	_muzzle.visible = true
	_muzzle_timer = 0.055
	AudioManager.play_sfx(str(def["sfx"]), 0.07, 0.72)
	emit_signal("muzzle_fired", spawn_pos, aim_dir, wid)

func switch_weapon(dir: int = 1) -> void:
	GameState.cycle_weapon(dir)
	AudioManager.play_sfx("sfx_switch_weapon", 0.04, 0.85)

func trigger_special() -> void:
	if is_dead:
		return
	if GameState.surge_energy >= 100.0:
		# Shadow Surge: invulnerable EMP dash that blasts nearby enemies & clears enemy bullets!
		GameState.surge_energy = 0.0
		is_dashing = true
		_dash_timer = DASH_DURATION
		_invuln = 0.9
		AudioManager.play_sfx("sfx_dash", 0.04, 1.0)
		AudioManager.play_sfx("sfx_explosion_big", 0.06, 0.75)
		if world and world.has_method("trigger_emp_surge"):
			world.trigger_emp_surge(position + Vector2(0, -40))
		GameState.emit_signal("stats_changed")
	elif GameState.grenades > 0:
		# Throw tactical air-burst grenade
		GameState.grenades -= 1
		AudioManager.play_sfx("sfx_grenade", 0.06, 0.95)
		if world and world.has_method("spawn_projectile"):
			world.spawn_projectile({
				"pos": position + Vector2(facing * 24.0, -56.0),
				"vel": Vector2(facing * 490.0, -390.0),
				"damage": 135.0,
				"friendly": true,
				"kind": "grenade",
				"color": Color(1.0, 0.55, 0.15),
				"radius": 14.0,
				"life": 1.8,
				"pierce": false,
				"splash": 140.0,
				"homing": false,
				"bounce": true,
				"gravity": 860.0,
			})
		GameState.emit_signal("stats_changed")

func take_damage(amount: float, knock: Vector2 = Vector2(-180, -200)) -> void:
	if is_dead or _invuln > 0.0:
		return
	_invuln = 1.05
	_flash_timer = 0.18
	var rem := amount
	if GameState.shield > 0.0:
		var absorbed := minf(GameState.shield, rem)
		GameState.shield -= absorbed
		rem -= absorbed
	GameState.hp = maxf(0.0, GameState.hp - rem)
	velocity += knock
	if world and world.has_method("add_shake"):
		world.add_shake(9.0)
	AudioManager.play_sfx("sfx_hit_player", 0.05, 0.95)
	emit_signal("hp_changed", GameState.hp, GameState.max_hp, GameState.shield)
	GameState.emit_signal("stats_changed")
	if GameState.hp <= 0.0:
		die()

func heal(amount: float) -> void:
	GameState.hp = minf(GameState.max_hp, GameState.hp + amount)
	emit_signal("hp_changed", GameState.hp, GameState.max_hp, GameState.shield)
	GameState.emit_signal("stats_changed")

func die() -> void:
	if is_dead:
		return
	is_dead = true
	_anim_time = 0.0
	AudioManager.play_sfx("sfx_death_player", 0.04, 1.0)
	if world and world.has_method("spawn_explosion"):
		world.spawn_explosion(position + Vector2(0, -40), 1.4)
	emit_signal("died")

func respawn(at_pos: Vector2) -> void:
	is_dead = false
	position = at_pos
	velocity = Vector2.ZERO
	GameState.hp = GameState.max_hp
	_invuln = 2.0
	_anim_time = 0.0
	emit_signal("hp_changed", GameState.hp, GameState.max_hp, GameState.shield)
	GameState.emit_signal("stats_changed")

func _update_animation(delta: float, move_x: float, firing: bool) -> void:
	_anim_time += delta
	_sprite.flip_h = facing < 0
	_sprite.position.x = -facing * _recoil_offset
	if is_dashing:
		_sprite.frame = 5 + (int(_anim_time * 16.0) % 2)
		_glow.modulate = Color(0.0, 0.95, 1.0, 0.65)
	elif _flash_timer > 0.0:
		_sprite.frame = 4
	elif not is_on_floor():
		_sprite.frame = (16 + (int(_anim_time * 8.0) % 2)) if velocity.y < 0.0 else (18 + (int(_anim_time * 8.0) % 2))
	elif is_crouching:
		_sprite.frame = (22 + (int(_anim_time * 10.0) % 2)) if firing else (20 + (int(_anim_time * 4.0) % 2))
	elif absf(move_x) > 0.14:
		_sprite.frame = 8 + (int(_anim_time * 14.0) % 8)
	elif firing:
		if aim_dir.y < -0.8: _sprite.frame = 26
		elif aim_dir.y < -0.3: _sprite.frame = 25
		elif aim_dir.y > 0.3: _sprite.frame = 27
		else: _sprite.frame = 24
	else:
		_sprite.frame = int(_anim_time * 5.0) % 4
		_glow.modulate = Color(0.0, 0.9, 1.0, 0.22)
