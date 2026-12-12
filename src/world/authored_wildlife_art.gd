extends RefCounted
## Low-poly models built once and shared by successive visits. Facing +X.
## The rig follows the surface it moves, e.g. an antler follows the stag’s head.

const WildlifeShader := preload("res://src/world/authored_wildlife.gdshader")
const INK := Color("27202a")
const IVORY := Color("fff2c7")
const WARM := Color("cd8539")
const RUST := Color("bd4921")
const ASH := Color("65504c")

static var _library := {}
var _paint := SurfaceTool.new()
var _joint := Vector2.ZERO
var _hinge := Vector2.ZERO


static func model(kind: String) -> ArrayMesh:
	if not _library.has(kind):
		var artist = new()
		_library[kind] = artist._draw(kind)
	return _library[kind]


func _draw(kind: String) -> ArrayMesh:
	_paint.begin(Mesh.PRIMITIVE_TRIANGLES)
	match kind:
		"stag", "ibex", "ram": _hoofed(kind)
		"fox", "fennec": _fox(kind == "fennec")
		"hare": _hare()
		"heron", "hen", "mallard": _bird(kind)
		"crab": _crab()
		"firefly":
			_joint.x = 4
			_oval(Vector3.ZERO, Vector3.ONE * 0.068, Color("fbff77"))
	return _paint.commit()


func _rig(joint: float, angle: float, hinge: Vector3) -> void:
	_joint = Vector2(joint, angle)
	_hinge = Vector2(hinge.x, hinge.z if joint == 3.0 else hinge.y)


func _face(a: Vector3, b: Vector3, c: Vector3, colour: Color) -> void:
	_paint.set_normal((c - a).cross(b - a).normalized())
	_paint.set_color(colour)
	_paint.set_uv(_joint)
	_paint.set_uv2(_hinge)
	for p: Vector3 in [a, b, c]: _paint.add_vertex(p)


# Clockwise winding. Cross sections narrow towards the poles.
func _oval(p: Vector3, size: Vector3, colour: Color) -> void:
	var top := p + Vector3.UP * size.y
	var base := p - Vector3.UP * size.y
	var last := Vector3.RIGHT * size.x
	for i in range(1, 9):
		var next := Vector3(cos(i * PI / 4.0), 0.0, sin(i * PI / 4.0)) * size
		var a := p + last * 0.86 + Vector3.UP * size.y * 0.53
		var b := p + next * 0.86 + Vector3.UP * size.y * 0.53
		var c := p + last * 0.92 - Vector3.UP * size.y * 0.38
		var d := p + next * 0.92 - Vector3.UP * size.y * 0.38
		_face(top, a, b, colour.lightened(0.075))
		_face(a, c, b, colour)
		_face(b, c, d, colour)
		_face(c, base, d, colour.darkened(0.16))
		last = next


func _taper(a: Vector3, b: Vector3, width: float, end: float, colour: Color) -> void:
	var axis := (b - a).normalized()
	var ref := Vector3.FORWARD if absf(axis.z) < 0.9 else Vector3.UP
	var side := axis.cross(ref).normalized()
	for i in 6:
		var next := side.rotated(axis, TAU / 6.0)
		_face(a + side * width, b + side * end, a + next * width, colour)
		_face(a + next * width, b + side * end, b + next * end, colour)
		_face(b, b + next * end, b + side * end, colour)
		side = next


func _legs(length: float, width: float, height: float, fur: Color, paw: float) -> void:
	for side in [1, -1]:
		for foot in [1, -1]:
			var hip := Vector3(length * foot, height, width * side)
			var knee := hip + Vector3(foot * height * 0.14, -height * 0.50, 0)
			var toe := Vector3(hip.x, paw, hip.z)
			_rig(foot * side, 0.48, hip)
			_taper(hip, knee, paw * 1.65, paw * 0.7, fur)
			_taper(knee, toe, paw * 0.68, paw * 0.54, ASH)
			_oval(toe + Vector3.RIGHT * paw * 0.23, Vector3(1.1, 1, 0.77) * paw, INK)


