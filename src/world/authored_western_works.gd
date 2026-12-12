extends RefCounted
## The timber, fired tiles and missing run of flume form a visual trail.
## Site coordinates are relative to the centre of the graded road pad.

const Art := preload("res://src/world/authored_settlement_art.gd")
const OAK := Color("63402d")
const BARK := Color("7d482e")
const HEARTWOOD := Color("dfaa61")
const CLAY := Color("c7653d")
const TILE := Color("2389aa")
const LIMESTONE := Color("c8b897")
const ASHLAR := Color("8c8777")
const IRON := Color("454149")
const IVY := Color("54733b")
const AQUA := Color("48b5c1")
const FOAM := Color("c3f6e4")
const CONTACTS := {
	"mosslight": Vector3(2.8, 0, -3.1), "hewn_pine": Vector3(4.1, 0, -1.25), "rainvault": Vector3(4, 0, -1),
}


static func build(id: String, art: Art, changed: bool, motion: float) -> Vector3:
	match id:
		"mosslight": return _kilns(art, changed, motion)
		"hewn_pine": return _camp(art, changed, motion)
		"rainvault": return _aqueduct(art, changed, motion)
	return Vector3.INF


static func _grove(art: Art, trees: Array, beds: Array) -> void:
	var trunks: Array[Transform3D] = []
	var shrubs: Array[Transform3D] = []
	for i in trees.size():
		var tree: Vector2 = trees[i]
		var size := 1.25 + (i % 4) * 0.21
		var basis := Basis(Vector3.UP, i * 2.1).scaled_local(Vector3.ONE * size)
		trunks.append(Transform3D(basis, Vector3(tree.x, 0, tree.y)))
	for i in beds.size():
		var bed: Vector2 = beds[i]
		var root := Vector3(bed.x, 0, bed.y)
		var basis := Basis(Vector3.UP, i * 1.4).scaled_local(Vector3.ONE * 0.9)
		shrubs.append(Transform3D(basis, root))
		for n in 11:
			var foot := root + Vector3(sin(n * 2.4), 0, cos(n * 2.4)) * (0.28 + 0.08 * n)
			var height := 0.28 + 0.16 * sin(n * 2.7)
			var leaf := Basis(Vector3.UP, n * 1.92) * Basis(Vector3.BACK, sin(i + n) * 0.5)
			art.oval(foot + Vector3.UP * height * 0.5, Vector3(0.35, height * 1.45, 0.45), IVY, leaf)
			art.oval(foot + Vector3.UP * 0.08, Vector3(0.65, 0.23, 0.36), IVY.darkened(0.15), leaf)
			var colour := Color("efc559") if (i + n) % 3 else Color("f6eee1")
			art.oval(foot + Vector3.UP * (height + 0.055), Vector3(0.16, 0.16, 0.16), colour)
	art.foliage("Larches", "Tree_4_A_Color1.gltf", trunks)
	art.foliage("Understory", "Bush_1_A_Color1.gltf", shrubs)


