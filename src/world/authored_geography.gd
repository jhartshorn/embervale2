extends RefCounted

const Layout := preload("res://src/world/authored_regions_layout.gd")
const ID := "embervale-authored-v1"
const START := Vector2.ZERO
const WORLD_BOUNDS := Layout.BOUNDS
const DRY_LEVEL := -20.0
const CELL_SIZE := 64.0
const REGIONS := Layout.REGION_NAMES
const MEADOW := [Color("849953"), Color("987f59"), Color("778957"), Color("8b9974")]
const ROCK := [Color("948775"), Color("968474"), Color("827d7b"), Color("a29b83")]
const FOREST := [Color("4f713f"), Color("626a41"), Color("4d6852"), Color("627e66")]
const BEACH := Color("bcb08a")
const RIVER_MUD := Color("8e8a68")

# Point, elevation, and flat radius for playable landmark approaches.
const SETTLEMENT_PADS := [
	Vector4(0, 0, 4.2, 11), Vector4(-4, -10, 4.2, 9), # Inn floor and stair landing
	Vector4(480, -30, 13.3, 8), Vector4(680, 128, 6.2, 8),
	Vector4(-193, 204, 13, 18), Vector4(-352, 5, 10, 18),
]

const LANDMARKS := [
	{"id": "wayfarers_rest", "title": "Wayfarer’s Rest", "point": START, "kind": "settlement", "biome": "hearth"},
	{"id": "river_bridge", "title": "Alder Bridge", "point": Vector2(140, 48), "kind": "crossing", "biome": "hearth"},
	{"id": "ridge_pass", "title": "Ashspine Pass", "point": Vector2(365, -125), "kind": "pass", "biome": "ridge"},
	{"id": "sunken_fane", "title": "Sunken Fane", "point": Vector2(480, -30), "kind": "quest", "biome": "basin"},
	{"id": "tidewatch", "title": "Tidewatch", "point": Vector2(680, 128), "kind": "settlement", "biome": "coast"},
	{"id": "cinder_overlook", "title": "Cinder Overlook", "point": Vector2(304, -254), "kind": "discovery", "biome": "ridge"},
	{"id": "alder_hollow", "title": "Alder Hollow", "point": Vector2(-188, -97), "kind": "discovery", "biome": "hearth"},
	{"id": "brine_head", "title": "Brine Head", "point": Vector2(880, 116), "kind": "discovery", "biome": "coast"},
]

# Road points store x, elevation, and z. A narrow, graded corridor follows the
# draw up to Ashspine Pass, then curls around the far side of the Fane basin.
const ROAD_CONTROLS := [
	[Vector3(0, 4.2, 0), Vector3(25, 4.3, 9), Vector3(49, 4.4, 33), Vector3(75, 4.7, 46),
		Vector3(99, 4.8, 48), Vector3(120, 4.8, 48), Vector3(140, 4.8, 48), Vector3(160, 4.8, 48),
		Vector3(180, 5.1, 47), Vector3(204, 6.2, 35), Vector3(222, 7.6, 14), Vector3(232, 10.5, -17),
		Vector3(228, 12, -48), Vector3(240, 15.2, -79), Vector3(257, 19.5, -105),
		Vector3(279, 25, -130), Vector3(303, 31, -153), Vector3(327, 35, -157), Vector3(347, 39, -146),
		Vector3(365, 42, -125), Vector3(389, 39, -114), Vector3(414, 32, -125), Vector3(438, 27, -111),
		Vector3(450, 22, -89), Vector3(443, 17.5, -59), Vector3(461, 14.4, -40), Vector3(480, 13.3, -30),
		Vector3(512, 13, -22), Vector3(541, 12.6, -4), Vector3(562, 12.1, 25), Vector3(569, 11.4, 60),
		Vector3(600, 10.6, 83), Vector3(627, 10, 86), Vector3(652, 8.5, 103), Vector3(680, 6.2, 128)],
	[Vector3(0, 4.2, 0), Vector3(-29, 5.3, -14), Vector3(-55, 6, -46), Vector3(-85, 7, -55),
		Vector3(-117, 9, -42), Vector3(-154, 12, -58), Vector3(-188, 16, -97),
		Vector3(-172, 16, -141), Vector3(-152, 15, -180), Vector3(-176, 20, -222),
		Vector3(-219, 28, -250), Vector3(-291, 35, -244), Vector3(-343, 38, -272),
		Vector3(-379, 45, -333), Vector3(-451, 55, -364), Vector3(-501, 51, -425)],
	[Vector3(279, 25, -130), Vector3(270, 29, -157), Vector3(258, 37, -196),
		Vector3(278, 51, -224), Vector3(304, 64, -254)],
	[Vector3(680, 6.2, 128), Vector3(711, 7, 127), Vector3(754, 9, 143), Vector3(797, 11, 140),
		Vector3(833, 13, 119), Vector3(880, 18, 116)],
	[Vector3(512, 13, -22), Vector3(526, 15, -62), Vector3(551, 19, -96), Vector3(591, 24, -127),
		Vector3(635, 27, -119), Vector3(685, 31, -148), Vector3(716, 33, -205), Vector3(768, 39, -237),
		Vector3(826, 52, -243), Vector3(878, 62, -286), Vector3(899, 77, -331)],
	[Vector3(25, 4.3, 9), Vector3(17, 4.4, 42), Vector3(-20, 5, 76), Vector3(-70, 5.5, 97),
		Vector3(-112, 6, 132), Vector3(-146, 8, 190), Vector3(-174, 13, 204),
		Vector3(-193, 13, 204), Vector3(-213, 13, 202), Vector3(-245, 18, 176), Vector3(-298, 26, 169), Vector3(-355, 30, 200)],
]

