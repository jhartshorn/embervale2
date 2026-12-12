extends RefCounted
## The abbey's red apple appears on the press, in the carved window and on
## the graft. Keep both sides of the cloister open from the orchard lane.
const Art := preload("res://src/world/authored_settlement_art.gd")
const EAST := Vector3(4.35, 0, 0)
const WEST := Vector3(-4.35, 0, 0)
const OAK := Color("6d422d")
const HONEY := Color("d79349")
const IRON := Color("373539")
const RED := Color("d63929")
const MOSS := Color("6c932f")
const DARK := Color("34552f")
const STONE := Color("887d6c")
const TRIM := Color("ad966c")
const GOLD := Color("ffbe43")
const LEAF := Color("99b13a")
const CONTACTS := {"thornapple": Vector3(0.1, 0, -3.96), "orra": WEST, "orra_east": EAST}


static func build(id: String, art: Art, changed: bool, _motion: float) -> Vector3:
	if id == "orra":
		_cloister(art)
		return WEST
	_press(art, changed)
	return CONTACTS.thornapple


static func _apple(art: Art, at: Vector3, size: float, tint: Color) -> void:
	art.oval(at, Vector3(size, size * 0.94, size), tint)
	art.oval(at + Vector3(0.17, 0.43, 0) * size, Vector3(0.73, 0.28, 0.31) * size, DARK, Basis(Vector3.BACK, 0.63))


static func _tree(art: Art, at: Vector3, size: float, seed: int) -> void:
	var limb := Vector3(0.41, 2.55, 0.42) * size
	art.box(at + Vector3.UP * limb.y * 0.45, limb, OAK)
	art.solid(at + Vector3.UP * limb.y * 0.45, limb)
	for n in 6:
		var yaw := n * TAU / 6 + 1.42 * seed
		var radial := Vector3(cos(yaw), 0, sin(yaw))
		var turn := Basis(Vector3.UP, -yaw) * Basis(Vector3.FORWARD, 0.9)
		art.box(at + (radial * 0.57 + Vector3.UP * 1.74) * size, Vector3(0.22, 1.8, 0.24) * size, OAK, turn)
		var head := at + (radial * 1.03 + Vector3.UP * (2.49 + 0.32 * sin(yaw * 2))) * size
		art.oval(head, Vector3(2.37, 1.9, 2.14) * size, MOSS.lerp(DARK, (n % 3) * 0.23))
		for k in 3:
			var offset := radial.rotated(Vector3.UP, (k - 1.0) * 0.67) * 1.01
			_apple(art, head + (offset + Vector3.UP * (0.28 * sin(n * 5 + k * 2.1))) * size,
				0.35 * size, RED if (n + k) % 4 else Color("f07a20"))
	art.oval(at + Vector3.UP * 3.29 * size, Vector3(2.91, 1.79, 2.9) * size, LEAF)


static func _garden(art: Art, at: Vector3, length: float, tint: Color) -> void:
	for n in ceili(length * 4):
		var stem := at + Vector3(n * 0.25, 0, 0.31 * sin(n * 1.86))
		var height := 0.38 + 0.19 * sin(n * 2.3)
		art.oval(stem + Vector3.UP * 0.12, Vector3(0.49, height, 0.45), MOSS if n % 3 else DARK)
		art.oval(stem + Vector3.UP * (height * 0.5 + 0.15), Vector3(0.24, 0.17, 0.24), tint if n % 3 else TRIM)


static func _crate(art: Art, at: Vector3, full: bool) -> void:
	for side in [-1, 1]:
		for n in 3:
			art.box(at + Vector3(0, n * 0.18 + 0.09, 0.45 * side), Vector3(1.25, 0.15, 0.08), HONEY)
			art.box(at + Vector3(0.6 * side, n * 0.18 + 0.09, 0), Vector3(0.08, 0.15, 0.88), OAK)
		for end in [-1, 1]:
			art.box(at + Vector3(0.53 * end, 0.28, 0.37 * side), Vector3(0.11, 0.58, 0.09), OAK)
	art.box(at + Vector3.UP * 0.08, Vector3(1.15, 0.11, 0.85), OAK)
	art.solid(at + Vector3.UP * 0.24, Vector3(1.21, 0.5, 0.93))
	if full:
		for n in 12:
			_apple(art, at + Vector3((n % 4 - 1.5) * 0.25, 0.51 + sin(n * 3.7) * 0.07,
				(floorf(n / 4.0) - 1) * 0.25), 0.29, RED if n % 4 else GOLD)


