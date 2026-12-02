extends RefCounted
## A rare, seeded ridge site with a footpath back to an established valley road.

const Generator = preload("res://src/world/generator.gd")
const Routes = preload("res://src/world/valley_routes.gd")
const Stones = preload("res://src/world/fane_standing_stones.gd")
const CoastalPlan = preload("res://src/world/coastal_plan.gd")
const SplitCrown = preload("res://src/game/split_crown.gd")

const STREAM := "split-crown-v1"
const RESERVATION_RADIUS := 10.5
const RETURN_OFFSET := Vector3(0.0, 0.0, 5.8)
const APPROACH_HALF_WIDTH := 2.0
const SURVEY_TRIES := 48

static var path_material: StandardMaterial3D


static func plan(seed: String, terrain: Node3D) -> Dictionary:
	if Generator.draw(seed, STREAM, "presence") >> 30 != 0: return {}
	var segments: Array[Array] = []
	for road: Dictionary in Routes.ROADS:
		var points: Array = road.points
		for index in range(1, points.size()):
			var a: Vector2 = points[index - 1]
			var b: Vector2 = points[index]
			if a.distance_squared_to(b) >= 26.0 ** 2:
				segments.append([a, b])
	for attempt in SURVEY_TRIES:
		var segment := segments[Generator.draw(seed, STREAM, "road", attempt) % segments.size()]
		var trail: Vector2 = segment[0].lerp(segment[1], lerpf(0.15, 0.85, _fraction(seed, "along", attempt)))
		var yaw := lerpf(-0.53, 0.53, _fraction(seed, "facing", attempt))
		var facing := Vector2(sin(yaw), cos(yaw))
		var distance := lerpf(28.0, 45.0, _fraction(seed, "distance", attempt))
		var point := (trail - facing * distance).snapped(Vector2.ONE * 0.25)
		if _suitable(terrain, point, trail):
			var layout_seed := "%08X" % Generator.draw(seed, STREAM, "layout")
			return {"id": SplitCrown.ID, "version": SplitCrown.VERSION, "position": point,
				"yaw": yaw, "trail": trail, "layout_seed": layout_seed,
				"name": SplitCrown.generated_name(layout_seed)}
	return {}


static func _fraction(seed: String, tag: String, ordinal: int) -> float:
	return float(Generator.draw(seed, STREAM, tag, ordinal) >> 8) / 16777215.0


static func _suitable(terrain: Node3D, point: Vector2, trail: Vector2) -> bool:
	if absf(point.y) < 36.0 or point.x > 1518.0: return false
	var origin := Vector2(terrain._global_x(0.0), terrain._global_z(0.0))
	var centre_height := ground_height(terrain, point)
	var local := point - origin
	if terrain.bank_scenery_reserved(Vector3(local.x, centre_height, local.y), RESERVATION_RADIUS): return false
	if centre_height < ground_height(terrain, trail) + 0.8: return false
	# Walk the centre and margins from the hatch to the established road,
	# inspecting the same sampled triangles the streamed terrain uses.
	var sideways := (trail - point).normalized().orthogonal()
	var steps := ceili(point.distance_to(trail) / 2.5)
	for index in range(steps + 1):
		var station := point.lerp(trail, float(index) / steps)
		for across in [-1.6, 0.0, 1.6]:
			if not _walkable(terrain, station + sideways * across, origin, 0.58): return false
	for across in [-6.5, 0.0, 6.5]:
		for along in [-6.1, 0.0, 5.0]:
			if not _walkable(terrain, point + Vector2(across, along), origin, 0.37): return false
	return true


static func _walkable(terrain: Node3D, point: Vector2, origin: Vector2, maximum_slope: float) -> bool:
	var local := point - origin
	var level := ground_height(terrain, point)
	if level - terrain._campaign_water_level(local.x, local.y) < 1.2: return false
	var dx := ground_height(terrain, point + Vector2(0.5, 0)) - ground_height(terrain, point - Vector2(0.5, 0))
	var dz := ground_height(terrain, point + Vector2(0, 0.5)) - ground_height(terrain, point - Vector2(0, 0.5))
	return Vector2(dx, dz).length_squared() <= maximum_slope * maximum_slope


static func ground_height(terrain: Node3D, point: Vector2) -> float:
	var spacing: float = CoastalPlan.TERRAIN_SAMPLE_SPACING
	var corner := (point / spacing).floor() * spacing
	var uv := (point - corner) / spacing
	var samples: RefCounted = terrain.samples
	var east: float = samples.height_at(corner.x + spacing, corner.y)
	var south: float = samples.height_at(corner.x, corner.y + spacing)
	if uv.x + uv.y <= 1.0:
		var here: float = samples.height_at(corner.x, corner.y)
		return here + (east - here) * uv.x + (south - here) * uv.y
	var diagonal: float = samples.height_at(corner.x + spacing, corner.y + spacing)
	return diagonal + (south - diagonal) * (1.0 - uv.x) + (east - diagonal) * (1.0 - uv.y)


