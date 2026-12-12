extends RefCounted
## The flood watch, net berth and lift share the town's existing mesh batches.
## Coordinates are local to the settlement, including on the far side of a rebase.

const Art := preload("res://src/world/authored_settlement_art.gd")
const OAK := Color("66412c")
const PLANK := Color("b67b45")
const IRON := Color("30404a")
const BRASS := Color("edac42")
const COPPER := Color("b86a36")
const LINEN := Color("ffe4ae")
const TEAL := Color("248887")
const CLAY := Color("c75337")
const STONE := Color("818683")


static func build(id: String, art: Art, floor_at: Callable, motion: float) -> void:
	match id:
		"mirecross":
			var watch: Vector3 = floor_at.call(Vector2(2, -13))
			_belfry(art, watch)
			# The three moss lamps listed in the Marshlight Room sit on
			# existing boardwalk posts, outside the route to the pilot gate.
			var dock: Vector3 = floor_at.call(Vector2(-7, 12))
			for post: Vector3 in [Vector3(-1.22, 0.7, -3.15), Vector3(1.22, 0.7, -1.05), Vector3(-1.22, 0.7, 3.15)]:
				_moss_lamp(art, dock + post)
		"reedharbor":
			var berth: Vector3 = floor_at.call(Vector2(-2.3, 9.85))
			_skiff(art, berth)
			# Repeat the skiff’s net floats across the mending rack and at the pier.
			for n in 11:
				var cork: Vector3 = floor_at.call(Vector2(15 + n * 0.41, 8.08))
				art.oval(cork + Vector3.UP * 2.39, Vector3.ONE * 0.26, CLAY if n % 3 == 0 else BRASS)
			var marker: Vector3 = floor_at.call(Vector2(-20.2, -17.8))
			art.pennant(marker, OAK, TEAL, 2.85)
			for n in 3:
				art.oval(marker + Vector3(0, 1.05 + 0.31 * n, 0), Vector3(0.39, 0.29, 0.39), CLAY if n == 1 else BRASS)
		"highwater":
			var lower: Vector3 = floor_at.call(Vector2(14, 0))
			var upper: Vector3 = floor_at.call(Vector2(5.35, -13.5))
			_lift(art, lower, upper, motion)


static func _beam(art: Art, a: Vector3, b: Vector3, width: float, colour: Color, height := 0.0, finish := 0) -> void:
	var up := Vector3.RIGHT if absf((b - a).normalized().y) > 0.99 else Vector3.UP
	art.box((a + b) * 0.5, Vector3(width, height if height > 0 else width, a.distance_to(b) + 0.01),
		colour, Basis.looking_at(b - a, up), finish)


static func _moss_lamp(art: Art, foot: Vector3) -> void:
	art.box(foot + Vector3.UP * 0.44, Vector3(0.14, 0.92, 0.14), OAK)
	art.oval(foot + Vector3.UP * 1.16, Vector3(0.53, 0.73, 0.53), Color("9df595"))
	for y in [0.88, 1.45]:
		art.box(foot + Vector3.UP * y, Vector3(0.44, 0.12, 0.44), IRON)
	art.oval(foot + Vector3.UP * 1.52, Vector3(0.28, 0.23, 0.28), COPPER)


