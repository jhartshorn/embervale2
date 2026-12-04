extends RefCounted
## Streamed rock cuts with a walk-in timber portal and a terrain-fitted rail apron.

const Mine = preload("res://src/game/abandoned_mine.gd")
const Generator = preload("res://src/world/generator.gd")
const Circles = preload("res://src/world/split_crown_site.gd")
const Stones = preload("res://src/world/fane_standing_stones.gd")
const Dressing = preload("res://src/world/valley_dressing.gd")
const MINECART = preload("res://assets/scenery/abandoned-mine/Minecart.glb")
const WOOD = preload("res://assets/scenery/ground/stylized_wood_planks_002.png")

const PRESENCE_STREAM := "abandoned-mine-presence-v1"
const PLACEMENT_STREAM := "abandoned-mine-placement-v1"
const LAYOUT_STREAM := "abandoned-mine-layout-v1"
const FACADE_STREAM := "abandoned-mine-facade-v1"
const PRESENCE_LIMIT := 322122547 # 7.5% of the unsigned 32-bit draw range.
const SITE_RADIUS := 11.5
const ENTRY := Vector3(0.0, 0.0, -0.90)
const LANDING := Vector3(0.0, 0.0, 5.80)
const BEAM_HALF_SPAN := 1.79
const TRACK_GAUGE := 0.60
const IRON := Color("655b51")

static var box_mesh := BoxMesh.new()
static var wheel_mesh: CylinderMesh
static var rock_finishes: Dictionary = {}


static func plan_chunk(seed: String, terrain: Node3D, cx: int, cz: int, legacy_circle: Dictionary = {}) -> Dictionary:
	var id := Mine.key(cx, cz)
	if Generator.draw(seed, PRESENCE_STREAM, id) >= PRESENCE_LIMIT: return {}
	if not Circles.plan_chunk(seed, terrain, cx, cz, legacy_circle).is_empty(): return {}
	var side: float = terrain.CHUNK_SIZE
	var layout_seed := "%08X" % Generator.draw(seed, LAYOUT_STREAM, id)
	var site := {
		"id": id, "chunk": [cx, cz], "version": Mine.VERSION,
		"layout_seed": layout_seed, "name": Mine.generated_name(layout_seed),
	}
	# Modern sites in neighboring chunks are at least 96 m apart. A saved
	# circle from the original generator can sit closer to a tile edge.
	for attempt in 24:
		var point := Vector2(
			lerpf(48.0, 80.0, _draw(seed, id + "/x", attempt)),
			lerpf(48.0, 80.0, _draw(seed, id + "/z", attempt))
		).snapped(Vector2.ONE * 0.25)
		if _near_legacy(point, cx, cz, side, legacy_circle): continue
		var yaw := lerpf(-0.48, 0.48, _draw(seed, id + "/mouth", attempt))
		var direction := Vector2(sin(yaw), cos(yaw))
		site["position"] = point
		site["yaw"] = yaw
		site["trail"] = point + direction * lerpf(14.0, 22.0, _draw(seed, id + "/trail", attempt))
		if _suitable(terrain, site, direction): return site
	return {}


static func _draw(seed: String, id: String, attempt: int) -> float:
	return float(Generator.draw(seed, PLACEMENT_STREAM, id, attempt) >> 8) / 16777215.0


static func _near_legacy(point: Vector2, cx: int, cz: int, span: float, legacy: Dictionary) -> bool:
	if legacy.is_empty(): return false
	var dx := int(legacy.chunk[0]) - cx
	var dz := int(legacy.chunk[1]) - cz
	if absi(dx) > 1 or absi(dz) > 1: return false
	var centre: Vector2 = legacy.position + Vector2(dx * span, dz * span)
	return centre.distance_squared_to(point) < 64.0 ** 2


