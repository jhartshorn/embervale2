extends RefCounted
## Two stops on the high road. Keep the east-west driftway open between
## the working yards, including when the fold gate swings back.
const Art := preload("res://src/world/authored_settlement_art.gd")
const OAK := Color("915534")
const TIMBER := Color("52372d")
const SCARLET := Color("c03625")
const CREAM := Color("fff1bd")
const GOLD := Color("ffbb41")
const COPPER := Color("c16a32")
const TEAL := Color("278888")
const SLATE := Color("585a69")
const STONE := Color("92887e")
const IRON := Color("34303a")
const CONTACTS := {"cloudfold": Vector3(-0.6, 0, -4.0), "star_ring": Vector3(-0.8, 0, -4.2)}


static func build(id: String, art: Art, changed: bool, motion: float) -> Vector3:
	if id == "cloudfold":
		_shieling(art, Vector3(-5.0, 0, -7.8))
		_fold(art, changed)
		_wool_rack(art, Vector3(4.6, 0, 4.6))
		_sheep(art, Vector3(-6, 0, 4.2), 0.44, 1.1)
		_sheep(art, Vector3(-4.3, 0, 4.4), -0.72, 0.74)
		for foot in [Vector3(-9, 0, -4), Vector3(-7, 0, 5), Vector3(10, 0, -4.3), Vector3(7.2, 0, 5.2)]:
			_heather(art, foot)
		var edda: Vector3 = CONTACTS.cloudfold
		var shepherd := Art.resident(art.site, edda, "Edda", "Ranger", -0.18)
		shepherd.get_node("Routine").speed_scale = motion
		shepherd.get_node("Routine").active = motion > 0.0
		var crook := edda + Vector3(-0.65, 0, -0.05)
		art.box(crook + Vector3.UP * 1.02, Vector3(0.075, 2.05, 0.075), OAK)
		_arc(art, crook + Vector3(-0.2, 2.04, 0), Basis.IDENTITY, 0.2, -PI * 0.5, 2.1, 8, 0.074, OAK)
		return edda
	_star_ring(art, changed, motion)
	return CONTACTS.star_ring


static func _shieling(art: Art, at: Vector3) -> void:
	var wall := Vector3(6.2, 2.5, 4.8)
	art.box(at + Vector3.UP * 1.21, wall, Color("d2c39e"), Basis.IDENTITY, 1)
	art.solid(at + Vector3.UP * 1.21, wall)
	for side in [-1, 1]:
		for end in [-1, 1]:
			art.box(at + Vector3(3.03 * side, 1.3, 2.36 * end), Vector3(0.27, 2.7, 0.29), TIMBER)
		var slope := Basis(Vector3.BACK, -0.46 * side)
		var pitch := at + Vector3(1.78 * side, 3.26, 0)
		art.box(pitch, Vector3(4.1, 0.36, 6.1), TIMBER, slope)
		art.box(pitch + Vector3.UP * 0.21, Vector3(4.13, 0.36, 6.13), Color("708334"), slope, 2)
		# Clumps of live turf following the pitch of each roof face.
		for i in 66:
			var pos := pitch + slope * Vector3((i % 6 - 2.5) * 0.63, 0.36, (floori(i / 6.0) - 5.0) * 0.54)
			art.oval(pos, Vector3(1.13, 0.35 + sin(i * 8) * 0.12, 0.94),
				[Color("688236"), Color("8f9a3b"), Color("859637")][(i * i + i / 6) % 3], slope)
		for z in [-3.04, 3.04]:
			art.box(pitch + Vector3(0, 0.08, z), Vector3(4.7, 0.22, 0.2), OAK, slope)
		var light := at + Vector3(side * 1.9, 1.42, 2.46)
		art.box(light, Vector3(1.15, 1.04, 0.12), TIMBER)
		art.box(light + Vector3.BACK * 0.08, Vector3(0.94, 0.82, 0.08), GOLD)
		art.box(light + Vector3.BACK * 0.15, Vector3(1.01, 0.1, 0.06), TIMBER)
		art.box(light + Vector3.BACK * 0.15, Vector3(0.1, 0.95, 0.06), TIMBER)
		art.box(light + Vector3(0, -0.55, 0.16), Vector3(1.45, 0.14, 0.38), OAK)
	for i in 8:
		art.box(at + Vector3(0, 2.5 + i * 0.21, 0), Vector3(5.9 - i * 0.76, 0.22, 4.8), OAK)
	art.box(at + Vector3(0, 2.46, 2.47), Vector3(6.4, 0.21, 0.24), TIMBER)
	art.box(at + Vector3(0, 1.1, 2.48), Vector3(1.54, 2.25, 0.19), TIMBER)
	for i in 6:
		art.box(at + Vector3((i - 2.5) * 0.2, 1, 2.61), Vector3(0.185, 2.0, 0.12), SCARLET)
	for y in [0.43, 1.68]:
		art.box(at + Vector3(0, y, 2.72), Vector3(1.26, 0.12, 0.11), OAK)
	art.oval(at + Vector3(0.42, 0.91, 2.8), Vector3.ONE * 0.15, GOLD)
	var chimney := at + Vector3(-1.45, 3.67, -0.96)
	art.box(chimney, Vector3(0.81, 3.51, 0.8), STONE, Basis.IDENTITY, 1)
	art.box(chimney + Vector3.UP * 1.7, Vector3(0.98, 0.23, 0.96), SLATE)
	art.box(chimney + Vector3.UP * 1.82, Vector3(0.54, 0.06, 0.53), IRON)
	_ram_pennant(art, at + Vector3(-3.82, 0, 1.0))


