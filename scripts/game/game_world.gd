class_name GameWorld
extends Node2D
## v2.1 GameWorld:
## - Fixed Android screen OFF/ON freeze bug (explicit pause/resume + input/audio/viewport recovery)
## - Strict physics containment (real StaticBody2D walls + Boss Arena Gate + per-platform drop metadata)
## - Zero orphaned await timers (delta-driven respawn & victory timers)
## - 5 exclusive superpowers (incl. Medical Pulse, Phase Dash, Combat Drone, Iron Shield, Overdrive)

const GROUND_Y := 600.0
const PROJ_POOL_SIZE := 160
const EXP_POOL_SIZE := 20
const SPARK_POOL_SIZE := 24
const DMG_POOL_SIZE := 16

var stage_def: Dictionary = {}
var stage_len: float = 4400.0
var theme: String = "jungle"

var _cam: Camera2D
var _player: PlayerController
var _hud: GameHUD
var _touch: TouchControls
var _boss: BossEntity = null
var _boss_gate_col: CollisionShape2D = null
var _overlay: CanvasLayer = null

var _proj_pool: Array[ProjectileNode] = []
var _proj_idx: int = 0
var _exp_pool: Array[ExplosionVFX] = []
var _exp_idx: int = 0
var _spark_pool: Array[Sprite2D] = []
var _spark_timers: Array[float] = []
var _spark_idx: int = 0
var _dmg_pool: Array[Label] = []
var _dmg_timers: Array[float] = []
var _dmg_idx: int = 0

var _shake_mag: float = 0.0
var _boss_triggered: bool = false
var _boss_arena_left: float = 0.0
var _checkpoint_activated: bool = false
var _checkpoint_beacon: ColorRect = null
var _checkpoint_x: float = 2000.0
var _paused: bool = false
var _stage_finished: bool = false
var _pending_respawn_t: float = 0.0
var _pending_victory_t: float = 0.0

func _ready() -> void:
	Engine.time_scale = 1.0
	stage_def = LevelDB.get_stage(GameState.current_stage)
	stage_len = float(stage_def["length"])
	theme = str(stage_def["theme"])
	_checkpoint_x = float(stage_def["checkpoint_x"])
	_boss_arena_left = stage_len - 1180.0

	_build_parallax()
	_build_ground_and_platforms()
	_build_pools()
	_build_weather()
	_populate_stage()
	_spawn_player()

	_hud = GameHUD.new()
	add_child(_hud)

	_touch = TouchControls.new()
	_touch.player = _player
	_touch.pause_pressed.connect(toggle_pause)
	add_child(_touch)

	AudioManager.play_music(str(stage_def["music"]))
	show_toast("STAGE %d/20: %s" % [GameState.current_stage, str(stage_def["name"])], 2.8)

func _notification(what: int) -> void:
	if _stage_finished:
		return
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_CLOSE_REQUEST:
			_handle_app_suspend()
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			_handle_app_resume()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			toggle_pause()

func _handle_app_suspend() -> void:
	SaveSystem.save_game()
	if _touch != null:
		_touch.reset_all_touches()
	elif _player != null:
		_player.reset_input_state()
	AudioManager.set_app_suspended(true)
	if not _paused:
		_paused = true
		get_tree().paused = true
		_show_pause_overlay("GAME PAUSED — TAP RESUME")

func _handle_app_resume() -> void:
	Engine.time_scale = 1.0
	AudioManager.set_app_suspended(false)
	if _touch != null:
		_touch.reset_all_touches()
		_touch.apply_layout()
	elif _player != null:
		_player.reset_input_state()
	queue_redraw()
	if _paused and _overlay == null:
		_show_pause_overlay("WELCOME BACK — TAP RESUME")