# Each range traces a specific crest. Heights and base widths vary by the
# control point so saddles, escarpments, and distant summits have distinct forms.
const RANGE_CONTROLS := [
	[Vector4(314, -896, 134, 84), Vector4(296, -716, 157, 88), Vector4(312, -560, 128, 62),
		Vector4(357, -451, 146, 79), Vector4(361, -310, 136, 73), Vector4(365, -220, 102, 62),
		Vector4(365, -161, 67, 60), Vector4(365, -125, 31, 57), Vector4(368, -85, 86, 73),
		Vector4(350, -27, 119, 68), Vector4(342, 39, 133, 71), Vector4(357, 127, 108, 78),
		Vector4(321, 211, 121, 71), Vector4(354, 296, 86, 60), Vector4(395, 364, 60, 53),
		Vector4(414, 428, 15, 54)],
	[Vector4(-1115, -900, 93, 123), Vector4(-1008, -678, 119, 94), Vector4(-880, -542, 96, 93),
		Vector4(-820, -394, 119, 90), Vector4(-642, -326, 77, 78), Vector4(-565, -237, 58, 60),
		Vector4(-458, -135, 47, 68), Vector4(-340, -91, 24, 67)],
	[Vector4(-658, 554, 31, 83), Vector4(-554, 499, 84, 87), Vector4(-441, 438, 124, 98),
		Vector4(-358, 363, 95, 78), Vector4(-299, 316, 70, 73), Vector4(-243, 264, 40, 56)],
	[Vector4(795, -896, 123, 123), Vector4(774, -714, 150, 100), Vector4(642, -583, 135, 87),
		Vector4(650, -479, 107, 92), Vector4(578, -385, 126, 91), Vector4(539, -277, 84, 78),
		Vector4(514, -203, 54, 60)],
	[Vector4(1381, -896, 144, 110), Vector4(1288, -750, 143, 111), Vector4(1248, -606, 106, 105),
		Vector4(1281, -433, 137, 108), Vector4(1126, -319, 124, 86), Vector4(1096, -215, 91, 76),
		Vector4(1034, -153, 82, 70), Vector4(1051, -19, 67, 78), Vector4(1123, 118, 51, 61),
		Vector4(1226, 223, 35, 75)],
]

# River knots store centre x, surface height, and z. The bed descends towards
# the tidal outlet. The bridge sits on the level, straight section at z=48.
const RIVER := [Vector3(-132, 52, -1289), Vector3(-172, 50.2, -1200), Vector3(-122, 46, -1100),
	Vector3(-191, 40, -1000), Vector3(-231, 35, -896), Vector3(-129, 25, -703), Vector3(-173, 18, -542),
	Vector3(-103, 11, -403), Vector3(-77, 7, -281), Vector3(8, 3.9, -176),
	Vector3(47, 2.8, -101), Vector3(103, 2.1, -54), Vector3(132, 1.8, 0),
	Vector3(140, 1.8, 27), Vector3(140, 1.8, 65), Vector3(169, 1.6, 103),
	Vector3(145, 1.15, 160), Vector3(180, 0.7, 209), Vector3(205, 0.25, 254),
	Vector3(244, 0.0, 295), Vector3(252, 0.0, 336), Vector3(277, 0.0, 401)]
