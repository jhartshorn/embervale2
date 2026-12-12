extends RefCounted
## Workshops on the western roads. Ground samples and batches belong to the
## streamed village, so tools and outbuildings follow the same origin shifts.

const Art := preload("res://src/world/authored_settlement_art.gd")
const OAK := Color("633e2b")
const LARCH := Color("b57841")
const SAPWOOD := Color("f6cf84")
const IRON := Color("414049")
const CREAM := Color("f7e3b6")
const MADDER := Color("ad3845")
const TURQUOISE := Color("277979")
const SAFFRON := Color("e9a332")


static func build(id: String, art: Art, floor_at: Callable) -> void:
	match id:
		"briarstead":
			var yard: Vector3 = floor_at.call(Vector2(-6.5, 11.9))
			var resin: Vector3 = floor_at.call(Vector2(4.6, -13.5))
			_timber_yard(art, yard)
			_resin_bench(art, resin)
		"brackenfold":
			var pen: Vector3 = floor_at.call(Vector2(-13.2, -2.4))
			var rack: Vector3 = floor_at.call(Vector2(-13, 2.2))
			_sheepfold(art, pen)
			_dyers(art, rack)
		"windmere":
			var bay: Vector3 = floor_at.call(Vector2(-0.5, -13.2))
			_wheelwright(art, bay)


# A narrow octagonal section keeps the bark faceted, with a pale cut end.
static func _trunk(art: Art, at: Vector3, length: float, radius: float) -> void:
	for n in 8:
		var turn := Basis(Vector3.BACK, n * PI / 4.0)
		var bark := OAK.lightened((n % 3) * 0.03)
		art.box(at + turn.y * (radius * 0.78), Vector3(radius * 0.76, radius * 0.32, length), bark, turn)
	for side in [-1, 1]:
		var face := at + Vector3(0, 0, side * length * 0.5)
		art.oval(face, Vector3(1.78 * radius, 1.78 * radius, 0.08), SAPWOOD)
		art.oval(face + Vector3(0.02, 0, side * 0.035), Vector3(radius, radius, 0.04), LARCH)


static func _timber_yard(art: Art, yard: Vector3) -> void:
	# Ends of the seasoned larches face the downhill approach beside the shed.
	var stack := yard + Vector3(-2.2, 0, 0.48)
	for side in [-1, 1]:
		art.box(stack + Vector3(0, 0.07, side * 1.06), Vector3(2.73, 0.18, 0.21), OAK)
		art.box(stack + Vector3(side * 1.12, 0.4, 0.96), Vector3(0.15, 0.83, 0.15), LARCH)
	for row in 3:
		for n in (3 - row):
			_trunk(art, stack + Vector3((n - 1 + 0.5 * row) * 0.69, 0.5 + row * 0.61, 0),
				3.45 + 0.23 * cos(n + row), 0.35)
	art.solid(stack + Vector3.UP * 0.74, Vector3(2.14, 1.5, 3.41))

	# Two slings on a windlass hold the next trunk clear of the skids.
	var hoist := yard + Vector3(1.51, 0, 0.18)
	for side in [-1, 1]:
		var upright := hoist + Vector3(side * 1.46, 0, 0)
		art.box(upright + Vector3.UP * 1.83, Vector3(0.28, 3.72, 0.30), OAK)
		art.box(upright + Vector3.UP * 0.18, Vector3(0.39, 0.42, 2.54), LARCH)
		art.solid(upright + Vector3.UP * 0.69, Vector3(0.34, 1.4, 2.36))
		for end in [-1, 1]:
			art.box(upright + Vector3(0, 0.86, end * 0.56), Vector3(0.15, 1.63, 0.18), LARCH,
				Basis(Vector3.RIGHT, -end * 0.66))
		art.box(upright + Vector3(-side * 0.4, 3.2, 0), Vector3(0.18, 1.1, 0.21), LARCH,
			Basis(Vector3.BACK, side * 0.79))
		art.box(upright + Vector3.UP * 3.7, Vector3(0.35, 0.47, 0.42), TURQUOISE)
	art.box(hoist + Vector3.UP * 3.71, Vector3(3.92, 0.34, 0.36), OAK)
	art.box(hoist + Vector3.UP * 3.99, Vector3(0.25, 0.25, 2.5), LARCH)
	for end in [-1, 1]:
		var sling: Vector3 = hoist + Vector3.BACK * (end * 0.94)
		art.oval(sling + Vector3.UP * 3.98, Vector3(0.50, 0.48, 0.35), IRON)
		for side in [-1, 1]:
			art.box(sling + Vector3(side * 0.3, 2.5, 0), Vector3(0.074, 2.97, 0.09),
				SAPWOOD, Basis(Vector3.BACK, side * 0.1))
		art.box(sling + Vector3.UP * 1.02, Vector3(0.95, 0.11, 0.13), SAPWOOD)
	_trunk(art, hoist + Vector3.UP * 1.49, 4.08, 0.46)
	art.solid(hoist + Vector3.UP * 1.25, Vector3(0.86, 0.99, 4.02))


