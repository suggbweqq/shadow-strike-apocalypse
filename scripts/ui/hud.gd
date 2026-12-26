class_name GameHUD
extends CanvasLayer
## Upgraded v2 HUD with proper center-anchoring across all Android aspect ratios,
## character class badge, live Special Power cooldown readout, boss health bar & FPS.

var _hp_bar: ColorRect
var _shield_bar: ColorRect
var _power_bar: ColorRect
var _power_lbl: Label
var _lives_lbl: Label
var _weapon_lbl: Label
var _ammo_lbl: Label
var _score_lbl: Label
var _combo_lbl: Label
var _stage_lbl: Label
var _grenade_lbl: Label
var _fps_lbl: Label
var _debug_lbl: Label
var _toast_lbl: Label
var _toast_t: float = 0.0

var _boss_panel: Control
var _boss_name_lbl: Label
var _boss_bar: ColorRect

func _ready() -> void:
	layer = 18
	_build()
	GameState.stats_changed.connect(refresh)
	GameState.achievement_unlocked.connect(_on_achievement)
	refresh()

func _build() -> void:
	var card := ColorRect.new()
	card.position = Vector2(16, 14)
	card.size = Vector2(332, 92)
	card.color = Color(0.04, 0.06, 0.11, 0.72)
	add_child(card)

	var hp_bg := ColorRect.new()
	hp_bg.position = Vector2(12, 10); hp_bg.size = Vector2(308, 17)
	hp_bg.color = Color(0.15, 0.16, 0.22, 0.92)
	card.add_child(hp_bg)
	_hp_bar = ColorRect.new()
	_hp_bar.position = Vector2(2, 2); _hp_bar.size = Vector2(304, 13)
	_hp_bar.color = Color(0.18, 0.92, 0.45)
	hp_bg.add_child(_hp_bar)

	_shield_bar = ColorRect.new()
	_shield_bar.position = Vector2(12, 31); _shield_bar.size = Vector2(0, 6)
	_shield_bar.color = Color(0.25, 0.78, 1.0)
	card.add_child(_shield_bar)

	var pwr_bg := ColorRect.new()
	pwr_bg.position = Vector2(12, 41); pwr_bg.size = Vector2(180, 9)
	pwr_bg.color = Color(0.16, 0.12, 0.25, 0.92)
	card.add_child(pwr_bg)
	_power_bar = ColorRect.new()
	_power_bar.position = Vector2(1, 1); _power_bar.size = Vector2(178, 7)
	_power_bar.color = Color(0.0, 0.95, 1.0)
	pwr_bg.add_child(_power_bar)

	_power_lbl = _mk_lbl(card, Vector2(12, 52), 12, Color(0.75, 0.95, 1.0))
	_lives_lbl = _mk_lbl(card, Vector2(204, 37), 14, Color(1, 0.88, 0.3))
	_weapon_lbl = _mk_lbl(card, Vector2(12, 68), 15, Color(0.0, 0.95, 1.0))
	_ammo_lbl = _mk_lbl(card, Vector2(190, 68), 14, Color.WHITE)
	_grenade_lbl = _mk_lbl(card, Vector2(262, 68), 14, Color(1.0, 0.65, 0.2))

	# Properly center-anchored stage / score / boss bar (works on 16:9, 19.5:9, 20:9, tablets!)
	_stage_lbl = _mk_lbl(self, Vector2.ZERO, 15, Color(0.85, 0.92, 1.0))
	_stage_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_stage_lbl.offset_left = -200; _stage_lbl.offset_right = 200; _stage_lbl.offset_top = 14; _stage_lbl.offset_bottom = 36
	_stage_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_score_lbl = _mk_lbl(self, Vector2.ZERO, 22, Color(1.0, 0.86, 0.25))
	_score_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_score_lbl.offset_left = -120; _score_lbl.offset_right = 120; _score_lbl.offset_top = 36; _score_lbl.offset_bottom = 66
	_score_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_combo_lbl = _mk_lbl(self, Vector2.ZERO, 18, Color(1.0, 0.38, 0.22))
	_combo_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_combo_lbl.offset_left = 135; _combo_lbl.offset_right = 230; _combo_lbl.offset_top = 36; _combo_lbl.offset_bottom = 66

	_boss_panel = Control.new()
	_boss_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_boss_panel.offset_left = -260; _boss_panel.offset_right = 260; _boss_panel.offset_top = 72; _boss_panel.offset_bottom = 116
	_boss_panel.visible = false
	add_child(_boss_panel)
	var bbg := ColorRect.new()
	bbg.size = Vector2(520, 44); bbg.color = Color(0.08, 0.02, 0.04, 0.84)
	_boss_panel.add_child(bbg)
	_boss_name_lbl = _mk_lbl(_boss_panel, Vector2(12, 3), 15, Color(1.0, 0.42, 0.28))
	var bar_bg := ColorRect.new()
	bar_bg.position = Vector2(12, 24); bar_bg.size = Vector2(496, 13)
	bar_bg.color = Color(0.22, 0.05, 0.06, 0.95)
	_boss_panel.add_child(bar_bg)
	_boss_bar = ColorRect.new()
	_boss_bar.position = Vector2(2, 2); _boss_bar.size = Vector2(492, 9)
	_boss_bar.color = Color(1.0, 0.2, 0.16)
	bar_bg.add_child(_boss_bar)

	_toast_lbl = _mk_lbl(self, Vector2.ZERO, 20, Color(1.0, 0.92, 0.35))
	_toast_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_lbl.offset_left = -280; _toast_lbl.offset_right = 280; _toast_lbl.offset_top = 128; _toast_lbl.offset_bottom = 160
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.visible = false

	_fps_lbl = _mk_lbl(self, Vector2.ZERO, 14, Color(0.6, 1.0, 0.6))
	_fps_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_fps_lbl.offset_left = -190; _fps_lbl.offset_right = -100; _fps_lbl.offset_top = 20; _fps_lbl.offset_bottom = 42

	# Live Physics Debug Telemetry Panel (position, vel, floor, layer/mask, drop-through, platform, ticks)
	var dbg_bg := ColorRect.new()
	dbg_bg.position = Vector2(16, 112)
	dbg_bg.size = Vector2(360, 108)
	dbg_bg.color = Color(0.02, 0.04, 0.08, 0.62)
	dbg_bg.visible = bool(GameState.get_setting("show_fps", false))
	add_child(dbg_bg)
	_debug_lbl = _mk_lbl(dbg_bg, Vector2(8, 4), 11, Color(0.75, 1.0, 0.85))