func _build_parallax() -> void:
	var pb := ParallaxBackground.new()
	add_child(pb)
	var layers := [["sky", 0.04, 0.0], ["mid", 0.20, 0.0], ["near", 0.44, 0.0]]
	for cfg in layers:
		var pl := ParallaxLayer.new()
		pl.motion_scale = Vector2(float(cfg[1]), float(cfg[2]))
		pl.motion_mirroring = Vector2(2560, 0)
		var tex := load("res://assets/backgrounds/bg_%s_%s.png" % [theme, str(cfg[0])]) as Texture2D
		for i in 2:
			var sp := Sprite2D.new()
			sp.texture = tex
			sp.centered = false
			sp.position = Vector2(i * 1280.0, 0.0)
			pl.add_child(sp)
		pb.add_child(pl)

func _build_ground_and_platforms() -> void:
	var gtex := load("res://assets/tiles/ground_%s.png" % theme) as Texture2D

	var ground_body := StaticBody2D.new()
	ground_body.collision_layer = 1
	ground_body.collision_mask = 0
	var gcol := CollisionShape2D.new()
	var gsh := RectangleShape2D.new()
	gsh.size = Vector2(stage_len + 1800.0, 260.0)
	gcol.shape = gsh
	gcol.position = Vector2(stage_len * 0.5, GROUND_Y + 130.0)
	ground_body.add_child(gcol)
	add_child(ground_body)

	var gvisual := TextureRect.new()
	gvisual.texture = gtex
	gvisual.stretch_mode = TextureRect.STRETCH_TILE
	gvisual.position = Vector2(-700.0, GROUND_Y)
	gvisual.size = Vector2(stage_len + 1800.0, 128.0)
	gvisual.z_index = 2
	add_child(gvisual)

	# Elevated one-way platforms: FIXED 128px TextureRect stretch bug!
	# Uses AtlasTexture cropped to exact 256x32 top ledge matching the 32px collider.
	var plat_tex := AtlasTexture.new()
	plat_tex.atlas = gtex
	plat_tex.region = Rect2(0, 0, 256, 32)
	var plats: Array = stage_def["platforms"]
	for i in plats.size():
		var p: Array = plats[i]
		var px := float(p[0])
		var py := float(p[1])
		var pw := float(p[2])
		var pb := StaticBody2D.new()
		pb.name = "OneWayPlat_%d_Y%d" % [i, int(py)]
		pb.collision_layer = 64 # OneWay
		pb.collision_mask = 0
		pb.set_meta("is_one_way", true)
		pb.set_meta("bottom_y", py + 32.0)
		var cs := CollisionShape2D.new()
		var rs := RectangleShape2D.new()
		rs.size = Vector2(pw, 32.0)
		cs.shape = rs
		cs.one_way_collision = true
		cs.one_way_collision_margin = 12.0
		cs.position = Vector2(px + pw * 0.5, py + 16.0)
		pb.add_child(cs)
		add_child(pb)

		var pt := TextureRect.new()
		pt.texture = plat_tex
		pt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pt.stretch_mode = TextureRect.STRETCH_TILE
		pt.clip_contents = true
		pt.position = Vector2(px, py)
		pt.size = Vector2(pw, 32.0)
		pt.z_index = 1
		add_child(pt)

	# Real solid left & right stage walls
	for wx in [-40.0, stage_len + 40.0]:
		var wall := StaticBody2D.new()
		wall.collision_layer = 1
		var wcol := CollisionShape2D.new()
		var wsh := RectangleShape2D.new()
		wsh.size = Vector2(80, 1000)
		wcol.shape = wsh
		wcol.position = Vector2(wx, 240)
		wall.add_child(wcol)
		add_child(wall)

	# Real StaticBody2D Boss Arena Left Gate (disabled until boss fight starts!)
	var gate := StaticBody2D.new()
	gate.collision_layer = 1
	_boss_gate_col = CollisionShape2D.new()
	var g_sh := RectangleShape2D.new()
	g_sh.size = Vector2(36, 900)
	_boss_gate_col.shape = g_sh
	_boss_gate_col.position = Vector2(_boss_arena_left - 18.0, 260.0)
	_boss_gate_col.disabled = true
	gate.add_child(_boss_gate_col)
	add_child(gate)

