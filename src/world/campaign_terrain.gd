extends Node3D

# The four regions share one world-space height function, so generation order
# and chunk boundaries cannot change their shape. Roads and settlement centres
# are protected from hills and scenery.
const Generator = preload("res://src/world/generator.gd")
const CHUNK_SIZE = 128.0
const CELLS = 16
const WORLD_MIN_X = -512.0
const WORLD_MAX_X = 1536.0
const WORLD_MIN_Z = -512.0
const WORLD_MAX_Z = 512.0
const REGIONS = ["Western Hearths", "River March", "Eastern Holds", "Pale Reach"]
const TOWN_X = [0.0, 512.0, 1024.0, 1408.0]

var seed = "00000000"
var focus: Node3D
var chunks: Dictionary = {}
var noise: FastNoiseLite
var ground_material: StandardMaterial3D
var tree_materials: Array[StandardMaterial3D] = []
var rock_material: StandardMaterial3D
var building_material: StandardMaterial3D
var roof_material: StandardMaterial3D
var door_material: StandardMaterial3D
var window_material: StandardMaterial3D
var tree_mesh: ArrayMesh
var rock_mesh: SphereMesh
var previous_chunk = Vector2i(2147483647, 2147483647)

func _ready() -> void:
	noise = FastNoiseLite.new()
	noise.seed = Generator.fnv("campaign-height|" + seed)
	noise.frequency = 0.007
	noise.fractal_octaves = 3
	ground_material = StandardMaterial3D.new()
	ground_material.vertex_color_use_as_albedo = true
	ground_material.roughness = 1.0
	for colour in [Color("365e3d"), Color("486348"), Color("607355"), Color("62716a")]:
		var material = StandardMaterial3D.new()
		material.albedo_color = colour
		material.roughness = 1.0
		tree_materials.append(material)
	rock_material = StandardMaterial3D.new()
	rock_material.albedo_color = Color("777f70")
	building_material = StandardMaterial3D.new()
	building_material.albedo_color = Color("a3997c")
	roof_material = StandardMaterial3D.new()
	roof_material.albedo_color = Color("554e41")
	door_material = StandardMaterial3D.new()
	door_material.albedo_color = Color("594734")
	window_material = StandardMaterial3D.new()
	window_material.albedo_color = Color("c8c291")
	# A single reusable low-poly tree with a trunk and crown is batched per chunk.
	var trunk = CylinderMesh.new()
	trunk.top_radius = 0.18
	trunk.bottom_radius = 0.28
	trunk.height = 2.0
	trunk.radial_segments = 5
	var crown = CylinderMesh.new()
	crown.top_radius = 0.0
	crown.bottom_radius = 1.9
	crown.height = 4.8
	crown.radial_segments = 6
	var tool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.append_from(trunk, 0, Transform3D(Basis.IDENTITY, Vector3(0, 1.0, 0)))
	tool.append_from(crown, 0, Transform3D(Basis.IDENTITY, Vector3(0, 4.2, 0)))
	tree_mesh = tool.commit()
	rock_mesh = SphereMesh.new()
	rock_mesh.radius = 1.0
	rock_mesh.height = 1.2
	rock_mesh.radial_segments = 8
	rock_mesh.rings = 4
	_add_boundaries()
	update_chunks(focus.global_position if is_instance_valid(focus) else Vector3.ZERO)

func _add_boundaries() -> void:
	var body = StaticBody3D.new()
	body.name = "WorldBoundaries"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	for boundary in [
		[Vector3(WORLD_MIN_X - 0.5, 10, 0), Vector3(1, 40, 1026)],
		[Vector3(WORLD_MAX_X + 0.5, 10, 0), Vector3(1, 40, 1026)],
		[Vector3(512, 10, WORLD_MIN_Z - 0.5), Vector3(2050, 40, 1)],
		[Vector3(512, 10, WORLD_MAX_Z + 0.5), Vector3(2050, 40, 1)],
	]:
		var collision = CollisionShape3D.new()
		var box = BoxShape3D.new()
		box.size = boundary[1]
		collision.shape = box
		collision.position = boundary[0]
		body.add_child(collision)

func _process(_delta: float) -> void:
	if is_instance_valid(focus): update_chunks(focus.global_position)

func is_playable(position: Vector3) -> bool:
	return position.x >= WORLD_MIN_X and position.x <= WORLD_MAX_X and position.z >= WORLD_MIN_Z and position.z <= WORLD_MAX_Z

