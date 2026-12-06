extends RefCounted

const SkinnedModel = preload("res://src/player/skinned_model.gd")
const FeaturedSkeleton = preload("res://src/combat/featured_skeleton.gd")
const CampaignBossVisuals = preload("res://src/combat/campaign_boss_visuals.gd")
const ROGUE = preload("res://assets/kaykit/skeletons/Skeleton_Rogue.glb")
const WARRIOR = preload("res://assets/kaykit/skeletons/Skeleton_Warrior.glb")
const BLADE = preload("res://assets/kaykit/skeletons/Skeleton_Blade.gltf")
const AXE = preload("res://assets/kaykit/skeletons/Skeleton_Axe.gltf")

# Meshes face local +Z, matching the movement and attack controller.
const CREATURES = {
	"goblin": {"scene": preload("res://assets/enemies/quaternius/goblin.glb"), "scale": Vector3(0.44, 0.45, 0.44), "contact": 0.70},
	"ogre": {"scene": preload("res://assets/enemies/quaternius/ogre.glb"), "scale": Vector3(0.78, 0.78, 0.78), "contact": 0.66},
	"troll": {"scene": preload("res://assets/enemies/quaternius/troll.glb"), "scale": Vector3(0.66, 0.69, 0.77), "contact": 0.60},
	"wraith": {"scene": preload("res://assets/enemies/quaternius/wraith.glb"), "scale": Vector3(0.55, 0.55, 0.55), "contact": 0.28},
}
const CREATURE_CLIPS = {
	"idle": "Idle", "walk": "Walking_A", "run": "Running_A", "attack": "Attack", "hit": "Hit", "death": "Death",
}
const SKELETON_CLIPS = {"idle": "Idle", "walk": "Walking_A", "run": "Running_A", "hit": "Hit_A"}
const CAMPAIGN_BOSSES = ["burial_guardian", "gate_ogre"]


static func build(mesh_root: Node3D, kind: String, variant: String = "") -> AnimationPlayer:
	if variant in CAMPAIGN_BOSSES:
		return CampaignBossVisuals.build(mesh_root, variant, kind)
	var model: Node3D
	var weapon: Node3D
	if CREATURES.has(kind):
		var creature: Dictionary = CREATURES[kind]
		model = creature.scene.instantiate()
		mesh_root.scale = creature.scale
		for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			if kind in ["ogre", "troll"]:
				# The default glTF material does not select Godot's vertex colour flag.
				var material := part.get_active_material(0) as StandardMaterial3D
				material.vertex_color_use_as_albedo = true
			if kind == "wraith":
				part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		var warrior := kind == "charger"
		model = (WARRIOR if warrior else ROGUE).instantiate()
		mesh_root.scale = Vector3.ONE * 0.68
		var skeleton: Skeleton3D = model.get_node("Rig/Skeleton3D")
		var hand := BoneAttachment3D.new()
		hand.bone_name = "handslot.r"
		skeleton.add_child(hand)
		weapon = (AXE if warrior else BLADE).instantiate()
		hand.add_child(weapon)
	mesh_root.add_child(model)
	var animator: AnimationPlayer = model.get_node("AnimationPlayer")
	for action in ["idle", "walk", "run"]:
		animator.get_animation(clip(kind, action)).loop_mode = Animation.LOOP_LINEAR
	animator.play(clip(kind, "idle"))
	if weapon != null:
		if FeaturedSkeleton.COSTUMES.has(variant):
			FeaturedSkeleton.dress(model, weapon, variant)
		SkinnedModel.batch(model)
	return animator


static func clip(kind: String, action: String, variant: String = "") -> String:
	if variant in CAMPAIGN_BOSSES:
		return CampaignBossVisuals.clip(variant, kind, action)
	if CREATURES.has(kind):
		if kind == "wraith" and action == "run": return "Walking_A"
		return CREATURE_CLIPS[action]
	if action == "attack":
		return "1H_Melee_Attack_Chop" if kind == "charger" else "1H_Melee_Attack_Slice_Diagonal"
	if action == "death":
		return "Death_B" if kind == "charger" else "Death_A"
	return SKELETON_CLIPS[action]


static func attack_contact(kind: String, variant: String = "") -> float:
	# Fraction of the authored animation at the striking pose.
	if variant in CAMPAIGN_BOSSES:
		return CampaignBossVisuals.contact(variant, kind)
	return CREATURES[kind].contact if CREATURES.has(kind) else 0.0
