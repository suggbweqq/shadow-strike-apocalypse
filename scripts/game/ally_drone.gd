class_name AllyDrone
extends Node2D
## Allied Tactical Combat Drone — orbits the player and automatically shoots hostiles for 12s.

var owner_player: Node2D = null
var world: Node = null
var life: float = 12.0
var _t: float = 0.0
var _fire_cd: float = 0.25

func setup(player: Node2D, w: Node, duration: float = 12.0) -> void:
	owner_player = player
	world = w
	life = duration

func _ready() -> void:
	z_index = 9

func _process(delta: float) -> void:
	life -= delta
	if life <= 0.0 or owner_player == null or not is_instance_valid(owner_player):
		queue_free()
		return
	_t += delta
	var target_pos := owner_player.global_position + Vector2(-42.0 + cos(_t * 2.2) * 32.0, -118.0 + sin(_t * 3.4) * 18.0)
	global_position = global_position.lerp(target_pos, clampf(delta * 8.0, 0.0, 1.0))

	_fire_cd -= delta
	if _fire_cd <= 0.0:
		var enemy := _find_target()
		if enemy != null and world and world.has_method("spawn_projectile"):
			_fire_cd = 0.36
			var ep := enemy.global_position + Vector2(0, -40)
			var dir := (ep - global_position).normalized()
			world.spawn_projectile({
				"pos": global_position + dir * 18.0,
				"vel": dir * 920.0,
				"damage": 24.0,
				"friendly": true,
				"kind": "drone",
				"color": Color(0.25, 1.0, 0.72),
				"radius": 8.0,
				"life": 1.1,
			})
			AudioManager.play_sfx("sfx_laser", 0.14, 0.28)
	queue_redraw()

func _find_target() -> Node2D:
	var best: Node2D = null
	var best_d := 620.0
	for grp in ["enemies", "boss"]:
		for n in get_tree().get_nodes_in_group(grp):
			if n is Node2D and is_instance_valid(n) and n.get("is_dead") != true:
				var d := global_position.distance_to(n.global_position)
				if d < best_d:
					best_d = d
					best = n
	return best

func _draw() -> void:
	draw_circle(Vector2.ZERO, 16.0, Color(0.0, 0.92, 0.72, 0.24))
	draw_circle(Vector2.ZERO, 11.0, Color(0.14, 0.26, 0.38, 1.0))
	draw_arc(Vector2.ZERO, 12.0, 0.0, TAU, 16, Color(0.25, 1.0, 0.75), 2.5)
	draw_circle(Vector2(5, 0), 4.0, Color(0.4, 1.0, 0.95))
	draw_rect(Rect2(-18, -12, 12, 3), Color(0.4, 1.0, 1.0))
	draw_rect(Rect2(6, -12, 12, 3), Color(0.4, 1.0, 1.0))