func region_index(x: float) -> int:
	return clampi(floori((x + 256.0) / 512.0), 0, REGIONS.size() - 1)

func region_at(x: float, _z: float) -> String:
	return REGIONS[region_index(x)]

func height_at(x: float, z: float) -> float:
	# The highway and each open square remain flat, with generous smooth
	# transitions so the same height function also drives walking collision.
	var h = maxf(0.0, (noise.get_noise_2d(x, z) + 1.0) * 6.0 + 2.0 * sin(x / 105.0) * cos(z / 95.0))
	var mask = smoothstep(12.0, 55.0, absf(z))
	for center in TOWN_X:
		mask = minf(mask, smoothstep(55.0, 90.0, Vector2(x - center, z).length()))
	return h * mask

func _chunk_key(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / CHUNK_SIZE), floori(point.z / CHUNK_SIZE))

func update_chunks(position: Vector3) -> void:
	if noise == null: return
	var center = _chunk_key(position)
	if center == previous_chunk: return
	previous_chunk = center
	var wanted: Dictionary = {}
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var key = center + Vector2i(dx, dz)
			var x = key.x * CHUNK_SIZE
			var z = key.y * CHUNK_SIZE
			if x >= WORLD_MAX_X or x + CHUNK_SIZE <= WORLD_MIN_X or z >= WORLD_MAX_Z or z + CHUNK_SIZE <= WORLD_MIN_Z: continue
			wanted[key] = true
			if not chunks.has(key): chunks[key] = _build_chunk(key)
	for key in chunks.keys():
		if wanted.has(key): continue
		chunks[key].queue_free()
		chunks.erase(key)

func _build_chunk(key: Vector2i) -> Node3D:
	var chunk = Node3D.new()
	chunk.name = "Chunk_%d_%d" % [key.x, key.y]
	add_child(chunk)
	var origin = Vector2(key.x * CHUNK_SIZE, key.y * CHUNK_SIZE)
	var vertices = PackedVector3Array()
	var normals = PackedVector3Array()
	var colours = PackedColorArray()
	var indices = PackedInt32Array()
	for iz in CELLS + 1:
		for ix in CELLS + 1:
			var x = origin.x + ix * CHUNK_SIZE / CELLS
			var z = origin.y + iz * CHUNK_SIZE / CELLS
			var y = height_at(x, z)
			vertices.append(Vector3(x, y, z))
			var slope_x = height_at(x + 0.5, z) - height_at(x - 0.5, z)
			var slope_z = height_at(x, z + 0.5) - height_at(x, z - 0.5)
			normals.append(Vector3(-slope_x, 1.0, -slope_z).normalized())
			var region = region_index(x)
			var base: Color = [Color("718e5d"), Color("7a8e66"), Color("8a8f70"), Color("79857b")][region]
			var variation = 1.0 + noise.get_noise_2d(x * 2.1 + 300.0, z * 2.1) * 0.10
			var road = 1.0 - smoothstep(5.0, 10.0, absf(z))
			colours.append((base * variation).lerp(Color("aa9b7c"), road))
	for iz in CELLS:
		for ix in CELLS:
			var a = iz * (CELLS + 1) + ix
			var b = a + 1
			var c = a + CELLS + 1
			var d = c + 1
			indices.append_array(PackedInt32Array([a, b, c, b, d, c]))
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var visual = MeshInstance3D.new()
	visual.name = "Terrain"
	visual.mesh = mesh
	visual.material_override = ground_material
	chunk.add_child(visual)
	var body = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape = CollisionShape3D.new()
	shape.shape = mesh.create_trimesh_shape()
	body.add_child(shape)
	chunk.add_child(body)
	_add_scenery(chunk, key, origin)
	return chunk

