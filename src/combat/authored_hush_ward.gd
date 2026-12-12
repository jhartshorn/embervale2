extends StaticBody3D
## A stationary Hush construct. Attacks mark a fixed patch of floor before
## they land, and the construct exposes its core while recovering.

const Cues := preload("res://src/combat/enemy_attack_cues.gd")
const WATCHER := {
	"title": "Drowned Watcher", "health": 126, "damage": 2, "reach": 7.4,
	"patterns": [["sweep", "ring"], ["cross", "ring", "sweep"]],
}
const WARDEN := {
	"title": "Flood Warden", "health": 270, "damage": 3, "reach": 9.0,
	# Later cycles come in pairs. The first pair in each tier must stand
	# on its own, even if a player breaks the shield in a single opening.
	"patterns": [["sweep", "cross"], ["marks", "ring", "cross", "marks"], ["cross", "marks", "ring", "cross"]],
}
const WARNING := Color("eaad6d")
const WARD_LIGHT := Color("92b7cc")
const OPEN_LIGHT := Color("c9f9e3")
const LEASH_GRACE := 0.85
const PULSE_HOLD := 0.23
const CORE_RADIUS := 0.68

var world: Node3D
var id := ""
var upper := false
var hp := 0
var max_hp := 0
var phase := "dormant"
var attack := ""
var attack_index := 0
var echo := false
var tier := 0
var elapsed := 0.0
var phase_length := 0.0

# Match the number of surges and shield tiers on the unaided route.
# Each optional aid changes a different part of the encounter.
var warning_bell := false
var held_open := false
var reflection := false

var _profile := {}
var _target := Vector3.ZERO
var _direction := Vector3.FORWARD
var _marks: Array[Vector3] = []
var _visual: Node3D
var _crown: Node3D
var _core: MeshInstance3D
var _beacon: OmniLight3D
var _armour: Array[MeshInstance3D] = []
var _lane: Array[MeshInstance3D] = []
var _rings: Array[MeshInstance3D] = []
var _hit_shape: CollisionShape3D
var _pedestal: StaticBody3D
var _feedback_clock := 0.0
var _outside := 0.0
var _armour_tint: StandardMaterial3D
var _core_tint: StandardMaterial3D


func _ready() -> void:
	_profile = WARDEN if upper else WATCHER
	hp = _profile.health
	max_hp = hp
	collision_layer = 2
	collision_mask = 0
	_build_construct()
	world.enemies.append(self)
	_set_phase("dormant", 0.0)


func display_name() -> String:
	return _profile.get("title", "")


func lesson() -> String:
	if _paired(): return "Dodge both surges. Then strike."
	return "Dodge the surge. Strike the open core."


func _paired() -> bool:
	return upper and tier > 0


func status() -> String:
	match phase:
		"windup":
			var count := ("2/2  ·  " if echo else "1/2  ·  ") if _paired() else ""
			match attack:
				"sweep": return count + "Leave the marked lane"
				"cross": return count + "Move between the beams"
				"marks": return count + "Leave the marked ground"
				_: return count + "Jump or leave the ring"
		"pulse": return "Second surge coming" if _paired() and not echo else "Surge"
		"open": return "Core exposed · strike now"
		"reform": return "Shield returning"
		"fallen": return "Ward broken"
		_: return "Core shielded"


func engaged() -> bool:
	return phase not in ["dormant", "fallen"]


func vulnerable() -> bool:
	return phase == "open"