func _hoofed(kind: String) -> void:
	var stag := kind == "stag"
	var ram := kind == "ram"
	var coat := Color("bd6531") if stag else Color("ffefd3") if ram else Color("c9aa81")
	var face := coat if stag else Color("473738")
	var h := 1.02 if stag else 0.78
	_oval(Vector3(0, h, 0), Vector3(0.88, 0.44 if ram else 0.39, 0.40), coat)
	_oval(Vector3(-0.60, h, 0), Vector3(0.31, 0.35, 0.35), IVORY)
	if ram:
		for n in 6:
			for side in [-1, 1]:
				var p := Vector3(n * 0.22 - 0.55, h + 0.17, side * 0.19)
				_oval(p, Vector3.ONE * 0.31, coat)
	if stag:
		for side in [-1, 1]:
			for n in 5:
				var dot := Vector3(-0.44 + 0.19 * n, h + 0.10 + 0.065 * (n % 2), side * 0.3)
				_oval(dot, Vector3.ONE * 0.075, IVORY)
	_legs(0.47, 0.19, h, coat if not ram else ASH, 0.084)
	var neck := Vector3(0.47, h + 0.09, 0)
	_rig(2, 1.36, neck)
	var head := neck + Vector3(0.46, 0.59 if stag else 0.29, 0)
	_taper(neck, head, 0.31, 0.17, coat)
	_oval(head, Vector3(0.32, 0.25, 0.23), face)
	_taper(head, head + Vector3(0.41, -0.14, 0), 0.22, 0.124, face.lightened(0.08))
	_oval(head + Vector3(0.39, -0.12, 0), Vector3(0.09, 0.08, 0.13), INK)
	for s in [-1, 1]:
		_oval(head + Vector3(0.14, 0.07, 0.19 * s), Vector3.ONE * 0.053, INK)
		_taper(head + Vector3(-0.11, 0.10, 0.07 * s), head + Vector3(-0.26, 0.23, 0.43 * s), 0.102, 0.018, face)
		var bud := head + Vector3(-0.08, 0.15, 0.12 * s)
		if stag:
			var tip := bud + Vector3(-0.23, 0.68, s * 0.32)
			_taper(bud, tip, 0.066, 0.016, Color("744331"))
			for n in 3:
				var fork := bud.lerp(tip, 0.18 + 0.26 * n)
				_taper(fork, fork + Vector3(0.16, 0.27, s * 0.07), 0.038, 0.007, Color("9b6538"))
		elif ram:
			for n in 7:
				var a := n * PI / 3.6
				var horn := head + Vector3(-0.04 - 0.26 * sin(a), 0.26 * cos(a), s * (0.24 + n * 0.025))
				_taper(bud, horn, 0.10 - n * 0.01, 0.09 - n * 0.01, WARM)
				bud = horn
		else:
			var crook := bud + Vector3(-0.24, 0.46, 0.084 * s)
			_taper(bud, crook, 0.122, 0.081, ASH)
			_taper(crook, crook + Vector3(-0.42, 0.09, 0.04 * s), 0.081, 0.012, INK)
	if kind == "ibex":
		_taper(head, head + Vector3(0.23, -0.46, 0), 0.18, 0.02, IVORY)


func _fox(desert: bool) -> void:
	var coat := Color("edb452") if desert else Color("ec5c1f")
	_oval(Vector3(0, 0.56, 0), Vector3(0.62, 0.27, 0.24), coat)
	_oval(Vector3(0.36, 0.58, 0), Vector3(0.26, 0.31, 0.25), IVORY)
	_legs(0.34, 0.12, 0.56, coat, 0.064)
	var root := Vector3(-0.43, 0.58, 0)
	_rig(3.0, 0.28, root)
	var tip := root + Vector3(-0.62, -0.12, 0)
	_taper(root, tip, 0.13, 0.21, coat)
	_taper(tip, tip + Vector3(-0.37, 0.13, 0), 0.21, 0.02, INK if desert else IVORY)
	var head := Vector3(0.53, 0.77, 0)
	_rig(2, 0.93, Vector3(0.29, 0.61, 0))
	_oval(head, Vector3(0.33, 0.28, 0.29), coat)
	_taper(head, head + Vector3(0.4, -0.12, 0), 0.23, 0.07, IVORY)
	_oval(head + Vector3(0.4, -0.1, 0), Vector3.ONE * 0.078, INK)
	for s in [-1, 1]:
		var ear := head + Vector3(-0.10, 0.13, s * 0.15)
		var point := ear + Vector3(-0.09, 0.52 if desert else 0.31, s * (0.23 if desert else 0.12))
		_taper(ear, point, 0.156, 0.015, coat)
		_taper(ear + Vector3(0.08, 0, 0), point, 0.099, 0.018, ASH)
		_oval(head + Vector3(0.21, 0.055, s * 0.16), Vector3.ONE * 0.046, INK)


