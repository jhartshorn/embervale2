extends RefCounted

const WARDEN := preload("res://assets/bosses/campaign/bell_warden.glb")
const BURIAL_GUARDIAN := preload("res://assets/bosses/campaign/burial_guardian.glb")
const GATE_OGRE := preload("res://assets/bosses/campaign/gate_ogre.glb")

const CLIPS := {
	"idle": "Idle",
	"walk": "Walk",
	"run": "Run",
	"attack": "Attack",
	"hit": "Hit",
	"death": "Death",
}


static func build(mesh_root: Node3D, variant: String, kind: String) -> AnimationPlayer:
	var scene := GATE_OGRE if variant == "gate_ogre" else BURIAL_GUARDIAN
	var model := scene.instantiate() as Node3D
	if variant == "burial_guardian" and kind in ["troll", "wraith"]:
		_style_burial_variant(model, kind)
	mesh_root.add_child(model)
	var animator := model.get_node("AnimationPlayer") as AnimationPlayer
	for action: String in ["idle", "walk", "run"]:
		animator.get_animation(clip(variant, kind, action)).loop_mode = Animation.LOOP_LINEAR
	animator.play(clip(variant, kind, "idle"))
	return animator


static func build_warden(mesh_root: Node3D) -> AnimationPlayer:
	var model := WARDEN.instantiate() as Node3D
	mesh_root.add_child(model)
	var animator := model.get_node("AnimationPlayer") as AnimationPlayer
	animator.get_animation("Idle").loop_mode = Animation.LOOP_LINEAR
	animator.play("Idle")
	return animator


static func clip(variant: String, kind: String, action: String) -> String:
	if variant == "burial_guardian" and kind == "wraith":
		match action:
			"attack": return "Cast"
			"walk", "run": return "Idle"
	return CLIPS[action]


static func contact(variant: String, kind: String) -> float:
	if variant == "gate_ogre": return 0.66
	return 0.50 if kind == "wraith" else 0.60


static func _style_burial_variant(model: Node3D, kind: String) -> void:
	if kind == "wraith":
		model.position.y = 0.17
		model.scale = Vector3.ONE * (2.18 / 2.35)
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if kind == "wraith":
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if part.mesh == null: continue
		for i in part.mesh.get_surface_count():
			var original := part.get_active_material(i) as StandardMaterial3D
			if original == null or original.resource_name not in ["Funeral flame", "Funerary linen"]: continue
			var coloured := original.duplicate() as StandardMaterial3D
			if original.resource_name == "Funeral flame":
				var glow := Color("9fdfff") if kind == "wraith" else Color("c8f4a8")
				coloured.albedo_color = glow
				coloured.emission = glow
			else:
				coloured.albedo_color = Color("34476d") if kind == "wraith" else Color("3c594f")
			part.set_surface_override_material(i, coloured)