static func _ram_pennant(art: Art, at: Vector3) -> void:
	art.box(at + Vector3.UP * 2.37, Vector3(0.15, 4.74, 0.16), TIMBER)
	art.box(at + Vector3.UP * 4.32, Vector3(1.83, 0.15, 0.18), OAK)
	art.oval(at + Vector3.UP * 4.79, Vector3.ONE * 0.32, GOLD)
	var flag := at + Vector3(0, 3.32, 0.12)
	art.box(flag, Vector3(1.45, 2, 0.09), SCARLET, Basis.IDENTITY, 2)
	art.box(flag + Vector3(0, -0.77, 0), Vector3(1.44, 0.12, 0.13), GOLD)
	art.oval(flag + Vector3.BACK * 0.11, Vector3(0.54, 0.82, 0.14), CREAM)
	for side in [-1, 1]:
		_arc(art, flag + Vector3(0.34 * side, 0.19, 0.10), Basis.IDENTITY, 0.22, -2.4, 2.4, 9, 0.12, CREAM)
		art.oval(flag + Vector3(0.13 * side, 0.06, 0.18), Vector3.ONE * 0.087, IRON)


static func _fold(art: Art, open: bool) -> void:
	var corners := [Vector3(2, 0, -3.7), Vector3(1.1, 0, -3.7), Vector3(1.1, 0, -9.8),
		Vector3(9.7, 0, -9.8), Vector3(9.7, 0, -3.7), Vector3(4.4, 0, -3.7)]
	for n in range(1, corners.size()):
		var a: Vector3 = corners[n - 1]
		var b: Vector3 = corners[n]
		var rot := Basis(Vector3.UP, -atan2(b.z - a.z, b.x - a.x))
		var count := ceili(a.distance_to(b) / 0.9)
		var length := a.distance_to(b) / count
		art.solid((a + b) * 0.5 + Vector3.UP * 0.41, Vector3(a.distance_to(b), 0.82, 0.54), rot)
		for i in count:
			var pos := a.lerp(b, (i + 0.5) / count)
			for course in 3:
				art.box(pos + Vector3.UP * (0.14 + course * 0.31), Vector3(length - 0.021, 0.31, 0.55 + 0.05 * sin(i)),
					[STONE, Color("7c756f"), Color("a99d8c")][(i + course) % 3], rot, 1)
			art.oval(pos + Vector3.UP * 0.94, Vector3(length, 0.2, 0.59), Color("818246"), rot)
	for x in [2.0, 4.4]:
		art.box(Vector3(x, 0.74, -3.7), Vector3(0.24, 1.49, 0.24), TIMBER)
		art.box(Vector3(x, 1.4, -3.7), Vector3(0.32, 0.12, 0.32), GOLD)
	var swing := Basis(Vector3.UP, 1.42 if open else 0.0)
	var gate := Vector3(2, 0.6, -3.7) + swing * Vector3.RIGHT * 1.2
	for i in 7:
		art.box(gate + swing * Vector3.RIGHT * ((i - 3) * 0.32), Vector3(0.18, 1, 0.13), OAK, swing)
	for y in [-0.34, 0.34]:
		art.box(gate + swing * Vector3(0, y, 0.11), Vector3(2.25, 0.14, 0.14), TIMBER, swing)
	art.solid(gate, Vector3(2.24, 1.2, 0.18), swing)
	_ram_pennant(art, Vector3(9.7, 0, -3.7))
	for x in [1.2, 9.6]:
		art.box(Vector3(x, 1.7, -9.6), Vector3(0.22, 3.4, 0.22), TIMBER)
	art.box(Vector3(5.4, 3.07, -9.6), Vector3(8.9, 0.21, 0.25), OAK)
	if open:
		for i in 7:
			var panel := Vector3(1.8 + 1.2 * i, 2, -9.49)
			art.box(panel, Vector3(1.19, 2.12, 0.08), SCARLET, Basis.IDENTITY, 2)
			for y in [-0.76, 0.76]:
				art.box(panel + Vector3(0, y, 0.05), Vector3(1.19, 0.18, 0.04), CREAM)
			var diamond := Basis(Vector3.BACK, PI / 4)
			art.box(panel + Vector3.BACK * 0.06, Vector3(0.8, 0.8, 0.05), CREAM, diamond)
			art.box(panel + Vector3.BACK * 0.09, Vector3(0.42, 0.42, 0.05), SCARLET, diamond)
	_sheep(art, Vector3(3.8, 0, -7.4), 0.21, 1.08)
	_sheep(art, Vector3(6, 0, -5.4), -0.63, 1.12)
	_sheep(art, Vector3(7.65, 0, -5.3), -1.14, 0.7)
	_sheep(art, Vector3(8, 0, -7.6), -1.82, 0.96)
	_sheep(art, Vector3(4.32 if open else 3.4, 0, -5.31), -0.21, 0.83)