static func _press(art: Art, changed: bool) -> void:
	var palette := [Color("efc586"), OAK, Color("b84a2c"), Color("43705a")]
	art.house(Vector3(-6.3, 0, -8.3), Vector3(6.6, 3.0, 5.25), "barn", palette, 0.19)
	art.awning(Vector3(-5.7, 0, -5.03), 5.0, 1.9, RED, OAK)
	for n in 3: _crate(art, Vector3(-7.17 + 1.4 * n, 0, -4.77), true)
	art.prop(Vector3(-2.85, 0, -5.23), "Barrel.gltf", 0.7)
	art.prop(Vector3(-2.17, 0, -6.21), "Barrel.gltf", 1.21)
	for foot in [Vector3(-11.9, 0, -7.8), Vector3(-1.1, 0, -10), Vector3(3.4, 0, -11.3),
			Vector3(7.3, 0, -5.7), Vector3(11.3, 0, -2.2), Vector3(10.3, 0, -8.6), Vector3(-10, 0, 6)]:
		_tree(art, foot, 1.12 + 0.13 * sin(foot.x), roundi(foot.z))
	var press := Vector3(1.3, 0, -6.48)
	art.box(press + Vector3.UP * 0.26, Vector3(3.9, 0.52, 2.64), STONE, Basis.IDENTITY, 1)
	art.solid(press + Vector3.UP, Vector3(3.9, 2, 2.64))
	for x in [-1.55, 1.55]:
		art.box(press + Vector3(x, 1.98, 0), Vector3(0.38, 3.72, 0.46), OAK)
		for h in [0.68, 3.1]:
			art.box(press + Vector3(x, h, 0), Vector3(0.45, 0.22, 0.5), IRON)
	for n in 18:
		var basis := Basis(Vector3.UP, TAU * n / 18.0)
		art.box(press + basis.z * 0.95 + Vector3.UP * 1.23, Vector3(0.30, 1.4, 0.16), HONEY, basis)
		for y in [0.73, 1.68]:
			art.box(press + basis.z * 1.04 + Vector3.UP * y, Vector3(0.38, 0.13, 0.07), IRON, basis)
		_apple(art, press + basis.z * 0.84 + Vector3.UP * 1.86, 0.32, RED)
	art.box(press + Vector3.UP * 3.57, Vector3(4.01, 0.46, 0.71), OAK)
	art.box(press + Vector3.UP * 2.02, Vector3(1.51, 0.17, 1.51), OAK)
	for n in 19:
		art.box(press + Vector3.UP * (2.15 + 0.12 * n), Vector3(0.41, 0.13, 0.41), HONEY, Basis(Vector3.UP, n * 0.46))
	art.box(press + Vector3.UP * 4.24, Vector3(2.6, 0.14, 0.15), OAK, Basis(Vector3.UP, -0.4))
	var basket := Vector3(0.1, 0, -4.59)
	_crate(art, basket, false)
	if not changed:
		art.box(basket + Vector3.UP * 0.8, Vector3(0.1, 1.2, 0.1), OAK)
		for n in 4:
			art.oval(basket + Vector3(0.16 * cos(PI * n), 1.15 + n * 0.12, 0), Vector3(0.62, 0.22, 0.32), LEAF)
	_apple(art, basket + Vector3(0.35, 0.25, 0.1), 0.29, RED)
	_crate(art, Vector3(4.39, 0, -4.95), true)
	_crate(art, Vector3(5.81, 0, -4.85), true)
	_garden(art, Vector3(6.71, 0, -3.35), 4.2, GOLD)
	_garden(art, Vector3(-9.16, 0, 4.4), 4.6, RED)
	art.prop(Vector3(6.8, 0, 4.8), "Prop_Wagon.gltf", 1.87, 0.94)
	for n in 7:
		var foot := Vector3(-6 + n * 2, 0, 5.1 - 0.4 * n)
		art.box(foot + Vector3.UP * 0.55, Vector3(0.14, 1.1, 0.14), OAK)
		if n < 6:
			for h in [0.4, 0.87]:
				art.box(foot + Vector3(1, h, -0.2), Vector3(2.1, 0.13, 0.09), HONEY, Basis(Vector3.UP, 0.197))
	art.solid(Vector3(0, 0.45, 3.9), Vector3(12.25, 0.9, 0.16), Basis(Vector3.UP, 0.197))


static func _arch(art: Art, at: Vector3, radius: float, spring: float, count: int) -> void:
	for i in count:
		var frame := Basis(Vector3.BACK, (i - 8) * PI / 17.0)
		var centre := at + Vector3.UP * spring + frame.y * radius
		var block := Vector3(radius * 0.195, 0.65, 0.9)
		art.box(centre, block, STONE if i % 3 else TRIM, frame, 1)
		art.box(centre - frame.y * 0.33, Vector3(block.x, 0.13, 1.05), TRIM, frame, 1)
		if i % 2 == 0:
			var trail := centre + Vector3.BACK * 0.52
			for j in (2 + i % 5):
				art.oval(trail + Vector3(sin(j * 4.3) * 0.14, 0.29 - 0.21 * j, 0),
					Vector3(0.5 - 0.04 * j, 0.37, 0.33), MOSS if j % 2 else DARK)


