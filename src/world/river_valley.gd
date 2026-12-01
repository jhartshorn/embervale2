extends RefCounted

const Generator = preload("res://src/world/generator.gd")
const DistrictLandscape = preload("res://src/world/district_landscape.gd")
const River = preload("res://src/world/river.gd")

const BANK_LEVEL = -0.52
const DRY_LEVEL = -20.0
const NORTH_EDGE = DistrictLandscape.OFFSET.y - DistrictLandscape.CORE.y
const SOUTH_EDGE = DistrictLandscape.OFFSET.y + DistrictLandscape.CORE.y

var spring_center: Vector2
var lake_center: Vector2
var _spring_radii: Vector2
var _lake_radii: Vector2
var _spring_level: float
var _lake_level: float
var _north_banks: Vector2
var _south_banks: Vector2
var _north_tangent: float
var _south_tangent: float
var _phase: float


func _init(seed: String, district_profile: Dictionary) -> void:
	# Both external reaches inherit their actual district cross sections.
	var north := River.edges(district_profile, River.Z_MIN)
	var south := River.edges(district_profile, River.Z_MAX)
	_north_banks = north + Vector2.ONE * DistrictLandscape.OFFSET.x
	_south_banks = south + Vector2.ONE * DistrictLandscape.OFFSET.x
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


func intersects_block(global_origin: Vector2, size: float) -> bool:
	var block := Rect2(global_origin, Vector2.ONE * size)
	return block.intersects(Rect2(Vector2(572, -763), Vector2(176, 199)), true) 		or block.intersects(Rect2(Vector2(605, SOUTH_EDGE), Vector2(325, 147)), true)


func carve(x: float, z: float, ground: float) -> float:
	var section := _cross_section(x, z)
	var upstream := z <= NORTH_EDGE
	if upstream:
		if section.y >= 22.0: return ground
	elif section.x >= 1.65:
		return ground
	var surface := surface_height(z)
	var basin := _north_basin_weight(z) if upstream else _south_basin_weight(z)
	var depth := lerpf(1.72, 3.15, basin)
	var bed := lerpf(surface - depth, surface + 0.52, smoothstep(0.27, 1.0, section.x))
	# Dry shoulders keep water between the banks even on low terrain. In the
	# highlands the shoulder is measured in metres, so a narrower channel
	# cannot turn the surrounding hills into a thin, steep wall.
	var bank := maxf(ground, surface + 0.52)
	if upstream:
		var shelf := lerpf(bed, bank, smoothstep(0.0, 22.0, section.y))
		return lerpf(shelf, ground, smoothstep(16.0, 22.0, section.y))
	var shaped := lerpf(bed, bank, smoothstep(1.0, 1.42, section.x))
	return lerpf(shaped, ground, smoothstep(1.42, 1.65, section.x))


func water_level(x: float, z: float) -> float:
	var cross_section := _cross_section(x, z).x
	if cross_section >= 1.36: return DRY_LEVEL
	# Fade the datum only on already dry banks to avoid sloping water edges.
	return lerpf(surface_height(z), DRY_LEVEL, smoothstep(1.12, 1.36, cross_section))


func wetland_weight(x: float, z: float) -> float:
	return 1.0 - smoothstep(0.88, 1.52, _cross_section(x, z).x)


func surface_height(z: float) -> float:
	if z <= NORTH_EDGE:
		return lerpf(BANK_LEVEL, _spring_level, _north_basin_weight(z))
	if z >= SOUTH_EDGE:
		return lerpf(BANK_LEVEL, _lake_level, _south_basin_weight(z))
	return BANK_LEVEL


func channel_center(z: float) -> float:
	if z <= NORTH_EDGE:
		return _bend(z, NORTH_EDGE, spring_center, _north_banks, _north_tangent, 19.5)
	if z >= SOUTH_EDGE:
		return _bend(z, SOUTH_EDGE, lake_center, _south_banks, _south_tangent, 10.0)
	return INF


func bank_half_width(z: float) -> float:
	if z <= NORTH_EDGE:
		var ratio := smoothstep(0.0, 1.0, (NORTH_EDGE - z) / (NORTH_EDGE - spring_center.y))
		return lerpf((_north_banks.y - _north_banks.x) * 0.5, 6.7, ratio)
	if z >= SOUTH_EDGE:
		var ratio := smoothstep(0.0, 1.0, (z - SOUTH_EDGE) / (lake_center.y - SOUTH_EDGE))
		return lerpf((_south_banks.y - _south_banks.x) * 0.5, 16.5, ratio)
	return 0.0


# The first component normalizes the channel and basin across their widths.
# The second is the signed distance from the nearest bank in metres.
func _cross_section(x: float, z: float) -> Vector2:
	var basin: Vector2
	var radii: Vector2
	if z <= NORTH_EDGE and z > -763.0 and x > 572.0 and x < 748.0:
		basin = spring_center
		radii = _spring_radii
	elif z >= SOUTH_EDGE and z < -57.0 and x > 605.0 and x < 930.0:
		basin = lake_center
		radii = _lake_radii
	else:
		return Vector2.INF
	var delta := (Vector2(x, z) - basin) / radii
	var basin_ratio := delta.length()
	if basin_ratio < 2.8:
		# A few broad scallops give shallow inlets without thin fragments that
		# disappear on the streamed terrain's four-metre lattice.
		var heading := delta.angle()
		basin_ratio /= 1.0 + 0.078 * sin(3.0 * heading + _phase) + 0.072 * cos(5.0 * heading - _phase)
	var reaches_edge := z >= spring_center.y if z <= NORTH_EDGE else z <= lake_center.y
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
	return smoothstep(0.0, 1.0, (NORTH_EDGE - z) / (NORTH_EDGE - spring_center.y))


func _south_basin_weight(z: float) -> float:
	return smoothstep(0.0, 1.0, (z - SOUTH_EDGE) / (lake_center.y - 16.0 - SOUTH_EDGE))


static func _middle(banks: Vector2) -> float:
	return (banks.x + banks.y) * 0.5


static func _draw(seed: String, purpose: String) -> float:
	return float(Generator.draw(seed, "river-valley-v1", purpose)) / 4294967295.0
