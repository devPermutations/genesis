extends PanelContainer

const GameData = preload("res://scripts/game_data.gd")
const NumberFormat = preload("res://scripts/number_format.gd")
const CosmicTheme = preload("res://scripts/cosmic_theme.gd")
const MONO_MED := preload("res://fonts/IBMPlexMono-Medium.ttf")

var _id: String
var _qty: Label
var _buy: Button

func setup(generator_id: String) -> void:
	_id = generator_id

func _ready() -> void:
	# Stacked card: title, then quantity, then cost. The output rate lives in a
	# hover tooltip so the card stays compact in the narrow structures column.
	var g := GameData.get_generator(_id)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(v)

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 9)
	title_row.mouse_filter = Control.MOUSE_FILTER_PASS
	title_row.add_child(CosmicTheme.make_dot(CosmicTheme.resource_color(g["produces"]), 8))
	var title := Label.new()
	title.text = g["name"]
	title.add_theme_font_override("font", MONO_MED)
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", CosmicTheme.INK)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.mouse_filter = Control.MOUSE_FILTER_PASS
	title_row.add_child(title)
	v.add_child(title_row)

	_qty = Label.new()
	_qty.add_theme_font_override("font", MONO_MED)
	_qty.add_theme_font_size_override("font_size", 12)
	_qty.add_theme_color_override("font_color", CosmicTheme.DIM)
	_qty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_qty.mouse_filter = Control.MOUSE_FILTER_PASS
	v.add_child(_qty)

	_buy = Button.new()
	_buy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_buy.pressed.connect(_on_buy)
	v.add_child(_buy)

	GameState.resources_changed.connect(_refresh)
	_refresh()

func _on_buy() -> void:
	GameState.buy(_id)

func _refresh() -> void:
	var g := GameData.get_generator(_id)
	var owned: int = GameState.owned[_id]
	var produces: String = GameData.get_resource(g["produces"])["name"]
	var cost_res: String = GameData.get_resource(g["cost_resource"])["name"]
	_qty.text = "×%d" % owned
	_buy.text = "%s %s" % [NumberFormat.format(GameState.cost_of(_id)), cost_res]
	_buy.disabled = not GameState.can_buy(_id)
	var consumes_id: String = g.get("consumes", "")
	if consumes_id == "":
		tooltip_text = "+%s %s / sec each" % [str(g["base_rate"]), produces]
	else:
		var consumes_name: String = GameData.get_resource(consumes_id)["name"]
		tooltip_text = "%s %s -> %s / sec each" % [str(g["base_rate"]), consumes_name, produces]
