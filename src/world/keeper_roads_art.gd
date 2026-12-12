extends RefCounted
## Small streamed tableaux. Only the remembered span carries collision. Art is
## batched with the valley's timber, plaster, stone and emissive glass finishes.
const Art := preload("res://src/world/authored_settlement_art.gd")
const Evidence := preload("res://src/world/evidence_props.gd")
const Fire := preload("res://src/world/authored_campfire.gd")
const GLASS := Color("78ecea")
const AMBER := Color("ffcb62")
const WATER := Color("316973")
const DARK := Color("473c40")
const PINE := Color("a57850")
const CLOTH := Color("e7d3ac")
const BRASS := Color("bc9053")
const WEST := Vector3(103, 9.20, -12)
const EAST := Vector3(154, 6.93, -12)


static func _actor(root: Node3D, where: Vector3, model: String, ghost := false) -> Node3D:
	var person := Art.resident(root, where, model, model, 0.25)
	person.get_node("Routine").active = true
	if ghost:
		var glaze := Evidence.unlit(Color(0.48, 0.96, 0.97, 0.5))
		for visual: GeometryInstance3D in person.find_children("*", "GeometryInstance3D", true, false):
			visual.material_overlay = glaze
			visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return person


static func stars(art: Art, colour: Color, height: float) -> void:
	# A split star on the roadside, a different silhouette from the red ribbons.
	for turn in [0.0, PI / 2]:
		var face := Basis(Vector3.UP, turn)
		for angle in [-0.69, 0.69]:
			art.box(Vector3.UP * height, Vector3(0.105, 0.68, 0.09), colour,
				face * Basis(Vector3.BACK, angle), 3)
	art.box(Vector3.UP * (height + 0.48), Vector3(0.12, 0.12, 0.12), CLOTH, Basis.IDENTITY, 3)


static func _cottage(art: Art, ghost: bool) -> void:
	# The front remains open so the figure is visible from the overhead camera.
	for sign_x in [-1, 1]:
		var at := Vector3(1.5 * sign_x, 0.88, -1.0)
		art.box(at, Vector3(1.81, 1.94, 0.16), WATER)
		art.box(at + Vector3.BACK * 0.11, Vector3(0.88, 0.77, 0.09), AMBER, Basis.IDENTITY, 3)
		for index in 2:
			art.box(at + Vector3.BACK * 0.17, Vector3(0.95, 0.09, 0.05), DARK,
				Basis(Vector3.BACK, index * PI / 2))
		art.box(Vector3(0.59 * sign_x, 0.9, -1), Vector3(0.12, 2.8, 0.26), GLASS, Basis.IDENTITY, 3)
		art.box(Vector3(1.26 * sign_x, 2.47, -1.12), Vector3(2.91, 0.26, 1.93), WATER,
			Basis(Vector3.BACK, -sign_x * 0.38))
		for n in 4:
			art.box(Vector3(0.69 * sign_x, 0.12, -n * 0.45), Vector3(1.47, 0.13, 0.32), PINE)
	art.box(Vector3(0, 2.02, -1), Vector3(1.28, 0.16, 0.26), GLASS, Basis.IDENTITY, 3)
	if ghost: _actor(art.site, Vector3(0, 0.19, -0.68), "Rogue", true)


static func _desk(art: Art) -> void:
	art.box(Vector3(0, 0.67, 0), Vector3(1.55, 0.12, 0.95), PINE)
	for x in [-0.58, 0.58]:
		for z in [-0.31, 0.31]:
			art.box(Vector3(x, 0.27, z), Vector3(0.13, 0.7, 0.13), DARK)


