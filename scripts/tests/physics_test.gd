extends Node2D
## Dedicated Automated Godot 4.3 Physics Test Suite (runs headlessly in CI & visibly in editor!).
## Tests: Solid floor, solid walls, jump/land, DOWN+JUMP one-way drop-through,
## lower platform landing, collision restoration, enemy containment, bullet wall-blocking.

const FLOOR_Y := 600.0
const LOWER_PLAT_Y := 470.0
const UPPER_PLAT_Y := 370.0
const LEFT_WALL_X := 60.0
const RIGHT_WALL_X := 760.0

var player: PlayerController
var upper_plat: StaticBody2D
var lower_plat: StaticBody2D
var enemy: EnemyUnit
var failures: Array[String] = []
var step: int = 0
var frame_in_step: int = 0

func _ready() -> void:
	print("=== PHYSICS TEST SUITE START ===")
	_build_arena()
	player = PlayerController.new()
	# Spawn left of LowerOneWay (x=240..560) so T1 tests pure open SolidFloor landing!
	player.position = Vector2(150.0, FLOOR_Y - 120.0)
	add_child(player)

	enemy = EnemyUnit.new()
	enemy.setup("rifle", Vector2(260, FLOOR_Y), false, self, 1.0)
	add_child(enemy)

func _build_arena() -> void:
	# 1. Solid Floor (layer 1)
	var floor_b := StaticBody2D.new()
	floor_b.name = "SolidFloor"
	floor_b.collision_layer = 1
	var fc := CollisionShape2D.new()
	var fs := RectangleShape2D.new()
	fs.size = Vector2(1200, 200)
	fc.shape = fs
	fc.position = Vector2(400, FLOOR_Y + 100.0)
	floor_b.add_child(fc)
	add_child(floor_b)

	# 2. Solid Left & Right Walls (layer 1)
	for wx in [LEFT_WALL_X - 40.0, RIGHT_WALL_X + 40.0]:
		var w := StaticBody2D.new()
		w.name = "SolidWall_%d" % int(wx)
		w.collision_layer = 1
		var wc := CollisionShape2D.new()
		var ws := RectangleShape2D.new()
		ws.size = Vector2(80, 900)
		wc.shape = ws
		wc.position = Vector2(wx, 250)
		w.add_child(wc)
		add_child(w)

	# 3. Upper One-Way Platform (layer 64)
	upper_plat = _make_one_way("UpperOneWay", 240.0, UPPER_PLAT_Y, 320.0)
	# 4. Lower One-Way Platform (layer 64)
	lower_plat = _make_one_way("LowerOneWay", 240.0, LOWER_PLAT_Y, 320.0)

func _make_one_way(pname: String, px: float, py: float, pw: float) -> StaticBody2D:
	var b := StaticBody2D.new()
	b.name = pname
	b.collision_layer = 64
	b.collision_mask = 0
	b.set_meta("is_one_way", true)
	b.set_meta("bottom_y", py + 32.0)
	var cs := CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = Vector2(pw, 32.0)
	cs.shape = rs
	cs.one_way_collision = true
	cs.one_way_collision_margin = 12.0
	cs.position = Vector2(px + pw * 0.5, py + 16.0)
	b.add_child(cs)
	add_child(b)
	return b

func _check(cond: bool, msg: String) -> void:
	if cond:
		print("[PASS] ", msg)
	else:
		printerr("[FAIL] ", msg, " | DBG=", player.get_debug_info())
		failures.append(msg)

