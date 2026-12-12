extends RefCounted
## The same cut of blue glass appears in the quarry, on Lale's wagon and in
## the crown of the lighthouse. Anchors are local to the level road pads.
const Art := preload("res://src/world/authored_settlement_art.gd")
const Cart := preload("res://assets/scenery/abandoned-mine/Minecart.glb")
const TEAL := Color("168884")
const GLASS := Color("45dfeb")
const GOLD := Color("ffc558")
const SLATE := Color("334352")
const PALE := Color("ffeac1")
const OAK := Color("68432e")
const CEDAR := Color("b77743")
const COPPER := Color("ca6935")
const RED := Color("bd3e32")
const SAND := Color("e0a169")
const BRICK := Color("ac613e")
const CONTACTS := {"gullfire": Vector3(0, 0, -4), "sunspoke": Vector3(4, 0, 0), "prism_quarry": Vector3(4, 0, 0)}

var _art: Art
var _faces := SurfaceTool.new()


static func build(id: String, art: Art, changed: bool, motion: float) -> Vector3:
	var works := new()
	works._art = art
	return works._assemble(id, changed, motion)


func _assemble(id: String, changed: bool, motion: float) -> Vector3:
	_faces.begin(Mesh.PRIMITIVE_TRIANGLES)
	_faces.set_smooth_group(-1)
	match id:
		"gullfire": _beacon(changed, motion)
		"sunspoke": _court(changed, motion)
		"prism_quarry": _quarry(changed)
	_faces.generate_normals()
	var shape := MeshInstance3D.new()
	shape.name = "Facets"
	shape.mesh = _faces.commit()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	shape.material_override = material
	_art.site.add_child(shape)
	return CONTACTS[id]