static func _kilns(art: Art, changed: bool, motion: float) -> Vector3:
	_grove(art, [Vector2(-13, 0), Vector2(-11, 4), Vector2(-3, -13), Vector2(0, -12),
		Vector2(5, -11), Vector2(10, -8), Vector2(13, -1), Vector2(12, 4)],
		[Vector2(-9, -1), Vector2(-7, 3), Vector2(-2, 7), Vector2(5, -7), Vector2(10, -2)])
	_kiln(art, Vector3(2.2, 0, -5.7), 1.0, changed, motion)
	_kiln(art, Vector3(6.9, 0, -3.8), 0.82, changed, motion)
	_drying_rack(art, Vector3(-3.5, 0, -9.6), false)
	_drying_rack(art, Vector3(7.7, 0, 1.4), true)
	art.awning(Vector3(-6.4, 0, 0.42), 3.85, 1.67, TILE, OAK)
	art.solid(Vector3(-6.4, 0.39, 0.9), Vector3(3.5, 0.78, 1.5))
	art.box(Vector3(-6.4, 0.4, 0.9), Vector3(3.6, 0.8, 1.51), BARK)
	art.box(Vector3(-6.4, 0.84, 0.9), Vector3(3.72, 0.11, 1.60), HEARTWOOD)
	for i in 7:
		_pot(art, Vector3(-7.9 + i * 0.50, 0.88, 1.34 + 0.14 * sin(i * 2.1)),
			0.74 + (i % 3) * 0.17, TILE if i % 2 == 1 else CLAY)
	for i in 3:
		var at := Vector3(-1.8 + i * 1.33, 0, 5.6)
		if changed:
			_pallet(art, at, true)
		else:
			_pot(art, at, 1.6, CLAY.lightened(0.09 * i))
			art.solid(at + Vector3.UP * 0.45, Vector3(0.78, 0.9, 0.78))
	if changed:
		_pallet(art, Vector3(4.9, 0, -1.7), true)
	else:
		art.prop(Vector3(4.9, 0, -1.7), "Barrel.gltf", -0.34, 0.8)
		art.solid(Vector3(4.9, 0.55, -1.7), Vector3(0.75, 1.1, 0.75))
	return CONTACTS.mosslight


static func _kiln(art: Art, base: Vector3, size: float, changed: bool, motion: float) -> void:
	# Staggered rings taper to an open firing chimney.
	var courses := [2.05, 1.99, 1.98, 1.92, 1.84, 1.75, 1.61, 1.43, 1.21, 0.98, 0.71, 0.57, 0.56, 0.69]
	var face := Basis(Vector3.UP, -0.62)
	for row in courses.size():
		var radius: float = courses[row]
		var count := maxi(8, roundi(radius * 9.0))
		for n in count:
			var turn := face * Basis(Vector3.UP, (n + (row % 2) * 0.5) * TAU / count)
			var at := base + turn * Vector3(0, row * 0.34 + 0.12, radius - 0.21) * size
			var colour := CLAY.lightened(0.09 * sin(n * 1.85 + row * 2.23))
			if row in [0, 13]: colour = ASHLAR
			if row in [5, 9]: colour = TILE if n % 3 else LIMESTONE
			var width := 2 * radius * tan(PI / count)
			art.box(at, Vector3(width, 0.334, 0.42) * size, colour, turn, 2)
	art.oval(base + Vector3.UP * 1.47 * size, Vector3(3.72, 3.8, 3.72) * size, Color("763e30"))
	art.oval(base + Vector3.UP * 4.38 * size, Vector3(0.87, 0.09, 0.87) * size, Color("362929"))
	var body := CylinderShape3D.new()
	body.radius = 1.98 * size
	body.height = 3.15 * size
	var shape := CollisionShape3D.new()
	shape.shape = body
	shape.position = base + Vector3.UP * 1.5 * size
	art.collision.add_child(shape)
	var door := base + face.z * 2.01 * size
	art.box(door + Vector3.UP * 0.47 * size, Vector3(1.25, 0.94, 0.31) * size, IRON, face)
	art.oval(door + Vector3.UP * 0.89 * size, Vector3(1.31, 1.2, 0.49) * size, IRON, face)
	for side in [-1, 1]:
		art.box(door + face * Vector3(side * 0.71, 0.45, 0) * size,
			Vector3(0.3, 0.96, 0.59) * size, LIMESTONE, face, 1)
	for i in 9:
		var basis := face * Basis(Vector3.BACK, (i - 4) * PI / 9.0)
		art.box(door + (Vector3.UP * 0.9 + basis.y * 0.72) * size,
			Vector3(0.29, 0.33, 0.57) * size, LIMESTONE, basis, 1)
	if changed: return
	for i in 5:
		var ember := door + face * Vector3((i - 2) * 0.19, 0.46, 0.24) * size
		art.oval(ember, Vector3(0.32, 0.89 + 0.52 * sin(i * 1.6), 0.29) * size, Color("f95619"))
		art.oval(ember + face.z * 0.13 * size, Vector3(0.19, 0.5, 0.19) * size, Color("ffda6a"))
	var light := OmniLight3D.new()
	light.position = door + face * Vector3(0, 0.81, 0.74) * size
	light.light_color = Color("ff8934")
	light.omni_range = 3.5 * size
	light.light_energy = 1.46
	art.site.add_child(light)
	if motion > 0.0:
		var smoke := CPUParticles3D.new()
		smoke.position = base + Vector3.UP * 4.65 * size
		smoke.local_coords = true
		smoke.amount = 9
		smoke.lifetime = 2.3
		smoke.preprocess = 2.3
		smoke.speed_scale = motion
		smoke.direction = Vector3.UP
		smoke.spread = 13
		smoke.gravity = Vector3(0.7, 0, -0.2)
		smoke.initial_velocity_min = 1.23
		smoke.initial_velocity_max = 1.45
		smoke.color_ramp = Gradient.new()
		smoke.color_ramp.colors = PackedColorArray([Color("96877ca0"), Color("e7d9cb00")])
		smoke.scale_amount_min = 0.51
		smoke.scale_amount_max = 0.95
		var puff := SphereMesh.new()
		puff.radial_segments = 6
		puff.rings = 2
		var mist := StandardMaterial3D.new()
		mist.vertex_color_use_as_albedo = true
		mist.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		puff.material = mist
		smoke.mesh = puff
		smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		art.site.add_child(smoke)