func _build_pools() -> void:
	for i in PROJ_POOL_SIZE:
		var pr := ProjectileNode.new()
		pr.visible = false
		pr.z_index = 8
		add_child(pr)
		_proj_pool.append(pr)

	for i in EXP_POOL_SIZE:
		var ex := ExplosionVFX.new()
		add_child(ex)
		_exp_pool.append(ex)

	var spark_tex := load("res://assets/vfx/spark.png") as Texture2D
	for i in SPARK_POOL_SIZE:
		var sp := Sprite2D.new()
		sp.texture = spark_tex
		sp.visible = false
		sp.z_index = 10
		add_child(sp)
		_spark_pool.append(sp)
		_spark_timers.append(0.0)

	# Pooled floating damage numbers (instant visual hit confirmation, zero GC spikes!)
	for i in DMG_POOL_SIZE:
		var dl := Label.new()
		dl.visible = false
		dl.z_index = 15
		dl.add_theme_font_size_override("font_size", 16)
		dl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
		dl.add_theme_constant_override("shadow_offset_x", 1)
		dl.add_theme_constant_override("shadow_offset_y", 1)
		add_child(dl)
		_dmg_pool.append(dl)
		_dmg_timers.append(0.0)

func _build_weather() -> void:
	var gfx := int(GameState.get_setting("graphics_quality", 2))
	if gfx == 0:
		return
	var wtype := str(stage_def.get("weather", "spores"))
	var cl := CanvasLayer.new()
	cl.layer = 5
	add_child(cl)
	var wp := CPUParticles2D.new()
	wp.position = Vector2(640, -20)
	wp.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	wp.emission_rect_extents = Vector2(900, 20)
	wp.amount = 32 if gfx == 1 else 58
	wp.lifetime = 3.2
	wp.scale_amount_min = 2.0
	wp.scale_amount_max = 4.2
	match wtype:
		"rain":
			wp.direction = Vector2(-0.25, 1.0); wp.initial_velocity_min = 420; wp.initial_velocity_max = 560
			wp.color = Color(0.55, 0.88, 1.0, 0.44)
		"snow":
			wp.direction = Vector2(-0.35, 1.0); wp.initial_velocity_min = 95; wp.initial_velocity_max = 175
			wp.color = Color(0.9, 0.96, 1.0, 0.68)
		"sand":
			wp.position = Vector2(1480, 340); wp.emission_rect_extents = Vector2(20, 380)
			wp.direction = Vector2(-1.0, 0.08); wp.initial_velocity_min = 320; wp.initial_velocity_max = 480
			wp.color = Color(0.95, 0.74, 0.42, 0.42)
		"embers":
			wp.position = Vector2(640, 720); wp.direction = Vector2(0.15, -1.0)
			wp.initial_velocity_min = 65; wp.initial_velocity_max = 140
			wp.color = Color(1.0, 0.45, 0.14, 0.70)
		"stars":
			wp.position = Vector2(1480, 360); wp.emission_rect_extents = Vector2(20, 360)
			wp.direction = Vector2(-1.0, 0.0); wp.initial_velocity_min = 60; wp.initial_velocity_max = 120
			wp.color = Color(0.75, 0.9, 1.0, 0.56)
		_:
			wp.position = Vector2(640, 680); wp.direction = Vector2(-0.2, -1.0)
			wp.initial_velocity_min = 35; wp.initial_velocity_max = 80
			wp.color = Color(stage_def["accent"].r, stage_def["accent"].g, stage_def["accent"].b, 0.42)
	cl.add_child(wp)

