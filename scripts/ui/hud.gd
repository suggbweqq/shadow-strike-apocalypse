class_name GameHUD
extends CanvasLayer
## Premium Tactical HUD: bevelled glass card, delayed damage-drain HP trail bar,
## live stage progress bar, boss health bar with phase ticks (66% / 33%), toast pill.

var _hp_bar: ColorRect
var _hp_trail: ColorRect
var _shield_bar: ColorRect
var _power_bar: ColorRect
var _power_lbl: Label
var _lives_lbl: Label
var _weapon_lbl: Label
var _ammo_lbl: Label
var _score_lbl: Label
var _combo_lbl: Label
var _stage_lbl: Label
var _prog_fill: ColorRect
var _grenade_lbl: Label
var _fps_lbl: Label
var _debug_lbl: Label
var _toast_panel: Panel
var _toast_lbl: Label
var _toast_t: float = 0.0

var _boss_panel: Panel
var _boss_name_lbl: Label
var _boss_bar: ColorRect
var _hp_trail_ratio: float = 1.0

func _ready() -> void:
	layer = 18
	_build()
	GameState.stats_changed.connect(refresh)
	GameState.achievement_unlocked.connect(_on_achievement)
	refresh()

func _build() -> void:
	# Top-left sleek glass status card
	var card := Panel.new()
	card.position = Vector2(16, 14)
	card.size = Vector2(342, 96)
	card.add_theme_stylebox_override("panel", UITheme.make_card(Color(0.035, 0.055, 0.10, 0.80), Color(0.0, 0.82, 1.0, 0.55), 10, 2))
	add_child(card)

	var hp_bg := ColorRect.new()
	hp_bg.position = Vector2(12, 11); hp_bg.size = Vector2(318, 17)
	hp_bg.color = Color(0.12, 0.13, 0.20, 0.94)
	card.add_child(hp_bg)
	_hp_trail = ColorRect.new()
	_hp_trail.position = Vector2(2, 2); _hp_trail.size = Vector2(314, 13)
	_hp_trail.color = Color(1.0, 0.86, 0.35, 0.85)
	hp_bg.add_child(_hp_trail)
	_hp_bar = ColorRect.new()
	_hp_bar.position = Vector2(2, 2); _hp_bar.size = Vector2(314, 13)
	_hp_bar.color = Color(0.18, 0.92, 0.45)
	hp_bg.add_child(_hp_bar)

	_shield_bar = ColorRect.new()
	_shield_bar.position = Vector2(12, 32); _shield_bar.size = Vector2(0, 6)
	_shield_bar.color = Color(0.25, 0.78, 1.0)
	card.add_child(_shield_bar)

	var pwr_bg := ColorRect.new()
	pwr_bg.position = Vector2(12, 42); pwr_bg.size = Vector2(186, 9)
	pwr_bg.color = Color(0.14, 0.12, 0.24, 0.94)
	card.add_child(pwr_bg)
	_power_bar = ColorRect.new()
	_power_bar.position = Vector2(1, 1); _power_bar.size = Vector2(184, 7)
	_power_bar.color = Color(0.0, 0.95, 1.0)
	pwr_bg.add_child(_power_bar)

	_power_lbl = _mk_lbl(card, Vector2(12, 53), 12, Color(0.75, 0.95, 1.0))
	_lives_lbl = _mk_lbl(card, Vector2(212, 38), 14, Color(1, 0.88, 0.3))
	_weapon_lbl = _mk_lbl(card, Vector2(12, 70), 15, Color(0.0, 0.95, 1.0))
	_ammo_lbl = _mk_lbl(card, Vector2(198, 70), 14, Color.WHITE)
	_grenade_lbl = _mk_lbl(card, Vector2(272, 70), 14, Color(1.0, 0.65, 0.2))

	# Top-center score & live stage progress bar
	_stage_lbl = _mk_lbl(self, Vector2.ZERO, 14, Color(0.86, 0.92, 1.0))
	_stage_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_stage_lbl.offset_left = -220; _stage_lbl.offset_right = 220; _stage_lbl.offset_top = 12; _stage_lbl.offset_bottom = 32
	_stage_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var prog_bg := ColorRect.new()
	prog_bg.set_anchors_preset(Control.PRESET_CENTER_TOP)
	prog_bg.offset_left = -120; prog_bg.offset_right = 120; prog_bg.offset_top = 34; prog_bg.offset_bottom = 40
	prog_bg.color = Color(0.10, 0.14, 0.22, 0.82)
	add_child(prog_bg)
	_prog_fill = ColorRect.new()
	_prog_fill.size = Vector2(0, 6)
	_prog_fill.color = Color(0.0, 0.92, 1.0)
	prog_bg.add_child(_prog_fill)

	_score_lbl = _mk_lbl(self, Vector2.ZERO, 22, Color(1.0, 0.86, 0.25))
	_score_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_score_lbl.offset_left = -120; _score_lbl.offset_right = 120; _score_lbl.offset_top = 42; _score_lbl.offset_bottom = 70
	_score_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_combo_lbl = _mk_lbl(self, Vector2.ZERO, 18, Color(1.0, 0.38, 0.22))
	_combo_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_combo_lbl.offset_left = 135; _combo_lbl.offset_right = 230; _combo_lbl.offset_top = 40; _combo_lbl.offset_bottom = 70

	# Bevelled Boss Health Bar with Phase 2 (66%) & Phase 3 (33%) markers
	_boss_panel = Panel.new()
	_boss_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_boss_panel.offset_left = -266; _boss_panel.offset_right = 266; _boss_panel.offset_top = 74; _boss_panel.offset_bottom = 122
	_boss_panel.add_theme_stylebox_override("panel", UITheme.make_card(Color(0.08, 0.02, 0.04, 0.90), Color(1.0, 0.28, 0.20, 0.85), 10, 2))
	_boss_panel.visible = false
	add_child(_boss_panel)

	_boss_name_lbl = _mk_lbl(_boss_panel, Vector2(14, 4), 15, Color(1.0, 0.48, 0.32))
	var bar_bg := ColorRect.new()
	bar_bg.position = Vector2(14, 26); bar_bg.size = Vector2(504, 14)
	bar_bg.color = Color(0.22, 0.05, 0.06, 0.96)
	_boss_panel.add_child(bar_bg)
	_boss_bar = ColorRect.new()
	_boss_bar.position = Vector2(2, 2); _boss_bar.size = Vector2(500, 10)
	_boss_bar.color = Color(1.0, 0.2, 0.16)
	bar_bg.add_child(_boss_bar)
	for tick in [0.33, 0.66]:
		var mk := ColorRect.new()
		mk.position = Vector2(2.0 + 500.0 * tick, 0)
		mk.size = Vector2(2, 14)
		mk.color = Color(1.0, 1.0, 1.0, 0.65)
		bar_bg.add_child(mk)

	# Styled Toast Pill Banner
	_toast_panel = Panel.new()
	_toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_panel.offset_left = -260; _toast_panel.offset_right = 260; _toast_panel.offset_top = 132; _toast_panel.offset_bottom = 170
	_toast_panel.add_theme_stylebox_override("panel", UITheme.make_card(Color(0.05, 0.07, 0.13, 0.86), Color(1.0, 0.82, 0.22, 0.78), 16, 2))
	_toast_panel.visible = false
	add_child(_toast_panel)
	_toast_lbl = _mk_lbl(_toast_panel, Vector2.ZERO, 18, Color(1.0, 0.92, 0.35))
	_toast_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	_fps_lbl = _mk_lbl(self, Vector2.ZERO, 14, Color(0.6, 1.0, 0.6))
	_fps_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_fps_lbl.offset_left = -190; _fps_lbl.offset_right = -100; _fps_lbl.offset_top = 20; _fps_lbl.offset_bottom = 42

	var dbg_bg := ColorRect.new()
	dbg_bg.position = Vector2(16, 118); dbg_bg.size = Vector2(360, 102)
	dbg_bg.color = Color(0.02, 0.04, 0.08, 0.66)
	dbg_bg.visible = bool(GameState.get_setting("show_fps", false))
	add_child(dbg_bg)
	_debug_lbl = _mk_lbl(dbg_bg, Vector2(8, 4), 11, Color(0.75, 1.0, 0.85))

