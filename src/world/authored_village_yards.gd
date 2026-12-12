extends RefCounted
## Each yard is a small scene about the people who use it. Placement is local
## to a town's atlas point, including in towns that straddle an origin shift.

const Art := preload("res://src/world/authored_settlement_art.gd")
const RoofTiles := preload("res://src/world/authored_roof_tiles.gd")
const Planting := preload("res://src/world/authored_yard_planting.gd")
const Paths := preload("res://src/world/authored_yard_paths.gd")
const InnGarden := preload("res://src/world/authored_inn_garden.gd")
const WesternTrades := preload("res://src/world/authored_western_trades.gd")
const WaterTrades := preload("res://src/world/authored_water_trades.gd")
const DesertTrades := preload("res://src/world/authored_desert_trades.gd")
const OAK := Color("694634")
const HONEY := Color("bd8549")
const ROPE := Color("c4a573")
const SLATE := Color("475357")
const FLAX := Color("f9db95")
const EMBER := Color("bf4935")
const LAKE := Color("368486")
const MOSS := Color("557340")
const COPPER := Color("c87747")

var art: Art
var floor_at: Callable


func _init(target: Art, sample: Callable) -> void:
	art = target
	floor_at = sample


func _at(x: float, z: float) -> Vector3:
	return floor_at.call(Vector2(x, z))


