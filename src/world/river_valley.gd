extends RefCounted

const Generator = preload("res://src/world/generator.gd")
const DistrictLandscape = preload("res://src/world/district_landscape.gd")
const River = preload("res://src/world/river.gd")

const BANK_LEVEL = -0.52
const DRY_LEVEL = -20.0
const NORTH_EDGE = DistrictLandscape.OFFSET.y - DistrictLandscape.CORE.y
const SOUTH_EDGE = DistrictLandscape.OFFSET.y + DistrictLandscape.CORE.y
const SHOULDER = 22.0

var spring_center: Vector2
var lake_center: Vector2
var north_edge: float
var south_edge: float
var _offset: Vector2
var _profile: Dictionary
var _north_bounds: Rect2
var _south_bounds: Rect2
var _channel_bounds: Rect2
var _spring_radii: Vector2
var _lake_radii: Vector2
var _spring_level: float
var _lake_level: float
var _north_banks: Vector2
var _south_banks: Vector2
var _north_tangent: float
var _south_tangent: float
var _phase: float


func _init(seed: String, district_profile: Dictionary, offset: Vector2 = DistrictLandscape.OFFSET) -> void:
	_offset = offset
	_profile = district_profile
	north_edge = offset.y + River.Z_MIN
	south_edge = offset.y + River.Z_MAX
	# Both reaches meet the seeded crossing profile with a matching tangent.
	var north := River.edges(district_profile, River.Z_MIN)
	var south := River.edges(district_profile, River.Z_MAX)
	_north_banks = north + Vector2.ONE * offset.x
	_south_banks = south + Vector2.ONE * offset.x
	var north_inner := River.edges(district_profile, River.Z_MIN + River.STEP)
	var south_inner := River.edges(district_profile, River.Z_MAX - River.STEP)
	_north_tangent = (_middle(north_inner) - _middle(north)) / River.STEP
	_south_tangent = (_middle(south) - _middle(south_inner)) / River.STEP
	_phase = TAU * _draw(seed, "bend")
	spring_center = Vector2(lerpf(635.0, 673.0, _draw(seed, "headwater-x")),
		lerpf(-712.0, -682.0, _draw(seed, "headwater-z")))
	lake_center = Vector2(lerpf(786.0, 812.0, _draw(seed, "lake-x")),
		lerpf(-141.0, -124.0, _draw(seed, "lake-z")))
	_spring_radii = Vector2(lerpf(20.0, 24.0, _draw(seed, "spring-width")),
		lerpf(16.0, 25.0, _draw(seed, "spring-length")))
	_lake_radii = Vector2(lerpf(44.0, 57.0, _draw(seed, "lake-width")),
		lerpf(25.0, 34.0, _draw(seed, "lake-length")))
	_spring_level = lerpf(2.5, 3.1, _draw(seed, "spring-height"))
	_lake_level = lerpf(-2.3, -1.9, _draw(seed, "lake-height"))
	# Keep the terminal basins in open country as the crossings move. In
	# particular the lower basin stays east of March Watch and its approach.
	var spring_extent := _spring_radii * 1.2 + Vector2.ONE * SHOULDER
	var lake_extent := (_lake_radii * 1.2 + Vector2.ONE * SHOULDER).max(_lake_radii * 1.98)
	var north_corner := Vector2(minf(offset.x - 60.0, spring_center.x - spring_extent.x), spring_center.y - spring_extent.y)
	var south_corner := Vector2(minf(offset.x - 60.0, lake_center.x - lake_extent.x), south_edge)
	_north_bounds = Rect2(north_corner,
		Vector2(maxf(offset.x + 60.0, spring_center.x + spring_extent.x), north_edge) - north_corner)
	_south_bounds = Rect2(south_corner,
		Vector2(maxf(offset.x + 60.0, lake_center.x + lake_extent.x), lake_center.y + lake_extent.y) - south_corner)
	_channel_bounds = Rect2(Vector2(offset.x - 48.0, north_edge), Vector2(96.0, south_edge - north_edge))


func intersects_block(global_origin: Vector2, size: float) -> bool:
	var block := Rect2(global_origin, Vector2.ONE * size)
	return (block.intersects(_north_bounds, true)
		or block.intersects(_south_bounds, true)
		or block.intersects(_channel_bounds, true))


func carve(x: float, z: float, ground: float) -> float:
	var section := _cross_section(x, z)
	if section.y >= SHOULDER and (z <= south_edge or section.x >= 1.65): return ground
	var surface := surface_height(z)
	var basin := _north_basin_weight(z) if z <= north_edge else _south_basin_weight(z)
	var depth := lerpf(1.72, 3.15, basin)
	var bed := lerpf(surface - depth, surface + 0.52, smoothstep(0.27, 1.0, section.x))
	# Dry shoulders blend gradually even where the surrounding terrain is high.
	var bank := maxf(ground, surface + 0.52)
	var shelf := lerpf(bed, bank, smoothstep(0.0, SHOULDER, section.y))
	var shaped := lerpf(shelf, ground, smoothstep(16.0, SHOULDER, section.y))
	if z <= south_edge: return shaped
	var low_bank := lerpf(bed, bank, smoothstep(1.0, 1.42, section.x))
	var low_reach := lerpf(low_bank, ground, smoothstep(1.42, 1.65, section.x))
	return lerpf(shaped, low_reach, smoothstep(0.0, 30.0, z - south_edge))


