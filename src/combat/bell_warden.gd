extends CharacterBody3D

signal defeated

const ID = "fane/bell_warden"
const HOME = Vector3(0, 0.02, -54)
const PREPARATION = Vector3(3.6, 1.0, -39.1)
const SEAL_OFFSET = Vector3(2.2, 1.0, -2.4)
const ARENA_ENTRY_Z = -47.2
const ARENA_NORTH_Z = -60.6
const ARENA_HALF_WIDTH = 6.55
const MAX_HP = 128
const STRIKE_RADIUS = 2.65
const TOLL_HALF_WIDTH = 1.45
const IMPACT_TIME = 0.14
const RECOVERY_TIME = 1.27
const BRONZE = Color("9b7243")
const STEEL = Color("424744")
const GOLD = Color("f8bf63")
const COLD = Color("95d9cf")

var world: Node3D
var id = ID
var hp = MAX_HP
var phase = "idle"
var phase_time = 0.0
var attacks = 0
var target_point = Vector3.ZERO
var is_toll = false
var body: Node3D
var bell: Node3D
var readout: Label3D
var ward_light: MeshInstance3D
var warning_ring: Node3D
var warning_lane: Node3D
var warning_edge: StandardMaterial3D
var warning_fill: StandardMaterial3D
var seal: Area3D
var seal_label: Label3D

func _ready() -> void:
	name = "BellWarden"
	collision_layer = 2 # Ordinary bolts can strike the guardian.
	collision_mask = 0
	var collider = CollisionShape3D.new()
	var shape = CapsuleShape3D.new()
	shape.radius = 0.77
	shape.height = 2.58
	collider.shape = shape
	collider.position.y = 1.29
	add_child(collider)
	_build_warden()
	_build_warnings()
	seal = world.target(self, SEAL_OFFSET, "hush_warden_seal", "Confirm the Bell Warden’s defeat")
	seal.collision_layer = 0
	seal_label = world.sign_text(self, SEAL_OFFSET + Vector3.UP * 0.70, "WARDEN SEAL", 19, COLD)
	world.labels.erase(seal_label)
	_update_visuals()

func _build_warden() -> void:
	body = Node3D.new()
	add_child(body)
	for side in [-1.0, 1.0]:
		world.box(body, Vector3(side * 0.45, 0.32, 0), Vector3(0.4, 0.64, 0.47), STEEL, false)
		world.cylinder(body, Vector3(side * 0.86, 1.32, 0), 0.25, 0.17, 0.93, STEEL)
		var arm: MeshInstance3D = world.box(body, Vector3(side * 0.7, 2.05, 0), Vector3(0.36, 0.58, 0.45), STEEL, false)
		arm.rotation.z = side * 0.43
	bell = Node3D.new()
	bell.position.y = 1.53
	body.add_child(bell)
	world.cylinder(bell, Vector3.ZERO, 0.72, 0.32, 0.86, BRONZE)
	world.cylinder(bell, Vector3.DOWN * 0.42, 0.8, 0.69, 0.13, Color("c28c4c"))
	world.cylinder(bell, Vector3.DOWN * 0.58, 0.13, 0.17, 0.31, STEEL)
	world.cylinder(body, Vector3.UP * 2.36, 0.31, 0.27, 0.51, STEEL)
	ward_light = world.box(body, Vector3(0, 2.41, 0.28), Vector3(0.38, 0.10, 0.08), GOLD, false)
	ward_light.material_override = _flat_material(GOLD)
	var lantern = OmniLight3D.new()
	lantern.position = Vector3(0, 2.6, 1.2)
	lantern.light_color = Color("d7a465")
	lantern.light_energy = 0.32
	lantern.omni_range = 4.2
	body.add_child(lantern)
	readout = world.sign_text(self, Vector3.UP * 3.08, "BELL WARDEN", 21, GOLD)

func _flat_material(colour: Color) -> StandardMaterial3D:
	var material = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = colour
	return material

func _warning_part(parent: Node3D, mesh: Mesh, offset: Vector3, material: Material) -> void:
	var visual = MeshInstance3D.new()
	visual.mesh = mesh
	visual.position = offset
	visual.material_override = material
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(visual)

func _build_warnings() -> void:
	warning_edge = _flat_material(GOLD)
	warning_fill = _flat_material(Color(GOLD, 0.22))
	warning_fill.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	warning_ring = Node3D.new()
	add_child(warning_ring)
	var rim = TorusMesh.new()
	rim.inner_radius = STRIKE_RADIUS - 0.12
	rim.outer_radius = STRIKE_RADIUS
	_warning_part(warning_ring, rim, Vector3.ZERO, warning_edge)
	var disk = CylinderMesh.new()
	disk.height = 0.02
	disk.top_radius = STRIKE_RADIUS
	disk.bottom_radius = STRIKE_RADIUS
	_warning_part(warning_ring, disk, Vector3.ZERO, warning_fill)
	warning_lane = Node3D.new()
	add_child(warning_lane)
	var length = ARENA_ENTRY_Z - ARENA_NORTH_Z
	var strip = BoxMesh.new()
	strip.size = Vector3(TOLL_HALF_WIDTH * 2.0, 0.02, length)
	_warning_part(warning_lane, strip, Vector3.ZERO, warning_fill)
	var edge = BoxMesh.new()
	edge.size = Vector3(0.13, 0.06, length)
	for side in [-1.0, 1.0]:
		_warning_part(warning_lane, edge, Vector3(side * TOLL_HALF_WIDTH, 0.02, 0), warning_edge)

