extends "res://tests/primary_campaign_suite.gd"

const Landscape = preload("res://src/world/district_landscape.gd")
const EDGE_DISTANCE = 30.0
const WALK_LIMIT = 1350

class CrossingStore extends ReplayStore:
	var write_attempts := 0

	func save_session(value: RefCounted, slot: String) -> bool:
		write_attempts += 1
		return super.save_session(value, slot)

class NativeReplayCampaign extends ReplayCampaign:
	var focus_events := 0

	func _handle_lifecycle_notification(what: int) -> void:
		if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_IN]:
			focus_events += 1
			return
		super._handle_lifecycle_notification(what)

var crossings: Array[Dictionary] = []
var native_sample := false
var rendered_intervals := PackedFloat32Array()
var last_rendered_usec := 0
var slowest_rendered_interval := 0.0
var slowest_rendered_position := Vector3.ZERO


func record_rendered_frame() -> void:
	var now := Time.get_ticks_usec()
	if last_rendered_usec != 0:
		var interval := (now - last_rendered_usec) / 1000.0
		rendered_intervals.append(interval)
		if interval > slowest_rendered_interval and is_instance_valid(campaign.world) and is_instance_valid(campaign.world.player):
			slowest_rendered_interval = interval
			slowest_rendered_position = surface_position()
	last_rendered_usec = now


func render_summary() -> Dictionary:
	if rendered_intervals.is_empty(): return {}
	rendered_intervals.sort()
	var count := rendered_intervals.size()
	return {"frames": count, "median_ms": snappedf(rendered_intervals[count / 2], 0.1),
		"p95_ms": snappedf(rendered_intervals[ceili(count * 0.95) - 1], 0.1),
		"p99_ms": snappedf(rendered_intervals[ceili(count * 0.99) - 1], 0.1),
		"max_ms": snappedf(rendered_intervals[count - 1], 0.1),
		"max_world_xz": [snappedf(slowest_rendered_position.x, 0.1), snappedf(slowest_rendered_position.z, 0.1)]}


func surface_ready() -> bool:
	return is_instance_valid(campaign.world) and campaign.world.spawn_checked \
		and is_instance_valid(campaign.world.player) and campaign.world.player.is_on_floor()


func await_surface() -> bool:
	for frame in 180:
		if surface_ready(): return true
		await physics_frame
	return false


func surface_position() -> Vector3:
	var local: Vector3 = campaign.world.player.position
	var terrain: Node3D = campaign.world.terrain
	return Vector3(terrain._global_x(local.x), local.y, terrain._global_z(local.z))


func local_point(point: Vector2) -> Vector3:
	var terrain: Node3D = campaign.world.terrain
	return Vector3(point.x - terrain._global_x(0.0), 0.0, point.y - terrain._global_z(0.0))


func ground_height(point: Vector2) -> float:
	var local := local_point(point)
	var avatar: CharacterBody3D = campaign.world.player
	var ray := PhysicsRayQueryParameters3D.create(local + Vector3.UP * 35.0, local - Vector3.UP * 6.0, 1)
	ray.exclude = [avatar.get_rid()]
	var hit := avatar.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty(): return INF
	var collider: StaticBody3D = hit.get("collider") as StaticBody3D
	if collider == null or collider.get_parent().get_parent() != campaign.world.terrain: return INF
	if collider.get_child_count() != 1: return INF
	var shape := collider.get_child(0) as CollisionShape3D
	return hit.position.y if shape != null and shape.shape is ConcavePolygonShape3D else INF


func place_on_terrain(point: Vector2) -> void:
	var local := local_point(point)
	var terrain: Node3D = campaign.world.terrain
	var avatar: CharacterBody3D = campaign.world.player
	avatar.position = local + Vector3.UP * (terrain.height_at(local.x, local.z) + 0.5)
	avatar.last_ground = avatar.position
	avatar.velocity = Vector3.ZERO
	avatar.reset_physics_interpolation()
	terrain.update_chunks(avatar.position)


