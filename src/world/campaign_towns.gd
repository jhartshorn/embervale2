extends RefCounted

# The 9 m building footprints stay fixed. Meshes are assembled once per
# regional roof and wall style, then shared by streamed settlements.
const TOWN_PATH = "res://assets/scenery/kenney-town/"
const PROP_PATH = "res://assets/scenery/props/"
const NATURE_PATH = "res://assets/scenery/nature/"
const TOWN_ATLAS = preload(TOWN_PATH + "Textures/colormap.png")
const NATURE_ATLAS = preload(NATURE_PATH + "forest_texture.png")
const CampaignInn = preload("res://src/world/campaign_inn.gd")
const SurfacePalette = preload("res://src/world/surface_palette.gd")
const PavingShader = preload("res://src/world/town_cobblestone.gdshader")

const PLASTER_COLOURS = [Color("dbc4a5"), Color("95afac"), Color("ceb28b"), Color("c6c3cc")]
const BOARD_COLOURS = [Color("aa7e5d"), Color("7d9189"), Color("ad8257"), Color("9d99a7")]
const FRAME_COLOURS = [Color("825b43"), Color("63564a"), Color("966938"), Color("656473")]
const ROOF_COLOURS = [Color("975743"), Color("4b7975"), Color("616044"), Color("72758f")]
const PAVING_TINTS = [Color("bcb290"), Color("a0aaa1"), Color("b2a382"), Color("a4a7b6")]
const FOLIAGE_TINTS = [Color("b5ad69"), Color("91a47e"), Color("a9a571"), Color("a1a9ad")]
const TREES = ["Tree_1_C_Color1.gltf", "Tree_4_A_Color1.gltf", "Tree_4_A_Color1.gltf", "Tree_Bare_1_C_Color1.gltf"]
const WALL_BATCHES = ["StreetFacade", "BackFacade", "EastWall", "WestWall"]
const ROOF_RISE = [0.92, 0.81, 1.04, 1.14]

static var scenes: Dictionary = {}
static var model_meshes: Dictionary = {}
static var building_batches: Dictionary = {}
static var yard_batches: Dictionary = {}
static var lane_batches: Dictionary = {}
static var building_materials: Dictionary = {}
static var materials: Dictionary = {}
static var tintable_atlas: Image
static var paving_material: ShaderMaterial
static var paving_warmup: WeakRef
static var paving_warmed := false
static var floor_mesh: PlaneMesh


static func _scene(path: String) -> PackedScene:
	if not scenes.has(path):
		scenes[path] = load(path)
	return scenes[path]


static func _source_mesh(path: String) -> Mesh:
	if not model_meshes.has(path):
		var scene := _scene(path).instantiate()
		var visual := scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		model_meshes[path] = visual.mesh
		scene.free()
	return model_meshes[path]


static func _tiled_material(tint: Color, texture: Texture2D) -> StandardMaterial3D:
	var key := [tint, texture]
	if not materials.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_texture = texture
		material.albedo_color = tint
		material.roughness = 0.95
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		materials[key] = material
	return materials[key]


static func _building_material(region: int, roof: bool) -> Material:
	var key := Vector2i(region, int(roof))
	if not building_materials.has(key):
		if tintable_atlas == null:
			# A texture readback can wait on the renderer. Decode the neutral
			# palette once and give each regional tint its own image copy.
			tintable_atlas = TOWN_ATLAS.get_image().duplicate() as Image
			if tintable_atlas.is_compressed(): tintable_atlas.decompress()
			tintable_atlas.resize(128, 128, Image.INTERPOLATE_BILINEAR)
		var image := tintable_atlas.duplicate() as Image
		# The Kenney atlas stores paint and shadow as vertical gradients. Keep
		# those ranges and replace only the swatches used by this assembly.
		if roof:
			for column in [12, 28]:
				_tint_strip(image, column, 70, 128, ROOF_COLOURS[region])
		else:
			_tint_strip(image, 28, 66, 94, PLASTER_COLOURS[region])
			_tint_strip(image, 92, 104, 122, BOARD_COLOURS[region])
			_tint_strip(image, 76, 98, 127, FRAME_COLOURS[region])
		building_materials[key] = _tiled_material(Color.WHITE, ImageTexture.create_from_image(image))
	return building_materials[key]


