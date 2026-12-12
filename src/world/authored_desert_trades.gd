extends RefCounted
## The morning furnaces and the caravan gate share a sun motif. Distances are
## in metres from each town's atlas point, on the level part of its terrace.

const Art := preload("res://src/world/authored_settlement_art.gd")
const CLAY := Color("b35636")
const SAND := Color("d8975d")
const IVORY := Color("f6d8a0")
const BRASS := Color("efa640")
const OAK := Color("603b32")
const SOOT := Color("3a282a")
const JADE := Color("167e80")
const BLUE := Color("24597e")
const RED := Color("ac2931")


static func build(id: String, art: Art, floor_at: Callable) -> void:
	if id == "glasswell":
		var kiln: Vector3 = floor_at.call(Vector2(-3, -14))
		var rack: Vector3 = floor_at.call(Vector2(1.2, -12.2))
		var basin: Vector3 = floor_at.call(Vector2(14, 7.2))
		_furnace(art, kiln)
		_cooling_rack(art, rack)
		_pool(art, basin)
		_palm(art, floor_at.call(Vector2(13, 3.7)), -0.6, 1.66)
		_palm(art, floor_at.call(Vector2(16, 10.6)), 0.84, 1.26)
	elif id == "dunewatch":
		var gate: Vector3 = floor_at.call(Vector2(-4.6, -13.5))
		var wagon: Vector3 = floor_at.call(Vector2(-12.8, 12))
		var rug: Vector3 = floor_at.call(Vector2(-10.2, 11.8))
		_caravan_gate(art, gate)
		# Return the walls to the backs of the watchtowers, clear of the west wagon.
		_rampart(art, gate + Vector3(-5.65, 0, 1.88), floor_at.call(Vector2(-16.3, -12.9)))
		_rampart(art, gate + Vector3(5.65, 0, -1.88), floor_at.call(Vector2(8.1, -11)))
		_covered_wagon(art, wagon)
		_loading_mat(art, rug)


static func _palm(art: Art, at: Vector3, yaw: float, size: float) -> void:
	art.prop(at - Vector3.UP * 0.06, "Environment_PalmTree_1.gltf", yaw, size)
	art.solid(at + Vector3.UP, Vector3(0.35, 2, 0.35))


static func _furnace(art: Art, at: Vector3) -> void:
	art.solid(at + Vector3.UP * 1.63, Vector3(3.52, 3.34, 3.68))
	# Eight brick faces below the stepped hood. Leave the firebox face clear.
	for i in 8:
		var b := Basis(Vector3.UP, i * TAU / 8)
		art.box(at + b * Vector3(0, 1.14, 1.51), Vector3(1.55, 2.45, 0.70), CLAY, b, 2)
		art.box(at + b * Vector3(0, 0.18, 1.74), Vector3(1.65, 0.52, 0.49), OAK, b, 1)
		art.box(at + b * Vector3(0, 2.23, 1.76), Vector3(1.62, 0.27, 0.37), JADE, b)
		for n in 4:
			var radius := 1.92 - n * 0.29
			var p := at + b * Vector3(0, 2.47 + n * 0.26, radius - 0.38)
			art.box(p, Vector3(0.83 * radius, 0.28, 0.76), SAND if n == 0 else CLAY, b, 2)
		if i != 0:
			var tile := at + b * Vector3(0, 1.29, 1.87)
			art.box(tile, Vector3(0.76, 0.76, 0.06), SAND, b * Basis(Vector3.BACK, PI / 4))
			art.box(tile + b.z * 0.04, Vector3(0.43, 0.43, 0.05), JADE, b * Basis(Vector3.BACK, PI / 4))
	art.box(at + Vector3.UP * 3.85, Vector3(1.57, 1.04, 1.57), SAND, Basis.IDENTITY, 2)
	art.box(at + Vector3.UP * 4.87, Vector3(1.16, 1.2, 1.16), CLAY, Basis.IDENTITY, 2)
	art.box(at + Vector3.UP * 4.36, Vector3(1.74, 0.20, 1.74), JADE)
	art.box(at + Vector3.UP * 5.52, Vector3(1.46, 0.21, 1.46), SAND)
	art.box(at + Vector3.UP * 5.64, Vector3(0.91, 0.04, 0.91), SOOT)
	var mouth := at + Vector3(0, 1.06, 1.93)
	art.box(mouth + Vector3(0, -0.67, 0.09), Vector3(2.2, 0.21, 0.65), SOOT)
	art.box(mouth - Vector3.UP * 0.3, Vector3(1.47, 0.62, 0.12), SOOT)
	art.oval(mouth, Vector3(1.58, 1.53, 0.24), SOOT)
	for side: int in [-1, 1]:
		art.box(mouth + Vector3(side * 0.84, -0.29, 0), Vector3(0.31, 0.64, 0.33), SAND)
	for i in 9:
		var b := Basis(Vector3.BACK, (i - 4) * PI / 9)
		art.box(mouth + b.y * 0.84, Vector3(0.34, 0.32, 0.34), IVORY if i % 2 == 0 else SAND, b)
	art.oval(mouth + Vector3(0, -0.16, 0.11), Vector3(1.27, 1.14, 0.15), Color("ec4920"))
	for i in 5:
		var p := mouth + Vector3((i - 2) * 0.22, -0.33, 0.19)
		art.oval(p, Vector3(0.27, 0.42 + 0.35 * sin(i * 1.82), 0.13), Color("ffcd47"))


