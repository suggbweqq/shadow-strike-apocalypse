class_name PlayerController
extends CharacterBody2D
## Strict Godot 4 Physics Player Controller (v2.2.0 root-cause physics fix):
## - Separate stand/crouch CollisionShape2D nodes (ZERO runtime shape resizing!)
## - True per-platform one-way drop-through using dual-foot raycast + slide collision
##   + add/remove_collision_exception_with(specific_platform)
## - Never disables solid floor/wall collisions or lower one-way platforms
## - Complete real-time debug telemetry for on-device & headless CI verification

signal hp_changed(hp: float, max_hp: float, shield: float)
signal died

const GRAVITY := 1480.0
const LOW_GRAVITY := 980.0
const JUMP_VEL := -595.0
const DOUBLE_JUMP_VEL := -535.0
const COYOTE_TIME := 0.12
const JUMP_BUFFER := 0.12
const PHASE_DASH_SPEED := 780.0
const PHASE_DASH_DUR := 0.24
const STAND_H := 82.0
const CROUCH_H := 52.0
const DROP_DOWN_THRESHOLD := 0.35 # generous for angled thumb drags on virtual joystick

var facing: int = 1
var aim_dir: Vector2 = Vector2.RIGHT
var is_crouching: bool = false
var is_dead: bool = false
var low_gravity: bool = false

var char_id: String = "assault"
var char_row: int = 0
var exclusive_power: String = "overdrive"
var base_speed: float = 350.0
var jump_mult: float = 1.0
var fire_rate_mult: float = 1.0
var dmg_mult: float = 1.0
var regen_hps: float = 0.0

var overdrive_timer: float = 0.0
var shield_dome_timer: float = 0.0
var phase_dash_timer: float = 0.0
var roll_timer: float = 0.0
var roll_cooldown: float = 0.0
var med_pulse_vfx_t: float = 0.0

# Specific one-way platform drop-through exceptions (never disables solid floors/walls!)
var _drop_exceptions: Array[Dictionary] = []
var _drop_cooldown: float = 0.0
var _detected_platform_name: String = "NONE"
var _last_move_input: Vector2 = Vector2.ZERO
var _physics_ticks: int = 0

var _coyote: float = 0.0
var _jump_buf: float = 0.0
var _jumps_left: int = 2
var _fire_cd: float = 0.0
var _invuln: float = 0.0
var _anim_time: float = 0.0
var _recoil_offset: float = 0.0
var _flash_timer: float = 0.0
var _muzzle_timer: float = 0.0

var touch_move: Vector2 = Vector2.ZERO
var touch_fire: bool = false
var touch_jump_pressed: bool = false
var touch_super_pressed: bool = false
var touch_slide_pressed: bool = false

var _sprite: Sprite2D
var _muzzle: Sprite2D
var _stand_col: CollisionShape2D
var _crouch_col: CollisionShape2D
var world: Node = null