static func _resin_bench(art: Art, at: Vector3) -> void:
	for side in [-1, 1]:
		var leg := at + Vector3(side * 1.21, 0, 0)
		art.box(leg + Vector3.UP * 0.38, Vector3(0.16, 0.81, 0.95), OAK)
		art.box(leg + Vector3(0, 1.26, -0.46), Vector3(0.13, 2.58, 0.13), LARCH)
	art.box(at + Vector3.UP * 0.84, Vector3(3.02, 0.15, 1.05), LARCH)
	art.box(at + Vector3(0, 2.48, -0.43), Vector3(3.23, 0.17, 0.22), OAK)
	art.solid(at + Vector3.UP * 0.51, Vector3(2.95, 1.07, 1.05))
	for i in 3:
		var tray := at + Vector3((i - 1) * 0.9, 0.91, 0)
		var resin: Color = [Color("ffbc25"), Color("e67b1a"), Color("b94d15")][i]
		_tub(art, tray, 0.74, resin, false)
		# Linen strainers draining into a row of amber samples.
		art.box(tray + Vector3(0, 1.54, -0.19), Vector3(0.08, 0.08, 0.56), IRON)
		art.oval(tray + Vector3.UP * 1.22, Vector3(0.51, 0.65, 0.49), CREAM)
		art.oval(tray + Vector3.UP * 0.92, Vector3(0.27, 0.26, 0.27), resin)


static func _sheepfold(art: Art, pen: Vector3) -> void:
	# Leave the entire east side open towards Emry's roaming flock.
	for side in [-1, 1]:
		_wall(art, pen + Vector3.BACK * (2.57 * side), 5.72, Basis.IDENTITY)
	_wall(art, pen + Vector3.LEFT * 2.81, 4.72, Basis(Vector3.UP, PI / 2))
	var hay := pen + Vector3(-1.63, 0, -0.51)
	for side in [-1, 1]:
		art.box(hay + Vector3(side * 0.37, 0.47, 0), Vector3(0.1, 0.77, 2.17), OAK,
			Basis(Vector3.BACK, -0.3 * side))
		art.box(hay + Vector3(0, 0.42, side * 1.05), Vector3(0.95, 0.8, 0.12), LARCH)
	for i in 6:
		art.oval(hay + Vector3(0, 0.82, (i - 2.5) * 0.32), Vector3(0.89, 0.52 + 0.19 * sin(i), 0.61),
			SAFFRON.lerp(SAPWOOD, (i % 3) * 0.36))
	art.solid(hay + Vector3.UP * 0.46, Vector3(0.89, 0.94, 2.16))
	_tub(art, pen + Vector3(1.5, 0, 1.6), 1.05, TURQUOISE)
	for side in [-1, 1]:
		var post := pen + Vector3(2.82, 0, 2.57 * side)
		art.box(post + Vector3.UP * 0.74, Vector3(0.22, 1.57, 0.22), OAK)
		art.box(post + Vector3.UP * 1.37, Vector3(0.24, 0.16, 0.24), MADDER)


