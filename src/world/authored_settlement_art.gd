extends RefCounted

const Flora := preload("res://src/world/authored_flora_meshes.gd")
const RoofTiles := preload("res://src/world/authored_roof_tiles.gd")
const Joinery := preload("res://src/world/authored_joinery.gdshader")
const Landscape := preload("res://src/world/authored_landscape.gd")
const Boards := preload("res://assets/scenery/ground/stylized_wood_planks_002.png")
const Rubble := preload("res://assets/scenery/ground/cozy_cobblestone.png")
const SkinnedModel := preload("res://src/player/skinned_model.gd")
const IdleRig := preload("res://assets/kaykit/Rig_Medium_General.glb")
const WalkRig := preload("res://assets/kaykit/Rig_Medium_MovementBasic.glb")
const Nature := "res://assets/scenery/nature/"
const Props := "res://assets/scenery/props/"
const CLOTH := 2
const RESIDENT_RANGE := 58.0


static var _cube := BoxMesh.new()
static var _round: SphereMesh
static var _wood: ShaderMaterial
static var _paint: StandardMaterial3D
static var _leaf: StandardMaterial3D
static var _mesh_cache := {}
static var _prop_cache := {}
static var _routine_library: AnimationLibrary

var site: Node3D
var collision: StaticBody3D
var blocks := []
var details := []
var roofs := {}


func _init(parent: Node3D) -> void:
	site = parent
	collision = StaticBody3D.new()
	collision.name = "SettlementCollision"
	collision.collision_mask = 0
	site.add_child(collision)


func house(at: Vector3, size: Vector3, style: String, palette: Array, turn: float = 0.0,
		door_canopy := true) -> void:
	var basis := Basis(Vector3.UP, turn)
	var half := size * 0.5
	var walls: Color = palette[0]
	var edge: Color = palette[1]
	var cap: Color = palette[2]
	var trim: Color = palette[3]
	var stilt := 0.37 if style == "stilt" else 0.0
	var base := at + Vector3.UP * stilt
	box(base + Vector3.UP * half.y, size, walls, basis, 2 if style == "adobe" else (1 if style == "slate" else 0))
	solid(base + Vector3.UP * (half.y - 0.06), size + Vector3(0, 0.12, 0), basis)
	box(at + Vector3(0, 0.05, 0), Vector3(size.x + 0.26, 0.26, size.z + 0.23), edge, basis, 1)
	box(base + Vector3.UP * (size.y - 0.16), Vector3(size.x + 0.16, 0.19, size.z + 0.16), edge, basis)
	for end in [-1, 1]:
		for side in [-1, 1]:
			var brace := Vector3(half.x * side, size.y - 0.82, (half.z - 0.7) * end)
			box(base + basis * brace, Vector3(0.14, 1.65, 0.16), edge, basis * Basis(Vector3.RIGHT, end * 0.80))
		if style == "adobe":
			for n in 7:
				var offset := Vector3((n - 3) * (size.x - 0.65) / 6.0, size.y - 0.41, half.z * end)
				box(base + basis * offset, Vector3(0.19, 0.20, 0.65), trim, basis)
		else:
			for n in 3:
				var offset := Vector3(end * half.x, size.y * 0.56, (n - 1) * size.z * 0.28)
				box(base + basis * offset, Vector3(0.14, size.y * 0.87, 0.15), edge, basis)
	if style != "adobe":
		for n in 3:
			var beam := Vector3((n - 1) * size.x * 0.28, size.y * 0.56, -half.z)
			box(base + basis * beam, Vector3(0.14, size.y * 0.87, 0.15), edge, basis)
	for side in [-1, 1]:
		for end in [-1, 1]:
			box(base + basis * Vector3(side * (half.x - 0.06), half.y, end * (half.z - 0.06)),
				Vector3(0.18, size.y + stilt, 0.18), edge, basis)
		var window := base + basis * Vector3(side * (half.x - 1.0), size.y * 0.57, half.z + 0.025)
		box(window, Vector3(0.86, 0.70, 0.08), edge, basis)
		box(window + basis * Vector3(0, 0.02, 0.045), Vector3(0.62, 0.49, 0.03), Color("f6b45f") if side > 0 else Color("252e2c"), basis)
		box(window + basis * Vector3(0, 0, 0.069), Vector3(0.06, 0.56, 0.03), trim, basis)
		box(window + basis * Vector3(0, 0, 0.07), Vector3(0.65, 0.06, 0.03), trim, basis)
		box(window + basis * Vector3(0, -0.35, 0.08), Vector3(1.05, 0.11, 0.32), trim, basis)
		for hinge in [-1, 1]:
			box(window + basis * Vector3(hinge * 0.51, 0, 0.07), Vector3(0.20, 0.67, 0.10), trim, basis)
	var door := base + basis * Vector3(0, 0.85, half.z + 0.045)
	box(door, Vector3(1.02, 1.69, 0.13), edge, basis)
	box(door + basis * Vector3(0, 0.03, 0.078), Vector3(0.75, 1.58, 0.045), trim, basis)
	box(door + basis * Vector3(0.26, 0, 0.113), Vector3(0.09, 0.10, 0.05), Color("bd9764"), basis)
	match style:
		"adobe":
			flat_roof(base + Vector3.UP * size.y, size.x + 0.46, size.z + 0.40, cap, trim, basis)
			if door_canopy:
				box(base + basis * Vector3(0, 2.25, half.z + 0.57), Vector3(2.05, 0.12, 1.24), trim, basis)
		"barn":
			var lift := half.x * 0.42
			pitch_roof(base + Vector3.UP * size.y, size.x + 0.55, size.z + 0.60, lift, cap, basis, true)
		"stilt":
			pitch_roof(base + Vector3.UP * size.y, size.x + 0.95, size.z + 0.92, half.x * 0.33, cap, basis)
			porch(base, Vector2(size.x - 0.22, 1.8), half.z + 0.76, edge, trim, basis)
		"slate":
			pitch_roof(base + Vector3.UP * size.y, size.x + 0.55, size.z + 0.58, half.x * 0.50, cap, basis)
			box(base + basis * Vector3(half.x * 0.53, size.y + half.x * 0.33, -0.74),
				Vector3(0.61, 1.45, 0.66), edge, basis)
		_:
			pitch_roof(base + Vector3.UP * size.y, size.x + 0.74, size.z + 0.68, half.x * 0.46, cap, basis)


