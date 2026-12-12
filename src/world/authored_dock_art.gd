extends "res://src/world/authored_village_yards.gd"
## Working edges leave the centre of each span clear. All the joinery,
## cordage, paint and goods on the waterfront share the same two draws.

const BRASS := Color("e6a341")
const IRON := Color("304049")
const STONE := Color("747778")
const NET := Color("56817c")
const PILE := Color("79503b")
const BOARD := Color("b78a5c")


func build(harbour: Node3D) -> void:
	for path: Array in harbour.WALKWAYS:
		for i in range(1, path.size()):
			var a: Vector3 = path[i - 1]
			var b: Vector3 = path[i]
			art.pier_span(a, b, harbour.WIDTH, PILE, BOARD)
			# Under the slats a pair of continuous beams carries each span.
			var side := Vector3.UP.cross((b - a).normalized()).normalized()
			for signum: int in [-1, 1]:
				var shift := side * 1.62 * signum - Vector3.UP * 0.31
				_timber(a + shift, b + shift, 0.24, OAK)
	_footing(harbour.LIGHT)
	var h: float = harbour.DECK
	for x: int in [667, 684]:
		var east := x == 684
		for z in ([150, 155, 160, 165, 170, 175] if east else [139, 144, 149, 155, 160, 163.7]):
			for side in [-1, 1]:
				var point := Vector3(x + side * 1.84, harbour.deck_height(Vector2(x, z)), z)
				_pile(point, LAKE if east else EMBER)
	for z in [154, 160, 166, 171, 176, 181, 186]:
		var top := lerpf(4.82, h, clampf((z - 154) / 17.0, 0.0, 1.0))
		for side in [-1, 1]:
			_pile(Vector3(655 + side * 1.84, top, z), FLAX)
	for z in [177.2, 180.8]:
		for x in [682.2, 687.5, 693.7, 699.8]: _pile(Vector3(x, h, z), LAKE)
	for z in [187.2, 190.8]:
		for x in [653.2, 658.4]: _pile(Vector3(x, h, z), FLAX)
	for z in [150.2, 153.8]:
		var a := Vector3(657, 4.82, z)
		var b := Vector3(665, h, z)
		_pile(a, FLAX)
		_pile(b, FLAX)
		_rope_rail(a, b)
	_rope_rail(Vector3(653.16, h, 171), Vector3(653.16, h, 186))
	_rope_rail(Vector3(682.2, h, 180.8), Vector3(699.8, h, 180.8))
	_rope_rail(Vector3(653.2, h, 190.8), Vector3(659.13, h, 190.8))
	# Bow lines from the four tenders to the nearest piles.
	_timber(Vector3(663.28, 0.72, 156.1), Vector3(665.16, 1.78, 155), 0.044, ROPE)
	_timber(Vector3(658.55, 0.72, 180.2), Vector3(656.84, 1.78, 181), 0.044, ROPE)
	_timber(Vector3(687.72, 0.72, 170.2), Vector3(685.84, 1.78, 170), 0.044, ROPE)
	_timber(Vector3(691.8, 0.72, 175.4), Vector3(693.7, 1.78, 177.2), 0.044, ROPE)
	# The hoists lean over open water on the loading sides of both piers.
	_derrick(Vector3(665.55, h, 155.7), -1.0)
	_derrick(Vector3(685.46, h, 172.5), 1.0)
	_derrick(Vector3(698, h, 177.53), 1.0, PI * 0.5)
	_net_rack(Vector3(682.35, h, 165))
	_net_rack(Vector3(656.65, h, 174))
	_line(Vector3(665.24, 5.05, 139), Vector3(668.76, 5.05, 139), LAKE)
	_line(Vector3(682.24, 4.2, 149.5), Vector3(685.76, 4.2, 149.5), EMBER)
	_line(Vector3(689.1, h, 180.44), Vector3(696.5, h, 180.44), LAKE)
	for p: Vector2 in [Vector2(665.55, 158.6), Vector2(665.55, 159.6), Vector2(685.46, 168),
			Vector2(683.0, 178.2), Vector2(695.7, 177.6), Vector2(656.45, 179.5)]:
		_catch(Vector3(p.x, h, p.y))
	_spyglass(harbour.GLASS)
	for p: Vector2 in [Vector2(668.8, 155), Vector2(653.2, 176), Vector2(682.2, 175),
			Vector2(699.8, 180.8), Vector2(653.2, 190.8), Vector2(668.8, 163.7)]:
		var root := Vector3(p.x, h, p.y)
		art.box(root + Vector3.UP * 1.36, Vector3(0.115, 2.01, 0.115), OAK)
		_lamp(root + Vector3.UP * 2.36)