static func _cooling_rack(art: Art, at: Vector3) -> void:
	art.solid(at + Vector3.UP * 0.5, Vector3(3.04, 1.1, 0.94))
	for side: int in [-1, 1]:
		art.box(at + Vector3(side * 1.41, 1.12, 0), Vector3(0.16, 2.29, 0.74), OAK)
	art.box(at + Vector3.UP * 0.85, Vector3(3.18, 0.15, 1.04), SAND)
	art.box(at + Vector3(0, 2.25, -0.16), Vector3(3.3, 0.15, 0.18), OAK)
	# Hollow glass bulbs still on their pipes, from honey to deep sea blue.
	for i in 5:
		var x := (i - 2) * 0.53
		var tint: Color = [BRASS, Color("4bccc2"), JADE, BLUE, Color("8d5695")][i]
		var p := at + Vector3(x, 1.55 + 0.15 * cos(i * 2.1), -0.16)
		art.box(p + Vector3.UP * 0.45, Vector3(0.044, 1.02, 0.044), SOOT)
		art.oval(p, Vector3(0.45, 0.62, 0.46), tint)
		art.oval(p + Vector3(-0.09, 0.13, 0.17), Vector3(0.07, 0.13, 0.05), IVORY)
		art.oval(at + Vector3(x, 1.0, 0.28), Vector3(0.34, 0.17, 0.32), tint.lightened(0.22))


static func _pool(art: Art, at: Vector3) -> void:
	art.solid(at + Vector3.UP * 0.27, Vector3(3.61, 0.59, 3.61))
	art.oval(at + Vector3.UP * 0.41, Vector3(4.28, 0.13, 4.28), Color("2cb8b0"))
	for i in 16:
		var b := Basis(Vector3.UP, i * TAU / 16)
		var p := at + b.z * 1.97
		art.box(p + Vector3.UP * 0.22, Vector3(0.9, 0.58, 0.53), SAND, b, 2)
		art.box(p + Vector3.UP * 0.54, Vector3(0.89, 0.15, 0.59), IVORY if i % 2 else JADE, b)
		art.box(p + Vector3.UP * 0.62, Vector3(0.27, 0.03, 0.27), BLUE, b * Basis(Vector3.UP, PI / 4))
	# Fresh water spills over a little two-tier ceramic fountain.
	for i in 2:
		var level := at + Vector3.UP * (0.98 + i * 0.47)
		var width := 1.59 - i * 0.63
		art.oval(level - Vector3.UP * 0.27, Vector3(0.39, 0.64, 0.39), CLAY)
		art.oval(level, Vector3(width, 0.35, width), JADE)
		art.oval(level + Vector3.UP * 0.12, Vector3(width * 0.85, 0.18, width * 0.85), Color("8fe9dd"))
		for side: int in [-1, 1]:
			art.oval(level + Vector3(width * 0.47 * side, -0.16, 0), Vector3(0.11, 0.65, 0.16), Color("8fe9dd"))
	art.oval(at + Vector3.UP * 1.76, Vector3(0.32, 0.37, 0.32), BRASS)


