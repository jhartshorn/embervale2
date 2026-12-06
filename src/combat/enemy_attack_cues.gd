extends RefCounted

const SLAM_HEIGHT = 1.35
const SLAM_SAMPLES = 40


static func material(colour: Color) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	result.albedo_color = colour
	if colour.a < 1.0: result.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return result


static func ring(radius: float, width: float, colour: Color) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - width
	mesh.outer_radius = radius
	mesh.rings = 32
	mesh.ring_segments = 8
	return _shape(mesh, colour)


static func slam(colour: Color) -> MeshInstance3D:
	var instance := _shape(ImmediateMesh.new(), colour)
	var outline := instance.material_override as StandardMaterial3D
	outline.cull_mode = BaseMaterial3D.CULL_DISABLED
	outline.vertex_color_use_as_albedo = true
	return instance


static func place_slam(instance: MeshInstance3D, radius: float) -> void:
	# Project the warning to walkable surfaces inside the same vertical band
	# as the impact. Gaps across cliffs are intentional.
	var mesh := instance.mesh as ImmediateMesh
	mesh.clear_surfaces()
	var space := instance.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.new()
	query.collision_mask = 1
	var origin := instance.global_position
	var started := false
	for band: Vector2 in [Vector2(radius - 0.17, radius), Vector2(radius - 0.33, radius - 0.25)]:
		var inner := PackedVector3Array()
		var outer := PackedVector3Array()
		for i in SLAM_SAMPLES:
			var angle := TAU * float(i) / SLAM_SAMPLES
			var direction := Vector3(cos(angle), 0.0, sin(angle))
			inner.append(_floor_point(instance, space, query, origin + direction * band.x))
			outer.append(_floor_point(instance, space, query, origin + direction * band.y))
		for i in SLAM_SAMPLES:
			var next := (i + 1) % SLAM_SAMPLES
			var a := inner[i]
			var b := outer[i]
			var c := outer[next]
			var d := inner[next]
			if not a.is_finite() or not b.is_finite() or not c.is_finite() or not d.is_finite(): continue
			if absf(a.y - d.y) > 0.50 or absf(b.y - c.y) > 0.50: continue
			if not started:
				mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
				started = true
			mesh.surface_set_color(Color.WHITE if band.y == radius else Color("ffe1ba"))
			_quad(mesh, a, b, c, d)
	if started: mesh.surface_end()


static func _floor_point(instance: MeshInstance3D, space: PhysicsDirectSpaceState3D, query: PhysicsRayQueryParameters3D, point: Vector3) -> Vector3:
	query.from = point + Vector3.UP * (SLAM_HEIGHT + 0.04)
	query.to = point - Vector3.UP * SLAM_HEIGHT
	var hit := space.intersect_ray(query)
	if hit.is_empty() or hit.normal.y < 0.70: return Vector3.INF
	return instance.to_local(hit.position + Vector3.UP * 0.065)


static func mend() -> MeshInstance3D:
	var glyph := ImmediateMesh.new()
	glyph.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	_quad(glyph, Vector3(-0.06, -0.18, 0), Vector3(0.06, -0.18, 0), Vector3(0.06, 0.18, 0), Vector3(-0.06, 0.18, 0))
	_quad(glyph, Vector3(-0.18, -0.06, 0), Vector3(0.18, -0.06, 0), Vector3(0.18, 0.06, 0), Vector3(-0.18, 0.06, 0))
	glyph.surface_end()
	var effect := MeshInstance3D.new()
	for offset: Vector3 in [Vector3(-0.62, 0.55, 0.25), Vector3(0.1, 0.95, -0.37), Vector3(0.64, 0.36, 0.20)]:
		var spark := _shape(glyph, Color("e4ffcd"))
		var glow := spark.material_override as StandardMaterial3D
		glow.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		glow.cull_mode = BaseMaterial3D.CULL_DISABLED
		effect.add_child(spark)
		spark.position = offset
	return effect


static func _quad(mesh: ImmediateMesh, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for point: Vector3 in [a, b, c, a, c, d]:
		mesh.surface_add_vertex(point)


static func lane(colour: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.15, 0.04, 1.0)
	var guide := _shape(mesh, Color(colour, 0.78))
	var tip_mesh := PrismMesh.new()
	tip_mesh.size = Vector3(0.52, 0.05, 0.52)
	var tip := _shape(tip_mesh, colour)
	tip.rotation.x = -PI / 2.0
	guide.add_child(tip)
	return guide


static func place_lane(guide: MeshInstance3D, from: Vector3, to: Vector3) -> void:
	var line := to - from
	var length := line.length()
	guide.position = from + line * 0.5
	var reference := Vector3.RIGHT if absf(line.normalized().y) > 0.99 else Vector3.UP
	guide.basis = Basis.looking_at(line, reference)
	(guide.mesh as BoxMesh).size.z = length
	guide.get_child(0).position.z = -length * 0.5


static func bolt(colour: Color) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = 0.19
	mesh.height = 0.38
	mesh.radial_segments = 12
	mesh.rings = 6
	var glow := _shape(mesh, Color(colour, 0.55))
	glow.scale.z = 2.4
	var core_mesh := SphereMesh.new()
	core_mesh.radius = 0.105
	core_mesh.height = 0.21
	core_mesh.radial_segments = 12
	core_mesh.rings = 6
	glow.add_child(_shape(core_mesh, Color("eefaff")))
	return glow


static func _shape(mesh: Mesh, colour: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material(colour)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance
