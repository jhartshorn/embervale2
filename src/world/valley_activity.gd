extends RefCounted

const CampaignNPCs = preload("res://src/world/campaign_npcs.gd")
const Supplies = preload("res://src/world/campaign_supplies.gd")
const ValleyDressing = preload("res://src/world/valley_dressing.gd")
const ValleyActivities = preload("res://src/game/valley_activities.gd")
const WATCH = preload("res://assets/kaykit/Knight.glb")
const RESIDENT = preload("res://assets/kaykit/Ranger.glb")


static func build(parent: Node3D, id: String, site: Dictionary, terrain: Node3D) -> void:
	if site.activity == "cache":
		var campaign := terrain.get_parent()
		var opened := false
		if campaign != null and campaign.has_method("is_campaign") and campaign.is_campaign():
			opened = campaign.session.data.get("valley", {}).get("work", {}).get(id) == "complete"
		var chest := Supplies.new()
		chest.add_to_group("valley_cache")
		var box: bool = site.get("supply_box", false)
		var title := "the travellers’ supply box" if box else "the supply cache"
		chest.configure(id, opened, title, "valley_activity", box)
		parent.add_child(chest)
		return
	var prompt: String
	if site.activity == "survey":
		var point := parent.position
		var region: int = terrain.region_index(point.x, point.z)
		ValleyDressing.plinth(parent, Vector3.ZERO, Vector3(1.15, 0.37, 0.9), region)
		ValleyDressing.plinth(parent, Vector3(0, 0.39, -0.08), Vector3(0.71, 0.59, 0.53), region)
		prompt = "Examine the stones"
	else:
		var defended: bool = site.kind == "fort"
		var model: Node3D = (WATCH if defended else RESIDENT).instantiate()
		model.scale = Vector3.ONE * 0.72
		parent.add_child(model)
		var animator := AnimationPlayer.new()
		model.add_child(animator)
		animator.add_animation_library("", CampaignNPCs._library())
		animator.play("Idle_A")
		prompt = "Speak to the watchkeeper" if defended else "Speak to the resident"
		if id == "millfield": prompt = "Speak to the miller"
	_add_target(parent, "valley_activity", id, prompt)


static func build_bracken_marker(parent: Node3D, id: String, region: int) -> void:
	var spare := id == ValleyActivities.BRACKEN_SPARE_ID
	ValleyDressing.plinth(parent, Vector3(0, 0.23, 0), Vector3(0.9, 0.47, 0.75), region)
	var evidence := MeshInstance3D.new()
	var shape := BoxMesh.new()
	if spare:
		shape.size = Vector3(0.6, 0.14, 0.44)
		evidence.position.y = 0.53
		evidence.material_override = ValleyDressing.material(Color("49362d"))
	elif id == "pine_tag":
		shape.size = Vector3(0.24, 0.76, 0.17)
		evidence.position.y = 0.74
		evidence.rotation.z = 0.17
		evidence.material_override = ValleyDressing.material(Color("be8b55"))
	else:
		shape.size = Vector3(0.48, 0.36, 0.12)
		evidence.position.y = 0.62
		evidence.material_override = ValleyDressing.material(Color("64737b"))
	evidence.mesh = shape
	parent.add_child(evidence)
	_add_target(parent, ValleyActivities.BRACKEN_FIELD, id, "Check the recess" if spare else "Read the patrol mark")


static func _add_target(parent: Node3D, kind: String, id: String, prompt: String) -> void:
	var target := Area3D.new()
	target.name = "ValleyActivity"
	target.position.y = 1.1
	target.collision_layer = 8
	target.collision_mask = 0
	target.monitoring = false
	target.set_meta("interaction", {"kind": kind, "id": id, "prompt": prompt})
	var collider := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.65
	collider.shape = shape
	target.add_child(collider)
	parent.add_child(target)