static func _tint_strip(image: Image, column: int, top: int, bottom: int, tint: Color) -> void:
	for y in range(top, bottom):
		var shade := lerpf(1.16, 0.80, float(y - top) / float(bottom - top - 1))
		for x in range(column - 2, column + 3):
			image.set_pixel(x, y, tint * shade)


static func _kit_piece(tool: SurfaceTool, part: String, position: Vector3, angle: float, rise: float = 1.0) -> void:
	var mesh := _source_mesh(TOWN_PATH + part + ".glb")
	var shape := Basis(Vector3.UP, angle) * Basis.from_scale(Vector3(1.0, rise, 1.0))
	tool.append_from(mesh, 0, Transform3D(shape, position))


static func _building_meshes(variant: int, is_inn: bool, region: int) -> Array:
	var key := Vector3i(region, variant, int(is_inn))
	if building_batches.has(key): return building_batches[key]
	var wall := "wall-wood" if variant == 0 or (region == 1 and variant == 1) else "wall"
	var window := wall + "-window-shutters"
	var doorway := wall + ("-doorway-square" if is_inn else "-door")
	var steep := region == 3 or (region == 2 and variant != 0) or (region == 0 and variant == 2)
	var roof_part := "roof-high-gable" if steep else "roof-gable"
	var front := SurfaceTool.new()
	var back := SurfaceTool.new()
	var east := SurfaceTool.new()
	var west := SurfaceTool.new()
	var roofs := SurfaceTool.new()
	var chimney := SurfaceTool.new()
	# Every wall mesh extends half a tile from its anchor. Keep the front
	# and back batches separate for the 9 m façade and door clearance.
	for index in 3:
		var coord := float(index) - 1.0
		_kit_piece(front, doorway if index == 1 else window, Vector3(coord, 0, 1), -PI / 2.0)
		_kit_piece(back, wall, Vector3(coord, 0, -1), PI / 2.0)
		_kit_piece(east, window if index == 1 else wall, Vector3(1, 0, coord), 0.0)
		_kit_piece(west, wall, Vector3(-1, 0, coord), PI)
		for row in 3:
			var rise: float = ROOF_RISE[region]
			if region == 2 and index == 1: rise *= 1.18
			_kit_piece(roofs, roof_part, Vector3(coord, 1, float(row) - 1.0), -PI / 2.0, rise)
	_kit_piece(chimney, "chimney", Vector3(1.1, 1.25, -0.9), 0.0)
	if region == 3 and is_inn:
		_kit_piece(chimney, "chimney", Vector3(-1.1, 1.35, -0.9), 0.0)
	var batches := [front.commit(), back.commit(), east.commit(), west.commit(), roofs.commit(), chimney.commit()]
	building_batches[key] = batches
	return batches


static func _add_mesh(parent: Node3D, mesh: Mesh, material: Material, title: String, shadows: bool = true) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	visual.name = title
	visual.mesh = mesh
	visual.material_override = material
	if not shadows: visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(visual)
	return visual


static func _prop(parent: Node3D, file: String, at: Vector3, angle: float, scale_factor: float) -> void:
	var prop := _scene(PROP_PATH + file).instantiate() as Node3D
	prop.position = at
	prop.rotation.y = angle
	prop.scale = Vector3.ONE * scale_factor
	for mesh: MeshInstance3D in prop.find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(prop)


static func _inn_floor(parent: Node3D) -> void:
	var material := _tiled_material(Color("e6e8eb"), preload(SurfacePalette.INN_PLANKS))
	if floor_mesh == null:
		floor_mesh = PlaneMesh.new()
		floor_mesh.size = Vector2(8.98, 8.98)
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		material.uv1_scale = Vector3(1.8, 2.5, 1.0)
	_add_mesh(parent, floor_mesh, material, "TimberFloor", false).position.y = 0.083


