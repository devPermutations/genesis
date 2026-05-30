extends Control

# Big Bang title screen: a one-shot particle explosion from the singularity that
# settles into a drifting hot-plasma mist, with the title + Begin fading in.

const CosmicTheme = preload("res://scripts/cosmic_theme.gd")
const SERIF := preload("res://fonts/InstrumentSerif-Regular.ttf")

var _bg: TextureRect
var _plasma: CPUParticles2D
var _flash: Sprite2D
var _explosion: CPUParticles2D
var _content: VBoxContainer

func _ready() -> void:
	theme = CosmicTheme.build()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var soft := _soft_texture(64)

	_add_background()
	_plasma = _make_plasma(soft)
	add_child(_plasma)
	_flash = _make_flash(soft)
	add_child(_flash)
	_explosion = _make_explosion(soft)
	add_child(_explosion)
	_build_content()

	resized.connect(_reposition)
	_reposition()
	_run_sequence()

# --- visuals --------------------------------------------------------------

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

# Soft round particle (white core fading to transparent) so bursts/mist look glowing.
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
	f.modulate = Color(1, 1, 0.95, 0.0)
	f.scale = Vector2(3, 3)
	return f

func _make_explosion(tex: Texture2D) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = tex
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 260
	p.lifetime = 2.6
	p.direction = Vector2.ZERO
	p.spread = 180.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 180.0
	p.initial_velocity_max = 560.0
	p.damping_min = 40.0
	p.damping_max = 95.0
	p.scale_amount_min = 2.5
	p.scale_amount_max = 7.0
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	ramp.colors = PackedColorArray([Color(1, 1, 0.93, 1.0), Color(1, 0.55, 0.2, 0.9), Color(0.75, 0.2, 0.45, 0.0)])
	p.color_ramp = ramp
	return p

func _make_plasma(tex: Texture2D) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = tex
	p.emitting = false
	p.amount = 55
	p.lifetime = 3.6
	p.explosiveness = 0.0
	p.direction = Vector2.ZERO
	p.spread = 180.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 8.0
	p.initial_velocity_max = 26.0
	p.scale_amount_min = 5.0
	p.scale_amount_max = 13.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 80.0
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	ramp.colors = PackedColorArray([Color(1, 0.62, 0.32, 0.0), Color(1, 0.45, 0.32, 0.11), Color(0.55, 0.3, 0.7, 0.0)])
	p.color_ramp = ramp
	p.modulate = Color(1, 1, 1, 0.0)
	return p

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
	_content.add_child(title)

	var tag := Label.new()
	tag.text = "FROM SINGULARITY TO STARLIGHT"
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_theme_color_override("font_color", CosmicTheme.DIM)
	tag.add_theme_font_size_override("font_size", 13)
	_content.add_child(tag)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 28)
	_content.add_child(spacer)

	var begin := Button.new()
	begin.text = "  Begin  "
	begin.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	begin.pressed.connect(_on_begin)
	_content.add_child(begin)

# --- layout & sequence ----------------------------------------------------

func _reposition() -> void:
	var c := size * 0.5
	if _plasma:
		_plasma.position = c
	if _explosion:
		_explosion.position = c
	if _flash:
		_flash.position = c

func _run_sequence() -> void:
	# t0: the bang — flash + explosion burst
	_explosion.emitting = true
	var fl := create_tween()
	fl.tween_property(_flash, "modulate:a", 0.9, 0.08)
	fl.tween_property(_flash, "modulate:a", 0.0, 0.9)
	create_tween().tween_property(_flash, "scale", Vector2(16, 16), 1.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	# ~0.9s: hot plasma mist condenses and fades in
	await get_tree().create_timer(0.9).timeout
	if not is_inside_tree():
		return
	_plasma.emitting = true
	create_tween().tween_property(_plasma, "modulate:a", 1.0, 1.6)

	# ~1.4s: title + Begin fade in
	await get_tree().create_timer(0.5).timeout
	if not is_inside_tree():
		return
	create_tween().tween_property(_content, "modulate:a", 1.0, 1.2)

func _on_begin() -> void:
	get_tree().change_scene_to_file("res://scenes/main.tscn")
