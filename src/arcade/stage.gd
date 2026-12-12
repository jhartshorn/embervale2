extends Node3D

const Horde = preload("res://src/arcade/horde.gd")
const FieldWard = preload("res://src/arcade/field_ward.gd")
const ChampionVisual = preload("res://src/arcade/champion_visual.gd")
const Mage = preload("res://src/arcade/mage.gd")
const SpellFx = preload("res://src/arcade/spell_fx.gd")
const PLAYER_IDLE = preload("res://assets/kaykit/Rig_Medium_General.glb")
const PLAYER_MOVE = preload("res://assets/kaykit/Rig_Medium_MovementBasic.glb")
const CAMERA_OFFSET := Vector3(0.0, 23.0, 14.0)
const MAX_RIGGED_CHAMPIONS := 12
const RIG_RETENTION_DISTANCE := 0.5
const LANE_DASHES := 16
const CHAMPION_POOLS := {&"goose": &"goose_champion", &"pot": &"pot_champion", &"boss": &"boss"}
const DROP_COLORS := {
	&"xp": Color("72e9b5"), &"feast": Color("ff80a0"), &"magnet": Color("7bddff"),
	&"sauce": Color("ff8c43"), &"ticket": Color("ffdf67"), &"cache": Color("dc99ff"),
}
const SAMPLES := {
	&"chest": [preload("res://assets/audio/survival/chest.wav"), -12.0],
	&"arc": [preload("res://assets/audio/survival/arc.wav"), -22.0],
	&"rumble": [preload("res://assets/audio/survival/rumble.wav"), -17.0],
	&"chime": [preload("res://assets/audio/survival/chime.wav"), -21.0],
	&"flock": [preload("res://assets/audio/survival/flock.wav"), -14.0],
	&"boil": [preload("res://assets/audio/survival/boil.wav"), -13.0],
	&"risen": [preload("res://assets/audio/survival/risen.wav"), -12.0],
	&"invite": [preload("res://assets/audio/survival/invite.wav"), -15.0],
	&"peep": [preload("res://assets/audio/survival/peep.wav"), -19.0],
	&"victory": [preload("res://assets/audio/survival/victory.wav"), -15.0],
}
const CUES := {
	&"strike": [205.0, 0.13, -22.0, -0.65],
	&"power": [510.0, 0.21, -19.0, 0.3],
	&"pickup": [770.0, 0.09, -23.0, 0.55],
	&"loot": [505.0, 0.31, -15.0, 1.0],
	&"dash": [142.0, 0.17, -15.0, 1.65],
	&"deflect": [620.0, 0.18, -15.0, -0.7],
	&"hurt": [96.0, 0.2, -13.0, -0.45],
	&"honk": [310.0, 0.46, -10.0, -0.56],
	&"crown_phase": [185.0, 0.43, -13.0, 1.3],
	&"wave": [240.0, 0.42, -17.0, 0.5],
	&"level": [425.0, 0.34, -15.0, 1.05],
	&"crossfire": [290.0, 0.37, -17.0, 0.72],
}

class RingEffect:
	var point: Vector2
	var radius: float
	var tint: Color
	var duration: float
	var life: float

var camera: Camera3D
var actor: Node3D
var mage: Mage
var spells: SpellFx
var player_marker: MeshInstance3D
var animator: AnimationPlayer
var player_ring: MeshInstance3D
var player_ring_material: StandardMaterial3D
var pools := {}
var champion_visuals: Dictionary[Horde.Mob, ChampionVisual] = {}
var pool_counts := {}
var effects: Array[RingEffect] = []
var player_effects: Array[RingEffect] = []
var sounds := {}
var speaker: AudioStreamPlayer
var sound_playback: AudioStreamPlaybackPolyphonic
var sound_cooldowns := {}
var motion := true
var gosling := Vector2.INF
var gosling_grown := false


