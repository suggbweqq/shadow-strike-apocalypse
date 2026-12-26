class_name ProjectileNode
extends Node2D
## Pooled projectile with swept segment collision + solid obstacle raycast blocking.
## Bullets CANNOT tunnel through targets or damage enemies behind solid walls/cover.

var vel: Vector2 = Vector2.ZERO
var damage: float = 10.0
var friendly: bool = true
var kind: String = "assault"
var color: Color = Color.CYAN
var radius: float = 8.0
var life: float = 1.0
var pierce: bool = false
var splash: float = 0.0
var homing: bool = false
var bounce: bool = false
var gravity: float = 0.0
var active: bool = false
var _hit_ids: Dictionary = {}
var _prev_pos: Vector2 = Vector2.ZERO
var world: Node = null

func setup(cfg: Dictionary, w: Node) -> void:
	world = w
	position = cfg.get("pos", Vector2.ZERO)
	_prev_pos = position
	vel = cfg.get("vel", Vector2.RIGHT * 600.0)
	damage = float(cfg.get("damage", 10.0))
	friendly = bool(cfg.get("friendly", true))
	kind = str(cfg.get("kind", "assault"))
	color = cfg.get("color", Color.WHITE)
	radius = float(cfg.get("radius", 8.0))
	life = float(cfg.get("life", 1.2))
	pierce = bool(cfg.get("pierce", false))
	splash = float(cfg.get("splash", 0.0))
	homing = bool(cfg.get("homing", false))
	bounce = bool(cfg.get("bounce", false))
	gravity = float(cfg.get("gravity", 0.0))
	_hit_ids.clear()
	active = true
	visible = true
	rotation = vel.angle()
	queue_redraw()

func deactivate() -> void:
	active = false
	visible = false

func _physics_process(delta: float) -> void:
	if not active:
		return
	life -= delta
	if life <= 0.0:
		if splash > 0.0 and friendly:
			_explode()
		deactivate()
		return

	_prev_pos = global_position
	if gravity != 0.0:
		vel.y += gravity * delta

	if homing and friendly and world:
		var target := _find_nearest_hostile()
		if target != null:
			var tp: Vector2 = target.global_position + Vector2(0, -42)
			var desired := (tp - global_position).normalized() * vel.length()
			vel = vel.lerp(desired, clampf(delta * 6.5, 0.0, 1.0))

	position += vel * delta
	rotation = vel.angle()

	# Bounce grenades / cluster bombs off floor
	if bounce and position.y >= 594.0 and vel.y > 0.0:
		position.y = 594.0
		vel.y = -vel.y * 0.54
		vel.x *= 0.78
		if (kind == "explosive" or kind == "grenade") and life < 1.1:
			_explode()
			deactivate()
			return

	if position.y > 640.0 or position.y < -140.0 or position.x < -80.0:
		if splash > 0.0 and friendly:
			_explode()
		deactivate()
		return

	# Solid terrain & destructible obstacle raycast check (prevents shooting through walls!)
	var space := get_world_2d().direct_space_state
	if space != null:
		var q := PhysicsRayQueryParameters2D.create(_prev_pos, global_position, 1 | 128)
		q.collide_with_areas = false
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			var collider: Object = hit.get("collider")
			var hit_pos: Vector2 = hit.get("position", global_position)
			if collider != null and collider.is_in_group("destructibles") and friendly:
				collider.take_damage(damage)
			if world and world.has_method("spawn_hit_spark"):
				world.spawn_hit_spark(hit_pos, color)
			if splash > 0.0 and friendly:
				global_position = hit_pos
				_explode()
			deactivate()
			return

	if friendly:
		_check_friendly_hits()
	else:
		_check_enemy_hits()

func _seg_dist(point: Vector2) -> float:
	var closest := Geometry2D.get_closest_point_to_segment(point, _prev_pos, global_position)
	return closest.distance_to(point)

func _find_nearest_hostile() -> Node2D:
	var best: Node2D = null
	var best_d := 640.0
	for grp in ["enemies", "boss"]:
		for n in get_tree().get_nodes_in_group(grp):
			if n is Node2D and is_instance_valid(n) and n.get("is_dead") != true:
				var d := global_position.distance_to(n.global_position)
				if d < best_d:
					best_d = d
					best = n
	return best

