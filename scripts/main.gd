extends Control

const GameData = preload("res://scripts/game_data.gd")
const NumberFormat = preload("res://scripts/number_format.gd")
const GeneratorRow = preload("res://scripts/generator_row.gd")
const UniverseView = preload("res://scripts/universe_view.gd")
const AntimatterDuel = preload("res://scripts/antimatter_duel.gd")
const CosmicTheme = preload("res://scripts/cosmic_theme.gd")
const SERIF := preload("res://fonts/InstrumentSerif-Regular.ttf")
const MONO_MED := preload("res://fonts/IBMPlexMono-Medium.ttf")

var _res_values := {}        # resource_id -> Label
var _rows := {}              # generator_id -> GeneratorRow
var _advance_button: Button
var _advance_hint: Label
var _era_title: Label
var _insight_label: Label
var _crunch_button: Button
var _supernova_button: Button
var _constant_buttons := {}   # constant_id -> Button

var _uni: Control            # the persistent plasma/particles representation
var _bars: Array = []        # overlay panels that fade in after the Big Bang
var _intro: Control
var _intro_content: VBoxContainer
var _glow: Sprite2D
var _white: ColorRect
var _clear_btn: Button
var _pulse: Tween
var _igniting := false
var _dueling := false

func _ready() -> void:
	theme = CosmicTheme.build()
	_build_ui()
	GameState.resources_changed.connect(_on_resources_changed)
	GameState.era_advanced.connect(_on_era_advanced)
	GameState.insight_changed.connect(_refresh_meta)
	GameState.crunched.connect(func(_g): _refresh_meta())
	GameState.crunched.connect(func(_g): _play_duel())
	GameState.supernova_triggered.connect(func(_h): _refresh_meta())
	_refresh_rows_visibility()
	_on_resources_changed()
	# A fresh universe opens on the Big Bang intro; a saved one drops straight in.
	if _is_fresh():
		_begin_intro()

const PAD := 30.0
const HEADER_H := 86.0
const SIDE_GAP := 12.0

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_add_background()

	# The representation fills the whole screen; the UI floats over it.
	_uni = UniverseView.new()
	_uni.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_uni)

	# Header across the top.
	var header := _overlay_panel(_build_header())
	_anchor(header, 0.0, 1.0, PAD, -PAD, PAD, PAD + HEADER_H)
	add_child(header)

	# Structures bar, floating over the left 30%.
	var structures := _overlay_panel(_build_generators())
	_anchor(structures, 0.0, 0.30, PAD, -SIDE_GAP, PAD + HEADER_H + SIDE_GAP, -PAD)
	add_child(structures)

	# Resources bar, floating over the right 20%.
	var resources := _overlay_panel(_build_resource_rail())
	_anchor(resources, 0.80, 1.0, SIDE_GAP, -PAD, PAD + HEADER_H + SIDE_GAP, -PAD)
	add_child(resources)

	_bars = [header, structures, resources]

func _anchor(c: Control, a_left: float, a_right: float, o_left: float, o_right: float, o_top: float, o_bottom: float) -> void:
	c.anchor_left = a_left
	c.anchor_right = a_right
	c.anchor_top = 0.0
	c.anchor_bottom = 1.0 if o_bottom < 0.0 else 0.0
	c.offset_left = o_left
	c.offset_right = o_right
	c.offset_top = o_top
	c.offset_bottom = o_bottom

func _overlay_panel(content: Control) -> PanelContainer:
	# A translucent dark bar that lets the plasma glow through behind it.
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.035, 0.07, 0.7)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", sb)
	p.modulate = Color(1, 1, 1, 0.4)   # slight translucency over the representation
	p.add_child(content)
	return p

func _add_background() -> void:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	grad.colors = PackedColorArray([Color(0.04, 0.055, 0.10), Color(0.025, 0.03, 0.06), Color(0.012, 0.012, 0.03)])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_from = Vector2(0.35, 0.0)
	tex.fill_to = Vector2(0.65, 1.0)
	tex.width = 16
	tex.height = 256
	var bg := TextureRect.new()
	bg.texture = tex
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