static func _wall(art: Art, at: Vector3, length: float, turn: Basis) -> void:
	for row in 3:
		var count := roundi(length / 0.81) + row
		var size := length / count
		for n in count:
			var stone := at + turn * Vector3(size * (n + 0.5) - length * 0.5, 0.14 + row * 0.31, 0)
			var tint := Color("796c56").lerp(Color("cdc19d"), 0.3 + 0.18 * row + 0.25 * cos(n * 7 + row))
			art.box(stone, Vector3(size * 0.99, 0.33, 0.59 - 0.067 * row), tint,
				turn * Basis(Vector3.UP, sin(n * 5 + row) * 0.11), 1)
	art.solid(at + Vector3.UP * 0.46, Vector3(length, 0.93, 0.49), turn)


static func _dyers(art: Art, rack: Vector3) -> void:
	for side in [-1, 1]:
		var post := rack + Vector3(side * 2.39, 0, 0)
		art.box(post + Vector3.UP * 1.44, Vector3(0.18, 2.94, 0.19), OAK)
		art.box(post + Vector3.UP * 0.11, Vector3(0.28, 0.27, 1.39), LARCH)
	art.box(rack + Vector3.UP * 2.66, Vector3(5.38, 0.16, 0.19), LARCH)
	art.solid(rack + Vector3.UP * 1.18, Vector3(4.95, 2.4, 0.34))
	for i in 4:
		var wool: Color = [MADDER, SAFFRON, TURQUOISE, Color("834378")][i]
		var bolt := rack + Vector3((i - 1.5) * 1.1, 2.74, 0)
		var drop := 1.78 + sin(i * 3.7) * 0.24
		art.box(bolt - Vector3.UP * (drop * 0.5), Vector3(1.0, drop, 0.27), wool, Basis.IDENTITY, Art.CLOTH)
		var hem := bolt - Vector3.UP * drop
		for y in [0.14, 0.63]:
			art.box(hem + Vector3.UP * y, Vector3(1.01, 0.07, 0.29), CREAM)
		for n in 3:
			art.box(hem + Vector3((n - 1) * 0.32, 0.38, 0), Vector3(0.18, 0.18, 0.3), CREAM,
				Basis(Vector3.BACK, PI / 4))
		for n in 6:
			art.box(hem + Vector3((n - 2.5) * 0.16, -0.08, 0), Vector3(0.07, 0.19, 0.15), CREAM)
		if i == 1: continue
		var vat := rack + Vector3((i - 1.5) * 1.17, 0, 1.03)
		_tub(art, vat, 1.01, wool)
		art.box(vat + Vector3(0.25, 0.98, 0), Vector3(0.08, 0.89, 0.09), LARCH, Basis(Vector3.BACK, -0.38))


static func _tub(art: Art, at: Vector3, size: float, contents: Color, on_ground := true) -> void:
	for i in 10:
		var turn := Basis(Vector3.UP, TAU * i / 10)
		var stave := at + (turn.z * 0.44 + Vector3.UP * 0.38) * size
		art.box(stave, Vector3(0.29, 0.76, 0.08) * size, LARCH, turn)
		art.box(stave + (turn.z * 0.04 + Vector3.UP * 0.21) * size, Vector3(0.32, 0.08, 0.06) * size, IRON, turn)
	art.oval(at + Vector3.UP * (size * 0.66), Vector3(0.87, 0.08, 0.87) * size, contents)
	if on_ground:
		art.solid(at + Vector3.UP * (0.36 * size), Vector3(0.83, 0.74, 0.83) * size)