static func _pot(art: Art, at: Vector3, size: float, colour: Color) -> void:
	art.oval(at + Vector3.UP * 0.32 * size, Vector3(0.57, 0.72, 0.57) * size, colour)
	art.oval(at + Vector3.UP * 0.60 * size, Vector3(0.36, 0.11, 0.36) * size, LIMESTONE)
	art.oval(at + Vector3.UP * 0.64 * size, Vector3(0.25, 0.06, 0.25) * size, IRON)


static func _drying_rack(art: Art, at: Vector3, glazed: bool) -> void:
	art.solid(at + Vector3.UP * 1.1, Vector3(3.6, 2.2, 0.83))
	for side in [-1, 1]:
		art.box(at + Vector3(side * 1.75, 1.09, 0), Vector3(0.13, 2.28, 0.83), OAK)
	for row in 4:
		var shelf := at + Vector3.UP * (0.26 + row * 0.49)
		art.box(shelf, Vector3(3.65, 0.11, 0.91), BARK)
		for n in 8:
			var tint := TILE if glazed else CLAY
			art.box(shelf + Vector3((n - 3.5) * 0.40, 0.24, 0.14), Vector3(0.36, 0.41, 0.09),
				tint.lightened((row + n) % 3 * 0.13), Basis(Vector3.RIGHT, -0.43), 2)
	art.pitch_roof(at + Vector3.UP * 2.22, 3.98, 1.5, 0.39, Color("486249"))


static func _pallet(art: Art, at: Vector3, tile: bool) -> void:
	var width := 1.1 if tile else 3.6
	art.solid(at + Vector3.UP * 0.48, Vector3(width, 0.96, 1.06))
	for row in 5:
		for n in 3:
			var point := at + Vector3(0, 0.12 + row * 0.2, (n - 1) * 0.36)
			var colour := TILE if tile else HEARTWOOD
			art.box(point, Vector3(width, 0.18, 0.35), colour.lightened((n + row) % 2 * 0.13))
	for side in [-1, 1]:
		art.box(at + Vector3(side * width * 0.32, 0.51, 0), Vector3(0.075, 1.05, 1.12), OAK)


