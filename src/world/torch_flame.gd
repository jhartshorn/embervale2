extends RefCounted

const SHADER := preload("res://src/world/torch_flame.gdshader")
const SIDES := 7
const PROFILE: Array[Vector2] = [
	Vector2(0.00, 0.73), Vector2(0.14, 1.00), Vector2(0.31, 0.89),
	Vector2(0.50, 0.62), Vector2(0.69, 0.43), Vector2(0.84, 0.25),
]
const OUTER: Array[Color] = [Color("e95b21"), Color("ffaf39"), Color("ff7629")]
const INNER: Array[Color] = [Color("ff9a2b"), Color("ffe098"), Color("ffb23b")]

static var mesh: ArrayMesh
static var material: ShaderMaterial


static func create(position: Vector3, phase: float) -> MeshInstance3D:
	if mesh == null:
		_build_mesh()
	var flame := MeshInstance3D.new()
	flame.name = "BrazierFlame"
	flame.position = position
	flame.mesh = mesh
	flame.material_override = material
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Include the highest rising ember and the fully bent tips.
	flame.custom_aabb = AABB(Vector3(-0.54, -0.04, -0.54), Vector3(1.08, 1.48, 1.08))
	flame.set_instance_shader_parameter(&"flame_phase", phase)
	return flame


static func update(flame: MeshInstance3D, time: float, motion: float) -> void:
	flame.set_instance_shader_parameter(&"flame_time", time)
	flame.set_instance_shader_parameter(&"flame_motion", motion)


static func _build_mesh() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tongue(surface, 0, Vector2(-0.045, 0.015), Vector2(0.29, -0.12), 0.89, 0.26, OUTER)
	_tongue(surface, 1, Vector2(0.13, -0.085), Vector2(-0.02, -0.21), 0.67, 0.17, OUTER)
	_tongue(surface, 2, Vector2(-0.15, -0.04), Vector2(-0.22, 0.11), 0.57, 0.14, OUTER)
	_tongue(surface, 3, Vector2(0.065, 0.13), Vector2(0.16, 0.04), 0.54, 0.17, INNER)
	_tongue(surface, 4, Vector2(-0.06, -0.15), Vector2(-0.14, -0.11), 0.48, 0.14, INNER)
	for spark in 3:
		_spark(surface, spark)
	surface.index()
	mesh = surface.commit()
	material = ShaderMaterial.new()
	material.shader = SHADER


static func _tongue(surface: SurfaceTool, index: int, base: Vector2, lean: Vector2,
		height: float, radius: float, colours: Array[Color]) -> void:
	# Broad roots intersect the ember bed. Curved, rotating rings narrow to a point.
	var turn := float(index) * 2.4
	var curl := lean.orthogonal().normalized() * 0.065
	var rings: Array[PackedVector3Array] = []
	var ring_colours: Array[Color] = []
	for ring in PROFILE:
		var rise := ring.x
		var centre := base + lean * rise * rise + curl * sin(PI * rise)
		var points := PackedVector3Array()
		for side in SIDES:
			var angle := turn + TAU * float(side) / SIDES + rise * 0.75
			var spread := Vector2.from_angle(angle) * radius * ring.y
			var point := centre + spread * Vector2(1.0, 0.82)
			points.append(Vector3(point.x, height * rise, point.y))
		rings.append(points)
		var warm := colours[0].lerp(colours[1], smoothstep(0.0, 0.23, rise))
		ring_colours.append(warm.lerp(colours[2], smoothstep(0.30, 0.97, rise)))
	var tip := base + lean
	var uv := Vector2(turn, 0.0)
	for ring in rings.size() - 1:
		for side in SIDES:
			var next := (side + 1) % SIDES
			_vertex(surface, rings[ring][side], ring_colours[ring], uv)
			_vertex(surface, rings[ring][next], ring_colours[ring], uv)
			_vertex(surface, rings[ring + 1][side], ring_colours[ring + 1], uv)
			_vertex(surface, rings[ring][next], ring_colours[ring], uv)
			_vertex(surface, rings[ring + 1][next], ring_colours[ring + 1], uv)
			_vertex(surface, rings[ring + 1][side], ring_colours[ring + 1], uv)
	for side in SIDES:
		_vertex(surface, rings[-1][side], ring_colours[-1], uv)
		_vertex(surface, rings[-1][(side + 1) % SIDES], ring_colours[-1], uv)
		_vertex(surface, Vector3(tip.x, height, tip.y), colours[2], uv)


static func _spark(surface: SurfaceTool, index: int) -> void:
	var uv := Vector2(float(index) / 3.0, 1.0)
	var size := 0.022 + float(index) * 0.004
	var bright := Color("ffbe58")
	var rim := Color("f37b28")
	for side in 4:
		var first := Vector2.from_angle(side * TAU / 4.0) * size
		var second := Vector2.from_angle((side + 1) * TAU / 4.0) * size
		var left := Vector3(first.x, 0.0, first.y)
		var right := Vector3(second.x, 0.0, second.y)
		_vertex(surface, left, bright, uv)
		_vertex(surface, right, bright, uv)
		_vertex(surface, Vector3.UP * size * 1.6, rim, uv)
		_vertex(surface, right, bright, uv)
		_vertex(surface, left, bright, uv)
		_vertex(surface, Vector3.DOWN * size, rim, uv)


static func _vertex(surface: SurfaceTool, point: Vector3, colour: Color, uv: Vector2) -> void:
	surface.set_color(colour)
	surface.set_uv(uv)
	surface.add_vertex(point)
