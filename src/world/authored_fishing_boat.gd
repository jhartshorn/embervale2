extends RefCounted
## One painted, flat-shaded surface per hull type. Bow faces -Z.
const TAR := Color("413236")
const OAK := Color("855135")
const TEAK := Color("bd8050")
const ROPE := Color("dbc189")
const LINEN := Color("fff1cb")
const PAINT := 1.0
const LAMP := 2.0
const FOAM := 3.0
const FLAG := 4.0
const JIB := 5.0
# Half-beam, sheer and distance fore/aft. The last pair makes a flat transom.
const RAIL := [
	Vector3(0, 0.97, -2.81), Vector3(0.69, 0.72, -1.76),
	Vector3(0.97, 0.60, -0.47), Vector3(0.94, 0.60, 1.05),
	Vector3(0.66, 0.76, 2.35), Vector3(0, 0.76, 2.35),
]

static var _meshes := {}
var _tool := SurfaceTool.new()


static func model(fishing: bool) -> ArrayMesh:
	if not _meshes.has(fishing):
		var builder = new()
		_meshes[fishing] = builder._build(fishing)
	return _meshes[fishing]


func _build(fishing: bool) -> ArrayMesh:
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1, 1]:
		var mirror := Vector3(side, 1, 1)
		for i in range(1, RAIL.size()):
			var a: Vector3 = RAIL[i - 1] * mirror
			var b: Vector3 = RAIL[i] * mirror
			var keel_a := Vector3(a.x * 0.60, -0.34, a.z * 0.86)
			var keel_b := Vector3(b.x * 0.60, -0.34, b.z * 0.86)
			var deck_a := a.lerp(keel_a, 0.33)
			var deck_b := b.lerp(keel_b, 0.33)
			_quad(a, b, deck_b, deck_a, Color.WHITE, PAINT)
			_quad(deck_a, deck_b, keel_b, keel_a, OAK)
			_quad(deck_a, deck_b, deck_b * Vector3(0, 1, 1), deck_a * Vector3(0, 1, 1), TEAK)
			_pole(a, b, 0.069, ROPE)
			_pole(deck_a, deck_b, 0.032, LINEN)
		# Cork floats along the gunwales.
		for i in 4:
			var p := Vector3(side * 1.0, 0.47, -0.42 + i * 0.30)
			_pole(p, p + Vector3.UP * 0.17, 0.094, LINEN if i % 2 else Color("ed652c"))
		if fishing: _wake(side)
	for z in [-1.03, 0.13, 1.47]:
		_pole(Vector3(-0.71, 0.50, z), Vector3(0.71, 0.50, z), 0.12, OAK, 4)
	# A creel bound by two hoops.
	var tub := Vector3(0, 0.45, -1.40)
	_pole(tub, tub + Vector3.UP * 0.54, 0.37, TEAK, 8)
	for rise: float in [0.1, 0.42]:
		var ring := tub + Vector3.UP * rise
		_pole(ring, ring + Vector3.UP * 0.065, 0.38, TAR, 8)
	if fishing:
		_rig()
		_skipper()
	else:
		for side in [-1, 1]:
			var blade := Vector3(side * 0.43, 0.69, 1.05)
			_pole(Vector3(side * 0.26, 0.68, -0.93), blade, 0.034, OAK)
			_pole(blade, blade + Vector3(0, 0.06, 0.69), 0.113, ROPE, 4)
	return _tool.commit()