func configure(volume: float, animate_effects: bool, crossfire := false) -> void:
	motion = animate_effects
	_build_actor()
	spells = SpellFx.new()
	add_child(spells)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 23.5
	camera.near = 0.1
	camera.far = 145.0
	add_child(camera)
	camera.current = true
	_camera_at(Vector2.ZERO, 1.0)
	for kind in Horde.KINDS:
		if kind != &"boss": _add_pool(kind, _mob_mesh(kind), Horde.MAX_MOBS, _vertex_material())
	for kind: StringName in CHAMPION_POOLS:
		_add_pool(CHAMPION_POOLS[kind], ChampionVisual.make_stand_in(kind), Horde.MAX_MOBS, null)
	_add_pool(&"gosling", _mob_mesh(&"goose"), 1, _vertex_material())
	_add_pool(&"shadow", _disc(), Horde.MAX_MOBS, _paint(false))
	var warning_material := _paint(false)
	warning_material.render_priority = 1
	var max_warnings := Horde.MAX_MOBS * Horde.CHAMPION_POTSHOT_ANGLES.size()
	_add_pool(&"warning", _tile(), max_warnings, warning_material)
	_add_pool(&"warning_cap", _warning_cap(), Horde.MAX_MOBS * 2, warning_material)
	# Keep the tip readable above the crowd while the filled warning hugs the floor.
	var warning_tip := _paint(false)
	warning_tip.no_depth_test = true
	warning_tip.render_priority = 2
	_add_pool(&"warning_arrow", _warning_arrow(), max_warnings, warning_tip)
	if crossfire:
		# The lane sits below enemy arrows, spells and pickup markers.
		var lane_material := _paint(false)
		lane_material.render_priority = -2
		_add_pool(&"crossfire", _tile(), 1 + 2 * LANE_DASHES, lane_material)
	_add_pool(&"gem", _diamond(), 231, _paint(true))
	_add_pool(&"potshot", _diamond(), Horde.MAX_POTSHOTS, _paint(true))
	for kind in [&"feast", &"magnet", &"sauce", &"ticket", &"cache"]:
		_add_pool(kind, _loot_mesh(kind), 64, _paint(true))
	_add_pool(&"cheese", _cylinder(), 5, _paint(true))
	_add_pool(&"ring", _ring(), 56, _paint(false))
	_add_pool(&"danger", _disc(), 12, _paint(false))
	_add_pool(&"jam", _disc(), Horde.MAX_JAM * 2, _paint(false))
	_add_pool(&"spark", _diamond(), 56, _paint(true))
	if volume > 0.0:
		_build_audio(volume)


