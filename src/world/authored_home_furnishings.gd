extends RefCounted
## Workbenches, linen, tools and stock are built into the room's two batches.
## Only the moving mill wheel needs a separate transform.
const Art := preload("res://src/world/authored_settlement_art.gd")
const OAK := Color("ad7444")
const EDGE := Color("643e30")
const IRON := Color("38414b")
const BRASS := Color("e9ad52")
const PAPER := Color("ffe8b8")
const CYAN := Color("3bb1b7")
const INK := Color("37425d")
const RED := Color("bb452e")
const ROPE := Color("dfb373")
const CLAY := Color("c26436")
const LEAF := Color("638240")
const MILK := Color("f3f2d9")
const HERBS := [Color("3e7041"), Color("82a350"), Color("447a64")]
const GLAZES := [CYAN, Color("3c5a89"), Color("acd575"), Color("db8744"), Color("86537e")]

var art: Art
var cloth: Color
var motion: float


func _init(builder: Art, fabric: Color, movement: float) -> void:
	art = builder
	cloth = fabric
	motion = movement


func furnish(kind: String, at: Vector3) -> void:
	match kind:
		"bed":
			_bed(at, 1.74, cloth)
			for side in [-1, 1]:
				var stand := at + Vector3(side * 1.34, 0, -0.81)
				art.box(stand + Vector3.UP * 0.29, Vector3(0.67, 0.58, 0.67), EDGE)
				art.box(stand + Vector3.UP * 0.60, Vector3(0.76, 0.09, 0.76), OAK)
				art.solid(stand + Vector3.UP * 0.3, Vector3(0.67, 0.6, 0.67))
				_jar(stand + Vector3.UP * 0.65, 0.55, CLAY if side == 1 else CYAN)
			_cat(at + Vector3(0.24, 0.64, 0.61))
		"beds", "cots":
			var count := 2 if kind == "beds" else 3
			for i in count:
				var offset := (i - (count - 1) * 0.5) * (3.59 / count)
				_bed(at + Vector3.RIGHT * offset, 2.98 / count, [cloth, INK, RED][i])
		"meal", "supper", "bread", "desk", "chart", "fish", "wool", "jars", "herbs":
			_table(kind, at)
		"books", "glass", "pantry", "pigeons": _cabinet(kind, at)
		"wood", "sacks", "casks": _stores(kind, at)
		"net", "loom", "kite": _rack(kind, at)
		"press": _press(at)
		"helm", "wheel", "gear": _wheel(kind, at)
		"oven": _oven(at)
		"lens": _lens(at)
		"gauge": _gauge(at)
		_: push_error("Unknown furnishing: " + kind)


func _bed(at: Vector3, width: float, tint: Color) -> void:
	art.solid(at + Vector3.UP * 0.28, Vector3(width, 0.56, 2.52))
	art.box(at + Vector3.UP * 0.26, Vector3(width, 0.25, 2.53), EDGE)
	art.box(at + Vector3.UP * 0.44, Vector3(width * 0.96, 0.19, 2.48), PAPER, Basis.IDENTITY, 2)
	art.box(at + Vector3(0, 0.71, -1.23), Vector3(width, 0.56, 0.13), OAK)
	for side in [-1, 1]:
		for end in [-1, 1]:
			var high := 1.04 if end == -1 else 0.72
			var p := at + Vector3(side * (0.5 * width - 0.05), high * 0.5, end * 1.22)
			art.box(p, Vector3(0.12, high, 0.12), EDGE)
			art.oval(p + Vector3.UP * high * 0.5, Vector3.ONE * 0.16, BRASS)
	art.oval(at + Vector3(0, 0.60, -0.83), Vector3(width * 0.83, 0.26, 0.57), MILK)
	art.box(at + Vector3(0, 0.57, 0.33), Vector3(width, 0.17, 1.64), tint, Basis.IDENTITY, 2)
	for z in [-0.33, 0.9, 1.01]:
		art.box(at + Vector3(0, 0.665, z), Vector3(width, 0.036, 0.065), PAPER)
	for n in 3:
		var p := at + Vector3((n - 1) * width * 0.27, 0.665, 0.22)
		art.box(p, Vector3(0.17, 0.035, 0.17), BRASS, Basis(Vector3.UP, PI / 4))


