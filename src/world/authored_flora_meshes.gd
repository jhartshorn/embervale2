extends RefCounted
## Reusable botanical silhouettes. Each swatch is modulated by the habitat
## in authored_biome_dressing. Stems and petals keep their own pigment.

const Foliage := preload("res://src/world/authored_foliage.gdshader")
const BARK := Color("624334")
const DUSK := Color("524139")
const STEM := Color("718246")
const IVORY := Color("ffe6a9")
const GOLD := Color("e9a53f")

static var _library := {}
static var _trunk: CylinderShape3D
var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _colours := PackedColorArray()
var _weights := PackedVector2Array()
var _wood: ShaderMaterial
var _leaves: ShaderMaterial


# Both planted groves and streamed stands use the same narrow footprint.
static func add_trunk(body: StaticBody3D, foot: Vector3) -> void:
	if _trunk == null:
		_trunk = CylinderShape3D.new()
		_trunk.height = 3.0
		_trunk.radius = 0.27
	var owner := body.create_shape_owner(body)
	body.shape_owner_set_transform(owner, Transform3D(Basis.IDENTITY, foot + Vector3.UP))
	body.shape_owner_add_shape(owner, _trunk)


static func library() -> Dictionary:
	if _library.is_empty():
		var painter = new()
		painter._build()
	return _library


func _build() -> void:
	_wood = ShaderMaterial.new()
	_wood.shader = Foliage
	_wood.set_shader_parameter("canopy", true)
	_leaves = ShaderMaterial.new()
	_leaves.shader = Foliage
	_fir()
	_finish("Fir", true)
	_rowan(false)
	_finish("Rowan", true)
	_rowan(true)
	_finish("Snag", true)
	_mound(Vector3(0, 0.36, 0), Vector3(0.91, 0.52, 0.79), 7, 0.0)
	_mound(Vector3(0.69, 0.2, 0.13), Vector3(0.56, 0.38, 0.47), 5, 0.0)
	_mound(Vector3(-0.6, 0.15, 0.46), Vector3(0.46, 0.28, 0.38), 6, 0.0)
	_finish("Thicket")
	_grasses()
	_finish("Tussock")
	_rosette(false)
	_finish("Bracken")
	_rosette(true)
	_finish("Agave")
	_rushes()
	_finish("Bulrush")
	_flowers()
	_finish("Blooms")
	_stones()
	_finish("Talus")


func _finish(id: String, tall := false) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_COLOR] = _colours
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_TEX_UV] = _weights
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _wood if tall else _leaves)
	_library[id] = mesh
	_vertices.clear()
	_colours.clear()
	_normals.clear()
	_weights.clear()


func _vert(at: Vector3, normal: Vector3, colour: Color, wind := 0.0, fixed := false) -> void:
	_vertices.append(at)
	_normals.append(normal)
	_colours.append(colour)
	_weights.append(Vector2(float(fixed), wind))


func _radial(angle: float) -> Vector3:
	return Vector3(cos(angle), 0, sin(angle))


func _stem(foot: Vector3, tip: Vector3, radius: float, end: float, colour: Color, faces := 5) -> void:
	var axis := (tip - foot).normalized()
	var right := axis.cross(Vector3.RIGHT).normalized()
	for i in faces:
		var a := right.rotated(axis, TAU * i / faces)
		var b := right.rotated(axis, TAU * (i + 1) / faces)
		var light := colour.darkened(0.28)
		_vert(foot + a * radius, a, light, 0, true)
		_vert(foot + b * radius, b, light, 0, true)
		_vert(tip + a * end, a, colour, 0, true)
		_vert(foot + b * radius, b, light, 0, true)
		_vert(tip + b * end, b, colour, 0, true)
		_vert(tip + a * end, a, colour, 0, true)


func _fir() -> void:
	_stem(Vector3.DOWN * 0.5, Vector3.UP * 7.0, 0.34, 0.08, BARK, 7)
	# Each descending whorl has a differently rotated, scalloped hem.
	for tier in 6:
		var height := 2.1 + tier * 1.08
		var radius := 2.03 - tier * 0.245
		var peak := Vector3(0.14, height + 2.7 - tier * 0.12, 0)
		var points := PackedVector3Array()
		for n in 16:
			var direction := _radial(TAU * n / 16 + tier * 0.73)
			var tip := float(n % 2)
			points.append(direction * radius * (0.75 + tip * 0.28 + 0.09 * sin(n * 3.8 + tier))
				+ Vector3.UP * (height - tip * 0.57 + 0.14 * cos(n + tier)))
		for n in points.size():
			var a := points[n - 1]
			var b := points[n]
			var normal := Vector3(a.x + b.x, 2.4, a.z + b.z).normalized()
			var value := 0.69 + tier * 0.051 + 0.055 * sin(n * 29 + tier)
			_vert(a, normal, Color.WHITE * value, 1.3)
			_vert(b, normal, Color.WHITE * value, 1.3)
			_vert(peak, normal, Color.WHITE, 0.6)
			_vert(a, -normal, Color("7a8676"), 1.3)
			_vert(b, -normal, Color("7a8676"), 1.3)
			_vert(Vector3.UP * height, Vector3.DOWN, Color("464942"))