func _ready() -> void:
	collision_layer = 2 # Bit 2 = Player
	collision_mask = 1 | 64 | 128 # World(1) | OneWay(64) | Destructibles(128)
	motion_mode = CharacterBody2D.MOTION_MODE_GROUNDED
	up_direction = Vector2.UP
	safe_margin = 0.08
	floor_snap_length = 6.0
	floor_stop_on_slope = true
	add_to_group("player")

	var ch := GameState.get_character()
	char_id = str(ch["id"])
	char_row = int(ch["row"])
	exclusive_power = str(ch["default_power"])
	base_speed = float(ch["move_speed"])
	jump_mult = float(ch["jump_mult"])
	fire_rate_mult = float(ch["fire_rate_mult"])
	dmg_mult = float(ch["dmg_mult"])
	regen_hps = float(ch["regen_hps"])

	# Separate static collision shapes — NEVER mutated while sliding on physics bodies!
	_stand_col = CollisionShape2D.new()
	_stand_col.name = "StandCol"
	var s_sh := RectangleShape2D.new()
	s_sh.size = Vector2(36, STAND_H)
	_stand_col.shape = s_sh
	_stand_col.position = Vector2(0, -STAND_H * 0.5)
	_stand_col.disabled = false
	add_child(_stand_col)

	_crouch_col = CollisionShape2D.new()
	_crouch_col.name = "CrouchCol"
	var c_sh := RectangleShape2D.new()
	c_sh.size = Vector2(36, CROUCH_H)
	_crouch_col.shape = c_sh
	_crouch_col.position = Vector2(0, -CROUCH_H * 0.5)
	_crouch_col.disabled = true
	add_child(_crouch_col)

	_sprite = Sprite2D.new()
	_sprite.texture = load("res://assets/sprites/characters_sheet.png")
	_sprite.hframes = 8
	_sprite.vframes = 5
	_sprite.position = Vector2(0, -56)
	_sprite.scale = Vector2(0.95, 0.95)
	_sprite.frame = char_row * 8
	add_child(_sprite)

	_muzzle = Sprite2D.new()
	_muzzle.texture = load("res://assets/vfx/muzzle_flash.png")
	_muzzle.visible = false
	_muzzle.scale = Vector2(0.68, 0.68)
	_muzzle.z_index = 4
	add_child(_muzzle)

func _set_crouch_collision(crouching: bool) -> void:
	if _stand_col.disabled == crouching and _crouch_col.disabled == (not crouching):
		return
	_stand_col.disabled = crouching
	_crouch_col.disabled = not crouching

func reset_input_state() -> void:
	touch_move = Vector2.ZERO
	touch_fire = false
	touch_jump_pressed = false
	touch_super_pressed = false
	touch_slide_pressed = false
	_jump_buf = 0.0

func get_active_height() -> float:
	return CROUCH_H if is_crouching else STAND_H

func get_hurtbox_rect() -> Rect2:
	var h := get_active_height()
	return Rect2(global_position.x - 18.0, global_position.y - h, 36.0, h)

func get_debug_info() -> Dictionary:
	return {
		"pos": global_position,
		"vel": velocity,
		"on_floor": is_on_floor(),
		"layer": collision_layer,
		"mask": collision_mask,
		"dropping": not _drop_exceptions.is_empty(),
		"drop_count": _drop_exceptions.size(),
		"platform": _detected_platform_name,
		"joy": _last_move_input,
		"ticks": _physics_ticks,
	}

