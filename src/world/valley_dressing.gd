extends RefCounted
## Shared scenic accents for terrain-owned settlements, forts and story sites.

const COBBLES = preload("res://assets/scenery/ground/cozy_cobblestone.png")
const STONE = preload("res://assets/scenery/fane/stone_wall.png")
const ATLAS = preload("res://assets/scenery/fane/dungeon_texture.png")
const COLUMN = preload("res://assets/scenery/fane/column.gltf")
const COLORS = [
	[Color("dbb899"), Color("9f5544"), Color("e6b871")],
	[Color("a6c4bc"), Color("386e70"), Color("dfca87")],
	[Color("b6ba98"), Color("516243"), Color("dfa568")],
	[Color("bdb6ce"), Color("675f83"), Color("efe0ac")],
]
const NATURE = [
	[Color("f7e8ba"), Color("edc188")],
	[Color("cfede1"), Color("e3ca91")],
	[Color("e5e7c2"), Color("ebac74")],
	[Color("d8d9f1"), Color("c7a7cf")],
]

static var flat_materials: Dictionary = {}
static var tinted_materials: Dictionary = {}
static var column_mesh: Mesh
static var flowers: Mesh
static var flower_material: StandardMaterial3D


static func tint_kit(piece: Node3D, tint: Color) -> void:
	for mesh: MeshInstance3D in piece.find_children("*", "MeshInstance3D", true, false):
		for surface in range(mesh.mesh.get_surface_count()):
			var source := mesh.get_active_material(surface) as BaseMaterial3D
			if source == null: continue
			var key := [source, tint]
			if not tinted_materials.has(key):
				var material := source.duplicate() as BaseMaterial3D
				material.albedo_color *= tint
				material.roughness = 0.9
				tinted_materials[key] = material
			mesh.set_surface_override_material(surface, tinted_materials[key])


static func merge_walls(parent: Node3D, parts: Array, title: String) -> Array[MeshInstance3D]:
	var local := parent.global_transform.affine_inverse()
	var batches: Dictionary = {}
	for part: Node3D in parts:
		for mesh: MeshInstance3D in part.find_children("*", "MeshInstance3D", true, false):
			for index in mesh.mesh.get_surface_count():
				var finish := mesh.get_active_material(index)
				if not batches.has(finish):
					batches[finish] = SurfaceTool.new()
				batches[finish].append_from(mesh.mesh, index, local * mesh.global_transform)
		part.free()
	var result: Array[MeshInstance3D] = []
	for finish in batches:
		var wall := _place(parent, title, batches[finish].commit(), Vector3.ZERO, finish)
		wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		result.append(wall)
	return result


static func material(tint: Color, texture: Texture2D = null) -> StandardMaterial3D:
	var key := [tint, texture]
	if not flat_materials.has(key):
		var value := StandardMaterial3D.new()
		value.albedo_color = tint
		value.albedo_texture = texture
		value.roughness = 0.92
		if texture != null:
			value.uv1_triplanar = true
			value.uv1_world_triplanar = texture != ATLAS
			value.uv1_scale = Vector3.ONE * 0.50
			if texture == ATLAS:
				value.uv1_triplanar = false
				value.uv1_scale = Vector3.ONE
		flat_materials[key] = value
	return flat_materials[key]


static func paving(parent: Node3D, point: Vector3, size: Vector2, region: int) -> void:
	# An octagonal apron leaves the centre lane readable and avoids taking a
	# second terrain-sized surface into the streamed chunk.
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for edge in 8:
		for angle: float in [edge * TAU / 8.0, (edge + 1) * TAU / 8.0]:
			surface.set_normal(Vector3.UP)
			surface.add_vertex(Vector3(cos(angle) * size.x * 0.5, 0, sin(angle) * size.y * 0.5))
		surface.set_normal(Vector3.UP)
		surface.add_vertex(Vector3.ZERO)
	var tint: Color = COLORS[region][0]
	_place(parent, "CobbleApron", surface.commit(), point, material(tint.darkened(0.21), COBBLES))


