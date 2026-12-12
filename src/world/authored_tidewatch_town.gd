extends "res://src/world/authored_village_yards.gd"
## Fish Row descends from the valley road to the old quay. The houses,
## goods and bunting share two batches plus one mesh per roof colour.

const SEA := [Color("cad7be"), Color("4b5148"), Color("315e70"), LAKE]
const OCHRE := [Color("e5bc7a"), Color("644233"), Color("a44632"), Color("457981")]
const RUST := [Color("c6754b"), Color("543d33"), Color("315e70"), FLAX]
# Door offset from the bell square, size, construction, facing and colours.
# The doorway is the survey point so each threshold meets the sloping lane.
const HOUSES := [
	[Vector2(-19.5, -24.5), Vector3(6.6, 3.0, 5.3), "gable", -0.61, SEA],
	[Vector2(-10.2, -19.1), Vector3(7.4, 3.7, 5.6), "barn", -0.47, OCHRE],
	[Vector2(1.1, -18.7), Vector3(5.8, 3.2, 4.8), "slate", -0.18, RUST],
	[Vector2(19.8, -6.4), Vector3(6.1, 2.8, 4.3), "gable", -0.17, OCHRE],
	[Vector2(-26.5, -12.6), Vector3(6.7, 3.1, 5.1), "slate", 1.69, RUST],
	[Vector2(-26.3, -1.9), Vector3(8.0, 3.8, 5.2), "barn", 1.42, SEA],
]
const CAT := Vector2(-15.9, 2.7)
const CRATE_HEIGHT := 0.66


static func build(parent: Node3D) -> void:
	var centre: Vector2 = parent.places.tidewatch
	var row := Node3D.new()
	row.name = "FishRow"
	row.position = parent.ground(centre)
	parent.add_child(row)
	var batch := Art.new(row)
	var town = new(batch, func(offset: Vector2): return parent.ground(centre + offset) - row.position)
	town._street()
	batch.finish()
	for mesh: GeometryInstance3D in row.find_children("*", "GeometryInstance3D", false, false):
		if mesh.visibility_range_end == 0.0: mesh.visibility_range_end = 120.0


func _street() -> void:
	for house: Array in HOUSES:
		var door: Vector2 = house[0]
		var size: Vector3 = house[1]
		var basis := Basis(Vector3.UP, house[3])
		var base := _at(door.x, door.y) - basis.z * size.z * 0.5
		art.house(base, size, house[2], house[4], house[3])
		# The land drops away under the downhill corners.
		art.box(base - Vector3.UP * 0.51, Vector3(size.x, 1.0, size.z), SLATE, basis, 1)
		_lamp(base + basis * Vector3(-0.73, 1.91, size.z * 0.5 + 0.18))
		if house[2] == "barn":
			_fish_sign(base + basis * Vector3(0, 2.75, size.z * 0.5 + 0.12), basis)
	_line(_at(-22.9, -25.2), _at(-28.5, -17.2), LAKE)
	_line(_at(-15.1, -17.9), _at(-9.5, -15.6), EMBER)
	_walled_bed(_at(22.2, -5.6), 3, EMBER)
	_smoking_rack(_at(-1.5, -16.5))
	_stall(_at(-22.7, -10), EMBER, "bread")
	_stall(_at(-17.9, -8.6), LAKE, "fish")
	_line(_at(-25, -11.4), _at(-19.8, -10.2), EMBER)
	_line(_at(-19.8, -10.2), _at(-15.9, -9.6), LAKE)
	_line(_at(-18.6, 0.9), _at(-13.7, 0.8), LAKE)
	art.awning(_at(-18.6, 1.9), 3.81, 2.28, COPPER, OAK)
	_counter(_at(-18.6, 3.0), "fish")
	_lamp(_at(-20.1, 3.0) + Vector3.UP * 1.65)
	_market_cat(_at(CAT.x, CAT.y))
	# A trail of pale cobbles leads past the fishmongers to the quay.
	for i in 26:
		var p := Vector2(-14.1, -9).lerp(Vector2(-12.9, 9.7), i / 25.0)
		p.x += sin(i * 0.42) * 0.45 + 0.39 * (-1 if i % 2 else 1)
		art.oval(_at(p.x, p.y), Vector3(0.93, 0.15, 0.71),
			Color("d9c6a3") if i % 3 else Color("ae977e"), Basis(Vector3.UP, i * 1.3))


func _fish_sign(at: Vector3, turn: Basis) -> void:
	art.box(at, Vector3(2.43, 0.95, 0.15), LAKE, turn)
	art.oval(at + turn * Vector3(-0.18, 0, 0.08), Vector3(1.43, 0.63, 0.21), FLAX, turn)
	art.box(at + turn * Vector3(0.64, 0, 0.1), Vector3(0.43, 0.43, 0.07), FLAX, turn * Basis(Vector3.BACK, PI / 4))
	art.oval(at + turn * Vector3(-0.59, 0.04, 0.19), Vector3.ONE * 0.13, OAK)


# A silver fry has somehow got out of the tray and into Sprat's mouth.
func _market_cat(at: Vector3) -> void:
	var top := at + Vector3.UP * CRATE_HEIGHT
	art.box(top - Vector3.UP * 0.49, Vector3(0.95, 0.98, 0.94), OAK)
	art.solid(top - Vector3.UP * 0.49, Vector3(0.95, 0.98, 0.94))
	for y in [-0.06, -0.57]:
		art.box(top + Vector3.UP * y, Vector3(1.02, 0.11, 1.01), HONEY)
	var fur := Color("d77131")
	var head := top + Vector3(0, 0.58, 0.18)
	art.oval(top + Vector3(0, 0.28, -0.05), Vector3(0.48, 0.60, 0.58), fur)
	art.oval(head, Vector3(0.52, 0.44, 0.45), fur)
	for side in [-1, 1]:
		art.box(head + Vector3(side * 0.16, 0.17, 0), Vector3(0.16, 0.16, 0.12), fur, Basis(Vector3.BACK, PI / 4))
		art.oval(head + Vector3(side * 0.10, 0.03, 0.20), Vector3(0.055, 0.085, 0.04), Color("242538"))
		art.oval(top + Vector3(side * 0.13, 0.08, 0.21), Vector3(0.15, 0.17, 0.26), FLAX)
	art.oval(top + Vector3(-0.26, 0.15, -0.17), Vector3(0.13, 0.16, 0.51), fur, Basis(Vector3.RIGHT, 0.38))
	art.oval(head + Vector3(0, -0.09, 0.23), Vector3(0.53, 0.16, 0.13), Color("9dd9dc"))
	art.box(head + Vector3(0.26, -0.09, 0.23), Vector3(0.14, 0.14, 0.05), LAKE, Basis(Vector3.BACK, PI / 4))
