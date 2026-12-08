extends Node3D

const ValleyDressing = preload("res://src/world/valley_dressing.gd")
const Residents = preload("res://src/world/campaign_npcs.gd")
const SkinnedModel = preload("res://src/player/skinned_model.gd")
const VAREK_MODEL = preload("res://assets/bosses/story/varek.glb")
const VAREK_REGALIA = preload("res://assets/bosses/story/varek_regalia.glb")
const VAREK_GESTURES = preload("res://assets/kaykit/Rig_Medium_General.glb")
const Dawnfire = preload("res://src/world/dawnfire.gd")
const CourtBreach = preload("res://src/game/court_breach.gd")
const WORLD_POSITION = Vector3(1480, 0, -72)
const DEVICE_OFFSET = Vector3(-3.05, 0, 0)
const SERVICE_LATCH_OFFSET := Vector3(3.0, 0, 10.1)
const SERVICE_PANEL_OFFSET := Vector3(6.2, 0, 3.8)
const VAREK_START = DEVICE_OFFSET + Vector3(-2.40, 0, -0.90)
const VAREK_SIDE_PASSAGE = Vector3(-8.55, 0, 3.25)
const VAREK_GATE_POST = Vector3(-2.70, 0, 12.85)
const VAREK_HOLD_TIME = 2.95
const VAREK_LEAVE_TIME = 1.42
const REGALIA_REFERENCE_IDLE = 0.75
const VAREK_SCALE = 2.10 / 2.20011
const BAND_POSITIONS = [3.2, 7.2]
const BAND_HALF_DEPTH = 0.57
const SAFE_HALF_WIDTH = 1.65
const BAND_EDGE = 3.65
const PALE_STONE = Color("a29981")
const DARK_STONE = Color("4c4a4b")
const SILVER = Color("d3bd92")
const SAFE_INK = Color("e6d7a8")
const WARNING_INK = Color("ffbe68")
const BREACH_INK = Color("ff826a")

var phase := ""
var figure: Node3D
var varek_animator: AnimationPlayer
var intact_crown: Node3D
var broken_crown: Node3D
var fault: MeshInstance3D
var headline: Label3D
var target: Area3D
var dawnfire: Node3D
var exit_marking: StandardMaterial3D
var service_walk: Node3D
var service_bar: StaticBody3D
var service_collision: CollisionShape3D
var service_latch: Area3D
var service_panel: Area3D
var service_status := ""
var warning_bands: Array[Dictionary] = []
var elapsed := 0.0
var motion := 1.0:
	set(value):
		motion = clampf(value, 0.0, 1.0)
		if is_instance_valid(fault): _set_pulse_enabled()


func _ready() -> void:
	name = "CourtBreachSite"
	_build_varek()
	_build_housing()
	for south: float in BAND_POSITIONS: _build_band(south)
	_build_exit_markings()
	show_phase("confrontation")


func show_phase(next_phase: String, varek_state: String = "", escape_ticks: int = 0) -> void:
	if figure == null: return
	var ruptured := next_phase in ["breach", "escaped"]
	_show_varek(next_phase, varek_state, float(escape_ticks) / 60.0)
	if phase == next_phase: return
	phase = next_phase
	intact_crown.visible = not ruptured
	broken_crown.visible = ruptured
	fault.visible = next_phase in ["warning", "breach"]
	exit_marking.albedo_color = SAFE_INK if fault.visible else SAFE_INK.darkened(0.28)
	target.set_meta("interaction", {"kind": "court_breach", "id": "court_breach",
		"prompt": "Confront Varek at the Crown" if next_phase == "confrontation" else "Inspect the Crown housing"})
	match phase:
		"warning":
			headline.text = "CROWN HOUSING\nSTRAIN RISING"
			headline.modulate = WARNING_INK
			_set_band(0, "FIRST WARNING\nCENTER LANE ↓", WARNING_INK, 0.70)
			_set_band(1, "SECOND WARNING\nCENTER LANE ↓", WARNING_INK, 0.48)
		"breach":
			headline.text = "CROWN FRACTURED\nBREACH"
			headline.modulate = BREACH_INK
			_set_band(0, "FRACTURE 1\nCENTER LANE ↓", BREACH_INK, 0.70)
			_set_band(1, "FRACTURE 2\nCENTER LANE ↓", BREACH_INK, 0.70)
		"escaped":
			headline.text = "FRACTURED CROWN"
			headline.modulate = SAFE_INK
			_set_band(0, "", SAFE_INK, 0.20)
			_set_band(1, "COURT EXIT", SAFE_INK, 0.32)
		_:
			headline.text = "PALE CROWN\nCONTROL HOUSING"
			headline.modulate = SAFE_INK
			_set_band(0, "", SAFE_INK, 0.20)
			_set_band(1, "COURT EXIT ↓", SAFE_INK, 0.32)
	_set_pulse_enabled()


