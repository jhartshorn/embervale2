extends RefCounted
## The same stepped masonry and green copper trace the river from the
## crossing to the old shrine and the two working gates.
const Art := preload("res://src/world/authored_settlement_art.gd")
const Fane := preload("res://src/world/fane_art.gd")
const SLATE := Color("3a4850")
const MOSS := Color("667b37")
const STONE := Color("78786e")
const PALE := Color("9b9985")
const COPPER := Color("589187")
const BRASS := Color("d8a656")
const ROPE := Color("cfad78")
const OAK := Color("72432a")
const BLUE := Color("305972")
const LIGHT := Color("a0f3ec")


static func _assembly(parent: Node3D, at: Vector3, title: String) -> Art:
	var node := Node3D.new()
	node.position = at
	node.name = title
	parent.add_child(node)
	return Art.new(node)


static func shrine(parent: Node3D, at: Vector3) -> void:
	var art := _assembly(parent, at, "OldWaterCourt")
	Fane.inlay(art.site, Vector3.UP * 0.24, Vector2(5.94, 3.72))
	# A half-buried colonnade recedes behind the threshold. Each broken
	# return follows the hillside independently rather than floating.
	for side in [-1, 1]:
		var base := Vector3(side * 2.0, 0, -1.35)
		for row in 7:
			var size := 1.19 if row in [0, 6] else 1.11
			art.box(base + Vector3.UP * (0.49 + row * 0.48), Vector3(size, 0.465, 1.58),
				STONE.lightened(0.06 * (row % 3)), Basis.IDENTITY, 1)
		for y in [0.62, 3.32, 3.84]:
			art.box(base + Vector3.UP * y, Vector3(1.44, 0.16, 1.89), COPPER)
		art.box(base + Vector3(0, 1.97, 0.81), Vector3(0.35, 2.36, 0.10), SLATE)
		for y in [1.23, 1.97, 2.71]:
			art.box(base + Vector3(0, y, 0.89), Vector3(0.31, 0.31, 0.1), LIGHT, Basis(Vector3.BACK, PI * 0.25))
		for j in 4:
			var offset := Vector2((6.45 + 1.41 * j) * side, -2.3 - 0.93 * j)
			var pos: Vector3 = parent.ground(Vector2(at.x, at.z) + offset) - at
			var rows: int = ([6, 2, 1, 3] if side == 1 else [3, 1, 4, 7])[j]
			var turn := Basis(Vector3.UP, side * 0.54)
			for k in range(-2, rows):
				art.box(pos + Vector3.UP * (k * 0.55 + 0.13), Vector3(1.53, 0.53, 1.14),
					STONE.darkened(0.06 * posmod(k, 3)), turn, 1)
			art.solid(pos + Vector3.UP * (rows * 0.275 - 0.57), Vector3(1.49, rows * 0.55 + 0.75, 1.09), turn)
			var top := pos + Vector3.UP * (rows * 0.55 - 0.13)
			art.box(top, Vector3(1.66, 0.21, 1.23), SLATE, turn)
			_ivy(art, top, 5 + j, 0.56)
	var crown := Vector3(0, 4.33, -1.35)
	for i in 4:
		art.box(crown + Vector3.UP * i * 0.29, Vector3(6.1 - i * 1.16, 0.32, 2.06 - i * 0.21),
			COPPER if i == 1 else SLATE, Basis.IDENTITY, 1)
	_rosette(art, crown + Vector3(0, 0.34, 1.13), 0.86)
	_ivy(art, crown + Vector3(-2.37, 0.27, 0.47), 12, 0.56)
	_ivy(art, crown + Vector3(2.12, 0.33, 0.47), 8, 0.56)
	# Dark recess and staggered steps imply the staircase into the archive.
	art.box(Vector3(0, 2.01, -1.96), Vector3(3.03, 3.64, 0.13), Color("172531"), Basis.IDENTITY, 2)
	for step in 6:
		art.box(Vector3(0, 0.36 + step * 0.103, -0.53 - step * 0.21),
			Vector3(2.92, 0.14, 0.23), SLATE.darkened(0.1 * step), Basis.IDENTITY, 1)
	for i in range(-5, 6):
		var arc := Basis(Vector3.BACK, i * PI / 11.0)
		art.box(Vector3(0, 2.08, -0.57) + arc.y * 1.57, Vector3(0.44, 0.47, 0.47), PALE if i else BRASS, arc, 1)
	art.finish()


static func _ivy(art: Art, at: Vector3, count: int, depth: float) -> void:
	for i in count:
		var pos := at + Vector3(sin(i * 12.0) * 0.35, 0.11 - 0.17 * i, depth * minf(1, i * 0.73))
		art.oval(pos, Vector3(0.67, 0.39, 0.33) * (1.05 - i * 0.036),
			MOSS.darkened((i % 3) * 0.12), Basis(Vector3.FORWARD, i * 0.77))
		for side in [-1, 1]:
			var leaf := pos + Vector3(0.23 * side, 0.14 * cos(i), 0.12)
			art.oval(leaf, Vector3(0.34, 0.19, 0.22), MOSS.lightened(0.14 * (i % 2)),
				Basis(Vector3.FORWARD, 0.77 * side))


