extends RefCounted
## The Warden keeps its six brass fins, sea-glass crystal and gold halo in
## both rescue scenes. The pilgrims share the valley's animated bodies.
const Props := preload("res://src/world/evidence_props.gd")
const RigSkin := preload("res://src/player/skinned_model.gd")
const Boat := preload("res://src/world/authored_fishing_boat.gd")
const Sails := preload("res://src/world/authored_fishing_boat.gdshader")
const IDLE := preload("res://assets/kaykit/Rig_Medium_General.glb")
const WALK := preload("res://assets/kaykit/Rig_Medium_MovementBasic.glb")
const CAST := {
	"hood": preload("res://assets/kaykit/Rogue_Hooded.glb"),
	"keeper": preload("res://assets/kaykit/Knight.glb"),
	"ranger": preload("res://assets/kaykit/Ranger.glb"),
	"mage": preload("res://assets/kaykit/Mage.glb"),
	"traveller": preload("res://assets/kaykit/Rogue.glb"),
}
const AQUA := Color("b8ffed")
const BRASS := Color("d6b16a")

var _clips: AnimationLibrary
var _ghosts := {}


func _build_clips() -> AnimationLibrary:
	var library := AnimationLibrary.new()
	for name in ["Idle_A", "Walking_A"]:
		var rig := (IDLE if name == "Idle_A" else WALK).instantiate()
		var animation := rig.get_node("AnimationPlayer").get_animation(name).duplicate(true) as Animation
		for track in range(animation.get_track_count() - 1, -1, -1):
			if not str(animation.track_get_path(track)).begins_with("Rig_Medium/Skeleton3D:"):
				animation.remove_track(track)
		animation.loop_mode = Animation.LOOP_LINEAR
		library.add_animation(name, animation)
		rig.free()
	return library


func person(parent: Node3D, kind: String, pos: Vector3, height: float, ghost := false) -> Node3D:
	var actor := CAST[kind].instantiate() as Node3D
	actor.scale = Vector3.ONE * height
	actor.position = pos
	parent.add_child(actor)
	RigSkin.batch(actor)
	if ghost:
		for mesh: MeshInstance3D in actor.find_children("*", "MeshInstance3D", true, false):
			var source := mesh.get_active_material(0) as StandardMaterial3D
			if not source: continue
			if not _ghosts.has(source):
				var tint := source.duplicate() as StandardMaterial3D
				tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				tint.albedo_color = Color("8af4e2bc")
				tint.emission_enabled = true
				tint.emission = Color("255d60")
				_ghosts[source] = tint
			mesh.material_override = _ghosts[source]
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not _clips: _clips = _build_clips()
	var animator := AnimationPlayer.new()
	animator.name = "March"
	actor.add_child(animator)
	animator.add_animation_library("", _clips)
	animator.play("Idle_A")
	return actor


static func light(parent: Node3D, pos: Vector3, size := 4.0) -> OmniLight3D:
	var glow := OmniLight3D.new()
	glow.position = pos
	glow.light_color = AQUA
	glow.light_energy = 1.2
	glow.omni_range = size
	parent.add_child(glow)
	return glow


static func guide(parent: Node3D, point: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = "HomewardLight"
	root.position = point
	parent.add_child(root)
	var core := MeshInstance3D.new()
	var gem := PrismMesh.new()
	gem.size = Vector3(0.59, 1.13, 0.59)
	core.mesh = gem
	core.rotation.y = PI * 0.25
	core.material_override = Props.unlit(AQUA)
	root.add_child(core)
	for i in 6:
		var angle := i * TAU / 6.0
		var radial := Vector3(cos(angle), 0, sin(angle))
		var fin := Props._box(root, radial * 0.41, Vector3(0.18, 0.86 if i % 2 else 0.66, 0.11), BRASS)
		fin.rotation = Vector3(0.18, atan2(radial.x, radial.z), 0.0)
	Props._torus(root, Vector3.UP * 0.48, 0.48, 0.53, AQUA)
	Props._torus(root, Vector3.DOWN * 0.44, 0.26, 0.32, BRASS)
	light(root, Vector3.ZERO)
	return root


static func mirror(parent: Node3D, point: Vector3) -> Node3D:
	var glass := Node3D.new()
	glass.position = point
	parent.add_child(glass)
	Props._torus(glass, Vector3.UP * 1.28, 0.96, 1.07, BRASS).rotation.x = PI / 2.0
	var reflection := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.04
	reflection.mesh = disc
	reflection.rotation.x = PI / 2.0
	reflection.position.y = 1.28
	reflection.material_override = Props.unlit(Color("70dbdf8e"))
	glass.add_child(reflection)
	Props._torus(glass, Vector3.UP * 0.055, 0.82, 0.9, AQUA)
	light(glass, Vector3.UP * 1.4)
	return glass


func boat(parent: Node3D, sailing: bool, point: Vector3, motion: bool) -> Node3D:
	# Custom colour is also how the fleet marks Iona's brother's second sail.
	var hull := MultiMeshInstance3D.new()
	var fleet := MultiMesh.new()
	fleet.transform_format = MultiMesh.TRANSFORM_3D
	fleet.use_custom_data = true
	fleet.use_colors = true
	fleet.mesh = Boat.model(sailing)
	fleet.instance_count = 1
	fleet.set_instance_transform(0, Transform3D.IDENTITY)
	fleet.set_instance_color(0, Color.WHITE)
	fleet.set_instance_custom_data(0, Color("438560") if sailing else Color("ae6532"))
	var material := ShaderMaterial.new()
	material.shader = Sails
	material.set_shader_parameter("motion", 1.0 if motion else 0.0)
	hull.multimesh = fleet
	hull.material_override = material
	hull.position = point
	hull.rotation.y = 0.64 if sailing else 0.36
	parent.add_child(hull)
	if not sailing:
		person(hull, "hood", Vector3(0, 0.52, 1.3), 0.74)
		person(hull, "traveller", Vector3(-0.36, 0.51, 0.0), 0.51).rotation.y = 1.5
		person(hull, "ranger", Vector3(0.38, 0.51, -0.48), 0.63).rotation.y = -1.1
	return hull
