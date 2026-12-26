class_name GameWorld
extends Node2D
## Main gameplay orchestrator: parallax, weather, pooled bullets/explosions,
## level builder (platforms, crates, barrels, secret walls, checkpoints, waves),
## boss arena lock-in, pause/victory/gameover, and Android lifecycle safety.

const GROUND_Y := 600.0
const PROJ_POOL_SIZE := 96
const EXP_POOL_SIZE := 20

var stage_def: Dictionary = {}
var stage_len: float = 4400.0
var theme: String = "jungle"

var _cam: Camera2D
var _player: PlayerController
var _hud: GameHUD
var _touch: TouchControls
var _boss: BossEntity = null
var _overlay: CanvasLayer = null

var _proj_pool: Array[ProjectileNode] = []
var _proj_idx: int = 0
var _exp_pool: Array[ExplosionVFX] = []
var _exp_idx: int = 0

var _shake_mag: float = 0.0
var _boss_triggered: bool = false
var _boss_arena_left: float = 0.0
var _checkpoint_activated: bool = false
var _checkpoint_beacon: ColorRect = null
var _checkpoint_x: float = 2000.0
var _paused: bool = false
var _stage_finished: bool = false
var _weather_particles: CPUParticles2D = null

func _ready() -> void:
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
	show_toast("STAGE %d: %s" % [GameState.current_stage, str(stage_def["name"])], 2.8)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if not _paused and not _stage_finished:
			toggle_pause()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		toggle_pause()

func _build_parallax() -> void:
	var pb := ParallaxBackground.new()
	add_child(pb)

	var layers := [
		["sky",  0.05, 0.0],
		["mid",  0.22, 0.0],
		["near", 0.48, 0.0],
	]
	for cfg in layers:
		var pl := ParallaxLayer.new()
		pl.motion_scale = Vector2(float(cfg[1]), float(cfg[2]))
		pl.motion_mirroring = Vector2(1280, 0)
		var sp := Sprite2D.new()
		sp.texture = load("res://assets/backgrounds/bg_%s_%s.png" % [theme, str(cfg[0])])
		sp.centered = false
		pl.add_child(sp)
		pb.add_child(pl)

func _build_ground_and_platforms() -> void:
	var gtex := load("res://assets/tiles/ground_%s.png" % theme) as Texture2D

	# Main continuous ground floor across stage length + buffer
	var ground_body := StaticBody2D.new()
	ground_body.collision_layer = 1
	ground_body.collision_mask = 0
	var gcol := CollisionShape2D.new()
	var gsh := RectangleShape2D.new()
	gsh.size = Vector2(stage_len + 800.0, 140.0)
	gcol.shape = gsh
	gcol.position = Vector2((stage_len + 400.0) * 0.5 - 200.0, GROUND_Y + 70.0)
	ground_body.add_child(gcol)
	add_child(ground_body)

	var gvisual := TextureRect.new()
	gvisual.texture = gtex
	gvisual.stretch_mode = TextureRect.STRETCH_TILE
	gvisual.position = Vector2(-200.0, GROUND_Y)
	gvisual.size = Vector2(stage_len + 800.0, 128.0)
	gvisual.z_index = 2
	add_child(gvisual)

	# Elevated one-way tactical platforms
	var plats: Array = stage_def["platforms"]
	for p in plats:
		var px := float(p[0])
		var py := float(p[1])
		var pw := float(p[2])
		var pb := StaticBody2D.new()
		pb.collision_layer = 64 # OneWay
		pb.collision_mask = 0
		var cs := CollisionShape2D.new()
		var rs := RectangleShape2D.new()
		rs.size = Vector2(pw, 26.0)
		cs.shape = rs
		cs.one_way_collision = true
		cs.position = Vector2(px + pw * 0.5, py + 13.0)
		pb.add_child(cs)
		add_child(pb)

		var pt := TextureRect.new()
		pt.texture = gtex
		pt.stretch_mode = TextureRect.STRETCH_TILE
		pt.position = Vector2(px, py)
		pt.size = Vector2(pw, 32.0)
		pt.z_index = 1
		add_child(pt)

	# Right end wall at boss arena
	var rwall := StaticBody2D.new()
	rwall.collision_layer = 1
	var rwcol := CollisionShape2D.new()
	var rwsh := RectangleShape2D.new()
	rwsh.size = Vector2(80, 900)
	rwcol.shape = rwsh
	rwcol.position = Vector2(stage_len + 40, 260)
	rwall.add_child(rwcol)
	add_child(rwall)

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

