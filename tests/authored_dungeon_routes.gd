extends RefCounted
## Known solutions shared by the paced replay and the focused campaign checks.
## A repeated ID advances the same physical control more than once.

const CONTROLS := {
	"fane_archive_record": [
		"fane_archive_river_clue", "fane_archive_keeper_clue", "fane_stamp_low", "fane_stamp_reverse",
		"fane_stamp_bell", "fane_stamp_jam", "fane_stamp_dark",
	],
	"fane_arch_pressure": [
		"fane_pressure_clue", "fane_pipe_intake",
		"fane_pipe_corner", "fane_pipe_corner", "fane_pipe_corner",
		"fane_pipe_divider", "fane_pipe_divider", "fane_pipe_bleed", "fane_pipe_drop",
		"fane_pipe_return_bend", "fane_pipe_return_bend", "fane_pipe_return_bend", "fane_pipe_return",
	],
	"hush_lamp_focus": [
		"hush_optical_clue", "hush_optical_prism", "hush_optical_mirror", "hush_optical_mirror", "hush_optical_iris",
	],
	"hush_echo_trial": [
		"hush_echo_rule_clue", "hush_echo_stone_clue", "hush_echo_stairs_clue", "hush_echo_post_clue",
		"hush_echo_tuning", "hush_echo_tuning",
	],
	"hush_watch_beacon": [
		"hush_beacon_clue", "hush_beacon_west", "hush_beacon_west", "hush_beacon_west",
		"hush_beacon_east", "hush_beacon_east", "hush_beacon_mouth", "hush_beacon_mouth",
	],
	"sea_gate_prime": [
		"sea_forebay_plate", "sea_harbour_stop", "sea_feed_valve", "sea_return_valve",
	],
	"sea_gate_shutter": [
		"sea_shutter_plate", "sea_seaward_balance", "sea_landward_balance", "sea_drum_brake",
	],
	"sea_gate_test": [
		"sea_spillway_plate", "sea_test_route", "sea_test_route", "sea_test_cock", "sea_test_drain", "sea_test_cock",
	],
	"sea_gate_dispatch": [
		"sea_dispatch_forecast_plate",
		"sea_dispatch_reed", "sea_dispatch_reed", "sea_dispatch_outfall", "sea_dispatch_outfall", "sea_dispatch_pulse",
		"sea_dispatch_reed", "sea_dispatch_outfall", "sea_dispatch_pulse",
		"sea_dispatch_reed", "sea_dispatch_outfall", "sea_dispatch_pulse",
		"sea_dispatch_reed", "sea_dispatch_reed", "sea_dispatch_reed", "sea_dispatch_pulse",

		"sea_dispatch_forecast_plate",
		"sea_dispatch_outfall", "sea_dispatch_outfall", "sea_dispatch_outfall", "sea_dispatch_pulse",
		"sea_dispatch_reed", "sea_dispatch_reed", "sea_dispatch_reed", "sea_dispatch_outfall", "sea_dispatch_pulse",
		"sea_dispatch_outfall", "sea_dispatch_outfall", "sea_dispatch_outfall", "sea_dispatch_pulse",
		"sea_dispatch_reed", "sea_dispatch_reed", "sea_dispatch_pulse",
		"sea_dispatch_reed", "sea_dispatch_reed", "sea_dispatch_outfall", "sea_dispatch_outfall", "sea_dispatch_pulse",
	],

	"pressure_gallery_intake": [
		"gallery_intake_plate", "gallery_feed_selector", "gallery_reverse_wash",
		"gallery_flush_cock", "gallery_intake_governor",
	],
	"pressure_gallery_balance": [
		"gallery_balance_plate", "gallery_west_weight", "gallery_west_weight", "gallery_east_weight",
		"gallery_load_test", "gallery_surge_collar", "gallery_surge_collar", "gallery_load_test",
	],
	"pressure_gallery_delivery": [
		"gallery_delivery_plate", "gallery_delivery_vent", "gallery_outlet_selector", "gallery_delivery_vent",
		"gallery_stem_packing", "gallery_pulse_test",
	],
	"headworks_hush_reflector": [
		"headworks_optics_plate", "headworks_mirror_west", "headworks_mirror_lower_west",
	],
	"headworks_hush_signal": [
		"headworks_watch_rules_plate", "headworks_watch_echo_plate", "headworks_signal_rope", "headworks_signal_bell",
		"headworks_signal_lantern", "headworks_signal_reed", "headworks_signal_stone",
	],
	"headworks_hush_extract": [
		"headworks_extract_plate", "headworks_extract_baffle_west", "headworks_extract_ground",
	],
	"headworks_relief": [
		"headworks_relief_plate", "headworks_relief_isolate", "headworks_relief_bleed", "headworks_relief_unlatch",
	],
	"headworks_sluice_test": [
		"headworks_equalizer_plate", "headworks_equalize_hush_west", "headworks_equalize_river_return",
		"headworks_equalize_west_river", "headworks_equalize_return_hush",
	],
}