func _cat(at: Vector3) -> void:
	art.oval(at + Vector3.UP * 0.18, Vector3(0.66, 0.41, 0.63), CLAY)
	art.oval(at + Vector3(-0.19, 0.33, 0.14), Vector3(0.39, 0.37, 0.36), CLAY)
	for i in [-1, 1]:
		art.box(at + Vector3(-0.19 + 0.129 * i, 0.47, 0.11), Vector3(0.12, 0.14, 0.11), CLAY, Basis(Vector3.BACK, PI / 4))
		art.box(at + Vector3(-0.19 + 0.068 * i, 0.39, 0.302), Vector3(0.063, 0.019, 0.027), IRON)
	art.oval(at + Vector3(0.04, 0.16, 0.27), Vector3(0.47, 0.13, 0.13), PAPER)


func _jar(base: Vector3, h: float, glaze: Color) -> void:
	art.oval(base + Vector3.UP * 0.345 * h, Vector3(0.66, 0.76, 0.66) * h, glaze)
	art.oval(base + Vector3.UP * 0.72 * h, Vector3(0.26, 0.49, 0.26) * h, glaze)
	art.oval(base + Vector3.UP * 0.94 * h, Vector3(0.36, 0.12, 0.36) * h, BRASS)
	art.oval(base + Vector3.UP * 0.98 * h, Vector3(0.22, 0.08, 0.22) * h, EDGE)