static func build(root: Node3D, kind: String, result: String, ghost: bool, motion: float) -> Array[Node3D]:
	var art := Art.new(root)
	var group: Array[Node3D] = []
	var done := result in ["left", "right", "found"]
	var height := 2.35
	match kind:
		"merchant", "wagon":
			art.prop(Vector3(-1.41, 0, -1.04), "Prop_Wagon.gltf", -0.4, 0.72)
			art.prop(Vector3(-1.2, 0.1, 0.59), "Grain_Bag.glb", 0.2, 0.72)
			_actor(root, Vector3.ZERO, "Ranger" if kind == "merchant" else "Barbarian")
			if kind == "merchant" and result != "left":
				for i in 6:
					art.oval(Vector3(-0.7 - 0.25 * i, 0.02, 0.6 + 0.12 * (i % 2)),
						Vector3(0.8, 0.07, 0.73), WATER)
		"shade", "procession":
			group.append(_actor(root, Vector3.ZERO, "Rogue_Hooded", true))
			if kind == "procession":
				for side in [-1, 1]:
					group.append(_actor(root, Vector3(1.08 * side, 0, -0.62), "Mage", ghost))
					art.box(Vector3(1.08 * side, 1.2, -0.31), Vector3(0.12, 0.32, 0.12), AMBER, Basis.IDENTITY, 3)
		"house":
			_cottage(art, ghost)
			height = 3.43
		"injured":
			_actor(root, Vector3.ZERO, "Knight")
			art.prop(Vector3(-0.89, 0, 0.22), "Grain_Bag.glb", 0.62, 0.82)
			art.box(Vector3(-0.46, 0.71, 0.24), Vector3(0.08, 1.6, 0.08), PINE, Basis(Vector3.BACK, -0.18))
		"fire":
			var camp := Fire.new()
			camp.motion = motion
			root.add_child(camp)
			for side in [-1, 1]:
				art.box(Vector3(side * 1.35, 0.07, -0.45), Vector3(0.85, 0.20, 1.97), WATER, Basis.IDENTITY, 2)
				art.oval(Vector3(side * 1.35, 0.23, -1.18), Vector3(0.75, 0.24, 0.42), CLOTH)
			height = 1.74
		"porter":
			_actor(root, Vector3.ZERO, "Barbarian")
			_actor(root, Vector3(-1.1, 0, -0.33), "Ranger")
			art.prop(Vector3(1.09, 0, -0.16), "Crate_Wooden.gltf", -0.42, 0.78)
		"shrine":
			art.pennant(Vector3.ZERO, DARK, Color("c34540"), 2.0)
			art.box(Vector3(0, 0.11, 0), Vector3(0.68, 0.38, 0.71), Color("827e6b"), Basis.IDENTITY, 1)
			height = 2.57
		"chest":
			art.box(Vector3(0, 0.25, 0), Vector3(1.28, 0.64, 0.85), PINE)
			for side in [-0.43, 0.43]:
				art.box(Vector3(side, 0.25, 0), Vector3(0.17, 0.65, 0.89), DARK)
			art.box(Vector3(0, 0.49, 0.44), Vector3(0.23, 0.29, 0.11), BRASS)
			if done:
				art.box(Vector3(0, 0.97, -0.42), Vector3(1.33, 0.17, 0.93), WATER, Basis(Vector3.RIGHT, 1.72))
				Evidence.build(root, Vector3.UP * 0.57, "order")
			else:
				art.box(Vector3(0, 0.63, 0), Vector3(1.33, 0.17, 0.93), WATER)
			height = 1.4
		"grave":
			for n in 4:
				var width := 1.5 - 0.28 * n
				art.box(Vector3(0, 0.09 + 0.23 * n, 0), Vector3(width, 0.25, width * 0.75),
					Color("767674").lightened(n * 0.08), Basis(Vector3.UP, sin(n * 4.0) * 0.33), 1)
			height = 1.62
		"cask":
			art.prop(Vector3.ZERO, "Barrel.gltf", 0.4, 1.06)
			art.prop(Vector3(-1.11, 0, -0.67), "Barrel.gltf", -0.7, 0.76)
			height = 1.89
		"mechanism":
			Evidence.build(root, Vector3.ZERO, "mechanism")
			height = 1.55
		"desk", "tiles", "bottles":
			_desk(art)
			if kind == "desk":
				Evidence.build(root, Vector3.UP * 0.73, "ledger")
			elif kind == "bottles":
				for i in 4:
					var colour: Color = [GLASS, AMBER, Color("e98860"), Color("9fc960")][i]
					var p := Vector3((i - 1.5) * 0.35, 0.94, 0)
					art.oval(p, Vector3(0.3, 0.44, 0.3), colour)
					art.box(p + Vector3.UP * 0.22, Vector3(0.12, 0.2, 0.12), colour, Basis.IDENTITY, 3)
			else:
				for n in 5:
					art.box(Vector3(0, 0.79 + n * 0.11, 0), Vector3(1.19, 0.09, 0.61),
						WATER.lightened(0.09 * n), Basis(Vector3.UP, n * 0.09), 2)
			height = 1.87
	if ghost:
		var lamp := Evidence.lantern(root, Vector3.UP * (height + 0.2))
		lamp.rotation.z = PI
		lamp.scale = Vector3.ONE * 0.78
	if done:
		var tint := GLASS if result == "found" else (Color("6fb78b") if result == "left" else Color("ce809e"))
		art.pennant(Vector3(0.8, 0, 0.4), DARK, tint, 1.5)
	elif not ghost:
		stars(art, AMBER, height)
	art.finish()
	return group


static func bridge(root: Node3D, restored: bool) -> void:
	var art := Art.new(root)
	# Root in survey coordinates. Dark gaps in the preview turn to planks
	# when the light is bound, with a single continuous slope for the feet.
	var axis := EAST - WEST
	var basis := Basis(Vector3.BACK, atan2(axis.y, axis.x))
	var centre := WEST.lerp(EAST, 0.5)
	if restored:
		art.solid(centre - basis.y * 0.11, Vector3(axis.length(), 0.22, 3.4), basis)
		for side in [-1, 1]:
			art.solid(centre + Vector3(0, 0.48, side * 1.64), Vector3(axis.length(), 1.0, 0.13), basis)
	for i in 100:
		var p := WEST.lerp(EAST, (i + 0.5) / 100.0)
		if restored or i < 4 or i >= 96:
			art.box(p - basis.y * 0.067, Vector3(0.49, 0.13, 3.48), WATER.lightened(0.04 * (i % 3)), basis)
		elif i % 2 == 0:
			art.box(p, Vector3(0.03, 0.03, 3.28), GLASS, basis, 3)
		if i % 10 != 0: continue
		for side in [-1, 1]:
			var base := p + Vector3(0, 0, side * 1.64)
			art.box(base + Vector3.UP * 0.47, Vector3(0.18, 1.13, 0.18), DARK)
			art.box(base + Vector3.UP * 1.08, Vector3(0.24, 0.19, 0.24), GLASS, Basis.IDENTITY, 3)
	for side in [-1, 1]:
		art.box(centre + Vector3(0, 0.82, side * 1.64), Vector3(axis.length(), 0.10, 0.12), GLASS, basis, 3)
		art.box(centre + Vector3(0, 0.35, side * 1.64), Vector3(axis.length(), 0.1, 0.13), PINE, basis)
	art.finish()