static func _sheep(art: Art, at: Vector3, yaw: float, size: float) -> void:
	var turn := Basis(Vector3.UP, yaw)
	var pose := Transform3D(turn.scaled(Vector3.ONE * size), at)
	art.oval(pose * Vector3(0, 0.79, 0), Vector3(1.09, 1.08, 1.48) * size, CREAM, turn)
	for i in 9:
		var t := TAU * i / 9.0
		art.oval(pose * Vector3(0.32 * sin(t), 0.88, 0.46 * cos(t)), Vector3.ONE * 0.61 * size, Color("fff5d9"))
	for side in [-1, 1]:
		for end in [-1, 1]:
			art.box(pose * Vector3(side * 0.27, 0.24, end * 0.36), Vector3(0.15, 0.48, 0.15) * size, IRON, turn)
		art.oval(pose * Vector3(side * 0.38, 1.06, 0.66), Vector3(0.48, 0.17, 0.23) * size,
			IRON, turn * Basis(Vector3.BACK, -side * 0.34))
		art.oval(pose * Vector3(side * 0.15, 0.97, 0.99), Vector3.ONE * 0.107 * size, CREAM)
		art.oval(pose * Vector3(side * 0.15, 0.97, 1.027), Vector3.ONE * 0.07 * size, IRON)
	art.oval(pose * Vector3(0, 0.92, 0.78), Vector3(0.58, 0.74, 0.55) * size, IRON, turn)
	art.oval(pose * Vector3(0, 1.23, 0.7), Vector3(0.72, 0.35, 0.65) * size, Color("fff8e0"), turn)
	art.oval(pose * Vector3(0, 0.72, 1), Vector3(0.31, 0.18, 0.15) * size, Color("bf8172"), turn)
	art.oval(pose * Vector3(0, 0.51, 0.71), Vector3.ONE * 0.21 * size, GOLD)
	art.solid(pose * Vector3(0, 0.6, 0), Vector3(0.83, 1.18, 1.21) * size, turn)