func _physics_process(delta: float) -> void:
	if phase == "fallen" or not world.app.playing(): return
	var player: CharacterBody3D = world.player
	var offset := player.global_position - global_position
	offset.y = 0.0
	var distance := offset.length()
	_feedback_clock = maxf(0.0, _feedback_clock - delta)
	if phase == "dormant":
		if distance <= float(_profile.reach) and world.visible_between(global_position + Vector3.UP, player.action_origin()):
			_set_phase("reform", 0.8)
			world.app.toast(lesson())
		return
	if distance > float(_profile.reach) + 1.5:
		_outside += delta
		if _outside >= LEASH_GRACE:
			_set_phase("dormant", 0.0)
			return
	else:
		_outside = 0.0
	elapsed += delta
	_animate_construct(delta)
	if elapsed < phase_length: return
	match phase:
		"reform":
			if _outside > 0.0: return
			_warn(player.global_position)
		"windup":
			_land_attack(player)
			_set_phase("pulse", PULSE_HOLD)
		"pulse":
			if _paired() and not echo:
				# The second mark locks on only after the first impact.
				# Give the player the full warning again before it lands.
				_warn(player.global_position, true)
			else:
				_set_phase("open", (3.2 if upper else 2.7) + (0.8 if held_open else 0.0))
		"open":
			_set_phase("reform", 0.55)


func _warn(point: Vector3, second := false) -> void:
	echo = second
	var patterns: Array = _profile.patterns[tier]
	attack = patterns[attack_index % patterns.size()]
	attack_index += 1
	_target = Vector3(point.x, global_position.y, point.z)
	var offset := _target - global_position
	_direction = offset.normalized() if offset.length_squared() > 0.1 else Vector3.FORWARD
	_direction.y = 0.0
	var duration := 1.35 if attack == "marks" else (1.20 if upper else 1.45)
	if warning_bell:
		world.app.ambience.bell(0.85 if echo else 1.2)
		duration += 0.42
	_set_phase("windup", duration)
	if upper: world.app.ambience.knock(0.54 if echo else 0.62, 0.72)
	if is_instance_valid(world.app.audio): world.app.audio.combat("wraith_windup", global_position)


func _land_attack(player: CharacterBody3D) -> void:
	if is_instance_valid(world.app.audio): world.app.audio.combat("ogre_impact", global_position)
	var point := player.global_position
	if not world.visible_between(global_position + Vector3.UP, player.action_origin()): return
	if point.y > global_position.y + 0.70 and attack == "ring": return
	if _hit_floor(point):
		if reflection:
			reflection = false
			world.app.ambience.bell(1.75)
			world.app.toast("The reflection takes the blow and breaks.")
			return
		if player.has_method("receive_strike"):
			player.receive_strike(_profile.damage, global_position, self)
		else:
			player.receive_damage(_profile.damage, global_position)


func _hit_floor(point: Vector3) -> bool:
	var relative := point - global_position
	relative.y = 0.0
	match attack:
		"ring":
			return relative.length() <= _ring_radius()
		"marks":
			for centre in _marks:
				if Vector2(point.x, point.z).distance_squared_to(Vector2(centre.x, centre.z)) < 1.55 * 1.55:
					return true
			return false
		"sweep":
			return _in_lane(relative, _direction, 1.18, false)
		"cross":
			return _in_lane(relative, _direction, 0.90, true) or _in_lane(relative, _direction.cross(Vector3.UP), 0.90, true)
	return false


func _in_lane(relative: Vector3, direction: Vector3, half_width: float, two_sided: bool) -> bool:
	var depth := relative.dot(direction)
	return absf(relative.dot(direction.cross(Vector3.UP))) < half_width and (
		absf(depth) if two_sided else depth) <= float(_profile.reach) and (two_sided or depth >= 0.0)


func _ring_radius() -> float:
	return 3.15 if not upper else 4.1


func hit(amount: int, _push := Vector3.ZERO) -> void:
	if hp <= 0 or phase == "dormant" or amount <= 0: return
	if not vulnerable():
		if _feedback_clock <= 0.0:
			_feedback_clock = 1.25
			world.app.toast(lesson())
		return
	var before := tier
	hp = maxi(0, hp - amount)
	if hp == 0:
		_set_phase("fallen", 0.0)
		_hit_shape.set_deferred("disabled", true)
		_pedestal.collision_layer = 0
		world.enemies.erase(self)
		if is_instance_valid(world.app.audio): world.app.audio.combat("enemy_death", global_position)
		return
	if is_instance_valid(world.app.audio): world.app.audio.combat("enemy_hit", global_position)
	var fraction := float(hp) / max_hp
	if upper:
		tier = 2 if fraction <= 0.33 else (1 if fraction <= 0.66 else 0)
	else:
		tier = 1 if fraction <= 0.5 else 0
	if tier > before:
		attack_index = 0
		_set_phase("reform", 0.72)
		world.app.toast(lesson() if upper else "The damaged ward changes its attack.")