static func _approach_mesh(region: int, is_inn: bool) -> ArrayMesh:
	var key := Vector2i(region, int(is_inn))
	if yard_batches.has(key): return yard_batches[key]
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tint: Color = PAVING_TINTS[region]
	# An irregular frontage whose edge thins into the grass. The two-metre
	# stone repeat follows the mesh UVs, including after a floating-origin shift.
	var width := 5.2 if is_inn else 3.7
	var depth := 3.1 if is_inn else 2.55
	for edge in 14:
		var angle := TAU * float(edge) / 14.0
		var next := TAU * float(edge + 1) / 14.0
		var outer := Vector3(width * cos(angle), 0.0, depth * sin(angle)) * (1.0 + 0.07 * sin(angle * 5.0 + region))
		var outer_next := Vector3(width * cos(next), 0.0, depth * sin(next)) * (1.0 + 0.07 * sin(next * 5.0 + region))
		var inside := outer * 0.74
		var inside_next := outer_next * 0.74
		for point in [Vector3.ZERO, inside, inside_next, inside, outer, inside_next, inside_next, outer, outer_next]:
			tint.a = 0.0 if point == outer or point == outer_next else 1.0
			mesh.set_color(tint)
			mesh.set_normal(Vector3.UP)
			mesh.set_uv(Vector2(point.x, point.z) * 0.4)
			mesh.add_vertex(point)
	var result := mesh.commit()
	yard_batches[key] = result
	return result


static func _foliage_mesh(region: int, variant: int) -> ArrayMesh:
	var key := Vector3i(region, variant, 1)
	if yard_batches.has(key): return yard_batches[key]
	var tool := SurfaceTool.new()
	var tree := _source_mesh(NATURE_PATH + TREES[region])
	var height := 3.9 - 0.25 * float(region) + 0.16 * variant
	var tree_size := height / tree.get_aabb().size.y
	var turn := Basis(Vector3.UP, 0.7 * float(variant) + 0.6 * region)
	tool.append_from(tree, 0, Transform3D(turn * Basis.from_scale(Vector3.ONE * tree_size), Vector3(-7.55, 0, -1.5)))
	var verge := _source_mesh(NATURE_PATH + ("Bush_1_A_Color1.gltf" if region in [0, 2] else "Grass_2_A_Color1.gltf"))
	var tuft_scale := Vector3.ONE * (0.78 if region in [0, 2] else 1.10)
	for point in [Vector3(-6.3, 0, 1.1), Vector3(-8.6, 0, -3.5), Vector3(5.7, 0, -2.9)]:
		tool.append_from(verge, 0, Transform3D(turn * Basis.from_scale(tuft_scale), point))
	var result := tool.commit()
	yard_batches[key] = result
	return result


static func _cobbles() -> ShaderMaterial:
	if paving_material == null:
		paving_material = ShaderMaterial.new()
		paving_material.shader = PavingShader
		paving_material.set_shader_parameter("cobblestone", preload(SurfacePalette.COBBLESTONE))
	return paving_material


static func warm_paving(parent: Node, environment: Environment, sunlight: DirectionalLight3D) -> void:
	if paving_warmed or (paving_warmup != null and paving_warmup.get_ref() != null): return
	if not OS.has_feature("macos") or DisplayServer.get_name() == "headless": return
	if RenderingServer.get_current_rendering_method() != "gl_compatibility": return

	# Compatibility links the transparent paving shader on its first draw.
	# Use the actual feathered mesh, material and lighting during world load.
	var viewport := SubViewport.new()
	viewport.name = "TownPavingWarmup"
	viewport.own_world_3d = true
	viewport.size = Vector2i(16, 16)
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	var camera := Camera3D.new()
	camera.environment = environment
	camera.position.y = 2.0
	camera.rotation.x = -PI / 2.0
	viewport.add_child(camera)
	viewport.add_child(sunlight.duplicate())
	var geometry := Node3D.new()
	viewport.add_child(geometry)
	_add_mesh(geometry, _approach_mesh(0, false), _cobbles(), "Paving", false)
	paving_warmup = weakref(viewport)
	parent.add_child(viewport)
	RenderingServer.frame_post_draw.connect(_finish_paving_warmup.bind(paving_warmup), CONNECT_ONE_SHOT)


