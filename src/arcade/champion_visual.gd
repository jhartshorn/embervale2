extends Node3D

const Horde = preload("res://src/arcade/horde.gd")
const ActorMaterials = preload("res://src/arcade/actor_materials.gd")
const Regalia = preload("res://src/arcade/crown_regalia.gd")
const MODELS := {
	&"goose": preload("res://assets/bosses/arcade/goose-champion.glb"),
	&"pot": preload("res://assets/bosses/arcade/pot-champion.glb"),
	&"boss": preload("res://assets/bosses/arcade/crowned-goose.glb"),
	&"general": preload("res://assets/bosses/campaign/burial_guardian.glb"),
}
const BONES := [&"ense", &"boyun", &"boyunUst", &"gaga", &"solUstAyakBilek", &"sagUstAyakBilek"]
const DEFEAT_SECONDS := 0.35
const RECOIL_SECONDS := 0.24

static var hit_overlay: StandardMaterial3D
var costume: Node3D
var geometry: MeshInstance3D
var skeleton: Skeleton3D
var bone_indices := PackedInt32Array()
var bone_axes: Array[Vector3] = []
var bone_defaults: Array[Quaternion] = []
var recoil_remaining := 0.0
var last_spit_charge := 0.0
var spit_yaw := 0.0
var defeat_elapsed := 0.0
var previous_point := Vector2.INF
var regalia: Regalia
var necromancer: AnimationPlayer


func configure(kind: StringName, crown := 0) -> void:
	costume = Node3D.new()
	add_child(costume)
	var scene: PackedScene = MODELS[&"pot" if crown == 2 else &"general" if crown == 3 else kind]
	var model := scene.instantiate() as Node3D
	costume.add_child(model)
	if crown > 0:
		regalia = Regalia.new()
		costume.add_child(regalia)
		regalia.configure(crown)
	geometry = _geometry(model)
	if crown != 3:
		ActorMaterials.apply_vertex_colors(geometry, ActorMaterials.align_for_renderer())
	if crown == 2:
		model.scale *= 1.85
	elif crown == 3:
		model.scale *= 1.78
		necromancer = model.get_node("AnimationPlayer")
		necromancer.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if part.name == &"Boss Armour":
				geometry = part
				var robe := geometry.get_active_material(0).duplicate() as StandardMaterial3D
				robe.albedo_color = Color("672ab7")
				geometry.set_surface_override_material(0, robe)
	geometry.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if hit_overlay == null:
		hit_overlay = StandardMaterial3D.new()
		hit_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		hit_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		hit_overlay.albedo_color = Color("ffbf8c77")
	var rigs := model.find_children("*", "Skeleton3D", true, false)
	if rigs.is_empty() or crown == 3: return
	skeleton = rigs[0] as Skeleton3D
	for bone in BONES:
		var index := skeleton.find_bone(bone)
		bone_indices.append(index)
		bone_axes.append((skeleton.get_bone_global_rest(index).basis.inverse() * Vector3.RIGHT).normalized())
		bone_defaults.append(skeleton.get_bone_pose_rotation(index))


static func make_stand_in(kind: StringName) -> ArrayMesh:
	# The same wardrobe stays visible if a very long run exceeds the animated
	# champion budget. Flatten its rest pose for the ordinary instanced path.
	var model := (MODELS[kind] as PackedScene).instantiate() as Node3D
	var part := _geometry(model)
	ActorMaterials.apply_vertex_colors(part, ActorMaterials.align_for_renderer())
	var source := part.mesh
	var pose := Transform3D.IDENTITY
	# Godot bakes skinned vertices into scene coordinates on import.
	if part.skin == null:
		var ancestor := part as Node3D
		while ancestor != null:
			pose = ancestor.transform * pose
			ancestor = ancestor.get_parent_node_3d()
	var flattened := ArrayMesh.new()
	for index in source.get_surface_count():
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surface.append_from(source, index, pose)
		surface.commit(flattened)
		flattened.surface_set_material(index, part.get_active_material(index))
	model.free()
	return flattened


static func _geometry(model: Node3D) -> MeshInstance3D:
	return model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D


