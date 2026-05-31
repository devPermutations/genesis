extends Control

const GameData = preload("res://scripts/game_data.gd")
const PLASMA_SHADER := preload("res://shaders/plasma.gdshader")

# The Big Bang plasma cools and fades as the universe evolves; particles
# condense out of it once we reach Particle Soup. Each entry: heat, churn, alpha.
const ERA_PLASMA := {
	"bigbang": {"heat": 1.15, "churn": 1.3, "alpha": 1.0},
	"particles": {"heat": 0.6, "churn": 0.7, "alpha": 0.5},
	"atoms": {"heat": 0.4, "churn": 0.5, "alpha": 0.0},
	"clouds": {"heat": 0.4, "churn": 0.5, "alpha": 0.0},
	"stars": {"heat": 0.4, "churn": 0.5, "alpha": 0.0},
}

const ERA_VISUALS := {
	"bigbang": {"color": Color(1.0, 0.95, 0.7), "amount": 90, "vel": 220.0, "scale": 3.0, "bg": Color(0.03, 0.0, 0.06)},
	"particles": {"color": Color(0.6, 0.8, 1.0), "amount": 220, "vel": 70.0, "scale": 2.0, "bg": Color(0.02, 0.02, 0.09)},
	"atoms": {"color": Color(0.7, 1.0, 0.75), "amount": 160, "vel": 35.0, "scale": 2.5, "bg": Color(0.0, 0.05, 0.05)},
	"clouds": {"color": Color(0.82, 0.6, 1.0), "amount": 130, "vel": 18.0, "scale": 6.0, "bg": Color(0.06, 0.02, 0.08)},
	"stars": {"color": Color(1.0, 0.9, 0.55), "amount": 70, "vel": 12.0, "scale": 4.0, "bg": Color(0.0, 0.0, 0.07)},
}

# Real-photo backdrop per era, crossfading as the universe evolves: empty at the
# Big Bang, then structure emerges — diffuse matter, gas clouds, then stars with
# galaxies in the distance. Each entry: texture, relative position, scale, alpha, spin.
const ERA_BACKDROPS := {
	"bigbang": [],
	"particles": [
		{"tex": "res://assets/sprites/Seyfert-1.png", "rel": Vector2(0.82, 0.28), "scale": 0.22, "alpha": 0.22, "spin": 0.02},
		{"tex": "res://assets/sprites/Spiral_Galaxy-1.png", "rel": Vector2(0.18, 0.74), "scale": 0.20, "alpha": 0.20, "spin": -0.015},
	],
	"atoms": [
		{"tex": "res://assets/sprites/Irregular-1.png", "rel": Vector2(0.5, 0.5), "scale": 0.46, "alpha": 0.40, "spin": 0.012},
		{"tex": "res://assets/sprites/Lenticular-1.png", "rel": Vector2(0.83, 0.72), "scale": 0.24, "alpha": 0.24, "spin": -0.016},
	],
	"clouds": [
		{"tex": "res://assets/sprites/The_Helix_Nebula-1.png", "rel": Vector2(0.5, 0.5), "scale": 0.60, "alpha": 0.62, "spin": 0.014},
		{"tex": "res://assets/sprites/Irregular-1.png", "rel": Vector2(0.16, 0.7), "scale": 0.26, "alpha": 0.26, "spin": -0.01},
		{"tex": "res://assets/sprites/Spiral_Galaxy-1.png", "rel": Vector2(0.85, 0.26), "scale": 0.22, "alpha": 0.22, "spin": 0.018},
	],
	"stars": [
		{"tex": "res://assets/sprites/Sun_Emits_Flare.png", "rel": Vector2(0.5, 0.52), "scale": 0.62, "alpha": 0.70, "spin": 0.006},
		{"tex": "res://assets/sprites/Spiral_Galaxy-1.png", "rel": Vector2(0.84, 0.27), "scale": 0.26, "alpha": 0.34, "spin": 0.02},
		{"tex": "res://assets/sprites/Lenticular-1.png", "rel": Vector2(0.15, 0.74), "scale": 0.28, "alpha": 0.30, "spin": -0.016},
		{"tex": "res://assets/sprites/Seyfert-1.png", "rel": Vector2(0.5, 0.16), "scale": 0.20, "alpha": 0.24, "spin": 0.022},
	],
}