func show_dawnfire(wanted: bool) -> void:
	if wanted and not is_instance_valid(dawnfire):
		dawnfire = Dawnfire.new()
		dawnfire.position = DEVICE_OFFSET + Vector3.UP * 1.61
		add_child(dawnfire)
	elif not wanted and is_instance_valid(dawnfire):
		dawnfire.queue_free()
		dawnfire = null


func show_service_walk(approaching: bool, record: Dictionary) -> void:
	var status: String = record.get("service", "")
	if not is_instance_valid(service_walk):
		if not approaching and status.is_empty(): return
		_build_service_walk()
	var phase_key := status + ("_approach" if approaching else "_resolved")
	if service_status == phase_key: return
	service_status = phase_key
	service_walk.visible = approaching or not status.is_empty()
	var locked := approaching and status.is_empty()
	service_bar.visible = locked
	service_collision.set_deferred("disabled", not locked)
	service_latch.collision_layer = 8 if locked else 0
	service_panel.collision_layer = 8 if approaching and not status.is_empty() else 0


func _build_service_walk() -> void:
	service_walk = Node3D.new()
	service_walk.name = "ServiceWalk"
	add_child(service_walk)
	var stone := _material(DARK_STONE)
	var metal := _material(SILVER)
	for z: float in [10.0, 8.9, 7.8, 6.7, 5.6, 4.5]:
		_box(service_walk, Vector3(5.8, 0.045, z), Vector3(0.10, 0.035, 0.52), metal)
	_box(service_walk, SERVICE_LATCH_OFFSET + Vector3.UP * 0.45, Vector3(0.34, 0.9, 0.36), stone)
	_box(service_walk, SERVICE_LATCH_OFFSET + Vector3.UP * 0.93, Vector3(0.54, 0.20, 0.44), metal)
	_sign(service_walk, SERVICE_LATCH_OFFSET + Vector3.UP * 1.65, "SERVICE WALK · LATCH", 23)
	_box(service_walk, SERVICE_PANEL_OFFSET + Vector3.UP * 0.47, Vector3(1.05, 0.95, 0.50), stone)
	_sign(service_walk, SERVICE_PANEL_OFFSET + Vector3.UP * 1.65, "BACKUP CONTROLS", 23)
	for x: float in [4.1, 7.3]:
		_box(service_walk, Vector3(x, 0.69, 7.5), Vector3(0.36, 1.38, 0.40), stone)
	service_bar = StaticBody3D.new()
	service_bar.position = Vector3(5.7, 0.90, 7.5)
	service_bar.collision_layer = 1
	service_bar.collision_mask = 0
	service_walk.add_child(service_bar)
	_box(service_bar, Vector3.ZERO, Vector3(3.0, 0.24, 0.25), metal)
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.0, 1.8, 0.26)
	service_collision = CollisionShape3D.new()
	service_collision.shape = shape
	service_bar.add_child(service_collision)
	service_latch = _service_target(SERVICE_LATCH_OFFSET, CourtBreach.SERVICE_LATCH, "Lift the service latch")
	service_panel = _service_target(SERVICE_PANEL_OFFSET, CourtBreach.SERVICE_PANEL, "Read the backup controls")


func _service_target(point: Vector3, id: String, prompt: String) -> Area3D:
	var area := Area3D.new()
	area.position = point + Vector3.UP
	area.collision_layer = 0
	area.collision_mask = 0
	area.monitoring = false
	area.set_meta("interaction", {"kind": "court_service", "id": id, "prompt": prompt})
	var shape := SphereShape3D.new()
	shape.radius = 0.72
	var collider := CollisionShape3D.new()
	collider.shape = shape
	area.add_child(collider)
	service_walk.add_child(area)
	return area