static func _rosette(art: Art, at: Vector3, radius: float) -> void:
	for n in 12:
		var spoke := Basis(Vector3.BACK, n * TAU / 12.0)
		art.box(at + spoke.y * radius, Vector3(0.55, 0.16, 0.24) * radius, BRASS, spoke)
		art.box(at + spoke.y * radius * 0.57, Vector3(0.086, 0.72, 0.18) * radius, COPPER, spoke)
	art.oval(at, Vector3(0.69, 0.69, 0.45) * radius, LIGHT)


static func bridge(parent: Node3D, at: Vector3) -> void:
	var art := _assembly(parent, at, "FerrymensBridge")
	for side in [-1, 1]:
		for n in range(-4, 5):
			var post := Vector3(n * 5, 0, side * 3.04)
			for y in [0.22, 0.79, 1.22]:
				art.box(post + Vector3.UP * y, Vector3(0.32, 0.092, 0.32), SLATE)
			art.box(post + Vector3.UP * 1.34, Vector3(0.39, 0.13, 0.39), BRASS)
			if n == 4: continue
			for j in 4:
				art.box(post + Vector3(0.62 + j * 1.25, 0.74, 0), Vector3(1.37, 0.095, 0.09),
					OAK, Basis(Vector3.BACK, 0.43 if j % 2 else -0.43))
			if n % 2 != 0: continue
			var mast := post + Vector3.UP * 2.28
			art.box(mast, Vector3(0.13, 2.24, 0.13), OAK)
			art.box(mast + Vector3(0.44, 1.05, 0), Vector3(1.23, 0.1, 0.13), BRASS)
			var flag := mast + Vector3(0.58, 0.36, 0)
			art.box(flag, Vector3(0.74, 1.32, 0.06), BLUE)
			art.box(flag - Vector3.UP * 0.44, Vector3(0.76, 0.11, 0.079), ROPE)
			art.box(flag + Vector3.UP * 0.11, Vector3(0.29, 0.29, 0.09), BRASS, Basis(Vector3.BACK, PI * 0.25))
		for x in [-15.0, 0.0, 15.0]:
			var pier := Vector3(x, -1.92, side * 3.05)
			art.box(pier, Vector3(2.17, 3.62, 1.62), STONE, Basis.IDENTITY, 1)
			art.box(pier + Vector3.UP * 1.32, Vector3(2.52, 0.38, 1.95), SLATE, Basis.IDENTITY, 1)
			for end in [-1, 1]:
				art.box(pier + Vector3(end * 2.11, 0.68, 0), Vector3(4.32, 0.31, 0.38),
					OAK, Basis(Vector3.BACK, end * 0.54))
	for i in 80:
		art.box(Vector3((i - 39.5) * 0.6, 0.014, 0), Vector3(5.92, 0.073, 0.574),
			OAK.lightened(0.13 + 0.063 * sin(i * 32.5)), Basis(Vector3.UP, PI * 0.5))
	art.finish()


static func pass_lamp(parent: Node3D, at: Vector3) -> void:
	var art := _assembly(parent, at, "PassBeacon")
	for i in 4:
		art.box(Vector3.UP * (0.24 + i * 0.47), Vector3(1.15, 0.45, 1.13), STONE, Basis.IDENTITY, 1)
	art.box(Vector3.UP * 2.2, Vector3(1.29, 0.2, 1.29), COPPER)
	for x in [-0.44, 0.44]:
		for z in [-0.44, 0.44]:
			art.box(Vector3(x, 2.85, z), Vector3(0.12, 1.24, 0.12), SLATE)
	art.box(Vector3.UP * 2.84, Vector3(0.72, 1.22, 0.72), Color("ffcc66"))
	art.pitch_roof(Vector3.UP * 3.41, 1.72, 1.73, 0.81, COPPER)
	art.box(Vector3.UP * 4.23, Vector3(0.24, 0.72, 0.24), BRASS)
	art.finish()


static func gate(parent: Node3D, at: Vector3) -> void:
	var art := _assembly(parent, at, "KeeperSeal")
	for n in 3:
		art.box(Vector3(0, 3.26 + n * 0.23, 0), Vector3(4.31 - n * 1.14, 0.22, 1.09), SLATE, Basis.IDENTITY, 1)
	for side in [-1, 1]:
		for height in [0.45, 1.63, 2.73]:
			art.box(Vector3(side * 1.53, height, 0), Vector3(0.77, 0.16, 0.79), COPPER)
	_rosette(art, Vector3(0, 3.36, 0.67), 0.74)
	art.finish()