func sync(mobs: Array, drops: Array, point: Vector2, facing: Vector2, elapsed: float,
		delta: float, running: bool, invulnerable: bool, dash_ready: bool,
		cheese: Dictionary = {}, potshots: Array = [], horde: Horde = null, ward: FieldWard = null) -> void:
	for key in pools:
		pool_counts[key] = 0
	# Draw player feedback first so busy loot and spawn rings cannot displace it.
	_draw_ring_queue(player_effects, delta)
	if horde != null and horde.lane_phase != Horde.CrossfirePhase.OFF:
		_draw_crossfire(horde, point)
	if horde != null:
		for patch in horde.jam:
			var radius := Horde.JAM_RADIUS
			var tint := Color("ca0956c9")
			if patch.life < 0.55:
				tint.a *= 0.55
			_draw(&"jam", _at(patch.point, 0.021), Vector3(radius, 1.0, radius), 0.0, tint)
			_draw(&"jam", _at(patch.point + Vector2(-0.58, -0.44), 0.035), Vector3(0.32, 1.0, 0.12), 0.4, Color("ffd6d58c"))
	if ward != null and ward.is_active(elapsed):
		_draw_field_ward(ward)
	actor.position = _at(point)
	actor.rotation.y = atan2(facing.x, facing.y)
	player_marker.position = _at(point, Mage.MARKER_HEIGHT)
	var clip := "Running_A" if running else "Idle_A"
	if animator.current_animation != clip:
		animator.play(clip, 0.13, 1.29 if running else 1.0)
	mage.tick(delta)
	player_ring_material.albedo_color = Color("fff0b0") if dash_ready else Color("83c3b4")
	actor.visible = not invulnerable or not motion or fmod(elapsed, 0.17) < 0.105
	_camera_at(point, 1.0 - exp(-delta * 9.0))
	_prepare_champions(mobs, point, delta)
	# Reserve space in the ring pool before ordinary spawn and pickup rings.
	for mob: Horde.Mob in mobs:
		if mob.crown > 0:
			_draw_command(mob)
		if mob.enraged and mob.hp > 0.0:
			_draw(&"ring", _at(mob.point, 0.06), Vector3.ONE * 2.45, 0.0, Color("ffe189"))
	for mob in mobs:
		if mob.honk_charge > 0.0:
			var radius := Vector3.ONE * Horde.HONK_RADIUS
			var urgency: float = 1.0 - mob.honk_charge / Horde.HONK_WINDUP
			var tint := Color("ea6551")
			tint.a = 0.19 + urgency * 0.28
			_draw(&"danger", _at(mob.point, 0.043), radius, 0.0, tint)
			_draw(&"ring", _at(mob.point, 0.065), radius, 0.0, Color("f37c5a"))
		var age: float = mob.born
		if age < 0.42:
			_draw(&"ring", _at(mob.point, 0.05), Vector3.ONE * (0.4 + age * 2.4), 0.0, Color("f4a16d"))
		var tint := Color("fff2cb") if mob.champion else Color.WHITE
		if mob.summoned:
			tint = Color("ff9dbe") if mob.royal_charge else Color("ffd58d") if mob.mini else Color("8affdf")
		if mob.stun > 0.0:
			tint = Color("91ccff")
			_draw(&"spark", _at(mob.point, 1.92), Vector3.ONE * 0.39, 0.0, Color("83ebff"))
		if mob.flash > 0.0: tint = Color("ffc19c")
		if mob.is_winding_up():
			tint = Color("ff9969")
			_draw_rush_warning(mob, delta)
		elif mob.phase > 0.0:
			_draw_rush_warning(mob, delta, true)
		if mob.spit_charge > 0.0:
			tint = Color("ffb169")
			for angle: float in mob.potshot_angles():
				var heading: Vector2 = mob.facing.rotated(angle)
				var yaw := atan2(heading.x, heading.y)
				_draw(&"warning", _at(mob.point + heading * 1.6, 0.06), Vector3(0.26, 1.0, 2.7),
					yaw, Color("ffa541ab"))
				_draw(&"warning_arrow", _at(mob.point + heading * 2.95, 0.07), Vector3(0.29, 1.0, 0.60),
					yaw, Color("ffd18be0"))
		var visual: ChampionVisual = champion_visuals.get(mob)
		if visual != null:
			visual.sync(mob, elapsed, delta, motion)
		else:
			var kind: StringName = CHAMPION_POOLS[mob.kind] if _has_champion_model(mob) else mob.kind
			var scale_factor := clampf(age * 3.0, 0.2, 1.0)
			if mob.mini: scale_factor *= 0.68
			var bounce := 0.09 * absf(sin(elapsed * (11.0 if mob.kind == &"goose" else 7.0) + mob.point.x))
			_draw(kind, _at(mob.point, bounce), Vector3.ONE * scale_factor, atan2(mob.facing.x, mob.facing.y), tint)
		var shadow_radius: float = mob.body_radius * 1.18
		_draw(&"shadow", _at(mob.point, 0.016), Vector3(shadow_radius, 1, shadow_radius), 0.0, Color("10221d85"))
	if gosling.is_finite():
		var scale_factor := 0.90 if gosling_grown else 0.68
		_draw(&"gosling", _at(gosling, 0.30), Vector3.ONE * scale_factor, atan2(facing.x, facing.y), Color("ffce62"))
		_draw(&"spark", _at(gosling, 1.73), Vector3.ONE * 0.43, 0.0, Color("fff38d"))
	for shot in potshots:
		_draw(&"potshot", _at(shot.point, 0.69), Vector3(0.42, 0.43, 0.63),
			atan2(shot.heading.x, shot.heading.y), Color("ff964c"))
	for drop in drops:
		var rare: bool = drop.kind != &"xp"
		var float_height := (0.58 if rare else 0.30) + sin(elapsed * 3.4 + drop.point.x) * 0.13
		var drop_size := 0.55 if rare else clampf(0.36 + drop.value * 0.018, 0.38, 0.68)
		var color: Color = DROP_COLORS[drop.kind]
		if not rare:
			if motion and drop.age < 0.28:
				float_height += sin(drop.age * PI / 0.28) * 0.7
			if drop.value >= 6:
				color = Color("c4fa7f")
		_draw(drop.kind if rare else &"gem", _at(drop.point, float_height), Vector3.ONE * drop_size,
			elapsed * 1.9 + drop.point.y, color)
		if rare:
			_draw(&"ring", _at(drop.point, 0.07), Vector3.ONE * 0.8, 0.0, color)
		if drop.invitation:
			_draw(&"ring", _at(drop.point, 0.08), Vector3.ONE * (1.3 + sin(elapsed * 5.0) * 0.16), 0.0, color)
			_draw(&"spark", _at(drop.point, 1.75 + sin(elapsed * 3.4) * 0.2), Vector3.ONE * 0.50,
				elapsed * 3.0, color)
	if not cheese.is_empty():
		_draw_cheese(point, elapsed, cheese)
	spells.sync(delta, motion, point, elapsed, cheese)
	_draw_effects(delta)
	for key in pools:
		var pool: MultiMesh = pools[key]
		pool.visible_instance_count = pool_counts[key]