static func _finish_paving_warmup(preview: WeakRef) -> void:
	var viewport := preview.get_ref() as SubViewport
	if viewport == null: return
	paving_warmed = viewport.is_inside_tree() and viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,
		Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME) > 0
	paving_warmup = null
	viewport.queue_free()


static func add_lanes(parent: Node3D, highway: Vector3, side: float, region: int) -> void:
	# The shared town plateau covers this footprint. Carry a single low mesh
	# from the highway to the door-side approaches, with no new colliders.
	if not lane_batches.has(region):
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var tint: Color = PAVING_TINTS[region].darkened(0.08)
		_lane_strip(surface, Rect2(-25.5, 17.5, 51.0, 3.7), tint)
		_lane_strip(surface, Rect2(-1.8, 4.5, 3.6, 13.6), tint)
		for x in [-24.0, 0.0, 24.0]:
			var half_width := 1.60 if x == 0.0 else 1.22
			_lane_strip(surface, Rect2(x - half_width, 20.4, half_width * 2.0, 6.0), tint)
		lane_batches[region] = surface.commit()
	var lanes := _add_mesh(parent, lane_batches[region], _cobbles(), "SettlementLanes", false)
	lanes.position = highway + Vector3.UP * 0.019
	lanes.rotation.y = PI if side < 0.0 else 0.0


static func _lane_strip(surface: SurfaceTool, bounds: Rect2, tint: Color) -> void:
	var feather := Vector2(0.36, 0.46)
	var inner := bounds.grow_individual(-feather.x, -feather.y, -feather.x, -feather.y)
	var edge := [bounds.position, Vector2(bounds.end.x, bounds.position.y), bounds.end,
		Vector2(bounds.position.x, bounds.end.y)]
	var core := [inner.position, Vector2(inner.end.x, inner.position.y), inner.end,
		Vector2(inner.position.x, inner.end.y)]
	for point in [core[0], core[1], core[3], core[1], core[2], core[3]]:
		_lane_vertex(surface, point, tint)
	var fade := Color(tint, 0.0)
	for i in 4:
		var next := (i + 1) % 4
		_lane_vertex(surface, core[i], tint)
		_lane_vertex(surface, edge[i], fade)
		_lane_vertex(surface, edge[next], fade)
		_lane_vertex(surface, core[i], tint)
		_lane_vertex(surface, edge[next], fade)
		_lane_vertex(surface, core[next], tint)


static func _lane_vertex(surface: SurfaceTool, point: Vector2, tint: Color) -> void:
	surface.set_color(tint)
	surface.set_normal(Vector3.UP)
	surface.set_uv(point * 0.4)
	surface.add_vertex(Vector3(point.x, 0.0, point.y))


static func _dress_yard(house: Node3D, faces_north: bool, variant: int, is_inn: bool, region: int) -> void:
	var yard := Node3D.new()
	yard.name = "TownYardProps"
	yard.rotation.y = PI if faces_north else 0.0
	house.add_child(yard)
	var paving := _add_mesh(yard, _approach_mesh(region, is_inn), _cobbles(), "CobbledApproach", false)
	paving.position = Vector3(0, 0.027, 5.85 if is_inn else 5.33)
	var foliage := _tiled_material(FOLIAGE_TINTS[region], NATURE_ATLAS)
	_add_mesh(yard, _foliage_mesh(region, variant), foliage, "YardFoliage", false)
	_prop(yard, "Barrel.gltf", Vector3(6.3, 0, 1.3), 0.25 + variant * 0.22, 0.80)
	_prop(yard, "Crate_Wooden.gltf", Vector3(7.3, 0, 2.5), -0.1 - region * 0.24, 0.8)
	if variant == 0:
		_prop(yard, "Prop_Wagon.gltf", Vector3(8.8, 0, -1.6), PI / 2.0, 1.0)