static func _wool_rack(art: Art, at: Vector3) -> void:
	for side in [-1, 1]:
		art.box(at + Vector3.RIGHT * side * 2.15 + Vector3.UP, Vector3(0.16, 2.13, 0.17), TIMBER)
	art.box(at + Vector3.UP * 1.83, Vector3(4.74, 0.14, 0.14), OAK)
	art.solid(at + Vector3.UP * 0.95, Vector3(4.5, 1.9, 0.25))
	for i in 8:
		var dye: Color = [SCARLET, GOLD, TEAL, CREAM, Color("99385c"), SCARLET, TEAL, GOLD][i]
		var skein := at + Vector3((i - 3.5) * 0.5, 1.23, 0)
		art.oval(skein, Vector3(0.49, 1.53, 0.45), dye)
		art.box(skein, Vector3(0.46, 0.13, 0.44), CREAM)
		art.oval(skein + Vector3(0, -1.02, 0.69 + 0.25 * sin(i)), Vector3.ONE * 0.48, dye)
	# Turned spindles in a slatted basket at the end of the rack.
	var basket := at + Vector3(-2.89, 0, 0.13)
	for i in 12:
		var stave := Basis(Vector3.UP, i * TAU / 12)
		art.box(basket + stave.z * 0.36 + Vector3.UP * 0.34, Vector3(0.17, 0.69, 0.09), OAK, stave)
	_arc(art, basket + Vector3.UP * 0.54, Basis(Vector3.RIGHT, PI / 2), 0.41, 0, TAU, 12, 0.055, TIMBER)
	for i in 3:
		var spindle := Basis(Vector3.BACK, (1 - i) * 0.36)
		art.box(basket + spindle.y * 0.83, Vector3(0.06, 1.54, 0.06), OAK, spindle)
		art.oval(basket + spindle.y * 1.16, Vector3(0.24, 0.5, 0.25), [SCARLET, CREAM, TEAL][i], spindle)
		art.oval(basket + spindle.y * 0.97, Vector3(0.36, 0.1, 0.36), TIMBER, spindle)


static func _star_ring(art: Art, lit: bool, motion: float) -> void:
	# The front half has collapsed, keeping the road and sightline open.
	for i in 12:
		var angle := TAU * i / 12
		var stone := Basis(Vector3.UP, angle)
		var at := -stone.z * 9.94
		if absf(at.z) < 3: continue
		var h: float = [4.6, 5.24, 3.9, 0.0, 2.75, 2.1, 1.1, 1.6, 2.24, 0.0, 4.32, 5.66][i]
		_monolith(art, at, stone * Basis(Vector3.BACK, 0.13 * sin(2.6 * i)), h, lit)
		_heather(art, at + stone.x * 1.65)
		if i in [5, 7]:
			var fallen := at - stone.x * 2.93
			art.box(fallen + Vector3.UP * 0.44, Vector3(3.34, 1.02, 1.35), STONE, stone, 1)
			art.solid(fallen + Vector3.UP * 0.44, Vector3(3.34, 1.02, 1.35), stone)
			for side in [-1, 1]:
				art.box(fallen + Vector3.UP * 0.44 + stone.x * side, Vector3(0.17, 1.07, 1.39), COPPER, stone)
	for n in 56:
		var bearing := Basis(Vector3.UP, TAU * n / 56)
		var mark := bearing.z * 7.8
		if absf(mark.z) < 3.2: continue
		art.box(mark, Vector3(0.76, 0.11, 0.61), SLATE if n % 2 else STONE, bearing, 1)
		art.box(mark + Vector3.UP * 0.061, Vector3(0.081, 0.024, 0.33), GOLD if lit else COPPER, bearing)
	var base := Vector3(0.04, 0, -6.0)
	var frame := Basis(Vector3.UP, -0.45)
	for i in 3:
		var width := 4.1 - i * 0.52
		art.box(base + Vector3.UP * (0.19 + i * 0.35), Vector3(width, 0.37, width * 0.63),
			[SLATE, COPPER, Color("345363")][i], frame, 2)
	art.solid(base + Vector3.UP * 0.53, Vector3(3.74, 1.06, 2.31), frame)
	for side in [-1, 1]:
		var post: Vector3 = base + frame.x * 2.72 * side
		art.box(post + Vector3.UP * 1.93, Vector3(0.25, 3.84, 0.25), COPPER, frame)
		art.box(post + Vector3.UP * 0.67, Vector3(0.81, 1.44, 0.9), SLATE, frame, 1)
		art.solid(post + Vector3.UP * 1.62, Vector3(0.67, 3.3, 0.72), frame)
		art.oval(post + Vector3.UP * 3.54, Vector3.ONE * 0.54, GOLD)
	# An engraved wheel at hand height sits at the foot of the instrument.
	var dial := base + frame * Vector3(0, 1.19, 1.26)
	var face := frame * Basis(Vector3.RIGHT, -0.78)
	_arc(art, dial, face, 0.53, 0, TAU, 16, 0.1, GOLD)
	for i in 4:
		var spoke := face * Basis(Vector3.BACK, i * PI / 4.0)
		art.box(dial, Vector3(1.35, 0.084, 0.09), COPPER, spoke)
	art.oval(dial, Vector3.ONE * 0.29, TEAL)
	_armillary(art, base + Vector3.UP * 3.53, frame, lit, motion)


