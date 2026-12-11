extends RefCounted

const SkinnedModel := preload("res://src/player/skinned_model.gd")
const IdleRig := preload("res://assets/kaykit/Rig_Medium_General.glb")
const Nature := "res://assets/scenery/nature/"
const Props := "res://assets/scenery/props/"


static var _cube := BoxMesh.new()
static var _mesh_cache := {}
static var _prop_cache := {}
static var _idle_library: AnimationLibrary

var site: Node3D
var collision: StaticBody3D
var blocks := {}
var roofs := {}


func _init(parent: Node3D) -> void:
	site = parent
	collision = StaticBody3D.new()
	collision.name = "SettlementCollision"
	collision.collision_mask = 0
	site.add_child(collision)


func house(at: Vector3, size: Vector3, style: String, palette: Array, turn: float = 0.0) -> void:
	var basis := Basis(Vector3.UP, turn)
	var half := size * 0.5
	var walls: Color = palette[0]
	var edge: Color = palette[1]
	var cap: Color = palette[2]
	var trim: Color = palette[3]
	var stilt := 0.37 if style == "stilt" else 0.0
	var base := at + Vector3.UP * stilt
	box(base + Vector3.UP * half.y, size, walls, basis)
	solid(base + Vector3.UP * (half.y - 0.06), size + Vector3(0, 0.12, 0), basis)
	box(at + Vector3(0, 0.05, 0), Vector3(size.x + 0.26, 0.26, size.z + 0.23), edge, basis)
	for side in [-1, 1]:
		for end in [-1, 1]:
			box(base + basis * Vector3(side * (half.x - 0.06), half.y, end * (half.z - 0.06)),
				Vector3(0.18, size.y + stilt, 0.18), edge, basis)
		var window := base + basis * Vector3(side * (half.x - 1.0), size.y * 0.57, half.z + 0.025)
		box(window, Vector3(0.86, 0.70, 0.08), edge, basis)
		box(window + basis * Vector3(0, 0.02, 0.045), Vector3(0.62, 0.49, 0.03), Color("252e2c"), basis)
		box(window + basis * Vector3(0, 0, 0.069), Vector3(0.06, 0.56, 0.03), trim, basis)
	var door := base + basis * Vector3(0, 0.85, half.z + 0.045)
	box(door, Vector3(1.02, 1.69, 0.13), edge, basis)
	box(door + basis * Vector3(0, 0.03, 0.078), Vector3(0.75, 1.58, 0.045), trim, basis)
	box(door + basis * Vector3(0.26, 0, 0.113), Vector3(0.09, 0.10, 0.05), Color("bd9764"), basis)
	match style:
		"adobe":
			flat_roof(base + Vector3.UP * size.y, size.x + 0.46, size.z + 0.40, cap, trim, basis)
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
	for n in range(1, cross.size()):
		var low := cross[n - 1]
		var high := cross[n]
		var a := at + basis * Vector3(low.x, low.y, -z)
		var b := at + basis * Vector3(high.x, high.y, -z)
		var c := at + basis * Vector3(high.x, high.y, z)
		var d := at + basis * Vector3(low.x, low.y, z)
		_triangle(surface, [a, b, d])
		_triangle(surface, [b, c, d])
		_triangle(surface, [a, at + basis * Vector3(0, 0, -z), b])
		_triangle(surface, [d, c, at + basis * Vector3(0, 0, z)])
	box(at + basis * Vector3(0, cross[cross.size()/2].y, 0),
		Vector3(0.13, 0.11, depth + 0.14), colour.lightened(0.15), basis)


func flat_roof(at: Vector3, width: float, depth: float, stone: Color, trim: Color, basis := Basis.IDENTITY) -> void:
	box(at + Vector3.UP * 0.08, Vector3(width, 0.34, depth), stone, basis)
	for side in [-1, 1]:
		box(at + basis * Vector3(0, 0.34, side * (depth * 0.5 - 0.10)), Vector3(width, 0.36, 0.23), trim, basis)
		box(at + basis * Vector3(side * (width * 0.5 - 0.11), 0.34, 0), Vector3(0.23, 0.36, depth), trim, basis)


