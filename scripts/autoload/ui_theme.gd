extends Node
## Cohesive Tactical-Military Sci-Fi UI Theme (StyleBoxFlat glass panels, neon bevels,
## crisp button states, styled sliders & scrollbars). 100% free & code-driven!

var theme: Theme

func _ready() -> void:
	theme = _build_theme()

func apply_to(ctrl: Control) -> void:
	if ctrl != null and theme != null:
		ctrl.theme = theme

func make_card(bg: Color = Color(0.055, 0.075, 0.13, 0.90), border: Color = Color(0.18, 0.65, 0.92, 0.55), radius: int = 10, border_w: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	sb.shadow_size = 8
	return sb

func make_primary_button_style(accent: Color = Color(0.95, 0.24, 0.18)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = accent.darkened(0.32)
	sb.border_color = accent.lightened(0.25)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	sb.shadow_color = Color(accent.r, accent.g, accent.b, 0.35)
	sb.shadow_size = 6
	return sb

func style_primary_button(btn: Button, accent: Color = Color(0.95, 0.24, 0.18)) -> void:
	btn.add_theme_stylebox_override("normal", make_primary_button_style(accent))
	btn.add_theme_stylebox_override("hover", make_primary_button_style(accent.lightened(0.16)))
	btn.add_theme_stylebox_override("pressed", make_primary_button_style(accent.darkened(0.18)))
	btn.add_theme_stylebox_override("focus", make_primary_button_style(accent.lightened(0.10)))
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.80))

func make_pill_panel(parent: Control, pos: Vector2, sz: Vector2, bg: Color = Color(0.055, 0.075, 0.13, 0.88), border: Color = Color(0.18, 0.65, 0.92, 0.55), radius: int = 10, border_w: int = 2) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = sz
	p.custom_minimum_size = sz
	p.add_theme_stylebox_override("panel", make_card(bg, border, radius, border_w))
	parent.add_child(p)
	return p

func _build_theme() -> Theme:
	var t := Theme.new()

	# Standard tactical slate button
	var btn_n := StyleBoxFlat.new()
	btn_n.bg_color = Color(0.09, 0.12, 0.20, 0.92)
	btn_n.border_color = Color(0.28, 0.52, 0.78, 0.72)
	btn_n.set_border_width_all(2)
	btn_n.set_corner_radius_all(8)
	btn_n.content_margin_left = 14
	btn_n.content_margin_right = 14
	btn_n.content_margin_top = 8
	btn_n.content_margin_bottom = 8
	btn_n.shadow_color = Color(0, 0, 0, 0.35)
	btn_n.shadow_size = 4

	var btn_h := btn_n.duplicate() as StyleBoxFlat
	btn_h.bg_color = Color(0.14, 0.20, 0.34, 0.96)
	btn_h.border_color = Color(0.0, 0.92, 1.0, 0.95)

	var btn_p := btn_n.duplicate() as StyleBoxFlat
	btn_p.bg_color = Color(0.06, 0.24, 0.36, 0.98)
	btn_p.border_color = Color(1.0, 0.82, 0.22, 1.0)

	var btn_d := btn_n.duplicate() as StyleBoxFlat
	btn_d.bg_color = Color(0.06, 0.07, 0.10, 0.55)
	btn_d.border_color = Color(0.25, 0.28, 0.35, 0.45)

	t.set_stylebox("normal", "Button", btn_n)
	t.set_stylebox("hover", "Button", btn_h)
	t.set_stylebox("pressed", "Button", btn_p)
	t.set_stylebox("focus", "Button", btn_h)
	t.set_stylebox("disabled", "Button", btn_d)
	t.set_color("font_color", "Button", Color(0.93, 0.96, 1.0))
	t.set_color("font_hover_color", "Button", Color(1.0, 1.0, 1.0))
	t.set_color("font_pressed_color", "Button", Color(1.0, 0.90, 0.45))

	# Clean readable drop shadow on all Labels
	t.set_color("font_shadow_color", "Label", Color(0.0, 0.0, 0.0, 0.65))
	t.set_constant("shadow_offset_x", "Label", 1)
	t.set_constant("shadow_offset_y", "Label", 1)

	# Sleek HSlider track & fill
	var sl_bg := StyleBoxFlat.new()
	sl_bg.bg_color = Color(0.10, 0.13, 0.22, 0.95)
	sl_bg.border_color = Color(0.25, 0.45, 0.68, 0.65)
	sl_bg.set_border_width_all(1)
	sl_bg.set_corner_radius_all(5)
	sl_bg.content_margin_top = 5
	sl_bg.content_margin_bottom = 5

	var sl_fill := StyleBoxFlat.new()
	sl_fill.bg_color = Color(0.0, 0.86, 1.0, 0.92)
	sl_fill.set_corner_radius_all(5)
	sl_fill.content_margin_top = 5
	sl_fill.content_margin_bottom = 5

	t.set_stylebox("slider", "HSlider", sl_bg)
	t.set_stylebox("grabber_area", "HSlider", sl_fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", sl_fill)
	return t
