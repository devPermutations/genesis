extends Control

const GameData = preload("res://scripts/game_data.gd")

const ERA_VISUALS := {
	"bigbang": {"color": Color(1.0, 0.95, 0.7), "amount": 90, "vel": 220.0, "scale": 3.0, "bg": Color(0.03, 0.0, 0.06)},
	"particles": {"color": Color(0.6, 0.8, 1.0), "amount": 220, "vel": 70.0, "scale": 2.0, "bg": Color(0.02, 0.02, 0.09)},
	"atoms": {"color": Color(0.7, 1.0, 0.75), "amount": 160, "vel": 35.0, "scale": 2.5, "bg": Color(0.0, 0.05, 0.05)},
	"clouds": {"color": Color(0.82, 0.6, 1.0), "amount": 130, "vel": 18.0, "scale": 6.0, "bg": Color(0.06, 0.02, 0.08)},
	"stars": {"color": Color(1.0, 0.9, 0.55), "amount": 70, "vel": 12.0, "scale": 4.0, "bg": Color(0.0, 0.0, 0.07)},
}

var _bg: ColorRect
var _particles: CPUParticles2D

func _ready() -> void:
	clip_contents = true
	_bg = ColorRect.new()
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_bg)
	_particles = CPUParticles2D.new()
	_particles.emitting = true
	_particles.one_shot = false
	_particles.lifetime = 2.0
	_particles.spread = 180.0
	_particles.direction = Vector2.ZERO
	_particles.gravity = Vector2.ZERO
	_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	_particles.emission_sphere_radius = 8.0
	add_child(_particles)
	resized.connect(_recenter)
	GameState.era_advanced.connect(_apply_era)
	_recenter()
	_apply_era(GameState.current_era)

func _recenter() -> void:
	if _particles:
		_particles.position = size * 0.5

func _apply_era(era_index: int) -> void:
	var key: String = GameData.get_era(era_index)["visual"]
	var v: Dictionary = ERA_VISUALS.get(key, ERA_VISUALS["bigbang"])
	_bg.color = v["bg"]
	_particles.color = v["color"]
	_particles.amount = int(v["amount"])
	_particles.initial_velocity_min = float(v["vel"]) * 0.5
	_particles.initial_velocity_max = float(v["vel"])
	_particles.scale_amount_min = float(v["scale"])
	_particles.scale_amount_max = float(v["scale"])