func courtyard(id: String, motion := 1.0) -> void:
	match id:
		"wayfarers_rest":
			_stall(_at(8, -3.6), EMBER, "fruit")
			_stall(_at(12.6, -3.6), MOSS, "bread")
			_line(_at(1.9, -6), _at(6.1, -5.6), EMBER)
			_line(_at(6.1, -5.6), _at(14.8, -5.6), MOSS)
			_walled_bed(_at(9, -8.4), 8, EMBER)
			_walled_bed(_at(-9.3, 8.2), 6, FLAX)
			_walled_bed(_at(8.5, 10.6), 7, Color("906197"))
			art.cistern(_at(5.1, 9.3), [Color("ab9e7d"), Color("756859"), MOSS, OAK])
			_jars(_at(3.5, 10), COPPER)
			_jars(_at(-7.3, 5.9), MOSS)
			_trees([Vector2(-15, 4), Vector2(-17, 12), Vector2(-21, -8), Vector2(-7, -20),
				Vector2(4, -13), Vector2(13, -14), Vector2(23, -15), Vector2(13, 13)])
		"tidewatch":
			_stall(_at(11.7, -5.6), LAKE, "fish")
			_smoking_rack(_at(-9.8, 7.2))
			_line(_at(4.5, -5.3), _at(1.0, -6.0), LAKE)
			_line(_at(9, -6.8), _at(15.4, -7), EMBER)
			_casks(_at(-14, 7))
			_walled_bed(_at(-11.1, -1.1), 4, FLAX)
			_trees([Vector2(4, -15), Vector2(-33, -21), Vector2(12, -13)])
		"mirecross":
			_smoking_rack(_at(4.1, -7.5))
			_stall(_at(-9.5, -1.7), MOSS, "fish")
			_line(_at(8, -5.1), _at(15.7, -5.1), COPPER)
			_jars(_at(-5, 9.6), MOSS)
			_walled_bed(_at(1.8, 10.6), 5, FLAX)
			_casks(_at(10.7, -2.45))
		"briarstead":
			_line(_at(6.3, -6.4), _at(13.9, -4.5), MOSS)
			_stall(_at(-9.8, 0.8), MOSS, "resin")
			_walled_bed(_at(1.2, -9.4), 6, EMBER)
			_casks(_at(9.4, -2.75))
			_trees([Vector2(-16, 5), Vector2(10, 6), Vector2(12, 14), Vector2(19, 12)])
		"brackenfold":
			_line(_at(-1.3, -11.9), _at(5.8, -11.5), FLAX, true)
			_walled_bed(_at(6.8, -5.4), 5, FLAX)
			_stall(_at(-9.6, 6.5), EMBER, "bread")
			_jars(_at(9.5, -4.9), MOSS)
			_trees([Vector2(16, -6), Vector2(-11, 14)])
		"windmere":
			_stall(_at(10.3, 5.5), COPPER, "bread")
			_line(_at(-15.6, -5), _at(-7.4, -6), EMBER)
			_casks(_at(6, 8))
			_walled_bed(_at(-6.8, -8), 7, FLAX)
			for row in 3:
				for n in 8:
					var sheaf := _at(-14 + n * 0.8, -13 - row * 0.96)
					art.oval(sheaf + Vector3.UP * 0.6, Vector3(0.75, 1.4, 0.72), HONEY.lightened(n % 3 * 0.08))
					art.oval(sheaf + Vector3.UP * 0.6, Vector3(0.78, 0.13, 0.75), OAK)
		"glasswell":
			_counter(_at(-5.5, -7.6), "glass")
			_line(_at(-10.1, -4.7), _at(-3.8, -6.7), LAKE)
			_jars(_at(10.5, 4.5), LAKE)
			_jars(_at(7.3, 6.0), COPPER)
			_jars(_at(-9, -3.4), LAKE)
			# The copper water spout and low drinking trough Ila describes.
			art.box(_at(9.9, 6.8) + Vector3.UP * 0.65, Vector3(0.18, 1.4, 0.19), COPPER)
			art.box(_at(9.9, 7.15) + Vector3.UP * 1.3, Vector3(0.2, 0.18, 0.92), COPPER)
			art.oval(_at(9.9, 7.8) + Vector3.UP * 0.19, Vector3(1.86, 0.62, 1.10), HONEY)
			art.oval(_at(9.9, 7.8) + Vector3.UP * 0.46, Vector3(1.31, 0.13, 0.77), LAKE)
		"dunewatch":
			_stall(_at(12.2, -2.7), EMBER, "glass")
			_line(_at(-14, -1), _at(-7.8, -2.4), EMBER, true)
			_casks(_at(10.4, -6))
			_jars(_at(7.4, 8.1), COPPER)
			_jars(_at(-13, -3), SLATE)
		"reedharbor":
			_line(_at(-8.8, -7.7), _at(-8.0, -12.7), LAKE, true)
			_smoking_rack(_at(10.8, 8.3))
			_stall(_at(9.1, -7.2), LAKE, "fish")
			_casks(_at(-9.6, 9.4))
			_walled_bed(_at(-9.3, -2.2), 4, FLAX)
		"highwater":
			_line(_at(-7.5, -7.3), _at(-2.3, -10.5), LAKE)
			_walled_bed(_at(-10.7, -4.6), 6, EMBER)
			_stall(_at(-6.6, 7.8), SLATE, "resin")
			_casks(_at(10.4, -3.8))
			_trees([Vector2(-15, 4), Vector2(20.5, 2.4)])
	match id:
		"wayfarers_rest": InnGarden.build(art, floor_at)
		"briarstead", "brackenfold", "windmere": WesternTrades.build(id, art, floor_at)
		"mirecross", "reedharbor", "highwater": WaterTrades.build(id, art, floor_at, motion)
		"glasswell", "dunewatch": DesertTrades.build(id, art, floor_at)
	if id in Planting.BEDS or id == "windmere":
		Planting.build(id, art, floor_at, motion)
	Paths.build(id, art, floor_at)
	# Courtyard cobbles break into individual pieces at each road entrance.
	for index in 62:
		var bearing := index * 2.4 + id.length() * 0.44
		var offset := Vector2.from_angle(bearing) * (0.45 + fposmod(index * 2.86, 7.3))
		var sample := _at(offset.x, offset.y)
		var stone := Color("918470").lerp(Color("d1b78f"), (index % 7) * 0.12)
		art.oval(sample, Vector3(0.26 + index % 4 * 0.13, 0.072, 0.23 + index % 3 * 0.08),
			stone, Basis(Vector3.UP, index * 1.23))


