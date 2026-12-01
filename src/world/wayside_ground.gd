extends RefCounted

const Wear = preload("res://src/world/wayside_ground.gdshader")
const MESH_LIFT := 0.027

static var finish: ShaderMaterial


static func build(terrain: Node3D, chunk: Node3D, stops: Array) -> void:
	if stops.is_empty(): return
	var ground := chunk.get_node_or_null("Terrain") as MeshInstance3D
	if ground == null or ground.mesh == null: return
	var arrays: Array = ground.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colours: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var row := roundi(sqrt(vertices.size()))
	if row < 2 or row * row != vertices.size(): return
	var spacing := vertices[1].x - vertices[0].x
	var start := Vector2(vertices[0].x, vertices[0].z)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for stop in stops:
		var pose: Transform3D = stop.pose
		var centre := Vector2(pose.origin.x, pose.origin.z)
		var tangent := Vector2(pose.basis.x.x, pose.basis.x.z).normalized()
		var road_offset: float = terrain._global_z(centre.y)
		var side := signf(road_offset)
		var outward := Vector2(tangent.y, -tangent.x)
		if signf(outward.y) != side: outward = -outward
		var phase := fposmod(float(terrain._global_x(centre.x)) * 0.143 + road_offset * 0.317, 1.0)
		var profile := float(stop.variant) + (0.0 if absf(road_offset) < 12.9 else 4.0) + 0.1 + phase * 0.75
		var first := _cell(centre - Vector2(5.8, 4.7), start, spacing, row - 2)
		var last := _cell(centre + Vector2(5.8, 4.7), start, spacing, row - 2)
		# Use the ground's real two-triangle cells, including on a streamed slope.
		# The shader shapes the transparent footprint inside these few cells.
		for z in range(first.y, last.y + 1):
			for x in range(first.x, last.x + 1):
				var a := z * row + x
				for id in [a, a + 1, a + row, a + 1, a + row + 1, a + row]:
					var vertex := vertices[id]
					var offset := Vector2(vertex.x, vertex.z) - centre
					surface.set_uv(Vector2(offset.dot(tangent), offset.dot(outward)))
					surface.set_uv2(Vector2(profile, road_offset * side + offset.y * side))
					surface.set_color(colours[id])
					surface.set_normal(normals[id])
					surface.add_vertex(vertex + Vector3.UP * MESH_LIFT)
	if finish == null:
		finish = ShaderMaterial.new()
		finish.shader = Wear
	var wear := MeshInstance3D.new()
	wear.name = "WaysideGroundWear"
	wear.mesh = surface.commit()
	wear.material_override = finish
	wear.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chunk.add_child(wear)


static func _cell(point: Vector2, start: Vector2, spacing: float, limit: int) -> Vector2i:
	var index := (point - start) / spacing
	return Vector2i(clampi(floori(index.x), 0, limit), clampi(floori(index.y), 0, limit))