static func _belfry(art: Art, base: Vector3) -> void:
	art.box(base + Vector3.UP * 0.16, Vector3(3.92, 0.48, 2.95), STONE, Basis.IDENTITY, 1)
	art.box(base + Vector3.UP * 0.42, Vector3(4.06, 0.16, 3.05), PLANK)
	art.solid(base + Vector3.UP * 0.25, Vector3(4, 0.5, 3))
	for side: int in [-1, 1]:
		for end: int in [-1, 1]:
			var post := base + Vector3(side * 1.58, 0, end * 1.05)
			art.box(post + Vector3.UP * 2.56, Vector3(0.29, 5.1, 0.29), OAK)
			art.solid(post + Vector3.UP * 2.56, Vector3(0.32, 5.1, 0.32))
			art.box(post + Vector3.UP * 0.7, Vector3(0.48, 0.5, 0.48), IRON)
			_beam(art, post + Vector3.UP * 3.81, post + Vector3(-side * 0.95, 4.86, 0), 0.18, PLANK)
			for n in 3:
				art.box(post + Vector3.UP * (1.2 + 0.45 * n), Vector3(0.33, 0.11, 0.33),
					CLAY if n == 2 else LINEN)
		art.box(base + Vector3(0, 4.87, side * 1.05), Vector3(4, 0.28, 0.32), OAK)
		art.box(base + Vector3(1.58 * side, 4.87, 0), Vector3(0.28, 0.28, 3.42), OAK)
		# Bound reed sheaves lean against each side of the watch.
		var bundle := base + Vector3(2.11 * side, 0, 0.5)
		for n in 7:
			var stalk := bundle + Vector3(0.19 * cos(n), 0, 0.21 * sin(n))
			_beam(art, stalk, stalk + Vector3(-0.22 * side, 1.46 + 0.14 * (n % 3), 0),
				0.13, [Color("adac55"), Color("c89448"), LINEN][n % 3])
		art.oval(bundle + Vector3(-0.12 * side, 0.84, 0), Vector3(0.73, 0.23, 0.73), TEAL)
	art.pitch_roof(base + Vector3.UP * 5.04, 4.55, 3.55, 1.33, Color("384f44"))
	art.box(base + Vector3.UP * 6.39, Vector3(0.22, 0.2, 3.98), COPPER)
	# Set the bell on the forward beam so its flared mouth reads below the eaves.
	var lip := base + Vector3(0, 2.71, 1.05)
	art.box(lip + Vector3.UP * 1.93, Vector3(0.32, 0.55, 0.32), IRON)
	art.oval(lip + Vector3.UP * 1.19, Vector3(1.42, 1.44, 1.42), BRASS)
	for i in 10:
		var face := Basis(Vector3.UP, i * TAU / 10)
		art.box(lip + face * Vector3(0, 0.58, 0.74), Vector3(0.61, 1.17, 0.15), BRASS,
			face * Basis(Vector3.RIGHT, -0.29), 2)
		art.box(lip + face * Vector3(0, 0.06, 0.90), Vector3(0.64, 0.18, 0.23), COPPER, face)
	art.oval(lip - Vector3.UP * 0.13, Vector3.ONE * 0.45, IRON)
	_beam(art, lip, lip + Vector3(-0.38, -1.55, 0.4), 0.06, LINEN)
	art.oval(lip + Vector3(-0.38, -1.55, 0.4), Vector3(0.15, 0.36, 0.15), CLAY)