func _table(kind: String, at: Vector3) -> void:
	var top := at + Vector3.UP * 0.87
	art.solid(at + Vector3.UP * 0.4, Vector3(2.96, 0.82, 1.54))
	for side in [-1, 1]:
		for z in [-0.62, 0.62]:
			art.box(at + Vector3(1.27 * side, 0.41, z), Vector3(0.18, 0.82, 0.18), EDGE)
		art.box(at + Vector3(1.27 * side, 0.26, 0), Vector3(0.16, 0.13, 1.33), OAK)
	art.box(at + Vector3(0, 0.26, 0), Vector3(2.6, 0.11, 0.11), OAK)
	art.box(at + Vector3(0, 0.77, 0), Vector3(3.04, 0.17, 1.62), OAK)
	art.box(top, Vector3(0.94, 0.04, 1.65), cloth, Basis.IDENTITY, 2)
	for side in [-1, 1]:
		art.box(top + Vector3(0.37 * side, 0.026, 0), Vector3(0.05, 0.03, 1.65), BRASS)
	# The bench faces the central aisle. No stool collision extends into the aisle.
	var bench := at + Vector3.BACK * signf(at.z) * 1.32
	art.box(bench + Vector3.UP * 0.425, Vector3(2.25, 0.15, 0.48), OAK)
	art.solid(bench + Vector3.UP * 0.25, Vector3(2.25, 0.5, 0.48))
	for side in [-1, 1]:
		art.box(bench + Vector3(0.88 * side, 0.2, 0), Vector3(0.17, 0.4, 0.39), EDGE)
	match kind:
		"chart", "desk":
			var tilt := Basis(Vector3.UP, -0.14)
			art.box(top + Vector3.UP * 0.04, Vector3(1.72, 0.034, 1.17), PAPER, tilt, 2)
			_jar(top + Vector3(1.08, 0, -0.39), 0.34, INK)
			art.oval(top + Vector3(1.18, 0.52, -0.40), Vector3(0.1, 0.75, 0.15), MILK, Basis(Vector3.BACK, -0.49))
			for n in 5:
				if kind == "chart":
					var bends := Vector3(0.17 * sin(n * 1.6), 0.066, (n - 2) * 0.19)
					art.oval(top + bends, Vector3(0.66 - n * 0.06, 0.025, 0.32), CYAN)
				else:
					art.box(top + tilt * Vector3(-0.11, 0.069, n * 0.14 - 0.34), Vector3(1.1 + 0.17 * sin(n * 9), 0.025, 0.026), INK, tilt)
				art.box(top + Vector3(-1.14, n * 0.11 + 0.06, 0.17), Vector3(0.55, 0.10, 0.78),
					[INK, RED, PAPER, EDGE, cloth][n], Basis(Vector3.UP, -0.11 * sin(n * 5)))
			art.oval(top + Vector3(0.53, 0.085, 0.49), Vector3(0.21, 0.07, 0.21), RED)
		"meal", "supper":
			for side in [-1, 1]:
				var plate := top + Vector3(side * 0.94, 0, 0.16)
				art.oval(plate, Vector3(0.69, 0.13, 0.69), MILK)
				art.oval(plate + Vector3.UP * 0.06, Vector3(0.51, 0.09, 0.51), CLAY)
				_jar(plate + Vector3(0.13, 0, -0.63), 0.44, CYAN)
			art.oval(top + Vector3.UP * 0.19, Vector3(0.86, 0.54, 0.86), IRON)
			art.oval(top + Vector3.UP * 0.38, Vector3(0.64, 0.11, 0.64), BRASS)
			art.box(top + Vector3(0.26, 0.47, 0), Vector3(0.07, 0.07, 0.68), OAK, Basis(Vector3.UP, 0.77))
		"fish":
			for n in 5:
				var fish := top + Vector3((n - 2) * 0.52, 0.13, -0.14)
				art.oval(fish, Vector3(0.42, 0.25, 0.94), Color("8dbbc6"))
				art.oval(fish + Vector3(0, 0, 0.49), Vector3(0.38, 0.08, 0.19), CYAN)
				art.oval(fish + Vector3(0.08, 0.07, -0.32), Vector3.ONE * 0.07, IRON)
		"wool":
			for i in 8:
				var skein := top + Vector3((i % 4 - 1.5) * 0.67, 0.215, -0.38 if i < 4 else 0.38)
				art.oval(skein, Vector3(0.51, 0.49, 0.72), GLAZES[i % 5])
				art.oval(skein, Vector3(0.54, 0.51, 0.14), PAPER)
		"bread":
			for i in 6:
				var loaf := top + Vector3((i % 3 - 1) * 0.91, 0.17, 0.34 if i < 3 else -0.34)
				art.oval(loaf, Vector3(0.84, 0.37, 0.51), BRASS)
				for x in [-0.17, 0.0, 0.17]:
					art.oval(loaf + Vector3(x, 0.155, 0), Vector3(0.065, 0.064, 0.26), PAPER)
		"herbs", "jars":
			for i in 5:
				var p := top + Vector3((i - 2) * 0.52, 0.03, cos(i * 2.7) * 0.28)
				var high := 0.5 + (i % 3) * 0.14
				_jar(p, high, GLAZES[i] if kind == "jars" else CLAY)
				if kind == "herbs":
					for j in 3:
						var angle := Basis(Vector3.BACK, (j - 1) * 0.80)
						art.oval(p + Vector3.UP * high + angle.y * 0.18, Vector3(0.19, 0.53, 0.14), HERBS[j], angle)


func _cabinet(kind: String, at: Vector3) -> void:
	var base := at + Vector3.FORWARD * 0.37
	art.box(base + Vector3(0, 1.21, -0.41), Vector3(3.21, 2.44, 0.18), EDGE)
	art.solid(base + Vector3.UP * 1.22, Vector3(3.22, 2.44, 0.93))
	for x in [-1.52, 1.52]:
		art.box(base + Vector3(x, 1.22, 0), Vector3(0.18, 2.46, 0.95), OAK)
	for row in 4:
		var shelf := base + Vector3.UP * (0.18 + row * 0.74)
		art.box(shelf - Vector3.UP * 0.05, Vector3(3.32, 0.11, 1.02), OAK)
		if row == 3: break
		match kind:
			"books":
				for i in 14:
					var h := 0.36 + 0.24 * absf(sin(row * 3.4 + i * 2.4))
					var volume := shelf + Vector3((i - 6.5) * 0.2, h * 0.5, 0.08)
					art.box(volume, Vector3(0.18, h, 0.58), [INK, cloth, RED, CYAN, EDGE][(row + i) % 5])
					art.box(volume + Vector3(0, -0.06, 0.305), Vector3(0.18, 0.05, 0.021), BRASS)
			"pigeons":
				for i in 4:
					var box := shelf + Vector3((i - 1.5) * 0.69, 0.31, 0.38)
					art.box(box, Vector3(0.66, 0.61, 0.1), OAK)
					art.box(box + Vector3.BACK * 0.06, Vector3(0.42, 0.42, 0.13), IRON)
					art.box(box + Vector3(0, -0.22, 0.18), Vector3(0.61, 0.045, 0.43), ROPE)
					if (row + i) % 3 == 2:
						art.oval(box + Vector3.BACK * 0.21, Vector3(0.33, 0.28, 0.39), MILK)
						art.oval(box + Vector3(0, 0.11, 0.36), Vector3.ONE * 0.19, INK)
			_:
				for i in 6:
					var glaze: Color = GLAZES[(i + row) % 5] if kind == "glass" else [CLAY, MILK, LEAF][row]
					_jar(shelf + Vector3((i - 2.5) * 0.46, 0, 0.13), 0.44 + 0.13 * sin(i * 3.8 + row), glaze)