func _physics_process(delta: float) -> void:
	_physics_ticks += 1
	if is_dead:
		velocity.x = lerpf(velocity.x, 0.0, delta * 5.0)
		velocity.y = minf(velocity.y + GRAVITY * delta, 980.0)
		move_and_slide()
		_sprite.frame = char_row * 8 + 7
		return

	_update_drop_exceptions(delta)

	if regen_hps > 0.0 and GameState.hp < GameState.max_hp:
		GameState.hp = minf(GameState.max_hp, GameState.hp + regen_hps * delta)

	if _drop_cooldown > 0.0:
		_drop_cooldown = maxf(0.0, _drop_cooldown - delta)
	if roll_cooldown > 0.0:
		roll_cooldown = maxf(0.0, roll_cooldown - delta)
	if overdrive_timer > 0.0:
		overdrive_timer = maxf(0.0, overdrive_timer - delta)
	if shield_dome_timer > 0.0:
		shield_dome_timer = maxf(0.0, shield_dome_timer - delta)
		if shield_dome_timer <= 0.0 and GameState.shield > 0.0:
			GameState.shield = maxf(0.0, GameState.shield - 40.0)
	if med_pulse_vfx_t > 0.0:
		med_pulse_vfx_t = maxf(0.0, med_pulse_vfx_t - delta)
	if shield_dome_timer > 0.0 or overdrive_timer > 0.0 or phase_dash_timer > 0.0 or med_pulse_vfx_t > 0.0:
		queue_redraw()

	if _invuln > 0.0:
		_invuln = maxf(0.0, _invuln - delta)
		_sprite.modulate.a = 0.55 if int(_invuln * 16.0) % 2 == 0 else 1.0
	else:
		_sprite.modulate.a = 1.0

	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		_sprite.modulate = Color(1.0, 0.42, 0.42, _sprite.modulate.a)
	elif phase_dash_timer > 0.0:
		_sprite.modulate = Color(1.0, 0.55, 0.9, 0.72)
	elif overdrive_timer > 0.0:
		_sprite.modulate = Color(1.0, 0.85, 0.75, _sprite.modulate.a)
	else:
		_sprite.modulate = Color(1.0, 1.0, 1.0, _sprite.modulate.a)

	if _fire_cd > 0.0:
		_fire_cd = maxf(0.0, _fire_cd - delta)
	if _muzzle_timer > 0.0:
		_muzzle_timer = maxf(0.0, _muzzle_timer - delta)
		_muzzle.visible = _muzzle_timer > 0.0
	_recoil_offset = lerpf(_recoil_offset, 0.0, delta * 18.0)

	var move_x := touch_move.x
	var move_y := touch_move.y
	if Input.is_action_pressed("move_left"): move_x -= 1.0
	if Input.is_action_pressed("move_right"): move_x += 1.0
	if Input.is_action_pressed("aim_up"): move_y -= 1.0
	if Input.is_action_pressed("crouch"): move_y += 1.0
	move_x = clampf(move_x, -1.0, 1.0)
	move_y = clampf(move_y, -1.0, 1.0)
	_last_move_input = Vector2(move_x, move_y)

	if Input.is_action_just_pressed("weapon_next"):
		switch_weapon(1)
	if Input.is_action_just_pressed("special") or touch_super_pressed:
		touch_super_pressed = false
		trigger_special()
	if touch_slide_pressed:
		touch_slide_pressed = false
		if roll_cooldown <= 0.0 and phase_dash_timer <= 0.0:
			roll_timer = 0.34
			roll_cooldown = 0.65
			is_crouching = true
			_set_crouch_collision(true)
			AudioManager.play_sfx("sfx_dash", 0.14, 0.48)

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

	var plat_below := _detect_one_way_below()
	_detected_platform_name = plat_below.name if plat_below != null else "NONE"

	# Shadow Operative PHASE DASH — pure physics velocity + move_and_slide()
	if phase_dash_timer > 0.0:
		phase_dash_timer = maxf(0.0, phase_dash_timer - delta)
		velocity.x = facing * PHASE_DASH_SPEED
		velocity.y = 0.0
		is_crouching = false
		_set_crouch_collision(false)
	elif roll_timer > 0.0:
		# Tactical SLIDE / ROLL under low platforms & incoming bullets (strict physics + crouch hitbox!)
		roll_timer = maxf(0.0, roll_timer - delta)
		velocity.x = facing * 540.0
		is_crouching = true
		_set_crouch_collision(true)
		var g_roll := LOW_GRAVITY if low_gravity else GRAVITY
		velocity.y = minf(velocity.y + g_roll * delta, 980.0)
	else:
		var cur_speed := base_speed * (1.25 if overdrive_timer > 0.0 else 1.0)
		is_crouching = is_on_floor() and move_y > 0.48 and absf(move_x) < 0.50
		_set_crouch_collision(is_crouching)
		if is_crouching:
			velocity.x = lerpf(velocity.x, 0.0, delta * 18.0)
		else:
			var accel := 18.0 if is_on_floor() else 12.0
			velocity.x = lerpf(velocity.x, move_x * cur_speed, delta * accel)

		if absf(move_x) > 0.12:
			facing = 1 if move_x > 0.0 else -1

		if _jump_buf > 0.0:
			# Priority: DOWN + JUMP drops smoothly through ONLY the specific one-way platform below feet!
			if is_on_floor() and move_y >= DROP_DOWN_THRESHOLD and _drop_cooldown <= 0.0 and plat_below != null:
				if _begin_drop_through(plat_below):
					_jump_buf = 0.0
					_coyote = 0.0
					_drop_cooldown = 0.30
					# Disable crouch immediately so collision clearance math is consistent while falling
					is_crouching = false
					_set_crouch_collision(false)
					velocity.y = maxf(velocity.y, 160.0) # natural gravity hand-off, NO teleport!
			elif _coyote > 0.0:
				velocity.y = JUMP_VEL * jump_mult * (0.86 if low_gravity else 1.0)
				_coyote = 0.0
				_jump_buf = 0.0
				_jumps_left = 1
				AudioManager.play_sfx("sfx_jump", 0.05)
			elif _jumps_left > 0:
				velocity.y = DOUBLE_JUMP_VEL * jump_mult * (0.86 if low_gravity else 1.0)
				_jump_buf = 0.0
				_jumps_left = 0
				AudioManager.play_sfx("sfx_double_jump", 0.05)

		var g := LOW_GRAVITY if low_gravity else GRAVITY
		velocity.y = minf(velocity.y + g * delta, 980.0)

	# 8-directional aim
	if absf(move_x) < 0.2 and absf(move_y) < 0.2:
		aim_dir = Vector2(facing, 0.0)
	elif is_on_floor() and move_y > 0.48 and absf(move_x) < 0.50:
		aim_dir = Vector2(facing, 0.0)
	else:
		var ang := atan2(move_y, move_x)
		var snapped := roundf(ang / (PI * 0.25)) * (PI * 0.25)
		aim_dir = Vector2(cos(snapped), sin(snapped)).normalized()

	var was_floor := is_on_floor()
	move_and_slide()
	if not was_floor and is_on_floor() and velocity.y >= 0.0:
		AudioManager.play_sfx("sfx_land", 0.08, 0.45)

	# Emergency void safety net ONLY (far below stage floor)
	if global_position.y > 900.0:
		var rp := GameState.checkpoint_pos if GameState.has_checkpoint else Vector2(180.0, 580.0)
		global_position = rp
		velocity = Vector2.ZERO

	var firing := Input.is_action_pressed("fire") or touch_fire
	if firing and _fire_cd <= 0.0:
		_fire_weapon()

	_update_animation(delta, move_x)