func _build_header() -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 0)
	var kicker := Label.new()
	kicker.text = "AN IDLE COSMOLOGY"
	kicker.add_theme_color_override("font_color", CosmicTheme.DIM)
	kicker.add_theme_font_size_override("font_size", 11)
	left.add_child(kicker)
	_era_title = Label.new()
	_era_title.add_theme_font_override("font", SERIF)
	_era_title.add_theme_font_size_override("font_size", 40)
	_era_title.add_theme_color_override("font_color", CosmicTheme.INK)
	left.add_child(_era_title)
	_insight_label = Label.new()
	_insight_label.add_theme_color_override("font_color", CosmicTheme.VIOLET)
	_insight_label.add_theme_font_size_override("font_size", 12)
	left.add_child(_insight_label)
	h.add_child(left)

	var right := VBoxContainer.new()
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	right.add_theme_constant_override("separation", 4)
	_advance_button = Button.new()
	_advance_button.text = "Ignite Next Era"
	_advance_button.pressed.connect(_on_advance_pressed)
	right.add_child(_advance_button)
	_advance_hint = Label.new()
	_advance_hint.add_theme_color_override("font_color", CosmicTheme.DIM)
	_advance_hint.add_theme_font_size_override("font_size", 11)
	_advance_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(_advance_hint)
	_crunch_button = Button.new()
	_crunch_button.text = "Collapse Universe"
	_crunch_button.pressed.connect(_on_crunch_pressed)
	right.add_child(_crunch_button)
	_supernova_button = Button.new()
	_supernova_button.text = "Trigger Supernova"
	_supernova_button.pressed.connect(_on_supernova_pressed)
	right.add_child(_supernova_button)
	h.add_child(right)
	return h

func _build_resource_rail() -> Control:
	var wrap := VBoxContainer.new()
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.size_flags_stretch_ratio = 20.0
	wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	wrap.add_theme_constant_override("separation", 8)
	var kicker := Label.new()
	kicker.text = "RESOURCES"
	kicker.add_theme_color_override("font_color", CosmicTheme.DIM)
	kicker.add_theme_font_size_override("font_size", 11)
	wrap.add_child(kicker)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 8)
	for r in GameData.RESOURCES:
		col.add_child(_make_resource_chip(r))
	var ck := Label.new()
	ck.text = "CONSTANTS"
	ck.add_theme_color_override("font_color", CosmicTheme.DIM)
	ck.add_theme_font_size_override("font_size", 11)
	col.add_child(ck)
	for c in GameData.CONSTANTS:
		col.add_child(_make_constant_row(c))
	scroll.add_child(col)
	wrap.add_child(scroll)
	return wrap

func _make_resource_chip(r: Dictionary) -> Control:
	var chip := PanelContainer.new()
	chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	chip.add_child(v)
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 6)
	name_row.add_child(CosmicTheme.make_dot(CosmicTheme.resource_color(r["id"]), 7))
	var name_l := Label.new()
	name_l.text = (r["name"] as String).to_upper()
	name_l.add_theme_color_override("font_color", CosmicTheme.DIM)
	name_l.add_theme_font_size_override("font_size", 10)
	name_row.add_child(name_l)
	v.add_child(name_row)
	var val_l := Label.new()
	val_l.text = "0"
	val_l.add_theme_font_override("font", MONO_MED)
	val_l.add_theme_font_size_override("font_size", 19)
	val_l.add_theme_color_override("font_color", CosmicTheme.INK)
	v.add_child(val_l)
	_res_values[r["id"]] = val_l
	return chip

func _make_constant_row(c: Dictionary) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	var name_l := Label.new()
	name_l.text = c["name"]
	name_l.add_theme_font_override("font", MONO_MED)
	name_l.add_theme_font_size_override("font_size", 12)
	name_l.add_theme_color_override("font_color", CosmicTheme.INK)
	name_l.tooltip_text = c["desc"]
	box.add_child(name_l)
	var btn := Button.new()
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.pressed.connect(_on_buy_constant.bind(c["id"]))
	box.add_child(btn)
	_constant_buttons[c["id"]] = btn
	return box

