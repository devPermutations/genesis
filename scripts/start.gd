extends Control

# Title screen sits on a quiet singularity: a single hot point pulsing in the
# dark, with the title above it. Pressing Begin IS the Big Bang -- a white flash
# detonates, hyperinflation erupts the plasma outward (the `expand` shader
# uniform driven 0 -> 1) into churning quantum-foam, then we fall into the game.

const CosmicTheme = preload("res://scripts/cosmic_theme.gd")
const SERIF := preload("res://fonts/InstrumentSerif-Regular.ttf")
const PLASMA_SHADER := preload("res://shaders/plasma.gdshader")

var _bg: TextureRect
var _plasma: ColorRect
var _mat: ShaderMaterial
var _glow: Sprite2D
var _white: ColorRect
var _content: VBoxContainer
var _clear_btn: Button
var _pulse: Tween
var _igniting := false

func _ready() -> void:
	theme = CosmicTheme.build()
	set_anchors_preset(Control.PRESET_FULL_RECT)

	_add_background()
	_add_plasma()
	_add_singularity()
	_build_content()
	_add_white()

	resized.connect(_on_resized)
	_on_resized()

	# Reveal the title over the resting singularity; the universe waits.
	create_tween().tween_property(_content, "modulate:a", 1.0, 1.2)
	_start_pulse()

func _add_background() -> void:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 1.0])
	g.colors = PackedColorArray([Color(0.03, 0.015, 0.05), Color(0.004, 0.004, 0.02)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	_bg = TextureRect.new()
	_bg.texture = tex
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.stretch_mode = TextureRect.STRETCH_SCALE
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg)

func _add_plasma() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = PLASMA_SHADER
	_mat.set_shader_parameter("expand", 0.03)   # a singularity: a point, not yet a universe
	_mat.set_shader_parameter("churn", 1.0)
	_mat.set_shader_parameter("heat", 1.0)
	_mat.set_shader_parameter("seed", randf() * 100.0)
	_plasma = ColorRect.new()
	_plasma.set_anchors_preset(Control.PRESET_FULL_RECT)
	_plasma.material = _mat
	_plasma.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_plasma)

func _add_singularity() -> void:
	# A soft hot point marking the singularity, sitting over the seed of plasma.
	_glow = Sprite2D.new()
	_glow.texture = _soft_texture(96)
	_glow.modulate = Color(1.0, 0.95, 0.88, 0.9)
	_glow.scale = Vector2(1.2, 1.2)
	add_child(_glow)

func _add_white() -> void:
	# Full-screen white detonation flash, dark until ignition. Topmost.
	_white = ColorRect.new()
	_white.color = Color(1, 1, 1, 1)
	_white.set_anchors_preset(Control.PRESET_FULL_RECT)
	_white.modulate = Color(1, 1, 1, 0.0)
	_white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_white)

func _soft_texture(s: int) -> Texture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0.0)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	gt.width = s
	gt.height = s
	return gt

func _build_content() -> void:
	_content = VBoxContainer.new()
	_content.set_anchors_preset(Control.PRESET_FULL_RECT)
	_content.alignment = BoxContainer.ALIGNMENT_CENTER
	_content.add_theme_constant_override("separation", 8)
	_content.modulate = Color(1, 1, 1, 0.0)
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_content)

	var title := Label.new()
	title.text = "Genesis"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", SERIF)
	title.add_theme_font_size_override("font_size", 104)
	title.add_theme_color_override("font_color", CosmicTheme.INK)
	title.add_theme_constant_override("outline_size", 10)
	title.add_theme_color_override("font_outline_color", Color(0.02, 0.0, 0.04, 0.85))
	_content.add_child(title)

	var tag := Label.new()
	tag.text = "FROM SINGULARITY TO STARLIGHT"
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_theme_color_override("font_color", CosmicTheme.INK)
	tag.add_theme_font_size_override("font_size", 13)
	tag.add_theme_constant_override("outline_size", 6)
	tag.add_theme_color_override("font_outline_color", Color(0.02, 0.0, 0.04, 0.8))
	_content.add_child(tag)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 28)
	_content.add_child(spacer)

	var begin := Button.new()
	begin.text = "  Begin  "
	begin.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	begin.pressed.connect(_on_begin)
	_content.add_child(begin)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 14)
	_content.add_child(gap)

	_clear_btn = Button.new()
	_clear_btn.text = "Clear data"
	_clear_btn.flat = true
	_clear_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_clear_btn.add_theme_font_size_override("font_size", 12)
	_clear_btn.add_theme_color_override("font_color", CosmicTheme.DIM)
	_clear_btn.pressed.connect(_on_clear)
	_content.add_child(_clear_btn)

func _on_resized() -> void:
	if _mat:
		_mat.set_shader_parameter("field", size)
	if _glow:
		_glow.position = size * 0.5

func _start_pulse() -> void:
	# Gentle breathing of the singularity while it waits to be ignited.
	_pulse = create_tween().set_loops()
	_pulse.tween_property(_glow, "scale", Vector2(1.5, 1.5), 1.4) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_pulse.tween_property(_glow, "scale", Vector2(1.2, 1.2), 1.4) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _on_clear() -> void:
	GameState.clear_save()
	_clear_btn.text = "Data cleared"
	await get_tree().create_timer(1.2).timeout
	if is_instance_valid(_clear_btn):
		_clear_btn.text = "Clear data"

func _on_begin() -> void:
	if _igniting:
		return
	_igniting = true
	if _pulse:
		_pulse.kill()

	# The title gives way; the singularity collapses into the flash.
	create_tween().tween_property(_content, "modulate:a", 0.0, 0.3)
	var g := create_tween()
	g.tween_property(_glow, "scale", Vector2(7, 7), 0.28) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	g.parallel().tween_property(_glow, "modulate:a", 0.0, 0.32)

	# The bang: a white detonation that blooms then slowly clears.
	var w := create_tween()
	w.tween_property(_white, "modulate:a", 1.0, 0.12) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	w.tween_property(_white, "modulate:a", 0.0, 1.6) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	# Hyperinflation: the plasma swells outward into churning quantum-foam.
	create_tween().tween_property(_mat, "shader_parameter/expand", 0.95, 2.8) \
		.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)

	# Fall into the newborn universe once the foam has fully formed.
	await get_tree().create_timer(3.2).timeout
	if not is_inside_tree():
		return
	get_tree().change_scene_to_file("res://scenes/main.tscn")
