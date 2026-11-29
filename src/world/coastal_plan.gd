extends RefCounted

# Every chunk samples the same geography in world metres. The seed changes the
# shape of these corridors, while their connections and outlet stay fixed.
const Generator = preload("res://src/world/generator.gd")
const VERSION = 1
const MIN_COORD = -384.0
const MAX_COORD = 384.0
const SEA_LEVEL = 0.0
const ROAD_HEIGHT = 7.0
const SEA_REACH_Z = 145.0
const TERRAIN_SAMPLE_SPACING = 4.0

var bridge_center: Vector2
var bridge_half_span = 24.0
var confluence_z: float

var _river_origin: float
var _river_phase: float
var _tributary_phase: float
var _road_phase: float
var _shore_phase: float
var _shore_origin: float
var _land_noise: FastNoiseLite

static func create(seed: String) -> RefCounted:
	var plan = new()
	var key = "ev2/coastal/%d|%s|" % [VERSION, seed]
	# Both bridge abutments sit on terrain sample lines, so the collider
	# approaches meet the deck at its exact edges between samples.
	plan._river_origin = snappedf(lerpf(55.0, 78.0, _draw(key, "river-origin")), TERRAIN_SAMPLE_SPACING)
	plan._river_phase = TAU * _draw(key, "river-bends")
	plan._tributary_phase = TAU * _draw(key, "tributary-bends")
	plan._road_phase = TAU * _draw(key, "road-bends")
	plan._shore_phase = TAU * _draw(key, "shoreline")
	plan._shore_origin = lerpf(214.0, 222.0, _draw(key, "shore-origin"))
	plan.confluence_z = lerpf(-101.0, -82.0, _draw(key, "confluence"))
	var crossing_z = lerpf(11.0, 25.0, _draw(key, "bridge"))
	plan.bridge_center = Vector2(0.0, crossing_z)
	plan.bridge_center.x = plan.river_x(crossing_z)
	plan._land_noise = FastNoiseLite.new()
	plan._land_noise.seed = Generator.fnv(key + "terrain")
	plan._land_noise.frequency = 0.008
	plan._land_noise.fractal_octaves = 3
	return plan

static func contains(x: float, z: float) -> bool:
	return x >= MIN_COORD and x < MAX_COORD and z >= MIN_COORD and z < MAX_COORD

static func _draw(key: String, purpose: String) -> float:
	return float(Generator.fnv(key + purpose)) / 4294967295.0

func river_x(z: float) -> float:
	var along = z - bridge_center.y
	return _river_origin + 31.0 * (sin(along / 62.0 + _river_phase) - sin(_river_phase)) \
		+ 7.0 * (sin(along / 25.0 + _road_phase) - sin(_road_phase))

func tributary_x(z: float) -> float:
	var distance = maxf(0.0, confluence_z - z)
	var breakout = smoothstep(0.0, 108.0, distance)
	var separation = 31.0 + distance * 0.46 + 19.0 * sin(distance / 47.0 + _tributary_phase)
	return river_x(z) - breakout * separation

func road_z(x: float) -> float:
	var along = x - bridge_center.x
	var bends = 23.0 * (sin(along / 78.0 + _road_phase) - sin(_road_phase)) \
		+ 8.0 * (sin(along / 42.0 + _river_phase) - sin(_river_phase))
	var approach = smoothstep(bridge_half_span, bridge_half_span + 46.0, absf(along))
	return bridge_center.y + approach * bends

func shore_z(x: float) -> float:
	var broad = 20.0 * sin(x / 116.0 + _shore_phase)
	var headlands = 8.0 * sin(x / 43.0 - _river_phase) + 2.5 * sin(x / 19.0 + _road_phase)
	return _shore_origin + broad + headlands

func water_height(z: float) -> float:
	# Level tidal reach merges with the sea, including any mouth that shifts as
	# the coastline varies with the seed.
	return lerpf(5.3, SEA_LEVEL, smoothstep(MIN_COORD, SEA_REACH_Z, z))

func river_half_width(z: float) -> float:
	var variation = 1.1 * sin(z / 31.0 + _river_phase)
	return 8.4 + variation + 1.7 * smoothstep(confluence_z - 16.0, confluence_z + 70.0, z) \
		+ 5.4 * smoothstep(120.0, 245.0, z)

func tributary_half_width(z: float) -> float:
	var variation = 0.7 * sin(z / 28.0 + _tributary_phase)
	var width = 5.3 + variation + 1.5 * smoothstep(MIN_COORD, confluence_z, z)
	return lerpf(river_half_width(z), width, smoothstep(0.0, 26.0, confluence_z - z))

func _base_height(x: float, z: float) -> float:
	var inland = shore_z(x) - z
	var shore_slope = lerpf(0.067, 0.18, smoothstep(-0.55, 0.55, _land_noise.get_noise_2d(x, 297.0)))
	var shelf = clampf(inland * shore_slope, -14.0, 9.0)
	var broad = _land_noise.get_noise_2d(x, z)
	var fine = _land_noise.get_noise_2d(x * 3.5 + 550.0, z * 3.5)
	var hills = (7.0 + 9.0 * broad + 1.1 * fine) * smoothstep(27.0, 110.0, inland)
	var seabed = (2.1 * broad + 0.55 * fine) * smoothstep(18.0, 75.0, -inland)
	return shelf + hills + seabed

func _channel_height(ground: float, distance: float, width: float, level: float, depth: float) -> float:
	var bed = lerpf(level - depth, level + 0.12, smoothstep(0.0, width, distance))
	var bank = smoothstep(width, width + 8.0, distance)
	return minf(ground, lerpf(bed, ground, bank))

func height_at(x: float, z: float) -> float:
	var land = _base_height(x, z)
	var level = water_height(z)
	# Small shelves hug the channel at both banks. Lowering only the terrain
	# lets the carved river keep its connection through the intertidal shelf.
	var main_x = river_x(z)
	var main_slope = river_x(z + 1.0) - main_x
	var main_distance = absf(x - main_x) / sqrt(1.0 + main_slope * main_slope)
	var ground = _channel_height(land, main_distance, river_half_width(z), level, 2.25)
	if z <= confluence_z:
		# At the junction, both channels have the same center and cross section.
		var depth = lerpf(2.25, 1.50, smoothstep(0.0, 26.0, confluence_z - z))
		var branch_x = tributary_x(z)
		var branch_slope = tributary_x(z + 1.0) - branch_x
		var branch_distance = absf(x - branch_x) / sqrt(1.0 + branch_slope * branch_slope)
		var tributary_bed = _channel_height(land, branch_distance, tributary_half_width(z), level, depth)
		ground = minf(ground, tributary_bed)
	var road_distance = absf(z - road_z(x))
	var road_weight = 1.0 - smoothstep(6.0, 28.0, road_distance)
	if road_weight > 0.0:
		var along = absf(x - bridge_center.x)
		var bank_approach = smoothstep(bridge_half_span - 7.0, bridge_half_span, along)
		var under_deck = minf(ground, ROAD_HEIGHT - 0.60)
		ground = lerpf(ground, lerpf(under_deck, ROAD_HEIGHT, bank_approach), road_weight)
	return ground