func porch(at: Vector3, size: Vector2, forward: float, joist: Color, plank: Color, basis := Basis.IDENTITY) -> void:
	var pos := at + basis * Vector3(0, -0.18, forward)
	box(pos, Vector3(size.x, 0.24, size.y), joist, basis)
	solid(pos, Vector3(size.x, 0.24, size.y), basis)
	var sections := maxi(2, roundi(size.y / 0.3))
	for n in sections:
		var step := size.y / sections
		box(pos + basis * Vector3(0, 0.13, (n + 0.5) * step - size.y * 0.5),
			Vector3(size.x - 0.12, 0.035, step - 0.025), plank, basis)


func pier_span(from: Vector3, to: Vector3, width: float, joist: Color, plank: Color) -> void:
	var axis := (from - to).normalized()
	var right := Vector3.UP.cross(axis).normalized()
	var basis := Basis(right, axis.cross(right), axis)
	var depth := from.distance_to(to)
	var centre := from.lerp(to, 0.5)
	var size := Vector3(width, 0.22, depth + 0.08)
	box(centre - basis.y * 0.11, size, joist, basis)
	solid(centre - basis.y * 0.11, size, basis)
	var boards := maxi(2, roundi(depth / 0.30))
	for n in boards:
		var step := depth / float(boards)
		var offset := (n + 0.5) * step - depth * 0.5
		box(centre + basis.z * offset + basis.y * 0.018, Vector3(width - 0.04, 0.04, step - 0.019), plank, basis)