func _hare() -> void:
	var coat := Color("bf8563")
	_oval(Vector3(-0.06, 0.34, 0), Vector3(0.45, 0.31, 0.27), coat)
	_oval(Vector3(-0.44, 0.37, 0), Vector3.ONE * 0.13, IVORY)
	_legs(0.22, 0.12, 0.34, coat, 0.062)
	var head := Vector3(0.28, 0.56, 0)
	_rig(2, 1.21, Vector3(0.14, 0.34, 0))
	_oval(head, Vector3(0.22, 0.22, 0.21), coat.lightened(0.19))
	for s in [-1, 1]:
		var tip := head + Vector3(-0.18, 0.70, s * 0.16)
		_taper(head + Vector3(-0.07, 0.13, s * 0.063), tip, 0.092, 0.061, coat)
		_oval(tip, Vector3(0.075, 0.11, 0.065), INK)
		_oval(head + Vector3(0.125, 0.049, 0.135 * s), Vector3.ONE * 0.05, INK)
	_oval(head + Vector3(0.19, -0.075, 0), Vector3(0.105, 0.086, 0.12), IVORY)


func _bird(kind: String) -> void:
	var hen := kind == "hen"
	var swimming := kind == "mallard"
	var wing := ASH if hen else Color("4879a3") if swimming else Color("485672")
	var coat := Color("efa633") if hen else IVORY if swimming else Color("bad3d6")
	var base := Vector3(0, 0.44 if hen else 0.07 if swimming else 1.03, 0)
	_oval(base, Vector3(0.55, 0.31, 0.32), coat)
	for s in [-1, 1]:
		_oval(base + Vector3(-0.10, 0.01, 0.205 * s), Vector3(0.47, 0.21, 0.14), wing)
		_taper(base + Vector3(-0.23, 0.08, 0.08 * s),
			base + Vector3(-0.61, 0.54 if hen else 0.17, 0.13 * s), 0.16, 0.042, wing)
		if not swimming:
			var hip := base + Vector3(0, 0, s * 0.114)
			_rig(s, 0.33, hip)
			var foot := Vector3(0, 0.044, s * 0.114)
			_taper(hip, foot, 0.046, 0.029, WARM)
			_oval(foot + Vector3(0.056, 0, 0), Vector3(0.126, 0.04, 0.062), WARM)
			_joint = Vector2.ZERO
	var shoulder := base + Vector3(0.23, 0.07, 0)
	var head := shoulder + Vector3(0.26, 0.29 if hen or swimming else 0.80, 0)
	_rig(2, 1.1 if hen else 0.53 if swimming else 1.67, shoulder)
	var crown := Color("16745f") if swimming else coat
	_taper(shoulder, head, 0.2, 0.13, crown)
	_oval(head, Vector3.ONE * 0.21, crown)
	_taper(head, head + Vector3(0.61 if not hen and not swimming else 0.32, -0.045, 0), 0.115, 0.053 if swimming else 0.014, WARM)
	for s in [-1, 1]:
		_oval(head + Vector3(0.081, 0.052, s * 0.168), Vector3.ONE * 0.04, INK)
	if hen:
		_oval(head + Vector3(-0.05, 0.17, 0), Vector3(0.19, 0.12, 0.064), Color("db2824"))
		_oval(head + Vector3(0.135, -0.18, 0), Vector3(0.08, 0.114, 0.079), RUST)
	elif not swimming:
		_taper(head + Vector3(0, 0.11, 0), head + Vector3(-0.43, 0.10, 0), 0.12, 0.03, INK)


func _crab() -> void:
	_oval(Vector3.UP * 0.26, Vector3(0.31, 0.19, 0.46), RUST)
	for s in [-1, 1]:
		_oval(Vector3(0.2, 0.42, 0.16 * s), Vector3.ONE * 0.065, INK)
		for i in 3:
			var leg := Vector3(0.13 - i * 0.18, 0.22, s * 0.28)
			_rig(s * (-1 if i == 1 else 1), 0.72, leg)
			_taper(leg, leg + Vector3(-0.08, -0.21, s * 0.39), 0.079, 0.024, WARM)
		var elbow := Vector3(0.15, 0.26, s * 0.34)
		var claw := elbow + Vector3(0.34, 0.10, s * 0.19)
		_rig(2, 0.75, elbow)
		_taper(elbow, claw, 0.095, 0.064, RUST)
		_oval(claw, Vector3.ONE * 0.146, RUST)
		_taper(claw, claw + Vector3(0.18, 0.16, 0), 0.093, 0.02, RUST)
		_joint = Vector2.ZERO