const CONFLUENCE_Z := -281.0
const ALDER_FORK := [Vector3(-655, 53, -863), Vector3(-562, 43, -738), Vector3(-572, 34, -665),
	Vector3(-463, 25, -612), Vector3(-428, 19, -551), Vector3(-337, 15, -508),
	Vector3(-298, 13, -441), Vector3(-231, 10.6, -386), Vector3(-174, 9.5, -344),
	Vector3(-130, 7.7, -313), Vector3(-77, 7, CONFLUENCE_Z)]
const SHORE := [Vector2(-3072, 382), Vector2(-2850, 449), Vector2(-2560, 530),
	Vector2(-2210, 495), Vector2(-1880, 410), Vector2(-1640, 450), Vector2(-1450, 552),
	Vector2(-1280, 590), Vector2(-1040, 556), Vector2(-850, 507),
	Vector2(-662, 565), Vector2(-473, 615), Vector2(-294, 566), Vector2(-130, 485),
	Vector2(27, 456), Vector2(146, 424), Vector2(277, 380), Vector2(425, 446),
	Vector2(536, 337), Vector2(612, 249), Vector2(649, 184),
	Vector2(665, 146), Vector2(679, 153), Vector2(703, 170), Vector2(745, 172),
	Vector2(822, 222), Vector2(930, 174), Vector2(1011, 214), Vector2(1197, 295),
	Vector2(1408, 350), Vector2(1570, 315), Vector2(1710, 253), Vector2(1930, 276),
	Vector2(2100, 389), Vector2(2290, 425), Vector2(2550, 390), Vector2(2750, 324),
	Vector2(2960, 350), Vector2(3072, 375)]

# These built indices contain plain immutable sampling data and are shared by
# the surface, worker jobs, and atlas. Nothing in a query writes to the data.
class Segment extends RefCounted:
	var start: Vector2
	var delta: Vector2
	var inverse_length_squared: float
	var height: float
	var height_change: float
	var width: float
	var width_change: float

	func _init(from: Vector4, to: Vector4) -> void:
		start = Vector2(from.x, from.y)
		delta = Vector2(to.x, to.y) - start
		inverse_length_squared = 1.0 / delta.length_squared()
		height = from.z
		height_change = to.z - from.z
		width = from.w
		width_change = to.w - from.w

	func projection(point: Vector2) -> float:
		return clampf((point - start).dot(delta) * inverse_length_squared, 0.0, 1.0)

var _road_paths: Array[PackedVector2Array] = []
var _road_cells: Dictionary = {}
var _range_cells: Dictionary = {}

func _init() -> void:
	for controls: Array in RANGE_CONTROLS + Layout.RANGES:
		for index in range(1, controls.size()):
			var from: Vector4 = controls[index - 1]
			var to: Vector4 = controls[index]
			_index(_range_cells, Segment.new(from, to), maxf(from.w, to.w) * 1.65)
	var all_roads := ROAD_CONTROLS + Layout.ROADS
	for route_index in all_roads.size():
		var controls: Array = all_roads[route_index]
		var points := PackedVector2Array([Vector2(controls[0].x, controls[0].z)])
		var width := 1.0 if route_index == 0 else (0.68 if route_index < ROAD_CONTROLS.size() else 0.91)
		var endpoint: Vector3 = controls[-1]
		if Vector2(endpoint.x, endpoint.z) == Layout.HEADWORKS_POINT: width = 1.24
		var last := Vector4(controls[0].x, controls[0].z, controls[0].y, width)
		for index in range(1, controls.size()):
			var from: Vector3 = controls[index - 1]
			var to: Vector3 = controls[index]
			var before: Vector3 = controls[maxi(0, index - 2)]
			var after: Vector3 = controls[mini(index + 1, controls.size() - 1)]
			var steps := maxi(1, ceili(from.distance_to(to) / 8.0))
			for step in range(1, steps + 1):
				var point := to if step == steps else from.cubic_interpolate(to, before, after, float(step) / float(steps))
				var next := Vector4(point.x, point.z, point.y, width)
				_index(_road_cells, Segment.new(last, next), 36.0 * width)
				points.append(Vector2(next.x, next.y))
				last = next
		_road_paths.append(points)

func bounds() -> Rect2:
	return WORLD_BOUNDS

func landmarks() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	result.assign(LANDMARKS.duplicate(true))
	result.append_array(Layout.LANDMARKS.duplicate(true))
	return result

