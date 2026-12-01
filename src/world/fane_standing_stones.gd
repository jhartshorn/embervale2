extends RefCounted
## The remaining lintels and isolated uprights trace a broken ring around the stair.

const TRILITHONS := [
	[Vector2(-6.65, -0.90), Vector2(-5.55, -4.30), 5.15, 5.36, 0.86],
	[Vector2(3.47, -5.90), Vector2(6.15, -3.70), 5.73, 5.49, 0.92],
	[Vector2(6.75, -0.35), Vector2(5.45, 2.95), 4.31, 4.47, 0.71],
]
const REMAINS := [
	[Vector2(-3.35, -6.05), Vector3(1.65, 4.30, 1.24), -0.47],
	[Vector2(-6.24, 2.76), Vector3(1.72, 4.17, 1.46), 1.02],
	[Vector2(-3.87, 5.62), Vector3(1.78, 3.24, 1.36), 0.48],
	[Vector2(3.85, 5.55), Vector3(1.66, 1.76, 1.34), -0.53],
	[Vector2(-5.19, 0.94), Vector3(2.75, 0.76, 1.18), 0.87],
	[Vector2(4.86, 4.80), Vector3(0.88, 0.46, 0.75), 0.33],
]
const LANDING := [
	[Vector2(-0.12, -3.07), Vector3(2.46, 0.14, 1.19), -0.06],
	[Vector2(-0.83, -4.13), Vector3(1.54, 0.12, 0.94), 0.05],
	[Vector2(0.74, -4.10), Vector3(1.59, 0.13, 0.92), -0.09],
	[Vector2(-0.94, -2.10), Vector3(1.48, 0.12, 0.89), -0.08],
	[Vector2(0.57, -2.15), Vector3(1.55, 0.11, 0.88), 0.09],
	[Vector2(-1.58, -3.12), Vector3(0.54, 0.13, 1.20), 0.13],
	[Vector2(1.50, -2.98), Vector3(0.75, 0.12, 1.17), -0.12],
]
const OUTLINE := [
	Vector2(-0.32, -0.5), Vector2(0.32, -0.5), Vector2(0.5, -0.29), Vector2(0.5, 0.28),
	Vector2(0.30, 0.5), Vector2(-0.31, 0.5), Vector2(-0.5, 0.27), Vector2(-0.5, -0.28),
]
const LEVELS := [0.0, 0.10, 0.52, 0.88, 1.0]
const EDGES := [0.89, 1.0, 0.97, 0.89, 0.75]
const STONE_COLOURS := [Color("b4aea0"), Color("a4aaa4"), Color("aaa18f"), Color("b8b6a9")]
const MOSS := Color("748058")
const FOOTING := 0.24

static var stone_material: StandardMaterial3D


static func build(parent: Node3D, anchor: Vector3, ground_height: Callable) -> void:
	var ring := StaticBody3D.new()
	ring.name = "FaneStandingStones"
	ring.position = anchor
	ring.collision_layer = 1
	ring.collision_mask = 0
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seed := 0
	for arch: Array in TRILITHONS:
		var a := _foot(arch[0], anchor, ground_height)
		var b := _foot(arch[1], anchor, ground_height)
		var tread := Vector2(b.x - a.x, b.z - a.z)
		var angle := -tread.angle()
		var left := Vector3(1.96, arch[2], 1.58)
		var right := Vector3(1.78, arch[3], 1.50)
		_stone(surface, ring, Transform3D(Basis(Vector3.UP, angle - 0.12), a), left, seed)
		_stone(surface, ring, Transform3D(Basis(Vector3.UP, angle + 0.17), b), right, seed + 1)
		var left_seat := a + Vector3.UP * (left.y - 0.18)
		var right_seat := b + Vector3.UP * (right.y - 0.18)
		var span := right_seat - left_seat
		var tilt := atan2(span.y, tread.length())
		var lintel_basis := Basis(Vector3.UP, angle) * Basis(Vector3.BACK, tilt)
		_stone(surface, ring, Transform3D(lintel_basis, left_seat.lerp(right_seat, 0.5)),
			Vector3(span.length() + 1.79, arch[4], 1.66), seed + 2)
		seed += 3
	for stone: Array in REMAINS:
		var point := _foot(stone[0], anchor, ground_height)
		_stone(surface, ring, Transform3D(Basis(Vector3.UP, stone[2]), point), stone[1], seed)
		seed += 1
	# The buried stair's flush flagstones lie on the entrance's walkable slab.
	for flag: Array in LANDING:
		var offset: Vector2 = flag[0]
		var point := Vector3(offset.x, -0.045, offset.y)
		_stone(surface, null, Transform3D(Basis(Vector3.UP, flag[2]), point), flag[1], seed)
		seed += 1
	var visual := MeshInstance3D.new()
	visual.name = "Megaliths"
	visual.mesh = surface.commit()
	visual.material_override = _material()
	ring.add_child(visual)
	parent.add_child(ring)