func _draw_command(mob: Horde.Mob) -> void:
	if mob.command_issued:
		cue([&"", &"flock", &"boil", &"risen"][mob.crown])
	if mob.command_left <= 0.0:
		return
	var power := 1.0 - mob.command_left / mob.command_duration
	var tint: Color = [Color.WHITE, Color("ff7998"), Color("ffb040"), Color("7cfce8")][mob.crown]
	_draw(&"ring", _at(mob.point, 0.065), Vector3.ONE * (3.6 - 1.3 * power), 0.0, tint)
	if mob.crown == 2:
		# Draw the exact bearings locked for the upcoming salvo.
		for i in Horde.VOLLEY_SPOKES:
			var dir := Vector2.from_angle(mob.jet_angle + i * TAU / Horde.VOLLEY_SPOKES)
			var yaw := atan2(dir.x, dir.y)
			_draw(&"warning", _at(mob.point + dir * 5.0, 0.062), Vector3(0.18, 1.0, 6.0), yaw, Color("ffa5418a"))
			_draw(&"warning_arrow", _at(mob.point + dir * 8.2, 0.069), Vector3(0.46, 1.0, 0.82), yaw, tint)
	elif mob.crown == 3:
		for i in range(1, mob.marching_spokes()):
			var dir := mob.march_heading(i)
			_draw(&"warning_arrow", _at(mob.point + dir * 3.6, 0.065), Vector3(0.5, 1.0, 0.72), atan2(dir.x, dir.y), tint)


func _draw_field_ward(ward: FieldWard) -> void:
	_draw(&"danger", _at(ward.point, 0.034), Vector3.ONE * FieldWard.RADIUS, 0.0, Color("b189fa4f"))
	_draw(&"ring", _at(ward.point, 0.04), Vector3.ONE * FieldWard.RADIUS, 0.0, Color("d2b6f9"))
	var pips := int(FieldWard.HOLD_SECONDS)
	for index in pips:
		var angle := index * TAU / pips - PI * 0.5
		var point := ward.point + Vector2.from_angle(angle) * (FieldWard.RADIUS - 0.55)
		var tint := Color("fff0b0") if ward.held >= index + 1 else Color("8c76aa")
		_draw(&"spark", _at(point, 0.33), Vector3.ONE * 0.38, angle, tint)


func _draw_crossfire(horde: Horde, player: Vector2) -> void:
	var active := horde.lane_phase == Horde.CrossfirePhase.ACTIVE
	var width := Horde.CROSSFIRE_HALF_WIDTH
	var length := 112.0
	var heading: Vector2 = horde.lane_direction
	var origin := horde.lane_origin + (player - horde.lane_origin).project(heading)
	var yaw := atan2(heading.x, heading.y)
	var fill := Color("fb6c486e") if active else Color("f5ac443d")
	_draw(&"crossfire", _at(origin, 0.017), Vector3(width * 2.0, 1, length), yaw, fill)
	var border := Color("ffaf9e") if active else Color("ffe6ac")
	var dashes := 1 if active else LANE_DASHES
	var segment := length / dashes
	for side in [-1, 1]:
		var edge := origin + heading.orthogonal() * width * float(side)
		for index in dashes:
			var center := edge + heading * ((index + 0.5) * segment - length * 0.5)
			_draw(&"crossfire", _at(center, 0.024), Vector3(0.16, 1, segment * (1.0 if active else 0.54)), yaw, border)