func _stores(kind: String, at: Vector3) -> void:
	if kind == "wood":
		for x in [-1.44, 1.44]:
			art.box(at + Vector3(x, 0.58, 0), Vector3(0.16, 1.18, 1.36), EDGE)
		for i in 23:
			var log := at + Vector3((i % 6 - 2.5) * 0.45, 0.19 + floorf(i / 6.0) * 0.33, 0.08 * sin(i * 2.5))
			art.box(log, Vector3(0.39, 0.32, 1.58), EDGE.lightened(0.07 * (i % 4)))
			art.oval(log + Vector3.BACK * 0.78, Vector3(0.36, 0.31, 0.11), ROPE)
		art.solid(at + Vector3.UP * 0.57, Vector3(3.03, 1.15, 1.6))
		return
	if kind == "sacks":
		for i in 5:
			var sack := at + Vector3((i % 3 - 1) * 1.03 + (0.45 if i > 2 else 0.0), 0, 0.45 if i > 2 else -0.46)
			art.oval(sack + Vector3.UP * 0.47, Vector3(1.12, 1.20, 1.03), ROPE.lightened(i * 0.058))
			art.oval(sack + Vector3.UP * 1.06, Vector3(0.33, 0.25, 0.33), ROPE)
			art.oval(sack + Vector3.UP * 1.0, Vector3(0.46, 0.12, 0.46), cloth)
		art.solid(at + Vector3.UP * 0.48, Vector3(2.86, 0.95, 1.72))
		return
	for i in 3:
		var cask := at + Vector3((i - 1) * 1.14, 0, 0.17 if i == 1 else -0.27)
		for j in 10:
			var turn := Basis(Vector3.UP, j * TAU / 10)
			art.box(cask + Vector3.UP * 0.61 + turn.z * 0.46, Vector3(0.31, 1.23, 0.12), OAK.darkened(j % 3 * 0.12), turn)
			for y in [0.16, 0.98]:
				art.box(cask + Vector3.UP * y + turn.z * 0.515, Vector3(0.35, 0.1, 0.064), IRON, turn)
		art.oval(cask + Vector3.UP * 1.18, Vector3.ONE * 1.01 * Vector3(1, 0.09, 1), EDGE)
		art.solid(cask + Vector3.UP * 0.60, Vector3(0.91, 1.19, 0.91))