func roads() -> Array[PackedVector2Array]:
	return _road_paths.duplicate()

func height_at(x: float, z: float) -> float:
	var point := Vector2(x, z)
	var cell := _cell(point)
	var relief := _range_height(point, cell)
	var texture := sin(x * 0.020 + z * 0.014) * 2.2 + cos(z * 0.017 - x * 0.008) * 1.6
	var western_hills := (1.0 - smoothstep(-560.0, 20.0, x)) * (14.0 + 8.0 * sin(z * 0.008 + x * 0.005))
	var basin := smoothstep(370.0, 900.0, x) * (8.0 + 5.0 * cos(z * 0.008 - x * 0.003))
	var highland := smoothstep(-68.0, 680.0, -z) * (12.0 + 12.0 * smoothstep(130.0, 650.0, -z))
	var land := 6.0 + western_hills + basin + highland + texture
	var expanded := _expansion_weight(x, z)
	if expanded > 0.0:
		land = lerpf(land, _expanded_ground(x, z), expanded)
	land += relief
	if x > 270.0 and x < 820.0 and z > -3370.0 and z < -3035.0:
		# Highwater stands on a sculpted terrace. It supports the winding
		# approach across its shoulders as well as along the road centre.
		var terrace := 205.0 - (x - 545.0) * 0.21 - (z + 3205.0) * 0.13
		var shelf_weight := _biome_weight(x, z, Layout.HEADWORKS_TERRACE)
		land = lerpf(land, maxf(land, terrace), shelf_weight)
	var shore_distance := shore_z(x) - z
	var shelf := clampf(shore_distance * 0.22, -23.0, 18.0)
	land = lerpf(shelf, land, smoothstep(10.0, 132.0, shore_distance))
	land += _rim_height(x, z) * smoothstep(-14.0, 38.0, shore_distance)
	if _near_lake(point):
		var basin_distance := _lake_distance(point)
		var lake_bed := Layout.LAKE_HEIGHT - 19.0 + 19.0 * smoothstep(0.26, 1.0, basin_distance)
		land = lerpf(lake_bed, land, smoothstep(1.0, 1.19, basin_distance))
		# Reedharbor's old mooring cut brings deep water to the terrace at
		# the west foot of the elevated shore road.
		var slip := ((point - Vector2(893, -1345)) / Vector2(34, 33)).length_squared()
		if slip < 1.30: land = lerpf(47.0, land, smoothstep(0.12, 1.30, slip))
	if _near_mire(x, z):
		var bog := _mire_distance(point)
		if bog < 1.24:
			var peat := Layout.MIRE_WATER_HEIGHT - 1.6 + 1.6 * smoothstep(0.38, 1.0, bog)
			land = lerpf(peat, maxf(land, Layout.MIRE_WATER_HEIGHT + 0.8), smoothstep(1.0, 1.24, bog))
	var road := _road_profile(point, cell)
	if road.z > 0.0:
		var core := 7.0 * road.z
		var shoulder := 33.0 * road.z
		land = lerpf(road.x, land, smoothstep(core, shoulder, road.y))
	for pad: Vector4 in SETTLEMENT_PADS:
		land = _apply_pad(point, land, pad)
	if expanded > 0.0 or point.distance_squared_to(Vector2(697, 137)) <= 19.0 ** 2:
		for pad: Vector4 in Layout.PADS:
			land = _apply_pad(point, land, pad)
	# Cut the bank under the three ramps on the four-metre terrain grid.
	# Leave the uphill lip flush so the player can walk onto the boards.
	if x >= 652 and x <= 688 and z >= 140 and z <= 176:
		if x <= 656 and z >= 152:
			land = minf(land, maxf(0.95, 4.56 - 0.205 * (z - 154)))
		elif x >= 664 and x <= 672 and z <= 152:
			land = minf(land, 4.55 - 0.30 * (z - 140))
		elif x >= 680 and z >= 152 and z <= 160:
			land = minf(land, 3.18 - 0.26 * (z - 152))
	if z < RIVER[0].z or z > RIVER[-1].z or shore_distance < -12.0: return land
	var river := _river_profile(z, RIVER)
	var carved := _carve_channel(land, x, river, _river_width(z))
	if z < -896.0 and road.z > 0.0 and road.x > river.y + 2.0:
		# The dam road is an embankment at the outlet. Water still occupies
		# the channel on both sides of the raised tread.
		carved = lerpf(land, carved, smoothstep(4.5, 16.0, road.y))
	if z >= ALDER_FORK[0].z and z <= CONFLUENCE_Z and x < -46.0:
		carved = _carve_channel(carved, x, _river_profile(z, ALDER_FORK), _fork_width(z))
	return carved