var _bg: ColorRect
var _plasma: ColorRect
var _plasma_mat: ShaderMaterial
var _backdrop_layer: Node2D
var _particles: CPUParticles2D
var _backdrop: Array = []   # current era's [{node, rel, spin}]

func _ready() -> void:
	clip_contents = true
	_bg = ColorRect.new()
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_bg)

	# Big Bang plasma medium (behind everything else, in front of the bg).
	_plasma_mat = ShaderMaterial.new()
	_plasma_mat.shader = PLASMA_SHADER
	_plasma_mat.set_shader_parameter("expand", 1.2)   # already inflated in-game
	_plasma_mat.set_shader_parameter("seed", randf() * 100.0)
	_plasma = ColorRect.new()
	_plasma.set_anchors_preset(Control.PRESET_FULL_RECT)
	_plasma.material = _plasma_mat
	_plasma.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plasma.modulate = Color(1, 1, 1, 0.0)
	add_child(_plasma)

	# Backdrop layer sits below the particles (added first as a sibling).
	_backdrop_layer = Node2D.new()
	add_child(_backdrop_layer)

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

func _process(delta: float) -> void:
	for g in _backdrop:
		g["node"].rotation += float(g["spin"]) * delta

func arm_singularity() -> void:
	# Hold the plasma as a hot point until the Big Bang is triggered.
	_plasma_mat.set_shader_parameter("expand", 0.03)

func erupt(duration: float) -> void:
	# Hyperinflation: swell the singularity out until it fills the universe.
	create_tween().tween_property(_plasma_mat, "shader_parameter/expand", 1.2, duration) \
		.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)

func _recenter() -> void:
	if _particles:
		_particles.position = size * 0.5
	if _plasma_mat:
		_plasma_mat.set_shader_parameter("field", size)
	for g in _backdrop:
		g["node"].position = size * g["rel"]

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
	# Particles haven't condensed yet during the Big Bang — they generate once
	# we reach Particle Soup. Plasma is the whole show at the Big Bang.
	_particles.emitting = key != "bigbang"

	# Cool and fade the plasma per era.
	var pl: Dictionary = ERA_PLASMA.get(key, ERA_PLASMA["stars"])
	_plasma_mat.set_shader_parameter("heat", pl["heat"])
	_plasma_mat.set_shader_parameter("churn", pl["churn"])
	create_tween().tween_property(_plasma, "modulate:a", float(pl["alpha"]), 1.0)

	_set_backdrop(key)

func _set_backdrop(key: String) -> void:
	# Fade out and free the outgoing backdrop.
	for g in _backdrop:
		var old: Sprite2D = g["node"]
		var fade := create_tween()
		fade.tween_property(old, "modulate:a", 0.0, 0.6)
		fade.tween_callback(old.queue_free)
	_backdrop = []

	# Fade in the incoming backdrop.
	for cfg in ERA_BACKDROPS.get(key, []):
		var spr := Sprite2D.new()
		spr.texture = load(cfg["tex"])
		spr.scale = Vector2(cfg["scale"], cfg["scale"])
		spr.position = size * cfg["rel"]
		spr.modulate = Color(1, 1, 1, 0.0)
		_backdrop_layer.add_child(spr)
		var grow := create_tween()
		grow.tween_property(spr, "modulate:a", float(cfg["alpha"]), 0.8)
		_backdrop.append({"node": spr, "rel": cfg["rel"], "spin": cfg["spin"]})