const MOVE := ["move_left", "move_right", "move_forward", "move_back"]


static func fight(world: Node3D, approach: Vector3) -> void:
	var ward: Node3D = world.hush_ward
	var player: CharacterBody3D = world.player
	var point := player.global_position
	var source := ward.global_position
	var offset := source - point
	offset.y = 0.0
	var distance := offset.length()
	if not ward.engaged():
		var clear: bool = distance < 6.0 and world.visible_between(player.action_origin(), source + Vector3.UP)
		walk(player, source if clear else approach)
		return
	if ward.phase == "windup":
		if ward._hit_floor(point):
			var safe := _dodge_point(world, point, source)
			if safe.is_finite():
				walk(player, safe)
				return
			if ward.attack == "ring" and ward.phase_length - ward.elapsed < 0.28:
				player.action("jump")
		stop()
		return
	var pin: Vector3 = ward.anchor_stone()
	if pin.is_finite():
		if Vector2(point.x, point.z).distance_squared_to(Vector2(pin.x, pin.z)) > 0.38 * 0.38:
			walk(player, pin)
		else:
			stop()
		return
	var mage: bool = world.session.data.calling == "Mage"
	if not mage and distance > 1.95:
		walk(player, source)
		return
	if player.facing_direction().dot(offset.normalized()) < 0.98:
		walk(player, source)
		return
	stop()
	if not ward.vulnerable(): return
	var heavy: bool = player.combat_ready("heavy") and ward.phase_length - ward.elapsed > 0.6
	player.action("heavy" if heavy else "primary")


static func _dodge_point(world: Node3D, point: Vector3, source: Vector3) -> Vector3:
	var result := Vector3.INF
	var best := INF
	var space := world.get_world_3d().direct_space_state
	for radius: float in [1.7, 2.6, 3.6]:
		for tick in 12:
			var angle := TAU * float(tick) / 12.0
			var sample := point + Vector3(cos(angle), 0.0, sin(angle)) * radius
			if world.hush_ward._hit_floor(sample): continue
			var score := 2.0 * radius + sample.distance_to(source)
			if score >= best: continue
			var ground := PhysicsRayQueryParameters3D.create(sample + Vector3.UP * 0.4,
				sample - Vector3.UP * 0.45, 1)
			var floor := space.intersect_ray(ground)
			if floor.is_empty() or floor.normal.y < 0.8: continue
			if not world.visible_between(point + Vector3.UP * 0.55, sample + Vector3.UP * 0.55): continue
			result = sample
			best = score
		if result.is_finite(): break
	return result


static func walk(player: CharacterBody3D, waypoint: Vector3) -> void:
	var delta := waypoint - player.global_position
	delta.y = 0.0
	var direction := delta.normalized()
	var right: Vector3 = player.camera.global_basis.x
	var back := right.cross(Vector3.UP)
	var x := direction.dot(right)
	var y := direction.dot(back)
	_strength(MOVE[0], -x)
	_strength(MOVE[1], x)
	_strength(MOVE[2], -y)
	_strength(MOVE[3], y)


static func _strength(action: String, strength: float) -> void:
	if strength > 0.01: Input.action_press(action, strength)
	else: Input.action_release(action)


static func stop() -> void:
	for action in MOVE: Input.action_release(action)
