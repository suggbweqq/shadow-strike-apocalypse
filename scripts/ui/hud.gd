class_name GameHUD
extends CanvasLayer
## Sleek tactical HUD: health, shield, lives, weapon + upgrade lv, ammo, grenades,
## Shadow Surge overdrive bar, score, combo, boss bar, toast banners & FPS.

var _hp_bar: ColorRect
var _shield_bar: ColorRect
var _surge_bar: ColorRect
var _lives_lbl: Label
var _weapon_lbl: Label
var _ammo_lbl: Label
var _score_lbl: Label
var _combo_lbl: Label
var _stage_lbl: Label
var _grenade_lbl: Label
var _fps_lbl: Label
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
	var vp := get_viewport().get_visible_rect().size
	if vp.x < 100.0: vp = Vector2(1280, 720)

	# Top-left status card
	var card := ColorRect.new()
	card.position = Vector2(18, 16)
	card.size = Vector2(310, 86)
	card.color = Color(0.04, 0.06, 0.11, 0.68)
	add_child(card)

	var hp_bg := ColorRect.new()
	hp_bg.position = Vector2(12, 12); hp_bg.size = Vector2(286, 18)
	hp_bg.color = Color(0.15, 0.16, 0.22, 0.9)
	card.add_child(hp_bg)

	_hp_bar = ColorRect.new()
	_hp_bar.position = Vector2(2, 2); _hp_bar.size = Vector2(282, 14)
	_hp_bar.color = Color(0.18, 0.92, 0.45)
	hp_bg.add_child(_hp_bar)

	_shield_bar = ColorRect.new()
	_shield_bar.position = Vector2(12, 34); _shield_bar.size = Vector2(0, 6)
	_shield_bar.color = Color(0.25, 0.72, 1.0)
	card.add_child(_shield_bar)

	var surge_bg := ColorRect.new()
	surge_bg.position = Vector2(12, 44); surge_bg.size = Vector2(180, 8)
	surge_bg.color = Color(0.16, 0.12, 0.25, 0.9)
	card.add_child(surge_bg)
	_surge_bar = ColorRect.new()
	_surge_bar.position = Vector2(1, 1); _surge_bar.size = Vector2(178, 6)
	_surge_bar.color = Color(0.82, 0.30, 1.0)
	surge_bg.add_child(_surge_bar)

	_lives_lbl = _mk_lbl(card, Vector2(204, 38), 14, Color(1, 0.88, 0.3))
	_weapon_lbl = _mk_lbl(card, Vector2(12, 58), 15, Color(0.0, 0.95, 1.0))
	_ammo_lbl = _mk_lbl(card, Vector2(178, 58), 14, Color.WHITE)
	_grenade_lbl = _mk_lbl(card, Vector2(252, 58), 14, Color(1.0, 0.65, 0.2))

	# Top-center score & stage
	_stage_lbl = _mk_lbl(self, Vector2(vp.x * 0.5 - 150, 16), 15, Color(0.85, 0.92, 1.0))
	_stage_lbl.custom_minimum_size = Vector2(300, 22)
	_stage_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_score_lbl = _mk_lbl(self, Vector2(vp.x * 0.5 - 120, 38), 22, Color(1.0, 0.86, 0.25))
	_score_lbl.custom_minimum_size = Vector2(240, 28)
	_score_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_combo_lbl = _mk_lbl(self, Vector2(vp.x * 0.5 + 135, 36), 18, Color(1.0, 0.38, 0.22))

	# Boss HP bar (hidden until boss arena)
	_boss_panel = Control.new()
	_boss_panel.position = Vector2(vp.x * 0.5 - 260, 74)
	_boss_panel.size = Vector2(520, 44)
	_boss_panel.visible = false
	add_child(_boss_panel)

	var bbg := ColorRect.new()
	bbg.size = Vector2(520, 44); bbg.color = Color(0.08, 0.02, 0.04, 0.82)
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

	# Toast banner
	_toast_lbl = _mk_lbl(self, Vector2(vp.x * 0.5 - 240, 132), 20, Color(1.0, 0.92, 0.35))
	_toast_lbl.custom_minimum_size = Vector2(480, 32)
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.visible = false

	_fps_lbl = _mk_lbl(self, Vector2(vp.x - 190, 22), 14, Color(0.6, 1.0, 0.6))

func _mk_lbl(parent: Node, pos: Vector2, sz: int, col: Color) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)
	return l

func refresh() -> void:
	var hpf := clampf(GameState.hp / maxf(1.0, GameState.max_hp), 0.0, 1.0)
	_hp_bar.size.x = 282.0 * hpf
	_hp_bar.color = Color(0.18, 0.92, 0.45) if hpf > 0.45 else (Color(1.0, 0.72, 0.16) if hpf > 0.22 else Color(1.0, 0.22, 0.2))
	_shield_bar.size.x = 286.0 * clampf(GameState.shield / 75.0, 0.0, 1.0)
	_surge_bar.size.x = 178.0 * clampf(GameState.surge_energy / 100.0, 0.0, 1.0)
	_surge_bar.color = Color(0.0, 1.0, 1.0) if GameState.surge_energy >= 100.0 else Color(0.78, 0.3, 1.0)
	_lives_lbl.text = "LIVES: %d" % GameState.lives

	var wid := GameState.get_current_weapon()
	var def := WeaponDB.get_def(wid)
	var lv := int(GameState.weapon_levels.get(wid, 1))
	_weapon_lbl.text = "%s LV%d" % [str(def["short"]), lv]
	_weapon_lbl.add_theme_color_override("font_color", def["color"])
	_ammo_lbl.text = "INF" if bool(def["infinite"]) else str(int(GameState.weapon_ammo.get(wid, 0)))
	_grenade_lbl.text = "G:%d" % GameState.grenades

	var st := LevelDB.get_stage(GameState.current_stage)
	_stage_lbl.text = "STAGE %d: %s" % [GameState.current_stage, str(st["name"])]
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
	if _toast_t > 0.0:
		_toast_t -= delta
		if _toast_t <= 0.0:
			_toast_lbl.visible = false
	_fps_lbl.visible = bool(GameState.get_setting("show_fps", false))
	if _fps_lbl.visible:
		_fps_lbl.text = "FPS: %d" % Engine.get_frames_per_second()