func _inside_arena(point: Vector3) -> bool:
	return absf(point.x) <= ARENA_HALF_WIDTH and point.z <= ARENA_ENTRY_Z and point.z >= ARENA_NORTH_Z

func _can_see(point: Vector3) -> bool:
	return world.visible_between(global_position + Vector3.UP, point + Vector3.UP)

func _windup_time() -> float:
	return 1.17 if is_toll else 0.94

func _physics_process(delta: float) -> void:
	if hp <= 0 or not world.app.playing() or not world.spawn_checked or not is_instance_valid(world.player): return
	var position_to_watch: Vector3 = world.player.global_position
	if position_to_watch.z > ARENA_ENTRY_Z + 1.9:
		if phase != "idle" or hp < MAX_HP: reset_encounter()
		return
	if not _inside_arena(position_to_watch) and phase == "idle": return
	phase_time += delta
	match phase:
		"idle":
			if phase_time >= 0.36 and _can_see(position_to_watch):
				_start_windup(position_to_watch)
		"windup":
			if phase_time >= _windup_time():
				_set_phase("impact")
				_strike(position_to_watch)
		"impact":
			if phase_time >= IMPACT_TIME: _set_phase("recovery")
		"recovery":
			if phase_time >= RECOVERY_TIME: _set_phase("idle")
	_update_visuals()

func _start_windup(aim: Vector3, cracking: bool = false) -> void:
	is_toll = cracking or (hp <= MAX_HP / 2 and attacks % 2 == 1)
	attacks += 1
	target_point = aim
	target_point.y = HOME.y + 0.04
	warning_ring.global_position = target_point
	warning_lane.global_position = Vector3(target_point.x, target_point.y, (ARENA_ENTRY_Z + ARENA_NORTH_Z) / 2.0)
	var direction := aim - global_position
	if Vector2(direction.x, direction.z).length_squared() > 0.01:
		body.rotation.y = atan2(direction.x, direction.z)
	_set_phase("windup")
	if world.app.audio != null: world.app.audio.combat("enemy_warning", global_position)

func _strike(player_position: Vector3) -> void:
	if not _inside_arena(player_position) or not _can_see(player_position): return
	var offset = Vector2(player_position.x - target_point.x, player_position.z - target_point.z)
	var in_range := absf(offset.x) <= TOLL_HALF_WIDTH if is_toll else offset.length_squared() <= STRIKE_RADIUS * STRIKE_RADIUS
	if in_range:
		world.player.receive_damage(3 if is_toll else 2, global_position)

func _set_phase(value: String) -> void:
	phase = value
	phase_time = 0.0
	_update_visuals()

func _update_visuals() -> void:
	var warning: bool = phase in ["windup", "impact"]
	warning_ring.visible = warning and not is_toll
	warning_lane.visible = warning and is_toll
	seal_label.visible = hp == 0
	warning_edge.albedo_color = Color("fff1c6") if phase == "impact" else GOLD
	warning_fill.albedo_color = Color(warning_edge.albedo_color, 0.57 if phase == "impact" else 0.22)
	ward_light.material_override.albedo_color = COLD if phase == "recovery" else GOLD
	var bend := 0.0
	if phase == "windup":
		bend = -0.34 * clampf(phase_time / _windup_time(), 0.0, 1.0)
	elif phase == "impact":
		bend = 0.40
	elif phase == "defeated":
		bend = 0.75
	bell.rotation.x = bend
	match phase:
		"windup":
			readout.text = "TOLL · LEAVE THE STRIP" if is_toll else "STRIKE · LEAVE THE RING"
		"impact":
			readout.text = "TOLL" if is_toll else "STRIKE"
		"recovery":
			readout.text = "BELL SILENT · STRIKE"
		"defeated":
			readout.text = "BELL WARDEN DOWN"
		_:
			readout.text = "BELL WARDEN · CRACKED" if hp <= MAX_HP / 2 else "BELL WARDEN"
	readout.modulate = COLD if phase in ["recovery", "defeated"] else GOLD

func reset_encounter() -> void:
	if hp <= 0: return
	hp = MAX_HP
	attacks = 0
	_set_phase("idle")

func hit(amount: int, _push_direction: Vector3 = Vector3.ZERO) -> void:
	if hp <= 0 or amount <= 0 or not is_instance_valid(world.player) or not _inside_arena(world.player.global_position): return
	var intact: bool = hp > MAX_HP / 2
	hp = maxi(0, hp - amount)
	if hp > 0:
		if intact and hp <= MAX_HP / 2:
			_start_windup(world.player.global_position, true)
		else:
			_update_visuals()
		if world.app.audio != null: world.app.audio.combat("enemy_hit", global_position)
		return
	_set_phase("defeated")
	collision_layer = 0
	seal.collision_layer = 8
	world.enemies.erase(self)
	if world.app.audio != null: world.app.audio.combat("enemy_death", global_position)
	defeated.emit()
