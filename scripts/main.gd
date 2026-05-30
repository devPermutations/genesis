extends Control

const GameData = preload("res://scripts/game_data.gd")
const NumberFormat = preload("res://scripts/number_format.gd")
const GeneratorRow = preload("res://scripts/generator_row.gd")
const UniverseView = preload("res://scripts/universe_view.gd")

var _res_labels := {}
var _rows := {}
var _advance_button: Button
var _era_label: Label

func _ready() -> void:
	_build_ui()
	GameState.resources_changed.connect(_on_resources_changed)
	GameState.era_advanced.connect(_on_era_advanced)
	_refresh_rows_visibility()
	_on_resources_changed()

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 8)
	add_child(root)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	root.add_child(top)
	for r in GameData.RESOURCES:
		var lbl := Label.new()
		lbl.text = "%s: 0" % r["name"]
		top.add_child(lbl)
		_res_labels[r["id"]] = lbl

	var era_bar := HBoxContainer.new()
	era_bar.add_theme_constant_override("separation", 12)
	root.add_child(era_bar)
	_era_label = Label.new()
	era_bar.add_child(_era_label)
	_advance_button = Button.new()
	_advance_button.text = "Advance Era"
	_advance_button.pressed.connect(_on_advance_pressed)
	era_bar.add_child(_advance_button)

	var universe := UniverseView.new()
	universe.custom_minimum_size = Vector2(0, 280)
	universe.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(universe)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for g in GameData.GENERATORS:
		var row := GeneratorRow.new()
		row.setup(g["id"])
		list.add_child(row)
		_rows[g["id"]] = row

func _on_resources_changed() -> void:
	for id in _res_labels:
		var meta := GameData.get_resource(id)
		_res_labels[id].text = "%s: %s" % [meta["name"], NumberFormat.format(GameState.resources[id])]
	_era_label.text = "Era: " + GameData.get_era(GameState.current_era)["name"]
	_advance_button.disabled = not GameState.can_advance_era()

func _on_era_advanced(_era: int) -> void:
	_refresh_rows_visibility()
	_on_resources_changed()

func _refresh_rows_visibility() -> void:
	for g in GameData.GENERATORS:
		_rows[g["id"]].visible = g["era"] <= GameState.current_era

func _on_advance_pressed() -> void:
	# advance_era() emits era_advanced -> _on_era_advanced, which refreshes the UI.
	GameState.advance_era()
