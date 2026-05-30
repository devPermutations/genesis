extends Control

const GameData = preload("res://scripts/game_data.gd")
const NumberFormat = preload("res://scripts/number_format.gd")
const GeneratorRow = preload("res://scripts/generator_row.gd")
const UniverseView = preload("res://scripts/universe_view.gd")
const CosmicTheme = preload("res://scripts/cosmic_theme.gd")
const SERIF := preload("res://fonts/InstrumentSerif-Regular.ttf")
const MONO_MED := preload("res://fonts/IBMPlexMono-Medium.ttf")

var _res_values := {}        # resource_id -> Label
var _rows := {}              # generator_id -> GeneratorRow
var _advance_button: Button
var _advance_hint: Label
var _era_title: Label

func _ready() -> void:
	theme = CosmicTheme.build()
	_build_ui()
	GameState.resources_changed.connect(_on_resources_changed)
	GameState.era_advanced.connect(_on_era_advanced)
	_refresh_rows_visibility()
	_on_resources_changed()

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_add_background()

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 30)
	add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 18)
	margin.add_child(col)

	col.add_child(_build_header())
	col.add_child(_build_resource_bar())
	col.add_child(_build_universe())
	col.add_child(_build_generators())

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
	h.add_child(right)
	return h

func _build_resource_bar() -> Control:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	for r in GameData.RESOURCES:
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
		bar.add_child(chip)
	return bar

func _build_universe() -> Control:
	var uni := UniverseView.new()
	uni.custom_minimum_size = Vector2(0, 240)
	uni.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return uni

func _build_generators() -> Control:
	var wrap := VBoxContainer.new()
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

func _on_era_advanced(_era: int) -> void:
	_refresh_rows_visibility()
	_on_resources_changed()

func _refresh_rows_visibility() -> void:
	for g in GameData.GENERATORS:
		_rows[g["id"]].visible = g["era"] <= GameState.current_era

func _on_advance_pressed() -> void:
	# advance_era() emits era_advanced -> _on_era_advanced, which refreshes the UI.
	GameState.advance_era()