func _rowan(bare: bool) -> void:
	var crook := Vector3(0.39, 1.9, 0)
	var crown := Vector3(-0.32, 5.6, 0.25)
	_stem(Vector3.DOWN * 0.6, crook, 0.44, 0.28, DUSK, 7)
	_stem(crook, crown, 0.29, 0.10, BARK)
	if not bare: _mound(crown, Vector3(2.1, 1.83, 2.4), 9, 1.0)
	for n in 5:
		var axis := _radial(n * 2.4)
		var start := crook.lerp(crown, n * 0.14)
		var elbow := start + axis * (1.4 - n * 0.10) + Vector3.UP * 0.78
		var tip := elbow + Vector3.UP * (1.58 - 0.21 * n) + axis * 0.38
		_stem(start, elbow, 0.17, 0.11, BARK)
		_stem(elbow, tip, 0.12, 0.035, DUSK)
		if bare:
			_stem(elbow, elbow + axis.rotated(Vector3.UP, 0.74) + Vector3.UP * 0.5, 0.08, 0.01, BARK)
		else:
			_mound(tip, Vector3(1.74, 1.48, 1.85) * (1.0 - 0.07 * n), 7, 1.0)


func _mound(centre: Vector3, size: Vector3, sides: int, wind: float) -> void:
	var ring := PackedVector3Array()
	for n in sides:
		var angle := TAU * n / sides
		ring.append(_radial(angle) * (1.0 + sin(n * 11) * 0.11) + Vector3.UP * sin(n * 20) * 0.18)
	for n in sides:
		var a := ring[n - 1]
		var b := ring[n]
		var lip_a := a * 0.73 + Vector3.UP * 0.70
		var lip_b := b * 0.73 + Vector3.UP * 0.70
		var light := 0.93 + 0.07 * sin(n * 3.7 + centre.x)
		for p: Vector3 in [Vector3.DOWN, a, b, a, b, lip_a, lip_a, lip_b, b, lip_a, lip_b, Vector3.UP]:
			_vert(centre + p * size, p.normalized(), Color.WHITE * (0.72 + 0.28 * p.y) * light, wind)


func _grasses() -> void:
	# Several uneven clumps per instance, arcing out from dark roots.
	for n in 24:
		var direction := _radial(n * 2.4)
		var root := direction * (0.24 * (n % 5)) + Vector3.DOWN * 0.055
		var lean := _radial(n * 3.7)
		var width := lean.cross(Vector3.UP) * 0.105
		var tip := root + lean * 0.23 + Vector3.UP * (0.33 + 0.18 * sin(n * 1.4))
		var normal := (lean * 0.3 + Vector3.UP).normalized()
		_vert(root - width, normal, Color("7e8974"))
		_vert(root + width, normal, Color("adb590"))
		_vert(tip, normal, Color.WHITE, 1.0)


func _rosette(dry: bool) -> void:
	for n in 13:
		var direction := _radial(n * 2.4)
		var foot := Vector3.DOWN * 0.07
		var knee := direction * 0.29 + Vector3.UP * (0.38 + sin(n * 2.2) * 0.11)
		var side := direction.cross(Vector3.UP) * (0.098 if dry else 0.16)
		var tip := knee + direction * 0.4 + Vector3.UP * (0.48 if dry else -0.13)
		for sign_ in [-1.0, 1.0]:
			var mid := knee + (side + Vector3.DOWN * 0.06) * float(sign_)
			var normal := (Vector3.UP + side * float(sign_) * 5.0).normalized()
			for p: Vector3 in [foot, knee, mid, mid, knee, tip]:
				_vert(p, normal, Color("656c60") if p == foot else Color.WHITE, 0.64 if p == tip else 0.0)


func _rushes() -> void:
	_grasses()
	for n in 5:
		var root := _radial(2.4 * n) * (0.14 * n)
		var tip := root + Vector3(0.084, 0.95 + 0.16 * sin(n * 7.2), 0.058)
		_stem(root - Vector3.UP * 0.27, tip, 0.032, 0.018, STEM, 3)
		_stem(tip, tip + Vector3.UP * 0.23, 0.057, 0.035, BARK, 4)


func _flowers() -> void:
	for n in 5:
		var root := _radial(2.4 * n) * (0.12 * n)
		var cup := root + Vector3(0.04, 0.41 + 0.1 * sin(n * 4.7), -0.04)
		_stem(root + Vector3.DOWN * 0.12, cup, 0.026, 0.014, STEM, 3)
		for petal in 6:
			var ray := _radial(TAU * petal / 6)
			var side := ray.cross(Vector3.UP) * 0.084
			var tip := cup + ray * 0.115 + Vector3.UP * 0.065
			_vert(cup, Vector3.UP, GOLD, 0, true)
			_vert(tip - side, Vector3.UP, Color.WHITE)
			_vert(tip + side, Vector3.UP, IVORY if petal % 2 else Color.WHITE)


func _stones() -> void:
	for rock in [Vector4(0, -0.17, 0, 1.0), Vector4(0.49, -0.08, 0.73, 0.57), Vector4(-0.87, -0.06, -0.31, 0.38)]:
		var at := Vector3(rock.x, rock.y, rock.z)
		for n in 6:
			var a := _radial(TAU * n / 6)
			var b := _radial(TAU * (n + 1) / 6)
			var c := a * 0.65 + Vector3(0.07, 0.68 + 0.16 * a.z, -0.16)
			var d := b * 0.65 + Vector3(0.07, 0.68 + 0.16 * b.z, -0.16)
			var outward := (a + b + Vector3.UP * 0.5).normalized()
			for p: Vector3 in [a, b, d, c, d, a]:
				_vert(at + p * rock.w, outward, Color.WHITE if p.y > 0.0 else Color("77706a"))
			for p: Vector3 in [c, d, Vector3.UP * 0.68]:
				_vert(at + p * rock.w, Vector3.UP, Color("f4f0dc"))