static func waypost(parent: Node3D, position: Vector3, directions: Array = []) -> void:
	var wood := material(Color("594734"))
	var paint := material(Color("f5ce80"))
	var timber := BoxMesh.new()
	timber.size = Vector3(0.28, 2.32, 0.28)
	var post := _place(parent, "Waypost", timber, position + Vector3.UP * 1.16, wood)
	var cap := BoxMesh.new()
	cap.size = Vector3(0.36, 0.12, 0.36)
	_place(post, "Cap", cap, Vector3.UP * 1.22, paint)
	# Each painted tip points along the actual road, including after a rebase.
	for index in directions.size():
		var direction: Vector3 = directions[index]
		var plank := BoxMesh.new()
		plank.size = Vector3(0.34, 0.22, 1.02)
		var offset := Vector3.UP * (0.88 - 0.36 * index) + direction.normalized() * 0.59
		var arm := _place(post, "Fingerboard", plank, offset, wood)
		arm.rotation.y = atan2(-direction.x, -direction.z)
		var tip := PrismMesh.new()
		tip.size = Vector3(0.68, 0.48, 0.22)
		var arrow := _place(arm, "Pointer", tip, Vector3.FORWARD * 0.75, paint)
		arrow.rotation.x = -PI / 2.0


static func plinth(parent: Node3D, point: Vector3, size: Vector3, region: int) -> void:
	if column_mesh == null:
		var source := COLUMN.instantiate()
		column_mesh = (source.find_child("column", true, false) as MeshInstance3D).mesh
		source.free()
	var mesh := _place(parent, "CarvedStone", column_mesh, point, material(COLORS[region][0], ATLAS))
	mesh.scale = size


static func banners(parent: Node3D, region: int) -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.0, 1.0]:
		var x: float = side * 5.25
		var vertices := [
			Vector3(x - 0.63, 4.42, 22.97), Vector3(x - 0.56, 2.82, 23.01),
			Vector3(x + 0.54, 2.82, 23.01), Vector3(x + 0.63, 4.42, 22.97),
			Vector3(x, 2.41, 23.0),
		]
		for index in [0, 1, 2, 0, 2, 3, 1, 4, 2]:
			surface.set_normal(Vector3.BACK)
			surface.set_color(COLORS[region][1])
			surface.add_vertex(vertices[index])
		var pattern := [
			Vector3(x, 4.15, 23.025), Vector3(x - 0.30, 3.59, 23.025),
			Vector3(x, 3.12, 23.025), Vector3(x + 0.30, 3.59, 23.025),
		]
		for index in [0, 1, 2, 0, 2, 3]:
			surface.set_normal(Vector3.BACK)
			surface.set_color(COLORS[region][2])
			surface.add_vertex(pattern[index])
	return _place(parent, "GateColours", surface.commit(), Vector3.ZERO, _vertex_material())


static func wildflowers_mesh() -> Mesh:
	if flowers != null: return flowers
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 4:
		var angle := float(i) * 2.39996
		var root := Vector3(cos(angle), 0, sin(angle)) * (0.10 + 0.08 * i)
		var crown := root + Vector3.UP * (0.24 + i * 0.065)
		var stem := Color("7f9566")
		for across in [Vector3.RIGHT, Vector3.BACK]:
			var edge: Vector3 = across * 0.025
			_triangle(surface, root - edge, root + edge, crown, stem, Vector3.BACK)
		for petal in 5:
			var spoke := float(petal) * TAU / 5.0
			var spread := Vector3(cos(spoke), 0.0, sin(spoke))
			var sideways := Vector3(-spread.z, 0.0, spread.x)
			# Match Godot's front-face winding to the upward petal normal.
			_triangle(surface, crown, crown + spread * 0.095 - sideways * 0.04,
				crown + spread * 0.095 + sideways * 0.04, Color("fff4dc"), Vector3.UP)
	flowers = surface.commit()
	return flowers


static func wildflowers_material() -> StandardMaterial3D:
	return _vertex_material()


static func _triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ink: Color, normal: Vector3) -> void:
	for point in [a, b, c]:
		surface.set_normal(normal)
		surface.set_color(ink)
		surface.add_vertex(point)


static func _vertex_material() -> StandardMaterial3D:
	if flower_material == null:
		flower_material = StandardMaterial3D.new()
		flower_material.vertex_color_use_as_albedo = true
		flower_material.vertex_color_is_srgb = true
		flower_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		flower_material.roughness = 1.0
	return flower_material


static func _place(parent: Node3D, title: String, mesh: Mesh, point: Vector3, finish: Material) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	visual.name = title
	visual.mesh = mesh
	visual.material_override = finish
	visual.position = point
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(visual)
	return visual
