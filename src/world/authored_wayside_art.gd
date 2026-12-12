extends RefCounted
## Each diorama has a fixed frame and a separate articulated or restored part.
## The two parts are batched separately so their silhouette can change in play.
const Art := preload("res://src/world/authored_settlement_art.gd")
const WOOD := Color("674332")
const OAK := Color("a57543")
const COPPER := Color("db8649")
const IRON := Color("304151")
const GOLD := Color("efb650")
const PAPER := Color("ffebae")
const TEAL := Color("2d9290")
const RED := Color("c44334")
const STONE := Color("78716a")
const INDIGO := Color("425384")

var site: Node3D
var frame: Art
var pivot: Node3D
var detail: Art
var _finished: bool
var _round_parts := {}


func build(node: Node3D, id: String, done: bool) -> Node3D:
	site = node
	_finished = done
	frame = Art.new(site)
	pivot = Node3D.new()
	pivot.name = "Mechanism"
	site.add_child(pivot)
	detail = Art.new(pivot)
	match id:
		"pinwheel": _mill()
		"apiary": _hives()
		"chimes", "harp", "loom": _rack(id)
		"mirror": _glass()
		"sail": _dinghy()
		"lamps": _lamps()
		"loft": _loft()
		"kite": _kite()
		"wheel": _wheel()
		"orrery": _orrery()
	frame.finish()
	detail.finish()
	for parent: Node3D in _round_parts:
		for shape: String in _round_parts[parent]:
			_batch_round(parent, shape, _round_parts[parent][shape])
	return pivot


func _mill() -> void:
	_round(site, Vector3(0, 0.94, 0), Vector3(1.65, 2.3, 1.65), PAPER, "taper")
	for y in [0.18, 0.54, 1.92]:
		_round(site, Vector3(0, y, 0), Vector3(1.8 - y * 0.31, 0.14, 1.8 - y * 0.31), WOOD)
	_round(site, Vector3(0, 2.5, 0), Vector3(2.12, 1.12, 2.12), RED, "cone")
	_round(site, Vector3(0, 3.09, 0), Vector3.ONE * 0.27, GOLD, "orb")
	pivot.position = Vector3(0, 1.94, 0.89)
	for side in 4:
		var rot := Basis(Vector3.BACK, PI * 0.18 + side * PI / 2.0)
		detail.box(rot * Vector3(0, 0.84, 0), Vector3(0.09, 1.7, 0.13), WOOD, rot)
		for i in 5:
			detail.box(rot * Vector3(0.19, 0.59 + i * 0.225, 0), Vector3(0.38, 0.21, 0.065),
				[TEAL, PAPER, PAPER, RED, PAPER][i], rot)
	_round(pivot, Vector3(0, 0, 0.09), Vector3.ONE * 0.40, GOLD, "orb")
	_round(site, Vector3(-1.23, 0.22, 0.36), Vector3(0.72, 0.53, 0.72), IRON)
	_round(site, Vector3(-1.23, 0.49, 0.36), Vector3(0.62, 0.02, 0.62), PAPER)
	frame.box(Vector3(-1.30, 0.66, 0.37), Vector3(0.08, 0.55, 0.08), OAK, Basis(Vector3.BACK, 0.5))


func _hives() -> void:
	for i in 3:
		var root := Vector3((i - 1) * 1.35, 0, 0)
		for side in [-1, 1]:
			frame.box(root + Vector3(side * 0.36, 0.18, 0), Vector3(0.14, 0.92, 0.65), WOOD)
		frame.box(root + Vector3.UP * 0.63, Vector3(1.14, 0.16, 1.2), OAK)
		for row in 7:
			var w := (0.95 - row * row * 0.017) * (0.79 if i == 1 else 1.0)
			_round(site, root + Vector3.UP * (0.75 + row * 0.135), Vector3(w, 0.13, w),
				GOLD if row % 2 == 0 else OAK)
		frame.box(root + Vector3(0, 0.85, 0.48 if i != 1 else 0.38), Vector3(0.26, 0.12, 0.06), IRON)
		if i == 1 and not _finished: continue
		var ribbon := TEAL if i == 1 else RED
		for side in [-1, 1]:
			detail.box(root + Vector3(side * 0.18, 1.70, 0), Vector3(0.39, 0.19, 0.15),
				ribbon, Basis(Vector3.BACK, 0.4 * side))
			detail.box(root + Vector3(0.14 * side, 1.48, 0.17), Vector3(0.10, 0.52, 0.1),
				ribbon, Basis(Vector3.BACK, 0.5 * side))