func _set_phase(state: String, duration: float) -> void:
	phase = state
	phase_length = duration
	elapsed = 0.0
	for lane: MeshInstance3D in _lane: lane.hide()
	for ring: MeshInstance3D in _rings: ring.hide()
	if phase in ["windup", "pulse"]:
		_place_attack()
	_core_tint.albedo_color = OPEN_LIGHT if phase == "open" else WARD_LIGHT
	if upper:
		_beacon.light_color = _core_tint.albedo_color
		_beacon.light_energy = 3.6 if phase == "open" else 1.45
	_core.visible = phase != "fallen"
	for shutter: MeshInstance3D in _armour: shutter.visible = phase != "fallen"
	if phase == "fallen":
		_crown.hide()


func _place_attack() -> void:
	var highlighted := OPEN_LIGHT if phase == "pulse" else WARNING
	match attack:
		"sweep", "cross":
			_place_lane(0, _direction, 2.36 if attack == "sweep" else 1.8, attack == "cross", highlighted)
			if attack == "cross":
				_place_lane(1, _direction.cross(Vector3.UP), 1.8, true, highlighted)
		"ring":
			_place_ring(0, global_position, _ring_radius(), highlighted)
		"marks":
			if phase == "windup":
				var sideways := _direction.cross(Vector3.UP)
				_marks.assign([_target, _target + sideways * 2.5, _target - sideways * 2.5])
			for index in _marks.size():
				_place_ring(index, _marks[index], 1.55, highlighted)


func _place_lane(index: int, direction: Vector3, width: float, both_ways: bool, colour: Color) -> void:
	var lane := _lane[index]
	var reach := float(_profile.reach)
	lane.position = Vector3.UP * 0.043 + (Vector3.ZERO if both_ways else direction * reach * 0.5)
	lane.basis = Basis.looking_at(direction)
	lane.scale = Vector3(width, 1.0, reach * (2.0 if both_ways else 1.0))
	(lane.material_override as StandardMaterial3D).albedo_color = Color(colour, 0.45)
	lane.show()


func _place_ring(index: int, centre: Vector3, radius: float, colour: Color) -> void:
	var ring := _rings[index]
	ring.position = to_local(centre) + Vector3.UP * 0.042
	ring.scale = Vector3(radius, 0.36, radius)
	(ring.material_override as StandardMaterial3D).albedo_color = colour
	ring.show()


func _animate_construct(delta: float) -> void:
	if world.app.settings.get("bob", 1.0) > 0.0:
		_crown.rotation.y += delta * (0.28 if phase != "open" else -0.75)
	var open_factor := 1.0 if phase == "open" else 0.0
	for index in _armour.size():
		var angle := TAU * float(index) / _armour.size()
		var outward := Vector3(cos(angle), 0.0, sin(angle))
		var goal := outward * (0.54 + open_factor * 0.50) + Vector3.UP * (1.13 + open_factor * 0.24)
		_armour[index].position = _armour[index].position.lerp(goal, minf(delta * 12.0, 1.0))