func stage_on_ground(point: Vector2) -> bool:
	place_on_terrain(point)
	await frames(3)
	var height := ground_height(point)
	if not is_finite(height): return false
	var avatar: CharacterBody3D = campaign.world.player
	avatar.position = local_point(point) + Vector3.UP * (height + 0.12)
	avatar.last_ground = avatar.position
	avatar.velocity = Vector3.ZERO
	avatar.reset_physics_interpolation()
	await frames(12)
	return surface_ready()


func walk_surface(point: Vector2, edge: String) -> bool:
	var resident: Node3D = campaign.world
	var avatar: CharacterBody3D = resident.player
	var terrain: Node3D = resident.terrain
	var camera: Camera3D = avatar.camera
	var traveller: RefCounted = avatar.session
	var previous_tick := int(traveller.data.tick)
	var departure_tick := previous_tick
	var previous := surface_position()
	var writes: int = campaign.store.write_attempts
	var arrived := false
	var interruption := ""
	var horizontal_step := 0.0
	var vertical_step := 0.0
	var airborne := 0
	var longest_airborne := 0
	var maximum_frame_ms := 0.0
	var last_frame := Time.get_ticks_usec()
	if native_sample:
		rendered_intervals.clear()
		last_rendered_usec = 0
		slowest_rendered_interval = 0.0
		RenderingServer.frame_post_draw.connect(record_rendered_frame)
	for frame in WALK_LIMIT:
		if not is_instance_valid(resident) or campaign.world != resident:
			interruption = "surface scene changed"
		elif not is_instance_valid(avatar) or resident.player != avatar or resident.terrain != terrain or avatar.session != traveller:
			interruption = "player, terrain or session changed"
		elif avatar.camera != camera or root.get_camera_3d() != camera:
			interruption = "active camera changed"
		elif paused or not resident.spawn_checked:
			interruption = "paused=%s, system_paused=%s, spawn_checked=%s, menu=%s" % [paused, campaign.system_paused, resident.spawn_checked, campaign.modal]
		if not interruption.is_empty(): break
		var now := Time.get_ticks_usec()
		maximum_frame_ms = maxf(maximum_frame_ms, (now - last_frame) / 1000.0)
		last_frame = now
		var tick := int(traveller.data.tick)
		if tick < previous_tick or tick > previous_tick + 2:
			interruption = "clock stepped from %d to %d" % [previous_tick, tick]
			break
		previous_tick = tick
		var here := surface_position()
		horizontal_step = maxf(horizontal_step, Vector2(here.x - previous.x, here.z - previous.z).length())
		vertical_step = maxf(vertical_step, absf(here.y - previous.y))
		previous = here
		airborne = 0 if avatar.is_on_floor() else airborne + 1
		longest_airborne = maxi(longest_airborne, airborne)
		var offset := point - Vector2(here.x, here.z)
		if offset.length() <= 0.45:
			arrived = true
			break
		key(KEY_A, offset.x < -0.28)
		key(KEY_D, offset.x > 0.28)
		key(KEY_W, offset.y < -0.28)
		key(KEY_S, offset.y > 0.28)
		await physics_frame
	if native_sample: RenderingServer.frame_post_draw.disconnect(record_rendered_frame)
	release_all()
	var description := "%s / %s" % [label, edge]
	var continuous := interruption.is_empty() and previous_tick > departure_tick
	check(arrived, "%s reaches %s on foot (observed %s)" % [description, point, previous])
	check(continuous, "%s keeps the same world, terrain, player, camera and live clock (%s)" % [description, interruption])
	check(campaign.store.write_attempts == writes, description + " has no boundary-triggered checkpoint")
	check(horizontal_step < 0.20 and vertical_step < 0.20 and longest_airborne <= 14,
		"%s keeps a continuous grounded pose (steps %.3f m, %.3f m, airborne %d ticks)" %
		[description, horizontal_step, vertical_step, longest_airborne])
	if arrived or native_sample:
		crossings.append({"profile": description, "pose_step": snappedf(horizontal_step, 0.001),
			"vertical_step": snappedf(vertical_step, 0.001), "airborne_ticks": longest_airborne,
			"max_physics_frame_ms": snappedf(maximum_frame_ms, 0.1), "rendering": render_summary()})
	return arrived and continuous