func _apply_pad(point: Vector2, height: float, pad: Vector4) -> float:
	var gap := point.distance_squared_to(Vector2(pad.x, pad.y))
	if gap >= (pad.w + 12.0) ** 2: return height
	return lerpf(pad.z, height, smoothstep(pad.w, pad.w + 12.0, sqrt(gap)))

func water_level(x: float, z: float) -> float:
	var point := Vector2(x, z)
	var level := 0.0 if z >= shore_z(x) - 12.0 else DRY_LEVEL
	if _near_lake(point) and _lake_distance(point) < 1.18: level = maxf(level, Layout.LAKE_HEIGHT)
	if _near_mire(x, z) and _mire_distance(point) < 1.19: level = maxf(level, Layout.MIRE_WATER_HEIGHT)
	if z < RIVER[0].z - 4.0 or z > RIVER[-1].z + 4.0: return level
	var river := _river_profile(z, RIVER)
	if absf(x - river.x) <= _river_width(z) + 10.0: level = maxf(level, river.y)
	if z >= ALDER_FORK[0].z and z <= CONFLUENCE_Z and x < -46.0:
		var fork := _river_profile(z, ALDER_FORK)
		if absf(x - fork.x) <= _fork_width(z) + 10.0: level = maxf(level, fork.y)
	return level


func river_intersects(tile: Vector2, size: float) -> bool:
	return _channel_intersects(tile, size, RIVER, 37.0) or _channel_intersects(tile, size, ALDER_FORK, 22.0)


func inland_water_intersects(tile: Vector2, size: float) -> bool:
	var block := Rect2(tile, Vector2.ONE * size)
	if Rect2(Layout.LAKE_CENTRE - Vector2(670, 750), Vector2(1340, 1500)).intersects(block):
		return true
	if Rect2(Layout.REEDHARBOR_BAY - Vector2(505, 225), Vector2(1010, 450)).intersects(block):
		return true
	if not Rect2(-1450, -80, 1030, 555).intersects(block): return false
	for pool: Vector4 in Layout.MIRE_POOLS:
		var extent := Vector2(pool.z, pool.w) * 1.24
		if Rect2(Vector2(pool.x, pool.y) - extent, extent * 2.0).intersects(block): return true
	return false


func _near_lake(point: Vector2) -> bool:
	var offset := (point - Layout.LAKE_CENTRE).abs()
	if offset.x < 670.0 and offset.y < 750.0: return true
	var bay := (point - Layout.REEDHARBOR_BAY).abs()
	return bay.x < 505.0 and bay.y < 225.0


func _lake_distance(point: Vector2) -> float:
	var p := (point - Layout.LAKE_CENTRE) / Layout.LAKE_RADII
	var basin := p.length() + 0.035 * sin(p.x * 11.0 + p.y * 6.0) + 0.025 * cos(p.y * 14.0 - p.x * 3.5)
	var bay := (point - Layout.REEDHARBOR_BAY) / Layout.BAY_RADII
	return minf(basin, bay.length() + 0.022 * cos(bay.x * 8.0 + bay.y * 5.0))


func _near_mire(x: float, z: float) -> bool:
	return x < -420.0 and x > -1450.0 and z > -80.0 and z < 475.0


func _mire_distance(point: Vector2) -> float:
	var nearest := 100.0
	for pool: Vector4 in Layout.MIRE_POOLS:
		var p := (point - Vector2(pool.x, pool.y)) / Vector2(pool.z, pool.w)
		if p.length_squared() < 1.85:
			nearest = minf(nearest, p.length() + 0.065 * sin(p.x * 9.0 - p.y * 4.0))
	return nearest


func _rim_height(x: float, z: float) -> float:
	var edge := minf(minf(x - WORLD_BOUNDS.position.x, WORLD_BOUNDS.end.x - x), z - WORLD_BOUNDS.position.y)
	if edge >= Layout.PERIMETER_WIDTH: return 0.0
	var shoulders := (1.0 - smoothstep(185.0, Layout.PERIMETER_WIDTH, edge)) * 14.0
	var escarpment := 1.0 - smoothstep(46.0, 185.0, edge)
	var crown := 262.0 + 20.0 * sin(x * 0.018 + z * 0.022) + 16.0 * cos(z * 0.009 - x * 0.014)
	return shoulders + escarpment * crown