func pitch_roof(at: Vector3, width: float, depth: float, rise: float,
		colour: Color, basis := Basis.IDENTITY, gambrel := false) -> void:
	var x := width / 2.0
	var z := depth / 2.0
	var cross := PackedVector2Array([Vector2(-x, 0), Vector2(0, rise), Vector2(x, 0)])
	if gambrel:
		cross = PackedVector2Array([Vector2(-x, 0), Vector2(-x * 0.66, rise * 0.76),
			Vector2(0, rise * 1.18), Vector2(x * 0.66, rise * 0.76), Vector2(x, 0)])
	var surface := _roof(colour)
	for end in [-1, 1]:
		box(at + basis * Vector3(0, 0, z * end), Vector3(width, 0.17, 0.18), colour.lightened(0.19), basis)
		box(at + basis * Vector3(0, rise * 0.5, z * end), Vector3(0.15, rise, 0.18), colour.lightened(0.19), basis)
	for n in range(1, cross.size()):
		var low := cross[n - 1]
		var high := cross[n]
		var a := at + basis * Vector3(low.x, low.y, -z)
		var b := at + basis * Vector3(high.x, high.y, -z)
		var c := at + basis * Vector3(high.x, high.y, z)
		var d := at + basis * Vector3(low.x, low.y, z)
		for point: Vector3 in [a, b, d, b, c, d]:
			var local := basis.transposed() * (point - at)
			surface.set_uv(Vector2(local.z / 2.2, absf(local.x) / 1.45))
			surface.add_vertex(point)
		for point: Vector3 in [a, at + basis * Vector3(0, 0, -z), b, d, c, at + basis * Vector3(0, 0, z)]:
			var local := basis.transposed() * (point - at)
			surface.set_uv(Vector2(local.x / 2.2, -local.y / 1.45))
			surface.add_vertex(point)
		var rake := basis * Basis(Vector3.BACK, (high - low).angle())
		for middle: Vector3 in [(a + b) * 0.5, (c + d) * 0.5]:
			box(middle, Vector3(low.distance_to(high) + 0.09, 0.15, 0.19), colour.lightened(0.2), rake)
	box(at + basis * Vector3(0, cross[cross.size()/2].y, 0),
		Vector3(0.13, 0.11, depth + 0.14), colour.lightened(0.15), basis)


func flat_roof(at: Vector3, width: float, depth: float, stone: Color, trim: Color, basis := Basis.IDENTITY) -> void:
	box(at + Vector3.UP * 0.08, Vector3(width, 0.34, depth), stone, basis, 1)
	for side in [-1, 1]:
		box(at + basis * Vector3(0, 0.34, side * (depth * 0.5 - 0.10)), Vector3(width, 0.36, 0.23), trim, basis)
		box(at + basis * Vector3(side * (width * 0.5 - 0.11), 0.34, 0), Vector3(0.23, 0.36, depth), trim, basis)


func tower(at: Vector3, width: float, height: float, palette: Array) -> void:
	var size := Vector3(width, height, width)
	box(at + Vector3.UP * height * 0.50, size, palette[0], Basis.IDENTITY, 1)
	solid(at + Vector3.UP * height * 0.50, size)
	for y in [0.35, height * 0.52, height - 0.32]:
		box(at + Vector3.UP * float(y), Vector3(width + 0.22, 0.15, width + 0.22), palette[1])
	flat_roof(at + Vector3.UP * height, width + 0.40, width + 0.40, palette[1], palette[2])
	for side in [-1, 1]:
		for x in [-width * 0.34, 0.0, width * 0.34]:
			box(at + Vector3(x, height + 0.47, side * width * 0.51), Vector3(0.43, 0.40, 0.41), palette[1])
		box(at + Vector3(0.0, height - 1.23, side * (width * 0.5 + 0.018)),
			Vector3(0.14, 0.92, 0.06), Color("343031"))
	box(at + Vector3(0, 0.92, width * 0.5 + 0.025), Vector3(0.91, 1.84, 0.11), palette[3])


func cistern(at: Vector3, palette: Array) -> void:
	for n in 10:
		var angle := TAU * float(n) / 10.0
		var point := at + Vector3(cos(angle) * 1.20, 0.39, sin(angle) * 1.20)
		var basis := Basis(Vector3.UP, -angle)
		box(point, Vector3(0.39, 0.78, 0.78), palette[1], basis, 1)
		box(point + Vector3.UP * 0.43, Vector3(0.55, 0.16, 0.86), palette[0], basis, 1)
	box(at + Vector3.UP * 0.23, Vector3(1.66, 0.11, 1.66), Color("547f7a"), Basis.IDENTITY, 2)
	solid(at + Vector3.UP * 0.39, Vector3(2.55, 0.78, 2.55))
	for x in [-1.52, 1.52]:
		box(at + Vector3(x, 1.22, 0), Vector3(0.16, 2.45, 0.16), palette[3])
	pitch_roof(at + Vector3.UP * 2.43, 3.63, 2.20, 0.69, palette[2])