func _rack(kind: String, at: Vector3) -> void:
	art.solid(at + Vector3.UP * 1.19, Vector3(3.0, 2.38, 0.63))
	for side in [-1, 1]:
		art.box(at + Vector3(side * 1.38, 1.31, 0), Vector3(0.21, 2.62, 0.22), EDGE)
		art.box(at + Vector3(side * 1.38, 0.12, 0), Vector3(0.28, 0.24, 1.55), OAK)
		art.oval(at + Vector3(side * 1.38, 2.65, 0), Vector3.ONE * 0.32, BRASS)
	for y in [0.35, 2.41]:
		art.box(at + Vector3.UP * y, Vector3(3.1, 0.15, 0.24), OAK)
	match kind:
		"net":
			for i in 11:
				var x := (i - 5) * 0.234
				art.box(at + Vector3(x, 1.38, 0), Vector3(0.038, 2.08, 0.036), ROPE)
				art.oval(at + Vector3(x, 0.32, 0.13), Vector3(0.15, 0.28, 0.15), RED if i % 2 else BRASS)
			for i in 8:
				art.box(at + Vector3(0, 0.52 + i * 0.23, 0.027), Vector3(2.74, 0.035, 0.034), CYAN if i % 3 else PAPER)
		"loom":
			for i in 16:
				art.box(at + Vector3((i - 7.5) * 0.14, 1.38, 0), Vector3(0.031, 2.06, 0.033), PAPER)
			for i in 10:
				art.box(at + Vector3(0, 0.51 + i * 0.13, 0.023), Vector3(2.19, 0.129, 0.071), [cloth, PAPER, cloth, BRASS, INK][i % 5])
			art.box(at + Vector3(0.36, 1.81, 0.09), Vector3(1.08, 0.12, 0.09), CLAY, Basis(Vector3.BACK, -0.16))
		"kite":
			for i in 11:
				var width := 2.16 - absf(i - 5.0) * 0.36
				art.box(at + Vector3(0, 0.56 + i * 0.165, 0.04), Vector3(width, 0.18, 0.05), [cloth, BRASS, RED, RED][i % 4])
			art.box(at + Vector3(0, 1.38, 0.12), Vector3(0.073, 2.09, 0.089), ROPE)
			art.box(at + Vector3(0, 1.38, 0.12), Vector3(2.35, 0.083, 0.089), ROPE)
			for side in [-1, 1]:
				art.box(at + Vector3(side * 0.49, 1.38, 0.19), Vector3(0.33, 0.33, 0.07), PAPER, Basis(Vector3.BACK, PI / 4))


func _press(at: Vector3) -> void:
	art.solid(at + Vector3.UP * 1.13, Vector3(2.77, 2.26, 0.95))
	for side in [-1, 1]:
		art.box(at + Vector3(side * 1.12, 1.21, 0), Vector3(0.26, 2.43, 0.52), EDGE)
		art.box(at + Vector3(side * 1.12, 0.17, 0), Vector3(0.39, 0.35, 1.42), OAK)
	for y in [0.68, 2.19]:
		art.box(at + Vector3.UP * y, Vector3(2.98, 0.27, 1.02), OAK)
	for i in 5:
		art.box(at + Vector3(0, 0.85 + 0.081 * i, 0), Vector3(1.83, 0.075, 0.95), ROPE if i % 2 else CLAY)
	art.box(at + Vector3.UP * 1.31, Vector3(1.86, 0.23, 0.9), EDGE)
	for i in 10:
		art.box(at + Vector3.UP * (1.47 + i * 0.13), Vector3(0.21, 0.14, 0.21), IRON, Basis(Vector3.UP, 0.51 * i))
	art.box(at + Vector3.UP * 2.64, Vector3(1.65, 0.17, 0.19), BRASS, Basis(Vector3.UP, 0.58))


func _wheel(kind: String, at: Vector3) -> void:
	art.solid(at + Vector3.UP * 1.14, Vector3(2.62, 2.27, 0.92))
	for side in [-1, 1]:
		art.box(at + Vector3(side * 0.68, 0.73, -0.37), Vector3(0.28, 1.46, 0.46), EDGE)
		art.box(at + Vector3(side * 0.68, 0.14, -0.19), Vector3(0.45, 0.28, 1.38), OAK)
	art.box(at + Vector3(0, 1.32, -0.39), Vector3(1.81, 0.36, 0.39), EDGE)
	var hub := Node3D.new()
	hub.name = "DriveWheel"
	hub.position = at + Vector3.UP * 1.33
	art.site.add_child(hub)
	var rim := Art.new(hub)
	for i in 18:
		var turn := Basis(Vector3.BACK, TAU * i / 18)
		rim.box(turn.y * 1.0, Vector3(0.38, 0.18, 0.24), OAK, turn)
		if i % 2 == 0:
			var reach := 1.28 if kind == "helm" else 1.0
			rim.box(turn.y * (reach * 0.5), Vector3(0.1, reach, 0.12), EDGE, turn)
		if kind == "gear":
			rim.box(turn.y * 1.15, Vector3(0.21, 0.21, 0.19), BRASS, turn)
		else:
			rim.oval(turn.y * 1.0 + Vector3.BACK * 0.13, Vector3.ONE * 0.084, BRASS)
	rim.oval(Vector3.ZERO, Vector3(0.53, 0.53, 0.55), BRASS)
	rim.finish()
	if kind == "gear" and motion > 0:
		var turn := hub.create_tween().set_loops()
		turn.tween_property(hub, "rotation:z", TAU, 11.0 / motion).from(0.0)