func _physics_process(_delta: float) -> void:
	frame_in_step += 1

	match step:
		0: # Fall & land solidly on floor
			if frame_in_step >= 55:
				_check(player.is_on_floor(), "T1: Player lands on solid floor")
				_check(absf(player.global_position.y - FLOOR_Y) < 4.0, "T1b: Solid floor Y=%.1f matches %.1f" % [player.global_position.y, FLOOR_Y])
				_check(enemy.is_on_floor() and absf(enemy.global_position.y - FLOOR_Y) < 6.0, "T1c: Enemy stands solidly on floor (y=%.1f)" % enemy.global_position.y)
				# Try DOWN+JUMP on solid floor — MUST NOT drop through!
				player.touch_move = Vector2(0.0, 1.0)
				player.touch_jump_pressed = true
				_next()

		1: # Verify solid floor cannot be dropped through
			if frame_in_step >= 25:
				_check(player.global_position.y <= FLOOR_Y + 2.0, "T2: Solid floor blocked DOWN+JUMP (y=%.1f)" % player.global_position.y)
				player.touch_move = Vector2(1.0, 0.0) # Sprint right into solid wall
				_next()

		2: # Verify solid right wall blocks player
			if frame_in_step >= 120:
				_check(player.global_position.x <= RIGHT_WALL_X - 10.0, "T3: Solid right wall blocked player (x=%.1f <= %.1f)" % [player.global_position.x, RIGHT_WALL_X])
				player.touch_move = Vector2(-1.0, 0.0) # Sprint left into solid left wall
				_next()

		3: # Verify solid left wall blocks player
			if frame_in_step >= 160:
				_check(player.global_position.x >= LEFT_WALL_X + 10.0, "T4: Solid left wall blocked player (x=%.1f >= %.1f)" % [player.global_position.x, LEFT_WALL_X])
				# Move player cleanly above upper one-way platform for drop-through test
				player.touch_move = Vector2.ZERO
				player.velocity = Vector2.ZERO
				player.global_position = Vector2(400.0, UPPER_PLAT_Y - 40.0)
				_next()

		4: # Land solidly on upper one-way platform
			if frame_in_step >= 45:
				var d := player.get_debug_info()
				_check(bool(d["on_floor"]), "T5: Player stands on upper one-way platform")
				_check(absf(player.global_position.y - UPPER_PLAT_Y) < 4.0, "T5b: Upper platform Y=%.1f matches %.1f" % [player.global_position.y, UPPER_PLAT_Y])
				_check(str(d["platform"]) == "UpperOneWay", "T5c: Detected platform='%s' == UpperOneWay" % str(d["platform"]))
				# Now trigger angled thumb DOWN + JUMP! (y = 0.72, x = 0.25)
				player.touch_move = Vector2(0.25, 0.72)
				player.touch_jump_pressed = true
				_next()

		5: # Verify player dropped through upper platform AND landed on lower platform!
			if frame_in_step == 20:
				var d := player.get_debug_info()
				_check(player.global_position.y > UPPER_PLAT_Y + 20.0, "T6a: Passed downward through upper platform (y=%.1f > %.1f)" % [player.global_position.y, UPPER_PLAT_Y])
				print("[INFO] Mid-drop DBG=", d)
				player.touch_move = Vector2.ZERO
			if frame_in_step >= 65:
				var d2 := player.get_debug_info()
				_check(bool(d2["on_floor"]) and absf(player.global_position.y - LOWER_PLAT_Y) < 4.0, "T6b: Landed on LOWER one-way platform (y=%.1f, plat=%s)" % [player.global_position.y, str(d2["platform"])])
				_check(not bool(d2["dropping"]), "T6c: Drop-through exception cleanly restored after clearing")
				# Test diagonal JUMP straight up through UpperOneWay and land back on it
				player.touch_jump_pressed = true
				_next()

		6: # Verify collision with UpperOneWay works again after dropping!
			if frame_in_step >= 55:
				var d := player.get_debug_info()
				_check(bool(d["on_floor"]) and absf(player.global_position.y - UPPER_PLAT_Y) < 5.0, "T7: Upper platform collision RESTORED after jump back up (y=%.1f)" % player.global_position.y)
				# Test bullet wall raycast blocking (solid wall layer 1)
				var space := get_world_2d().direct_space_state
				var q := PhysicsRayQueryParameters2D.create(Vector2(620, 520), Vector2(900, 520), 1 | 128)
				var hit := space.intersect_ray(q)
				_check(not hit.is_empty() and float(hit["position"].x) <= RIGHT_WALL_X + 2.0, "T8: Bullet raycast blocked by solid right wall")
				# Test Phase Dash into solid wall (must NEVER pass through!)
				player.facing = 1
				player.global_position = Vector2(RIGHT_WALL_X - 40.0, FLOOR_Y)
				player.velocity = Vector2.ZERO
				player.phase_dash_timer = 0.24
				_next()

		7: # Verify Phase Dash respects solid wall
			if frame_in_step >= 25:
				_check(player.global_position.x <= RIGHT_WALL_X - 10.0, "T9: Phase Dash blocked by solid right wall (x=%.1f <= %.1f)" % [player.global_position.x, RIGHT_WALL_X])
				_finish()

func _next() -> void:
	step += 1
	frame_in_step = 0

func _finish() -> void:
	print("=== PHYSICS TEST SUMMARY: %d FAILURES ===" % failures.size())
	if failures.is_empty():
		print("ALL_PHYSICS_TESTS_PASSED")
		get_tree().quit(0)
	else:
		for f in failures:
			printerr("FAILURE: ", f)
		get_tree().quit(1)