func _has_champion_model(mob: Horde.Mob) -> bool:
	return (mob.champion or mob.kind == &"boss") and CHAMPION_POOLS.has(mob.kind)


func _prepare_champions(mobs: Array, point: Vector2, delta: float) -> void:
	var animated: Array[Horde.Mob] = []
	for mob: Horde.Mob in mobs:
		if mob.hp > 0.0 and _has_champion_model(mob): animated.append(mob)
	# Nearby champions get the detailed motion. A challenger must be meaningfully
	# closer to take a slot, so small camera movements do not churn the models.
	if animated.size() > MAX_RIGGED_CHAMPIONS:
		var priorities: Dictionary[Horde.Mob, float] = {}
		for mob: Horde.Mob in animated:
			var retention := RIG_RETENTION_DISTANCE if champion_visuals.has(mob) else 0.0
			priorities[mob] = mob.point.distance_to(point) - retention - (48.0 if mob.crown > 0 else 0.0)
		animated.sort_custom(func(a: Horde.Mob, b: Horde.Mob) -> bool: return priorities[a] < priorities[b])
		animated.resize(MAX_RIGGED_CHAMPIONS)
	var spare := MAX_RIGGED_CHAMPIONS - animated.size()
	for mob: Horde.Mob in champion_visuals.keys():
		if animated.has(mob): continue
		var visual := champion_visuals[mob]
		if mob.hp <= 0.0 and spare > 0 and visual.advance_defeat(delta, motion):
			spare -= 1
			continue
		remove_child(visual)
		visual.queue_free()
		champion_visuals.erase(mob)
	for mob: Horde.Mob in animated:
		if champion_visuals.has(mob): continue
		var visual := ChampionVisual.new()
		add_child(visual)
		visual.configure(mob.kind, mob.crown)
		champion_visuals[mob] = visual


func _draw_rush_warning(mob: Horde.Mob, delta: float, active := false) -> void:
	var reach := mob.contact_reach()
	var travel := mob.rush_warning_distance(delta)
	var end := mob.point + mob.facing * travel
	var yaw := atan2(mob.facing.x, mob.facing.y)
	var color := Color("ff79513e") if active else Color("ff6a546c")
	_draw(&"warning", _at((mob.point + end) * 0.5, 0.054), Vector3(reach * 2.0, 1.0, travel), yaw, color)
	var cap_size := Vector3(reach, 1.0, reach)
	_draw(&"warning_cap", _at(mob.point, 0.054), cap_size, yaw + PI, color)
	_draw(&"warning_cap", _at(end, 0.054), cap_size, yaw, color)
	var tip := Color("ffad6c8c") if active else Color("ffd2a9ef")
	_draw(&"warning_arrow", _at(end, 0.065), Vector3(reach, 1.0, 0.9), yaw, tip)


func cast_spell(id: String, point: Vector2, targets: Array[Vector2], radius: float) -> void:
	spells.cast(id, point, targets, radius)
	mage.cast(SpellFx.COLORS[id])


func ring_effect(point: Vector2, radius: float, tint: Color, duration: float, player_feedback := false) -> void:
	var queue := player_effects if player_feedback else effects
	var limit := 4 if player_feedback else 48
	if queue.size() >= limit:
		queue.pop_front()
	var visual := RingEffect.new()
	visual.point = point
	visual.radius = radius
	visual.tint = tint
	visual.duration = duration
	visual.life = duration
	queue.append(visual)


func cue(id: StringName) -> void:
	if sound_playback == null or float(sound_cooldowns.get(id, 0.0)) > 0.0:
		return
	sound_cooldowns[id] = 0.13
	if SAMPLES.has(id):
		sound_playback.play_stream(SAMPLES[id][0], 0.0, SAMPLES[id][1])
		return
	var preset: Array = CUES[id]
	sound_playback.play_stream(sounds[id], 0.0, preset[2])