func _triangle(a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	_faces.set_color(tint)
	_faces.add_vertex(a)
	_faces.add_vertex(b)
	_faces.add_vertex(c)


# Rings are joined in a single mesh, including the cut faces of stone and glass.
func _frustum(at: Vector3, lower: float, upper: float, height: float, tint: Color,
		sides := 12, basis := Basis.IDENTITY) -> void:
	var top := at + basis.y * height
	for i in sides:
		var u := basis * Vector3.RIGHT.rotated(Vector3.DOWN, i * TAU / sides)
		var v := basis * Vector3.RIGHT.rotated(Vector3.DOWN, (i + 1) * TAU / sides)
		var colour := tint.lightened(0.045 * (i % 3))
		_triangle(at + u * lower, at + v * lower, top + v * upper, colour)
		if upper > 0.0:
			_triangle(at + u * lower, top + v * upper, top + u * upper, colour)
			_triangle(top, top + u * upper, top + v * upper, tint.lightened(0.11))


func _beam(a: Vector3, b: Vector3, thickness: float, tint: Color) -> void:
	var axis := (b - a).normalized()
	var up := Vector3.BACK if absf(axis.y) > 0.98 else Vector3.UP
	_art.box((a + b) * 0.5, Vector3(thickness, thickness, a.distance_to(b)), tint, Basis.looking_at(axis, up))


func _scatter(at: Vector3, spread: Vector2, tint: Color, count := 20) -> void:
	for i in count:
		var angle := 2.4 * i
		var p := Vector2.from_angle(angle) * spread * sqrt((i + 0.5) / count)
		var size := 0.2 + 0.09 * (i % 5)
		_art.oval(at + Vector3(p.x, 0, p.y), Vector3(size, size * 0.41, size * 0.76),
			tint.lightened((i % 3) * 0.11), Basis(Vector3.UP, angle))


func _beacon(lit: bool, motion: float) -> void:
	var base := Vector3(-3.3, 0, -5.8)
	_art.solid(base + Vector3.UP * 2.7, Vector3(3.6, 5.6, 3.6))
	_frustum(base, 2.4, 2.23, 0.47, SLATE)
	_frustum(base + Vector3.UP * 0.47, 2.1, 1.84, 1.91, PALE)
	_frustum(base + Vector3.UP * 2.38, 1.84, 1.64, 1.38, RED)
	_frustum(base + Vector3.UP * 3.76, 1.64, 1.4, 1.88, PALE)
	_frustum(base + Vector3.UP * 5.64, 1.42, 2.05, 0.42, SLATE)
	_frustum(base + Vector3.UP * 6.06, 2.08, 2.08, 0.2, COPPER)
	_art.box(base + Vector3(0, 1.25, 1.98), Vector3(1.15, 2.21, 0.22), OAK)
	_art.box(base + Vector3(0, 1.21, 2.11), Vector3(0.87, 1.92, 0.1), TEAL)
	_art.oval(base + Vector3(0.27, 1.17, 2.2), Vector3.ONE * 0.15, GOLD)
	for i in 12:
		var angle := TAU * i / 12
		var direction := Vector3.RIGHT.rotated(Vector3.DOWN, angle)
		var rail := base + direction * 1.93 + Vector3.UP * 6.91
		_beam(rail, rail - Vector3.UP * 0.66, 0.075, SLATE)
		_beam(rail, base + direction.rotated(Vector3.DOWN, TAU / 12) * 1.93 + Vector3.UP * 6.91, 0.075, SLATE)
		if i % 2 == 0:
			var post := base + direction * 1.04
			_beam(post + Vector3.UP * 6.26, post + Vector3.UP * 7.95, 0.12, SLATE)
		if i % 3 == 0:
			var pane := base + direction * 1.53 + Vector3.UP * 4.71
			_art.box(pane, Vector3(0.16, 0.71, 0.37), SLATE, Basis(Vector3.UP, -angle))
	_frustum(base + Vector3.UP * 7.94, 1.55, 0.23, 0.96, TEAL)
	_frustum(base + Vector3.UP * 8.9, 0.24, 0.03, 0.57, GOLD)
	if lit:
		_lantern(base + Vector3.UP * 7.1, motion)
	else:
		_frustum(base + Vector3.UP * 6.27, 0.72, 0.41, 0.33, SLATE)
	# The lens stand sits between the workshop and the stranded skiff.
	var stand := Vector3(0, 0, -5.35)
	_art.solid(stand + Vector3.UP * 0.4, Vector3(1.83, 0.89, 1.08))
	for x in [-0.73, 0.73]:
		_art.box(stand + Vector3(x, 0.39, 0), Vector3(0.23, 0.8, 1.08), OAK)
		_art.box(stand + Vector3(x, 0.94, 0), Vector3(0.25, 0.76, 0.54), CEDAR, Basis(Vector3.BACK, -x * 0.48))
	_art.box(stand + Vector3.UP * 0.71, Vector3(1.85, 0.17, 1.05), CEDAR)
	for n in 3:
		_art.prop(Vector3(-6.57 - n * 0.99, 0, -4.95 + n * 0.16), "Barrel.gltf", n * 0.8, 0.82)
	_art.solid(Vector3(-7.55, 0.46, -4.8), Vector3(2.82, 1, 0.94))
	_skiff(Vector3(6.55, 0, -5.52))
	# A fishing net hung up to mend, with alternating cork floats.
	for x in [-10.7, -6.5]:
		_art.box(Vector3(x, 1.17, -6.5), Vector3(0.14, 2.34, 0.14), OAK)
		_art.solid(Vector3(x, 1.13, -6.5), Vector3(0.16, 2.27, 0.16))
	for i in 16:
		var a := Vector3(-10.7 + i * 0.28, 2.1 - sin(PI * i / 15) * 0.41, -6.5)
		_beam(a, a + Vector3(0, -1.4, 0.34), 0.036, TEAL)
		_art.oval(a, Vector3(0.21, 0.24, 0.19), PALE if i % 2 else RED)
		if i == 15: continue
		var b := Vector3(a.x + 0.28, 2.1 - sin(PI * (i + 1) / 15) * 0.41, -6.5)
		for j in 6:
			var drop := Vector3(0, -0.28, 0.068) * j
			_beam(a + drop, b + drop, 0.04, TEAL)
	_art.solid(Vector3(-8.6, 0.83, -6.34), Vector3(4.14, 1.66, 0.32))
	for side in [-1, 1]:
		_scatter(Vector3(side * 6.8, 0, -6.6), Vector2(5.7, 3.6), Color("82796a"), 37)
		_scatter(Vector3(side * 6.1, 0, 6.3), Vector2(5.1, 3.3), Color("92918a"), 24)
		for n in 6:
			var p := Vector3(side * (2.3 + n * 1.52), 0, 8.6)
			_art.box(p + Vector3.UP * 0.42, Vector3(0.21, 0.94, 0.21), OAK)
			_art.box(p + Vector3.UP * 0.85, Vector3(0.23, 0.17, 0.23), PALE)
			if n < 5:
				_art.box(p + Vector3(side * 0.76, 0.62, 0), Vector3(1.52, 0.13, 0.13), CEDAR)
		_art.solid(Vector3(side * 6.1, 0.4, 8.6), Vector3(7.82, 0.85, 0.23))


func _lantern(at: Vector3, motion: float) -> void:
	_frustum(at - Vector3.UP * 0.77, 0.74, 0.96, 0.35, GLASS)
	_frustum(at + Vector3.UP * 0.41, 0.96, 0.74, 0.36, GLASS)
	var lens := MeshInstance3D.new()
	lens.name = "GullfireLens"
	var glass := StandardMaterial3D.new()
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.albedo_color = Color("fffaac")
	var core := CylinderMesh.new()
	core.radial_segments = 12
	core.height = 0.85
	core.top_radius = 0.93
	core.bottom_radius = 0.93
	core.material = glass
	lens.mesh = core
	lens.position = at
	_art.site.add_child(lens)
	var glow := OmniLight3D.new()
	glow.light_color = GOLD
	glow.light_energy = 4.3
	glow.omni_range = 8.0
	lens.add_child(glow)
	if motion > 0.0:
		glow.ready.connect(func():
			var light := glow.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
			light.tween_property(glow, "light_energy", 2.0, 1.4 / motion)
			light.tween_property(glow, "light_energy", 4.3, 1.4 / motion)
		, CONNECT_ONE_SHOT)


func _skiff(at: Vector3) -> void:
	# Scarfed planks narrow at the bow. Only the forward ribs still stand.
	_art.solid(at + Vector3.UP * 0.5, Vector3(6.95, 1.1, 1.91))
	_art.box(at + Vector3.UP * 0.32, Vector3(6.5, 0.27, 1.42), OAK)
	for x in [-2, 2]:
		_art.box(at + Vector3(x, 0.14, 0), Vector3(0.36, 0.3, 2.78), OAK)
		_art.box(at + Vector3(x, 0.94, 0), Vector3(0.41, 0.12, 1.93), CEDAR)
	for side in [-1, 1]:
		for plank in 4:
			var y := 0.49 + plank * 0.204
			var z: float = side * (0.72 + plank * 0.09)
			var tint: Color = [CEDAR, RED, PALE, TEAL][plank]
			var end := at + Vector3(1.6, y, z)
			if side < 0 or plank < 2:
				_beam(at + Vector3(-3.24, y, z * 0.84), end, 0.21, tint)
			_beam(end, at + Vector3(3.81, y + 0.47, 0), 0.21, tint)
		for rib in 5:
			var origin := at + Vector3(-2.9 + rib * 1.04, 0.44, 0)
			_beam(origin, origin + Vector3(0, 0.84, side * 0.97), 0.13, OAK)
	_beam(at + Vector3(-1, 0.35, 0), at + Vector3(-1.45, 3.28, 0), 0.17, OAK)
	_beam(at + Vector3(-1.45, 3.26, 0), at + Vector3(3.82, 1.53, 0), 0.052, PALE)
	_triangle(at + Vector3(-1.18, 3.04, 0), at + Vector3(2.6, 1.67, 0), at + Vector3(-0.96, 1.49, 0.4), PALE)
	_triangle(at + Vector3(-1.45, 3.26, 0), at + Vector3(-3.06, 2.95, 0.28), at + Vector3(-1.38, 2.56, 0), RED)


func _court(arrived: bool, motion: float) -> void:
	var lale := Art.resident(_art.site, Vector3(4.6, 0, -0.6), "Lale", "Rogue_Hooded", -1.06)
	lale.get_node("Routine").speed_scale = motion
	lale.get_node("Routine").active = motion > 0.0
	_art.house(Vector3(7.68, 0, -7.24), Vector3(6.72, 3.3, 4.3), "adobe", [SAND, BRICK, TEAL, CEDAR], 0, false)
	_art.awning(Vector3(7.42, 0, -3.8), 5.63, 2.88, RED, OAK)
	_art.awning(Vector3(-6.42, 0, -4.9), 4.61, 3.58, TEAL, OAK)
	_stall(Vector3(7.42, 0, -2.4))
	_stall(Vector3(-6.42, 0, -3.13))
	_palm(Vector3(11.3, 0, -2.35), 5.44, -0.43)
	_palm(Vector3(-9.42, 0, -6.5), 4.73, -0.28)
	_palm(Vector3(-6.64, 0, -9.54), 6.2, 0.61)
	_palm(Vector3(8.16, 0, 8.32), 4.7, 0.51)
	# A cloth border on the west stall and matching water jars.
	for i in 12:
		var corner := Vector3(-8.7 + i * 0.38, 1.95, -3.03)
		_triangle(corner, corner + Vector3(0.38, 0, 0), corner + Vector3(0.19, -0.41, 0.09), GOLD if i % 2 else RED)
	for centre in [Vector3(8.82, 0, 0.11), Vector3(-7.49, 0, 0.58)]:
		for n in 3:
			var foot: Vector3 = centre + Vector3.RIGHT.rotated(Vector3.UP, n * TAU / 3) * 0.42
			var tint: Color = [TEAL, COPPER, CEDAR][n]
			_frustum(foot, 0.24, 0.39, 0.54, tint, 8)
			_frustum(foot + Vector3.UP * 0.54, 0.39, 0.16, 0.26, tint, 8)
			_frustum(foot + Vector3.UP * 0.8, 0.16, 0.22, 0.16, PALE, 8)
			_frustum(foot + Vector3.UP * 0.96, 0.13, 0.13, 0.01, SLATE, 8)
		_art.solid(centre + Vector3.UP * 0.43, Vector3(1.42, 0.88, 1.42))
	# A sunburst woven into the rug between the trader and her wagon.
	var rug := Vector3(6.36, 0.025, 0.42)
	_art.box(rug, Vector3(3.33, 0.04, 3.52), RED, Basis.IDENTITY, Art.CLOTH)
	for side in [-1, 1]:
		_art.box(rug + Vector3(side * 1.41, 0.03, 0), Vector3(0.09, 0.03, 3.51), PALE, Basis.IDENTITY, Art.CLOTH)
		for i in 15:
			_art.box(rug + Vector3((i - 7) * 0.22, 0, side * 1.84), Vector3(0.09, 0.05, 0.23), PALE, Basis.IDENTITY, Art.CLOTH)
	for ray in 12:
		var axis := Basis(Vector3.UP, ray * TAU / 12)
		_art.box(rug + axis * Vector3(0.87, 0.03, 0), Vector3(0.57, 0.04, 0.14), GOLD, axis, Art.CLOTH)
	_frustum(rug + Vector3.UP * 0.02, 0.48, 0.48, 0.04, TEAL)
	for side in [-1, 1]:
		var wagon := Vector3(5.36 * side, 0, 6.08)
		_art.prop(wagon, "Prop_Wagon.gltf", 0)
		_art.solid(wagon + Vector3(0, 0.63, -1.77), Vector3(1.86, 1.32, 2.75))
		for n in 3:
			var box := wagon + Vector3(0, 0.84, -1.45 - n * 0.61)
			if arrived and side > 0:
				_gem(box + Vector3.LEFT * 0.33, 1.07 + n * 0.14, 0.32, -0.12)
				_gem(box + Vector3.RIGHT * 0.33, 1.48 - n * 0.16, 0.33, 0.11)
			elif side < 0:
				_art.prop(box, "Grain_Bag.glb", 0, 4.5)
		_scatter(Vector3(side * 7.32, 0, 1.22), Vector2(4.16, 6.88), SAND, 39)
	# Windward side of the courtyard doubles as shade for the pack train.
	var tent := Vector3(-10.26, 0, 0.53)
	_art.solid(tent + Vector3.UP, Vector3(3.43, 2.12, 4.76))
	for side in [-1, 1]:
		for strip in 7:
			var centre := tent + Vector3(side * 0.96, 1.45, (strip - 3) * 0.69)
			_art.box(centre, Vector3(3.48, 0.085, 0.69), PALE if strip % 3 else COPPER,
				Basis(Vector3.BACK, -side * 0.98), Art.CLOTH)
		_art.box(tent + Vector3(0, 1.62, side * 2.41), Vector3(0.15, 3.28, 0.15), OAK)
	_art.cistern(Vector3(10.4, 0, 4.4), [PALE, SAND, TEAL, OAK])


func _stall(at: Vector3) -> void:
	_art.box(at + Vector3.UP * 0.38, Vector3(3.91, 0.77, 1.24), CEDAR)
	_art.solid(at + Vector3.UP * 0.42, Vector3(3.91, 0.86, 1.24))
	for tray in 4:
		var pos := at + Vector3((tray - 1.5) * 0.94, 0.8, 0)
		_art.box(pos, Vector3(0.86, 0.12, 1.12), OAK)
		var colour: Color = [GOLD, Color("ed573e"), Color("99ba4c"), Color("82589a")][tray]
		for n in 9:
			var p := pos + Vector3((n % 3 - 1) * 0.27, 0.18, (n / 3 - 1) * 0.31)
			_art.oval(p, Vector3(0.29, 0.29, 0.34), colour.lightened(n % 3 * 0.08))
		_art.oval(pos + Vector3.UP * 0.35, Vector3.ONE * 0.32, colour)
	for x in [-1.82, 1.82]:
		var lamp := at + Vector3(x, 1.66, 0.15)
		_art.oval(lamp, Vector3(0.43, 0.52, 0.43), GOLD)
		_frustum(lamp + Vector3.UP * 0.21, 0.27, 0.04, 0.21, SLATE, 6)


func _palm(at: Vector3, height: float, bend: float) -> void:
	var crown := at + Vector3(bend, height, bend * 0.38)
	_art.solid(at + Vector3.UP * 1.2, Vector3(0.52, 2.44, 0.52))
	for i in 11:
		var start := at.lerp(crown, i / 11.0)
		var radius := 0.37 - i * 0.015
		_frustum(start, radius * 0.83, radius, height / 11 + 0.04, CEDAR if i % 3 else OAK, 7)
	for i in 11:
		var axis := Basis(Vector3.UP, 2.4 * i)
		var green := Color("2e794b").lightened(0.07 * (i % 4))
		var peak := crown + axis * Vector3(1.14, 0.44 + 0.24 * (i % 3), 0)
		var end := crown + axis * Vector3(2.46 - (i % 3) * 0.29, -0.89 + (i % 3) * 0.49, 0)
		for side in [-1, 1]:
			var leaf := peak + axis * Vector3(0, -0.22, side * 0.39)
			_triangle(crown, peak, leaf, green)
			_triangle(peak, end, leaf, green.lightened(0.08))
		if i % 2 == 0:
			_art.oval(crown + axis * Vector3(0.34, -0.24, 0), Vector3(0.46, 0.63, 0.46), COPPER)


func _quarry(raised: bool) -> void:
	# Small shards cling to the seams left on the cut benches.
	for side in [-1, 1]:
		var face := Vector3(side * 7, 0, -6.38)
		for tier in 3:
			for i in 5:
				var centre := face + Vector3((i - 2) * 1.63, 0.58 + tier * 1.15, -tier * 1.13)
				var depth := 4.82 - tier * 1.18 + 0.33 * sin(i * 3.42 + tier * side)
				if (i * 7 + tier * 5 + side) % 4 == 0:
					var seam := centre + Vector3(0, 0.59, depth * 0.5 - 0.47)
					_gem(seam, 0.47 + 0.23 * sin(i), 0.19, side * 0.24)
					_gem(seam + Vector3.RIGHT * 0.32, 0.38, 0.13, -0.61)
				_art.box(centre, Vector3(1.61, 1.17, depth), SAND.darkened(0.04 * ((i + tier) % 4)), Basis.IDENTITY, 2)
				_art.box(centre + Vector3(0, 0.21, depth * 0.5), Vector3(1.61, 0.14, 0.056), BRICK)
		for tier in 3:
			_art.solid(face + Vector3(0, 0.56 + tier * 1.15, -tier * 1.13), Vector3(8.14, 1.16, 4.82 - tier * 1.18))
		_scatter(Vector3(side * 7.44, 0, 0.81), Vector2(4.6, 5.97), BRICK, 64)
		_scatter(Vector3(side * 6.18, 0, 4.47), Vector2(3.04, 3.31), TEAL)
	# The timber gallery stops where the broken run of rails begins.
	for x in [-6.66, -3.66]:
		_art.box(Vector3(x, 1.55, -3.82), Vector3(0.28, 3.12, 0.37), OAK)
		_art.solid(Vector3(x, 1.55, -3.82), Vector3(0.3, 3.12, 0.39))
		for y in [0.27, 2.63]:
			_art.box(Vector3(x, y, -3.82), Vector3(0.37, 0.22, 0.43), SLATE)
	_art.box(Vector3(-5.16, 3.08, -3.82), Vector3(3.83, 0.32, 0.48), CEDAR)
	_art.box(Vector3(-5.16, 2.69, -3.82), Vector3(0.44, 0.51, 0.43), GOLD)
	_cluster(Vector3(-6.43, 3.46, -8.61), 4.45)
	_cluster(Vector3(8.17, 3.46, -8.61), 2.4)
	_cluster(Vector3(-7.3, 0, 0.36), 3.7)
	_cluster(Vector3(9.45, 0, 3.14), 2.32)
	_hoist(Vector3(5.34, 0, -1.2), raised)
	_derailed_cart(Vector3(-5.14, 0, 3.28))


func _gem(at: Vector3, height: float, radius: float, turn: float) -> void:
	var axis := Basis(Vector3.BACK, turn)
	_frustum(at, radius * 0.81, radius, height * 0.72, GLASS.darkened(0.12), 6, axis)
	_frustum(at + axis.y * height * 0.72, radius, 0.0, height * 0.28, Color("a3fff4"), 6, axis)


func _cluster(at: Vector3, size: float) -> void:
	_gem(at, size, size * 0.21, 0.04)
	for side in [-1, 1]:
		_gem(at + Vector3(side * size * 0.21, -0.14, 0.6), size * 0.74, size * 0.16, -side * 0.52)
		_gem(at + Vector3(side * size * 0.084, -0.1, 1.02), size * 0.46, size * 0.13, -side * 0.34)
	if at.y == 0:
		_art.solid(at + Vector3(0, size * 0.26, 0.4), Vector3(size * 0.93, size * 0.62, 1.82))


func _hoist(at: Vector3, raised: bool) -> void:
	_art.solid(at + Vector3.UP * 0.75, Vector3(1.41, 1.66, 2.12))
	for side in [-1, 1]:
		_beam(at + Vector3(0, 0, side), at + Vector3.UP * 4.52, 0.33, OAK)
		_art.box(at + Vector3(0, 0.24, side), Vector3(1.2, 0.55, 0.64), SLATE)
	var peak := at + Vector3(3.59, 4.93, 0)
	_beam(at + Vector3(-1.06, 4.32, 0), peak, 0.33, CEDAR)
	_beam(at + Vector3.UP * 1.98, peak - Vector3.RIGHT * 0.58, 0.29, OAK)
	var hub := at + Vector3(0, 1.34, 0.94)
	for i in 10:
		var turn := Basis(Vector3.BACK, TAU * i / 10)
		_art.box(hub + turn.y * 0.89, Vector3(0.59, 0.13, 0.2), COPPER, turn)
		_art.box(hub + turn.y * 0.47, Vector3(0.08, 0.96, 0.1), CEDAR, turn)
	_art.oval(hub, Vector3(0.41, 0.41, 0.56), GOLD)
	_art.oval(peak, Vector3(0.54, 0.53, 0.47), SLATE)
	var hook := peak - Vector3.UP * (0.82 if raised else 2.95)
	_beam(peak, hook, 0.076, PALE)
	var pallet := hook - Vector3.UP * 1.76
	_art.box(pallet, Vector3(1.94, 0.21, 1.26), OAK)
	for side in [-1, 1]:
		_beam(hook, pallet + Vector3(side * 0.9, 0, 0), 0.068, PALE)
	if not raised:
		_gem(pallet + Vector3.UP * 0.1, 1.29, 0.54, 0.0)
		_art.solid(pallet + Vector3.UP * 0.32, Vector3(1.91, 0.94, 1.24))


func _derailed_cart(at: Vector3) -> void:
	for n in 14:
		_art.box(at + Vector3(0, 0.026, n * 0.8 - 6.34), Vector3(2.16, 0.12, 0.24), OAK)
	for x in [-0.62, 0.62]:
		_art.box(at + Vector3(x, 0.11, -1.2), Vector3(0.12, 0.15, 10.81), SLATE)
	var wagon := Cart.instantiate() as Node3D
	wagon.position = at + Vector3(0.28, 0.69, 0)
	wagon.basis = (Basis(Vector3.BACK, -0.58) * Basis(Vector3.UP, 1.27)).scaled(Vector3.ONE * 0.93)
	_art.site.add_child(wagon)
	_art.solid(at + Vector3(0.24, 0.62, 0), Vector3(1.95, 1.36, 1.95))
	for n in 4:
		var wheel := at + Vector3(-0.46, 0.64, n * 1.12 - 0.56) if n < 2 else at + Vector3(1.58, 0, n * 0.82 - 0.94)
		var axis := Basis(Vector3.BACK, 0.95) if n < 2 else Basis.IDENTITY
		_frustum(wheel, 0.37, 0.37, 0.16, SLATE, 10, axis)
		_frustum(wheel + axis.y * 0.16, 0.12, 0.12, 0.09, COPPER, 8, axis)