static func _camp(art: Art, changed: bool, motion: float) -> Vector3:
	_grove(art, [Vector2(-12, -6), Vector2(-10, -9), Vector2(-6, -12), Vector2(-13, 3),
		Vector2(4, -12), Vector2(8, -11), Vector2(12, -6), Vector2(12, 2), Vector2(11, 7)],
		[Vector2(-4, -6), Vector2(-9, -1), Vector2(-10, 5), Vector2(-4, 7),
		Vector2(4, -9), Vector2(10, -2), Vector2(8, 6)])
	var lodge := Vector3(7.35, 0, -5.6)
	var turn := Basis(Vector3.UP, -0.22)
	var pine := Color("386256")
	art.house(lodge, Vector3(5.9, 3.67, 4.8), "barn", [Color("c29364"), OAK, pine, HEARTWOOD], -0.22)
	var stack := lodge + turn * Vector3(1.65, 4.68, -0.7)
	art.box(stack, Vector3(0.89, 3.0, 0.84), ASHLAR, turn, 1)
	art.box(stack + Vector3.UP * 1.51, Vector3(1.05, 0.27, 1.08), CLAY, turn)
	for side in [-1, 1]:
		var post := lodge + turn * Vector3(side * 2.1, 1.17, 3.66)
		art.box(post, Vector3(0.20, 2.38, 0.20), OAK, turn)
		art.solid(post, Vector3(0.20, 2.38, 0.20), turn)
		art.box(post + Vector3.UP * 0.94, Vector3(0.25, 0.13, 0.25), HEARTWOOD, turn)
	art.box(lodge + turn * Vector3(0, 2.48, 3.2), Vector3(5.6, 0.2, 1.98),
		pine, turn * Basis(Vector3.RIGHT, 0.22))
	var sawyer: Vector3 = CONTACTS.hewn_pine
	var bren := Art.resident(art.site, sawyer, "Bren", "Barbarian", -0.87)
	var idle := bren.get_node("Routine") as AnimationPlayer
	idle.active = true
	idle.advance(0.08)
	idle.speed_scale = motion
	_saw(art, Vector3(-6.32, 0, -3.52), motion)
	_log_sled(art, Vector3(-6, 0, 2.4))
	if changed:
		_pallet(art, Vector3(6.48, 0, 1.22), false)
		_pallet(art, Vector3(6.74, 0, 2.79), false)
	else:
		_log_sled(art, Vector3(6.72, 0, 2.2))
	for i in 42:
		var chip := Vector3(-5.58 + 1.82 * sin(i * 1.37), 0.026, -0.7 + 0.91 * cos(i * 2.27))
		art.box(chip, Vector3(0.22, 0.045, 0.08), HEARTWOOD, Basis(Vector3.UP, i * 1.3))
	return sawyer


static func _log_sled(art: Art, at: Vector3) -> void:
	for side in [-1, 1]:
		art.box(at + Vector3(side * 0.65, 0.12, 0), Vector3(0.24, 0.26, 4.32), OAK)
		art.box(at + Vector3(0, 0.30, side * 1.16), Vector3(2.12, 0.18, 0.24), HEARTWOOD)
		for end in [-1, 1]:
			art.box(at + Vector3(end * 1.03, 0.68, side * 1.16), Vector3(0.15, 1.34, 0.19), OAK)
	art.solid(at + Vector3.UP * 0.72, Vector3(2.12, 1.44, 4.1))
	for row in 3:
		for n in (3 - row):
			var log_base := at + Vector3((n - 1 + row * 0.5) * 0.625, 0.69 + row * 0.55, 0)
			var length := 3.94 + 0.21 * sin(n * 5 + row * 2)
			for segment in 3:
				var angle := Basis(Vector3.BACK, PI / 3.0 * segment)
				art.box(log_base, Vector3(0.36, 0.58, length), BARK, angle)
				for end in [-1, 1]:
					var ring: Vector3 = log_base + Vector3.BACK * end * length * 0.5
					art.box(ring, Vector3(0.28, 0.47, 0.02), HEARTWOOD, angle)
					art.box(ring, Vector3(0.15, 0.24, 0.03), Color("b87545"), angle)