func _mk_lbl(parent: Node, pos: Vector2, sz: int, col: Color) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)
	return l

func refresh() -> void:
	var hpf := clampf(GameState.hp / maxf(1.0, GameState.max_hp), 0.0, 1.0)
	_hp_bar.size.x = 304.0 * hpf
	_hp_bar.color = Color(0.18, 0.92, 0.45) if hpf > 0.45 else (Color(1.0, 0.72, 0.16) if hpf > 0.22 else Color(1.0, 0.22, 0.2))
	_shield_bar.size.x = 308.0 * clampf(GameState.shield / 75.0, 0.0, 1.0)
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
	_boss_bar.size.x = 492.0
	_boss_panel.visible = true

func update_boss_bar(hp: float, max_hp: float, phase: int) -> void:
	_boss_bar.size.x = 492.0 * clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
	_boss_bar.color = Color(1.0, 0.2, 0.16) if phase == 1 else (Color(1.0, 0.52, 0.1) if phase == 2 else Color(1.0, 0.1, 0.72))

func hide_boss_bar() -> void:
	_boss_panel.visible = false

func show_toast(msg: String, dur: float = 2.4) -> void:
	_toast_lbl.text = msg
	_toast_lbl.visible = true
	_toast_t = dur

func _on_achievement(_id: String, title: String) -> void:
	show_toast("ACHIEVEMENT: " + title, 3.0)

func _process(delta: float) -> void:
	# Smooth live exclusive superpower cooldown bar
	var pdef := CharacterDB.get_power(GameState.get_selected_power())
	var ready := GameState.power_cooldown <= 0.0
	_power_bar.size.x = 178.0 * clampf(GameState.surge_energy / 100.0, 0.0, 1.0)
	_power_bar.color = pdef["color"] if ready else Color(0.55, 0.58, 0.68)
	_power_lbl.text = "%s: READY" % str(pdef["short"]) if ready else "%s: %.1fs" % [str(pdef["short"]), GameState.power_cooldown]

	if _toast_t > 0.0:
		_toast_t -= delta
		if _toast_t <= 0.0:
			_toast_lbl.visible = false
	_fps_lbl.visible = bool(GameState.get_setting("show_fps", false))
	if _fps_lbl.visible:
		_fps_lbl.text = "FPS: %d" % Engine.get_frames_per_second()

	if _debug_lbl != null:
		var show_dbg := bool(GameState.get_setting("show_fps", false))
		_debug_lbl.get_parent().visible = show_dbg
		if show_dbg:
			var p := get_tree().get_first_node_in_group("player")
			if p != null and p.has_method("get_debug_info"):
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