func _mk_lbl(parent: Node, pos: Vector2, sz: int, col: Color) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.72))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	parent.add_child(l)
	return l

func refresh() -> void:
	var hpf := clampf(GameState.hp / maxf(1.0, GameState.max_hp), 0.0, 1.0)
	_hp_bar.size.x = 314.0 * hpf
	_hp_bar.color = Color(0.18, 0.92, 0.45) if hpf > 0.45 else (Color(1.0, 0.72, 0.16) if hpf > 0.22 else Color(1.0, 0.22, 0.2))
	_shield_bar.size.x = 318.0 * clampf(GameState.shield / 80.0, 0.0, 1.0)
	_lives_lbl.text = "LIVES: %d" % GameState.lives

	var wid := GameState.get_current_weapon()
	var def := WeaponDB.get_def(wid)
	var lv := int(GameState.weapon_levels.get(wid, 1))
	_weapon_lbl.text = "%s LV%d" % [str(def["short"]), lv]
	_weapon_lbl.add_theme_color_override("font_color", def["color"])
	_ammo_lbl.text = "INF" if bool(def["infinite"]) else str(int(GameState.weapon_ammo.get(wid, 0)))
	_grenade_lbl.text = "G:%d" % GameState.grenades

	var st := LevelDB.get_stage(GameState.current_stage)
	var diff_tag := GameState.DIFFICULTY_NAMES[GameState.get_difficulty()]
	_stage_lbl.text = "STAGE %d/20: %s  [%s]" % [GameState.current_stage, str(st["name"]), diff_tag]
	_score_lbl.text = "%07d" % GameState.score
	_combo_lbl.text = ("%dx!" % GameState.combo_count) if GameState.combo_count >= 2 else ""