static func _saw(art: Art, at: Vector3, motion: float) -> void:
	art.solid(at + Vector3.UP * 1.78, Vector3(5.92, 3.58, 1.95))
	for side in [-1, 1]:
		var post := at + Vector3(2.56 * side, 1.42, 0)
		art.box(post, Vector3(0.43, 2.94, 0.47), OAK)
		art.box(post + Vector3.UP * 1.27, Vector3(0.57, 0.18, 0.59), CLAY)
		art.box(post + Vector3(0, -1, 0), Vector3(0.81, 0.88, 1.93), ASHLAR, Basis.IDENTITY, 1)
	art.box(at + Vector3(0, 2.3, -0.55), Vector3(5.75, 0.37, 0.66), OAK)
	var wheel := Node3D.new()
	wheel.position = at + Vector3.UP * 2.29
	art.site.add_child(wheel)
	var mill := Art.new(wheel)
	for i in 24:
		var radial := Basis(Vector3.BACK, TAU * i / 24.0)
		mill.box(radial.y * 1.77, Vector3(0.51, 0.28, 0.51), OAK, radial)
		mill.box(radial.y * 1.99, Vector3(0.23, 0.31, 0.58), ASHLAR, radial)
		mill.box(radial.y * 1.69 + Vector3.BACK * 0.27, Vector3(0.46, 0.10, 0.08), HEARTWOOD, radial)
		if i % 3 == 0:
			mill.box(radial.y * 0.94, Vector3(0.21, 1.65, 0.27), BARK, radial)
			mill.oval(radial.y * 1.74 + Vector3.BACK * 0.31, Vector3.ONE * 0.17, IRON)
	mill.box(Vector3.ZERO, Vector3(0.64, 0.64, 1.26), IRON)
	mill.oval(Vector3.BACK * 0.63, Vector3(0.47, 0.47, 0.17), HEARTWOOD)
	mill.finish()
	if motion > 0.0:
		var spin := wheel.create_tween().set_loops()
		spin.tween_property(wheel, "rotation:z", TAU, 8.0 / motion).from(0.0)
	art.box(at + Vector3(0, 0.74, 1.03), Vector3(5.8, 0.29, 0.79), BARK)
	for side in [-1, 1]:
		art.box(at + Vector3(side * 1.81, 0.36, 1.03), Vector3(0.34, 0.75, 0.61), OAK)
	art.box(at + Vector3(0.66, 1.04, 1.03), Vector3(4.13, 0.28, 0.41), HEARTWOOD)


