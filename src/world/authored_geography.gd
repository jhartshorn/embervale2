extends RefCounted

const ID := "embervale-authored-v1"
const START := Vector2.ZERO
const WORLD_BOUNDS := Rect2(-1280, -896, 2688, 1664)
const DRY_LEVEL := -20.0
const CELL_SIZE := 64.0
const REGIONS := ["Hearth Vale", "Ashspine Range", "Fane Basin", "Saltwind Coast"]
const MEADOW := [Color("849953"), Color("987f59"), Color("778957"), Color("8b9974")]
const ROCK := [Color("948775"), Color("968474"), Color("827d7b"), Color("a29b83")]
const FOREST := [Color("4f713f"), Color("626a41"), Color("4d6852"), Color("627e66")]
const PACKED_EARTH := Color("ad9472")
const BEACH := Color("bcb08a")
const RIVER_MUD := Color("8e8a68")

# Point, elevation, and flat radius for playable landmark approaches.
const SETTLEMENT_PADS := [Vector4(0, 0, 4.2, 11), Vector4(480, -30, 13.3, 8), Vector4(680, 128, 6.2, 8)]

const LANDMARKS := [
	{"id": "wayfarers_rest", "title": "Wayfarer’s Rest", "point": START},
	{"id": "river_bridge", "title": "Alder Bridge", "point": Vector2(140, 48)},
	{"id": "ridge_pass", "title": "Ashspine Pass", "point": Vector2(365, -125)},
	{"id": "sunken_fane", "title": "Sunken Fane", "point": Vector2(480, -30)},
	{"id": "tidewatch", "title": "Tidewatch", "point": Vector2(680, 128)},
	{"id": "cinder_overlook", "title": "Cinder Overlook", "point": Vector2(304, -254)},
	{"id": "alder_hollow", "title": "Alder Hollow", "point": Vector2(-188, -97)},
	{"id": "brine_head", "title": "Brine Head", "point": Vector2(880, 116)},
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
		Vector3(-112, 6, 132), Vector3(-146, 8, 190), Vector3(-193, 13, 204),
		Vector3(-245, 18, 176), Vector3(-298, 26, 169), Vector3(-355, 30, 200)],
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
const RIVER := [Vector3(-231, 35, -896), Vector3(-129, 25, -703), Vector3(-173, 18, -542),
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
const SHORE := [Vector2(-1280, 590), Vector2(-1040, 556), Vector2(-850, 507),
	Vector2(-662, 565), Vector2(-473, 615), Vector2(-294, 566), Vector2(-130, 485),
	Vector2(27, 456), Vector2(146, 424), Vector2(277, 380), Vector2(425, 446),
	Vector2(536, 337), Vector2(612, 249), Vector2(649, 184),
	Vector2(665, 146), Vector2(679, 153), Vector2(703, 170), Vector2(745, 172),
	Vector2(822, 222), Vector2(930, 174), Vector2(1011, 214), Vector2(1197, 295),
	Vector2(1408, 350)]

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
	for controls: Array in RANGE_CONTROLS:
		for index in range(1, controls.size()):
			var from: Vector4 = controls[index - 1]
			var to: Vector4 = controls[index]
			_index(_range_cells, Segment.new(from, to), maxf(from.w, to.w) * 1.65)
	for route_index in ROAD_CONTROLS.size():
		var controls: Array = ROAD_CONTROLS[route_index]
		var points := PackedVector2Array([Vector2(controls[0].x, controls[0].z)])
		var width := 1.0 if route_index == 0 else 0.68
		var last := Vector4(controls[0].x, controls[0].z, controls[0].y, width)
		for index in range(1, controls.size()):
			var from: Vector3 = controls[index - 1]
			var to: Vector3 = controls[index]
			var before: Vector3 = controls[maxi(0, index - 2)]
			var after: Vector3 = controls[mini(index + 1, controls.size() - 1)]
			var steps := maxi(1, ceili(from.distance_to(to) / 8.0))
			for step in range(1, steps + 1):
				var point := from.cubic_interpolate(to, before, after, float(step) / float(steps))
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
	var land := 6.0 + western_hills + basin + highland + texture + relief
	var shore_distance := shore_z(x) - z
	var shelf := clampf(shore_distance * 0.22, -23.0, 18.0)
	land = lerpf(shelf, land, smoothstep(10.0, 132.0, shore_distance))
	var road := _road_profile(point, cell)
	if road.z > 0.0:
		var core := 7.0 * road.z
		var shoulder := 33.0 * road.z
		land = lerpf(road.x, land, smoothstep(core, shoulder, road.y))
	for pad: Vector4 in SETTLEMENT_PADS:
		var gap := point.distance_squared_to(Vector2(pad.x, pad.y))
		if gap < (pad.w + 12.0) ** 2:
			land = lerpf(pad.z, land, smoothstep(pad.w, pad.w + 12.0, sqrt(gap)))
	if z > RIVER[-1].z or shore_distance < -12.0: return land
	land = _carve_channel(land, x, _river_profile(z, RIVER), _river_width(z))
	if z <= CONFLUENCE_Z and x < -46.0:
		land = _carve_channel(land, x, _river_profile(z, ALDER_FORK), _fork_width(z))
	return land

func water_level(x: float, z: float) -> float:
	var coast := 0.0 if z >= shore_z(x) - 12.0 else DRY_LEVEL
	if z > RIVER[-1].z + 4.0: return coast
	var river := _river_profile(z, RIVER)
	if absf(x - river.x) <= _river_width(z) + 10.0: coast = maxf(coast, river.y)
	if z <= CONFLUENCE_Z and x < -46.0:
		var fork := _river_profile(z, ALDER_FORK)
		if absf(x - fork.x) <= _fork_width(z) + 10.0: coast = maxf(coast, fork.y)
	return coast

func river_intersects(tile: Vector2, size: float) -> bool:
	return _channel_intersects(tile, size, RIVER, 37.0) or _channel_intersects(tile, size, ALDER_FORK, 22.0)

func coast_intersects(tile: Vector2, size: float) -> bool:
	var edge := tile.x + size
	var inland := minf(shore_z(tile.x), shore_z(edge))
	for knot: Vector2 in SHORE:
		if knot.x > tile.x and knot.x < edge: inland = minf(inland, knot.y)
	return tile.y + size >= inland - 12.0

func shore_z(x: float) -> float:
	var last: Vector2 = SHORE[0]
	for next: Vector2 in SHORE:
		if x <= next.x:
			if x <= last.x: return last.y
			return lerpf(last.y, next.y, smoothstep(last.x, next.x, x))
		last = next
	return last.y

func region_at(x: float, z: float) -> String:
	if z > shore_z(x): return "The Saltwind Sea"
	return REGIONS[region_index(x, z)]

func region_index(x: float, z: float) -> int:
	if shore_z(x) - z < 105.0: return 3
	if x >= 427.0: return 2
	if x >= 251.0 or z < -345.0: return 1
	return 0

func road_weight(x: float, z: float) -> float:
	var point := Vector2(x, z)
	var road := _road_profile(point, _cell(point))
	if road.z == 0.0: return 0.0
	return 1.0 - smoothstep(4.0 * road.z, 10.5 * road.z, road.y)

func woodland_at(x: float, z: float) -> float:
	var pattern := sin(x * 0.031 - z * 0.012) + 0.64 * cos(x * 0.011 + z * 0.026)
	var inland := smoothstep(18.0, 120.0, shore_z(x) - z)
	return inland * smoothstep(-0.15, 1.1, pattern)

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
	var river := _river_profile(z, RIVER)
	var wet := 1.0 - smoothstep(7.0, _river_width(z) + 12.0, absf(x - river.x))
	if z <= CONFLUENCE_Z and x < -46.0:
		var fork := _river_profile(z, ALDER_FORK)
		wet = maxf(wet, 1.0 - smoothstep(4.0, _fork_width(z) + 12.0, absf(x - fork.x)))
	wet *= 1.0 - coastal
	var fine := sin(x * 0.40 + z * 0.33) * cos(x * 0.31 - z * 0.43)
	var road := road_weight(x, z)
	var colour := grass.lerp(shade, woodland * 0.84).lerp(stone, cover)
	colour = (colour.lerp(BEACH, beach).lerp(RIVER_MUD, wet * 0.72) * (1.0 + fine * 0.07))
	colour = colour.lerp(PACKED_EARTH * (1.0 + fine * 0.04), road)
	var details := Vector2(woodland * (1.0 - cover), maxf(cover, beach * 0.4)) * (1.0 - road)
	return [colour, details]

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
	var nearest := 1296.0
	var profile := Vector3(0, INF, 0)
	for segment: Segment in _road_cells.get(cell, []):
		var along := segment.projection(point)
		var gap := point.distance_squared_to(segment.start + segment.delta * along)
		if gap >= nearest: continue
		nearest = gap
		profile = Vector3(segment.height + segment.height_change * along, sqrt(gap), segment.width)
	return profile

func _channel_intersects(tile: Vector2, size: float, knots: Array, reach: float) -> bool:
	var end_z: float = knots[-1].z
	if tile.y > end_z + 4.0: return false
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