static func _skiff(art: Art, base: Vector3) -> void:
	# A boat ashore on trestles. Each station gives length, sheer and half-beam.
	var rail: Array[Vector3] = [Vector3(-2.57, 1.56, 0.52), Vector3(-1.58, 1.35, 0.85),
		Vector3(0, 1.31, 0.99), Vector3(1.58, 1.41, 0.77), Vector3(2.81, 1.92, 0)]
	art.solid(base + Vector3(0, 0.82, 0), Vector3(5.03, 1.38, 1.62))
	art.box(base + Vector3(-0.13, 0.75, 0), Vector3(4.3, 0.16, 1.15), OAK)
	art.box(base + Vector3(-2.51, 1.21, 0), Vector3(0.16, 0.76, 1.05), TEAL)
	for side: int in [-1, 1]:
		for i in range(1, rail.size()):
			var a := rail[i - 1] * Vector3(1, 1, side)
			var b := rail[i] * Vector3(1, 1, side)
			for n in 3:
				var shift := Vector3(0, -0.57 + n * 0.24, side * (n - 2) * 0.09)
				_beam(art, base + a + shift, base + b + shift, 0.17, [OAK, PLANK, TEAL][n], 0.29)
			_beam(art, base + a, base + b, 0.13, LINEN)
		art.box(base + Vector3(side * 1.52, 0.56, 0), Vector3(0.26, 0.23, 2.47), PLANK)
		for end: int in [-1, 1]:
			art.box(base + Vector3(side * 1.52, 0.27, end * 0.89), Vector3(0.19, 0.8, 0.2), OAK,
				Basis(Vector3.RIGHT, -end * 0.45))
	for x in [-1.54, -0.23, 1.24]:
		art.box(base + Vector3(x, 1.16, 0), Vector3(0.39, 0.13, 1.68), PLANK)
	var mast := base + Vector3(0.45, 0, 0)
	art.box(mast + Vector3.UP * 2.81, Vector3(0.14, 4.1, 0.14), OAK)
	_beam(art, mast + Vector3.UP * 4.62, base + rail[0], 0.036, LINEN)
	_beam(art, mast + Vector3(-0.23, 4.64, 0), mast + Vector3(1.88, 4.16, 0.36), 0.1, OAK)
	# Overlapping canvas strips belly out from the spar. A few were replaced
	# with patches cut from old blue and ochre sails.
	for n in 8:
		var t := n / 7.0
		var edge := mast + Vector3(0, 4.46 - t * 2.24, 0.06)
		var tip := mast + Vector3(1.72 + 0.54 * t, 4.06 - 1.96 * t, 0.35 + 0.21 * t)
		var seam := edge.lerp(tip, 0.53) + Vector3.BACK * (0.17 * sin(PI * t))
		_beam(art, edge, seam, 0.11, TEAL if n in [1, 6, 7] else LINEN, 0.36, Art.CLOTH)
		_beam(art, seam, tip, 0.11, [LINEN, TEAL, LINEN, BRASS, BRASS, LINEN, TEAL, TEAL][n], 0.36, Art.CLOTH)
	_beam(art, mast + Vector3(0, 2.08, 0), mast + Vector3(2.38, 1.93, 0.58), 0.1, OAK)
	# Drying net along the far gunwale with cork floats and clay weights.
	var start := base + Vector3(-2.33, 2.69, -0.91)
	_beam(art, start, start + Vector3(0, -2.7, 0), 0.11, OAK)
	_beam(art, start, mast + Vector3.UP * 2.69, 0.08, PLANK)
	for n in 10:
		var knot := start + Vector3(0.29 * n, 0, 0.095 * n)
		_beam(art, knot, knot - Vector3.UP * 1.23, 0.035, LINEN)
		art.oval(knot, Vector3.ONE * 0.16, CLAY if n % 3 == 0 else BRASS)
		if n % 2 == 0: art.oval(knot - Vector3.UP * 1.23, Vector3(0.13, 0.21, 0.13), COPPER)
	for n in 5:
		var knot := start - Vector3.UP * (0.24 * n + 0.23)
		_beam(art, knot, knot + Vector3(2.64, 0, 0.86), 0.036, LINEN)


static func _lift(art: Art, lower: Vector3, upper: Vector3, motion: float) -> void:
	var along := ((lower - upper) * Vector3(1, 0, 1)).normalized()
	var turn := Basis(along, Vector3.UP, along.cross(Vector3.UP))
	var near_wheel := _headframe(art, lower, turn, 6.45)
	var far_wheel := _headframe(art, upper, turn, 7.35)
	var a := lower + Vector3.UP * 7.17
	var b := upper + Vector3.UP * 8.07
	var rope := Curve3D.new()
	rope.add_point(a)
	var last := a
	for i in range(1, 13):
		var t := i / 12.0
		var point := a.lerp(b, t) - Vector3.UP * sin(t * PI) * 0.96
		_beam(art, last, point, 0.098, IRON)
		var shift := turn.z * 0.058
		_beam(art, last + shift, point + shift, 0.033, Color("5ac3d7"))
		rope.add_point(point)
		last = point
	_beam(art, a - Vector3.UP * 1.44, b - Vector3.UP * 1.44, 0.07, IRON)
	# Keep the sling vertical even as the truck rides over the low point.
	# The site owns the tween, so leaving the uplands also stops the haul.
	var truck := Node3D.new()
	truck.name = "FreightSling"
	art.site.add_child(truck)
	var cargo := Art.new(truck)
	_carrier(cargo, Vector3.ZERO, turn)
	cargo.finish()
	var length := rope.get_baked_length()
	var haul := func(distance: float):
		truck.position = rope.sample_baked(distance)
		var spin := turn * Basis(Vector3.BACK, distance / 0.72)
		near_wheel.basis = spin
		far_wheel.basis = spin
	haul.call(2.7 if motion > 0.0 else length / 3)
	if motion <= 0.0: return
	truck.ready.connect(func():
		var ride := truck.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		for limit: float in [length - 2.7, 2.7]:
			ride.tween_method(haul, length - limit, limit, 12.0 / motion)
			ride.tween_interval(2.0)
	, CONNECT_ONE_SHOT)