func _rack(id: String) -> void:
	for side in [-1, 1]:
		var x: float = side * 1.65
		frame.box(Vector3(x, 1.36, 0), Vector3(0.24, 3.6, 0.25), WOOD)
		frame.box(Vector3(x, 0.25, 0), Vector3(0.54, 1.24, 0.58), STONE)
		frame.box(Vector3(x, 2.87, 0), Vector3(0.29, 0.27, 0.39), GOLD)
		_round(site, Vector3(x, 3.36, 0), Vector3(0.51, 0.66, 0.51), TEAL, "cone")
		frame.box(Vector3(x * 0.82, 2.60, 0), Vector3(0.11, 0.87, 0.12), OAK, Basis(Vector3.BACK, side * 0.8))
	frame.box(Vector3(0, 2.94, 0), Vector3(4.03, 0.26, 0.31), WOOD)
	frame.box(Vector3(0, 3.08, 0), Vector3(4.14, 0.09, 0.40), COPPER)
	pivot.position.y = 2.85
	if id == "chimes":
		for i in 7:
			var length := 1.94 - i * 0.19
			var x := (i - 3) * 0.38
			detail.box(Vector3(x, -0.22, 0), Vector3(0.03, 0.46, 0.03), PAPER)
			_round(pivot, Vector3(x, -0.38 - length * 0.5, 0), Vector3(0.19, length, 0.19), COPPER)
			_round(pivot, Vector3(x, -0.38 - length, 0), Vector3(0.25, 0.15, 0.25), GOLD)
		if not _finished: frame.box(Vector3(0, 1.89, 0.14), Vector3(2.67, 0.17, 0.09), RED)
		return
	frame.box(Vector3(0, 0.6, 0), Vector3(3.24, 0.19, 0.22), OAK)
	for i in 15:
		var x := (i - 7) * 0.17
		detail.box(Vector3(x, -1.12, 0), Vector3(0.032, 2.23, 0.035), GOLD if _finished else IRON)
		if id == "harp":
			var y := -1.05 + 0.09 * i
			_round(pivot, Vector3(x, y, 0), Vector3(0.12, 0.20, 0.12), TEAL if _finished else OAK, "orb")
	if id == "loom":
		for i in (14 if _finished else 11):
			detail.box(Vector3(0, -0.13 - i * 0.144, 0.03), Vector3(2.56, 0.14, 0.08),
				[INDIGO, PAPER, PAPER, STONE, TEAL, STONE, PAPER, INDIGO, TEAL, PAPER, TEAL, GOLD, GOLD, GOLD][i])
	else:
		frame.box(Vector3(0, 1.31, 0), Vector3(3.41, 0.22, 0.17), COPPER, Basis(Vector3.BACK, 0.39))


func _glass() -> void:
	for side in [-1, 1]:
		frame.box(Vector3(1.53 * side, 0.69, 0), Vector3(0.34, 2.4, 0.42), STONE)
		frame.box(Vector3(1.53 * side, 1.72, 0), Vector3(0.50, 0.21, 0.59), GOLD)
	pivot.position.y = 1.72
	for i in 16:
		var rot := Basis(Vector3.BACK, i * PI / 8.0)
		detail.box(rot * Vector3.UP * 1.33, Vector3(0.51, 0.21, 0.23), COPPER if i % 2 else GOLD, rot)
	_round(pivot, Vector3.ZERO, Vector3(2.61, 0.17, 2.61), INDIGO if _finished else IRON, "disk", Basis(Vector3.RIGHT, PI / 2))
	if _finished:
		for i in 17:
			var star := Vector3(sin(2.4 * i), cos(2.4 * i), 0) * sqrt(i * 0.08)
			_round(pivot, star + Vector3.BACK * 0.11, Vector3.ONE * (0.08 if i % 4 else 0.19), PAPER, "orb")
	pivot.rotation.x = -0.47