func _add_scenery(chunk: Node3D, key: Vector2i, origin: Vector2) -> void:
	var random = RandomNumberGenerator.new()
	random.seed = Generator.fnv("campaign-scenery|" + seed + "|%d|%d" % [key.x, key.y])
	var batches: Array[Array] = [[], []]
	for index in 65:
		var x = origin.x + random.randf_range(2.0, CHUNK_SIZE - 2.0)
		var z = origin.y + random.randf_range(2.0, CHUNK_SIZE - 2.0)
		if absf(z) < 16.0: continue
		var near_town = false
		for center in TOWN_X:
			if Vector2(x - center, z).length() < 48.0: near_town = true; break
		if near_town: continue
		var scale_factor = random.randf_range(0.65, 1.3)
		var basis = Basis(Vector3.UP, random.randf_range(0.0, TAU)).scaled(Vector3.ONE * scale_factor)
		var kind = 0 if random.randf() < 0.78 else 1
		batches[kind].append(Transform3D(basis, Vector3(x, height_at(x, z), z)))
	for kind in 2:
		var batch = MultiMeshInstance3D.new()
		var multimesh = MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = tree_mesh if kind == 0 else rock_mesh
		multimesh.instance_count = batches[kind].size()
		for i in batches[kind].size(): multimesh.set_instance_transform(i, batches[kind][i])
		batch.multimesh = multimesh
		batch.material_override = tree_materials[region_index(origin.x + CHUNK_SIZE / 2)] if kind == 0 else rock_material
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		chunk.add_child(batch)
	for center in TOWN_X:
		if center < origin.x or center >= origin.x + CHUNK_SIZE: continue
		if origin.y <= -8.0 and origin.y + CHUNK_SIZE > -8.0:
			_add_waypost(chunk, Vector3(center + 4, 0, -8), region_index(center))
		for side in [-1, 1]:
			var z = side * 32.0
			if z < origin.y or z >= origin.y + CHUNK_SIZE: continue
			for offset in [-24.0, 0.0, 24.0]:
				_add_house(chunk, Vector3(center + offset, 0, z), random.randi_range(0, 2))

func _add_waypost(parent: Node3D, position: Vector3, region: int) -> void:
	var post = MeshInstance3D.new()
	var mesh = BoxMesh.new()
	mesh.size = Vector3(0.3, 2.4, 0.3)
	post.mesh = mesh
	post.position = position + Vector3.UP * 1.2
	post.material_override = door_material
	post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(post)
	var label = Label3D.new()
	label.name = "RegionWaypost"
	label.text = REGIONS[region].to_upper()
	if region < REGIONS.size() - 1: label.text += "\nEAST → " + REGIONS[region + 1].to_upper()
	else: label.text += "\n← WEST"
	label.position = position + Vector3.UP * 2.65
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 26
	label.pixel_size = 0.012
	label.outline_size = 9
	label.modulate = Color("fff2cf")
	label.outline_modulate = Color("253a2f")
	label.no_depth_test = true
	parent.add_child(label)

func _add_house(parent: Node3D, position: Vector3, variant: int) -> void:
	# Landmark buildings are scenery at this stage, with collision matching
	# their closed façades and a clear road and central square around them.
	var house = StaticBody3D.new()
	house.position = position
	house.collision_layer = 1
	house.collision_mask = 0
	var base_mesh = BoxMesh.new()
	base_mesh.size = Vector3(9, 5 + variant, 9)
	var visual = MeshInstance3D.new()
	visual.mesh = base_mesh
	visual.position.y = base_mesh.size.y / 2.0
	visual.material_override = building_material
	house.add_child(visual)
	var collider = CollisionShape3D.new()
	var box_shape = BoxShape3D.new()
	box_shape.size = base_mesh.size
	collider.position = visual.position
	collider.shape = box_shape
	house.add_child(collider)
	var front = -1.0 if position.z > 0.0 else 1.0
	for decoration in [
		[Vector3(0, 1.35, front * 4.53), Vector3(1.6, 2.7, 0.08), door_material],
		[Vector3(-2.8, 2.7, front * 4.53), Vector3(1.3, 1.25, 0.08), window_material],
		[Vector3(2.8, 2.7, front * 4.53), Vector3(1.3, 1.25, 0.08), window_material],
	]:
		var detail = MeshInstance3D.new()
		var detail_mesh = BoxMesh.new()
		detail_mesh.size = decoration[1]
		detail.mesh = detail_mesh
		detail.position = decoration[0]
		detail.material_override = decoration[2]
		house.add_child(detail)
	var roof = MeshInstance3D.new()
	var roof_mesh = PrismMesh.new()
	roof_mesh.size = Vector3(10, 3, 10)
	roof.mesh = roof_mesh
	roof.position.y = base_mesh.size.y + 1.5
	roof.material_override = roof_material
	house.add_child(roof)
	parent.add_child(house)