func check_reload(edge: String) -> bool:
	await frames(10)
	var slot: String = campaign.slot
	var world: Node3D = campaign.world
	var position := surface_position()
	var yaw: float = world.player.rotation.y
	var progression: Dictionary = world.player.session.data.progression.duplicate(true)
	var disk_attempts: int = campaign.store.write_attempts
	var controller: Node = campaign.district
	check(controller._save(true), "%s writes a manual checkpoint %s (%s)" % [label, edge, campaign.store.error])
	check(campaign.store.write_attempts == disk_attempts + 1, label + " writes one checkpoint to the campaign slot")
	campaign.load_journey(slot)
	if not await await_surface():
		check(false, label + " reloads into the streamed surface " + edge)
		return false
	var avatar: CharacterBody3D = campaign.world.player
	check(surface_position().distance_to(position) < 1.0
		and absf(wrapf(avatar.rotation.y - yaw, -PI, PI)) < 0.12,
		label + " keeps the world coordinates and facing " + edge)
	check(avatar.session.data.progression == progression and avatar.session.data.selected_ability == 1,
		label + " retains progression and the equipped ability " + edge)
	return true


func check_unfinished() -> void:
	var opening: Dictionary = campaign.district.session.data
	check(not bool(opening.accepted) and not bool(opening.get("completed", false)) and not bool(opening.delivered)
		and String(opening.case_outcome).is_empty(), label + " preserves the unstarted receipt and delivery")
	check(campaign.session.data.get("road_story", {}).is_empty(), label + " walking grants no unrelated quest progress")


func check_live_wagon(inland: Vector2, outside: Vector2) -> void:
	var opening: RefCounted = campaign.district.session
	opening.command("accept")
	opening.command("agreement")
	for step in 35:
		if opening.data.cart.status == "travelling": break
		campaign.session.advance(60)
	check(opening.data.cart.status == "travelling" and not opening.data.delivered,
		label + " starts the scheduled wagon before leaving the inn side")
	if opening.data.cart.status != "travelling": return
	var arrival: int = opening.data.cart.end
	# Use the real clock and cart event while away, without returning to the district first.
	campaign.session.advance(maxi(0, arrival - int(opening.data.tick) - 1300))
	if not await walk_surface(outside, "wagon outbound"): return
	check(campaign.district.session == opening and not opening.data.delivered and int(opening.data.tick) < arrival,
		label + " keeps the current wagon leg live outside the former district")
	var xp: int = opening.data.progression.xp
	for frame in 1500:
		if opening.data.delivered: break
		await physics_frame
	check(opening.data.delivered and opening.data.cargo == "recipient"
		and int(opening.data.progression.xp) == xp + opening.Progression.MILESTONES.grain_delivery,
		label + " delivers and credits the live quest while the player stays outside")
	if not await walk_surface(inland, "wagon return"): return
	check(opening.data.delivered and int(opening.data.progression.xp) == xp + opening.Progression.MILESTONES.grain_delivery,
		label + " keeps the wagon reward on return")


func take_edge(offset: Vector2, edge: Vector2, outward: Vector2, name: String) -> void:
	var middle := offset + edge
	place_on_terrain(middle)
	await frames(3)
	var tangent := outward.orthogonal()
	for along: float in [0.0, 10.0, -10.0, 20.0, -20.0, 30.0, -30.0]:
		var aligned := middle + tangent * along
		var inland := aligned - outward * EDGE_DISTANCE
		var outside := aligned + outward * EDGE_DISTANCE
		var safe := true
		var previous := ground_height(inland)
		for step in range(1, int(EDGE_DISTANCE * 2.0) + 1):
			var p := inland + outward * step
			var y := ground_height(p)
			if y < -0.2 or not is_finite(y) or absf(y - previous) > 0.40 \
					or not is_finite(ground_height(p + tangent * 0.5)) \
					or not is_finite(ground_height(p - tangent * 0.5)):
				safe = false
				break
			previous = y
		if not safe or not await stage_on_ground(inland): continue
		if await walk_surface(outside, name + " outbound"):
			await walk_surface(inland, name + " return")
		return
	check(false, label + " finds a dry terrain corridor crossing the " + name + " edge")