static func _monolith(art: Art, foot: Vector3, lean: Basis, height: float, lit: bool) -> void:
	var centre := foot + lean.y * (height * 0.5 - 0.16)
	art.box(centre, Vector3(1.94, height + 0.13, 1.22), SLATE, lean, 2)
	art.box(centre, Vector3(1.26, height + 0.35, 1.64), Color("72757f"), lean, 2)
	art.solid(centre, Vector3(1.88, height + 0.15, 1.48), lean)
	for side in [-1, 1]:
		art.box(centre + lean.x * side * 0.7, Vector3(0.47, height, 1.45), Color("69717c"), lean, 2)
	art.box(centre + lean.y * (height * 0.5 - 0.35), Vector3(2.12, 0.18, 1.73), STONE, lean, 1)
	if height < 2.6: return
	for d in [-1, 1]:
		var face := centre + lean * Vector3(0, 0.28, 0.83 * d)
		art.box(face, Vector3(1.07, 1.07, 0.06), IRON, lean * Basis(Vector3.BACK, PI / 4))
		_star(art, face + lean.z * d * 0.063, lean, 0.60, Color("75ffed") if lit else COPPER)
		for k in 3:
			art.box(face + lean.y * (-0.88 - k * 0.175), Vector3(0.58 - k * 0.14, 0.063, 0.08),
				GOLD if lit else IRON, lean)


