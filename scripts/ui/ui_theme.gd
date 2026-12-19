class_name WastelandUI
extends RefCounted

# Shared gritty wasteland UI styling helpers: chamfered steel plates,
# riveted amber headers, drop shadows, and high-contrast HUD frames.

const COL_BG := Color(0.085, 0.065, 0.055)
const COL_PANEL := Color(0.145, 0.112, 0.095, 0.95)
const COL_HUD_BG := Color(0.08, 0.06, 0.05, 0.76)
const COL_BORDER := Color(0.72, 0.38, 0.14)
const COL_ACCENT := Color(0.98, 0.64, 0.16)
const COL_SPECIAL := Color(1.0, 0.34, 0.14)
const COL_TEXT := Color(0.95, 0.90, 0.82)
const COL_MUTED := Color(0.70, 0.63, 0.55)


static func make_panel_style(border_color: Color = COL_BORDER, bg_color: Color = COL_PANEL) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = border_color
	sb.border_width_left = 4
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 3
	sb.border_blend = true
	# Industrial chamfered corners
	sb.set_corner_radius_all(6)
	sb.corner_detail = 1
	sb.set_content_margin_all(14)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 3)
	return sb


static func make_hud_panel_style(accent_color: Color = COL_BORDER) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_HUD_BG
	sb.border_color = accent_color
	sb.border_width_left = 4
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 2
	sb.set_corner_radius_all(5)
	sb.corner_detail = 1
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.5)
	sb.shadow_size = 5
	sb.shadow_offset = Vector2(0, 2)
	return sb


static func make_button(text: String, accent: Color = COL_BORDER, min_h: int = 42) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(0, min_h)
	btn.add_theme_font_size_override("font_size", 16)
	btn.add_theme_color_override("font_color", COL_TEXT)
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.88))
	btn.add_theme_color_override("font_pressed_color", Color(1.0, 0.85, 0.55))
	btn.add_theme_color_override("font_disabled_color", Color(0.50, 0.45, 0.42))
	btn.add_theme_stylebox_override("normal", make_panel_style(accent, Color(0.20, 0.14, 0.11)))
	btn.add_theme_stylebox_override("hover", make_panel_style(COL_ACCENT, Color(0.30, 0.19, 0.13)))
	btn.add_theme_stylebox_override("pressed", make_panel_style(COL_ACCENT, Color(0.42, 0.22, 0.11)))
	btn.add_theme_stylebox_override("focus", make_panel_style(COL_ACCENT, Color(0.26, 0.17, 0.12)))
	btn.add_theme_stylebox_override("disabled", make_panel_style(Color(0.28, 0.24, 0.22), Color(0.12, 0.10, 0.09, 0.88)))
	return btn


static func make_label(text: String, size: int = 16, color: Color = COL_TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.55))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 2)
	return l


static func make_input(placeholder: String, initial_text: String = "") -> LineEdit:
	var le := LineEdit.new()
	le.placeholder_text = placeholder
	le.text = initial_text
	le.custom_minimum_size = Vector2(0, 38)
	le.add_theme_font_size_override("font_size", 15)
	le.add_theme_color_override("font_color", COL_TEXT)
	le.add_theme_stylebox_override("normal", make_panel_style(Color(0.48, 0.32, 0.20), Color(0.09, 0.07, 0.06)))
	le.add_theme_stylebox_override("focus", make_panel_style(COL_ACCENT, Color(0.12, 0.09, 0.08)))
	return le
