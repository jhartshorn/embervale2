extends RefCounted
## Small colour accents share one opaque mesh per location.

static var lobe: Dictionary
static var material: StandardMaterial3D


static func inn(parent: Node3D, anchor: Vector3) -> void:
	var tool := _begin()
	for side in [-1.0, 1.0]:
		var base := anchor + Vector3(side * 4.8, 0, 1.0)
		_shape(tool, base + Vector3.UP * 0.12, Vector3(0.78, 0.29, 0.54), Color("9c8363"))
		_shape(tool, base + Vector3.UP * 0.23, Vector3(0.69, 0.13, 0.45), Color("5a5040"))
		for i in 5:
			var point := base + Vector3((i - 2) * 0.25, 0.28, sin(i * 2.5) * 0.17)
			_shape(tool, point, Vector3(0.29, 0.26, 0.26), Color("5a7545").lightened(i * 0.035))
			if i != 1:
				var sprig := point + Vector3(0, 0.28 + 0.09 * float(i % 2), 0.05)
				_shape(tool, sprig - Vector3.UP * 0.11, Vector3(0.035, 0.27, 0.035), Color("809354"))
				var petals := Color("d9ac8a") if i % 2 == 0 else Color("c9aad1")
				_blossom(tool, sprig, petals)
	_add_mesh(parent, "InnHerbBoxes", tool)


static func fane(parent: Node3D) -> void:
	var tool := _begin()
	for base in [Vector3(-5.88, 0.012, 2.7), Vector3(5.69, 0.012, -4.6),
			Vector3(-6.04, 0.012, -15.14), Vector3(5.72, 0.012, -22.02)]:
		_shape(tool, base + Vector3.UP * 0.055, Vector3(0.66, 0.09, 0.32), Color("415c50"))
		for index in 3:
			var origin: Vector3 = base + Vector3(0.21 * (index - 1), 0.15, (index % 2) * 0.2)
			var height := 0.22 + 0.11 * index
			_shape(tool, origin + Vector3.UP * 0.045, Vector3(0.08, height, 0.075), Color("b7b7a0"))
			_shape(tool, origin + Vector3.UP * (height * 0.5 + 0.065),
				Vector3(0.18 + 0.025 * index, 0.105, 0.16 + 0.022 * index), Color("8cb2a3"))
	_add_mesh(parent, "FaneMossAndCaps", tool)


static func _begin() -> SurfaceTool:
	if lobe.is_empty():
		var seed_mesh := SphereMesh.new()
		seed_mesh.radial_segments = 8
		seed_mesh.rings = 4
		var arrays := seed_mesh.get_mesh_arrays()
		lobe = {"vertices": arrays[Mesh.ARRAY_VERTEX], "normals": arrays[Mesh.ARRAY_NORMAL],
			"indices": arrays[Mesh.ARRAY_INDEX]}
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	return tool


static func _shape(tool: SurfaceTool, point: Vector3, size: Vector3, color: Color) -> void:
	for index: int in lobe.indices:
		tool.set_normal((lobe.normals[index] / size).normalized())
		tool.set_color(color)
		tool.add_vertex(point + size * lobe.vertices[index])


static func _blossom(tool: SurfaceTool, point: Vector3, color: Color) -> void:
	for index in 4:
		var angle := index * PI / 2.0
		_shape(tool, point + Vector3(cos(angle), 0.0, sin(angle)) * 0.08,
			Vector3(0.14, 0.11, 0.14), color)
	_shape(tool, point + Vector3.UP * 0.04, Vector3(0.105, 0.07, 0.105), Color("e2bd70"))


static func _add_mesh(parent: Node3D, name: String, tool: SurfaceTool) -> void:
	if material == null:
		material = StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		material.roughness = 1.0
	tool.index()
	var mesh := MeshInstance3D.new()
	mesh.name = name
	mesh.mesh = tool.commit()
	mesh.material_override = material
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh)
