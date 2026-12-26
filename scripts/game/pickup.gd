class_name PickupItem
extends Area2D
## Glowing bobbing pickup: weapons, upgrades, medkit, extra life, secret relic, grenades, shield.

var kind: String = "medkit" # "weapon:<id>", "medkit", "life", "upgrade", "relic", "grenade", "shield", "surge"
var _base_y: float = 0.0
var _t: float = 0.0
var _sprite: Sprite2D
var _label: Label
var world: Node = null

func setup(p_kind: String, pos: Vector2, w: Node) -> void:
	kind = p_kind
	position = pos
	_base_y = pos.y
	world = w

func _ready() -> void:
	collision_layer = 32
	collision_mask = 2
	var col := CollisionShape2D.new()
	var sh := CircleShape2D.new()
	sh.radius = 28.0
	col.shape = sh
	add_child(col)

	var glow := Sprite2D.new()
	glow.texture = load("res://assets/vfx/glow_circle.png")
	glow.scale = Vector2(0.85, 0.85)
	glow.modulate = Color(1.0, 0.9, 0.35, 0.45)
	add_child(glow)

	_sprite = Sprite2D.new()
	_sprite.texture = load("res://assets/sprites/pickups_sheet.png")
	_sprite.hframes = 8
	_sprite.vframes = 2
	_sprite.scale = Vector2(0.85, 0.85)
	add_child(_sprite)

	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.position = Vector2(-42, -52)
	_label.custom_minimum_size = Vector2(84, 20)
	_label.add_theme_font_size_override("font_size", 14)
	add_child(_label)

	if kind.begins_with("weapon:"):
		var wid := kind.substr(7)
		var def := WeaponDB.get_def(wid)
		_sprite.frame = int(def["pickup_index"])
		glow.modulate = Color(def["color"].r, def["color"].g, def["color"].b, 0.55)
		_label.text = str(def["short"])
		_label.modulate = def["color"]
	else:
		match kind:
			"medkit":
				_sprite.frame = 8; _label.text = "+HP"; glow.modulate = Color(0.2, 1, 0.45, 0.5)
			"life":
				_sprite.frame = 9; _label.text = "+1 UP"; glow.modulate = Color(1, 0.9, 0.2, 0.55)
			"upgrade":
				_sprite.frame = 10; _label.text = "UPG"; glow.modulate = Color(0, 0.95, 1, 0.55)
			"relic":
				_sprite.frame = 11; _label.text = "INTEL"; glow.modulate = Color(1, 0.82, 0.1, 0.7)
			"grenade":
				_sprite.frame = 12; _label.text = "+GRN"; glow.modulate = Color(1, 0.5, 0.1, 0.5)
			"shield":
				_sprite.frame = 13; _label.text = "SHLD"; glow.modulate = Color(0.3, 0.7, 1, 0.5)
			"surge":
				_sprite.frame = 15; _label.text = "EMP"; glow.modulate = Color(0.8, 0.3, 1, 0.55)
			_:
				_sprite.frame = 14; _label.text = "+500"

	body_entered.connect(_on_body_entered)

func _process(delta: float) -> void:
	_t += delta
	position.y = _base_y + sin(_t * 4.2) * 8.0

func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	if kind.begins_with("weapon:"):
		var wid := kind.substr(7)
		var res := GameState.grant_weapon(wid)
		var wname := str(WeaponDB.get_def(wid)["name"])
		AudioManager.play_sfx("sfx_upgrade" if res == "UPGRADED" else "sfx_pickup", 0.04)
		if world and world.has_method("show_toast"):
			world.show_toast(("%s %s!" % [wname, "UPGRADED" if res == "UPGRADED" else "EQUIPPED"]))
	elif kind == "medkit":
		body.heal(45.0)
		AudioManager.play_sfx("sfx_pickup", 0.04)
		if world and world.has_method("show_toast"): world.show_toast("+45 HEALTH")
	elif kind == "life":
		GameState.lives += 1
		AudioManager.play_sfx("sfx_upgrade", 0.03)
		if world and world.has_method("show_toast"): world.show_toast("EXTRA LIFE!")
	elif kind == "upgrade":
		var upg := GameState.upgrade_current_weapon()
		AudioManager.play_sfx("sfx_upgrade", 0.03)
		if world and world.has_method("show_toast"):
			world.show_toast("WEAPON UPGRADED!" if upg else "AMMO REFILLED!")
	elif kind == "relic":
		GameState.register_secret_relic()
		GameState.add_score(2500)
		AudioManager.play_sfx("sfx_secret", 0.02)
		if world and world.has_method("show_toast"): world.show_toast("SECRET INTEL RELIC +2500")
	elif kind == "grenade":
		GameState.grenades += 2
		AudioManager.play_sfx("sfx_pickup", 0.04)
		if world and world.has_method("show_toast"): world.show_toast("+2 GRENADES")
	elif kind == "shield":
		GameState.shield = minf(75.0, GameState.shield + 40.0)
		AudioManager.play_sfx("sfx_pickup", 0.04)
		if world and world.has_method("show_toast"): world.show_toast("+40 SHIELD")
	elif kind == "surge":
		GameState.surge_energy = 100.0
		AudioManager.play_sfx("sfx_upgrade", 0.03)
		if world and world.has_method("show_toast"): world.show_toast("SHADOW SURGE READY!")
	GameState.add_score(250)
	GameState.emit_signal("stats_changed")
	queue_free()
