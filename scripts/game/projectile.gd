class_name ProjectileNode
extends Node2D
## v2.4.0 Precision Bullet Physics:
## - Swept segment-vs-AABB (Rect2) hit detection matching exact character/enemy/boss hurtboxes
## - Closest-hit-fraction (t in [0,1]) ordering: enemies IN FRONT of walls get hit FIRST,
##   enemies BEHIND walls NEVER get hit!
## - Muzzle-origin sweep prevents point-blank bullets from skipping targets
## - Zero tunneling even for 1750 px/s lasers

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
var _first_frame: bool = false
var world: Node = null

func setup(cfg: Dictionary, w: Node) -> void:
	world = w
	var spawn_p: Vector2 = cfg.get("pos", Vector2.ZERO)
	position = spawn_p
	_prev_pos = cfg.get("origin", spawn_p)
	_first_frame = true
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

# Exact slab segment-vs-AABB intersection returning entry fraction t in [0, 1], or -1.0 if no hit.
static func _seg_rect_hit_t(a: Vector2, b: Vector2, rect: Rect2, pad: float = 0.0) -> float:
	var r := rect.grow(pad)
	if r.has_point(a):
		return 0.0
	var d := b - a
	var tmin := 0.0
	var tmax := 1.0

	if absf(d.x) < 0.0001:
		if a.x < r.position.x or a.x > r.end.x:
			return -1.0
	else:
		var inv_x := 1.0 / d.x
		var tx1 := (r.position.x - a.x) * inv_x
		var tx2 := (r.end.x - a.x) * inv_x
		tmin = maxf(tmin, minf(tx1, tx2))
		tmax = minf(tmax, maxf(tx1, tx2))
		if tmin > tmax:
			return -1.0

	if absf(d.y) < 0.0001:
		if a.y < r.position.y or a.y > r.end.y:
			return -1.0
	else:
		var inv_y := 1.0 / d.y
		var ty1 := (r.position.y - a.y) * inv_y
		var ty2 := (r.end.y - a.y) * inv_y
		tmin = maxf(tmin, minf(ty1, ty2))
		tmax = minf(tmax, maxf(ty1, ty2))
		if tmin > tmax:
			return -1.0

	return tmin if (tmin >= 0.0 and tmin <= 1.0) else -1.0

func _get_entity_rect(e: Node2D) -> Rect2:
	if e.has_method("get_hurtbox_rect"):
		return e.get_hurtbox_rect()
	var hr := float(e.get("hit_radius")) if e.get("hit_radius") != null else 32.0
	var hofs := Vector2(0, -42)
	if e.get("hit_offset") is Vector2:
		hofs = e.get("hit_offset")
	return Rect2(e.global_position + hofs - Vector2(hr, hr), Vector2(hr * 2.0, hr * 2.0))

func _physics_process(delta: float) -> void:
	if not active:
		return
	life -= delta
	if life <= 0.0:
		if splash > 0.0 and friendly:
			_explode()
		deactivate()
		return

	var seg_a := _prev_pos if _first_frame else global_position
	_first_frame = false

	if gravity != 0.0:
		vel.y += gravity * delta

	if homing and friendly and world:
		var target := _find_nearest_hostile()
		if target != null:
			var tr := _get_entity_rect(target)
			var desired := (tr.get_center() - global_position).normalized() * vel.length()
			vel = vel.lerp(desired, clampf(delta * 6.5, 0.0, 1.0))

	var seg_b := global_position + vel * delta
	global_position = seg_b
	_prev_pos = seg_b
	rotation = vel.angle()

	# Bounce grenades / cluster bombs off floor cleanly
	if bounce and seg_b.y >= 594.0 and vel.y > 0.0:
		global_position.y = 594.0
		_prev_pos.y = 594.0
		vel.y = -vel.y * 0.54
		vel.x *= 0.78
		if (kind == "explosive" or kind == "grenade") and life < 1.1:
			_explode()
			deactivate()
			return

	if seg_b.y > 680.0 or seg_b.y < -180.0 or seg_b.x < -120.0:
		if splash > 0.0 and friendly:
			_explode()
		deactivate()
		return

	# Step 1: Query solid World (1) & Destructibles (128) raycast fraction t_wall
	var t_wall := 2.0
	var wall_pos := seg_b
	var wall_col: Object = null
	var space := get_world_2d().direct_space_state
	if space != null and seg_a.distance_squared_to(seg_b) > 0.01:
		var q := PhysicsRayQueryParameters2D.create(seg_a, seg_b, 1 | 128)
		q.collide_with_areas = false
		var rhit := space.intersect_ray(q)
		if not rhit.is_empty():
			wall_pos = rhit.get("position", seg_b)
			wall_col = rhit.get("collider")
			var total_d := seg_a.distance_to(seg_b)
			t_wall = clampf(seg_a.distance_to(wall_pos) / maxf(0.001, total_d), 0.0, 1.0)

	# Step 2: Check actors strictly BEFORE t_wall (closest-hit-first!)
	if friendly:
		if _resolve_friendly_hits(seg_a, seg_b, t_wall):
			return
	else:
		if _resolve_enemy_hit(seg_a, seg_b, t_wall):
			return

	# Step 3: Otherwise bullet struck solid wall or destructible cover at t_wall
	if t_wall <= 1.0:
		if wall_col != null and wall_col.is_in_group("destructibles") and friendly:
			wall_col.take_damage(damage)
		if world and world.has_method("spawn_hit_spark"):
			world.spawn_hit_spark(wall_pos, color)
		if splash > 0.0 and friendly:
			global_position = wall_pos
			_explode()
		deactivate()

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