static func _suitable(terrain: Node3D, site: Dictionary, direction: Vector2) -> bool:
	var span: float = terrain.CHUNK_SIZE
	var x := float(site.chunk[0]) * span + float(site.position.x)
	var z := float(site.chunk[1]) * span + float(site.position.y)
	var height := ground_height_for(terrain, site)
	if terrain.circle_scenery_reserved(x, z, height, SITE_RADIUS): return false
	var across := Vector2(direction.y, -direction.x)
	# Validate the inner throat, footprint and return level before dressing it.
	for along: float in [-5.2, -1.0, 2.0, LANDING.z]:
		for width: float in [-5.0, 0.0, 5.0]:
			if not _walkable(terrain, site, direction * along + across * width, x, z, 0.43): return false
	var distance: float = site.position.distance_to(site.trail)
	for index in range(1, ceili(distance / 2.3) + 1):
		var offset := direction * minf(distance, index * 2.3)
		var level := ground_height_for(terrain, site, offset)
		if terrain.circle_scenery_reserved(x + offset.x, z + offset.y, level, 2.0): return false
		for width: float in [-1.7, 0.0, 1.7]:
			if not _walkable(terrain, site, offset + across * width, x, z, 0.53): return false
	return true


static func _walkable(terrain: Node3D, site: Dictionary, offset: Vector2,
		x: float, z: float, max_grade: float) -> bool:
	var height := ground_height_for(terrain, site, offset)
	if height - terrain.circle_water_level(x + offset.x, z + offset.y) < 1.3: return false
	var east := ground_height_for(terrain, site, offset + Vector2(0.5, 0))
	var west := ground_height_for(terrain, site, offset - Vector2(0.5, 0))
	var south := ground_height_for(terrain, site, offset + Vector2(0, 0.5))
	var north := ground_height_for(terrain, site, offset - Vector2(0, 0.5))
	return Vector2(east - west, south - north).length_squared() <= max_grade * max_grade


static func reserve(site: Dictionary, point: Vector2, margin: float) -> bool:
	return point.distance_squared_to(site.position) <= (SITE_RADIUS + margin) ** 2 \
		or Circles.reserve(site, point, margin)


static func ground_height_for(terrain: Node3D, site: Dictionary, offset: Vector2 = Vector2.ZERO) -> float:
	return Circles.ground_height_for(terrain, site, offset)


static func local_entry(site: Dictionary) -> Vector3:
	return ENTRY.rotated(Vector3.UP, site.yaw)


static func local_approach(site: Dictionary) -> Vector3:
	return LANDING.rotated(Vector3.UP, site.yaw)


static func build(parent: Node3D, site: Dictionary, anchor: Vector3, terrain: Node3D) -> Node3D:
	var mine := Node3D.new()
	mine.name = "AbandonedMine"
	mine.position = anchor
	mine.rotation.y = site.yaw
	var solid: StaticBody3D
	if not terrain.map_preview:
		solid = StaticBody3D.new()
		solid.name = "MineRockAndTimber"
		solid.collision_layer = 1
		solid.collision_mask = 0
		mine.add_child(solid)
	var rock := _surface()
	var wood := _surface()
	var iron := _surface()
	var seed := Generator.draw(site.layout_seed, FACADE_STREAM, "profile") % 32768
	var cart_side := -1.0 if (seed & 1) == 0 else 1.0
	var tall := (seed & 2) != 0
	var stone := Color("8e8981") if (seed & 4) == 0 else Color("798184")
	var grade := _grade.bind(terrain, site, anchor.y)
	_cut(rock, solid, grade, seed, cart_side, tall)
	var frame_z := 0.15
	_portal(wood, iron, solid, grade, frame_z, 3.25)
	_portal(wood, iron, solid, grade, -2.35, 3.12)
	_track(wood, iron, grade)
	_spoil(rock, grade, seed, cart_side)
	_make_cart(mine, solid, grade, seed, cart_side)
	_add_mesh(mine, "QuarriedOutcrop", rock, _rock_finish(stone))
	_add_mesh(mine, "TimberShoring", wood, Dressing.material(Color("9e876b"), WOOD))
	_add_mesh(mine, "RustRailsAndBands", iron, Dressing.material(IRON))
	_shadows(mine, solid, grade)
	_lantern(mine, grade, cart_side, not terrain.map_preview)
	Circles._add_trail(mine, site, anchor.y, terrain)
	parent.add_child(mine)
	return mine