func awning(at: Vector3, width: float, depth: float, cloth: Color, posts: Color) -> void:
	for side in [-1, 1]:
		box(at + Vector3(side * width * 0.46, 1.13, -depth * 0.46), Vector3(0.11, 2.25, 0.11), posts)
		box(at + Vector3(side * width * 0.46, 1.03, depth * 0.46), Vector3(0.11, 2.05, 0.11), posts)
	var stripes := maxi(roundi(width / 0.66), 3)
	for n in stripes:
		var x := (float(n) + 0.5) * width / stripes - width * 0.5
		var tint := cloth.lerp(Color("ebd5a5"), 0.5 if n % 2 == 0 else 0.0)
		box(at + Vector3(x, 2.15, 0), Vector3(width / stripes, 0.07, depth), tint, Basis(Vector3.RIGHT, 0.075), 2)
		box(at + Vector3(x, 2.02, depth * 0.50), Vector3(width / stripes, 0.25, 0.075), tint, Basis.IDENTITY, 2)


func pennant(at: Vector3, post: Color, cloth: Color, height := 2.0) -> void:
	box(at + Vector3.UP * height * 0.5, Vector3(0.07, 1.0, 0.07) * height, post)
	var tip := at + Vector3.UP * height
	box(tip + Vector3(0.20, -0.18, 0) * height, Vector3(0.35, 0.24, 0.04) * height, cloth, Basis.IDENTITY, 2)
	box(tip + Vector3(0.45, -0.12, 0) * height, Vector3(0.16, 0.12, 0.04) * height, cloth, Basis.IDENTITY, 2)
	box(tip + Vector3(0.16, -0.18, 0) * height, Vector3(0.045, 0.24, 0.05) * height, Color("fff1cf"))


static func resident(parent: Node3D, at: Vector3, title: String, model: String, turn: float) -> Node3D:
	var scene: PackedScene = _asset("res://assets/kaykit/" + model + ".glb")
	var person := scene.instantiate() as Node3D
	SkinnedModel.batch(person)
	person.name = title.replace(" ", "")
	person.scale = Vector3.ONE * 0.83
	person.position = at
	person.rotation.y = turn
	var animation := AnimationPlayer.new()
	animation.name = "Routine"
	animation.add_animation_library("", _animations())
	person.add_child(animation)
	animation.play("Idle_A")
	animation.active = false
	for visual: GeometryInstance3D in person.find_children("*", "GeometryInstance3D", true, false):
		visual.visibility_range_end = RESIDENT_RANGE
	parent.add_child(person)
	return person


func prop(at: Vector3, filename: String, turn: float, scale_factor: float = 1.0) -> void:
	var scene: PackedScene = _asset(Props + filename)
	var node := scene.instantiate() as Node3D
	node.position = at
	node.rotation.y = turn
	node.scale = Vector3.ONE * scale_factor
	site.add_child(node)


func foliage(title: String, filename: String, transforms: Array[Transform3D]) -> void:
	_batch(title, nature_mesh(filename), transforms, foliage_tint())
	if filename.begins_with("Tree_"):
		for tree in transforms: Flora.add_trunk(collision, tree.origin)


static func foliage_tint() -> StandardMaterial3D:
	if _leaf == null:
		_leaf = StandardMaterial3D.new()
		_leaf.albedo_texture = preload("res://assets/scenery/nature/forest_texture.png")
		_leaf.albedo_color = Color("927f68")
		_leaf.roughness = 0.95
	return _leaf


func box(at: Vector3, size: Vector3, colour: Color, basis := Basis.IDENTITY, finish_type := 0) -> void:
	blocks.append([Transform3D(basis.scaled_local(size), at), colour, finish_type])


func oval(at: Vector3, size: Vector3, colour: Color, basis := Basis.IDENTITY) -> void:
	details.append([Transform3D(basis.scaled_local(size), at), colour])