func inn_front(house: Node3D, colour: Color, cloth: Color, serving := false) -> void:
	RoofTiles.dress_kit(house, colour)
	var base := house.position - art.site.position
	var front := base + Vector3(0, 0, 4.52)
	art.box(front + Vector3.UP * 2.89, Vector3(9.28, 0.21, 0.27), OAK)
	for n in [-4.45, -1.5, 1.5, 4.45]:
		art.box(front + Vector3(n, 1.44, 0), Vector3(0.22, 2.93, 0.20), OAK)
	for side in [-1, 1]:
		var sill := front + Vector3(side * 3, 0.64, 0.22)
		art.box(sill, Vector3(1.9, 0.28, 0.47), OAK)
		_flowering(sill + Vector3.UP * 0.2, 5, cloth)
		for n in 2:
			var brace := Basis(Vector3.BACK, (-0.78 if n == 0 else 0.78))
			art.box(front + Vector3(side * 3 + n * 2.21 - 1.1, 2.48, 0.035), Vector3(0.14, 1.18, 0.14), OAK, brace)
		var upright := front + Vector3(side * 1.37, 1.23, 1.13)
		art.box(upright, Vector3(0.14, 2.47, 0.14), OAK)
		_lamp(upright + Vector3(side * 0.19, 0.73, 0.11))
	for n in 7:
		var tint := cloth if n % 2 == 0 else FLAX
		var edge := front + Vector3((n - 3) * 0.44, 2.59, 0.61)
		art.box(edge, Vector3(0.44, 0.07, 1.42), tint, Basis(Vector3.RIGHT, 0.24), 2)
		art.oval(edge + Vector3(0, -0.19, 0.68), Vector3(0.46, 0.39, 0.07), tint)
	if serving:
		for z in [-2.5, 0, 2.5]:
			var table := base + Vector3(-2.5, 0.96, z)
			for x in [-0.54, 0.46]:
				var plate := table + Vector3(x, 0.03, 0.11)
				art.oval(plate, Vector3(0.46, 0.07, 0.46), FLAX)
				art.oval(plate + Vector3.UP * 0.07, Vector3(0.34, 0.17, 0.2), HONEY)
			_lamp(table + Vector3(0, 0.19, -0.34))


func _trees(points: Array) -> void:
	var transforms: Array[Transform3D] = []
	for n in points.size():
		var p: Vector2 = points[n]
		var scale_factor := 0.72 + (n % 4) * 0.14
		transforms.append(Transform3D(Basis(Vector3.UP, n * 1.82).scaled_local(Vector3.ONE * scale_factor), _at(p.x, p.y)))
	art.foliage("Orchard", "Tree_1_C_Color1.gltf", transforms)


func _lamp(at: Vector3) -> void:
	art.box(at, Vector3(0.27, 0.32, 0.27), Color("ffcb69"))
	for side in [-1, 1]:
		art.box(at + Vector3.UP * (side * 0.18), Vector3(0.34, 0.07, 0.34), SLATE)


func _line(start: Vector3, end: Vector3, tint: Color, laundry := false) -> void:
	var span := start.distance_to(end)
	var heading := Basis(Vector3.UP, -Vector2(end.x - start.x, end.z - start.z).angle())
	for post: Vector3 in [start, end]:
		art.box(post + Vector3.UP * 1.57, Vector3(0.13, 3.22, 0.13), OAK)
		_lamp(post + Vector3.UP * 3.28)
	var steps := int(span / 0.68)
	var last := start + Vector3.UP * 3
	for n in steps:
		var t := (n + 1.0) / steps
		var point := start.lerp(end, t) + Vector3.UP * (3 - sin(PI * t) * 0.42)
		var centre := (last + point) * 0.5
		var turn := heading * Basis(Vector3.BACK, atan2(point.y - last.y, span / steps))
		art.box(centre, Vector3(point.distance_to(last) + 0.01, 0.045, 0.045), ROPE, turn)
		var colour: Color = [tint, FLAX, COPPER, tint][n % 4]
		if laundry:
			art.box(centre - Vector3.UP * 0.44, Vector3(0.6, 0.89 + (n % 2) * 0.19, 0.06), colour, turn, 2)
		else:
			art.box(centre - Vector3.UP * 0.23, Vector3(0.35, 0.35, 0.05), colour, turn * Basis(Vector3.BACK, PI * 0.25), 2)
		last = point


func _stall(at: Vector3, tint: Color, goods: String) -> void:
	art.awning(at, 3.81, 2.28, tint, OAK)
	_counter(at + Vector3.BACK * 1.07, goods)
	_lamp(at + Vector3(-1.50, 1.71, 1.06))
	_jars(at + Vector3(1.91, 0, 0.78), tint)