func _expansion_weight(x: float, z: float) -> float:
	var lowland := smoothstep(410.0, 700.0, -x) * smoothstep(65.0, 200.0, z)
	var interior := maxf(maxf(smoothstep(600.0, 950.0, -x), smoothstep(1090.0, 1550.0, x)),
		smoothstep(510.0, 995.0, -z))
	return maxf(lowland, interior)


func _expanded_ground(x: float, z: float) -> float:
	var ridged := sin(x * 0.0065 - z * 0.0040) * 12.0 + cos(z * 0.0068 + x * 0.0028) * 11.0
	var broad := sin(x * 0.0016 + z * 0.0023) * 9.0 + cos(x * 0.0032 - z * 0.0013) * 7.0
	var land := 50.0 + broad + ridged
	var mire := _biome_weight(x, z, Layout.BIOME_PATCHES[3])
	var dunes := _biome_weight(x, z, Layout.BIOME_PATCHES[4])
	var plain := _biome_weight(x, z, Layout.BIOME_PATCHES[2])
	var hill := _biome_weight(x, z, Layout.BIOME_PATCHES[1])
	var upland := _biome_weight(x, z, Layout.BIOME_PATCHES[6])
	var lake := _biome_weight(x, z, Layout.BIOME_PATCHES[5])
	land = lerpf(land, 71.0 + broad + ridged * 2.1, hill)
	land = lerpf(land, 68.0 + broad * 1.2 + ridged * 0.20, plain)
	land = lerpf(land, 64.0 + broad * 0.65 + ridged * 0.33, lake)
	land = lerpf(land, 10.0 + broad * 0.28 + ridged * 0.13, mire)
	var dune_ripple := pow(0.5 + 0.5 * sin(x * 0.014 - z * 0.0048 + 0.7 * cos(z * 0.011)), 1.6)
	land = lerpf(land, 42.0 + broad + 35.0 * dune_ripple, dunes)
	land = lerpf(land, 105.0 + (-z - 2600.0) * 0.047 + broad + ridged * 1.3, upland)
	return land


func _biome_weight(x: float, z: float, patch: Vector4) -> float:
	var offset := Vector2((x - patch.x) / patch.z, (z - patch.y) / patch.w)
	return 1.0 - smoothstep(0.10, 1.13, offset.length_squared())


func coast_intersects(tile: Vector2, size: float) -> bool:
	var edge := tile.x + size
	var inland := minf(shore_z(tile.x), shore_z(edge))
	for knot: Vector2 in SHORE:
		if knot.x > tile.x and knot.x < edge: inland = minf(inland, knot.y)
	return tile.y + size >= inland - 12.0

func shore_z(x: float) -> float:
	var low := 0
	var high := SHORE.size() - 1
	while high - low > 1:
		var middle := (low + high) / 2
		if x > SHORE[middle].x:
			low = middle
		else:
			high = middle
	var west: Vector2 = SHORE[low]
	var east: Vector2 = SHORE[high]
	return lerpf(west.y, east.y, smoothstep(west.x, east.x, x))


func region_at(x: float, z: float) -> String:
	if z > shore_z(x): return "The Saltwind Sea"
	return REGIONS[region_index(x, z)]

func region_index(x: float, z: float) -> int:
	if shore_z(x) - z < 105.0 and not (x < -595.0 and z < 442.0): return 3
	var regional := 0
	var strongest := 0.0
	if _expansion_weight(x, z) > 0.31:
		if _near_lake(Vector2(x, z)) and _lake_distance(Vector2(x, z)) < 1.55: return 9
		for index in Layout.BIOME_PATCHES.size():
			var weight := _biome_weight(x, z, Layout.BIOME_PATCHES[index])
			if weight > strongest:
				regional = index + 4
				strongest = weight
		if regional != 0: return regional
	if x >= 427.0: return 2
	if x >= 251.0 or z < -345.0: return 1
	return 0


func biome_at(x: float, z: float) -> String:
	return Layout.BIOMES[region_index(x, z)]