static func _wheelwright(art: Art, bay: Vector3) -> void:
	for side in [-1, 1]:
		for end in [-1, 1]:
			var foot := bay + Vector3(side * 2.08, 0, end * 1.39)
			art.box(foot + Vector3.UP * 1.49, Vector3(0.23, 3.06, 0.23), OAK)
			art.box(foot + Vector3.UP * 0.21, Vector3(0.47, 0.51, 0.47), IRON, Basis.IDENTITY, 1)
			art.solid(foot + Vector3.UP * 1.43, Vector3(0.38, 2.9, 0.38))
			art.box(foot + Vector3(-side * 0.39, 2.56, 0), Vector3(0.18, 1.18, 0.21), LARCH,
				Basis(Vector3.BACK, side * 0.79))
		art.box(bay + Vector3(0, 2.98, side * 1.4), Vector3(4.83, 0.26, 0.28), OAK)
		art.box(bay + Vector3(side * 2.09, 2.97, 0), Vector3(0.23, 0.26, 3.33), OAK)
	art.pitch_roof(bay + Vector3.UP * 3.11, 5.31, 3.6, 1.77, Color("9b6148"))
	# The wheel above the bay repeats the pale replacement spoke in Jori's barn.
	_wheel(art, bay + Vector3(0, 3.63, 1.98), 0.73, Basis.IDENTITY, SAFFRON)
	_wheel(art, bay + Vector3(2.02, 0.79, 1.70), 0.79, Basis(Vector3.RIGHT, -0.23), MADDER)
	_wheel(art, bay + Vector3(-2.12, 0.68, 1.66), 0.68, Basis(Vector3.RIGHT, -0.19), LARCH)

	# The wagon origin is at the shafts. Its bed runs back 3.15 m into the bay.
	var wagon := bay + Vector3(0.14, 0, 3.68)
	var turn := Basis(Vector3.UP, 0.18)
	art.prop(wagon, "Prop_Wagon.gltf", 0.18)
	art.solid(wagon + turn * Vector3(0, 0.72, -1.84), Vector3(1.82, 1.48, 2.62), turn)
	for side in [-1, 1]:
		var shaft := wagon + turn * Vector3(side * 0.62, 0.23, 0.12)
		art.solid(shaft, Vector3(0.14, 0.53, 1.48), turn)
	# Wheelwright's wind vane with a forked pennon, visible above the roof.
	var crest := bay + Vector3(0, 4.85, -0.82)
	art.box(crest + Vector3.UP * 0.72, Vector3(0.11, 1.56, 0.11), IRON)
	art.oval(crest + Vector3.UP * 1.57, Vector3(0.30, 0.30, 0.30), SAFFRON)
	art.box(crest + Vector3.UP * 1.15, Vector3(2.88, 0.09, 0.11), IRON)
	for side in [-1, 1]:
		art.box(crest + Vector3(-1.24, 1.15 + side * 0.14, 0), Vector3(0.59, 0.13, 0.14),
			SAFFRON, Basis(Vector3.BACK, side * 0.56))
		art.box(crest + Vector3(1.02, 1.15 + side * 0.18, 0), Vector3(0.94, 0.34, 0.11),
			MADDER, Basis(Vector3.BACK, side * 0.24), Art.CLOTH)


static func _wheel(art: Art, hub: Vector3, radius: float, basis: Basis, rim: Color) -> void:
	for n in 12:
		var turn := basis * Basis(Vector3.BACK, TAU * n / 12)
		art.box(hub + turn.y * (0.93 * radius), Vector3(0.51, 0.15, 0.20) * radius, rim, turn)
		art.box(hub + turn.y * (0.47 * radius), Vector3(0.09, 0.87, 0.09) * radius,
			CREAM if n == 1 else SAPWOOD, turn)
	art.oval(hub, Vector3(0.53, 0.53, 0.49) * radius, OAK, basis)
	art.oval(hub + basis.z * (radius * 0.21), Vector3(0.28, 0.28, 0.19) * radius, SAFFRON, basis)
