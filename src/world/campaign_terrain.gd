extends Node3D

# The four regions share one world-space height function, so generation order
# and chunk boundaries cannot change their shape. Roads and settlement centres
# are protected from hills and scenery.
const Generator = preload("res://src/world/generator.gd")
const CHUNK_SIZE = 128.0
const CELLS = 16
const REGIONS = ["Western Hearths", "River March", "Eastern Holds", "Pale Reach"]
const WILDERNESS = ["Woodland", "Uplands", "Meadow", "Moorland"]
const TOWN_X = [0.0, 512.0, 1024.0, 1408.0]

var seed = "00000000"
# Integer world origin keeps player and meshes close to zero.
var origin_chunk_x: int = 0
var origin_chunk_z: int = 0
var focus: Node3D
var chunks: Dictionary = {}
var noise: FastNoiseLite
var lattice_cache: Dictionary = {}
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
	update_chunks(focus.global_position if is_instance_valid(focus) else Vector3.ZERO)

func _process(_delta: float) -> void:
	if is_instance_valid(focus): update_chunks(focus.global_position)

func is_playable(position: Vector3) -> bool:
	return is_finite(position.x) and is_finite(position.y) and is_finite(position.z)

func _global_x(x: float) -> float:
	return float(origin_chunk_x) * CHUNK_SIZE + x

func _global_z(z: float) -> float:
	return float(origin_chunk_z) * CHUNK_SIZE + z

func region_index(x: float, z: float = 0.0) -> int:
	var longitude = _global_x(x)
	var region = floori((longitude + 256.0) / 512.0)
	var latitude = _global_z(z)
	if longitude >= -512.0 and longitude <= 1536.0 and latitude >= -512.0 and latitude <= 512.0:
		return clampi(region, 0, REGIONS.size() - 1)
	var latitude_band = 0
	if absf(latitude) > 512.0:
		latitude_band = signi(latitude) * ceili((absf(latitude) - 512.0) / 512.0)
	return posmod(region + latitude_band, REGIONS.size())

func region_at(x: float, z: float) -> String:
	var global_x = _global_x(x)
	var global_z = _global_z(z)
	if global_x >= -512.0 and global_x <= 1536.0 and global_z >= -512.0 and global_z <= 512.0:
		return REGIONS[region_index(x, z)]
	return WILDERNESS[region_index(x, z)]

# Additional settlements continue along the highway in both directions.
# Original town positions remain reserved exactly as in the first version.
func _town_centres(x: float) -> Array[float]:
	var centres: Array[float] = []
	for center in TOWN_X: centres.append(center)
	var candidate = roundi(x / 512.0) * 512.0
	if candidate <= -1024.0 or candidate >= 2048.0: centres.append(candidate)
	return centres

# Stable integer lattice noise avoids losing variation to float32 noise input
# when the integer origin is far from zero.
func _lattice_noise(global_x: float, global_z: float) -> float:
	var gx = global_x / 128.0
	var gz = global_z / 128.0
	var ix = floori(gx)
	var iz = floori(gz)
	var tx = smoothstep(0.0, 1.0, gx - ix)
	var tz = smoothstep(0.0, 1.0, gz - iz)
	var values: Array[float] = []
	for row in 2:
		for column in 2:
			var key = "%d|%d" % [ix + column, iz + row]
			if not lattice_cache.has(key):
				if lattice_cache.size() >= 2048: lattice_cache.clear()
				var value = Generator.fnv("campaign-lattice|" + seed + "|" + key)
				lattice_cache[key] = float(value) / 4294967295.0 * 2.0 - 1.0
			values.append(lattice_cache[key])
	return lerpf(lerpf(values[0], values[1], tx), lerpf(values[2], values[3], tx), tz)

func _world_noise(global_x: float, global_z: float) -> float:
	var distance = maxf(absf(global_x), absf(global_z))
	if distance >= 8192.0: return _lattice_noise(global_x, global_z)
	var original = noise.get_noise_2d(global_x, global_z)
	if distance <= 4096.0: return original
	return lerpf(original, _lattice_noise(global_x, global_z), smoothstep(4096.0, 8192.0, distance))