static func _caravan_gate(art: Art, at: Vector3) -> void:
	# The northern road bends west. The uprights straddle its centre by six
	# metres on both sides, clear of the watchtower doors and pennant swivel.
	var frame := Basis(Vector3.UP, 0.33)
	for side: int in [-1, 1]:
		var pier := at + frame.x * (side * 6.0)
		art.box(pier + Vector3.UP * 3.38, Vector3(2.1, 7.0, 2.28), SAND, frame, 2)
		art.solid(pier + Vector3.UP * 3.38, Vector3(2.21, 7.0, 2.4), frame)
		for y: float in [0.33, 3.66, 6.89]:
			art.box(pier + Vector3.UP * y, Vector3(2.42, 0.79 if y < 1 else 0.28, 2.62), CLAY, frame, 2)
		art.box(pier + Vector3.UP * 7.11, Vector3(2.58, 0.19, 2.72), IVORY, frame)
		for face: int in [-1, 1]:
			var panel := pier + frame * Vector3(0, 4.02, face * 1.37)
			art.box(panel, Vector3(1.12, 4.68, 0.08), RED, frame, Art.CLOTH)
			art.box(panel + Vector3.UP * 2.34, Vector3(1.59, 0.11, 0.35), OAK, frame)
			for dy: float in [-2.06, 1.99]:
				art.box(panel + Vector3.UP * dy, Vector3(1.15, 0.16, 0.12), BRASS, frame)
			var badge := panel + frame.z * (face * 0.06)
			art.box(badge, Vector3(0.74, 0.74, 0.06), IVORY, frame * Basis(Vector3.BACK, PI / 4))
			art.oval(badge + frame.z * (face * 0.05), Vector3(0.48, 0.48, 0.07), RED, frame)
	# Fill the two spandrels up to the parapet, then set alternating stones
	# along the same ellipse so the arch reads from either approach.
	var previous := Vector2(5, 3.72)
	for i in 20:
		var theta := (i + 1) * PI / 20.0
		var next := Vector2(5 * cos(theta), 3.72 + 2.41 * sin(theta))
		var mid := (previous + next) * 0.5
		var height := 6.79 - mid.y
		var top := at + frame * Vector3(mid.x, mid.y, 0)
		art.box(top + Vector3.UP * height * 0.5, Vector3(previous.x - next.x + 0.01, height, 1.67), SAND, frame, 2)
		var angle := frame * Basis(Vector3.BACK, (next - previous).angle())
		art.box(top, Vector3(previous.distance_to(next) + 0.06, 0.53, 1.87), IVORY if i % 2 else CLAY, angle, 2)
		previous = next
	art.box(at + Vector3.UP * 6.83, Vector3(10.24, 0.25, 1.94), CLAY, frame, 2)
	art.box(at + Vector3.UP * 7.01, Vector3(10.24, 0.14, 2.04), IVORY, frame)
	for i in 9:
		var p := at + frame * Vector3(i - 4, 7.27, 0)
		art.box(p, Vector3(0.52, 0.44, 1.62), SAND, frame, 2)
	var sun := at + Vector3.UP * 7.33
	for i in 4:
		var ray := frame * Basis(Vector3.BACK, i * PI / 4)
		art.box(sun, Vector3(0.33, 2.48, 2.11), BRASS, ray)
	art.oval(sun, Vector3(1.84, 1.84, 2.9), CLAY, frame)
	for face: int in [-1, 1]:
		art.oval(sun + frame.z * (face * 1.28), Vector3(1.18, 1.18, 0.67), BRASS, frame)


