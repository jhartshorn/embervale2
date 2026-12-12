extends RefCounted
## Both stations sit on a north-south route. Their story-dependent loads
## change at the roadside, leaving room for these permanent fittings.

const Art := preload("res://src/world/authored_settlement_art.gd")
const WALNUT := Color("5b3827")
const PINE := Color("b6763e")
const ASH := Color("e5bb73")
const STRAP := Color("394844")
const SAFFRON := Color("f6aa39")
const CRIMSON := Color("a53532")
const TEAL := Color("227c81")
const COTTON := Color("f9dfad")


static func bend_shop(art: Art) -> void:
	# Bren bends the ribs round a barrel. The open channels beside the form
	# show the same curve after the pegs come out.
	var base := Vector3(-7.4, 0, 8.35)
	art.prop(base + Vector3(-2.35, 0, 0), "Barrel.gltf", 0, 1.1)
	art.solid(base + Vector3(-2.35, 0.6, 0), Vector3(1.05, 1.25, 1.05))
	for side: int in [-1, 1]:
		var trestle := base + Vector3.RIGHT * (side * 1.36)
		art.box(trestle + Vector3.UP * 0.31, Vector3(0.22, 0.75, 1.17), WALNUT)
		art.box(trestle + Vector3.UP * 0.72, Vector3(0.34, 0.21, 1.78), PINE)
	art.solid(base + Vector3.UP * 0.61, Vector3(3.4, 1.24, 1.57))
	for n in 9:
		var turn := Basis(Vector3.RIGHT, (n - 4) * 0.337)
		var rib := base + Vector3.UP * 1.62 - turn.y * 0.7
		art.box(rib, Vector3(3.47, 0.09, 0.23), ASH if n % 3 else PINE, turn)
		for side: int in [-1, 1]:
			art.box(rib + Vector3.RIGHT * (side * 1.28) - turn.y * 0.065,
				Vector3(0.18, 0.069, 0.27), STRAP, turn)
	for side: int in [-1, 1]:
		var upright := base + Vector3(side * 1.48, 0, -1.26)
		art.box(upright + Vector3.UP * 1.44, Vector3(0.17, 2.95, 0.18), WALNUT)
		art.solid(upright + Vector3.UP, Vector3(0.18, 2, 0.18))
	art.box(base + Vector3(0, 2.75, -1.26), Vector3(3.62, 0.18, 0.22), PINE)
	for i in 3:
		var peg := base + Vector3((i - 1) * 0.97, 2.74, -1.05)
		art.box(peg, Vector3(0.1, 0.1, 0.53), STRAP)
		for n in 12:
			var turn := Basis(Vector3.BACK, n * TAU / 12)
			art.box(peg + turn.y * 0.39 - Vector3.UP * 0.43, Vector3(0.23, 0.086, 0.18), ASH, turn)


static func sunshade(art: Art) -> void:
	# Leave Lale and the changing glass freight in the open. The dye bands
	# of the high canopy echo the sun rug on the ground below the stalls.
	for side: int in [-1, 1]:
		for z in [-8.15, -11.6]:
			var post := Vector3(side * 3.74, 0, z)
			art.box(post + Vector3.UP * 2.99, Vector3(0.19, 6.06, 0.2), WALNUT)
			art.box(post + Vector3.UP * 0.33, Vector3(0.53, 0.79, 0.54), PINE, Basis.IDENTITY, 2)
			art.solid(post + Vector3.UP * 1.5, Vector3(0.46, 3.1, 0.47))
			art.oval(post + Vector3.UP * 6.04, Vector3.ONE * 0.38, SAFFRON)
		art.box(Vector3(side * 3.74, 5.65, -9.88), Vector3(0.25, 0.21, 4.03), TEAL)
	var last := Vector3(-3.74, 5.65, -9.88)
	for i in 16:
		var t := float(i + 1) / 16
		var next := Vector3(lerpf(-3.74, 3.74, t), 5.65 - sin(t * PI) * 1.1, -9.88)
		var r := Basis(Vector3.BACK, atan2(next.y - last.y, next.x - last.x))
		var p := last.lerp(next, 0.5)
		var tint: Color = [TEAL, COTTON, CRIMSON, CRIMSON, SAFFRON, COTTON, TEAL, TEAL][mini(i, 15 - i)]
		art.box(p, Vector3(next.distance_to(last) + 0.02, 0.08, 3.56), tint, r, Art.CLOTH)
		for side: int in [-1, 1]:
			var hem := p + Vector3.BACK * (side * 1.76)
			art.box(hem, Vector3(next.distance_to(last) + 0.02, 0.15, 0.11), SAFFRON, r)
			art.oval(hem - Vector3.UP * 0.14, Vector3(0.49, 0.51, 0.07), tint, r)
		last = next
