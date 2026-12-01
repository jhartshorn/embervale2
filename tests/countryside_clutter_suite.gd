extends SceneTree

const Coast = preload("res://src/world/campaign_coast.gd")
const Terrain = preload("res://src/world/campaign_terrain.gd")
const Scenery = preload("res://src/world/campaign_scenery.gd")
const Clutter = preload("res://src/world/countryside_clutter.gd")
const CHUNKS := [
	Vector2i(-3, -1), Vector2i(-2, 0), Vector2i(1, -1), Vector2i(2, 0),
	Vector2i(4, -1), Vector2i(4, 2), Vector2i(5, -3), Vector2i(5, 2),
	Vector2i(6, 0), Vector2i(6, 4), Vector2i(7, -1), Vector2i(9, 0),
	Vector2i(10, -1), Vector2i(11, 0), Vector2i(12, -5),
]
const SEEDS := ["00000001", "00112233"]

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("run")


func check(condition: bool, description: String) -> void:
	checks += 1
	if condition: return
	failures.append(description)
	printerr("FAIL · ", description)


func run() -> void:
	Scenery._load_nature()
	var variants := [{}, {}, {}, {}, {}, {}]
	var grouped := false
	var mixed_stops := {}
	var companions_fit := true
	var different_seeds := false
	var sample_seed := ""
	var sample_key := Vector2i.ZERO
	var signatures := {}
	for seed: String in SEEDS:
		var terrain := _terrain(seed)
		for key: Vector2i in CHUNKS:
			var props := _plan(terrain, key)
			check(props.size() <= 24 and _safe(terrain, key, props), "a bounded footprint leaves routes and chunk edges clear at %s %s" % [seed, key])
			for prop in props:
				variants[prop.kind][prop.variant] = true
				if prop.kind == Clutter.Kind.WAYSIDE and _mixed_stop(prop, props):
					mixed_stops[prop.variant] = true
					if sample_seed.is_empty():
						sample_seed = seed
						sample_key = key
				if prop.kind >= Clutter.Kind.ROCK:
					companions_fit = (companions_fit and prop.stop in props and prop.stop.kind == Clutter.Kind.WAYSIDE
						and prop.pose.origin.distance_to(prop.stop.pose.origin) < 9.0)
				if prop.kind == Clutter.Kind.DEADWOOD and _has_companion(prop, props):
					grouped = true
			if signatures.has(key):
				different_seeds = different_seeds or not _same_poses(signatures[key], props, Vector3.ZERO)
			else:
				signatures[key] = props
		terrain.free()
	for kind in variants.size():
		check(variants[kind].size() >= 2, "clutter class %d has multiple silhouettes in the sampled chunks" % kind)
	check(grouped, "fallen timber has nearby understory companions in real generated terrain")
	check(mixed_stops.size() == 3, "all three wayside stops combine rocks, plants and traces of use")
	check(companions_fit, "wayside companions stay close to their own stop")
	check(variants[Clutter.Kind.VERGE_PLANT].has(6) and variants[Clutter.Kind.VERGE_PLANT].has(7),
		"wooded and dry verges use distinct scrub silhouettes")
	check(different_seeds, "changing the seed changes the generated composition")
	check(not sample_seed.is_empty(), "the sample includes a fully dressed wayside stop with fitted collision")
	if not sample_seed.is_empty():
		_verify_integration(sample_seed, sample_key)
	print("COUNTRYSIDE_CLUTTER_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)


func _terrain(seed: String = "") -> Terrain:
	var terrain := Terrain.new()
	terrain.map_preview = true
	if not seed.is_empty():
		terrain.seed = seed
		terrain.campaign_coast = Coast.new(seed)
	root.add_child(terrain)
	return terrain


func _plan(terrain: Terrain, key: Vector2i, additional_clearance: Callable = Callable()) -> Array[Clutter.Prop]:
	var origin := Vector2(key) * Terrain.CHUNK_SIZE
	var nature := Scenery._placements(terrain, key, origin, terrain._scenery_reserved)
	var rocks: Array = nature[Scenery.STONE].duplicate()
	var scratch := Node3D.new()
	rocks.append_array(Scenery._build_boundaries(terrain, scratch, key, origin, terrain._scenery_reserved))
	scratch.free()
	var allowed := func(point: Vector3, margin: float) -> bool:
		return (not additional_clearance.is_valid() or additional_clearance.call(point, margin)) \
			and Scenery._allowed(terrain, point, margin, terrain._scenery_reserved)
	return Clutter.plan(terrain, key, origin, allowed, nature.slice(0, Scenery.STONE), rocks, nature.slice(Scenery.SHRUB))


func _safe(terrain: Terrain, key: Vector2i, props: Array[Clutter.Prop]) -> bool:
	var start := Vector2(key) * Terrain.CHUNK_SIZE
	for prop in props:
		var point := prop.pose.origin
		var margin := prop.radius
		if not point.is_finite() or not is_finite(margin) or margin <= 0.0: return false
		if not Rect2(start, Vector2.ONE * Terrain.CHUNK_SIZE).grow(-margin).has_point(Vector2(point.x, point.z)):
			return false
		if absf(terrain._global_z(point.z)) < Clutter.ROAD_CLEARANCE + margin: return false
		point.y = terrain.height_at(point.x, point.z)
		if not Scenery._allowed(terrain, point, margin, terrain._scenery_reserved): return false
	return true


func _has_companion(timber: Clutter.Prop, props: Array[Clutter.Prop]) -> bool:
	for detail in props:
		if detail.kind == Clutter.Kind.UNDERSTORY and detail.pose.origin.distance_to(timber.pose.origin) < 3.5:
			return true
	return false


func _mixed_stop(stop: Clutter.Prop, props: Array[Clutter.Prop]) -> bool:
	var kinds := {}
	for prop in props:
		if prop.stop == stop:
			kinds[prop.kind] = true
	return kinds.has(Clutter.Kind.ROCK) and kinds.has(Clutter.Kind.VERGE_PLANT) and kinds.has(Clutter.Kind.USE_TRACE)


func _verify_integration(seed: String, key: Vector2i) -> void:
	var terrain := _terrain(seed)
	terrain.map_preview = false
	var before := _plan(terrain, key)
	var blocked := _plan(terrain, key, func(_point: Vector3, _margin: float) -> bool: return false)
	check(blocked.is_empty(), "layout honors reservations before creating props")
	check(_same_poses(before, _plan(terrain, key), Vector3.ZERO), "rebuilding a chunk yields identical variant, scale and rotation")
	var start := Vector3(key.x, 0, key.y) * Terrain.CHUNK_SIZE + Vector3(24, 0, 24)
	var game_chunk := terrain._build_chunk(key)
	var visible := _check_mesh(game_chunk, before)
	_check_collision(game_chunk, before)
	var wear := game_chunk.get_node_or_null("WaysideGroundWear") as MeshInstance3D
	check(wear != null and wear.mesh.get_surface_count() == 1 and wear.get_child_count() == 0
		and wear.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		"wayside wear shares one terrain-following surface without collision or shadows")

	var preview := _terrain(seed)
	var preview_chunk := preview._build_chunk(key)
	var preview_visible := _check_mesh(preview_chunk, before)
	check(preview_chunk.get_node_or_null("ClutterObstacles") == null and visible != null and preview_visible != null
		and visible.mesh.surface_get_arrays(0) == preview_visible.mesh.surface_get_arrays(0),
		"the atlas builds the same visible clutter with no gameplay body")
	preview.free()

	var displacement := terrain.rebase(start)
	var after := _plan(terrain, Vector2i.ZERO)
	check(displacement != Vector3.ZERO and _same_poses(before, after, displacement),
		"rebase preserves positions, variant and orientation in world space")
	terrain.free()

	var legacy := _terrain()
	var legacy_chunk := legacy._build_chunk(key)
	check(legacy_chunk.get_node_or_null("CountrysideClutter") == null and legacy_chunk.get_node_or_null("ClutterObstacles") == null,
		"legacy terrain does not receive campaign clutter or its collisions")
	legacy.free()


func _check_mesh(chunk: Node3D, props: Array[Clutter.Prop]) -> MeshInstance3D:
	var visible := chunk.get_node_or_null("CountrysideClutter") as MeshInstance3D
	var vertices := 0
	for prop in props:
		vertices += prop.model.surface_get_array_len(0)
	check(visible != null and chunk.find_children("CountrysideClutter*", "MeshInstance3D", false, false).size() == 1
		and visible.mesh.get_surface_count() == 1 and visible.mesh.surface_get_array_len(0) == vertices
		and visible.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		"one visible surface contains all planned variants at the normal terrain entry point")
	return visible


func _check_collision(chunk: Node3D, props: Array[Clutter.Prop]) -> void:
	var body := chunk.get_node_or_null("ClutterObstacles") as StaticBody3D
	check(body != null and chunk.find_children("ClutterObstacles*", "StaticBody3D", false, false).size() == 1
		and body.collision_layer == 1 and body.collision_mask == 0 and body.get_child_count() == 0,
		"one layer-one static body carries the chunk's fitted obstacles")
	if body == null: return
	var expected: Array[Dictionary] = []
	for prop in props:
		for hull in prop.hulls():
			expected.append({"pose": prop.pose, "hull": hull})
	var matches := body.get_shape_owners().size() == expected.size()
	for owner: int in body.get_shape_owners():
		if body.shape_owner_get_shape_count(owner) != 1:
			matches = false
			continue
		var shape := body.shape_owner_get_shape(owner, 0) as ConvexPolygonShape3D
		var pose := body.shape_owner_get_transform(owner)
		var found := -1
		for index in expected.size():
			if _fits_hull(shape, pose, expected[index]):
				found = index
				break
		matches = matches and found >= 0
		if found >= 0: expected.remove_at(found)
	check(matches and expected.is_empty(), "every solid contribution has a scaled convex hull at its rendered pose")


func _fits_hull(shape: ConvexPolygonShape3D, pose: Transform3D, expected: Dictionary) -> bool:
	var visual: Transform3D = expected.pose
	if shape == null or not pose.origin.is_equal_approx(visual.origin) or not pose.basis.is_equal_approx(visual.basis.orthonormalized()):
		return false
	var hull: PackedVector3Array = expected.hull
	if shape.points.size() != hull.size(): return false
	for i in hull.size():
		if not shape.points[i].is_equal_approx(hull[i] * visual.basis.get_scale()): return false
	return true


func _same_poses(before: Array, after: Array, shift: Vector3) -> bool:
	if before.size() != after.size(): return false
	for index in before.size():
		var a: Clutter.Prop = before[index]
		var b: Clutter.Prop = after[index]
		if a.kind != b.kind or a.variant != b.variant or a.pose.origin.distance_to(b.pose.origin + shift) > 0.003:
			return false
		if (a.pose.basis.x.distance_to(b.pose.basis.x) > 0.001 or a.pose.basis.y.distance_to(b.pose.basis.y) > 0.001
				or a.pose.basis.z.distance_to(b.pose.basis.z) > 0.001):
			return false
	return true