func atlas_colour(x: float, z: float, height: float) -> Color:
	var coast := 1.0 - smoothstep(70.0, 154.0, shore_z(x) - z)
	var ridge := smoothstep(195.0, 278.0, x) * (1.0 - smoothstep(382.0, 488.0, x))
	ridge = maxf(ridge, 1.0 - smoothstep(-475.0, -315.0, z))
	var basin := smoothstep(385.0, 512.0, x)
	var ground: Color = Layout.COLOURS[0].lerp(Layout.COLOURS[1], ridge)
	ground = ground.lerp(Layout.COLOURS[2], basin).lerp(Layout.COLOURS[3], coast)
	var land := _regional_colour(x, z, ground)
	var altitude := smoothstep(28.0, 260.0, height)
	return land.lerp(Color("a59b8c"), altitude * 0.54).lightened(altitude * 0.12)


func _regional_colour(x: float, z: float, base: Color) -> Color:
	var expanded := _expansion_weight(x, z)
	if expanded <= 0.0: return base
	var tonal := base
	var total := 0.0
	for index in Layout.BIOME_PATCHES.size():
		var weight := _biome_weight(x, z, Layout.BIOME_PATCHES[index])
		if weight <= 0.0: continue
		tonal = tonal.lerp(Layout.COLOURS[index + 4], weight / (total + weight))
		total += weight
	return base.lerp(tonal, expanded * clampf(total, 0.0, 1.0))


func road_weight(x: float, z: float) -> float:
	var point := Vector2(x, z)
	var road := _road_profile(point, _cell(point))
	if road.z == 0.0: return 0.0
	return 1.0 - smoothstep(4.0 * road.z, 10.5 * road.z, road.y)

func woodland_at(x: float, z: float) -> float:
	var pattern := sin(x * 0.031 - z * 0.012) + 0.64 * cos(x * 0.011 + z * 0.026)
	var inland := smoothstep(18.0, 120.0, shore_z(x) - z)
	var influence := _expansion_weight(x, z)
	if influence == 0.0: return inland * smoothstep(-0.15, 1.1, pattern)
	var forest := _biome_weight(x, z, Layout.BIOME_PATCHES[0])
	var desert := _biome_weight(x, z, Layout.BIOME_PATCHES[4])
	var plains := _biome_weight(x, z, Layout.BIOME_PATCHES[2])
	var upland := _biome_weight(x, z, Layout.BIOME_PATCHES[6])
	var woodland := smoothstep(-0.15, 1.1, pattern)
	var regional := lerpf(woodland, lerpf(0.52, 1.0, woodland), forest)
	regional *= (1.0 - desert) * (1.0 - plains * 0.8) * (1.0 - upland * 0.45)
	return inland * lerpf(woodland, regional, influence)

func ground_appearance(x: float, z: float, y: float, slope: float) -> Array:
	var shore_distance := shore_z(x) - z
	var coastal := 1.0 - smoothstep(85.0, 144.0, shore_distance)
	var ridge := smoothstep(210.0, 272.0, x) * (1.0 - smoothstep(397.0, 479.0, x))
	ridge = maxf(ridge, 1.0 - smoothstep(-407.0, -315.0, z))
	var fane_basin := smoothstep(384.0, 480.0, x)
	var woodland := woodland_at(x, z)
	var cover := smoothstep(0.28, 1.15, slope) * smoothstep(10.0, 26.0, y)
	cover = maxf(cover, smoothstep(32.0, 112.0, y) * 0.68)
	var grass := MEADOW[0].lerp(MEADOW[1], ridge).lerp(MEADOW[2], fane_basin).lerp(MEADOW[3], coastal)
	var shade := FOREST[0].lerp(FOREST[1], ridge).lerp(FOREST[2], fane_basin).lerp(FOREST[3], coastal)
	var stone := ROCK[0].lerp(ROCK[1], ridge).lerp(ROCK[2], fane_basin).lerp(ROCK[3], coastal)
	var beach := (1.0 - smoothstep(3.0, 7.0, y)) * (1.0 - smoothstep(20.0, 75.0, absf(shore_distance)))
	var point := Vector2(x, z)
	var channel := water_level(x, z)
	var bank := 1.0 - smoothstep(0.15, 3.4, y - channel) if channel > DRY_LEVEL else 0.0
	# Carry the vector from the road axis as well as its magnitude. Interpolating
	# the vector across the four-metre mesh keeps even narrow cart tracks curved.
	# The magnitude prevents unrelated vectors cancelling at road junctions.
	var axis := _nearest_road(point, _cell(point))
	var offset := Vector2.ZERO
	var distance := 20.0
	if axis != null:
		offset = point - (axis.start + axis.delta * axis.projection(point))
		distance = minf(offset.length() / axis.width, 20.0)
	var colour := grass.lerp(shade, woodland * 0.84)
	var expanded := _expansion_weight(x, z)
	if expanded > 0.0:
		var regional := _regional_colour(x, z, colour)
		colour = regional.darkened(woodland * expanded * 0.22)
		stone = stone.lerp(regional.lerp(Color("94877c"), 0.45), expanded)
	colour = colour.lerp(stone, cover)
	colour = colour.lerp(BEACH, beach).lerp(RIVER_MUD, bank * 0.5)
	colour.a = woodland * (1.0 - cover)
	var dunes := _biome_weight(x, z, Layout.BIOME_PATCHES[4]) * expanded
	# The wet strand supersedes wind-blown sand at the waterline.
	return [colour, Vector2(distance, lerpf(maxf(beach, dunes), -1.0, bank)), offset]

