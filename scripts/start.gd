extends Control

# Big Bang opening: a flash at the singularity, then hyperinflation erupts a
# semi-liquid plasma outward (the `expand` shader uniform driven 0 -> 1), which
# settles into churning quantum-foam. Title + Begin fade in over it.

const CosmicTheme = preload("res://scripts/cosmic_theme.gd")
const SERIF := preload("res://fonts/InstrumentSerif-Regular.ttf")
const PLASMA_SHADER := preload("res://shaders/plasma.gdshader")

var _bg: TextureRect
var _plasma: ColorRect
var _mat: ShaderMaterial
var _flash: Sprite2D
var _content: VBoxContainer

func _ready() -> void:
	theme = CosmicTheme.build()
	set_anchors_preset(Control.PRESET_FULL_RECT)

	_add_background()
	_add_plasma()
	_flash = _make_flash(_soft_texture(64))
	add_child(_flash)
	_build_content()

	resized.connect(_on_resized)
	_on_resized()
	_run_sequence()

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
	_mat.set_shader_parameter("expand", 0.04)   # start as a singularity
	_mat.set_shader_parameter("churn", 1.0)
	_mat.set_shader_parameter("heat", 1.0)
	_mat.set_shader_parameter("seed", randf() * 100.0)
	_plasma = ColorRect.new()
	_plasma.set_anchors_preset(Control.PRESET_FULL_RECT)
	_plasma.material = _mat
	_plasma.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_plasma)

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

func _make_flash(tex: Texture2D) -> Sprite2D:
	var f := Sprite2D.new()
	f.texture = tex
	f.modulate = Color(1, 1, 0.96, 0.0)
	f.scale = Vector2(2, 2)
	return f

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

func _on_resized() -> void:
	if _mat:
		_mat.set_shader_parameter("field", size)
	if _flash:
		_flash.position = size * 0.5

func _run_sequence() -> void:
	# t0: the bang — a bright flash at the singularity.
	var fl := create_tween()
	fl.tween_property(_flash, "modulate:a", 1.0, 0.06)
	fl.tween_property(_flash, "modulate:a", 0.0, 1.1)
	create_tween().tween_property(_flash, "scale", Vector2(18, 18), 1.2) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	# Hyperinflation: erupt the plasma outward, fast then decelerating.
	var inflate := create_tween()
	inflate.tween_property(_mat, "shader_parameter/expand", 0.95, 1.5) \
		.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)

	# Title + Begin fade in once the foam has settled.
	await get_tree().create_timer(1.7).timeout
	if not is_inside_tree():
		return
	create_tween().tween_property(_content, "modulate:a", 1.0, 1.2)

func _on_begin() -> void:
	get_tree().change_scene_to_file("res://scenes/main.tscn")
