extends RefCounted

const SIDES := 8
const LEVELS := [
	[0.0, 0.22, 0.60, 0.86, 1.0],
	[0.0, 0.25, 0.64, 0.88, 1.0],
]
const RADII := [
	[0.38, 0.51, 0.46, 0.35, 0.19],
	[0.40, 0.51, 0.43, 0.32, 0.21],
]
const STONE_BASE := Color("8d9088")
const STONE_CROWN := Color("d2d4cb")
const MOSS_STONE := Color("859561")

static var rocks: Array[ArrayMesh] = [null, null]
static var rock_hulls: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
static var rock_material: StandardMaterial3D


static func mesh(variant: int) -> Mesh:
	if rocks[variant] == null:
		_build(variant)
	return rocks[variant]


static func material() -> Material:
	if rock_material == null:
		rock_material = StandardMaterial3D.new()
		rock_material.vertex_color_use_as_albedo = true
		rock_material.vertex_color_is_srgb = true
		rock_material.roughness = 0.9
		rock_material.metallic_specular = 0.20
	return rock_material


static func hull_points(variant: int) -> PackedVector3Array:
	if rocks[variant] == null:
		_build(variant)
	return rock_hulls[variant]


static func _build(variant: int) -> void:
	var points := PackedVector3Array()
	var minimum := Vector2(INF, INF)
	var maximum := Vector2(-INF, -INF)
	var profile: Array = LEVELS[variant]
	var lean := Vector2(0.13, -0.04) if variant == 0 else Vector2(-0.08, 0.15)
	# The same convex outline is scaled at each level. The taper steepens
	# towards the top so the collision hull and visible shoulders coincide.
	for level in profile.size():
		var height: float = profile[level]
		for side in SIDES:
			var angle := float(side) * TAU / SIDES + 0.19 * variant + 0.10 * sin(side * 2.40)
			var irregularity := 1.0 + 0.12 * sin(2.0 * angle + variant) + 0.055 * cos(3.0 * angle)
			var plan := Vector2.from_angle(angle) * float(RADII[variant][level]) * irregularity + lean * height
			minimum = minimum.min(plan)
			maximum = maximum.max(plan)
			points.append(Vector3(plan.x, height, plan.y))
	var span := maximum - minimum
	var centre := (maximum + minimum) * 0.5
	for i in points.size():
		var point := points[i]
		points[i] = Vector3((point.x - centre.x) / span.x, point.y, (point.z - centre.y) / span.y)
	rock_hulls[variant] = points

	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for level in profile.size() - 1:
		for side in SIDES:
			var next := (side + 1) % SIDES
			var lower := level * SIDES
			var upper := lower + SIDES
			_face(surface, points[lower + side], points[lower + next], points[upper + side], side, variant)
			_face(surface, points[lower + next], points[upper + next], points[upper + side], side, variant)
	var top := points.size() - SIDES
	for side in range(1, SIDES - 1):
		_face(surface, points[0], points[side + 1], points[side], side, variant)
		_face(surface, points[top], points[top + side], points[top + side + 1], side, variant)
	rocks[variant] = surface.commit()


static func _face(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, side: int, variant: int) -> void:
	var normal := (c - a).cross(b - a).normalized()
	var grain := 0.04 * sin((side + 1) * 2.39996 + variant)
	for point: Vector3 in [a, b, c]:
		var round_normal := Vector3(point.x * 1.7, point.y - 0.42, point.z * 1.7).normalized()
		var colour := STONE_BASE.lerp(STONE_CROWN, smoothstep(0.07, 0.94, point.y)) * (1.0 + grain)
		# Feather an uneven band of muted moss across only one shoulder.
		var moss_edge := (point.z if variant == 0 else -point.x) + 0.07 * sin(point.x * 17.0)
		var moss := smoothstep(0.06, 0.37, moss_edge) * smoothstep(0.24, 0.62, point.y)
		colour = colour.lerp(MOSS_STONE, moss * (1.0 - smoothstep(0.84, 1.0, point.y)) * 0.73)
		surface.set_normal(normal.lerp(round_normal, 0.30).normalized())
		surface.set_color(colour)
		surface.add_vertex(point)