func _build_generators() -> Control:
	var wrap := VBoxContainer.new()
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.size_flags_stretch_ratio = 30.0
	wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	wrap.add_theme_constant_override("separation", 8)
	var kicker := Label.new()
	kicker.text = "STRUCTURES"
	kicker.add_theme_color_override("font_color", CosmicTheme.DIM)
	kicker.add_theme_font_size_override("font_size", 11)
	wrap.add_child(kicker)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	for g in GameData.GENERATORS:
		var row := GeneratorRow.new()
		row.setup(g["id"])
		list.add_child(row)
		_rows[g["id"]] = row
	wrap.add_child(scroll)
	return wrap

func _on_resources_changed() -> void:
	for id in _res_values:
		_res_values[id].text = NumberFormat.format(GameState.resources[id])
	var era := GameData.get_era(GameState.current_era)
	_era_title.text = era["name"]
	var can := GameState.can_advance_era()
	if era["advance_resource"] == "":
		_advance_button.visible = false
		_advance_hint.text = "The first stars are burning"
	else:
		_advance_button.visible = true
		_advance_button.disabled = not can
		if can:
			_advance_hint.text = "Threshold reached"
			_advance_button.add_theme_stylebox_override("normal", CosmicTheme.armed_button_style())
			_advance_button.add_theme_color_override("font_color", CosmicTheme.HOT)
		else:
			var rn: String = GameData.get_resource(era["advance_resource"])["name"]
			_advance_hint.text = "Needs %s %s" % [NumberFormat.format(era["advance_amount"]), rn]
			_advance_button.remove_theme_stylebox_override("normal")
			_advance_button.remove_theme_color_override("font_color")
	_refresh_meta()

func _on_era_advanced(_era: int) -> void:
	_refresh_rows_visibility()
	_on_resources_changed()

func _refresh_rows_visibility() -> void:
	for g in GameData.GENERATORS:
		_rows[g["id"]].visible = g["era"] <= GameState.current_era

func _on_advance_pressed() -> void:
	# advance_era() emits era_advanced -> _on_era_advanced, which refreshes the UI.
	GameState.advance_era()

func _refresh_meta() -> void:
	_insight_label.text = "Insight  %d" % GameState.insight
	_crunch_button.disabled = not GameState.can_crunch()
	for id in _constant_buttons:
		var lvl: int = int(GameState.constants.get(id, 0))
		var cost: int = GameState.constant_cost_of(id)
		_constant_buttons[id].text = "Lv %d    %d" % [lvl, cost]
		_constant_buttons[id].disabled = not GameState.can_buy_constant(id)
	_supernova_button.disabled = not GameState.can_supernova()

func _on_crunch_pressed() -> void:
	GameState.crunch()

func _on_supernova_pressed() -> void:
	GameState.trigger_supernova()

func _on_buy_constant(id: String) -> void:
	GameState.buy_constant(id)

# --- Big Bang intro (same scene, so the plasma persists across the transition) ---

func _is_fresh() -> bool:
	if GameState.current_era != 0:
		return false
	for g in GameData.GENERATORS:
		if GameState.owned[g["id"]] > 0:
			return false
	return true

func _begin_intro() -> void:
	_uni.arm_singularity()
	for bar in _bars:
		bar.visible = false
		bar.modulate.a = 0.0
	_build_intro()
	resized.connect(_layout_intro)
	_layout_intro()
	create_tween().tween_property(_intro_content, "modulate:a", 1.0, 1.2)
	_start_pulse()