static func _grade(point: Vector3, terrain: Node3D, site: Dictionary, origin_y: float) -> float:
	var offset := point.rotated(Vector3.UP, site.yaw)
	return ground_height_for(terrain, site, Vector2(offset.x, offset.z)) - origin_y


static func _cut(rock: SurfaceTool, solid: StaticBody3D, grade: Callable,
		seed: int, cart_side: float, tall: bool) -> void:
	for side: float in [-1.0, 1.0]:
		var major := side == cart_side
		_rock(rock, solid, grade, Vector3(side * 3.39, 0.0, -1.45),
			Vector3(3.02, 4.55 if major else 4.03, 4.30), 0.0, seed + int(side + 1))
		_rock(rock, solid, grade, Vector3(side * 4.92, 0.0, -3.34),
			Vector3(3.76, 3.38 if major else 2.63, 5.56), side * 0.24, seed + int(side + 3))
		_rock(rock, solid, grade, Vector3(side * 5.76, 0.0, -1.02),
			Vector3(2.55, 1.69, 2.84), -side * 0.33, seed + int(side + 5))
	_rock(rock, solid, grade, Vector3(-cart_side * 0.54, 0.0, -6.57),
		Vector3(7.82, 6.85 if tall else 6.08, 4.04), cart_side * 0.12, seed + 8)
	_rock(rock, solid, grade, Vector3(cart_side * 3.26, 0.0, -6.12),
		Vector3(4.72, 5.60 if tall else 4.43, 4.32), -cart_side * 0.16, seed + 9)
	# The overhead cap is outside the walking volume. Its art can hang over
	# the passage without clipping the surface overhead camera in the throat.
	var roof_level := maxf(0.0, grade.call(Vector3(0, 0, -2.65))) + 3.48
	Stones._stone(rock, null, Transform3D(Basis(Vector3.UP, cart_side * 0.04), Vector3(0, roof_level, -2.38)),
		Vector3(6.69, 2.55 if tall else 1.95, 3.82), seed + 10)


static func _rock(surface: SurfaceTool, solid: StaticBody3D, grade: Callable, point: Vector3,
		size: Vector3, yaw: float, seed: int) -> void:
	var foot := point + Vector3.UP * (float(grade.call(point)) - minf(0.56, size.y * 0.23))
	Stones._stone(surface, solid, Transform3D(Basis(Vector3.UP, yaw), foot), size, seed)


static func _portal(wood: SurfaceTool, iron: SurfaceTool, solid: StaticBody3D,
		grade: Callable, z: float, height: float) -> void:
	var top := float(grade.call(Vector3(0, 0, z))) + height
	for side: float in [-1.0, 1.0]:
		var x := side * BEAM_HALF_SPAN
		var base := float(grade.call(Vector3(x, 0, z))) - 0.15
		var centre := Vector3(x, (base + top) * 0.5, z)
		var post := Vector3(0.44, top - base, 0.52)
		_box(wood, centre, post)
		_collider(solid, centre, post)
		for y in [base + 0.54, top - 0.18]:
			_box(iron, Vector3(x, y, z), Vector3(0.46, 0.12, 0.54))
			_box(iron, Vector3(x, y, z + 0.29), Vector3(0.065, 0.065, 0.04))
		_beam(wood, Vector3(side * 1.7, top - 0.73, z), Vector3(side * 1.08, top + 0.03, z),
			0.23, 0.37)
	_box(wood, Vector3(0, top + 0.13, z), Vector3(4.12, 0.37, 0.60))
	_box(iron, Vector3(0, top + 0.15, z + 0.315), Vector3(0.90, 0.12, 0.04))