func _populate_stage() -> void:
	var pole := ColorRect.new()
	pole.position = Vector2(_checkpoint_x - 5, GROUND_Y - 110)
	pole.size = Vector2(10, 110)
	pole.color = Color(0.28, 0.34, 0.42)
	add_child(pole)
	_checkpoint_beacon = ColorRect.new()
	_checkpoint_beacon.position = Vector2(_checkpoint_x - 14, GROUND_Y - 126)
	_checkpoint_beacon.size = Vector2(28, 22)
	_checkpoint_beacon.color = Color(1.0, 0.3, 0.2)
	add_child(_checkpoint_beacon)

	for wd in stage_def["weapon_drops"]:
		spawn_pickup("weapon:" + str(wd[0]), Vector2(float(wd[1]), GROUND_Y - 58))

	var sec_x := float(stage_def["secret_x"])
	_spawn_destructible("secret_wall", Vector2(sec_x, GROUND_Y), "")
	spawn_pickup("upgrade", Vector2(sec_x + 70, GROUND_Y - 56))

	var props_x := [460, 880, 1280, 1800, 2260, 2700, 3160, 3620]
	for i in props_x.size():
		var px := float(props_x[i])
		if px > _boss_arena_left - 200:
			continue
		if i % 2 == 0:
			var drops := ["medkit", "grenade", "shield", "upgrade"]
			_spawn_destructible("crate", Vector2(px, GROUND_Y), drops[i % drops.size()])
		else:
			_spawn_destructible("barrel", Vector2(px, GROUND_Y), "")

	var pool: Array = stage_def["enemies"]
	var stage_scale := 1.0 + (GameState.current_stage - 1) * 0.11
	var extra := GameState.get_extra_wave_enemies()
	var x_cursor := 650.0
	var idx := 0
	while x_cursor < _boss_arena_left - 160.0:
		var etype := str(pool[idx % pool.size()])
		var ey := GROUND_Y - 220.0 if etype == "tactical" else GROUND_Y
		spawn_enemy(etype, Vector2(x_cursor, ey), false, stage_scale)
		# NORMAL adds +1 reinforcement, HARD adds +2 reinforcements per zone!
		for ex in extra:
			var ex_x := x_cursor + 95.0 * (ex + 1)
			if ex_x < _boss_arena_left - 160.0:
				var e2 := str(pool[(idx + ex + 1) % pool.size()])
				var e2y := GROUND_Y - 245.0 if e2 == "tactical" else GROUND_Y
				spawn_enemy(e2, Vector2(ex_x, e2y), false, stage_scale)
		if idx % 3 == 1 and extra == 0 and x_cursor + 120.0 < _boss_arena_left - 160.0:
			var e3 := str(pool[(idx + 1) % pool.size()])
			spawn_enemy(e3, Vector2(x_cursor + 120.0, GROUND_Y - 250.0 if e3 == "tactical" else GROUND_Y), false, stage_scale)
		x_cursor += (245.0 if extra >= 2 else (275.0 if extra == 1 else 305.0))
		idx += 1

	var mb_type := str(stage_def["miniboss_type"])
	var mb_x := float(stage_def["miniboss_x"])
	spawn_enemy(mb_type, Vector2(mb_x, GROUND_Y - 200 if mb_type == "tactical" else GROUND_Y), true, stage_scale)

	_boss = BossEntity.new()
	_boss.setup(stage_def, Vector2(stage_len - 220.0, GROUND_Y - 125.0), _boss_arena_left, self)
	_boss.boss_hp_changed.connect(_on_boss_hp_changed)
	_boss.boss_defeated.connect(_on_boss_defeated)
	add_child(_boss)

	spawn_pickup("medkit", Vector2(_boss_arena_left + 120, GROUND_Y - 58))
	spawn_pickup("weapon:" + str(stage_def["boss_weapon_reward"]), Vector2(_boss_arena_left + 210, GROUND_Y - 58))

func _spawn_player() -> void:
	_player = PlayerController.new()
	_player.position = Vector2(180.0, GROUND_Y - 6.0)
	_player.z_index = 5 # Always renders crisply ABOVE ground/platform trim!
	_player.low_gravity = (theme == "station")
	_player.world = self
	_player.died.connect(_on_player_died)
	add_child(_player)

	_cam = Camera2D.new()
	_cam.limit_left = 0
	_cam.limit_right = int(stage_len)
	_cam.limit_top = 0
	_cam.limit_bottom = 720
	_cam.position_smoothing_enabled = true
	_cam.position_smoothing_speed = 7.0
	_cam.position = Vector2(0, -180)
	_player.add_child(_cam)