func _resolve_friendly_hits(seg_a: Vector2, seg_b: Vector2, t_wall: float) -> bool:
	var hits: Array[Dictionary] = []
	for grp in ["enemies", "boss"]:
		for e in get_tree().get_nodes_in_group(grp):
			if not (e is Node2D) or not is_instance_valid(e) or e.get("is_dead") == true:
				continue
			var id := e.get_instance_id()
			if _hit_ids.has(id):
				continue
			var rect := _get_entity_rect(e)
			var t := _seg_rect_hit_t(seg_a, seg_b, rect, radius * 0.65)
			if t >= 0.0 and t <= t_wall:
				hits.append({"t": t, "node": e, "id": id})

	if hits.is_empty():
		return false

	# Sort closest-first along bullet travel ray
	hits.sort_custom(func(a, b): return float(a["t"]) < float(b["t"]))

	for h in hits:
		var e: Node2D = h["node"]
		var hit_pt := seg_a.lerp(seg_b, float(h["t"]))
		_hit_ids[h["id"]] = true
		if e.has_method("try_block_bullet") and e.try_block_bullet(seg_a, kind):
			AudioManager.play_sfx("sfx_ricochet", 0.08, 0.55)
			if world and world.has_method("spawn_hit_spark"):
				world.spawn_hit_spark(hit_pt, Color(0.7, 0.9, 1.0))
			deactivate()
			return true
		e.take_damage(damage)
		if world and world.has_method("spawn_hit_spark"):
			world.spawn_hit_spark(hit_pt, color)
		if splash > 0.0:
			global_position = hit_pt
			_explode()
			deactivate()
			return true
		if not pierce:
			deactivate()
			return true
	return false

func _resolve_enemy_hit(seg_a: Vector2, seg_b: Vector2, t_wall: float) -> bool:
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p == null or not is_instance_valid(p) or p.get("is_dead") == true:
		return false
	var rect := _get_entity_rect(p)
	var t := _seg_rect_hit_t(seg_a, seg_b, rect, radius * 0.55)
	if t >= 0.0 and t <= t_wall:
		var hit_pt := seg_a.lerp(seg_b, t)
		var kdir := signf(vel.x) if absf(vel.x) > 10.0 else 1.0
		p.take_damage(damage, Vector2(kdir * 165.0, -150.0))
		if world and world.has_method("spawn_hit_spark"):
			world.spawn_hit_spark(hit_pt, Color(1.0, 0.35, 0.2))
		deactivate()
		return true
	return false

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
			var r := _get_entity_rect(e)
			if global_position.distance_to(r.get_center()) <= splash + maxf(r.size.x, r.size.y) * 0.35:
				e.take_damage(damage * 0.85)
	if kind == "explosive" and world and world.has_method("spawn_projectile"):
		for i in 3:
			var ang := -PI * 0.75 + i * PI * 0.25
			world.spawn_projectile({
				"pos": global_position + Vector2(0, -12),
				"origin": global_position + Vector2(0, -12),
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