static func reserve(site: Dictionary, point: Vector2, margin: float) -> bool:
	var centre: Vector2 = site.position
	if point.distance_squared_to(centre) <= (RESERVATION_RADIUS + margin) ** 2: return true
	var trail: Vector2 = site.get("trail", centre)
	if trail == centre: return false
	var closest := Geometry2D.get_closest_point_to_segment(point, centre, trail)
	return point.distance_squared_to(closest) <= (APPROACH_HALF_WIDTH + margin) ** 2


static func local_approach(site: Dictionary) -> Vector3:
	return RETURN_OFFSET.rotated(Vector3.UP, site.yaw)


static func local_entry(_site: Dictionary) -> Vector3:
	return Vector3.ZERO


static func build(parent: Node3D, site: Dictionary, local_anchor: Vector3, terrain: Node3D = null) -> Node3D:
	var ring := StaticBody3D.new()
	ring.name = "SplitCrown"
	ring.position = local_anchor
	ring.rotation.y = site.yaw
	ring.collision_layer = 1
	ring.collision_mask = 0
	var collision: StaticBody3D = ring if terrain == null or not terrain.map_preview else null
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seed := Generator.draw(site.layout_seed, STREAM, "stones") % 32768
	var ruined_side := 1.0 if Generator.draw(site.layout_seed, STREAM, "fall") & 1 else -1.0
	var broad := Generator.draw(site.layout_seed, STREAM, "outline") & 1 != 0
	var arch_x := 1.85 if broad else 1.45
	var rear_z := -4.7 if broad else -5.25
	var left := _foot(Vector2(-arch_x, rear_z + 0.15), site, local_anchor.y, terrain)
	var right := _foot(Vector2(arch_x, rear_z - 0.22), site, local_anchor.y, terrain)
	_arch(surface, collision, left, right, seed)

	var across := 5.15 if broad else 4.40
	for side: float in [-1.0, 1.0]:
		var is_ruined := side == ruined_side
		var shoulder := _foot(Vector2(side * (across - 0.40), -3.05), site, local_anchor.y, terrain)
		var middle := _foot(Vector2(side * across, -0.25), site, local_anchor.y, terrain)
		var tip := _foot(Vector2(side * (across - 0.95), 2.85), site, local_anchor.y, terrain)
		var side_seed := seed + 3 if side < 0.0 else seed + 8
		Stones._stone(surface, collision, Transform3D(Basis(Vector3.UP, side * 0.58), shoulder),
			Vector3(1.55, 1.3 if is_ruined else 3.60, 1.18), side_seed)
		Stones._stone(surface, collision, Transform3D(Basis(Vector3.UP, side * 1.34), middle),
			Vector3(1.84, 2.40 if is_ruined else 3.20, 1.35), side_seed + 1)
		Stones._stone(surface, collision, Transform3D(Basis(Vector3.UP, side * 0.46), tip),
			Vector3(1.27, 1.88 if is_ruined else 2.55, 1.03), side_seed + 2)
		if is_ruined:
			# Fallen cap and smaller fragment land to the same side of the broken ring.
			var fallen := _foot(Vector2(side * (across + 1.1), -1.98), site, local_anchor.y, terrain)
			Stones._stone(surface, collision, Transform3D(Basis(Vector3.UP, side * 0.9), fallen),
				Vector3(2.42, 0.85, 1.30), side_seed + 3)
			var chip := _foot(Vector2(side * (across + 2.0), -0.86), site, local_anchor.y, terrain)
			Stones._stone(surface, collision, Transform3D(Basis.IDENTITY, chip),
				Vector3(1.03, 0.61, 0.94), side_seed + 4)
		# Low stones frame the entrance without closing the approach.
		var curb := _foot(Vector2(side * 1.38, -0.10), site, local_anchor.y, terrain, 0.1)
		Stones._stone(surface, collision, Transform3D(Basis.IDENTITY, curb),
			Vector3(0.56, 0.46, 2.82), side_seed + 7)
	_stair(surface, site, local_anchor.y, terrain)
	var visual := MeshInstance3D.new()
	visual.name = "StandingStones"
	visual.mesh = surface.commit()
	visual.material_override = Stones._material()
	ring.add_child(visual)
	_add_trail(ring, site, local_anchor.y, terrain)
	parent.add_child(ring)
	return ring