func _range_height(point: Vector2, cell: Vector2i) -> float:
	var relief := 0.0
	for segment: Segment in _range_cells.get(cell, []):
		var along := segment.projection(point)
		var gap := point.distance_to(segment.start + segment.delta * along)
		var width := segment.width + segment.width_change * along
		var rise := segment.height + segment.height_change * along
		var shoulder := (1.0 - smoothstep(width * 0.35, width * 1.65, gap)) * 0.18
		var escarpment := (1.0 - smoothstep(width * 0.10, width, gap)) * 0.82
		relief = maxf(relief, rise * (shoulder + escarpment))
	return relief

func _road_profile(point: Vector2, cell: Vector2i) -> Vector3:
	var axis := _nearest_road(point, cell)
	if axis == null: return Vector3(0, INF, 0)
	var along := axis.projection(point)
	return Vector3(axis.height + axis.height_change * along, point.distance_to(axis.start + axis.delta * along), axis.width)


func _nearest_road(point: Vector2, cell: Vector2i) -> Segment:
	var nearest := 1296.0
	var axis: Segment
	for segment: Segment in _road_cells.get(cell, []):
		var along := segment.projection(point)
		var gap := point.distance_squared_to(segment.start + segment.delta * along)
		if gap < nearest:
			nearest = gap
			axis = segment
	return axis

func _channel_intersects(tile: Vector2, size: float, knots: Array, reach: float) -> bool:
	var end_z: float = knots[-1].z
	if tile.y + size < knots[0].z - 4.0 or tile.y > end_z + 4.0: return false
	var last := minf(tile.y + size, end_z)
	var x_start := _river_profile(tile.y, knots).x
	var x_end := _river_profile(last, knots).x
	var west := minf(x_start, x_end)
	var east := maxf(x_start, x_end)
	for knot: Vector3 in knots:
		if knot.z <= tile.y or knot.z >= last: continue
		west = minf(west, knot.x)
		east = maxf(east, knot.x)
	return west - reach < tile.x + size and east + reach > tile.x

func _carve_channel(land: float, x: float, profile: Vector2, width: float) -> float:
	var distance := absf(x - profile.x)
	if distance >= width + 9.0: return land
	var bed := profile.y + lerpf(-3.2, 0.16, smoothstep(0.0, width, distance))
	return minf(land, lerpf(bed, land, smoothstep(width, width + 9.0, distance)))

func _river_profile(z: float, knots: Array) -> Vector2:
	var last: Vector3 = knots[0]
	for next: Vector3 in knots:
		if z <= next.z:
			if z <= last.z: return Vector2(last.x, last.y)
			var along := smoothstep(last.z, next.z, z)
			return Vector2(lerpf(last.x, next.x, along), lerpf(last.y, next.y, along))
		last = next
	return Vector2(last.x, last.y)

func _river_width(z: float) -> float:
	return 10.8 + smoothstep(73.0, 385.0, z) * 14.0 + sin(z * 0.028) * 0.7

func _fork_width(z: float) -> float:
	return lerpf(5.5, _river_width(z), smoothstep(CONFLUENCE_Z - 35.0, CONFLUENCE_Z, z))

func _index(cells: Dictionary, segment: Segment, reach: float) -> void:
	var end := segment.start + segment.delta
	var low := _cell(segment.start.min(end) - Vector2.ONE * reach)
	var high := _cell(segment.start.max(end) + Vector2.ONE * reach)
	for x in range(low.x, high.x + 1):
		for z in range(low.y, high.y + 1):
			var cell := Vector2i(x, z)
			if not cells.has(cell): cells[cell] = []
			cells[cell].append(segment)

static func _cell(point: Vector2) -> Vector2i:
	return Vector2i((point / CELL_SIZE).floor())
