extends SceneTree

const Site = preload("res://src/world/thornrest_relief_site.gd")
const Story = preload("res://src/game/campaign_story.gd")


class TestWorld extends Node3D:
	var player := Node3D.new()
	var session := {"data": {}}
	var spawn_checked := true
	var app: Node
	var terrain: Node
	var settings := {"bob": 0.0}
	var audio: Node
	var autosave_pending := false
	var active := true
	var message := ""

	func _ready() -> void:
		app = self
		terrain = self
		add_child(player)

	func height_at(_x: float, _z: float) -> float: return 1.5
	func playing() -> bool: return active
	func toast(text: String, _success := false) -> void: message = text


var world := TestWorld.new()
var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	run.call_deferred()


func check(passed: bool, description: String) -> void:
	checks += 1
	if not passed: failures.append(description)


func mount(record: Dictionary) -> Node3D:
	world.session.data.thornrest_work = record
	world.autosave_pending = false
	var site := Site.new()
	site.world = world
	site.position = Vector3(88, 1.5, 124)
	world.add_child(site)
	site.set_physics_process(false)
	world.player.position = site.position
	return site


func check_shelter(site: Node3D) -> void:
	var batches := site.get_children().filter(func(child): return child is MeshInstance3D and child.visible)
	check(not batches.is_empty() and batches.size() <= 14, "the shelter and wagon share a small set of material batches")
	check(site.find_children("*", "CollisionObject3D", true, false) == [site.completion],
		"the camp leaves the route and focus clear except for the completion marker")


func advance(site: Node3D, frames: int = 300) -> void:
	for frame in frames: site._physics_process(1.0 / 60.0)


func test_cracks(east_first: bool) -> void:
	var site := mount({"plan": "anchor", "outcome": ""})
	world.player.position = site.position + Site.finish_offset("anchor")
	advance(site)
	check(not site.ready_to_finish() and site.progress < 0.2, "waiting at the destination never repairs the crossing")
	world.player.position = site.position
	check(site.raise_lantern() and site.mended == 0 and not world.message.is_empty(), "distant lantern explains range")
	var west := Vector3(5.2, 0, 0.4)
	var east := Vector3(10.6, 0, 1.8)
	world.player.position = site.position + (east if east_first else west)
	check(site.guidance().get("input") == "lantern", "prompts at an open crack")
	check(site.raise_lantern() and site.mended == (2 if east_first else 1) and world.autosave_pending,
		"either branch accepts the first repair")
	advance(site)
	check(not site.ready_to_finish() and (site.progress < 0.2 if east_first else site.progress > 0.6),
		"the crew stop at the nearest remaining crack")
	var position: Vector3 = site.guidance().position
	var saved: Dictionary = world.session.data.thornrest_work.duplicate()
	check(Story.valid_thornrest(saved, {"nessa_fort": "nessa"}), "the partial repair is a valid checkpoint")
	site.free()
	site = mount(saved)
	check(site.progress == saved.progress and site.mended == saved.mended, "streaming preserves partial repairs and crew position")
	world.player.position = position
	check(site.guidance().get("input") == "lantern" and site.raise_lantern(), "following the guide reaches the remaining crack")
	check(site.mended == 3 and not site.ready_to_finish(), "the last repair still leaves a physical crossing")
	advance(site)
	check(site.ready_to_finish() and site.guidance().is_empty(), "completion gives control back to the physical marker")
	site.free()


func run() -> void:
	root.add_child(world)
	test_cracks(false)
	test_cracks(true)
	var site := mount({"plan": "anchor", "outcome": ""})
	check_shelter(site)
	world.player.position = site.position + Vector3(8, 0, 6)
	check(site.guidance().action.contains("both") and site.raise_lantern() and site.mended == 3,
		"one burst where the cracks meet repairs both")
	world.active = false
	advance(site)
	check(site.progress == 0.0, "the crew pause with the game")
	world.active = true
	advance(site)
	check(site.ready_to_finish() and not site.raise_lantern(), "the shortcut still lets the crew cross")
	check(not site._pulse.visible, "with motion off no lantern ring remains over the repaired road")
	world.session.data.thornrest_work.outcome = "completed"
	site.refresh()
	check(Story.valid_thornrest(world.session.data.thornrest_work, {"thornrest": "anchor"}),
		"the complete crossing is a valid checkpoint")
	check(not site.ready_to_finish() and site.guidance().is_empty(), "completed work cannot be claimed twice")
	site.free()
	site = mount({"plan": "refuge", "outcome": ""})
	check_shelter(site)
	check(site.crew.get_child_count() == 3 and not site.raise_lantern(), "the family is visible and walks without the lantern")
	world.player.position = site.position + Site.finish_offset("refuge")
	advance(site)
	check(site.guidance().position == site.crew.global_position and site.progress == 0,
		"outrunning the families points back to them")
	for x: float in [6.0, 10.0, 14.0, 17.0]:
		world.player.position = site.position + Vector3(x, 0, 1)
		advance(site, 100)
	check(site.ready_to_finish() and world.session.data.thornrest_work.progress == 1.0, "regrouping gets everyone inside")
	check(Story.valid_thornrest(world.session.data.thornrest_work, {}), "the escort can be saved before confirmation")
	check(not Story.valid_thornrest({"plan": "refuge", "outcome": "", "mended": 1}, {})
		and not Story.valid_thornrest({"plan": "anchor", "outcome": "", "mended": 4}, {})
		and not Story.valid_thornrest({"plan": "anchor", "outcome": "", "progress": 1.5}, {}),
		"checkpoints reject mismatched repair and out-of-range progress")
	world.free()
	print("THORNREST_SITE_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