func _check_friendly_hits() -> void:
	for grp in ["enemies", "boss"]:
		for e in get_tree().get_nodes_in_group(grp):
			if not is_instance_valid(e) or e.get("is_dead") == true:
				continue
			var id := e.get_instance_id()
			if _hit_ids.has(id):
				continue
			var hr := float(e.get("hit_radius")) if e.get("hit_radius") != null else 34.0
			var hofs := Vector2(0, -44)
			if e.get("hit_offset") is Vector2:
				hofs = e.get("hit_offset")
			var target_pt: Vector2 = e.global_position + hofs
			if _seg_dist(target_pt) <= radius + hr:
				_hit_ids[id] = true
				# Check Shield Soldier frontal block against light bullets
				if e.has_method("try_block_bullet") and e.try_block_bullet(global_position, kind):
					AudioManager.play_sfx("sfx_ricochet", 0.08, 0.55)
					if world and world.has_method("spawn_hit_spark"):
						world.spawn_hit_spark(global_position, Color(0.7, 0.9, 1.0))
					deactivate()
					return
				e.take_damage(damage)
				if world and world.has_method("spawn_hit_spark"):
					world.spawn_hit_spark(global_position, color)
				if splash > 0.0:
					_explode()
					deactivate()
					return
				if not pierce:
					deactivate()
					return

func _check_enemy_hits() -> void:
	var p := get_tree().get_first_node_in_group("player")
	if p == null or not is_instance_valid(p) or p.get("is_dead") == true:
		return
	var pc: Vector2 = p.global_position + Vector2(0, -38)
	if _seg_dist(pc) <= radius + 19.0:
		var kdir := signf(vel.x) if absf(vel.x) > 10.0 else 1.0
		p.take_damage(damage, Vector2(kdir * 165.0, -150.0))
		if world and world.has_method("spawn_hit_spark"):
			world.spawn_hit_spark(global_position, Color(1.0, 0.35, 0.2))
		deactivate()

func _explode() -> void:
	if world and world.has_method("spawn_explosion"):
		world.spawn_explosion(global_position, clampf(splash / 82.0, 0.85, 2.1))
	if world and world.has_method("add_shake"):
		world.add_shake(clampf(splash * 0.06, 3.0, 9.0))
	AudioManager.play_sfx("sfx_explosion", 0.08, 0.78)
	for grp in ["enemies", "boss", "destructibles"]:
		for e in get_tree().get_nodes_in_group(grp):
			if not is_instance_valid(e) or e.get("is_dead") == true:
				continue
			var hofs := Vector2(0, -40)
			if e.get("hit_offset") is Vector2:
				hofs = e.get("hit_offset")
			if global_position.distance_to(e.global_position + hofs) <= splash:
				e.take_damage(damage * 0.85)
	if kind == "explosive" and world and world.has_method("spawn_projectile"):
		for i in 3:
			var ang := -PI * 0.75 + i * PI * 0.25
			world.spawn_projectile({
				"pos": global_position + Vector2(0, -12),
				"vel": Vector2(cos(ang), sin(ang)) * 340.0,
				"damage": damage * 0.55,
				"friendly": true,
				"kind": "mini_bomb",
				"color": Color(1.0, 0.6, 0.15),
				"radius": 9.0,
				"life": 0.55,
				"splash": 76.0,
				"gravity": 820.0,
			})

func _draw() -> void:
	if kind == "laser":
		draw_rect(Rect2(-24, -radius * 0.45, 48, radius * 0.9), color)
		draw_rect(Rect2(-20, -radius * 0.2, 40, radius * 0.4), Color.WHITE)
	elif kind == "flame":
		draw_circle(Vector2.ZERO, radius, Color(color.r, color.g, color.b, 0.72))
		draw_circle(Vector2.ZERO, radius * 0.5, Color(1.0, 0.95, 0.6, 0.85))
	elif kind == "rocket" or kind == "grenade":
		draw_circle(Vector2(-10, 0), radius * 0.75, Color(1.0, 0.75, 0.2, 0.8))
		draw_rect(Rect2(-12, -radius * 0.5, 24, radius), color)
		draw_circle(Vector2(10, 0), radius * 0.5, Color.WHITE)
	elif kind == "plasma":
		draw_circle(Vector2.ZERO, radius * 1.15, Color(color.r, color.g, color.b, 0.45))
		draw_circle(Vector2.ZERO, radius * 0.8, color)
		draw_circle(Vector2.ZERO, radius * 0.4, Color.WHITE)
	else:
		draw_circle(Vector2.ZERO, radius * 1.05, Color(color.r, color.g, color.b, 0.38))
		draw_rect(Rect2(-radius * 1.1, -radius * 0.42, radius * 2.2, radius * 0.84), color)
		draw_circle(Vector2(radius * 0.4, 0), radius * 0.36, Color.WHITE)