static func _aqueduct(art: Art, changed: bool, motion: float) -> Vector3:
	_grove(art, [Vector2(-11, -9), Vector2(-8, -11), Vector2(6, -12), Vector2(11, -9),
		Vector2(13, 5)], [Vector2(-12, -2), Vector2(-7, -4), Vector2(-5, -2),
		Vector2(-7, 3), Vector2(8, 1), Vector2(11, -2), Vector2(6, 5)])
	for x in [-11.4, -3.8, 3.8, 11.4]:
		var footing := Vector3(x, 0, -4.86)
		art.solid(footing + Vector3.UP * 1.56, Vector3(2.0, 3.15, 2.46))
		for row in 6:
			var width := 1.55 if row in [1, 2, 3, 4] else 2.06
			art.box(footing + Vector3.UP * (row * 0.41 + 0.17), Vector3(width, 0.40, width + 0.43),
				ASHLAR.lightened(row % 2 * 0.11), Basis.IDENTITY, 1)
		art.box(footing + Vector3.UP * 4.1, Vector3(1.54, 3.52, 1.76), ASHLAR, Basis.IDENTITY, 1)
		art.box(footing + Vector3(0, 1.21, 1.03), Vector3(0.62, 0.62, 0.13),
			TILE, Basis(Vector3.BACK, 0.25 * PI), 2)
		if absf(x) > 10:
			art.box(footing + Vector3.UP * 5.91, Vector3(1.71, 0.59, 2.32), ASHLAR, Basis.IDENTITY, 1)
			art.box(footing + Vector3.UP * 6.32, Vector3(0.82, 0.66, 2.29), LIMESTONE, Basis.IDENTITY, 2)
		for side in [-1, 1]:
			_ivy(art, footing + Vector3(side * 0.64, 5.91, 1.11), 8 if side == 1 else 15)
	for x in [-7.6, 0.0, 7.6]:
		var spring := Vector3(x, 2.39, -4.86)
		for i in 17:
			if x > 0 and not changed and i in [7, 8, 9, 10, 11, 12]: continue
			var radial := Basis(Vector3.BACK, (i - 8) * PI / 17)
			var repaired: bool = x > 0 and i in [8, 9, 10, 11, 12]
			var tint := TILE if repaired else LIMESTONE.darkened((i % 3) * 0.045)
			art.box(spring + radial.y * 3.08, Vector3(0.62, 0.66, 2.14), tint, radial, 2)
			if abs(i - 8) > 2 or (x > 0 and not changed):
				var ledge := spring + radial.y * 3.25
				var height := 5.8 - ledge.y
				art.box(ledge + Vector3.UP * height * 0.5, Vector3(0.63, height, 1.73),
					ASHLAR, Basis.IDENTITY, 1)
		for n in 8:
			var section := spring + Vector3((n - 3.5) * 0.95, 3.52, 0)
			if x > 0 and n in [1, 2, 3, 4] and not changed: continue
			art.box(section, Vector3(0.943, 0.54, 2.18), ASHLAR, Basis.IDENTITY, 1)
			for side in [-1, 1]:
				if changed and side == 1 and x > 0 and n in [2, 3]: continue
				var lip := section + Vector3(0, 0.46, side * 0.93)
				art.box(lip, Vector3(0.95, 0.42, 0.40), LIMESTONE, Basis.IDENTITY, 2)
				if n in [1, 2, 6] and x != 7.6:
					art.oval(lip + Vector3.UP * 0.2, Vector3(1.25, 0.36, 0.58), IVY)
			if changed: art.box(section + Vector3.UP * 0.34, Vector3(0.95, 0.14, 1.53), AQUA)
		if x <= 0:
			_ivy(art, spring + Vector3(-1.76, 4.09, 1.14), 8)
			_ivy(art, spring + Vector3(1.54, 4.09, 1.14), 5)
	# Raised collecting cistern above the first pier feeds the restored channel.
	var well := Vector3(-11.4, 6.18, -4.86)
	for n in 12:
		var angle := Basis(Vector3.UP, TAU * n / 12.0)
		var segment := well + angle.z * 1.19
		art.box(segment + Vector3.UP * 0.57, Vector3(0.74, 1.22, 0.37), ASHLAR, angle, 1)
		art.box(segment + Vector3.UP * 1.18, Vector3(0.81, 0.28, 0.49), LIMESTONE, angle, 2)
		art.box(segment + Vector3.UP * 0.33, Vector3(0.80, 0.17, 0.49), TILE, angle, 2)
	art.oval(well + Vector3.UP * 0.94, Vector3(2.38, 0.19, 2.38), AQUA)
	for i in 6:
		var fragment := Vector3(-9.2 + sin(i * 4.1), 0.085, 1.3 - i * 0.6)
		art.box(fragment, Vector3(0.71, 0.42, 0.75), ASHLAR, Basis(Vector3.UP, i * 1.4), 1)
		art.oval(fragment + Vector3.UP * 0.23, Vector3(0.43, 0.14, 0.54), IVY)
	var pool := Vector3(6.55, 0, -1.38)
	art.solid(pool + Vector3.UP * 0.36, Vector3(3.63, 0.73, 3.49))
	for i in 16:
		var turn := Basis(Vector3.UP, TAU * i / 16.0)
		art.box(pool + turn.z * 1.68 + Vector3.UP * 0.33, Vector3(0.74, 0.79, 0.41), ASHLAR, turn, 1)
		art.box(pool + turn.z * 1.68 + Vector3.UP * 0.73, Vector3(0.79, 0.14, 0.47), LIMESTONE, turn, 2)
	if changed:
		_spillway(art, pool, motion)
	else:
		for i in 6:
			var stone := pool + Vector3(cos(i * 2.4) * 0.82, 0.38, sin(i * 2.4) * 0.82)
			art.box(stone, Vector3(0.66, 0.75, 1.04), LIMESTONE, Basis(Vector3(1, 2, 3).normalized(), i * 0.64), 1)
	return CONTACTS.rainvault


