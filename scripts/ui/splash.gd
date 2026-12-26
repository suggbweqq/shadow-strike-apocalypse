extends Control
## Animated Splash Screen — fades smoothly into the Main Menu.

var _logo: TextureRect
var _sub: Label
var _t: float = 0.0
var _done: bool = false

func _ready() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.03, 0.035, 0.055)
	add_child(bg)

	var glow := TextureRect.new()
	glow.texture = load("res://assets/vfx/glow_circle.png")
	glow.modulate = Color(1.0, 0.22, 0.14, 0.35)
	glow.set_anchors_preset(Control.PRESET_CENTER)
	glow.offset_left = -280
	glow.offset_top = -240
	glow.offset_right = 280
	glow.offset_bottom = 240
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(glow)

	_logo = TextureRect.new()
	_logo.texture = load("res://assets/icons/splash_logo.png")
	_logo.set_anchors_preset(Control.PRESET_CENTER)
	_logo.offset_left = -420
	_logo.offset_top = -120
	_logo.offset_right = 420
	_logo.offset_bottom = 94
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo.modulate.a = 0.0
	add_child(_logo)

	_sub = Label.new()
	_sub.text = "OFFLINE ARCADE EDITION  •  TAP TO SKIP"
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_sub.offset_left = -260
	_sub.offset_top = -78
	_sub.offset_right = 260
	_sub.offset_bottom = -46
	_sub.add_theme_font_size_override("font_size", 16)
	_sub.modulate = Color(0.7, 0.82, 1.0, 0.0)
	add_child(_sub)

	AudioManager.play_music("music_menu")
	var tw := create_tween()
	tw.tween_property(_logo, "modulate:a", 1.0, 0.75)
	tw.parallel().tween_property(_sub, "modulate:a", 0.9, 0.9)
	tw.tween_interval(1.35)
	tw.tween_callback(_go_menu)

func _input(event: InputEvent) -> void:
	if (event is InputEventScreenTouch and event.pressed) or event.is_action_pressed("jump") or event.is_action_pressed("fire"):
		_go_menu()

func _go_menu() -> void:
	if _done: return
	_done = true
	get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")