func _dinghy() -> void:
	for i in 5:
		var width := 1.0 + 0.16 * i
		_round(site, Vector3(0, i * 0.18, 0), Vector3(width * 2.85, 0.19, width), TEAL if i == 4 else WOOD)
	frame.box(Vector3(0, 2.41, 0), Vector3(0.14, 3.34, 0.15), WOOD)
	frame.box(Vector3(0.94, 1.14, 0), Vector3(2.1, 0.1, 0.1), OAK)
	for i in 10:
		var length := 1.94 - i * 0.18
		var y := i * (0.26 if _finished else 0.035)
		detail.box(Vector3(length * 0.5, 1.29 + y, 0),
			Vector3(length, 0.27 if _finished else 0.06, 0.08), RED if i in [2, 7] else PAPER)
	frame.box(Vector3(-0.46, 3.84, 0), Vector3(0.82, 0.42, 0.08), RED)


func _lamps() -> void:
	for i in 5:
		var height := 1.86 + sin(i * 1.6) * 0.54
		var at := Vector3((i - 2) * 0.98, height, -0.8 * sin(i * 0.93))
		frame.box(at - Vector3.UP * height * 0.61, Vector3(0.09, height * 1.31, 0.09), WOOD)
		_round(site, at + Vector3.UP * 0.75, Vector3(0.85, 0.49, 0.85), TEAL, "cone")
		_round(site, at, Vector3(0.67, 0.14, 0.67), COPPER)
		_round(pivot, at + Vector3.UP * 0.32, Vector3(0.50, 0.55, 0.50),
			Color("b2ff86") if _finished else IRON, "glow" if _finished else "disk")


func _loft() -> void:
	frame.box(Vector3(0, 1.06, 0), Vector3(0.52, 2.77, 0.54), WOOD)
	frame.box(Vector3(0, 2.53, 0), Vector3(2.35, 1.28, 1.34), PAPER)
	frame.pitch_roof(Vector3.UP * 3.15, 2.84, 1.89, 0.92, TEAL)
	for i in 3:
		for row in 2:
			var p := Vector3((i - 1) * 0.71, 2.27 + row * 0.56, 0.69)
			detail.box(p, Vector3(0.39, 0.41, 0.08), IRON if _finished else RED)
			frame.box(p + Vector3(0, -0.22, 0.13), Vector3(0.61, 0.075, 0.38), OAK)
	if _finished:
		_round(pivot, Vector3(0.8, 2.78, 0.95), Vector3(0.28, 0.31, 0.42), PAPER, "orb")
		_round(pivot, Vector3(0.78, 2.95, 1.07), Vector3.ONE * 0.21, INDIGO, "orb")


func _kite() -> void:
	for side in [-1, 1]:
		frame.box(Vector3(0.41 * side, 0.58, 0), Vector3(0.18, 1.84, 0.19), WOOD)
	_round(site, Vector3.UP * 1.1, Vector3(0.61, 1.05, 0.61), OAK, "disk", Basis(Vector3.BACK, PI * 0.5))
	var lift := 4.9 if _finished else 1.4
	frame.box(Vector3(0, 1.0 + lift * 0.5, 0), Vector3(0.029, lift, 0.029), PAPER)
	pivot.position = Vector3.UP * (lift + 1.0)
	for i in 9:
		var width := 2.20 - absf(i - 4) * 0.46
		detail.box(Vector3(0, (i - 4) * 0.25, 0), Vector3(width, 0.26, 0.05), GOLD if i in [3, 5] else RED)
	detail.box(Vector3.ZERO, Vector3(0.08, 2.45, 0.13), WOOD)
	detail.box(Vector3.ZERO, Vector3(2.40, 0.07, 0.12), WOOD)
	for i in 7:
		detail.box(Vector3(0.08 * i, -1.28 - i * 0.18, 0), Vector3(0.28, 0.16, 0.08), RED if i % 2 else TEAL)