func hazard_at(local_point: Vector3) -> bool:
	if phase != "breach" or local_point.y > 0.85: return false
	var from_centre := absf(local_point.x)
	if from_centre <= SAFE_HALF_WIDTH or from_centre > BAND_EDGE: return false
	if absf(local_point.z - BAND_POSITIONS[0]) <= BAND_HALF_DEPTH: return true
	return absf(local_point.z - BAND_POSITIONS[1]) <= BAND_HALF_DEPTH


func _set_pulse_enabled() -> void:
	set_process(motion > 0.0 and phase in ["warning", "breach"])
	if not is_processing(): fault.scale = Vector3.ONE


func _process(delta: float) -> void:
	elapsed = fposmod(elapsed + delta * 2.1, TAU)
	fault.scale.y = 1.0 + 0.055 * motion * sin(elapsed)


func _build_varek() -> void:
	figure = Node3D.new()
	figure.name = "Varek"
	figure.position = VAREK_START
	figure.rotation.y = -0.25
	add_child(figure)
	var model := VAREK_MODEL.instantiate() as Node3D
	model.scale = Vector3.ONE * VAREK_SCALE
	SkinnedModel.batch(model)
	figure.add_child(model)
	var skeleton := model.get_node("Rig_Medium/Skeleton3D") as Skeleton3D
	varek_animator = AnimationPlayer.new()
	model.add_child(varek_animator)
	varek_animator.add_animation_library("", Residents._library())
	var gestures := VAREK_GESTURES.instantiate()
	var source := gestures.get_node("AnimationPlayer") as AnimationPlayer
	var reactions := AnimationLibrary.new()
	for clip: String in ["Hit_A", "Interact"]:
		var animation := source.get_animation(clip).duplicate(true) as Animation
		for index in range(animation.get_track_count() - 1, -1, -1):
			if not String(animation.track_get_path(index)).begins_with("Rig_Medium/Skeleton3D:"):
				animation.remove_track(index)
		reactions.add_animation(clip, animation)
	gestures.free()
	varek_animator.add_animation_library("court", reactions)

	# The dress pieces were authored at this point in the idle cycle. Convert
	# their model-space transforms into joint space while that pose is active.
	varek_animator.play("Idle_A")
	varek_animator.seek(REGALIA_REFERENCE_IDLE, true)
	skeleton.force_update_all_bone_transforms()
	var regalia := VAREK_REGALIA.instantiate()
	for part: Array in [["HeadRegalia", "head"], ["MantleRegalia", "chest"], ["StaffRegalia", "handslot.r"]]:
		var piece := regalia.get_node(part[0]) as Node3D
		var bone_index := skeleton.find_bone(part[1])
		var attachment := BoneAttachment3D.new()
		attachment.bone_idx = bone_index
		skeleton.add_child(attachment)
		var reference := skeleton.global_transform * skeleton.get_bone_global_pose(bone_index)
		piece.owner = null
		for child: Node in piece.find_children("*", "", true, false):
			child.owner = null
		regalia.remove_child(piece)
		attachment.add_child(piece)
		piece.transform = reference.affine_inverse() * model.global_transform
	regalia.free()


func _show_varek(next_phase: String, varek_state: String, seconds: float) -> void:
	var leaving := varek_state == "missing" and next_phase == "warning" and seconds < VAREK_LEAVE_TIME
	figure.visible = next_phase != "escaped" and (leaving or varek_state not in ["missing", "captured", "dead"])
	if not figure.visible:
		varek_animator.pause()
		return
	if next_phase == "confrontation" or varek_state not in ["cooperating", "missing"]:
		figure.position = VAREK_START
		figure.rotation.y = -0.25
		if varek_animator.assigned_animation != "Idle_A" or not varek_animator.is_playing(): varek_animator.play("Idle_A")
		varek_animator.speed_scale = 0.66 * motion
		return
	var destination := VAREK_SIDE_PASSAGE if leaving else VAREK_GATE_POST
	var cue_time := 0.29 if leaving else 0.55
	var arrive_time := VAREK_LEAVE_TIME if leaving else VAREK_HOLD_TIME
	var travel := clampf((seconds - cue_time) / (arrive_time - cue_time), 0.0, 1.0)
	if motion <= 0.0:
		travel = 1.0 if next_phase == "breach" else 0.0
	figure.position = VAREK_START.lerp(destination, travel)
	var direction := destination - VAREK_START
	figure.rotation.y = atan2(direction.x, direction.z) if travel < 1.0 else -0.44
	if travel <= 0.0:
		var clip := "court/Hit_A" if leaving else "court/Interact"
		var gesture_time := minf(seconds, cue_time) if motion > 0.0 else cue_time
		_sample_varek(clip, gesture_time * 1.12)
	elif travel < 1.0:
		var stride := varek_animator.get_animation("Running_A").length
		_sample_varek("Running_A", fposmod((seconds - cue_time) * 1.14, stride))
	else:
		# Hold an extended arm by the post throughout the remaining escape.
		_sample_varek("court/Interact", 0.58)