func tower(at: Vector3, width: float, height: float, palette: Array) -> void:
	var size := Vector3(width, height, width)
	box(at + Vector3.UP * height * 0.50, size, palette[0])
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
		box(point, Vector3(0.39, 0.78, 0.78), palette[1], basis)
		box(point + Vector3.UP * 0.43, Vector3(0.55, 0.16, 0.86), palette[0], basis)
	box(at + Vector3.UP * 0.23, Vector3(1.66, 0.11, 1.66), Color("547f7a"))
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
		box(at + Vector3(x, 2.15, 0), Vector3(width / stripes, 0.07, depth), tint, Basis(Vector3.RIGHT, 0.075))
		box(at + Vector3(x, 2.02, depth * 0.50), Vector3(width / stripes, 0.25, 0.075), tint)


func sign(at: Vector3, title: String, post: Color) -> void:
	box(at + Vector3.UP * 0.73, Vector3(0.14, 1.46, 0.14), post)
	box(at + Vector3.UP * 1.44, Vector3(1.72, 0.32, 0.11), post)
	var label := Label3D.new()
	label.position = at + Vector3(0, 1.97, 0.09)
	label.text = title
	label.font_size = 27
	label.pixel_size = 0.012
	label.outline_size = 6
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.visibility_range_end = 48.0
	site.add_child(label)


func resident(at: Vector3, title: String, model: String, turn: float) -> void:
	var scene: PackedScene = _asset("res://assets/kaykit/" + model + ".glb")
	var person := scene.instantiate() as Node3D
	SkinnedModel.batch(person)
	person.name = title.replace(" ", "")
	person.scale = Vector3.ONE * 0.83
	person.position = at
	person.rotation.y = turn
	var animation := AnimationPlayer.new()
	animation.add_animation_library("", _idle())
	person.add_child(animation)
	animation.play("idle")
	site.add_child(person)


func prop(at: Vector3, filename: String, turn: float, scale_factor: float = 1.0) -> void:
	var scene: PackedScene = _asset(Props + filename)
	var node := scene.instantiate() as Node3D
	node.position = at
	node.rotation.y = turn
	node.scale = Vector3.ONE * scale_factor
	site.add_child(node)


func foliage(title: String, filename: String, transforms: Array[Transform3D]) -> void:
	_batch(title, nature_mesh(filename), transforms)


func box(at: Vector3, size: Vector3, colour: Color, basis := Basis.IDENTITY) -> void:
	if not blocks.has(colour): blocks[colour] = []
	blocks[colour].append(Transform3D(basis.scaled_local(size), at))


func solid(at: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.transform = Transform3D(basis, at)
	collision.add_child(collider)


func finish() -> void:
	for colour: Color in blocks:
		var transforms: Array[Transform3D] = []
		transforms.assign(blocks[colour])
		_batch("Architecture", _cube, transforms, _material(colour))
	for colour: Color in roofs:
		var surface: SurfaceTool = roofs[colour]
		surface.generate_normals()
		var shell := MeshInstance3D.new()
		shell.name = "Roof"
		shell.mesh = surface.commit()
		shell.material_override = _material(colour, true)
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


static func _idle() -> AnimationLibrary:
	if _idle_library == null:
		var rig := IdleRig.instantiate()
		var source := rig.find_child("AnimationPlayer", true, false) as AnimationPlayer
		_idle_library = AnimationLibrary.new()
		_idle_library.add_animation("idle", source.get_animation("Idle_A"))
		rig.free()
	return _idle_library


static func _material(colour: Color, two_sided: bool = false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = 0.92
	if two_sided: material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


static func _triangle(surface: SurfaceTool, triangle: Array) -> void:
	for vertex: Vector3 in triangle:
		surface.add_vertex(vertex)
