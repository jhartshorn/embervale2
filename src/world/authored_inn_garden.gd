extends RefCounted
## The Red Apron sends bread across the road to the communal table.
const Art := preload("res://src/world/authored_settlement_art.gd")
const OAK := Color("593c2c")
const HAZEL := Color("94633c")
const CREAM := Color("ffe3ac")
const JAM := Color("b02932")
const VINE := Color("557835")
const PEAR := Color("d5c144")


static func build(art: Art, floor_at: Callable) -> void:
	var table: Vector3 = floor_at.call(Vector2(-2.7, 9.45))
	# Leave the south side open to see across the table from the road.
	for side in [-1, 1]:
		var setting := table + Vector3(1.32 * side, 0, 0)
		art.prop(setting, "Table_Large.gltf", 0, 0.9)
		for end in [-1, 1]:
			art.prop(setting + Vector3.BACK * (end * 0.88), "Bench.gltf", 0, 0.9)
			var plate := setting + Vector3(-side * 0.4, 0.76, end * 0.28)
			art.oval(plate, Vector3(0.4, 0.055, 0.36), CREAM)
			art.oval(plate + Vector3.UP * 0.07, Vector3(0.25, 0.14, 0.21), Color("d49039"))
			art.prop(setting + Vector3(side * 0.66, 0.74, end * 0.31), "Mug.gltf", end * 0.3)
		art.box(setting + Vector3.UP * 0.745, Vector3(2.62, 0.021, 0.35), JAM, Basis.IDENTITY, Art.CLOTH)
		for edge in [-1, 1]:
			art.box(setting + Vector3(0, 0.76, edge * 0.13), Vector3(2.63, 0.012, 0.033), CREAM, Basis.IDENTITY, Art.CLOTH)
		var platter := setting + Vector3(side * 0.2, 0.8, 0)
		art.oval(platter, Vector3(0.78, 0.12, 0.56), HAZEL)
		if side > 0:
			for n in 8:
				var fruit := platter + Vector3(cos(n * 2.4) * 0.21, 0.11 + n * 0.016, sin(n * 2.4) * 0.13)
				art.oval(fruit, Vector3(0.22, 0.24, 0.22), JAM if n % 2 else PEAR)
		else:
			art.oval(platter + Vector3.UP * 0.13, Vector3(0.6, 0.31, 0.39), Color("e9993e"))
			for n in 3:
				art.oval(platter + Vector3((n - 1) * 0.13, 0.27, 0), Vector3(0.054, 0.045, 0.23), CREAM)
	art.solid(table + Vector3.UP * 0.36, Vector3(5.17, 0.76, 0.96))
	for end in [-1, 1]:
		art.solid(table + Vector3(0, 0.22, end * 0.88), Vector3(5.07, 0.49, 0.45))
	_arbour(art, table + Vector3(0, 0, -1.66))
	_bakery_sign(art, floor_at.call(Vector2(-12, -7.5)))


static func _arbour(art: Art, at: Vector3) -> void:
	for x: float in [-2.86, 0, 2.86]:
		var post := at + Vector3.RIGHT * x
		art.box(post + Vector3.UP * 1.31, Vector3(0.16, 2.83, 0.18), OAK)
		art.box(post + Vector3.UP * 0.23, Vector3(0.37, 0.67, 0.36), Color("817567"), Basis.IDENTITY, 1)
		art.solid(post + Vector3.UP, Vector3(0.28, 2.2, 0.29))
		art.box(post + Vector3(0, 2.18, 0.35), Vector3(0.13, 1.08, 0.13), HAZEL, Basis(Vector3.RIGHT, 0.77))
		var lamp := post + Vector3(0, 2.05, 0.92)
		art.box(lamp + Vector3.UP * 0.34, Vector3(0.05, 0.58, 0.05), OAK)
		art.oval(lamp, Vector3(0.4, 0.55, 0.4), Color("ffac39"))
		for end in [-1, 1]:
			art.box(lamp + Vector3.UP * (end * 0.23), Vector3(0.32, 0.07, 0.32), OAK)
	for z in [0, 0.82]:
		art.box(at + Vector3(0, 2.59, z), Vector3(6.53, 0.18, 0.16), OAK)
	for i in 13:
		var p := at + Vector3((i - 6) * 0.48, 2.74, 0.36)
		art.box(p, Vector3(0.13, 0.14, 1.52), HAZEL)
		for end in [-1, 1]:
			if (i + end) % 5 == 1: continue
			var leaf := p + Vector3(sin(i) * 0.08, 0.12 + cos(i) * 0.08, end * 0.33)
			art.oval(leaf, Vector3(0.84, 0.44, 0.77), VINE.lightened((i % 3) * 0.06))
			art.oval(leaf + Vector3(0.1, 0.13, end * 0.18), Vector3(0.22, 0.21, 0.21), JAM if i % 3 else CREAM)
			if i % 3 == 0:
				art.oval(leaf + Vector3(-0.17, -0.21, end * 0.35), Vector3(0.31, 0.62, 0.34), VINE)


static func _bakery_sign(art: Art, wall: Vector3) -> void:
	art.box(wall + Vector3(0, 3, 0.83), Vector3(0.16, 0.16, 1.85), OAK)
	var sign_at := wall + Vector3(0, 2.3, 1.45)
	art.box(sign_at + Vector3.UP * 0.49, Vector3(0.08, 0.53, 0.09), OAK)
	art.box(sign_at, Vector3(1.43, 0.91, 0.15), OAK)
	art.box(sign_at + Vector3.BACK * 0.07, Vector3(1.25, 0.75, 0.07), JAM)
	var loaf := sign_at + Vector3.BACK * 0.15
	art.oval(loaf, Vector3(1.01, 0.54, 0.15), Color("eea043"))
	for n in 3:
		art.box(loaf + Vector3((n - 1) * 0.2, 0.11, 0.064), Vector3(0.07, 0.2, 0.05), CREAM, Basis(Vector3.BACK, 0.28))