func _counter(at: Vector3, goods: String) -> void:
	art.solid(at + Vector3.UP * 0.31, Vector3(3.16, 0.92, 0.91))
	art.box(at + Vector3.UP * 0.64, Vector3(3.2, 0.14, 0.93), HONEY)
	for side in [-1, 1]:
		art.box(at + Vector3(side * 1.25, 0.29, 0), Vector3(0.21, 0.65, 0.82), OAK)
		art.box(at + Vector3(0, 0.75, side * 0.43), Vector3(3.2, 0.16, 0.07), OAK)
	for tray in 3:
		var p := at + Vector3(tray - 1, 0.75, 0)
		var colour: Color = [EMBER, MOSS, Color("efad35")][tray]
		for n in 3:
			var item := p + Vector3((n - 1) * 0.3, 0.12, 0)
			match goods:
				"fish":
					art.oval(item, Vector3(0.25, 0.22, 0.69), Color("90bbb4"))
					art.oval(item + Vector3(0, 0, 0.30), Vector3(0.23, 0.05, 0.19), SLATE)
				"bread":
					art.oval(item, Vector3(0.31, 0.30, 0.69), HONEY.lightened(n * 0.09))
				"glass", "resin":
					_bottle(item - Vector3.UP * 0.15, [LAKE, COPPER, MOSS][tray] if goods == "glass" else HONEY, 0.47 + n * 0.05)
				_:
					for row in 3:
						art.oval(item + Vector3(0, 0, (row - 1) * 0.23), Vector3(0.28, 0.29, 0.25), colour.lightened(row * 0.05))


func _smoking_rack(at: Vector3) -> void:
	for side in [-1, 1]:
		art.box(at + Vector3(side * 1.8, 1.13, 0), Vector3(0.13, 2.31, 0.14), OAK)
		art.box(at + Vector3(side * 1.8, 0.06, 0), Vector3(0.23, 0.14, 0.97), OAK)
	art.box(at + Vector3.UP * 2.03, Vector3(4.2, 0.13, 0.14), OAK)
	for n in 9:
		var hook := at + Vector3((n - 4) * 0.37, 1.8, 0.06)
		art.box(hook, Vector3(0.045, 0.54, 0.05), ROPE)
		art.oval(hook - Vector3.UP * 0.56, Vector3(0.31, 0.69 + 0.07 * (n % 3), 0.23), Color("91aaa4"))
		art.oval(hook - Vector3.UP * 0.2, Vector3(0.3, 0.18, 0.07), SLATE)


func _walled_bed(at: Vector3, count: int, bloom: Color) -> void:
	for n in count:
		var p := at + Vector3((n - count * 0.5) * 0.73, 0.17, 0)
		art.box(p, Vector3(0.74, 0.61, 0.93), Color("725f4f"), Basis(Vector3.UP, sin(n) * 0.07), 1)
		_flowering(p + Vector3.UP * 0.37, 2, bloom)


func _flowering(at: Vector3, count: int, bloom: Color) -> void:
	for n in count:
		var pos := at + Vector3((n - (count - 1) * 0.5) * 0.36, sin(n) * 0.06, 0.10 * cos(n))
		art.oval(pos, Vector3(0.54, 0.45, 0.53), MOSS.lightened((n % 3) * 0.05))
		art.oval(pos + Vector3(0.11, 0.19, 0.08), Vector3(0.23, 0.23, 0.21), bloom)
		art.oval(pos + Vector3(-0.1, 0.08, 0.2), Vector3(0.16, 0.16, 0.17), FLAX)


func _bottle(at: Vector3, colour: Color, size: float) -> void:
	art.oval(at + Vector3.UP * (0.35 * size), Vector3(0.60, 0.78, 0.60) * size, colour)
	art.oval(at + Vector3.UP * (0.77 * size), Vector3(0.26, 0.48, 0.26) * size, colour)
	art.oval(at + Vector3.UP * size, Vector3(0.33, 0.12, 0.33) * size, colour.lightened(0.17))


func _jars(at: Vector3, colour: Color) -> void:
	_bottle(at, colour, 1.08)
	_bottle(at + Vector3(0.54, 0, 0.21), HONEY, 0.72)
	_bottle(at + Vector3(0.16, 0, 0.52), COPPER, 0.57)


func _casks(at: Vector3) -> void:
	for offset: Vector3 in [Vector3.ZERO, Vector3(1, 0, 0.1), Vector3(-1.05, 0, -0.17)]:
		art.prop(at + offset, "Barrel.gltf", offset.x, 0.83)