func _build_construct() -> void:
	_hit_shape = CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.height = 2.42
	shape.radius = CORE_RADIUS
	_hit_shape.shape = shape
	_hit_shape.position.y = 1.12
	add_child(_hit_shape)
	# The low footing stops players overlapping the core while leaving
	# blade and projectile sight lines clear above it.
	_pedestal = StaticBody3D.new()
	_pedestal.collision_layer = 1
	_pedestal.collision_mask = 0
	var foot_shape := CollisionShape3D.new()
	var foot := CylinderShape3D.new()
	foot.radius = 0.62
	foot.height = 0.42
	foot_shape.shape = foot
	foot_shape.position.y = 0.21
	_pedestal.add_child(foot_shape)
	add_child(_pedestal)
	_visual = Node3D.new()
	add_child(_visual)
	_armour_tint = StandardMaterial3D.new()
	_armour_tint.albedo_color = Color("566b77") if upper else Color("4c655f")
	_armour_tint.metallic = 0.42
	_armour_tint.roughness = 0.39
	var foot_mesh := CylinderMesh.new()
	foot_mesh.top_radius = 0.56
	foot_mesh.bottom_radius = 0.70
	foot_mesh.height = 0.41
	_mesh(_visual, foot_mesh, _armour_tint, Vector3.UP * 0.20)
	_crown = Node3D.new()
	_visual.add_child(_crown)
	_core_tint = Cues.material(WARD_LIGHT)
	var gem := PrismMesh.new()
	gem.size = Vector3(0.78, 1.28, 0.78)
	_core = _mesh(_crown, gem, _core_tint, Vector3.UP * 1.14)
	_core.rotation.y = PI / 4.0
	var rim := Cues.ring(0.67, 0.053, WARD_LIGHT)
	rim.position.y = 2.04
	_crown.add_child(rim)
	var shutter := BoxMesh.new()
	shutter.size = Vector3(0.48, 1.34 if upper else 1.10, 0.15)
	for index in (6 if upper else 4):
		var angle := float(index) * TAU / (6.0 if upper else 4.0)
		var behind := Vector3(cos(angle), 0.0, sin(angle))
		var shard := _mesh(_crown, shutter, _armour_tint, behind * 0.54 + Vector3.UP * 1.13)
		shard.rotation.y = atan2(behind.x, behind.z)
		shard.rotation.x = -0.15
		_armour.append(shard)
	if upper: _build_beacon()
	for index in 2:
		var strip := BoxMesh.new()
		strip.size = Vector3(1, 0.026, 1)
		_lane.append(_mesh(self, strip, Cues.material(Color(WARNING, 0.45)), Vector3.ZERO))
	for index in 3:
		var ring := Cues.ring(1.0, 0.10, WARNING)
		add_child(ring)
		_rings.append(ring)


func _build_beacon() -> void:
	# The Warden is an immense survey lamp. The ribs open with its armour
	# while the bright central crystal stays over the actual hit shape.
	_beacon = OmniLight3D.new()
	_beacon.position.y = 2.45
	_beacon.omni_range = 6.5
	_crown.add_child(_beacon)
	var brass := Cues.material(Color("d6b16a"))
	var fin := PrismMesh.new()
	fin.size = Vector3(0.54, 1.18, 0.26)
	var strip := BoxMesh.new()
	strip.size = Vector3(0.12, 1.13, 0.08)
	var cap := BoxMesh.new()
	cap.size = Vector3(0.52, 0.11, 0.24)
	for index in _armour.size():
		var rib := _armour[index]
		_mesh(rib, cap, brass, Vector3.UP * 0.64)
		_mesh(rib, cap, brass, Vector3.DOWN * 0.64)
		_mesh(rib, strip, _core_tint, Vector3.BACK * 0.11)
		var point := _mesh(rib, fin, _armour_tint, Vector3(0, 1.16, 0.15))
		point.rotation.x = 0.30
		if index % 2 == 1: point.scale.y = 0.62
		var jewel := _mesh(rib, cap, _core_tint, Vector3(0, 1.03, 0.28))
		jewel.scale = Vector3(0.38, 1.8, 0.5)
		jewel.rotation.z = PI / 4
	var halo := Cues.ring(1.22, 0.064, Color("b9ecdf"))
	halo.position.y = 2.44
	_crown.add_child(halo)
	var lens := SphereMesh.new()
	lens.radius = 0.36
	lens.height = 1.10
	lens.radial_segments = 6
	lens.rings = 2
	_mesh(_crown, lens, _core_tint, Vector3.UP * 2.7)


func _mesh(parent: Node3D, mesh: Mesh, material: Material, point: Vector3) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = material
	visual.position = point
	parent.add_child(visual)
	return visual