func _sample_varek(clip: String, seconds: float) -> void:
	if varek_animator.assigned_animation != clip:
		varek_animator.play(clip)
	varek_animator.speed_scale = 0.0
	varek_animator.seek(seconds, true)


func _build_housing() -> void:
	var housing := Node3D.new()
	housing.name = "CrownHousing"
	housing.position = DEVICE_OFFSET
	add_child(housing)
	_box(housing, Vector3(0, 0.17, 0.13), Vector3(2.65, 0.34, 1.65), _material(DARK_STONE))
	_box(housing, Vector3(0, 0.64, 0), Vector3(1.45, 0.68, 1.25),
		ValleyDressing.material(Color("cebfb6"), ValleyDressing.STONE))
	ValleyDressing.paving(self, DEVICE_OFFSET + Vector3(0, 0.019, -0.4), Vector2(3.5, 4.2), 3)
	ValleyDressing.plinth(housing, Vector3(-1.68, 0, -0.56), Vector3(1.02, 1.02, 1.02), 3)
	_box(housing, Vector3(0, 1.01, 0), Vector3(2.30, 0.16, 1.46), _material(DARK_STONE))
	for side in [-1.0, 1.0]:
		_box(housing, Vector3(side * 0.92, 1.27, 0), Vector3(0.25, 0.53, 0.68), _material(PALE_STONE))
	var metal := _material(SILVER)
	_box(housing, Vector3(1.16, 0.94, 0.48), Vector3(0.30, 0.24, 0.32), _material(DARK_STONE))
	var lever := _box(housing, Vector3(1.15, 1.16, 0.48), Vector3(0.09, 0.38, 0.10), metal)
	lever.rotation.z = -0.36
	_box(housing, Vector3(1.22, 1.34, 0.48), Vector3(0.17, 0.12, 0.15), _material(WARNING_INK))
	_sign(housing, Vector3(1.40, 1.76, 0.66), "EMERGENCY SHUTOFF", 19)
	intact_crown = Node3D.new()
	intact_crown.position.y = 1.23
	housing.add_child(intact_crown)
	_build_crown_piece(intact_crown, -PI * 0.5, PI * 1.5, metal)
	broken_crown = Node3D.new()
	broken_crown.position.y = 1.23
	housing.add_child(broken_crown)
	var west := Node3D.new()
	west.position = Vector3(-0.18, 0.01, 0.035)
	west.rotation.z = 0.18
	broken_crown.add_child(west)
	_build_crown_piece(west, PI * 0.62, PI * 1.45, metal)
	var east := Node3D.new()
	east.position = Vector3(0.19, -0.035, 0.12)
	east.rotation.z = -0.27
	broken_crown.add_child(east)
	_build_crown_piece(east, -PI * 0.43, PI * 0.40, metal)
	fault = _box(housing, Vector3(0, 1.41, 0.02), Vector3(0.085, 0.80, 0.095), _material(BREACH_INK, true))
	fault.rotation.z = 0.16
	headline = _sign(housing, Vector3(-1.42, 2.32, 0.62), "", 29)

	target = Area3D.new()
	target.name = "CrownInteraction"
	target.position = DEVICE_OFFSET + Vector3(0, 1.0, 0.4)
	target.collision_layer = 8
	target.collision_mask = 0
	target.monitoring = false
	var volume := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.85
	volume.shape = sphere
	target.add_child(volume)
	add_child(target)


