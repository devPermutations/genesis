# Cosmic-editorial UI theme, built in code so it stays version-safe and
# consistent with the project's preload-const pattern. Mirrors the web loader:
# warm off-white ink on deep space, monospace data with a serif for headers,
# dark glass panels, and an orange "ignition" accent on interaction.

const MONO := preload("res://fonts/IBMPlexMono-Regular.ttf")
const MONO_MED := preload("res://fonts/IBMPlexMono-Medium.ttf")
const SERIF := preload("res://fonts/InstrumentSerif-Regular.ttf")

const INK := Color(0.953, 0.937, 0.902)      # warm off-white
const DIM := Color(0.541, 0.573, 0.651)      # cool gray
const HOT := Color(1.0, 0.965, 0.902)        # white-hot
const ORANGE := Color(1.0, 0.541, 0.239)     # primordial fire
const VIOLET := Color(0.608, 0.482, 1.0)
const BLUE := Color(0.290, 0.471, 1.0)

const PANEL := Color(0.07, 0.082, 0.12, 0.66)
const PANEL_BORDER := Color(1.0, 1.0, 1.0, 0.07)

# Spectral identity per resource — a heat-to-cool-to-heat arc across the ladder.
const RESOURCE_COLORS := {
	"energy": Color(1.0, 0.541, 0.239),     # fire
	"quarks": Color(0.85, 0.30, 0.45),      # hot magenta
	"hydrogen": Color(0.42, 0.86, 0.92),    # cyan
	"helium": Color(0.55, 0.78, 1.0),       # pale blue
	"carbon": Color(0.52, 0.56, 0.62),      # graphite
	"oxygen": Color(0.40, 0.70, 1.0),       # sky blue
	"neon": Color(1.0, 0.45, 0.55),         # neon red
	"magnesium": Color(0.78, 0.85, 0.55),   # pale green
	"silicon": Color(0.72, 0.64, 0.50),     # sand
	"iron": Color(0.80, 0.50, 0.40),        # rust
	"heavy": Color(1.0, 0.83, 0.42),        # gold
}

static func resource_color(id: String) -> Color:
	return RESOURCE_COLORS.get(id, INK)

# A small glowing dot used to tag a resource everywhere it appears.
static func make_dot(color: Color, size: int = 8) -> Control:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(size)
	sb.shadow_color = Color(color.r, color.g, color.b, 0.55)
	sb.shadow_size = 5
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = Vector2(size, size)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

# "Armed" look for the Advance button once an era threshold is reached.
static func armed_button_style() -> StyleBoxFlat:
	return _sb(Color(0.24, 0.15, 0.07, 0.95), ORANGE, 1, 6, 16, 9)

static func _sb(bg: Color, border_c: Color, border_w: int, radius: int, pad_h: int, pad_v: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.set_border_width_all(border_w)
	s.border_color = border_c
	s.content_margin_left = pad_h
	s.content_margin_right = pad_h
	s.content_margin_top = pad_v
	s.content_margin_bottom = pad_v
	return s

static func build() -> Theme:
	var t := Theme.new()
	t.default_font = MONO
	t.default_font_size = 15
	t.set_color("font_color", "Label", INK)

	# Button — dark glass, ignites orange on hover/press, dims when unaffordable
	t.set_stylebox("normal", "Button", _sb(Color(0.10, 0.12, 0.18, 0.55), Color(1, 1, 1, 0.10), 1, 6, 16, 9))
	t.set_stylebox("hover", "Button", _sb(Color(0.18, 0.13, 0.09, 0.9), ORANGE, 1, 6, 16, 9))
	t.set_stylebox("pressed", "Button", _sb(Color(0.22, 0.14, 0.07, 0.95), ORANGE, 1, 6, 16, 9))
	t.set_stylebox("disabled", "Button", _sb(Color(0.07, 0.08, 0.11, 0.4), Color(1, 1, 1, 0.04), 1, 6, 16, 9))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_font("font", "Button", MONO_MED)
	t.set_font_size("font_size", "Button", 14)
	t.set_color("font_color", "Button", INK)
	t.set_color("font_hover_color", "Button", HOT)
	t.set_color("font_pressed_color", "Button", HOT)
	t.set_color("font_disabled_color", "Button", Color(0.45, 0.49, 0.58, 0.7))

	# PanelContainer — glass card (used for resource chips and generator rows)
	t.set_stylebox("panel", "PanelContainer", _sb(PANEL, PANEL_BORDER, 1, 8, 16, 13))

	# Slim, unobtrusive scrollbar
	var trough := _sb(Color(1, 1, 1, 0.03), Color(0, 0, 0, 0), 0, 4, 2, 2)
	var grabber := _sb(Color(1, 1, 1, 0.14), Color(0, 0, 0, 0), 0, 4, 2, 2)
	var grabber_hl := _sb(ORANGE, Color(0, 0, 0, 0), 0, 4, 2, 2)
	t.set_stylebox("scroll", "VScrollBar", trough)
	t.set_stylebox("grabber", "VScrollBar", grabber)
	t.set_stylebox("grabber_highlight", "VScrollBar", grabber_hl)
	t.set_stylebox("grabber_pressed", "VScrollBar", grabber_hl)

	return t