func _wheel() -> void:
	for side in [-1, 1]:
		frame.box(Vector3(0, 0.77, 0.71 * side), Vector3(0.31, 2.34, 0.32), WOOD)
	frame.box(Vector3(0, 0.22, 0), Vector3(4.2, 0.57, 1.36), STONE)
	frame.box(Vector3(0, 0.51, 0), Vector3(3.87, 0.07, 1.15), TEAL)
	pivot.position.y = 1.73
	for i in 12:
		var rot := Basis(Vector3.BACK, i * TAU / 12.0)
		detail.box(rot * Vector3.UP * 0.67, Vector3(0.12, 1.34, 0.15), WOOD, rot)
		detail.box(rot * Vector3.UP * 1.34, Vector3(0.32, 0.21, 0.97), OAK, rot)
		for side in [-1, 1]:
			detail.box(rot * Vector3(0, 1.14, 0.46 * side), Vector3(0.63, 0.16, 0.13), COPPER, rot)
	if not _finished: frame.box(Vector3(0.88, 0.97, 0.32), Vector3(0.18, 1.16, 0.23), RED)


func _orrery() -> void:
	_round(site, Vector3.UP * 0.37, Vector3(2.79, 1.27, 2.79), STONE, "taper")
	_round(site, Vector3.UP, Vector3(2.36, 0.16, 2.36), GOLD)
	_round(site, Vector3.UP * 1.33, Vector3(0.25, 1.56, 0.25), OAK)
	_round(site, Vector3.UP * 2.28, Vector3.ONE * 0.91, GOLD, "glow" if _finished else "orb")
	pivot.position.y = 1.46
	for i in 5:
		var rot := Basis(Vector3.UP, 2.35 * i)
		var length := 0.99 + 0.28 * i
		var at := Vector3(length, i * 0.19, 0)
		detail.box(rot * Vector3(length * 0.5, at.y, 0), Vector3(length, 0.07, 0.07), COPPER, rot)
		_round(pivot, rot * at, Vector3.ONE * (0.26 + 0.082 * i), [TEAL, PAPER, INDIGO, GOLD, RED][i], "orb")


func _round(parent: Node3D, at: Vector3, size: Vector3, colour: Color, shape := "disk", basis := Basis.IDENTITY) -> void:
	if not _round_parts.has(parent): _round_parts[parent] = {}
	if not _round_parts[parent].has(shape): _round_parts[parent][shape] = []
	_round_parts[parent][shape].append([Transform3D(basis.scaled_local(size), at), colour])


func _batch_round(parent: Node3D, shape: String, parts: Array) -> void:
	var group := MultiMesh.new()
	group.transform_format = MultiMesh.TRANSFORM_3D
	group.use_colors = true
	if shape in ["orb", "glow"]:
		var orb := SphereMesh.new()
		orb.radial_segments = 10
		orb.rings = 5
		group.mesh = orb
	else:
		var cylinder := CylinderMesh.new()
		cylinder.height = 1.0
		cylinder.radial_segments = 12
		cylinder.rings = 1
		if shape == "cone": cylinder.top_radius = 0.0
		elif shape == "taper": cylinder.top_radius = 0.31
		group.mesh = cylinder
	var finish := StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo = true
	if shape == "glow": finish.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	group.mesh.material = finish
	group.instance_count = parts.size()
	for i in parts.size():
		group.set_instance_transform(i, parts[i][0])
		group.set_instance_color(i, parts[i][1])
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = group
	parent.add_child(batch)
