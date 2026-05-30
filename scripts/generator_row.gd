extends HBoxContainer

const GameData = preload("res://scripts/game_data.gd")
const NumberFormat = preload("res://scripts/number_format.gd")

var _id: String
var _name_label: Label
var _buy_button: Button

func setup(generator_id: String) -> void:
	_id = generator_id

func _ready() -> void:
	add_theme_constant_override("separation", 12)
	_name_label = Label.new()
	_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(_name_label)
	_buy_button = Button.new()
	_buy_button.pressed.connect(_on_buy)
	add_child(_buy_button)
	GameState.resources_changed.connect(_refresh)
	GameState.owned_changed.connect(_refresh)
	_refresh()

func _on_buy() -> void:
	GameState.buy(_id)

func _refresh() -> void:
	var g := GameData.get_generator(_id)
	var owned: int = GameState.owned[_id]
	var cost := GameState.cost_of(_id)
	var produces: String = GameData.get_resource(g["produces"])["name"]
	var cost_res: String = GameData.get_resource(g["cost_resource"])["name"]
	_name_label.text = "%s  (x%d)   +%s %s/s" % [g["name"], owned, str(g["base_rate"]), produces]
	_buy_button.text = "Buy: %s %s" % [NumberFormat.format(cost), cost_res]
	_buy_button.disabled = not GameState.can_buy(_id)
