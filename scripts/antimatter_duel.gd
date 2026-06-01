extends Control

# Matter-antimatter annihilation duel: a short cycle-start beat. The resting
# balance is set by Baryon Asymmetry (level 0 = total annihilation, nothing
# survives). Tapping nudges the surviving matter up to a cap. Emits
# finished(nudge_fraction) when the window ends or Skip is pressed; the caller
# applies the bonus via GameState.apply_antimatter_nudge.

const GameData = preload("res://scripts/game_data.gd")
const CosmicTheme = preload("res://scripts/cosmic_theme.gd")
const MONO_MED := preload("res://fonts/IBMPlexMono-Medium.ttf")

signal finished(nudge_fraction)

var _nudge := 0.0
var _elapsed := 0.0
var _active := false
var _baryon := 0
var _bar: Control
var _matter: ColorRect
var _anti: ColorRect
var _readout: Label

func start(baryon_level: int) -> void:
	_baryon = baryon_level
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.35)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(col)

	var title := Label.new()
	title.text = "ANNIHILATION"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", MONO_MED)
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", CosmicTheme.INK)
	col.add_child(title)

	_bar = Control.new()
	_bar.custom_minimum_size = Vector2(480, 30)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_matter = ColorRect.new()
	_matter.color = CosmicTheme.ORANGE
	_matter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.add_child(_matter)
	_anti = ColorRect.new()
	_anti.color = CosmicTheme.VIOLET
	_anti.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.add_child(_anti)
	col.add_child(_bar)

	_readout = Label.new()
	_readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_readout.add_theme_color_override("font_color", CosmicTheme.DIM)
	_readout.add_theme_font_size_override("font_size", 12)
	col.add_child(_readout)

	var hint := Label.new()
	hint.text = "TAP TO PUSH MATTER" if _baryon > 0 else "NO ASYMMETRY YET -- MATTER FULLY ANNIHILATES"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_color", CosmicTheme.DIM)
	hint.add_theme_font_size_override("font_size", 10)
	col.add_child(hint)

	var skip := Button.new()
	skip.text = "Skip"
	skip.flat = true
	skip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	skip.add_theme_color_override("font_color", CosmicTheme.DIM)
	skip.pressed.connect(_finish)
	col.add_child(skip)

	_active = true
	_update_bar()

func _gui_input(event: InputEvent) -> void:
	if not _active:
		return
	var tapped: bool = (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed)
	if tapped and _baryon > 0:
		_nudge = minf(_nudge + GameData.ANTIMATTER_TAP_STEP, GameData.ANTIMATTER_NUDGE_CAP)

func _process(delta: float) -> void:
	if not _active:
		return
	_elapsed += delta
	_update_bar()
	if _elapsed >= GameData.ANTIMATTER_DUEL_TIME:
		_finish()

func _update_bar() -> void:
	if _bar == null or _bar.size.x <= 0.0:
		return
	var w := _bar.size.x
	var h := _bar.size.y
	var front := 0.5
	if _baryon > 0:
		# cap at 0.96 so a sliver of antimatter never fully vanishes from the bar
		front = clampf(0.5 + float(_baryon) * 0.04 + _nudge * 0.5, 0.0, 0.96)
	_matter.position = Vector2(0, 0)
	_matter.size = Vector2(w * front, h)
	_anti.position = Vector2(w * front, 0)
	_anti.size = Vector2(w * (1.0 - front), h)
	if _baryon == 0:
		_readout.text = "TOTAL ANNIHILATION -- nothing survives"
	else:
		_readout.text = "+%d%% bonus matter" % int(round(_nudge * 100.0))

func _finish() -> void:
	if not _active:
		return
	_active = false
	finished.emit(_nudge)