func _detect_one_way_below() -> PhysicsBody2D:
	# 1. Check actual floor slide collisions from Godot PhysicsServer2D
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var col_obj := c.get_collider()
		if col_obj is PhysicsBody2D and col_obj.has_meta("is_one_way"):
			if c.get_normal().y < -0.5:
				return col_obj as PhysicsBody2D

	# 2. Fallback dual-foot raycast strictly on layer 64 (OneWay) — handles platform edges reliably!
	var space := get_world_2d().direct_space_state
	if space == null:
		return null
	for fx in [-14.0, 0.0, 14.0]:
		var origin := global_position + Vector2(fx, -8.0)
		var q := PhysicsRayQueryParameters2D.create(origin, origin + Vector2(0.0, 22.0), 64)
		q.collide_with_areas = false
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			var col_obj: Object = hit.get("collider")
			if col_obj is PhysicsBody2D and col_obj.has_meta("is_one_way"):
				return col_obj as PhysicsBody2D
	return null

func _begin_drop_through(candidate: PhysicsBody2D) -> bool:
	for entry in _drop_exceptions:
		if entry["body"] == candidate:
			return false
	add_collision_exception_with(candidate)
	var bottom_y := float(candidate.get_meta("bottom_y", global_position.y + 32.0))
	_drop_exceptions.append({
		"body": candidate,
		"bottom_y": bottom_y,
		"elapsed": 0.0,
	})
	AudioManager.play_sfx("sfx_jump", 0.14, 0.35)
	return true