# faces_north places the front towards negative Z. Props are visual-only and
# outside the building and highway footprint, matching the demo yard treatment.
static func add_house(parent: Node3D, position: Vector3, variant: int, faces_north: bool, is_inn: bool = false,
		region: int = 0, record_stage: Callable = Callable()) -> Node3D:
	var started := Time.get_ticks_usec() if record_stage.is_valid() else 0
	var house: StaticBody3D = CampaignInn.new() if is_inn else StaticBody3D.new()
	house.name = "CampaignInn" if is_inn else "CampaignTownBuilding"
	if is_inn:
		house.terrain = parent.get_parent()
		house.add_to_group("campaign_inn")
	house.add_to_group("town_buildings")
	house.position = position
	house.collision_layer = 1
	house.collision_mask = 0
	parent.add_child(house)
	if is_inn:
		# The unobstructed 1.2 m entrance is wider than the player capsule.
		for side in [-1, 1]:
			_inn_wall(house, Vector3(side * 4.35, 1.5, 0), Vector3(0.3, 3, 9))
		var front = -1.0 if faces_north else 1.0
		_inn_wall(house, Vector3(0, 1.5, -front * 4.35), Vector3(9, 3, 0.3))
		for side in [-1, 1]:
			_inn_wall(house, Vector3(side * 2.55, 1.5, front * 4.35), Vector3(3.9, 3, 0.3))
	else:
		var collider = CollisionShape3D.new()
		collider.name = "HouseCollision"
		var box = BoxShape3D.new()
		box.size = Vector3(9, 5 + variant, 9)
		collider.position.y = box.size.y / 2.0
		collider.shape = box
		house.add_child(collider)
	if started != 0: started = record_stage.call(&"town_collision", started)

	var kit := Node3D.new()
	kit.name = "KenneyTownKit"
	kit.scale = Vector3.ONE * 3.0
	kit.rotation.y = PI if faces_north else 0.0
	house.add_child(kit)
	var batches := _building_meshes(variant, is_inn, region)
	if started != 0: started = record_stage.call(&"town_meshes", started)
	var wall_material := _building_material(region, false)
	if started != 0: started = record_stage.call(&"town_materials", started)
	for index in WALL_BATCHES.size():
		_add_mesh(kit, batches[index], wall_material, WALL_BATCHES[index])
	if started != 0: started = record_stage.call(&"town_shell", started)
	var roof_material := _building_material(region, true)
	if started != 0: started = record_stage.call(&"town_materials", started)
	var roof := _add_mesh(kit, batches[4], roof_material, "TownRoof")
	var chimney := _add_mesh(kit, batches[5], _tiled_material(Color("bda98f"), TOWN_ATLAS), "TownChimneys")
	if is_inn:
		house.roof_meshes.append(roof)
		house.roof_meshes.append(chimney)
		var floor_group := Node3D.new()
		floor_group.rotation.y = kit.rotation.y
		house.add_child(floor_group)
		_inn_floor(floor_group)
		# Leave the centre of the room and the doorway clear.
		for z in [-2.5, 0.0, 2.5]:
			_inn_furniture(house, Vector3(-2.5, 0.8, z), Vector3(2.0, 0.3, 1.3))
			for side in [-1, 1]:
				_inn_furniture(house, Vector3(-2.5, 0.25, z + side * 0.9), Vector3(2.0, 0.5, 0.4))
	if started != 0: started = record_stage.call(&"town_shell", started)
	_dress_yard(house, faces_north, variant, is_inn, region)
	if started != 0: record_stage.call(&"town_yard", started)
	return house


static func _inn_wall(parent: Node3D, position: Vector3, size: Vector3) -> void:
	var body = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	parent.add_child(body)
	var collider = CollisionShape3D.new()
	var box = BoxShape3D.new()
	box.size = size
	collider.position = position
	collider.shape = box
	body.add_child(collider)

static func _inn_furniture(parent: Node3D, position: Vector3, size: Vector3) -> void:
	var visual = MeshInstance3D.new()
	var mesh = BoxMesh.new()
	mesh.size = size
	visual.mesh = mesh
	visual.position = position
	var material = StandardMaterial3D.new()
	material.albedo_color = Color("634b37")
	material.roughness = 1.0
	visual.material_override = material
	parent.add_child(visual)
	var body = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	visual.add_child(body)
	var shape = CollisionShape3D.new()
	var box = BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
