extends SceneTree

const RiverValley = preload("res://src/world/river_valley.gd")
const River = preload("res://src/world/river.gd")
const Generator = preload("res://src/world/generator.gd")
const DistrictLandscape = preload("res://src/world/district_landscape.gd")
const Forts = preload("res://src/world/campaign_forts.gd")

var checks := 0
var failures := PackedStringArray()


func _initialize() -> void:
	var basin_centres: Dictionary = {}
	var district_origins: Dictionary = {}
	for index in 64:
		var seed := "%08X" % (index * 2654435761 & 0xffffffff)
		var manifest := Generator.make(seed, false, Generator.DISTRICT_GEOGRAPHY)
		var profile := River.create(manifest)
		var valley := RiverValley.new(seed, profile)
		basin_centres[valley.lake_center] = true
		_check_endpoints(valley, profile, seed)
		_check_reach(valley, valley.spring_center.y, RiverValley.NORTH_EDGE, seed)
		_check_reach(valley, RiverValley.SOUTH_EDGE, valley.lake_center.y, seed)
		_check_basin(valley, valley.spring_center, seed)
		_check_highland_shoulder(valley, seed)
		_check_basin(valley, valley.lake_center, seed)
		_check_landmarks(valley, seed)
		var placement := DistrictLandscape.new(Generator.make(seed, false, Generator.CAMPAIGN_GEOGRAPHY))
		district_origins[placement.offset] = true
		_check_opening_channel(placement, seed)
		if index % 8 == 0: _check_seams(valley, seed)
	_check(basin_centres.size() > 45, "seed measurably changes lakes")
	_check(district_origins.size() > 45, "seed moves the opening crossings in the campaign")
	print("RIVER VALLEY · %d checks · %d failures" % [checks, failures.size()])
	for index in mini(failures.size(), 24): print("FAIL · " + failures[index])
	quit(0 if failures.is_empty() else 1)


func _check_endpoints(valley: RefCounted, profile: Dictionary, seed: String) -> void:
	for z in [RiverValley.NORTH_EDGE, RiverValley.SOUTH_EDGE]:
		var bank: Vector2 = River.edges(profile, z - DistrictLandscape.OFFSET.y) + Vector2.ONE * DistrictLandscape.OFFSET.x
		var center: float = valley.channel_center(z)
		_check(is_equal_approx(center, (bank.x + bank.y) * 0.5), seed + " inherited boundary centre")
		_check(is_equal_approx(valley.bank_half_width(z), (bank.y - bank.x) * 0.5), seed + " inherited boundary width")
		_check(is_equal_approx(valley.water_level(center, z), RiverValley.BANK_LEVEL), seed + " district water datum")
		_check(absf(valley.carve(bank.x, z, 0.0)) < 0.001 and absf(valley.carve(bank.y, z, 0.0)) < 0.001,
			seed + " district bank tops match")


func _check_reach(valley: RefCounted, start: float, end: float, seed: String) -> void:
	var level := INF
	var min_wet_cells := 31
	var wet_rows := true
	for index in 37:
		var z := lerpf(start, end, float(index) / 36)
		var center: float = valley.channel_center(z)
		var next_level: float = valley.water_level(center, z)
		wet_rows = wet_rows and next_level <= level and valley.carve(center, z, 8.0) < next_level - 1.3
		level = next_level
		var wet_cells := 0
		# Check the real 4 m sampler lattice as well as the exact channel centre.
		for vertex in range(floori(center) - 16, ceili(center) + 17):
			if vertex % 4 != 0: continue
			if valley.carve(vertex, z, 1.0) < valley.water_level(vertex, z): wet_cells += 1
		min_wet_cells = mini(min_wet_cells, wet_cells)
	_check(wet_rows, seed + " channel is continuously wet and runs downhill")
	_check(min_wet_cells >= 2, seed + " channel survives four metre mesh resolution")
	var connected := true
	var previous: Dictionary = {}
	for z in range(ceili(start / 4.0) * 4, floori(end / 4.0) * 4 + 1, 4):
		var wet: Dictionary = {}
		var center: float = valley.channel_center(z)
		for x in range(floori((center - 24.0) / 4.0) * 4, ceili((center + 24.0) / 4.0) * 4 + 1, 4):
			if valley.carve(x, z, 6.0) < valley.water_level(x, z): wet[x] = true
		if not previous.is_empty():
			var overlap := false
			for x: int in wet:
				if previous.has(x): overlap = true
			connected = connected and overlap
		previous = wet
	_check(connected, seed + " channel has no dry gaps on the streamed mesh")