func _build_weather() -> void:
	var gfx := int(GameState.get_setting("graphics_quality", 2))
	if gfx == 0:
		return # Low quality disables ambient weather particles for max 60 FPS
	var wtype := str(stage_def.get("weather", "spores"))
	var cl := CanvasLayer.new()
	cl.layer = 5
	add_child(cl)
	_weather_particles = CPUParticles2D.new()
	_weather_particles.position = Vector2(640, -20)
	_weather_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_weather_particles.emission_rect_extents = Vector2(760, 20)
	_weather_particles.amount = 36 if gfx == 1 else 68
	_weather_particles.lifetime = 3.2
	_weather_particles.scale_amount_min = 2.0
	_weather_particles.scale_amount_max = 4.5
	match wtype:
		"rain":
			_weather_particles.direction = Vector2(-0.25, 1.0)
			_weather_particles.initial_velocity_min = 420; _weather_particles.initial_velocity_max = 560
			_weather_particles.color = Color(0.55, 0.88, 1.0, 0.48)
		"snow":
			_weather_particles.direction = Vector2(-0.35, 1.0)
			_weather_particles.initial_velocity_min = 95; _weather_particles.initial_velocity_max = 175
			_weather_particles.color = Color(0.9, 0.96, 1.0, 0.72)
		"sand":
			_weather_particles.position = Vector2(1320, 340)
			_weather_particles.emission_rect_extents = Vector2(20, 380)
			_weather_particles.direction = Vector2(-1.0, 0.08)
			_weather_particles.initial_velocity_min = 320; _weather_particles.initial_velocity_max = 480
			_weather_particles.color = Color(0.95, 0.74, 0.42, 0.45)
		"embers":
			_weather_particles.position = Vector2(640, 720)
			_weather_particles.direction = Vector2(0.15, -1.0)
			_weather_particles.initial_velocity_min = 65; _weather_particles.initial_velocity_max = 145
			_weather_particles.color = Color(1.0, 0.45, 0.14, 0.75)
		"stars":
			_weather_particles.position = Vector2(1320, 360)
			_weather_particles.emission_rect_extents = Vector2(20, 360)
			_weather_particles.direction = Vector2(-1.0, 0.0)
			_weather_particles.initial_velocity_min = 60; _weather_particles.initial_velocity_max = 120
			_weather_particles.color = Color(0.75, 0.9, 1.0, 0.6)
		_:
			_weather_particles.position = Vector2(640, 680)
			_weather_particles.direction = Vector2(-0.2, -1.0)
			_weather_particles.initial_velocity_min = 35; _weather_particles.initial_velocity_max = 80
			_weather_particles.color = Color(stage_def["accent"].r, stage_def["accent"].g, stage_def["accent"].b, 0.45)
	cl.add_child(_weather_particles)