func height_at(x: float, z: float) -> float:
	var global_x = _global_x(x)
	var global_z = _global_z(z)
	var h = maxf(0.0, (_world_noise(global_x, global_z) + 1.0) * 6.0 + 2.0 * sin(global_x / 105.0) * cos(global_z / 95.0))
	var mask = smoothstep(12.0, 55.0, absf(global_z))
	for center in _town_centres(global_x):
		mask = minf(mask, smoothstep(55.0, 90.0, sqrt(pow(global_x - center, 2.0) + global_z * global_z)))
	return h * mask

# Call before moving the player. Old chunks are removed immediately and the
# caller subtracts the returned offset from the player and local save poses.
func rebase(position: Vector3) -> Vector3:
	var dx = floori(position.x / CHUNK_SIZE)
	var dz = floori(position.z / CHUNK_SIZE)
	if dx == 0 and dz == 0: return Vector3.ZERO
	origin_chunk_x += dx
	origin_chunk_z += dz
	for chunk in chunks.values():
		remove_child(chunk)
		chunk.queue_free()
	chunks.clear()
	previous_chunk = Vector2i(2147483647, 2147483647)
	return Vector3(dx * CHUNK_SIZE, 0, dz * CHUNK_SIZE)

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
			wanted[key] = true
			if not chunks.has(key): chunks[key] = _build_chunk(key)
	for key in chunks.keys():
		if wanted.has(key): continue
		remove_child(chunks[key])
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
			var region = region_index(x, z)
			var base: Color = [Color("718e5d"), Color("7a8e66"), Color("8a8f70"), Color("79857b")][region]
			var variation = 1.0 + _world_noise(_global_x(x) * 2.1 + 300.0, _global_z(z) * 2.1) * 0.10
			var road = 1.0 - smoothstep(5.0, 10.0, absf(_global_z(z)))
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
	random.seed = Generator.fnv("campaign-scenery|" + seed + "|%d|%d" % [origin_chunk_x + key.x, origin_chunk_z + key.y])
	var batches: Array[Array] = [[], []]
	for index in 65:
		var x = origin.x + random.randf_range(2.0, CHUNK_SIZE - 2.0)
		var z = origin.y + random.randf_range(2.0, CHUNK_SIZE - 2.0)
		if absf(_global_z(z)) < 16.0: continue
		var near_town = false
		for center in _town_centres(_global_x(x)):
			if sqrt(pow(_global_x(x) - center, 2.0) + pow(_global_z(z), 2.0)) < 48.0: near_town = true; break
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
		batch.material_override = tree_materials[region_index(origin.x + CHUNK_SIZE / 2, origin.y + CHUNK_SIZE / 2)] if kind == 0 else rock_material
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		chunk.add_child(batch)
	var global_origin_x = _global_x(origin.x)
	var global_origin_z = _global_z(origin.y)
	for center in _town_centres(global_origin_x + CHUNK_SIZE / 2):
		if center < global_origin_x or center >= global_origin_x + CHUNK_SIZE: continue
		var local_center = center - float(origin_chunk_x) * CHUNK_SIZE
		if global_origin_z <= -8.0 and global_origin_z + CHUNK_SIZE > -8.0:
			_add_waypost(chunk, Vector3(local_center + 4, 0, -8.0 - float(origin_chunk_z) * CHUNK_SIZE), region_index(local_center))
		for side in [-1, 1]:
			var global_z = side * 32.0
			if global_z < global_origin_z or global_z >= global_origin_z + CHUNK_SIZE: continue
			for offset in [-24.0, 0.0, 24.0]:
				_add_house(chunk, Vector3(local_center + offset, 0, global_z - float(origin_chunk_z) * CHUNK_SIZE), random.randi_range(0, 2))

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
	label.text = region_at(position.x, position.z).to_upper()
	label.text += "\nEAST → " + region_at(position.x + 512.0, position.z).to_upper()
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
	var front = -1.0 if _global_z(position.z) > 0.0 else 1.0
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
