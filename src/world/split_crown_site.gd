extends RefCounted
## Seeded stone-circle layouts and their streamed surface geometry.

const Generator = preload("res://src/world/generator.gd")
const Stones = preload("res://src/world/fane_standing_stones.gd")
const CoastalPlan = preload("res://src/world/coastal_plan.gd")
const SplitCrown = preload("res://src/game/split_crown.gd")

const STREAM := "split-crown-v1"
const PRESENCE_STREAM := "stone-circle-presence-v1"
const PLACEMENT_STREAM := "stone-circle-placement-v1"
const LAYOUT_STREAM := "stone-circle-layout-v1"
const PRESENCE_LIMIT := 429496730 # One tenth of the unsigned 32-bit draw range.
const CHUNK_CANDIDATES := 24
const MINIMUM_SEPARATION := 96.0
const RESERVATION_RADIUS := 10.5
const RETURN_OFFSET := Vector3(0.0, 0.0, 5.8)
const APPROACH_HALF_WIDTH := 2.0

static var path_material: StandardMaterial3D


static func plan_chunk(seed: String, terrain: Node3D, chunk_x: int, chunk_z: int, legacy: Dictionary = {}) -> Dictionary:
	var id := SplitCrown.key(chunk_x, chunk_z)
	if Generator.draw(seed, PRESENCE_STREAM, id) >= PRESENCE_LIMIT: return {}
	var chunk_size: float = terrain.CHUNK_SIZE
	var origin_x := float(chunk_x) * chunk_size
	var origin_z := float(chunk_z) * chunk_size
	for attempt in CHUNK_CANDIDATES:
		var point := Vector2(
			lerpf(48.0, 80.0, _chunk_fraction(seed, id + "/x", attempt)),
			lerpf(48.0, 80.0, _chunk_fraction(seed, id + "/z", attempt))
		).snapped(Vector2.ONE * 0.25)
		if _near_legacy(point, chunk_x, chunk_z, legacy, chunk_size): continue
		var yaw := lerpf(-0.53, 0.53, _chunk_fraction(seed, id + "/facing", attempt))
		var direction := Vector2(sin(yaw), cos(yaw))
		var trail := point + direction * lerpf(13.0, 22.0, _chunk_fraction(seed, id + "/trail", attempt))
		if _chunk_suitable(terrain, point, trail, direction, origin_x, origin_z):
			var layout_seed := "%08X" % Generator.draw(seed, LAYOUT_STREAM, id)
			return {
				"id": id, "chunk": [chunk_x, chunk_z], "version": SplitCrown.VERSION,
				"position": point, "trail": trail, "yaw": yaw, "layout_seed": layout_seed,
				"name": SplitCrown.generated_name(layout_seed),
			}
	return {}


static func _chunk_fraction(seed: String, tag: String, attempt: int) -> float:
	return float(Generator.draw(seed, PLACEMENT_STREAM, tag, attempt) >> 8) / 16777215.0


static func _near_legacy(point: Vector2, x: int, z: int, legacy: Dictionary, chunk_size: float) -> bool:
	if legacy.is_empty(): return false
	var dx := int(legacy.chunk[0]) - x
	var dz := int(legacy.chunk[1]) - z
	if absi(dx) > 1 or absi(dz) > 1: return false
	var centre: Vector2 = legacy.position + Vector2(dx * chunk_size, dz * chunk_size)
	return point.distance_squared_to(centre) < MINIMUM_SEPARATION ** 2


static func _chunk_suitable(terrain: Node3D, point: Vector2, trail: Vector2, direction: Vector2,
		origin_x: float, origin_z: float) -> bool:
	var height := _surface_height(terrain, point, origin_x, origin_z)
	if terrain.circle_scenery_reserved(origin_x + point.x, origin_z + point.y, height, RESERVATION_RADIUS):
		return false
	# Check the whole stone footprint, then the exact return landing.
	for across in [-6.5, 0.0, 6.5]:
		for along in [-6.1, 0.0, 5.0]:
			if not _walkable(terrain, point + Vector2(across, along), origin_x, origin_z, 0.43):
				return false
	if not _walkable(terrain, point + direction * RETURN_OFFSET.z, origin_x, origin_z, 0.43):
		return false
	# A short trail leads to the hillside. Its centre and margins must stay dry
	# and skirt existing structures regardless of the streaming order.
	var across_trail := direction.orthogonal()
	var steps := ceili(point.distance_to(trail) / 2.5)
	for index in range(1, steps + 1):
		var station := point.lerp(trail, float(index) / steps)
		var level := _surface_height(terrain, station, origin_x, origin_z)
		if terrain.circle_scenery_reserved(origin_x + station.x, origin_z + station.y, level, APPROACH_HALF_WIDTH):
			return false
		for width in [-1.6, 0.0, 1.6]:
			if not _walkable(terrain, station + across_trail * width, origin_x, origin_z, 0.58):
				return false
	return true


static func _walkable(terrain: Node3D, point: Vector2, origin_x: float, origin_z: float, maximum_slope: float) -> bool:
	var level := _surface_height(terrain, point, origin_x, origin_z)
	if level - terrain.circle_water_level(origin_x + point.x, origin_z + point.y) < 1.2: return false
	var dx := _surface_height(terrain, point + Vector2(0.5, 0), origin_x, origin_z) - _surface_height(terrain, point - Vector2(0.5, 0), origin_x, origin_z)
	var dz := _surface_height(terrain, point + Vector2(0, 0.5), origin_x, origin_z) - _surface_height(terrain, point - Vector2(0, 0.5), origin_x, origin_z)
	return Vector2(dx, dz).length_squared() <= maximum_slope * maximum_slope


static func ground_height_for(terrain: Node3D, site: Dictionary, offset: Vector2 = Vector2.ZERO) -> float:
	var point: Vector2 = site.position + offset
	var chunk_size: float = terrain.CHUNK_SIZE
	return _surface_height(terrain, point, float(site.chunk[0]) * chunk_size, float(site.chunk[1]) * chunk_size)


static func _surface_height(terrain: Node3D, point: Vector2, origin_x: float, origin_z: float) -> float:
	# Interpolate the two triangles built by CampaignTerrain. Keep the chunk
	# origin in double-precision scalars and do vector math on the local tile.
	var spacing: float = CoastalPlan.TERRAIN_SAMPLE_SPACING
	var corner := (point / spacing).floor() * spacing
	var uv := (point - corner) / spacing
	var x := origin_x + corner.x
	var z := origin_z + corner.y
	var samples: RefCounted = terrain.samples
	var east: float = samples.height_at(x + spacing, z)
	var south: float = samples.height_at(x, z + spacing)
	if uv.x + uv.y <= 1.0:
		var here: float = samples.height_at(x, z)
		return here + (east - here) * uv.x + (south - here) * uv.y
	var diagonal: float = samples.height_at(x + spacing, z + spacing)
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
	var offset := Vector2(world_offset.x, world_offset.z)
	var level := ground_height_for(terrain, site, offset) if terrain != null else anchor_height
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