func _populate_stage() -> void:
	# Checkpoint beacon visual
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

	# Weapon supply drops
	for wd in stage_def["weapon_drops"]:
		spawn_pickup("weapon:" + str(wd[0]), Vector2(float(wd[1]), GROUND_Y - 58))

	# Secret cracked wall hiding an Intel Relic
	var sec_x := float(stage_def["secret_x"])
	_spawn_destructible("secret_wall", Vector2(sec_x, GROUND_Y), "")
	spawn_pickup("upgrade", Vector2(sec_x + 70, GROUND_Y - 56))

	# Crates & explosive barrels spaced organically through the stage
	var props_x := [420, 840, 1240, 1760, 2260, 2660, 3140, 3620]
	for i in props_x.size():
		var px := float(props_x[i])
		if px > _boss_arena_left - 180:
			continue
		if i % 2 == 0:
			var drops := ["medkit", "grenade", "shield", "surge"]
			_spawn_destructible("crate", Vector2(px, GROUND_Y), drops[i % drops.size()])
		else:
			_spawn_destructible("barrel", Vector2(px, GROUND_Y), "")

	# Enemy waves across the stage up to boss arena
	var pool: Array = stage_def["enemies"]
	var stage_scale := 1.0 + (GameState.current_stage - 1) * 0.14
	var x_cursor := 620.0
	var idx := 0
	while x_cursor < _boss_arena_left - 140.0:
		var etype := str(pool[idx % pool.size()])
		var ey := GROUND_Y - 220.0 if etype == "flyer" else GROUND_Y
		spawn_enemy(etype, Vector2(x_cursor, ey), false, stage_scale)
		if idx % 3 == 1:
			var e2 := str(pool[(idx + 1) % pool.size()])
			var e2y := GROUND_Y - 250.0 if e2 == "flyer" else GROUND_Y
			spawn_enemy(e2, Vector2(x_cursor + 110, e2y), false, stage_scale)
		x_cursor += 285.0
		idx += 1

	# Mid-stage Mini-Boss
	var mb_type := str(stage_def["miniboss_type"])
	var mb_x := float(stage_def["miniboss_x"])
	spawn_enemy(mb_type, Vector2(mb_x, GROUND_Y - 200 if mb_type == "flyer" else GROUND_Y), true, stage_scale)

	# Stage Boss waiting inside boss arena
	_boss = BossEntity.new()
	_boss.setup(stage_def, Vector2(stage_len - 220.0, GROUND_Y - 125.0), _boss_arena_left, self)
	_boss.boss_hp_changed.connect(_on_boss_hp_changed)
	_boss.boss_defeated.connect(_on_boss_defeated)
	add_child(_boss)

	# Bonus pickups inside boss arena edges for fair comeback action
	spawn_pickup("medkit", Vector2(_boss_arena_left + 120, GROUND_Y - 58))
	spawn_pickup("weapon:" + str(stage_def["boss_weapon_reward"]), Vector2(_boss_arena_left + 210, GROUND_Y - 58))

func _spawn_player() -> void:
	_player = PlayerController.new()
	_player.position = Vector2(180.0, GROUND_Y - 40.0)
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
	_cam.position_smoothing_speed = 7.5
	_cam.position = Vector2(0, -180)
	_player.add_child(_cam)

func _process(delta: float) -> void:
	if Input.is_action_just_pressed("pause"):
		toggle_pause()

	if _shake_mag > 0.0:
		_shake_mag = maxf(0.0, _shake_mag - delta * 28.0)
		if bool(GameState.get_setting("screen_shake", true)):
			_cam.offset = Vector2(randf_range(-_shake_mag, _shake_mag), randf_range(-_shake_mag, _shake_mag))
		else:
			_cam.offset = Vector2.ZERO
	elif _cam:
		_cam.offset = Vector2.ZERO

	# Activate checkpoint
	if not _checkpoint_activated and _player and _player.position.x >= _checkpoint_x:
		_checkpoint_activated = true
		GameState.checkpoint_pos = Vector2(_checkpoint_x, GROUND_Y - 40.0)
		GameState.has_checkpoint = true
		_checkpoint_beacon.color = Color(0.15, 1.0, 0.45)
		AudioManager.play_sfx("sfx_checkpoint", 0.02)
		show_toast("CHECKPOINT REACHED!")

	# Lock camera & start Boss battle!
	if not _boss_triggered and _player and _player.position.x >= _boss_arena_left + 120.0:
		_boss_triggered = true
		_cam.limit_left = int(_boss_arena_left)
		if _boss and is_instance_valid(_boss):
			_boss.activate()
			_hud.show_boss_bar(str(stage_def["boss_name"]))
		AudioManager.play_sfx("sfx_boss_warn", 0.02, 0.95)
		AudioManager.play_music("music_boss")
		show_toast("WARNING: %s!" % str(stage_def["boss_name"]), 3.0)

	# Keep player inside boss arena once locked
	if _boss_triggered and _player:
		_player.position.x = clampf(_player.position.x, _boss_arena_left + 32.0, stage_len - 40.0)

func spawn_projectile(cfg: Dictionary) -> void:
	var pr := _proj_pool[_proj_idx]
	_proj_idx = (_proj_idx + 1) % PROJ_POOL_SIZE
	pr.setup(cfg, self)