func water_level(x: float, z: float) -> float:
	var cross_section := _cross_section(x, z).x
	if cross_section >= 1.36: return DRY_LEVEL
	# Fade the datum only on already dry banks to avoid sloping water edges.
	return lerpf(surface_height(z), DRY_LEVEL, smoothstep(1.12, 1.36, cross_section))


func wetland_weight(x: float, z: float) -> float:
	return 1.0 - smoothstep(0.88, 1.52, _cross_section(x, z).x)


func surface_height(z: float) -> float:
	if z <= north_edge:
		return lerpf(BANK_LEVEL, _spring_level, _north_basin_weight(z))
	if z >= south_edge:
		return lerpf(BANK_LEVEL, _lake_level, _south_basin_weight(z))
	return BANK_LEVEL


func channel_center(z: float) -> float:
	if z <= north_edge:
		return _bend(z, north_edge, spring_center, _north_banks, _north_tangent, 19.5)
	if z >= south_edge:
		return _bend(z, south_edge, lake_center, _south_banks, _south_tangent, 10.0)
	return _offset.x + _middle(River.edges(_profile, z - _offset.y))


func bank_half_width(z: float) -> float:
	if z <= north_edge:
		var ratio := smoothstep(0.0, 1.0, (north_edge - z) / (north_edge - spring_center.y))
		return lerpf((_north_banks.y - _north_banks.x) * 0.5, 6.7, ratio)
	if z >= south_edge:
		var ratio := smoothstep(0.0, 1.0, (z - south_edge) / (lake_center.y - south_edge))
		return lerpf((_south_banks.y - _south_banks.x) * 0.5, 16.5, ratio)
	var banks := River.edges(_profile, z - _offset.y)
	return (banks.y - banks.x) * 0.5


# The first component normalizes the channel and basin across their widths.
# The second is the signed distance from the nearest bank in metres.
func _cross_section(x: float, z: float) -> Vector2:
	var point := Vector2(x, z)
	if _channel_bounds.has_point(point):
		var banks := River.edges(_profile, z - _offset.y)
		var across := absf(x - _offset.x - _middle(banks))
		var width := (banks.y - banks.x) * 0.5
		return Vector2(across / width, across - width)
	var basin: Vector2
	var radii: Vector2
	var upstream := z < north_edge
	if upstream and _north_bounds.has_point(point):
		basin = spring_center
		radii = _spring_radii
	elif z >= south_edge and _south_bounds.has_point(point):
		basin = lake_center
		radii = _lake_radii
	else:
		return Vector2.INF
	var delta := (point - basin) / radii
	var basin_ratio := delta.length()
	if basin_ratio < 2.8:
		# A few broad scallops give shallow inlets without thin fragments that
		# disappear on the streamed terrain's four-metre lattice.
		var heading := delta.angle()
		basin_ratio /= 1.0 + 0.078 * sin(3.0 * heading + _phase) + 0.072 * cos(5.0 * heading - _phase)
	var reaches_edge := z >= spring_center.y if upstream else z <= lake_center.y
	var distance := (basin_ratio - 1.0) * minf(radii.x, radii.y)
	if not reaches_edge: return Vector2(basin_ratio, distance)
	var width := bank_half_width(z)
	var across := absf(x - channel_center(z))
	return Vector2(minf(basin_ratio, across / width), minf(distance, across - width))


func _bend(z: float, edge: float, basin: Vector2, banks: Vector2, tangent: float, amplitude: float) -> float:
	var progress := clampf((z - edge) / (basin.y - edge), 0.0, 1.0)
	var skirt := sin(PI * progress)
	return (lerpf(_middle(banks), basin.x, smoothstep(0.0, 1.0, progress))
		+ tangent * (z - edge) * (1.0 - smoothstep(0.0, 0.25, progress))
		+ amplitude * skirt * skirt * sin(TAU * progress + _phase))


func _north_basin_weight(z: float) -> float:
	return smoothstep(0.0, 1.0, (north_edge - z) / (north_edge - spring_center.y))


func _south_basin_weight(z: float) -> float:
	return smoothstep(0.0, 1.0, (z - south_edge) / (lake_center.y - 16.0 - south_edge))


static func _middle(banks: Vector2) -> float:
	return (banks.x + banks.y) * 0.5


static func _draw(seed: String, purpose: String) -> float:
	return float(Generator.draw(seed, "river-valley-v1", purpose)) / 4294967295.0