func _update_drop_exceptions(delta: float) -> void:
	for i in range(_drop_exceptions.size() - 1, -1, -1):
		var entry := _drop_exceptions[i]
		var body: PhysicsBody2D = entry["body"]
		if not is_instance_valid(body):
			_drop_exceptions.remove_at(i)
			continue
		entry["elapsed"] = float(entry["elapsed"]) + delta
		var player_top := global_position.y - get_active_height()
		# Restore collision once player's head clears below the platform bottom (or safety timeout)
		if float(entry["elapsed"]) >= 0.10 and (player_top > float(entry["bottom_y"]) + 4.0 or float(entry["elapsed"]) > 0.85):
			remove_collision_exception_with(body)
			_drop_exceptions.remove_at(i)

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

	var fr := float(WeaponDB.get_stat(wid, "fire_rate", lv)) * fire_rate_mult
	if overdrive_timer > 0.0:
		fr *= 0.65
	var dmg := float(WeaponDB.get_stat(wid, "damage", lv)) * dmg_mult
	if overdrive_timer > 0.0:
		dmg *= 1.30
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

	_fire_cd = maxf(0.04, fr)
	_recoil_offset = float(def["recoil"])

	var muzzle_origin := Vector2(global_position.x, global_position.y - (32.0 if is_crouching else 58.0))
	var spawn_pos := muzzle_origin + aim_dir * 34.0
	var base_ang := aim_dir.angle()

	if world and world.has_method("spawn_projectile"):
		for i in pellets:
			var offset_deg := 0.0
			if pellets > 1:
				offset_deg = lerpf(-spread * 0.5, spread * 0.5, float(i) / float(pellets - 1))
			elif spread > 0.0:
				offset_deg = randf_range(-spread * 0.5, spread * 0.5)
			var ang := base_ang + deg_to_rad(offset_deg)
			world.spawn_projectile({
				"origin": muzzle_origin,
				"pos": spawn_pos,
				"vel": Vector2(cos(ang), sin(ang)) * spd,
				"damage": dmg, "friendly": true, "kind": wid, "color": col,
				"radius": rad, "life": life, "pierce": pierce, "splash": splash,
				"homing": homing, "bounce": bounce, "gravity": grav,
			})

	_muzzle.position = to_local(spawn_pos)
	_muzzle.rotation = base_ang
	_muzzle.modulate = Color(col.r, col.g, col.b, 0.9)
	_muzzle.visible = true
	_muzzle_timer = 0.05
	AudioManager.play_sfx(str(def["sfx"]), 0.07, 0.68)

func switch_weapon(dir: int = 1) -> void:
	GameState.cycle_weapon(dir)
	AudioManager.play_sfx("sfx_switch_weapon", 0.04, 0.85)

func trigger_special() -> void:
	if is_dead or GameState.power_cooldown > 0.0:
		return
	var ch := GameState.get_character()
	var pid := str(ch["default_power"])
	var pdef := CharacterDB.get_power(pid)
	GameState.selected_power_id = pid
	GameState.power_max_cooldown = float(pdef["cooldown"]) * float(ch["cdr_mult"])
	GameState.power_cooldown = GameState.power_max_cooldown
	AudioManager.play_sfx(str(pdef["sfx"]), 0.04, 0.95)

	match pid:
		"overdrive":
			overdrive_timer = 6.5
			if world and world.has_method("show_toast"):
				world.show_toast("OVERDRIVE ENGAGED (6.5s)!")
		"shield":
			shield_dome_timer = 6.0
			GameState.shield = maxf(GameState.shield, 80.0)
			if world and world.has_method("show_toast"):
				world.show_toast("IRON SHIELD ACTIVE (6s)!")
		"phase_dash":
			phase_dash_timer = PHASE_DASH_DUR
			_invuln = maxf(_invuln, 0.42)
			if world and world.has_method("show_toast"):
				world.show_toast("PHASE DASH!")
		"drone":
			if world and world.has_method("spawn_ally_drone"):
				world.spawn_ally_drone(self, 12.0)
		"med_pulse":
			heal(45.0)
			GameState.shield = minf(75.0, GameState.shield + 15.0)
			med_pulse_vfx_t = 0.65
			if world and world.has_method("trigger_medical_pulse"):
				world.trigger_medical_pulse(global_position + Vector2(0, -40))
	queue_redraw()
	GameState.emit_signal("stats_changed")