func _build_intro() -> void:
	_intro = Control.new()
	_intro.set_anchors_preset(Control.PRESET_FULL_RECT)
	_intro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_intro)

	_glow = Sprite2D.new()
	_glow.texture = _soft_texture(96)
	_glow.modulate = Color(1.0, 0.95, 0.88, 0.9)
	_glow.scale = Vector2(1.2, 1.2)
	_intro.add_child(_glow)

	_intro_content = VBoxContainer.new()
	_intro_content.set_anchors_preset(Control.PRESET_FULL_RECT)
	_intro_content.alignment = BoxContainer.ALIGNMENT_CENTER
	_intro_content.add_theme_constant_override("separation", 8)
	_intro_content.modulate = Color(1, 1, 1, 0.0)
	_intro_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro.add_child(_intro_content)

	var title := Label.new()
	title.text = "Genesis"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", SERIF)
	title.add_theme_font_size_override("font_size", 104)
	title.add_theme_color_override("font_color", CosmicTheme.INK)
	title.add_theme_constant_override("outline_size", 10)
	title.add_theme_color_override("font_outline_color", Color(0.02, 0.0, 0.04, 0.85))
	_intro_content.add_child(title)

	var tag := Label.new()
	tag.text = "FROM SINGULARITY TO STARLIGHT"
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_theme_color_override("font_color", CosmicTheme.INK)
	tag.add_theme_font_size_override("font_size", 13)
	tag.add_theme_constant_override("outline_size", 6)
	tag.add_theme_color_override("font_outline_color", Color(0.02, 0.0, 0.04, 0.8))
	_intro_content.add_child(tag)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 28)
	_intro_content.add_child(spacer)

	var begin := Button.new()
	begin.text = "  Begin  "
	begin.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	begin.pressed.connect(_ignite)
	_intro_content.add_child(begin)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 14)
	_intro_content.add_child(gap)

	_clear_btn = Button.new()
	_clear_btn.text = "Clear data"
	_clear_btn.flat = true
	_clear_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_clear_btn.add_theme_font_size_override("font_size", 12)
	_clear_btn.add_theme_color_override("font_color", CosmicTheme.DIM)
	_clear_btn.pressed.connect(_on_clear)
	_intro_content.add_child(_clear_btn)

	# White detonation flash, topmost so the bang whites out the whole screen.
	_white = ColorRect.new()
	_white.color = Color(1, 1, 1, 1)
	_white.set_anchors_preset(Control.PRESET_FULL_RECT)
	_white.modulate = Color(1, 1, 1, 0.0)
	_white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro.add_child(_white)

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

func _layout_intro() -> void:
	if _glow:
		_glow.position = size * 0.5

func _start_pulse() -> void:
	_pulse = create_tween().set_loops()
	_pulse.tween_property(_glow, "scale", Vector2(1.5, 1.5), 1.4) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_pulse.tween_property(_glow, "scale", Vector2(1.2, 1.2), 1.4) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _ignite() -> void:
	if _igniting:
		return
	_igniting = true
	if _pulse:
		_pulse.kill()

	create_tween().tween_property(_intro_content, "modulate:a", 0.0, 0.3)
	var g := create_tween()
	g.tween_property(_glow, "scale", Vector2(7, 7), 0.28) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	g.parallel().tween_property(_glow, "modulate:a", 0.0, 0.32)

	var w := create_tween()
	w.tween_property(_white, "modulate:a", 1.0, 0.12) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	w.tween_property(_white, "modulate:a", 0.0, 1.6) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	# The persistent plasma erupts -- same object, no scene swap, no black flash.
	_uni.erupt(2.8)

	# As the foam forms, matter and antimatter annihilate -- the duel.
	await get_tree().create_timer(1.4).timeout
	if not is_inside_tree():
		return
	await _play_duel()
	if not is_inside_tree():
		return

	# Once the universe has formed, the bars rise from invisible to 80%.
	for bar in _bars:
		bar.visible = true
		create_tween().tween_property(bar, "modulate:a", 0.8, 1.4)

	await get_tree().create_timer(1.0).timeout
	if is_instance_valid(_intro):
		_intro.queue_free()

func _play_duel() -> void:
	if _dueling:
		return
	_dueling = true
	var duel := AntimatterDuel.new()
	add_child(duel)
	duel.start(int(GameState.constants.get("baryon_asymmetry", 0)))
	var frac: float = await duel.finished
	GameState.apply_antimatter_nudge(frac)
	if is_instance_valid(duel):
		duel.queue_free()
	_dueling = false

func _on_clear() -> void:
	GameState.clear_save()
	_clear_btn.text = "Data cleared"
	await get_tree().create_timer(1.2).timeout
	if is_instance_valid(_clear_btn):
		_clear_btn.text = "Clear data"
