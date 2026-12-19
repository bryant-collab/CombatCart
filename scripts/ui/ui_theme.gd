class_name WastelandUI
extends RefCounted

# Shared gritty wasteland UI styling helpers (rusted steel panels, amber headers, rivets).

const COL_BG := Color(0.11, 0.08, 0.07)
const COL_PANEL := Color(0.17, 0.13, 0.11, 0.94)
const COL_BORDER := Color(0.72, 0.38, 0.14)
const COL_ACCENT := Color(0.98, 0.62, 0.16)
const COL_SPECIAL := Color(1.0, 0.34, 0.14)
const COL_TEXT := Color(0.94, 0.89, 0.80)
const COL_MUTED := Color(0.68, 0.61, 0.54)


static func make_panel_style(border_color: Color = COL_BORDER, bg_color: Color = COL_PANEL) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = border_color
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(14)
	return sb


static func make_button(text: String, accent: Color = COL_BORDER, min_h: int = 42) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(0, min_h)
	btn.add_theme_font_size_override("font_size", 16)
	btn.add_theme_color_override("font_color", COL_TEXT)
	btn.add_theme_stylebox_override("normal", make_panel_style(accent, Color(0.22, 0.15, 0.12)))
	btn.add_theme_stylebox_override("hover", make_panel_style(COL_ACCENT, Color(0.32, 0.20, 0.14)))
	btn.add_theme_stylebox_override("pressed", make_panel_style(COL_ACCENT, Color(0.45, 0.24, 0.12)))
	btn.add_theme_stylebox_override("disabled", make_panel_style(Color(0.3, 0.26, 0.24), Color(0.14, 0.12, 0.11)))
	return btn


static func make_label(text: String, size: int = 16, color: Color = COL_TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


static func make_input(placeholder: String, initial_text: String = "") -> LineEdit:
	var le := LineEdit.new()
	le.placeholder_text = placeholder
	le.text = initial_text
	le.custom_minimum_size = Vector2(0, 38)
	le.add_theme_font_size_override("font_size", 15)
	le.add_theme_color_override("font_color", COL_TEXT)
	le.add_theme_stylebox_override("normal", make_panel_style(Color(0.45, 0.30, 0.20), Color(0.10, 0.08, 0.07)))
	return le