func _lamp(at: Vector3) -> void:
	art.box(at, Vector3(0.29, 0.36, 0.29), Color("ffb34d"), Basis.IDENTITY, 3)
	for side in [-1, 1]:
		art.box(at + Vector3.UP * (side * 0.21), Vector3(0.36, 0.075, 0.36), IRON)


func _footing(centre: Vector3) -> void:
	var base := centre - Vector3.UP * 1.25
	art.box(base, Vector3(8, 2.5, 8), STONE, Basis.IDENTITY, 1)
	art.solid(base, Vector3(8, 2.5, 8))
	for side in [-1, 1]:
		for i in 5:
			var p := Vector3((i - 2) * 1.55, -0.12, side * 3.83)
			var tint := STONE.lightened(0.08 * (i % 3))
			art.box(centre + p, Vector3(1.52, 0.34, 0.54), tint, Basis.IDENTITY, 1)
			if side > 0 or abs(i - 2) == 2:
				art.box(centre + Vector3(p.z, p.y, p.x), Vector3(0.54, 0.34, 1.52), tint, Basis.IDENTITY, 1)
	# Catch a runner rounding the blind side of the tower. Keep the
	# western face open where the walkway meets the bell.
	for side in [-1, 1]:
		var edge := centre + Vector3(0, 0, side * 3.87)
		var corner := edge + Vector3.LEFT * 3.87
		var entrance := centre + Vector3(-3.87, 0, side * 1.80)
		_rope_rail(corner, edge + Vector3.RIGHT * 3.87)
		_rope_rail(corner, entrance)
		_bollard(entrance)
		for x in [-3.87, 0.0, 3.87]:
			_bollard(edge + Vector3.RIGHT * x)
	var outer := centre + Vector3.RIGHT * 3.87
	_rope_rail(outer + Vector3.FORWARD * 3.87, outer + Vector3.BACK * 3.87)
	_bollard(outer)
	# Uneven armour stone where the waves hit the outside of the wall.
	for i in 30:
		var angle := i * TAU / 30
		var dir := Vector3(cos(angle), 0, sin(angle))
		if dir.z < -0.8 or dir.x < -0.8: continue
		var rock := centre + dir * (4.4 / maxf(absf(dir.x), absf(dir.z))) - Vector3.UP * 1.3
		art.box(rock, Vector3(1.4, 1.1, 1.5), SLATE.lightened(0.12 * (i % 3)),
			Basis(Vector3.UP, angle) * Basis(Vector3.RIGHT, 0.45 * sin(i)), 1)


func _bollard(at: Vector3) -> void:
	art.box(at + Vector3.UP * 0.32, Vector3(0.17, 0.64, 0.17), IRON)
	art.box(at + Vector3.UP * 0.63, Vector3(0.24, 0.09, 0.24), BRASS)


func _pile(top: Vector3, colour: Color) -> void:
	var size := top.y + 1.38
	art.box(top + Vector3.UP * (0.58 - 0.5 * size), Vector3(0.27, size, 0.27), PILE)
	art.box(top + Vector3.UP * 0.48, Vector3(0.32, 0.15, 0.32), colour)
	art.box(top + Vector3.UP * 0.63, Vector3(0.33, 0.095, 0.33), OAK)


func _timber(a: Vector3, b: Vector3, width: float, colour: Color) -> void:
	art.box((a + b) * 0.5, Vector3(width, width, a.distance_to(b)), colour, Basis.looking_at(b - a))


func _rope_rail(a: Vector3, b: Vector3) -> void:
	var up := Vector3.UP * 0.53
	_timber(a + up, b + up, 0.07, ROPE)
	art.solid((a + b) * 0.5 + up * 0.5, Vector3(0.12, 0.82, a.distance_to(b)), Basis.looking_at(b - a))