func take_damage(amount: float, knock: Vector2 = Vector2(-160, -160)) -> void:
	if is_dead or _invuln > 0.0:
		return
	_invuln = 0.45 if GameState.get_difficulty() == 2 else 0.62
	_flash_timer = 0.16
	var rem := amount
	if GameState.shield > 0.0:
		var absorbed := minf(GameState.shield, rem)
		GameState.shield -= absorbed
		rem -= absorbed
		if GameState.shield <= 0.0:
			shield_dome_timer = 0.0
			AudioManager.play_sfx("sfx_shield_break", 0.05, 0.9)
	GameState.hp = maxf(0.0, GameState.hp - rem)
	velocity += knock * 0.55
	if world and world.has_method("add_shake"):
		world.add_shake(5.5)
	AudioManager.play_sfx("sfx_hit_player", 0.05, 0.9)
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
	overdrive_timer = 0.0
	shield_dome_timer = 0.0
	phase_dash_timer = 0.0
	reset_input_state()
	AudioManager.play_sfx("sfx_death_player", 0.04, 1.0)
	if world and world.has_method("spawn_explosion"):
		world.spawn_explosion(global_position + Vector2(0, -40), 1.35)
	emit_signal("died")

func respawn(at_pos: Vector2) -> void:
	is_dead = false
	global_position = at_pos
	velocity = Vector2.ZERO
	GameState.hp = GameState.max_hp
	_invuln = 2.0
	reset_input_state()
	for entry in _drop_exceptions:
		if is_instance_valid(entry["body"]):
			remove_collision_exception_with(entry["body"])
	_drop_exceptions.clear()
	emit_signal("hp_changed", GameState.hp, GameState.max_hp, GameState.shield)
	GameState.emit_signal("stats_changed")

func _update_animation(delta: float, move_x: float) -> void:
	_anim_time += delta
	_sprite.flip_h = facing < 0
	_sprite.position.x = -facing * _recoil_offset
	var base := char_row * 8
	if _flash_timer > 0.0:
		_sprite.frame = base + 7
	elif not is_on_floor():
		_sprite.frame = base + 4
	elif is_crouching:
		_sprite.frame = base + 5
	elif absf(move_x) > 0.14 or phase_dash_timer > 0.0:
		_sprite.frame = base + 1 + (int(_anim_time * 10.0) % 3)
	elif aim_dir.y < -0.35:
		_sprite.frame = base + 6
	else:
		_sprite.frame = base

func _draw() -> void:
	if shield_dome_timer > 0.0:
		draw_circle(Vector2(0, -44), 52.0, Color(0.18, 0.78, 1.0, 0.18))
		draw_arc(Vector2(0, -44), 52.0, 0.0, TAU, 28, Color(0.35, 0.92, 1.0, 0.85), 3.0)
	if overdrive_timer > 0.0:
		draw_arc(Vector2(0, -44), 48.0, 0.0, TAU, 24, Color(1.0, 0.52, 0.14, 0.72), 2.8)
	if phase_dash_timer > 0.0:
		draw_circle(Vector2(-facing * 24, -44), 26.0, Color(1.0, 0.24, 0.78, 0.28))
	if med_pulse_vfx_t > 0.0:
		var prog := 1.0 - (med_pulse_vfx_t / 0.65)
		var rad := 32.0 + prog * 210.0
		var al := (1.0 - prog) * 0.85
		draw_arc(Vector2(0, -40), rad, 0.0, TAU, 36, Color(0.20, 0.98, 0.52, al), 5.0)