func _process(delta: float) -> void:
	if Input.is_action_just_pressed("pause"):
		toggle_pause()

	# Delta-driven respawn & victory timers (zero orphaned await timers on Android pause/resume!)
	if _pending_respawn_t > 0.0:
		_pending_respawn_t -= delta
		if _pending_respawn_t <= 0.0:
			_execute_respawn_or_gameover()
	if _pending_victory_t > 0.0:
		_pending_victory_t -= delta
		if _pending_victory_t <= 0.0:
			_show_victory_overlay()

	for i in SPARK_POOL_SIZE:
		if _spark_timers[i] > 0.0:
			_spark_timers[i] -= delta
			var s := clampf(_spark_timers[i] / 0.11, 0.0, 1.0)
			_spark_pool[i].scale = Vector2(s, s)
			if _spark_timers[i] <= 0.0:
				_spark_pool[i].visible = false

	for i in DMG_POOL_SIZE:
		if _dmg_timers[i] > 0.0:
			_dmg_timers[i] -= delta
			_dmg_pool[i].position.y -= 52.0 * delta
			_dmg_pool[i].modulate.a = clampf(_dmg_timers[i] / 0.55, 0.0, 1.0)
			if _dmg_timers[i] <= 0.0:
				_dmg_pool[i].visible = false

	if _shake_mag > 0.0:
		_shake_mag = maxf(0.0, _shake_mag - delta * 26.0)
		if bool(GameState.get_setting("screen_shake", true)):
			var sh := minf(_shake_mag, 7.0)
			_cam.offset = Vector2(randf_range(-sh, sh), randf_range(-sh, sh))
		else:
			_cam.offset = Vector2.ZERO
	elif _cam:
		_cam.offset = Vector2.ZERO

	if not _checkpoint_activated and _player and _player.position.x >= _checkpoint_x:
		_checkpoint_activated = true
		GameState.checkpoint_pos = Vector2(_checkpoint_x, GROUND_Y - 6.0)
		GameState.has_checkpoint = true
		_checkpoint_beacon.color = Color(0.15, 1.0, 0.45)
		AudioManager.play_sfx("sfx_checkpoint", 0.02)
		SaveSystem.save_game()
		show_toast("CHECKPOINT REACHED!")

	if not _boss_triggered and _player and _player.position.x >= _boss_arena_left + 140.0:
		_boss_triggered = true
		if _boss_gate_col != null:
			_boss_gate_col.set_deferred("disabled", false)
		_cam.limit_left = int(_boss_arena_left)
		if _boss and is_instance_valid(_boss):
			_boss.activate()
			_hud.show_boss_bar(str(stage_def["boss_name"]))
		AudioManager.play_sfx("sfx_boss_warn", 0.02, 0.9)
		AudioManager.play_music("music_boss")
		show_toast("BOSS: %s!" % str(stage_def["boss_name"]), 3.0)

func spawn_projectile(cfg: Dictionary) -> void:
	# Find the first INACTIVE slot so flying bullets are NEVER overwritten mid-air!
	for step in PROJ_POOL_SIZE:
		var idx := (_proj_idx + step) % PROJ_POOL_SIZE
		if not _proj_pool[idx].active:
			_proj_idx = (idx + 1) % PROJ_POOL_SIZE
			_proj_pool[idx].setup(cfg, self)
			return
	# Fallback only if all 160 simultaneous bullets are active
	var pr := _proj_pool[_proj_idx]
	_proj_idx = (_proj_idx + 1) % PROJ_POOL_SIZE
	pr.setup(cfg, self)

func spawn_explosion(pos: Vector2, scale_val: float = 1.0) -> void:
	var ex := _exp_pool[_exp_idx]
	_exp_idx = (_exp_idx + 1) % EXP_POOL_SIZE
	ex.trigger(pos, scale_val)