static func _foot(point: Vector2, anchor: Vector3, ground_height: Callable) -> Vector3:
	var grade: float = ground_height.call(anchor.x + point.x, anchor.z + point.y)
	return Vector3(point.x, grade - anchor.y - FOOTING, point.y)


static func _stone(surface: SurfaceTool, ring: StaticBody3D, pose: Transform3D, size: Vector3, seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8473 + seed * 133
	var lean := Vector2(rng.randf_range(-0.125, 0.125), rng.randf_range(-0.10, 0.10))
	var slip := rng.randf_range(-0.16, 0.16)
	var outline := PackedVector2Array()
	for corner: Vector2 in OUTLINE:
		outline.append(corner + Vector2(rng.randf_range(-0.061, 0.061), rng.randf_range(-0.063, 0.063)))
	var points := PackedVector3Array()
	for level in LEVELS.size():
		var rise: float = LEVELS[level]
		for corner in outline:
			var shift := Vector2(rng.randf_range(-0.039, 0.039), rng.randf_range(-0.042, 0.042))
			var plan := corner * float(EDGES[level]) + lean * rise + shift
			var height := rise * size.y
			if level != 0:
				var weathering := (corner.x * slip + rng.randf_range(-0.060, 0.023)) * minf(size.y, 2.0)
				height += weathering * smoothstep(0.0, 0.45, rise)
			points.append(pose * Vector3(plan.x * size.x, height, plan.y * size.z))
	if ring != null:
		var collision := CollisionShape3D.new()
		var hull := ConvexPolygonShape3D.new()
		hull.points = points
		hull.margin = 0.015
		collision.shape = hull
		ring.add_child(collision)

	var sides := outline.size()
	for level in LEVELS.size() - 1:
		for side in sides:
			var a := level * sides + side
			var b := level * sides + (side + 1) % sides
			_face(surface, points[a], points[b], points[a + sides], pose.origin.y, seed)
			_face(surface, points[b], points[b + sides], points[a + sides], pose.origin.y, seed)
	# Godot's clockwise winding is shared by the irregular shoulders and caps.
	var top := points.size() - sides
	for side in range(1, sides - 1):
		_face(surface, points[0], points[side + 1], points[side], pose.origin.y, seed)
		_face(surface, points[top], points[top + side], points[top + side + 1], pose.origin.y, seed)


static func _face(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, base: float, seed: int) -> void:
	var normal := (c - a).cross(b - a).normalized()
	var stone: Color = STONE_COLOURS[seed % STONE_COLOURS.size()]
	for point: Vector3 in [a, b, c]:
		var stain := 0.5 + 0.5 * sin(point.x * 2.4 + point.z * 3.1 + point.y * 2.7)
		var damp := 1.0 - smoothstep(0.22, 1.65, point.y - minf(base, 0.0))
		var mottling := stain * (0.16 + 0.66 * damp)
		var colour := stone.darkened(0.17 * damp).lerp(MOSS, mottling)
		surface.set_color(colour)
		surface.set_normal(normal)
		surface.add_vertex(point)


static func _material() -> StandardMaterial3D:
	if stone_material == null:
		var grain := FastNoiseLite.new()
		grain.seed = 5846
		grain.frequency = 0.078
		grain.fractal_octaves = 4
		var ramp := Gradient.new()
		ramp.colors = PackedColorArray([Color("89847e"), Color("ffffff")])
		var texture := NoiseTexture2D.new()
		texture.width = 128
		texture.height = 128
		texture.seamless = true
		texture.noise = grain
		texture.color_ramp = ramp
		stone_material = StandardMaterial3D.new()
		stone_material.vertex_color_use_as_albedo = true
		stone_material.vertex_color_is_srgb = true
		stone_material.albedo_texture = texture
		stone_material.uv1_triplanar = true
		stone_material.uv1_scale = Vector3.ONE * 0.42
		stone_material.roughness = 0.95
		stone_material.metallic_specular = 0.18
	return stone_material
