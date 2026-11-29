extends Node3D

# Residents are visual, nonblocking actors owned by their settlement's chunk.
# Their homes and time-based routes use the stable seed and settlement anchor.
const Generator = preload("res://src/world/generator.gd")
const MODELS = ["Ranger", "Rogue", "Barbarian", "Mage"]
const TITLES = ["Traveller", "Villager", "Merchant"]
const GREETINGS = [
	"The road runs east and west through the valley.",
	"The inn is open to travellers.",
	"The weather changes quickly along these roads.",
]

static var animation_library: AnimationLibrary
static var model_scenes: Dictionary = {}

var terrain: Node3D
var home = Vector3.ZERO
var phase = 0.0
var actor_id = ""
var model_name = ""
var actor_title = ""
var greeting = ""
var animator: AnimationPlayer
var previous_position = Vector3.ZERO

# Call once for each settlement in the chunk containing its town centre and
# world z=0. Coordinates passed to this method are in the current origin frame.
static func build(terrain_owner: Node3D, chunk: Node3D, local_town_x: float, global_town_x: int) -> void:
	for index in 3:
		var npc = load("res://src/world/campaign_npcs.gd").new()
		var stable_id = "settlement/%d/resident/%d" % [global_town_x, index]
		var choice = Generator.draw(terrain_owner.seed, "campaign", stable_id)
		npc.terrain = terrain_owner
		npc.actor_id = stable_id
		npc.model_name = MODELS[choice % MODELS.size()]
		npc.actor_title = TITLES[index]
		npc.greeting = GREETINGS[index]
		npc.phase = float((choice >> 8) % 6284) / 1000.0
		var local_z = 16.0 + float(index) * 2.0 - float(terrain_owner.origin_chunk_z) * terrain_owner.CHUNK_SIZE
		npc.home = Vector3(local_town_x + (index - 1) * 10.0, 0.0, local_z)
		chunk.add_child(npc)

static func _library() -> AnimationLibrary:
	if animation_library != null: return animation_library
	animation_library = AnimationLibrary.new()
	for spec in [["General", "Idle_A"], ["MovementBasic", "Walking_A"]]:
		var scene: Node = load("res://assets/kaykit/Rig_Medium_%s.glb" % spec[0]).instantiate()
		var clip: Animation = scene.get_node("AnimationPlayer").get_animation(spec[1]).duplicate(true)
		for track in range(clip.get_track_count() - 1, -1, -1):
			if not str(clip.track_get_path(track)).begins_with("Rig_Medium/Skeleton3D:"):
				clip.remove_track(track)
		clip.loop_mode = Animation.LOOP_LINEAR
		animation_library.add_animation(spec[1], clip)
		scene.free()
	return animation_library

func _ready() -> void:
	name = "CampaignResident"
	add_to_group("campaign_npc")
	set_meta("npc_id", actor_id)
	position = home
	var visual = Node3D.new()
	visual.name = "NpcVisual"
	visual.scale = Vector3.ONE * 0.68
	# Character assets face in the opposite direction to movement yaw.
	visual.rotation.y = PI
	add_child(visual)
	if not model_scenes.has(model_name):
		model_scenes[model_name] = load("res://assets/kaykit/%s.glb" % model_name)
	var model: Node3D = model_scenes[model_name].instantiate()
	visual.add_child(model)
	animator = AnimationPlayer.new()
	model.add_child(animator)
	animator.add_animation_library("", _library())
	animator.play("Walking_A")
	var area = Area3D.new()
	area.name = "Interaction"
	area.collision_layer = 8
	area.collision_mask = 0
	area.position = Vector3.UP
	area.set_meta("interaction", {"id": actor_id, "title": actor_title, "kind": "npc", "message": greeting})
	var collider = CollisionShape3D.new()
	var sphere = SphereShape3D.new()
	sphere.radius = 0.85
	collider.shape = sphere
	area.add_child(collider)
	add_child(area)
	previous_position = position
	_update_position()

func _update_position() -> void:
	if not is_instance_valid(terrain): return
	var world = terrain.get_parent()
	if not is_instance_valid(world) or world.session == null: return
	# Small lateral paths remain in the open square and clear all house doors.
	# Time is the persisted simulation clock, so unload/reload or a rebase
	# recreates the same pose instead of changing the resident's schedule.
	var clock = float(world.session.data.tick) / 60.0
	var angle = clock * 0.24 + phase
	var x = home.x + sin(angle) * 2.0
	position = Vector3(x, terrain.height_at(x, home.z), home.z)
	var horizontal = position.x - previous_position.x
	if absf(horizontal) > 0.0001:
		rotation.y = -PI / 2.0 if horizontal > 0 else PI / 2.0
		if animator.current_animation != "Walking_A": animator.play("Walking_A", 0.1)
	elif animator.current_animation != "Idle_A":
		animator.play("Idle_A", 0.1)
	previous_position = position

func _physics_process(_delta: float) -> void:
	_update_position()