func spawn_hit_spark(pos: Vector2, col: Color) -> void:
	var sp := _spark_pool[_spark_idx]
	sp.position = pos
	sp.modulate = Color(clampf(col.r, 0.2, 1.0), clampf(col.g, 0.2, 1.0), clampf(col.b, 0.2, 1.0), 0.95)
	sp.scale = Vector2(0.85, 0.85)
	sp.visible = true
	_spark_timers[_spark_idx] = 0.11
	_spark_idx = (_spark_idx + 1) % SPARK_POOL_SIZE

func spawn_damage_number(pos: Vector2, amount: float, col: Color = Color(1.0, 0.92, 0.35)) -> void:
	var dl := _dmg_pool[_dmg_idx]
	dl.text = str(int(round(amount)))
	dl.position = pos + Vector2(randf_range(-12.0, 12.0), -18.0)
	dl.add_theme_color_override("font_color", col)
	dl.modulate.a = 1.0
	dl.visible = true
	_dmg_timers[_dmg_idx] = 0.55
	_dmg_idx = (_dmg_idx + 1) % DMG_POOL_SIZE

func spawn_enemy(etype: String, pos: Vector2, is_mb: bool = false, stage_scale: float = 1.0) -> void:
	var e := EnemyUnit.new()
	e.setup(etype, pos, is_mb, self, stage_scale)
	add_child(e)

func spawn_pickup(kind: String, pos: Vector2) -> void:
	var pk := PickupItem.new()
	pk.setup(kind, pos, self)
	add_child(pk)

func _spawn_destructible(kind: String, pos: Vector2, drop: String) -> void:
	var d := DestructibleProp.new()
	d.setup(kind, theme, pos, drop, self)
	add_child(d)

func trigger_medical_pulse(center: Vector2) -> void:
	show_toast("MEDICAL PULSE (+45 HP, +15 SHIELD)!")
	for pr in _proj_pool:
		if pr.active and not pr.friendly and center.distance_to(pr.global_position) < 260.0:
			pr.deactivate()

func spawn_ally_drone(player: Node2D, duration: float) -> void:
	var drone := AllyDrone.new()
	drone.global_position = player.global_position + Vector2(0, -110)
	drone.setup(player, self, duration)
	add_child(drone)
	show_toast("COMBAT DRONE DEPLOYED!")

func clear_enemy_bullets() -> void:
	for pr in _proj_pool:
		if pr.active and not pr.friendly:
			pr.deactivate()

func add_shake(mag: float) -> void:
	_shake_mag = maxf(_shake_mag, minf(mag, 8.0))

func show_toast(msg: String, dur: float = 2.4) -> void:
	if _hud:
		_hud.show_toast(msg, dur)

func _on_boss_hp_changed(hp: float, max_hp: float, phase: int) -> void:
	if _hud:
		_hud.update_boss_bar(hp, max_hp, phase)

func _on_boss_defeated(_pos: Vector2) -> void:
	if _stage_finished:
		return
	_stage_finished = true
	_hud.hide_boss_bar()
	GameState.complete_current_stage()
	AudioManager.play_music("music_victory")
	_pending_victory_t = 1.2

func _on_player_died() -> void:
	if _stage_finished:
		return
	_pending_respawn_t = 1.1

func _execute_respawn_or_gameover() -> void:
	if _stage_finished:
		return
	if GameState.lives > 1:
		GameState.lives -= 1
		var rp := GameState.checkpoint_pos if GameState.has_checkpoint else Vector2(180.0, GROUND_Y - 6.0)
		if _boss_triggered:
			rp = Vector2(_boss_arena_left + 120.0, GROUND_Y - 6.0)
		_player.respawn(rp)
		show_toast("REDEPLOYING... %d LIVES LEFT" % GameState.lives)
	else:
		_stage_finished = true
		AudioManager.stop_music()
		AudioManager.play_sfx("sfx_gameover", 0.0, 1.0)
		_show_gameover_overlay()

func toggle_pause() -> void:
	if _stage_finished:
		return
	_paused = not _paused
	get_tree().paused = _paused
	if _paused:
		if _touch != null:
			_touch.reset_all_touches()
		_show_pause_overlay("PAUSED")
	else:
		Engine.time_scale = 1.0
		if _touch != null:
			_touch.reset_all_touches()
		_clear_overlay()