func run_round_trip(seed: String, calling: String, check_edges: bool) -> void:
	label = "%s / seed %s" % [calling, seed]
	campaign.chosen_seed = seed
	campaign.chosen_calling = calling
	if not await choose_campaign_button("New journey") or not await await_surface():
		check(false, label + " spawns on streamed campaign terrain")
		return
	await frames(8)
	var world: Node3D = campaign.world
	var opening: RefCounted = campaign.district.session
	var district: RefCounted = world.terrain.district_attachment
	var inn := Landscape.Generator.position(opening.manifest, "inn") + Vector3(0.0, 0.0, 6.0)
	var world_inn: Vector3 = district.world_position(inn)
	var spawn := surface_position()
	check(Vector2(spawn.x, spawn.z).distance_to(Vector2(world_inn.x, world_inn.z)) < 1.0,
		label + " starts on the seeded inn frontage in campaign coordinates")
	check(world.get_node_or_null("ArchivedDistrictTerrain") == null and world.terrain.chunks.size() <= 9,
		label + " uses one bounded terrain window at the inn")
	check_unfinished()
	tap(KEY_2)
	await frames(4)
	check(int(world.player.session.data.selected_ability) == 1, label + " equips Ward before walking")
	var offset: Vector2 = district.offset
	var south := offset + Landscape.SOUTH_GATE
	var inland := south - Vector2(0.0, EDGE_DISTANCE)
	var outside := south + Vector2(0.0, EDGE_DISTANCE)
	if not await stage_on_ground(inland):
		check(false, label + " finds physical campaign ground on the inn road")
		return
	var still := surface_position()
	var paused_tick := int(world.player.session.data.tick)
	tap(KEY_ESCAPE)
	key(KEY_S, true)
	await frames(12)
	key(KEY_S, false)
	check(paused and surface_position().distance_to(still) < 0.03 and int(world.player.session.data.tick) == paused_tick,
		label + " pauses movement and the clock on the inn road")
	tap(KEY_ESCAPE)
	await frames(4)
	campaign.store.fail_write = true
	var outbound := await walk_surface(outside, "inn road outbound")
	campaign.store.fail_write = false
	if not outbound: return
	check_unfinished()
	if not await check_reload("outside the former district"): return
	if not await walk_surface(inland, "inn road return"): return
	if not await check_reload("inside the former district"): return
	check_unfinished()
	if check_edges:
		await check_live_wagon(inland, outside)
		await take_edge(offset, Vector2(-150, -Landscape.CORE.y), Vector2.UP, "north")
		await take_edge(offset, Vector2(-Landscape.CORE.x, 122), Vector2.LEFT, "west")
		await take_edge(offset, Vector2(Landscape.CORE.x, 110), Vector2.RIGHT, "east")


func run() -> void:
	native_sample = "--seam-native-sample" in OS.get_cmdline_user_args()
	campaign = NativeReplayCampaign.new() if native_sample else ReplayCampaign.new()
	root.add_child(campaign)
	Engine.max_fps = 0
	var path := OS.get_cache_dir().path_join("embervale-continuous-district-" + str(OS.get_process_id()))
	campaign.store = CrossingStore.new(path)
	await run_round_trip("00000000", "Fighter", false)
	if not native_sample:
		campaign._finish_exit(false)
		await settle_menu()
		await run_round_trip("A186FA44", "Mage", true)
	release_all()
	for id in campaign.store.slots():
		var folder := path.path_join(id)
		for file in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder.path_join(file))
		DirAccess.remove_absolute(folder)
	DirAccess.remove_absolute(path)
	var focus_events: int = campaign.focus_events if native_sample else 0
	paused = false
	campaign.queue_free()
	await settle_menu()
	print("CONTINUOUS_DISTRICT_RESULT ", JSON.stringify({"checks": checks, "failures": failures, "crossings": crossings,
		"ignored_native_focus_events": focus_events}))
	quit(0 if failures.is_empty() else 1)
