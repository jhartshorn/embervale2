extends RefCounted
## Visual dressing follows the authored room bounds. The host owns all collision.

const ASSETS = "res://assets/scenery/fane/"
const WALL = preload(ASSETS + "wall.gltf")
const DOORWAY = preload(ASSETS + "wall_doorway.gltf")
const FLOOR = preload(ASSETS + "floor_tile_large.gltf")
const COLUMN = preload(ASSETS + "column.gltf")
const BARREL = preload(ASSETS + "barrel_large.gltf")
const CHEST = preload(ASSETS + "chest.gltf")
const ROUND_TILES = preload(ASSETS + "round_tiles.png")
const SLUICE_STONE = preload(ASSETS + "stone_wall.png")
const ATLAS = preload(ASSETS + "dungeon_texture.png")

static var wall_meshes: Dictionary = {}
static var archive_floor_mesh: ArrayMesh
static var column_mesh: Mesh
static var arch_mesh: Mesh
static var materials: Dictionary = {}


static func _mesh(scene: PackedScene, mesh_name: String) -> Mesh:
	var source := scene.instantiate()
	var piece := source.find_child(mesh_name, true, false) as MeshInstance3D
	var mesh := piece.mesh
	source.free()
	return mesh


static func _material(tint: Color, texture: Texture2D = ATLAS) -> StandardMaterial3D:
	var key := [tint, texture]
	if not materials.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = tint
		material.albedo_texture = texture
		material.roughness = 0.9
		materials[key] = material
	return materials[key]


# Floor batches supply XZ in metres across rooms and ramps. A single UV
# projection keeps the pattern continuous without sampling the two side planes.
static func floor_material(tint: Color, texture: Texture2D, repeats_per_metre: float,
		roughness := 0.85) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.albedo_texture = texture
	material.roughness = roughness
	material.uv1_scale = Vector3.ONE * repeats_per_metre
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return material


static func dress_wall(wall: MeshInstance3D, size: Vector3, tint: Color) -> void:
	var along_x := size.x > size.z
	var length := size.x if along_x else size.z
	var width := size.z if along_x else size.x
	var height := minf(size.y, 3.35)
	var key := Vector4(length, width, size.y, float(along_x))
	if not wall_meshes.has(key):
		var source := _mesh(WALL, "wall")
		var count := maxi(1, roundi(length / 2.8))
		var stride := length / count
		var turn := Basis.IDENTITY if along_x else Basis(Vector3.UP, PI / 2.0)
		var shape := turn * Basis.from_scale(Vector3(stride / 4.0, height / 4.0, width))
		var tool := SurfaceTool.new()
		for index in range(count):
			var shift := (index + 0.5) * stride - length / 2.0
			tool.append_from(source, 0, Transform3D(shape, turn * Vector3(shift, -size.y / 2.0, 0)))
		wall_meshes[key] = tool.commit()
	wall.mesh = wall_meshes[key]
	wall.material_override = _material(tint)


static func dress_room(floor: MeshInstance3D, tint: Color) -> void:
	if archive_floor_mesh == null:
		var tile := _mesh(FLOOR, "floor_tile_large")
		var tool := SurfaceTool.new()
		var shape := Basis.from_scale(Vector3(0.70, 0.70, 0.70))
		for x in range(-2, 3):
			for z in range(-2, 3):
				var turn := Basis(Vector3.UP, posmod(7 * x + 11 * z, 4) * PI / 2.0)
				tool.append_from(tile, 0, Transform3D(turn * shape, Vector3(x * 2.8, 0.277, z * 2.8)))
		archive_floor_mesh = tool.commit()
	floor.mesh = archive_floor_mesh
	floor.material_override = _material(tint)
	floor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func dress_column(column: MeshInstance3D, tint: Color) -> void:
	if column_mesh == null:
		var source := _mesh(COLUMN, "column")
		var tool := SurfaceTool.new()
		tool.append_from(source, 0, Transform3D(Basis.from_scale(Vector3(1.38, 2.1, 1.38)),
			Vector3.DOWN * 1.8))
		column_mesh = tool.commit()
	column.mesh = column_mesh
	column.material_override = _material(tint)


static func threshold(parent: Node3D, position: Vector3) -> MeshInstance3D:
	if arch_mesh == null:
		arch_mesh = _mesh(DOORWAY, "wall_doorway")
	var arch := MeshInstance3D.new()
	arch.name = "OpenMasonryArch"
	arch.mesh = arch_mesh
	arch.material_override = _material(Color("a6b7ae"))
	# Match the existing corridor's 4.1 m clear lane. The leaf is a separate
	# authored mesh and this opening has no door state.
	arch.scale = Vector3(2.07, 0.82, 0.64)
	arch.position = position
	parent.add_child(arch)
	return arch


static func threshold_light(parent: Node3D, position: Vector3) -> void:
	var lantern_fill := OmniLight3D.new()
	lantern_fill.name = "ThresholdWarmth"
	lantern_fill.position = position
	lantern_fill.light_color = Color("ffcd8c")
	lantern_fill.light_energy = 0.53
	lantern_fill.omni_range = 6.2
	parent.add_child(lantern_fill)


static func inlay(parent: Node3D, position: Vector3, size: Vector2) -> void:
	var plane := PlaneMesh.new()
	plane.size = size
	var material := _material(Color("809c8d"), ROUND_TILES)
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3.ONE * 0.50
	_add_panel(parent, plane, material, position)


static func sluice_trim(panel: MeshInstance3D) -> void:
	var material := _material(Color("a3ab92"), SLUICE_STONE)
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3.ONE * 0.50
	panel.material_override = material


static func props(parent: Node3D) -> void:
	var placements := [
		[BARREL, Vector3(5.65, 0.014, -3.9), 0.45, 0.11],
		[CHEST, Vector3(5.7, 0.014, 2.75), 0.55, -0.24],
		[BARREL, Vector3(5.75, 0.014, -22.8), 0.38, -0.2],
	]
	for entry in placements:
		var prop: Node3D = entry[0].instantiate()
		prop.scale = Vector3.ONE * entry[2]
		prop.rotation.y = entry[3]
		prop.position = entry[1]
		for part: MeshInstance3D in prop.find_children("*", "MeshInstance3D", true, false):
			part.material_override = _material(Color("c4ad95"))
		parent.add_child(prop)


static func _add_panel(parent: Node3D, mesh: Mesh, material: Material, position: Vector3) -> void:
	var panel := MeshInstance3D.new()
	panel.mesh = mesh
	panel.material_override = material
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	panel.position = position
	parent.add_child(panel)