func _clear_overlay() -> void:
	if _overlay != null and is_instance_valid(_overlay):
		_overlay.queue_free()
		_overlay = null

func _show_pause_overlay(title: String = "PAUSED") -> void:
	_clear_overlay()
	_overlay = _make_overlay(title, [
		["RESUME", Callable(self, "toggle_pause")],
		["RESTART STAGE", Callable(self, "_action_restart_stage")],
		["CHARACTER SELECT", Callable(self, "_action_char_select")],
		["MAIN MENU", Callable(self, "_action_main_menu")],
	])

func _show_gameover_overlay() -> void:
	_clear_overlay()
	_overlay = _make_overlay("MISSION FAILED — SCORE: %d" % GameState.score, [
		["RETRY STAGE", Callable(self, "_action_retry_stage")],
		["CHARACTER SELECT", Callable(self, "_action_char_select")],
		["LEVEL SELECT", Callable(self, "_action_level_select")],
		["MAIN MENU", Callable(self, "_action_main_menu")],
	])

func _show_victory_overlay() -> void:
	_clear_overlay()
	var is_final := GameState.current_stage >= LevelDB.get_stage_count()
	var title := "ALL 20 STAGES CLEARED! SCORE: %d" % GameState.score if is_final else "STAGE %d/20 CLEARED! SCORE: %d" % [GameState.current_stage, GameState.score]
	var btns: Array = []
	if not is_final:
		btns.append(["NEXT STAGE", Callable(self, "_action_next_stage")])
	btns.append(["LEVEL SELECT", Callable(self, "_action_level_select")])
	btns.append(["MAIN MENU", Callable(self, "_action_main_menu")])
	_overlay = _make_overlay(title, btns)

func _action_restart_stage() -> void:
	get_tree().paused = false
	GameState.prepare_stage(GameState.current_stage)
	get_tree().reload_current_scene()

func _action_retry_stage() -> void:
	GameState.lives = GameState.DIFFICULTY_LIVES[GameState.get_difficulty()]
	GameState.prepare_stage(GameState.current_stage)
	get_tree().reload_current_scene()

func _action_next_stage() -> void:
	GameState.prepare_stage(GameState.current_stage + 1)
	get_tree().change_scene_to_file("res://scenes/main/story_briefing.tscn")

func _action_char_select() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/main/character_select.tscn")

func _action_level_select() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/main/level_select.tscn")

func _action_main_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")

func _make_overlay(title: String, buttons: Array) -> CanvasLayer:
	var cl := CanvasLayer.new()
	cl.layer = 40
	cl.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(cl)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.03, 0.06, 0.78)
	bg.theme = UITheme.theme
	cl.add_child(bg)

	var card := Panel.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -240; card.offset_top = -188; card.offset_right = 240; card.offset_bottom = 188
	card.add_theme_stylebox_override("panel", UITheme.make_card(Color(0.05, 0.07, 0.13, 0.95), Color(0.0, 0.86, 1.0, 0.75), 14, 2))
	bg.add_child(card)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 30; box.offset_top = 26; box.offset_right = -30; box.offset_bottom = -24
	box.add_theme_constant_override("separation", 12)
	card.add_child(box)

	var lbl := Label.new()
	lbl.text = title
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 23)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.25))
	box.add_child(lbl)

	for i in buttons.size():
		var item: Array = buttons[i]
		var btn := Button.new()
		btn.text = str(item[0])
		btn.custom_minimum_size = Vector2(380, 50)
		btn.add_theme_font_size_override("font_size", 18)
		if i == 0:
			UITheme.style_primary_button(btn, Color(0.95, 0.24, 0.18))
		var cb: Callable = item[1]
		btn.pressed.connect(func():
			AudioManager.play_sfx("sfx_ui_click", 0.03)
			cb.call()
		)
		box.add_child(btn)
	return cl