func solid(at: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.transform = Transform3D(basis, at)
	collision.add_child(collider)


func finish() -> void:
	if _wood == null:
		_wood = ShaderMaterial.new()
		_wood.shader = Joinery
		_wood.set_shader_parameter("boards", Boards)
		_wood.set_shader_parameter("rubble", Rubble)
		_wood.set_shader_parameter("grain", Landscape.grain())
		_round = SphereMesh.new()
		_round.radial_segments = 7
		_round.rings = 3
		_paint = StandardMaterial3D.new()
		_paint.vertex_color_use_as_albedo = true
		_paint.roughness = 0.88
	_painted_batch("Architecture", _cube, blocks, _wood)
	_painted_batch("SmallGoods", _round, details, _paint)
	details.clear()
	for colour: Color in roofs:
		var surface: SurfaceTool = roofs[colour]
		surface.generate_normals()
		var shell := MeshInstance3D.new()
		shell.name = "Roof"
		shell.mesh = surface.commit()
		shell.material_override = RoofTiles.material(colour)
		site.add_child(shell)
	roofs.clear()
	blocks.clear()


func _batch(title: String, mesh: Mesh, transforms: Array[Transform3D], material: Material = null) -> void:
	if transforms.is_empty(): return
	var group := MultiMesh.new()
	group.transform_format = MultiMesh.TRANSFORM_3D
	group.mesh = mesh
	group.instance_count = transforms.size()
	for n in transforms.size():
		group.set_instance_transform(n, transforms[n])
	var visual := MultiMeshInstance3D.new()
	visual.name = title
	visual.multimesh = group
	visual.material_override = material
	site.add_child(visual)


func _roof(colour: Color) -> SurfaceTool:
	if not roofs.has(colour):
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		roofs[colour] = surface
	return roofs[colour]


static func nature_mesh(filename: String) -> Mesh:
	if not _mesh_cache.has(filename):
		var node := _asset(Nature + filename).instantiate()
		var source := node.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		_mesh_cache[filename] = source.mesh
		node.free()
	return _mesh_cache[filename]


static func _asset(path: String) -> PackedScene:
	if not _prop_cache.has(path): _prop_cache[path] = load(path)
	return _prop_cache[path]


static func _animations() -> AnimationLibrary:
	if _routine_library == null:
		_routine_library = AnimationLibrary.new()
		_add_clips(IdleRig, ["Idle_A", "Idle_B", "Interact", "PickUp", "Use_Item"])
		_add_clips(WalkRig, ["Walking_A", "Walking_B"])
	return _routine_library


static func _add_clips(asset: PackedScene, names: Array) -> void:
	var rig := asset.instantiate()
	var source := rig.get_node("AnimationPlayer") as AnimationPlayer
	for key: String in names:
		var clip := source.get_animation(key).duplicate() as Animation
		# The source mannequin has additional tracks that our villagers lack.
		for index in range(clip.get_track_count() - 1, -1, -1):
			if not str(clip.track_get_path(index)).begins_with("Rig_Medium/Skeleton3D:"):
				clip.remove_track(index)
		clip.loop_mode = Animation.LOOP_LINEAR if key.begins_with("Idle") or key.begins_with("Walking") else Animation.LOOP_NONE
		_routine_library.add_animation(key, clip)
	rig.free()


# Keep the draw count constant as weathering, trim colours and wares vary.
func _painted_batch(title: String, mesh: Mesh, pieces: Array, material: Material) -> void:
	if pieces.is_empty(): return
	var batch := MultiMesh.new()
	batch.mesh = mesh
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.use_custom_data = mesh == _cube
	batch.instance_count = pieces.size()
	for n in pieces.size():
		var part: Array = pieces[n]
		batch.set_instance_transform(n, part[0])
		batch.set_instance_color(n, part[1])
		if batch.use_custom_data: batch.set_instance_custom_data(n, Color(part[2], 0, 0))
	var node := MultiMeshInstance3D.new()
	node.name = title
	node.multimesh = batch
	node.material_override = material
	if mesh == _round: node.visibility_range_end = 58.0
	site.add_child(node)