func sync(mob: Horde.Mob, elapsed: float, delta: float, motion: bool) -> void:
	var stride := 0.0
	if motion and previous_point.is_finite() and delta > 0.0:
		stride = minf(1.0, mob.point.distance_to(previous_point) / (1.5 * delta))
	previous_point = mob.point
	position = Vector3(mob.point.x, 0.0, mob.point.y)
	var movement_yaw := atan2(mob.facing.x, mob.facing.y)
	scale = Vector3.ONE * clampf(mob.born * 3.0, 0.2, 1.0)
	if mob.honk_hit or mob.command_issued or (last_spit_charge > 0.0 and mob.spit_charge <= 0.0):
		recoil_remaining = RECOIL_SECONDS
	last_spit_charge = mob.spit_charge
	var recoil := recoil_remaining / RECOIL_SECONDS
	if mob.spit_charge > 0.0: spit_yaw = movement_yaw
	# Movement can retarget on the same tick that the locked volley leaves.
	rotation.y = lerp_angle(movement_yaw, spit_yaw, smoothstep(0.0, 0.5, recoil)) if mob.kind == &"pot" else movement_yaw
	recoil_remaining = maxf(0.0, recoil_remaining - delta)
	var flash := mob.flash / 0.13
	geometry.material_overlay = hit_overlay if flash > 0.0 else null
	if regalia != null:
		regalia.pose(mob, elapsed, motion)
	if mob.crown == 3:
		var casting := mob.command_left > 0.0 or mob.command_issued
		var clip := "Cast" if casting else "Run" if stride > 0.0 else "Idle"
		if necromancer.current_animation != clip:
			necromancer.play(clip, 0.09)
		if casting:
			necromancer.seek(necromancer.current_animation_length * (1.0 - mob.command_left / Horde.SUMMON_WINDUP), true)
		else:
			necromancer.advance(delta if motion else 0.0)
	elif mob.kind == &"pot" or mob.crown == 2:
		_pose_pot(mob, elapsed, recoil, flash, stride, motion)
	else:
		_pose_goose(mob, elapsed, recoil, flash, stride, motion)


func _pose_pot(mob: Horde.Mob, elapsed: float, recoil: float, flash: float, stride: float, motion: bool) -> void:
	var cadence := elapsed * 9.0 + mob.point.x
	var charging := mob.spit_charge > 0.0
	var stepping := stride if not charging else 0.0
	var windup := 1.0 - clampf(mob.spit_charge / Horde.SPIT_WINDUP, 0.0, 1.0) if charging else 0.0
	if mob.command_left > 0.0:
		windup = 1.0 - mob.command_left / Horde.BOIL_WINDUP
	costume.position.y = absf(sin(cadence)) * 0.09 * stepping
	costume.rotation.x = -0.22 * windup - 0.19 * recoil - 0.10 * flash
	costume.rotation.z = sin(cadence) * 0.06 * stepping
	costume.scale.y = 1.0 + cos(cadence * 0.38) * 0.018 * (1.0 - stride) if motion else 1.0


func _pose_goose(mob: Horde.Mob, elapsed: float, recoil: float, flash: float, stride: float, motion: bool) -> void:
	var gathering := mob.is_winding_up()
	var rushing := mob.phase > 0.0 and not gathering and mob.honk_charge <= 0.0
	var honking := mob.honk_charge > 0.0
	var cadence := 23.0 if rushing else 11.0
	var gait := sin(elapsed * cadence + mob.point.x)
	var stepping := stride if not gathering and not honking else 0.0
	var breathing := 0.035 * sin(elapsed * 4.0 + mob.point.x) * (1.0 - stride) if motion else 0.0
	var brace := 0.0
	if gathering:
		var duration := Horde.CROWNED_RUSH_SECONDS if mob.kind == &"boss" else Horde.GOOSE_RUSH_SECONDS
		brace = 1.0 - clampf((mob.phase - Horde.RUSH_ACTIVE_SECONDS) / (duration - Horde.RUSH_ACTIVE_SECONDS), 0.0, 1.0)
	var breath := 1.0 - clampf(mob.honk_charge / Horde.HONK_WINDUP, 0.0, 1.0) if honking else 0.0
	if mob.command_left > 0.0:
		breath = 1.0 - mob.command_left / Horde.ROYAL_COMMAND
	var lunge := 1.0 if rushing else 0.0
	costume.position.y = absf(gait) * 0.08 * stepping - 0.09 * brace
	costume.rotation.x = 0.20 * lunge - 0.13 * brace - 0.14 * breath - 0.13 * recoil - 0.11 * flash
	costume.rotation.z = gait * 0.045 * stepping
	_tilt_bone(0, 0.11 * lunge - 0.12 * breath)
	_tilt_bone(1, 0.41 * lunge - 0.26 * brace - 0.31 * breath + 0.45 * recoil + breathing)
	_tilt_bone(2, -0.14 * lunge - 0.10 * breath + 0.17 * recoil)
	_tilt_bone(3, -0.18 * breath + 0.42 * recoil - 0.14 * flash)
	_tilt_bone(4, gait * stepping * 0.47)
	_tilt_bone(5, -gait * stepping * 0.47)


func _tilt_bone(slot: int, angle: float) -> void:
	var rest := bone_defaults[slot]
	skeleton.set_bone_pose_rotation(bone_indices[slot], rest * Quaternion(bone_axes[slot], angle))


func advance_defeat(delta: float, motion: bool) -> bool:
	defeat_elapsed += delta
	var progress := clampf(defeat_elapsed / DEFEAT_SECONDS, 0.0, 1.0)
	geometry.material_overlay = null
	if motion:
		costume.rotation.z = -PI * 0.45 * ease(progress, 0.65)
		costume.position.y = -0.22 * progress
	scale = Vector3.ONE * (1.0 - progress)
	return progress < 1.0