static func _arch(surface: SurfaceTool, body: StaticBody3D, left: Vector3, right: Vector3, seed: int) -> void:
	var span := Vector2(right.x - left.x, right.z - left.z)
	var turn := -span.angle()
	var left_size := Vector3(1.62, 4.54, 1.38)
	var right_size := Vector3(1.51, 4.24, 1.48)
	Stones._stone(surface, body, Transform3D(Basis(Vector3.UP, turn - 0.09), left), left_size, seed)
	Stones._stone(surface, body, Transform3D(Basis(Vector3.UP, turn + 0.16), right), right_size, seed + 1)
	var a := left + Vector3.UP * (left_size.y - 0.19)
	var b := right + Vector3.UP * (right_size.y - 0.19)
	var lean := atan2(b.y - a.y, span.length())
	var basis := Basis(Vector3.UP, turn) * Basis(Vector3.BACK, lean)
	Stones._stone(surface, body, Transform3D(basis, a.lerp(b, 0.5)),
		Vector3(a.distance_to(b) + 1.24, 0.77, 1.51), seed + 2)


static func _foot(point: Vector2, site: Dictionary, anchor_height: float, terrain: Node3D, embed: float = 0.27) -> Vector3:
	var world_offset := Vector3(point.x, 0.0, point.y).rotated(Vector3.UP, site.yaw)
	var absolute: Vector2 = site.position + Vector2(world_offset.x, world_offset.z)
	var level := ground_height(terrain, absolute) if terrain != null else anchor_height
	return Vector3(point.x, level - anchor_height - embed, point.y)


static func _stair(surface: SurfaceTool, site: Dictionary, height: float, terrain: Node3D) -> void:
	# The treads suggest a cut into the ridge. Ground beneath stays continuous
	# for the approach and loading transition.
	var colours := [Color("25252a"), Color("474745"), Color("5e5b53"),
		Color("747167"), Color("93907f")]
	for index in colours.size():
		var back := -1.55 + index * 0.58
		var front := back + 0.58
		var lift := -0.045 - float(index) * 0.014
		var corners := [
			_foot(Vector2(-1.11, back), site, height, terrain, lift),
			_foot(Vector2(1.11, back), site, height, terrain, lift),
			_foot(Vector2(-1.11, front), site, height, terrain, lift + 0.014),
			_foot(Vector2(1.11, front), site, height, terrain, lift + 0.014),
		]
		for corner in [0, 1, 2, 1, 3, 2]:
			surface.set_normal(Vector3.UP)
			surface.set_color(colours[index])
			surface.add_vertex(corners[corner])


static func _add_trail(parent: Node3D, site: Dictionary, height: float, terrain: Node3D) -> void:
	if terrain == null or not site.has("trail"): return
	var destination: Vector2 = site.trail - site.position
	if destination.length_squared() < 4.0: return
	var rotated := Vector3(destination.x, 0.0, destination.y).rotated(Vector3.UP, -float(site.yaw))
	var near := Vector2(0, 1.34)
	var far := Vector2(rotated.x, rotated.z)
	var along := (far - near).normalized()
	var cross := Vector2(along.y, -along.x)
	var steps := ceili(near.distance_to(far) / 0.85)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var vertex_index := 0
	for step in range(steps + 1):
		var progress := float(step) / steps
		var centre := near.lerp(far, progress)
		var width := 1.10 + 0.16 * sin(progress * 27.0) + 0.10 * cos(progress * 15.0)
		var opacity := 0.38 * smoothstep(0.0, 0.10, progress) * (1.0 - smoothstep(0.78, 1.0, progress))
		for offset: float in [-1.0, 0.0, 1.0]:
			var point := centre + cross * width * offset
			surface.set_normal(Vector3.UP)
			surface.set_color(Color(0.65, 0.55, 0.41, opacity if offset == 0.0 else 0.0))
			surface.add_vertex(_foot(point, site, height, terrain, -0.065))
		if step > 0:
			for lane in 2:
				var a := vertex_index - 3 + lane
				var b := a + 1
				var c := a + 3
				for index in [a, b, c, b, c + 1, c]: surface.add_index(index)
		vertex_index += 3
	if path_material == null:
		path_material = StandardMaterial3D.new()
		path_material.vertex_color_use_as_albedo = true
		path_material.vertex_color_is_srgb = true
		path_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		path_material.roughness = 1.0
	var track := MeshInstance3D.new()
	track.name = "WornApproach"
	track.mesh = surface.commit()
	track.material_override = path_material
	track.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(track)