func _build_actor() -> void:
	actor = Node3D.new()
	add_child(actor)
	mage = Mage.new()
	actor.add_child(mage)
	var model := mage.configure(motion)
	animator = AnimationPlayer.new()
	model.add_child(animator)
	var library := AnimationLibrary.new()
	animator.add_animation_library("", library)
	for entry in [[PLAYER_IDLE, "Idle_A"], [PLAYER_MOVE, "Running_A"]]:
		var source: Node = entry[0].instantiate()
		var clip: Animation = source.get_node("AnimationPlayer").get_animation(entry[1]).duplicate()
		for track in range(clip.get_track_count() - 1, -1, -1):
			if not str(clip.track_get_path(track)).begins_with("Rig_Medium/Skeleton3D:"):
				clip.remove_track(track)
		clip.loop_mode = Animation.LOOP_LINEAR
		library.add_animation(entry[1], clip)
		source.free()
	animator.play("Idle_A")
	player_ring = MeshInstance3D.new()
	player_ring.mesh = _ring()
	player_ring_material = _paint(false)
	player_ring_material.vertex_color_use_as_albedo = false
	player_ring.material_override = player_ring_material
	player_ring.position.y = 0.08
	player_ring.scale = Vector3.ONE * 0.92
	actor.add_child(player_ring)
	var pointer := PrismMesh.new()
	pointer.size = Vector3(0.49, 0.42, 0.24)
	player_marker = MeshInstance3D.new()
	player_marker.mesh = pointer
	player_marker.rotation_degrees = Vector3(-56.0, 0.0, 180.0)
	var marker_material := _paint(false)
	marker_material.vertex_color_use_as_albedo = false
	marker_material.no_depth_test = true
	marker_material.albedo_color = Color("ffe4a1")
	player_marker.material_override = marker_material
	add_child(player_marker)


func _camera_at(point: Vector2, amount: float) -> void:
	var focus := _at(point, 0.4)
	camera.position = camera.position.lerp(focus + CAMERA_OFFSET, amount)
	camera.look_at(camera.position - CAMERA_OFFSET)


func _draw_effects(delta: float) -> void:
	for id in sound_cooldowns:
		sound_cooldowns[id] = maxf(0.0, sound_cooldowns[id] - delta)
	_draw_ring_queue(effects, delta)


func _draw_ring_queue(queue: Array[RingEffect], delta: float) -> void:
	for index in range(queue.size() - 1, -1, -1):
		var visual := queue[index]
		visual.life -= delta
		if visual.life <= 0.0:
			queue.remove_at(index)
			continue
		var progress := 1.0 - visual.life / visual.duration
		var color := visual.tint
		color.a *= 1.0 - progress
		var spread := visual.radius * (0.66 + progress * 0.38) if motion else visual.radius
		_draw(&"ring", _at(visual.point, 0.11), Vector3.ONE * spread, 0.0, color)


func _draw_cheese(point: Vector2, elapsed: float, weapon: Dictionary) -> void:
	var count: int = weapon.targets
	for index in count:
		var angle := SpellFx.orbit_angle(elapsed, index, count)
		var orbit := point + Vector2.from_angle(angle) * float(weapon.radius) * 0.77
		_draw(&"cheese", _at(orbit, 0.42), Vector3(0.39, 0.24, 0.39), angle, Color("ffd66e"))


func _add_pool(id: StringName, mesh: Mesh, count: int, material: Material) -> void:
	var pool := MultiMesh.new()
	pool.transform_format = MultiMesh.TRANSFORM_3D
	pool.use_colors = true
	pool.mesh = mesh
	pool.instance_count = count
	pool.visible_instance_count = 0
	var instances := MultiMeshInstance3D.new()
	instances.multimesh = pool
	instances.material_override = material
	instances.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instances)
	pools[id] = pool


func _draw(id: StringName, point: Vector3, size: Vector3, yaw: float, tint: Color) -> void:
	var pool: MultiMesh = pools[id]
	var index: int = pool_counts[id]
	if index >= pool.instance_count:
		return
	pool.set_instance_transform(index, Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(size), point))
	pool.set_instance_color(index, tint)
	pool_counts[id] = index + 1