func _derrick(at: Vector3, side: float, angle := 0.0) -> void:
	var reach := Vector3(side, 0, 0).rotated(Vector3.UP, angle)
	var boom := at + Vector3.UP * 3.42
	var block := boom + reach * 2.02
	art.box(at + Vector3.UP * 1.85, Vector3(0.27, 3.7, 0.27), OAK)
	art.solid(at + Vector3.UP * 1.57, Vector3(0.31, 3.14, 0.31))
	_timber(boom - reach * 0.43, block + reach * 0.25, 0.21, HONEY)
	_timber(boom - Vector3.UP * 1.6, block - reach * 0.34, 0.14, PILE)
	for y in [0.22, 1.3, 3.1]:
		art.box(at + Vector3.UP * y, Vector3(0.33, 0.16, 0.33), IRON)
	art.box(block - Vector3.UP * 0.76, Vector3(0.05, 1.6, 0.05), ROPE)
	art.oval(block - Vector3.UP * 1.56, Vector3(0.32, 0.42, 0.24), IRON)
	for end in [-1.0, 1.0]:
		_timber(block - Vector3.UP * 1.56, block + Vector3(end * 0.48, -2.21, 0), 0.045, ROPE)
	var bin := block - Vector3.UP * 2.43
	art.box(bin, Vector3(1.0, 0.55, 0.74), PILE)
	for y in [-0.19, 0.19]:
		art.box(bin + Vector3.UP * y, Vector3(1.06, 0.10, 0.8), HONEY)
	_lamp(boom + Vector3.UP * 0.37)


func _net_rack(at: Vector3) -> void:
	for side in [-1, 1]:
		art.box(at + Vector3(0, 1.01, 1.76 * side), Vector3(0.12, 2.02, 0.12), OAK)
	art.box(at + Vector3.UP * 1.95, Vector3(0.16, 0.12, 3.79), HONEY)
	art.solid(at + Vector3.UP, Vector3(0.12, 2, 3.54))
	for i in 11:
		var p := at + Vector3(0, 1.14, (i - 5) * 0.29)
		for side in [-1, 1]:
			art.box(p, Vector3(0.025, 1.56, 0.028), NET, Basis(Vector3.RIGHT, side * 0.35))
		art.oval(p + Vector3.UP * 0.67, Vector3.ONE * 0.19, EMBER if i % 2 else FLAX)


func _catch(at: Vector3) -> void:
	art.box(at + Vector3.UP * 0.24, Vector3(0.83, 0.48, 0.84), HONEY)
	art.solid(at + Vector3.UP * 0.22, Vector3(0.83, 0.53, 0.84))
	for side in [-1, 1]:
		art.box(at + Vector3(side * 0.38, 0.51, 0), Vector3(0.08, 0.16, 0.94), PILE)
		art.box(at + Vector3(0, 0.51, side * 0.40), Vector3(0.8, 0.16, 0.08), PILE)
	for n in 3:
		var fish := at + Vector3((n - 1) * 0.22, 0.55, -0.08)
		art.oval(fish, Vector3(0.21, 0.20, 0.55), Color("98c5c4"))
		art.oval(fish + Vector3(0, 0, 0.30), Vector3(0.20, 0.05, 0.18), SLATE)


func _spyglass(at: Vector3) -> void:
	var centre := at + Vector3.UP * 1.38
	for i in 3:
		var end := at + Vector3(0, 0, 0.49).rotated(Vector3.UP, TAU * i / 3)
		_timber(centre, end, 0.085, OAK)
	art.solid(at + Vector3.UP * 0.38, Vector3(0.53, 0.76, 0.53))
	var aim := Basis(Vector3.UP, 0.32) * Basis(Vector3.RIGHT, -0.16)
	for i in 4:
		var width := 0.19 + 0.075 * i
		var pos := centre + aim.z * (0.36 * i - 0.59)
		art.box(pos, Vector3(width, width, 0.4), BRASS, aim)
		art.box(pos + aim.z * 0.2, Vector3(width + 0.04, width + 0.04, 0.06), IRON, aim)
	art.oval(centre + aim.z * 0.73, Vector3(0.34, 0.34, 0.12), Color("7ad6e2"), aim)
