extends RefCounted
## Shared UI helpers: warm storybook panels and outlined labels.

const GOLD := Color(1.0, 0.82, 0.45)
const VIOLET := Color(0.75, 0.6, 1.0)
const CREAM := Color(0.98, 0.94, 0.86)


static func panel_style(alpha := 0.88) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.11, 0.09, 0.13, alpha)
	s.border_color = Color(0.85, 0.62, 0.32, 0.9)
	s.set_border_width_all(2)
	s.set_corner_radius_all(10)
	s.set_content_margin_all(16)
	return s


static func label(text := "", size := 18, color := CREAM) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 6)
	return l


## Anchors a control to a fraction of the screen (0..1 on each side).
static func place(c: Control, left: float, top: float, right: float, bottom: float) -> void:
	c.anchor_left = left
	c.anchor_top = top
	c.anchor_right = right
	c.anchor_bottom = bottom
	c.offset_left = 0
	c.offset_top = 0
	c.offset_right = 0
	c.offset_bottom = 0
