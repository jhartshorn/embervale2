extends Node3D
## Story interactions which follow the player across the surface and into homes.
const Quest := preload("res://src/game/authored_quest.gd")
const Keepsakes := preload("res://src/game/authored_keepsakes.gd")
const Art := preload("res://src/world/authored_settlement_art.gd")
const TwoDoors := preload("res://src/world/two_doors.gd")
const Epilogue := preload("res://src/world/keeper_epilogue.gd")
const WELL := Vector2(5.1, 9.3)

var world: Node3D
var epilogue: Epilogue
var light := OmniLight3D.new()
var rings: Node3D
var doors: TwoDoors


func _ready() -> void:
	world.player.add_child(light)
	light.position = Vector3(0, 1.9, 0)
	light.light_color = Color("75ebee")
	light.light_energy = 2.3
	light.omni_range = 8
	if world.surface:
		doors = TwoDoors.new()
		doors.world = world
		add_child(doors)
		rings = Node3D.new()
		world.surface.add_child(rings)
		rings.position = world.surface.ground(WELL, 0.33)
		for i in 2:
			var hoop := MeshInstance3D.new()
			var torus := TorusMesh.new()
			torus.outer_radius = 0.41 + i * 0.37
			torus.inner_radius = torus.outer_radius - 0.08
			torus.rings = 32
			hoop.mesh = torus
			hoop.material_override = preload("res://src/world/evidence_props.gd").unlit(Color("a0fff4"))
			rings.add_child(hoop)
	refresh()


func refresh() -> void:
	if Quest.finished(world.session.quest):
		if not epilogue:
			epilogue = Epilogue.new()
			epilogue.world = world
			add_child(epilogue)
		epilogue.refresh()
	light.visible = world.lamp_raised
	world.player.carried_lantern.position.y = 1.61 if world.lamp_raised else 0.68
	if doors: doors.refresh()
	if rings: rings.visible = _can_answer()


func _can_answer() -> bool:
	var stage: String = world.session.quest.stage
	return stage != Quest.WAYFARERS_REST and not Quest.passed(stage, Quest.HUSH_KEEPER) and not world.session.tales.has("well")


func _can_send() -> bool:
	var stage: String = world.session.quest.stage
	return Quest.passed(stage, Quest.HUSH_KEEPER) and not Quest.passed(stage, Quest.REEDHARBOR_SOUNDING) and not world.session.tales.has("post")


func targets() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	if epilogue: found.append_array(epilogue.targets())
	if not world.surface: return found
	if world.home:
		found.append_array(doors.targets())
		if world.home.building_id == "briarstead_2" and _can_send():
			found.append({"id": "tale_post", "prompt": "Send Mara a pigeon", "position": world.home.to_global(Vector3(0, 0.2, -3.4))})
		return found
	if _can_answer():
		found.append({"id": "tale_well", "prompt": "Answer with one knock", "position": rings.global_position})
	if _can_send() and world.session.keepsakes.has("loft"):
		var post: Vector2 = Keepsakes.SITES.loft.point + Vector2(0, 1.1)
		found.append({"id": "tale_post", "prompt": "Send Mara a pigeon", "position": world.surface.to_global(world.surface.ground(post))})
	return found


func interact(id: String) -> void:
	if id.begins_with("tale_door"):
		doors.interact(id)
		return
	if id.begins_with("tale_coda"):
		epilogue.interact(id)
		return
	var app: Node = world.app
	match id:
		"tale_well":
			if not _can_answer() or not app.save_tales({"well": true}): return
			app.ambience.knock(1.15)
			app._dialogue("The well", "You knock once. The bucket comes up full of salt water. A single pine needle turns slowly on the surface.")
		"tale_post":
			if not _can_send() or not app.save_tales({"post": true}): return
			app.ambience.bell(1.43)
			app._dialogue("Forest Post", "‘I found Iven. He’s holding a door against the sea.’ The pigeon circles once, then turns for the inn.")