static func _headframe(art: Art, base: Vector3, turn: Basis, height: float) -> Node3D:
	var axle := base + Vector3.UP * height
	for side: int in [-1, 1]:
		var leg := base + turn.x * side * 1.12
		art.box(leg + Vector3.UP * 0.36, Vector3(1.1, 0.87, 2.46), STONE, turn, 1)
		art.solid(leg + Vector3.UP * 0.36, Vector3(1.1, 0.87, 2.46), turn)
		for end: int in [-1, 1]:
			_beam(art, leg + turn * Vector3(0, 0.68, end * 0.89),
				axle + turn * Vector3(0, 0.08, end * 0.41), 0.31, OAK)
		art.box(axle + turn.z * side * 0.44, Vector3(2.13, 0.38, 0.32), PLANK, turn)
		art.box(axle + turn.z * side * 0.63, Vector3(0.41, 0.45, 0.17), BRASS, turn)
	art.box(base + Vector3.UP * 2.65, Vector3(2.23, 0.21, 1.95), IRON, turn)
	art.solid(base + Vector3.UP * 2.28, Vector3(2.21, 4.6, 1.79), turn)
	var sheave := Node3D.new()
	sheave.position = axle
	art.site.add_child(sheave)
	var rim := Art.new(sheave)
	_wheel(rim, Vector3.ZERO, Basis.IDENTITY, 0.72)
	rim.finish()
	# A broad drum of braided line mounted between the two stone feet.
	var drum := base + Vector3.UP * 1.57
	_beam(art, drum - turn.z * 1.09, drum + turn.z * 1.09, 0.25, IRON)
	for n in 7:
		var cable := drum + turn.z * (n - 3) * 0.22
		art.oval(cable, Vector3(1.36, 1.36, 0.49), Color("4091a0") if n == 3 else IRON, turn)
	_wheel(art, drum + turn.z * 0.97, turn, 0.94)
	_wheel(art, drum - turn.z * 0.97, turn, 0.94)
	return sheave


static func _wheel(art: Art, centre: Vector3, turn: Basis, radius: float) -> void:
	for n in 12:
		var spoke := turn * Basis(Vector3.BACK, n * TAU / 12)
		art.box(centre + spoke.y * radius, Vector3(radius * 0.55, 0.14, 0.18), COPPER, spoke)
		if n % 2 == 0:
			art.box(centre + spoke.y * radius * 0.5, Vector3(0.11, radius, 0.14), BRASS, spoke)
	art.oval(centre, Vector3(0.47, 0.47, 0.63), BRASS, turn)


static func _carrier(art: Art, top: Vector3, turn: Basis) -> void:
	var base := top - Vector3.UP * 2.78
	art.box(top, Vector3(0.86, 0.31, 0.32), BRASS, turn)
	art.box(base, Vector3(2.02, 0.21, 1.57), IRON, turn)
	for side: int in [-1, 1]:
		var load_at := base + turn.x * side * 0.44
		art.box(load_at + Vector3.UP * 0.54, Vector3(0.84, 0.92, 1.29), PLANK, turn)
		art.box(load_at + Vector3.UP * 0.54, Vector3(0.15, 0.96, 1.31), CLAY, turn)
		for end: int in [-1, 1]:
			_beam(art, top + turn.x * side * 0.28, base + turn * Vector3(side * 0.97, 0, end * 0.75), 0.076, LINEN)