func spawn_explosion(pos: Vector2, scale_val: float = 1.0) -> void:
	var ex := _exp_pool[_exp_idx]
	_exp_idx = (_exp_idx + 1) % EXP_POOL_SIZE
	ex.trigger(pos, scale_val)

func spawn_hit_spark(pos: Vector2, col: Color) -> void:
	var sp := Sprite2D.new()
	sp.texture = load("res://assets/vfx/spark.png")
	sp.position = pos
	sp.modulate = col.lerp(Color.WHITE, 0.4)
	sp.scale = Vector2(0.9, 0.9)
	sp.z_index = 10
	add_child(sp)
	var tw := create_tween()
	tw.tween_property(sp, "scale", Vector2(0.1, 0.1), 0.12)
	tw.tween_callback(sp.queue_free)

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

func trigger_emp_surge(center: Vector2) -> void:
	clear_enemy_bullets()
	add_shake(15.0)
	spawn_explosion(center, 2.2)
	show_toast("SHADOW SURGE EMP!")
	for grp in ["enemies", "boss"]:
		for e in get_tree().get_nodes_in_group(grp):
			if is_instance_valid(e) and e.has_method("take_damage"):
				if center.distance_to(e.global_position) < 580.0:
					e.take_damage(160.0)

func clear_enemy_bullets() -> void:
	for pr in _proj_pool:
		if pr.active and not pr.friendly:
			pr.deactivate()

func add_shake(mag: float) -> void:
	_shake_mag = maxf(_shake_mag, mag)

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
	await get_tree().create_timer(1.2).timeout
	_show_victory_overlay()

func _on_player_died() -> void:
	if _stage_finished:
		return
	await get_tree().create_timer(1.1).timeout
	if GameState.lives > 1:
		GameState.lives -= 1
		var rp := GameState.checkpoint_pos if GameState.has_checkpoint else Vector2(180.0, GROUND_Y - 40.0)
		if _boss_triggered:
			rp = Vector2(_boss_arena_left + 120.0, GROUND_Y - 40.0)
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
		_show_pause_overlay()
	else:
		_clear_overlay()

func _clear_overlay() -> void:
	if _overlay != null and is_instance_valid(_overlay):
		_overlay.queue_free()
		_overlay = null

func _show_pause_overlay() -> void:
	_clear_overlay()
	_overlay = _make_overlay("PAUSED", [
		["RESUME", Callable(self, "toggle_pause")],
		["RESTART STAGE", Callable(self, "_action_restart_stage")],
		["MAIN MENU", Callable(self, "_action_main_menu")],
	])

func _show_gameover_overlay() -> void:
	_clear_overlay()
	_overlay = _make_overlay("MISSION FAILED — SCORE: %d" % GameState.score, [
		["RETRY STAGE", Callable(self, "_action_retry_stage")],
		["LEVEL SELECT", Callable(self, "_action_level_select")],
		["MAIN MENU", Callable(self, "_action_main_menu")],
	])

func _show_victory_overlay() -> void:
	_clear_overlay()
	var is_final := GameState.current_stage >= 10
	var title := "CAMPAIGN COMPLETE! SCORE: %d" % GameState.score if is_final else "STAGE %d CLEARED! SCORE: %d" % [GameState.current_stage, GameState.score]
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
	GameState.lives = 3
	GameState.prepare_stage(GameState.current_stage)
	get_tree().reload_current_scene()

func _action_next_stage() -> void:
	GameState.prepare_stage(GameState.current_stage + 1)
	get_tree().change_scene_to_file("res://scenes/main/story_briefing.tscn")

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
	cl.add_child(bg)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.offset_left = -220
	box.offset_top = -140
	box.offset_right = 220
	box.offset_bottom = 140
	box.add_theme_constant_override("separation", 14)
	bg.add_child(box)

	var lbl := Label.new()
	lbl.text = title
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 28)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.25))
	box.add_child(lbl)

	for item in buttons:
		var btn := Button.new()
		btn.text = str(item[0])
		btn.custom_minimum_size = Vector2(360, 56)
		btn.add_theme_font_size_override("font_size", 20)
		var cb: Callable = item[1]
		btn.pressed.connect(func():
			AudioManager.play_sfx("sfx_ui_click", 0.03)
			cb.call()
		)
		box.add_child(btn)
	return cl