static func _track(wood: SurfaceTool, iron: SurfaceTool, grade: Callable) -> void:
	for step in 16:
		var z := -3.62 + step * 0.78
		var west := _grounded(grade, Vector3(-1.05, 0, z), 0.075)
		var east := _grounded(grade, Vector3(1.05, 0, z), 0.075)
		_beam(wood, west, east, 0.105, 0.235)
		if step == 15: continue
		for side: float in [-1.0, 1.0]:
			var from := _grounded(grade, Vector3(side * TRACK_GAUGE, 0.0, z), 0.17)
			var to := _grounded(grade, Vector3(side * TRACK_GAUGE, 0.0, z + 0.80), 0.17)
			_beam(iron, from, to, 0.085, 0.10)
			_box(iron, from - Vector3.UP * 0.05, Vector3(0.20, 0.04, 0.17))


static func _spoil(rock: SurfaceTool, grade: Callable, seed: int, side: float) -> void:
	# A few small chipped stones mark the loading area without obstructing it.
	for index in 6:
		var step := float(index)
		var point := Vector3(-side * (2.85 + sin(step * 2.0) * 0.38), 0.0, 2.04 + step * 0.42)
		_rock(rock, null, grade, point, Vector3(0.52, 0.43, 0.48) * (1.0 - step * 0.09), step * 1.7, seed + 20 + index)


static func _make_cart(mine: Node3D, solid: StaticBody3D, grade: Callable, seed: int, side: float) -> void:
	var cart := Node3D.new()
	cart.name = "Minecart"
	var point := Vector3(side * 3.31, 0.0, 3.91)
	cart.position = _grounded(grade, point, 0.01)
	var rise_x := float(grade.call(point + Vector3.RIGHT * 0.5)) - float(grade.call(point - Vector3.RIGHT * 0.5))
	var rise_z := float(grade.call(point + Vector3.BACK * 0.5)) - float(grade.call(point - Vector3.BACK * 0.5))
	var up := Vector3(-rise_x, 1, -rise_z).normalized()
	var right := up.cross(Vector3.BACK.rotated(Vector3.UP, side * -0.17)).normalized()
	cart.basis = Basis(right, up, right.cross(up))

	var model := MINECART.instantiate() as Node3D
	model.name = "QuaterniusCartBody"
	model.rotation.y = PI * 0.5
	model.scale = Vector3.ONE * 0.68
	model.position.y = 0.40
	cart.add_child(model)
	var metal := Dressing.material(Color("51463d"))
	var chassis := _surface()
	for z: float in [-0.46, 0.46]:
		_box(chassis, Vector3(0, 0.225, z), Vector3(1.35, 0.095, 0.095))
		for x: float in [-0.62, 0.62]:
			_wheel(cart, Vector3(x, 0.225, z), metal)
			_box(chassis, Vector3(x * 1.14, 0.225, z), Vector3(0.12, 0.11, 0.11))
	_box(chassis, Vector3(0, 0.408, 0), Vector3(1.09, 0.13, 1.24))
	_add_mesh(cart, "WheelChassis", chassis, metal)
	var ore := _surface()
	for index in 5:
		var point_inside := Vector3(0.29 * sin(index * 2.43), 0.62 + 0.08 * (index % 2), 0.42 * cos(index * 2.43))
		Stones._stone(ore, null, Transform3D(Basis(Vector3.UP, index * 0.8), point_inside),
			Vector3(0.49, 0.49, 0.54), seed + 30 + index)
	_add_mesh(cart, "CartOre", ore, _rock_finish(Color("ac896c")))
	_collider(solid, cart.position + cart.basis * Vector3.UP * 0.65, Vector3(1.37, 1.18, 1.39), cart.basis)
	mine.add_child(cart)


static func _wheel(parent: Node3D, point: Vector3, metal: Material) -> void:
	if wheel_mesh == null:
		wheel_mesh = CylinderMesh.new()
		wheel_mesh.top_radius = 0.225
		wheel_mesh.bottom_radius = 0.225
		wheel_mesh.height = 0.105
		wheel_mesh.radial_segments = 14
		wheel_mesh.rings = 1
	var wheel := MeshInstance3D.new()
	wheel.name = "IronWheel"
	wheel.mesh = wheel_mesh
	wheel.material_override = metal
	wheel.position = point
	wheel.rotation.z = PI * 0.5
	parent.add_child(wheel)