func _mob_mesh(kind: StringName) -> Mesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	match kind:
		&"goose":
			_part(surface, _sphere(), Vector3(0, 0.58, -0.14), Vector3(0.57, 0.40, 0.72), Color("f4e3bd"))
			_part(surface, _sphere(), Vector3(0, 0.92, 0.37), Vector3(0.22, 0.52, 0.22), Color("fff1d2"))
			_part(surface, _sphere(), Vector3(0, 1.32, 0.44), Vector3(0.29, 0.27, 0.32), Color("fff1d2"))
			_part(surface, BoxMesh.new(), Vector3(0, 1.27, 0.75), Vector3(0.32, 0.15, 0.34), Color("ff914e"))
			for side in [-1, 1]:
				_part(surface, _sphere(), Vector3(side * 0.41, 0.61, -0.24), Vector3(0.23, 0.18, 0.52), Color("b69e89"))
				_part(surface, _sphere(), Vector3(side * 0.19, 1.39, 0.64), Vector3.ONE * 0.071, Color("4a242c"))
		&"pot":
			_part(surface, _sphere(), Vector3(0, 0.69, 0), Vector3(0.76, 0.62, 0.67), Color("66617e"))
			_part(surface, _cylinder(), Vector3(0, 1.18, 0), Vector3(0.75, 0.11, 0.75), Color("a0949e"))
			_part(surface, _cylinder(), Vector3(0, 1.25, 0), Vector3(0.63, 0.08, 0.63), Color("b471ea"))
			for side in [-1, 1]:
				_part(surface, BoxMesh.new(), Vector3(side * 0.73, 0.95, 0), Vector3(0.27, 0.16, 0.32), Color("938293"))
				_part(surface, _sphere(), Vector3(side * 0.30, 0.88, 0.58), Vector3(0.14, 0.15, 0.105), Color("ff9f3f"))
		_:
			_part(surface, _sphere(), Vector3(0, 0.41, 0), Vector3(0.43, 0.37, 0.32), Color("974b54"))
			_part(surface, _sphere(), Vector3(0, 0.92, 0), Vector3(0.51, 0.50, 0.46), Color("e1d3b1"))
			_part(surface, BoxMesh.new(), Vector3(0, 0.61, 0.19), Vector3(0.55, 0.27, 0.48), Color("ddc8a9"))
			for side in [-1, 1]:
				_part(surface, _sphere(), Vector3(side * 0.21, 0.97, 0.38), Vector3(0.165, 0.18, 0.1), Color("442d3a"))
				_part(surface, BoxMesh.new(), Vector3(side * 0.26, 0.18, 0.15), Vector3(0.25, 0.25, 0.37), Color("8c5c61"))
	return surface.commit()


func _part(surface: SurfaceTool, source: PrimitiveMesh, offset: Vector3, size: Vector3, color: Color) -> void:
	var arrays := source.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for index in indices:
		surface.set_color(color)
		surface.set_normal((normals[index] / size).normalized())
		surface.add_vertex(vertices[index] * size + offset)


func _sphere() -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 8
	mesh.rings = 4
	return mesh


func _cylinder() -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 1.0
	mesh.bottom_radius = 1.0
	mesh.height = 1.0
	mesh.radial_segments = 10
	mesh.rings = 0
	return mesh


func _disc() -> CylinderMesh:
	var mesh := _cylinder()
	mesh.height = 0.01
	return mesh


func _diamond() -> Mesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tip := _cylinder()
	tip.radial_segments = 6
	tip.top_radius = 0.0
	tip.bottom_radius = 0.48
	tip.height = 1.05
	_part(surface, tip, Vector3(0, 0.36, 0), Vector3.ONE, Color("edfff5"))
	var base := _cylinder()
	base.radial_segments = 6
	base.top_radius = 0.48
	base.bottom_radius = 0.0
	base.height = 0.46
	_part(surface, base, Vector3(0, -0.395, 0), Vector3.ONE, Color("8acbb1"))
	return surface.commit()