static func _ivy(art: Art, at: Vector3, count: int) -> void:
	for i in count:
		var leaf := at + Vector3(0.21 * sin(i * 1.9), -0.2 * i, 0.067 * sin(i * 2.1))
		var scale_factor := 1.0 - float(i) / count * 0.56
		art.oval(leaf, Vector3(0.74, 0.54, 0.47) * scale_factor, IVY.lightened(0.096 * (i % 3)))


static func _spillway(art: Art, pool: Vector3, motion: float) -> void:
	art.oval(pool + Vector3.UP * 0.57, Vector3(3.63, 0.32, 3.63), AQUA)
	var spout := pool + Vector3(0, 5.94, -1.63)
	art.box(spout, Vector3(1.68, 0.48, 2.38), TILE, Basis.IDENTITY, 2)
	for side in [-1, 1]:
		art.box(spout + Vector3(side * 0.76, 0.33, 0), Vector3(0.20, 0.53, 2.31), LIMESTONE, Basis.IDENTITY, 1)
		art.box(spout + Vector3(side * 0.69, -0.86, -0.29), Vector3(0.26, 0.32, 2.54), HEARTWOOD,
			Basis(Vector3.RIGHT, -0.62))
	art.box(spout + Vector3.UP * 0.30, Vector3(1.29, 0.16, 2.62), AQUA)
	var sheet := MultiMesh.new()
	sheet.mesh = BoxMesh.new()
	sheet.transform_format = MultiMesh.TRANSFORM_3D
	sheet.use_colors = true
	sheet.instance_count = 7
	var stream := MultiMeshInstance3D.new()
	var water := StandardMaterial3D.new()
	water.vertex_color_use_as_albedo = true
	water.roughness = 0.22
	stream.multimesh = sheet
	stream.material_override = water
	stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	art.site.add_child(stream)
	var bead := BoxMesh.new()
	bead.size = Vector3(0.075, 0.64, 0.088)
	var glint := StandardMaterial3D.new()
	glint.albedo_color = FOAM
	bead.material = glint
	for i in 7:
		var fall := pool + Vector3((i - 3) * 0.18, 3.47, -0.31 + 0.055 * sin(i * 1.22))
		var ripple := Basis(Vector3.RIGHT, 0.054)
		var ribbon := Vector3(0.195, 5.56, 0.19)
		sheet.set_instance_transform(i, Transform3D(ripple.scaled_local(ribbon), fall))
		sheet.set_instance_color(i, AQUA.lightened(i % 3 * 0.15))
		art.oval(fall - Vector3.UP * 2.66, Vector3(0.50, 0.49, 0.77), FOAM)
		if motion <= 0: continue
		var streak := MeshInstance3D.new()
		streak.mesh = bead
		art.site.add_child(streak)
		var start := fall + Vector3(0, 2.43, -0.04)
		var end := fall + Vector3(0, -2.34, 0.28)
		streak.position = start
		var drop := streak.create_tween().set_loops()
		var duration := (1.23 + 0.13 * sin(i * 3.7)) / motion
		drop.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		drop.tween_property(streak, "position", end, duration).from(start)
		drop.custom_step(i * 0.18 / motion)