static func _cloister(art: Art) -> void:
	# A rose window on the intact east wall. The opposite arcade has fallen.
	for x in [-10, -4, 4, 10]:
		var height := 3.4 if x != -10 else 1.42
		var pier := Vector3(x, 0, -5.8)
		for n in ceili(height / 0.5):
			var width := 1.49 if n == 0 or n == 6 else 1.15
			art.box(pier + Vector3.UP * (n * 0.5 + 0.25), Vector3(width, 0.49, width),
				TRIM if n == 6 else STONE, Basis.IDENTITY, 1)
		art.solid(pier + Vector3.UP * height * 0.5, Vector3(1.32, height, 1.32))
	_arch(art, Vector3(7, 0, -5.8), 3, 3.5, 17)
	_arch(art, Vector3(-7, 0, -5.8), 3, 3.5, 5)
	var rose := Vector3(7, 3.72, -5.8)
	for side in [-1, 1]:
		art.box(rose + Vector3(side * 2.3, 0, 0), Vector3(0.89, 0.22, 0.34), STONE, Basis.IDENTITY, 1)
		var brace := Basis(Vector3.BACK, side * 0.74)
		art.box(rose + brace.y * 2.26, Vector3(0.21, 0.79, 0.33), STONE, brace, 1)
	for i in 24:
		var frame := Basis(Vector3.BACK, TAU * i / 24.0)
		art.box(rose + frame.y * 1.84, Vector3(0.51, 0.22, 0.37), TRIM, frame, 1)
		if i % 3 == 0:
			art.oval(rose + frame.y * 1.03, Vector3(0.54, 1.32, 0.17),
				Color("248786") if i % 2 else Color("b44342"), frame)
			art.box(rose + frame.y * 1.03, Vector3(0.07, 1.56, 0.20), GOLD, frame)
	_apple(art, rose, 0.87, RED)
	for side in [-1, 1]:
		for n in 7:
			var height := 0.45 + 1.93 * pow(absf(cos(n * 0.5)), 2)
			var foot := Vector3(side * 10.0, 0, -4.6 + 1.11 * n)
			var block := Vector3(0.86, height, 1.12)
			art.box(foot + Vector3.UP * height * 0.5, block, STONE, Basis.IDENTITY, 1)
			art.solid(foot + Vector3.UP * height * 0.5, block)
			art.box(foot + Vector3.UP * height, Vector3(1.01, 0.17, 1.19), MOSS)
		for n in 3:
			var base := Vector3(side * (4.35 + n * 3.12), 0, -9.45)
			art.oval(base + Vector3.UP * (3.24 - n * 0.5), Vector3(2.5, 7.1 - n, 2.26), DARK)
			art.solid(base + Vector3.UP, Vector3(1.42, 2, 1.42))
		var bed := Vector3(side * 5.7, 0, 0)
		art.box(bed + Vector3.UP * 0.19, Vector3(2.55, 0.38, 3.2), STONE, Basis.IDENTITY, 1)
		art.solid(bed + Vector3.UP * 0.19, Vector3(2.55, 0.38, 3.2))
		art.box(bed + Vector3.UP * 0.39, Vector3(2.11, 0.13, 2.82), OAK)
		for n in 5:
			art.box(Vector3(side * (2.1 + n * 0.48), 0.01, sin(n * 3.5) * 0.17),
				Vector3(0.37, 0.064, 0.64), TRIM, Basis(Vector3.UP, 0.14 * n), 1)
		_garden(art, bed + Vector3(-1.38, 0, 2.0), 3.2, Color("c66fae"))
		_garden(art, bed + Vector3(-2.0, 0, -3.0), 4.1, GOLD)
	for n in 7:
		var pos := Vector3(-9.21 + 0.61 * n, 0.34, -5.76 + sin(n * 2.12))
		art.box(pos, Vector3(0.85, 0.82, 0.75), STONE, Basis(Vector3(1, 0, 1).normalized(), n * 1.81), 1)
	art.solid(Vector3(-7.2, 0.36, -5.76), Vector3(4.46, 0.75, 1.3))


static func plant(art: Art, result: String) -> void:
	var at := Vector3(5.7 if result == "east" else -5.7, 0.43, 0)
	_tree(art, at, 0.6, 1)
	art.box(at + Vector3(0.27, 0.9, 0), Vector3(0.1, 1.88, 0.1), OAK)
	art.box(at + Vector3(0.08, 1.04, 0), Vector3(0.48, 0.17, 0.36), RED)