func _oven(at: Vector3) -> void:
	art.solid(at + Vector3.UP * 1.07, Vector3(2.52, 2.14, 1.93))
	art.box(at + Vector3.UP * 0.38, Vector3(2.84, 0.76, 2.13), Color("7a6d63"), Basis.IDENTITY, 1)
	art.oval(at + Vector3.UP * 0.95, Vector3(2.83, 2.79, 2.12), CLAY)
	art.box(at + Vector3(0, 1.13, 0.85), Vector3(1.77, 0.74, 0.41), IRON)
	for i in range(-5, 6):
		var arc := Basis(Vector3.BACK, i * PI / 11.0)
		art.box(at + Vector3(0, 0.80, 1.04) + arc.y * 0.86, Vector3(0.28, 0.27, 0.25), ROPE, arc)
	for i in 6:
		art.oval(at + Vector3((i - 2.5) * 0.18, 0.96, 1.093), Vector3(0.21, 0.39 + 0.28 * sin(i), 0.08), BRASS if i % 2 else RED)
	art.box(at + Vector3(0, 2.49, -0.42), Vector3(0.71, 1.55, 0.66), CLAY, Basis.IDENTITY, 1)
	art.box(at + Vector3(0, 3.26, -0.42), Vector3(0.94, 0.17, 0.88), EDGE)
	var glow := OmniLight3D.new()
	glow.position = at + Vector3(0, 1.09, 1.36)
	glow.light_color = Color("ff883a")
	glow.light_energy = 1.12
	glow.omni_range = 3.3
	art.site.add_child(glow)


func _lens(at: Vector3) -> void:
	art.solid(at + Vector3.UP * 0.75, Vector3(1.57, 1.5, 1.52))
	for n in 3:
		var tilt := Basis(Vector3.UP, n * TAU / 3) * Basis(Vector3.BACK, 0.46)
		art.box(at + Vector3.UP * 1.58 - tilt.y * 0.88, Vector3(0.14, 1.76, 0.14), OAK, tilt)
	var lens := at + Vector3.UP * 1.73
	var turn := Basis(Vector3.UP, 0.51) * Basis(Vector3.BACK, 0.36)
	for i in 6:
		var width := 0.24 + i * 0.058
		var p := lens + turn.x * (i - 2.5) * 0.37
		art.box(p, Vector3(0.38, width, width), BRASS if i % 2 else IRON, turn)
		if i == 5: art.oval(p + turn.x * 0.2, Vector3(0.12, width, width), CYAN, turn)


func _gauge(at: Vector3) -> void:
	art.solid(at + Vector3.UP * 1.28, Vector3(2.74, 2.56, 0.69))
	art.box(at + Vector3(0, 1.28, -0.23), Vector3(2.74, 2.56, 0.29), INK)
	for i in 5:
		var p := at + Vector3.RIGHT * (i - 2) * 0.49
		art.box(p + Vector3.UP * 1.27, Vector3(0.053, 2.39, 0.084), ROPE)
		for step in 10:
			art.box(p + Vector3(0.11, 0.19 + step * 0.24, 0), Vector3(0.16 if step % 3 else 0.25, 0.031, 0.062), PAPER)
		art.oval(p + Vector3.UP * (1.21 + sin(i * 1.37) * 0.78), Vector3(0.32, 0.39, 0.24), RED if i == 3 else BRASS)
	for y in [0.12, 2.52]:
		art.box(at + Vector3.UP * y, Vector3(3.11, 0.24, 0.63), OAK)