static func _shadows(mine: Node3D, solid: StaticBody3D, grade: Callable) -> void:
	var shaft := _surface()
	var height := float(grade.call(Vector3(0, 0, -4.16))) + 1.36
	var back := Vector3(0.0, height, -4.25)
	var closure := Vector3(3.92, 3.62, 0.26)
	_box(shaft, back, closure)
	_collider(solid, back, closure)
	for side: float in [-1.0, 1.0]:
		var y := float(grade.call(Vector3(side * 1.86, 0, -2.30))) + 1.42
		var centre := Vector3(side * 1.87, y, -2.45)
		var wall := Vector3(0.23, 3.23, 3.55)
		_box(shaft, centre, wall)
		_collider(solid, centre, wall)
	_add_mesh(mine, "ShadowedShaft", shaft, Dressing.material(Color("302c2a")))


static func _lantern(parent: Node3D, grade: Callable, side: float, lit: bool) -> void:
	var lamp := _surface()
	var base := Vector3(-side * 1.83, float(grade.call(Vector3.ZERO)) + 2.3, 0.66)
	_box(lamp, base + Vector3.UP * 0.32, Vector3(0.085, 0.35, 0.085))
	_box(lamp, base + Vector3.UP * 0.18, Vector3(0.31, 0.11, 0.31))
	_box(lamp, base - Vector3.UP * 0.18, Vector3(0.31, 0.07, 0.31))
	for x: float in [-0.121, 0.121]:
		for z: float in [-0.121, 0.121]:
			_box(lamp, base + Vector3(x, 0, z), Vector3(0.055, 0.36, 0.055))
	_add_mesh(parent, "LampFrame", lamp, Dressing.material(IRON.darkened(0.28)))
	var glass := _surface()
	_box(glass, base, Vector3(0.205, 0.29, 0.205))
	_add_mesh(parent, "AmberLamp", glass, Dressing.material(Color("e6ad59")))
	if lit:
		var light := OmniLight3D.new()
		light.position = base + Vector3.BACK * 0.18
		light.omni_range = 5.1
		light.light_color = Color("ffbf72")
		light.light_energy = 0.62
		parent.add_child(light)


static func _surface() -> SurfaceTool:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	return tool


static func _grounded(grade: Callable, point: Vector3, lift: float) -> Vector3:
	return point + Vector3.UP * (float(grade.call(point)) + lift)


static func _box(tool: SurfaceTool, centre: Vector3, size: Vector3, axes: Basis = Basis.IDENTITY) -> void:
	tool.append_from(box_mesh, 0, Transform3D(axes * Basis.from_scale(size), centre))


static func _beam(tool: SurfaceTool, start: Vector3, finish: Vector3, width: float, depth: float) -> void:
	var axis := finish - start
	var basis := Basis(Quaternion(Vector3.UP, axis.normalized()))
	_box(tool, start.lerp(finish, 0.5), Vector3(width, axis.length(), depth), basis)


static func _collider(body: StaticBody3D, centre: Vector3, size: Vector3, axes: Basis = Basis.IDENTITY) -> void:
	if body == null: return
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.transform = Transform3D(axes, centre)
	body.add_child(collider)


static func _add_mesh(parent: Node3D, title: String, surface: SurfaceTool, finish: Material) -> void:
	var visual := MeshInstance3D.new()
	visual.name = title
	visual.mesh = surface.commit()
	visual.material_override = finish
	parent.add_child(visual)


static func _rock_finish(tint: Color) -> Material:
	if not rock_finishes.has(tint):
		var finish := Stones._material().duplicate() as StandardMaterial3D
		finish.albedo_color = tint
		rock_finishes[tint] = finish
	return rock_finishes[tint]