static func _armillary(art: Art, at: Vector3, frame: Basis, lit: bool, motion: float) -> void:
	var ring := Node3D.new()
	ring.name = "StarWheel"
	ring.transform = Transform3D(frame, at)
	art.site.add_child(ring)
	var rim := Art.new(ring)
	_arc(rim, Vector3.ZERO, Basis.IDENTITY, 2.68, 0, TAU, 40, 0.23, COPPER)
	_arc(rim, Vector3.ZERO, Basis.IDENTITY, 2.29, 0, TAU, 40, 0.105, GOLD)
	for i in 40:
		var turn := Basis(Vector3.BACK, TAU * i / 40)
		rim.box(turn.y * 2.46, Vector3(0.09, 0.43, 0.12), GOLD, turn)
		if i % 5 == 0:
			_star(rim, turn.y * 2.63 + Vector3.BACK * 0.17, turn, 0.43, Color("acfafa") if lit else TEAL)
	rim.finish()
	if lit and motion > 0.0:
		ring.ready.connect(func():
			var spin := ring.create_tween().set_loops()
			spin.tween_property(ring, "rotation:z", TAU, 36.0 / motion).from(0.0)
		, CONNECT_ONE_SHOT)
	# One tapering arc forms the large crescent. Brass pins carry the stars.
	var enamel := MeshInstance3D.new()
	enamel.name = "NightSky"
	var plate := CylinderMesh.new()
	plate.height = 0.16
	plate.top_radius = 2.35
	plate.bottom_radius = 2.35
	plate.radial_segments = 40
	plate.rings = 1
	var indigo := StandardMaterial3D.new()
	indigo.albedo_color = Color("192f51")
	plate.material = indigo
	enamel.mesh = plate
	enamel.transform = Transform3D(frame * Basis(Vector3.RIGHT, PI * 0.5), at - frame.z * 0.17)
	art.site.add_child(enamel)
	for i in 32:
		var bearing := frame * Basis(Vector3.BACK, 2.4 * i)
		var pin := at + bearing.y * sqrt((i + 1) * 0.14) - frame.z * 0.08
		art.oval(pin, Vector3.ONE * (0.06 if i % 3 else 0.12), CREAM)
	var moon := at + frame.x * 0.43
	for i in 24:
		var t := (i + 0.5) / 24.0
		var arc := frame * Basis(Vector3.BACK, 0.15 + t * (PI + 0.72))
		var depth := 0.12 + 0.91 * sin(PI * t)
		art.box(moon + arc.y * (1.86 - depth * 0.5), Vector3(0.34, depth, 0.25),
			GOLD if i % 2 else Color("f89e32"), arc, 2)
	var points := [Vector2(-0.57, -2.13), Vector2(-0.54, -1.19), Vector2(0.89, -0.78),
		Vector2(1.46, 0.3), Vector2(0.43, 0.66), Vector2(0.9, 1.67), Vector2(0.67, 2.2)]
	var previous := Vector3.ZERO
	var light := art
	if lit:
		var stars := Node3D.new()
		stars.name = "Starlight"
		art.site.add_child(stars)
		light = Art.new(stars)
	for i in points.size():
		var p: Vector2 = points[i]
		var pos := at + frame * Vector3(p.x, p.y, 0.19)
		if i > 0:
			var path := pos - previous
			var axis := frame * Basis(Vector3.BACK, atan2(path.y, path.dot(frame.x)))
			light.box(pos.lerp(previous, 0.5), Vector3(path.length(), 0.047, 0.052), TEAL if not lit else Color("91fff1"), axis)
		if i > 0 and i < points.size() - 1:
			_star(light, pos, frame, 0.76 if i == 4 else 0.34, CREAM if lit else TEAL)
		previous = pos
	if lit:
		for i in 12:
			var ray := frame * Basis(Vector3.BACK, TAU * i / 12)
			_star(light, at + ray.y * 3.22, ray, 0.37 if i % 3 == 0 else 0.21, CREAM)
		var glow := StandardMaterial3D.new()
		glow.vertex_color_use_as_albedo = true
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		light.finish()
		light.site.get_node("Architecture").material_override = glow


static func _star(art: Art, pos: Vector3, frame: Basis, radius: float, colour: Color) -> void:
	for i in 4:
		var length := radius * (2.0 if i % 2 == 0 else 1.26)
		art.box(pos, Vector3(length, radius * 0.19, 0.11), colour, frame * Basis(Vector3.BACK, i * PI / 4))
	art.box(pos, Vector3(radius * 0.62, radius * 0.62, 0.15), colour, frame * Basis(Vector3.BACK, PI / 4))


static func _arc(art: Art, centre: Vector3, frame: Basis, radius: float,
		start: float, end: float, segments: int, width: float, colour: Color) -> void:
	var step := (end - start) / segments
	for i in segments:
		var basis := frame * Basis(Vector3.BACK, start + (i + 0.5) * step)
		var length := (2.0 * radius + width) * tan(step * 0.5)
		art.box(centre + basis.y * radius, Vector3(length, width, width), colour, basis, 2)


static func _heather(art: Art, foot: Vector3) -> void:
	for i in 9:
		var p := foot + Vector3(sin(i * 2.4), 0, cos(i * 2.4)) * sqrt(i * 0.13)
		art.oval(p + Vector3.UP * 0.21, Vector3(0.85, 0.68, 0.93), Color("617036"))
		for n in 3:
			var stem := Basis(Vector3.BACK, 0.38 * (n - 1))
			var top := p + stem.y * (0.64 + 0.18 * sin(i + n))
			art.oval(top, Vector3(0.18, 0.43, 0.19), [Color("d98abb"), Color("9c5a98"), CREAM][(i + n) % 3], stem)