func _rig() -> void:
	var step := Vector3(0, 0.29, -0.52)
	var truck := Vector3(0, 5.02, -0.52)
	_pole(step, truck, 0.071, OAK)
	var peak := truck + Vector3.UP * 0.17
	_pole(truck - Vector3.UP * 0.10, peak, 0.115, Color("ffb24e"), 6, LAMP)
	_tri(truck, truck - Vector3.UP * 0.41, truck + Vector3(0.2, -0.22, 0.97), Color.WHITE, FLAG)
	# Cross-cut lug sail with a belly and a coloured reef band.
	var boom := Vector3(0, 1.76, -0.52)
	var foot := Vector3(1.08, 1.88, 1.91)
	var throat := Vector3(0, 4.0, -0.52)
	var head := Vector3(0.72, 4.53, 1.11)
	_pole(foot, boom, 0.048, OAK)
	_pole(throat, head, 0.046, OAK)
	for i in 5:
		var a := float(i) / 5.0
		var b := float(i + 1) / 5.0
		var left := boom.lerp(throat, a)
		var right := foot.lerp(head, a)
		var next_left := boom.lerp(throat, b)
		var next_right := foot.lerp(head, b)
		var belly := left.lerp(right, 0.5) + Vector3.RIGHT * 0.40 * sin(a * PI)
		var next_belly := next_left.lerp(next_right, 0.5) + Vector3.RIGHT * 0.40 * sin(b * PI)
		var paint := PAINT if i in [0, 3] else 0.0
		_quad(left, belly, next_belly, next_left, LINEN, paint)
		_quad(belly, right, next_right, next_belly, LINEN, paint)
	var bow: Vector3 = RAIL[0]
	_pole(bow, truck, 0.021, ROPE, 4)
	_tri(bow.lerp(truck, 0.08), bow.lerp(truck, 0.81), Vector3(-0.39, 1.18, -0.79), LINEN, JIB)


func _skipper() -> void:
	var seat := Vector3(-0.30, 0.59, 1.47)
	var chin := seat + Vector3.UP * 0.53
	var hat := chin + Vector3.UP * 0.37
	_pole(seat, chin, 0.235, Color("29374b"))
	_pole(chin, hat, 0.207, Color("c98755"))
	_pole(hat - Vector3.UP * 0.065, hat, 0.345, Color("ebb544"), 8)
	_pole(hat, hat + Vector3.UP * 0.18, 0.22, Color("ec9422"), 8)
	for side in [-1, 1]:
		var elbow := seat + Vector3(side * 0.22, 0.34, 0)
		_pole(elbow, elbow + Vector3(0, -0.10, -0.34), 0.096, Color("29374b"))
		var eye := chin + Vector3(side * 0.084, 0.17, -0.185)
		_pole(eye, eye + Vector3.UP * 0.058, 0.031, TAR, 4)
	var rod := seat + Vector3(-0.21, 0.22, -0.34)
	var tip := rod + Vector3(-1.54, 0.81, -0.92)
	_pole(rod, tip, 0.028, ROPE, 4)
	_pole(tip, tip + Vector3(-0.26, -1.6, 1.49), 0.011, LINEN, 4)


func _wake(side: int) -> void:
	for i in 7:
		var p := Vector3(side * (0.60 + i * 0.22), 0.033, -1.51 + i * 0.90)
		var tint := Color("b9ebe3") if i < 4 else Color("75b7ba")
		_tri(p, p + Vector3(side * 0.32, 0, 0.62), p + Vector3(side * 0.24, 0, 1.00), tint, FOAM)


func _pole(a: Vector3, b: Vector3, radius: float, colour: Color, sides := 6, tag := 0.0) -> void:
	var axis := (b - a).normalized()
	var ref := Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT
	var edge := axis.cross(ref).normalized() * radius
	for i in sides:
		var next := edge.rotated(axis, TAU / sides)
		_quad(a + edge, b + edge, b + next, a + next, colour, tag)
		_tri(b, b + next, b + edge, colour, tag)
		edge = next


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, colour: Color, tag := 0.0) -> void:
	_tri(a, b, c, colour, tag)
	_tri(a, c, d, colour, tag)


func _tri(a: Vector3, b: Vector3, c: Vector3, colour: Color, tag := 0.0) -> void:
	# The two halves of the deck meet in a point at the bow.
	var normal := (c - a).cross(b - a)
	if normal.is_zero_approx(): return
	_tool.set_normal(normal.normalized())
	_tool.set_color(colour)
	_tool.set_uv(Vector2(tag, 0))
	_tool.add_vertex(a)
	_tool.add_vertex(b)
	_tool.add_vertex(c)