func _check_highland_shoulder(valley: RefCounted, seed: String) -> void:
	var z: float = lerpf(RiverValley.NORTH_EDGE, valley.spring_center.y, 0.52)
	var center: float = valley.channel_center(z)
	var bank: float = valley.bank_half_width(z)
	var peak := 0.0
	for side in [-1.0, 1.0]:
		var previous: float = valley.carve(center + side * bank, z, 11.0)
		for metre in range(1, 24):
			var height: float = valley.carve(center + side * (bank + metre), z, 11.0)
			peak = maxf(peak, absf(height - previous))
			previous = height
	_check(peak < 0.95, seed + " upland channel shoulders blend gradually into higher ground")


func _check_basin(valley: RefCounted, point: Vector2, seed: String) -> void:
	_check(valley.water_level(point.x, point.y) > valley.carve(point.x, point.y, 10.0) + 2.8, seed + " basin has submerged floor")
	_check(valley.water_level(point.x + 14.0, point.y) > valley.carve(point.x + 14.0, point.y, 10.0),
		seed + " basin widens into visible open water")


func _check_opening_channel(placement: RefCounted, seed: String) -> void:
	var valley: RefCounted = placement.valley
	var profile: Dictionary = placement.river_profile
	var crossings_clear := true
	for local_z: float in profile.crossings:
		var z: float = local_z + placement.offset.y
		var center: float = valley.channel_center(z)
		crossings_clear = crossings_clear and valley.carve(center, z, 0.0) < -1.6
		for side in [-1, 1]:
			var approach: float = placement.offset.x + side * 17.0
			crossings_clear = crossings_clear and valley.carve(approach, z, 0.0) == 0.0
			crossings_clear = crossings_clear and valley.water_level(approach, z) < -0.52
	_check(crossings_clear, seed + " generated crossing approaches meet dry ground at deck height")
	var continuous := true
	for edge: float in [valley.north_edge, valley.south_edge]:
		for dz: float in [-0.25, 0.0, 0.25]:
			var z := edge + dz
			var x: float = valley.channel_center(z)
			continuous = continuous and valley.carve(x, z, 4.0) < valley.water_level(x, z) - 1.4
			continuous = continuous and absf(valley.water_level(x, z) - RiverValley.BANK_LEVEL) < 0.01
	_check(continuous, seed + " the river flows through both ends of the opening reach")


func _check_landmarks(valley: RefCounted, seed: String) -> void:
	var unchanged := true
	for fort: Vector2 in Forts.CENTRES:
		for dz in [-24, 0, 24]:
			for dx in [-24, 0, 24]:
				unchanged = unchanged and valley.carve(fort.x + dx, fort.y + dz, 0.0) == 0.0 					and valley.water_level(fort.x + dx, fort.y + dz) == RiverValley.DRY_LEVEL
	var road_x := DistrictLandscape.HIGHWAY_CONNECTION.x
	for z in range(-562, 1, 14):
		unchanged = unchanged and valley.carve(road_x, z, 0.0) == 0.0 and valley.water_level(road_x, z) == RiverValley.DRY_LEVEL
	for x in range(550, 950, 16):
		unchanged = unchanged and valley.carve(x, 0.0, 0.0) == 0.0 and valley.water_level(x, 0.0) == RiverValley.DRY_LEVEL
	_check(unchanged, seed + " forts and protected roads stay dry and level")


func _check_seams(valley: RefCounted, seed: String) -> void:
	var repeat := RiverValley.new(seed, River.create(Generator.make(seed, false, Generator.DISTRICT_GEOGRAPHY)))
	var matches := true
	var bounded := true
	for z in range(-775, -45, 4):
		for x in range(550, 960, 4):
			var height: float = valley.carve(x, z, 6.0)
			matches = matches and height == repeat.carve(x, z, 6.0) and valley.water_level(x, z) == repeat.water_level(x, z)
			if height == 6.0 and valley.water_level(x, z) == RiverValley.DRY_LEVEL: continue
			var block := Vector2(floorf(x / 128.0), floorf(z / 128.0)) * 128.0
			bounded = bounded and valley.intersects_block(block, 128.0)
	_check(matches, seed + " repeated samples are exact")
	_check(bounded, seed + " every active sample belongs to detected stream blocks")


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition: failures.append(label)