func show_boss_bar(bname: String) -> void:
	_boss_name_lbl.text = "BOSS: " + bname
	_boss_bar.size.x = 500.0
	_boss_panel.visible = true

func update_boss_bar(hp: float, max_hp: float, phase: int) -> void:
	_boss_bar.size.x = 500.0 * clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
	_boss_bar.color = Color(1.0, 0.2, 0.16) if phase == 1 else (Color(1.0, 0.52, 0.1) if phase == 2 else Color(1.0, 0.1, 0.72))

func hide_boss_bar() -> void:
	_boss_panel.visible = false

func show_toast(msg: String, dur: float = 2.4) -> void:
	_toast_lbl.text = msg
	_toast_panel.visible = true
	_toast_t = dur

func _on_achievement(_id: String, title: String) -> void:
	show_toast("ACHIEVEMENT: " + title, 3.0)

func _process(delta: float) -> void:
	# Smooth delayed HP damage-drain trail
	var target_hp := clampf(GameState.hp / maxf(1.0, GameState.max_hp), 0.0, 1.0)
	if _hp_trail_ratio > target_hp:
		_hp_trail_ratio = maxf(target_hp, _hp_trail_ratio - delta * 0.45)
	else:
		_hp_trail_ratio = target_hp
	_hp_trail.size.x = 314.0 * _hp_trail_ratio

	# Smooth live exclusive superpower cooldown bar
	var pdef := CharacterDB.get_power(GameState.get_selected_power())
	var ready := GameState.power_cooldown <= 0.0
	_power_bar.size.x = 184.0 * clampf(GameState.surge_energy / 100.0, 0.0, 1.0)
	_power_bar.color = pdef["color"] if ready else Color(0.55, 0.58, 0.68)
	_power_lbl.text = "%s: READY" % str(pdef["short"]) if ready else "%s: %.1fs" % [str(pdef["short"]), GameState.power_cooldown]

	# Live horizontal stage progress bar
	var p := get_tree().get_first_node_in_group("player")
	if p != null:
		var st_len := float(LevelDB.get_stage(GameState.current_stage)["length"])
		_prog_fill.size.x = 240.0 * clampf(p.global_position.x / maxf(1.0, st_len - 220.0), 0.0, 1.0)

	if _toast_t > 0.0:
		_toast_t -= delta
		if _toast_t <= 0.0:
			_toast_panel.visible = false

	var show_dbg := bool(GameState.get_setting("show_fps", false))
	_fps_lbl.visible = show_dbg
	if show_dbg:
		_fps_lbl.text = "FPS: %d" % Engine.get_frames_per_second()
	if _debug_lbl != null:
		_debug_lbl.get_parent().visible = show_dbg
		if show_dbg and p != null and p.has_method("get_debug_info"):
			var d: Dictionary = p.get_debug_info()
			var pos: Vector2 = d["pos"]
			var vel: Vector2 = d["vel"]
			var joy: Vector2 = d["joy"]
			_debug_lbl.text = "POS:(%.0f, %.0f) VEL:(%.0f, %.0f) JOY:(%.2f, %.2f)\nFLOOR:%s  LAYER:%d  MASK:%d\nDROP:%s (%d)  PLAT:%s\nPHYS_TICK:%d  PAUSED:%s" % [
				pos.x, pos.y, vel.x, vel.y, joy.x, joy.y,
				str(d["on_floor"]), int(d["layer"]), int(d["mask"]),
				str(d["dropping"]), int(d["drop_count"]), str(d["platform"]),
				int(d["ticks"]), str(get_tree().paused)
			]
