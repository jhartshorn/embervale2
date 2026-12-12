extends RefCounted

# Bake a single coloured mesh per landmark. The orthographic overhead view sees
# more of the top than the front, so the identifying marks face the sky.
const SHADE := Color("292734")
const TRIM := Color("b7804f")
const STONE := Color("69637a")


static func scenery(stage_id: int) -> Mesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	match stage_id:
		0: # Turnip greens
			_part(s, _round(), Vector3(0, 0.08, 0), Vector3(0.26, 0.22, 0.26), Color("dac49e"))
			for i in 3:
				var yaw := TAU * i / 3.0
				var offset := Vector3(0, 0.31, 0.18).rotated(Vector3.UP, yaw)
				_part(s, _round(), offset, Vector3(0.11, 0.07, 0.24), Color("99af49"), yaw)
		1: # Berry bushes
			_part(s, _round(), Vector3(0, 0.12, 0), Vector3(0.52, 0.34, 0.48), Color("55682f"))
			for i in 5:
				var offset := Vector3(0, 0.36, 0.29).rotated(Vector3.UP, TAU * i / 5.0)
				_part(s, _round(), offset, Vector3.ONE * 0.105, Color("d9463c"))
		2: # Water lilies
			_part(s, _drum(), Vector3.ZERO, Vector3(0.52, 0.05, 0.44), Color("457739"))
			for i in 5:
				var yaw := TAU * i / 5.0
				var offset := Vector3(0, 0.1, 0.12).rotated(Vector3.UP, yaw)
				_part(s, _round(), offset, Vector3(0.07, 0.08, 0.18), Color("e2aec1"), yaw)
			_part(s, _round(), Vector3(0, 0.17, 0), Vector3.ONE * 0.1, Color("ebbb49"))
		3: # Sunken headstones
			_part(s, BoxMesh.new(), Vector3(0, 0.05, 0), Vector3(0.72, 0.10, 1.05), Color("514c5b"))
			_part(s, BoxMesh.new(), Vector3(0, 0.33, -0.4), Vector3(0.68, 0.66, 0.27), Color("8b8996"))
			_part(s, BoxMesh.new(), Vector3(0, 0.112, 0.11), Vector3(0.078, 0.03, 0.54), Color("aba4a8"))
			_part(s, BoxMesh.new(), Vector3(0, 0.112, 0.03), Vector3(0.38, 0.04, 0.085), Color("aba4a8"))
	return _finish(s)


static func shrine(kind: String, color: Color) -> Mesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	_part(s, _drum(), Vector3(0, 0.06, 0), Vector3(1.22, 0.12, 1.22), SHADE)
	_part(s, _drum(), Vector3(0, 0.15, 0), Vector3(1.09, 0.12, 1.09), TRIM)
	match kind:
		"star":
			_part(s, _drum(), Vector3(0, 0.29, 0), Vector3(1.00, 0.18, 1.00), STONE)
			_part(s, _drum(), Vector3(0, 0.39, 0), Vector3(0.88, 0.04, 0.88), SHADE)
			_star(s, color)
		"well":
			for i in 10:
				var yaw := TAU * i / 10.0
				var offset := Vector3(0, 0.43, 0.9).rotated(Vector3.UP, yaw)
				_part(s, BoxMesh.new(), offset, Vector3(0.5, 0.45, 0.28), STONE.lightened(0.2), yaw)
			_part(s, _drum(), Vector3(0, 0.4, 0), Vector3(0.85, 0.14, 0.85), color.darkened(0.55))
			_part(s, BoxMesh.new(), Vector3(0, 0.84, 0), Vector3(1.04, 0.21, 0.31), color)
			_part(s, BoxMesh.new(), Vector3(0, 0.84, 0), Vector3(0.31, 0.22, 1.04), color)
		"flame":
			_part(s, _drum(1.0, 0.66), Vector3(0, 0.38, 0), Vector3(0.93, 0.37, 0.93), SHADE)
			_part(s, _drum(), Vector3(0, 0.59, 0), Vector3(0.98, 0.12, 0.98), TRIM)
			_part(s, _drum(), Vector3(0, 0.66, 0), Vector3(0.87, 0.09, 0.87), Color("cf3d17"))
			_part(s, _round(), Vector3(0, 0.79, 0.26), Vector3(0.68, 0.23, 0.55), color)
			for side in [-1, 1]:
				var offset := Vector3(side * 0.43, 1.1, -0.12)
				_part(s, _drum(0.0), offset, Vector3(0.31, 0.68, 0.44),
					color, 0.0, Vector3(side * 0.26, 0, -0.57))
			_part(s, _drum(0.0), Vector3(0.07, 1.24, 0.17), Vector3(0.48, 0.86, 0.46),
				Color("ffdf51"), 0.0, Vector3(-0.22, 0, -0.78))
		"relic":
			for i in 12:
				var yaw := TAU * i / 12.0
				var offset := Vector3(0, 0.33, 0.80).rotated(Vector3.UP, yaw)
				_part(s, BoxMesh.new(), offset, Vector3(0.98, 0.24, 0.14), Color("d9a461"), yaw + 0.34)
			_part(s, _round(true), Vector3(0, 0.91, -0.04), Vector3(0.58, 0.72, 0.83), Color("ffbf24"))
			_part(s, _round(), Vector3(-0.23, 1.49, -0.29), Vector3(0.16, 0.1, 0.22), color)
	return _finish(s)


static func _star(s: SurfaceTool, color: Color) -> void:
	for i in 10:
		var a := 0.93 if i % 2 == 0 else 0.44
		var b := 1.37 - a
		s.set_normal(Vector3.UP)
		s.set_color(color.lightened(0.5))
		s.add_vertex(Vector3(0, 1.16, 0))
		s.set_color(color if i % 2 == 0 else Color("ed9138"))
		s.add_vertex(Vector3(0, 0.64, -a).rotated(Vector3.DOWN, TAU * i / 10.0))
		s.add_vertex(Vector3(0, 0.64, -b).rotated(Vector3.DOWN, TAU * (i + 1) / 10.0))


static func _round(fine := false) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 10 if fine else 6
	mesh.rings = 3 if fine else 2
	return mesh


static func _drum(top := 1.0, bottom := 1.0) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = 1.0
	mesh.radial_segments = 8
	mesh.rings = 0
	return mesh


static func _part(s: SurfaceTool, mesh: PrimitiveMesh, offset: Vector3, size: Vector3, color: Color,
		yaw := 0.0, lean := Vector3.ZERO) -> void:
	var arrays := mesh.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for index in arrays[Mesh.ARRAY_INDEX]:
		s.set_color(color)
		s.set_normal((normals[index] / size).normalized().rotated(Vector3.UP, yaw))
		var vertex := vertices[index]
		s.add_vertex((vertex * size).rotated(Vector3.UP, yaw) + offset + lean * (vertex.y + 0.5))


static func _finish(s: SurfaceTool) -> Mesh:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.95
	s.set_material(material)
	s.index()
	return s.commit()
