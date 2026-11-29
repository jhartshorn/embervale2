extends RefCounted

# Draw the same sampled bank geometry as the playable river. Clipping the
# polygon keeps panned and zoomed water inside each map's frame.
const River = preload("res://src/world/river.gd")
const Z_MIN = -180.0
const Z_MAX = 180.0
const STEP = 4.0

static func outline(profile: Dictionary, project: Callable) -> PackedVector2Array:
	var result = PackedVector2Array()
	if profile.is_empty(): return result
	for i in range(int((Z_MAX - Z_MIN) / STEP) + 1):
		var z = Z_MIN + float(i) * STEP
		var banks: Vector2 = River.edges(profile, z)
		result.append(project.call(Vector3(banks.x, 0, z)))
	for i in range(int((Z_MAX - Z_MIN) / STEP), -1, -1):
		var z = Z_MIN + float(i) * STEP
		var banks: Vector2 = River.edges(profile, z)
		result.append(project.call(Vector3(banks.y, 0, z)))
	return result

static func polygons(profile: Dictionary, bounds: Rect2, project: Callable) -> Array:
	if profile.is_empty() or not bounds.has_area(): return []
	var clip = PackedVector2Array([bounds.position, Vector2(bounds.end.x, bounds.position.y), bounds.end, Vector2(bounds.position.x, bounds.end.y)])
	# A bank grazing a viewport corner can leave a subpixel sliver that
	# Clipper accepts but the renderer cannot triangulate.
	return Geometry2D.intersect_polygons(outline(profile, project), clip).filter(
		func(polygon: PackedVector2Array): return not Geometry2D.triangulate_polygon(polygon).is_empty())

static func draw_water(canvas: Control, profile: Dictionary, bounds: Rect2, project: Callable, colour: Color) -> void:
	for polygon in polygons(profile, bounds, project):
		canvas.draw_colored_polygon(polygon, colour)