func _build_crown_piece(parent: Node3D, first: float, last: float, metal: Material) -> void:
	var points := PackedVector3Array()
	var indices := PackedInt32Array()
	var segments := ceili((last - first) * 3.0)
	for i in segments + 1:
		var direction := Vector3(cos(lerpf(first, last, float(i) / segments)), 0, sin(lerpf(first, last, float(i) / segments)))
		var top := 0.32 if i % 4 == 2 else 0.15
		points.append(direction * 0.61)
		points.append(direction * 0.58 + Vector3.UP * top)
		if i == 0: continue
		var edge := i * 2
		indices.append_array(PackedInt32Array([edge - 2, edge - 1, edge, edge, edge - 1, edge + 1]))
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for point in points: surface.add_vertex(point)
	for index in indices: surface.add_index(index)
	surface.generate_normals()
	var part := MeshInstance3D.new()
	part.mesh = surface.commit()
	part.material_override = metal
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)


func _build_band(south: float) -> void:
	var band := Node3D.new()
	band.position.z = south
	add_child(band)
	var strip := _material(SAFE_INK, true)
	strip.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for side in [-1.0, 1.0]:
		_box(band, Vector3(side * (SAFE_HALF_WIDTH + BAND_EDGE) * 0.5, 0.035, 0),
			Vector3(BAND_EDGE - SAFE_HALF_WIDTH, 0.008, BAND_HALF_DEPTH * 2.0), strip)
	var arrow := _material(SAFE_INK, true)
	_build_band_arrows(band, arrow)
	var label := _sign(band, Vector3(3.75, 0.83, 0), "", 23)
	warning_bands.append({"strip": strip, "arrow": arrow, "label": label})


func _build_band_arrows(parent: Node3D, material: Material) -> void:
	var stroke := BoxMesh.new()
	stroke.size = Vector3(0.10, 0.009, 0.33)
	var strokes := MultiMesh.new()
	strokes.transform_format = MultiMesh.TRANSFORM_3D
	strokes.mesh = stroke
	strokes.instance_count = 6
	var index := 0
	for centre in [-1.10, 0.0, 1.10]:
		for side in [-1.0, 1.0]:
			strokes.set_instance_transform(index, Transform3D(Basis(Vector3.UP, -side * 0.84),
				Vector3(centre + side * 0.11, 0.05, 0)))
			index += 1
	var markings := MultiMeshInstance3D.new()
	markings.multimesh = strokes
	markings.material_override = material
	markings.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(markings)

func _build_exit_markings() -> void:
	exit_marking = _material(SAFE_INK, true)
	var positions := [Vector3(-2.62, 0.05, 1.0), Vector3(-1.55, 0.05, 1.9), Vector3(-0.45, 0.05, 2.75)]
	for south in range(4, 17, 2):
		positions.append(Vector3(0, 0.05, south))
	for index in positions.size():
		var centre: Vector3 = positions[index]
		var angle := 0.87 if index < 2 else 0.0
		for side in [-1.0, 1.0]:
			var offset := Vector3(side * 0.16, 0, 0).rotated(Vector3.UP, angle)
			var stroke := _box(self, centre + offset, Vector3(0.12, 0.009, 0.46), exit_marking)
			stroke.rotation.y = angle - side * 0.84
			stroke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _set_band(index: int, title: String, colour: Color, opacity: float) -> void:
	var band: Dictionary = warning_bands[index]
	band.strip.albedo_color = Color(colour, opacity * 0.65)
	band.arrow.albedo_color = SAFE_INK.darkened(0.24 if title.is_empty() else 0.0)
	band.label.text = title
	band.label.visible = not title.is_empty()
	band.label.modulate = colour


func _sign(parent: Node3D, point: Vector3, copy: String, size: int) -> Label3D:
	var label := Label3D.new()
	label.position = point
	label.text = copy
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = size
	label.pixel_size = 0.011
	label.outline_size = 9
	label.modulate = SAFE_INK
	parent.add_child(label)
	return label


func _material(colour: Color, unlit: bool = false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = 0.85
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	if unlit: material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material


func _box(parent: Node3D, point: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _add_piece(parent, point, mesh, material)


func _add_piece(parent: Node3D, point: Vector3, mesh: Mesh, material: Material) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	visual.position = point
	visual.mesh = mesh
	visual.material_override = material
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(visual)
	return visual