func _loot_mesh(kind: StringName) -> Mesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	match kind:
		&"feast":
			_part(surface, BoxMesh.new(), Vector3.ZERO, Vector3(1.65, 0.39, 0.58), Color.WHITE)
			_part(surface, BoxMesh.new(), Vector3.ZERO, Vector3(0.58, 0.43, 1.62), Color.WHITE)
		&"magnet":
			_part(surface, BoxMesh.new(), Vector3(0, 0, -0.5), Vector3(1.45, 0.29, 0.52), Color.WHITE)
			for side in [-1, 1]:
				_part(surface, BoxMesh.new(), Vector3(side * 0.49, 0, 0.20), Vector3(0.47, 0.34, 1.0), Color.WHITE)
		&"sauce":
			_part(surface, _sphere(), Vector3(0, -0.13, 0), Vector3(0.68, 0.58, 0.68), Color.WHITE)
			_part(surface, _cylinder(), Vector3(0, 0.50, 0), Vector3(0.35, 0.61, 0.35), Color("ffa971"))
		&"ticket":
			_part(surface, BoxMesh.new(), Vector3.ZERO, Vector3(1.6, 0.26, 0.89), Color.WHITE)
			_part(surface, BoxMesh.new(), Vector3(0, 0.16, 0), Vector3(0.75, 0.13, 1.0), Color("ffd275"))
		_:
			_part(surface, BoxMesh.new(), Vector3.ZERO, Vector3(1.65, 0.81, 1.17), Color("c499ff"))
			_part(surface, BoxMesh.new(), Vector3(0, 0.46, 0), Vector3(1.70, 0.31, 1.21), Color.WHITE)
			_part(surface, BoxMesh.new(), Vector3(0, 0.20, 0.62), Vector3(0.43, 0.40, 0.17), Color("ffd67e"))
	return surface.commit()


func _tile() -> PlaneMesh:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2.ONE
	return mesh


func _warning_cap() -> Mesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for segment in 12:
		var start := Vector3(cos(PI * segment / 12.0), 0.0, sin(PI * segment / 12.0))
		var end := Vector3(cos(PI * (segment + 1) / 12.0), 0.0, sin(PI * (segment + 1) / 12.0))
		surface.add_vertex(Vector3.ZERO)
		surface.add_vertex(start)
		surface.add_vertex(end)
	return surface.commit()


func _warning_arrow() -> Mesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for vertex: Vector3 in [
		Vector3(-0.67, 0.0, -0.76), Vector3(0.0, 0.0, -0.28), Vector3(-0.67, 0.0, -0.43),
		Vector3(-0.67, 0.0, -0.43), Vector3(0.0, 0.0, -0.28), Vector3(0.0, 0.0, 0.05),
		Vector3(0.0, 0.0, -0.28), Vector3(0.67, 0.0, -0.76), Vector3(0.67, 0.0, -0.43),
		Vector3(0.0, 0.0, -0.28), Vector3(0.67, 0.0, -0.43), Vector3(0.0, 0.0, 0.05),
	]:
		surface.add_vertex(vertex)
	return surface.commit()


func _ring() -> TorusMesh:
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.9
	mesh.outer_radius = 1.0
	mesh.rings = 36
	mesh.ring_segments = 4
	return mesh


func _vertex_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.9
	return material


func _paint(glow: bool) -> StandardMaterial3D:
	var material := _vertex_material()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if not glow:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return material


func _at(point: Vector2, height := 0.0) -> Vector3:
	return Vector3(point.x, height, point.y)


func _build_audio(volume: float) -> void:
	speaker = AudioStreamPlayer.new()
	var polyphony := AudioStreamPolyphonic.new()
	polyphony.polyphony = 12
	speaker.stream = polyphony
	# Campaign audio adjusts Master when present. Use the same setting when
	# entering Arcade directly from a fresh title screen.
	var master_gain := db_to_linear(AudioServer.get_bus_volume_db(0))
	speaker.volume_db = linear_to_db(volume / maxf(0.01, master_gain))
	add_child(speaker)
	speaker.play()
	sound_playback = speaker.get_stream_playback()
	for id in CUES:
		var preset: Array = CUES[id]
		var bytes := PackedByteArray()
		var sample_rate := 16000
		var samples := roundi(preset[1] * sample_rate)
		var phase := 0.0
		bytes.resize(samples * 2)
		for index in samples:
			var progress := float(index) / samples
			phase += TAU * preset[0] * (1.0 + preset[3] * progress) / sample_rate
			var envelope := minf(1.0, progress * 40.0) * pow(1.0 - progress, 1.9)
			var value := (sin(phase) + 0.26 * sin(phase * 2.03) + 0.10 * sin(phase * 3.1)) * envelope
			bytes.encode_s16(index * 2, roundi(value * 20200.0))
		var sample := AudioStreamWAV.new()
		sample.format = AudioStreamWAV.FORMAT_16_BITS
		sample.mix_rate = sample_rate
		sample.data = bytes
		sounds[id] = sample