static func _rampart(art: Art, a: Vector3, b: Vector3) -> void:
	var turn := Basis.looking_at(b - a)
	var width := a.distance_to(b)
	var mid := (a + b) * 0.5
	art.box(mid + Vector3.UP * 1.57, Vector3(1.05, 3.31, width), SAND, turn, 2)
	art.solid(mid + Vector3.UP * 1.57, Vector3(1.05, 3.31, width), turn)
	for y in [0.33, 3.11]:
		art.box(mid + Vector3.UP * y, Vector3(1.26, 0.24, width), CLAY, turn, 2)
	for n in 7:
		art.box(a.lerp(b, n / 7.0) + Vector3.UP * 3.42, Vector3(1.12, 0.47, 0.59), SAND, turn, 2)
	for side in [-1, 1]:
		art.box(mid + Vector3(0, 1.76, 0) + turn.z * (side * width * 0.23),
			Vector3(1.47, 3.63, 0.58), CLAY, turn, 2)


static func _covered_wagon(art: Art, at: Vector3) -> void:
	# The kit pivot sits beside the forward axle, 1.77 m ahead of the bed.
	var b := Basis(Vector3.UP, PI - 0.31)
	art.prop(at + b.z * 1.77, "Prop_Wagon.gltf", PI - 0.31)
	art.solid(at + Vector3.UP * 1.01, Vector3(1.83, 2.12, 2.53), b)
	for side: int in [-1, 1]:
		art.box(at + b * Vector3(side * 0.8, 1.81, 0), Vector3(0.23, 0.12, 2.54), OAK, b)
		for end: int in [-1, 1]:
			art.box(at + b * Vector3(side * 0.72, 1.43, end * 1.09), Vector3(0.1, 0.92, 0.1), OAK, b)
	# Indigo canvas stretched over bent hoops, open at both ends.
	var spring := at + Vector3.UP * 1.79
	for i in 9:
		var bow := b * Basis(Vector3.BACK, (i - 4) * PI / 9)
		var point := spring + bow.y * 0.85
		art.box(point, Vector3(0.33, 0.07, 2.56), BLUE if i % 2 else Color("348ca0"), bow, Art.CLOTH)
		for end: int in [-1, 1]:
			art.box(point + b.z * (end * 1.18), Vector3(0.35, 0.12, 0.13), IVORY, bow, Art.CLOTH)


static func _loading_mat(art: Art, at: Vector3) -> void:
	art.box(at, Vector3(2.45, 0.07, 3.14), RED, Basis.IDENTITY, Art.CLOTH)
	for side: int in [-1, 1]:
		art.box(at + Vector3(side * 1.03, 0.04, 0), Vector3(0.14, 0.03, 3.14), IVORY)
		for n in 10:
			art.box(at + Vector3((n - 4.5) * 0.24, 0.02, side * 1.61), Vector3(0.12, 0.04, 0.19), IVORY)
	art.box(at + Vector3(0, 0.04, -0.56), Vector3(1.29, 0.03, 1.29), BRASS, Basis(Vector3.UP, PI / 4))
	art.box(at + Vector3(0, 0.06, -0.56), Vector3(0.83, 0.03, 0.83), BLUE, Basis(Vector3.UP, PI / 4))
	for i in 3:
		var bundle := at + Vector3(0, 0.21 + i * 0.29, 0.85)
		art.box(bundle, Vector3(1.64 - 0.14 * i, 0.29, 0.8), [OAK, JADE, IVORY][i], Basis.IDENTITY, Art.CLOTH)
		for side: int in [-1, 1]:
			art.box(bundle + Vector3.RIGHT * (side * 0.45), Vector3(0.09, 0.32, 0.84), CLAY)
	art.solid(at + Vector3(0, 0.45, 0.85), Vector3(1.61, 0.99, 0.85))
