extends PanelContainer

const GameData = preload("res://scripts/game_data.gd")
const NumberFormat = preload("res://scripts/number_format.gd")
const CosmicTheme = preload("res://scripts/cosmic_theme.gd")
const MONO_MED := preload("res://fonts/IBMPlexMono-Medium.ttf")

var _id: String
var _title: Label
var _sub: Label
var _buy: Button

func setup(generator_id: String) -> void:
	_id = generator_id

func _ready() -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	add_child(h)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	h.add_child(info)

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 9)
	var g := GameData.get_generator(_id)
	title_row.add_child(CosmicTheme.make_dot(CosmicTheme.resource_color(g["produces"]), 8))
	_title = Label.new()
	_title.add_theme_font_override("font", MONO_MED)
	_title.add_theme_font_size_override("font_size", 15)
	_title.add_theme_color_override("font_color", CosmicTheme.INK)
	title_row.add_child(_title)
	info.add_child(title_row)

	_sub = Label.new()
	_sub.add_theme_font_size_override("font_size", 12)
	_sub.add_theme_color_override("font_color", CosmicTheme.DIM)
	info.add_child(_sub)

	_buy = Button.new()
	_buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_buy.pressed.connect(_on_buy)
	h.add_child(_buy)

	GameState.resources_changed.connect(_refresh)
	_refresh()

func _on_buy() -> void:
	GameState.buy(_id)

func _refresh() -> void:
	var g := GameData.get_generator(_id)
	var owned: int = GameState.owned[_id]
	var produces: String = GameData.get_resource(g["produces"])["name"]
	var cost_res: String = GameData.get_resource(g["cost_resource"])["name"]
	_title.text = "%s   ×%d" % [g["name"], owned]
	_sub.text = "+%s %s / sec" % [str(g["base_rate"]), produces]
	_buy.text = "%s %s" % [NumberFormat.format(GameState.cost_of(_id)), cost_res]
	_buy.disabled = not GameState.can_buy(_id)
