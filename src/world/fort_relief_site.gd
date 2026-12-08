extends Node3D

const Relief = preload("res://src/game/fort_relief.gd")
const Route = preload("res://src/world/campaign_route.gd")
const NPCs = preload("res://src/world/campaign_npcs.gd")
const Enemies = preload("res://src/world/campaign_enemies.gd")
const RAIDER_IDS = Relief.GATE_RAIDERS
const CREW_MODELS = [
	preload("res://assets/kaykit/Ranger.glb"),
	preload("res://assets/kaykit/Barbarian.glb"),
]
const DEPARTURE := -0.6
const ARRIVAL := -20.5

var world: Node3D
var raiders: Array[Node3D] = []
var landing_source_retained := false
var crew := Node3D.new()
var label: Label3D
var last_plan := ""
var progress := 0.0
var crew_animations: Array[AnimationPlayer] = []


func _ready() -> void:
	name = "NessaRelief"
	var tower := Route.position(world.session.manifest.route, Relief.WATCHTOWER)
	var gate := Route.position(world.session.manifest.route, Relief.GATE)
	var post := tower - gate
	world.terrain._add_waypost(self, post, "WATCHTOWER REFUGE")
	var area := Area3D.new()
	area.position = post + Vector3.UP
	area.collision_layer = 8
	area.collision_mask = 0
	area.monitoring = false
	area.set_meta("interaction", {"kind": "fort_relief", "id": Relief.WATCHTOWER, "prompt": "Check the watchtower refuge"})
	var volume := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.8
	volume.shape = sphere
	area.add_child(volume)
	add_child(area)
	add_child(crew)
	for model: PackedScene in CREW_MODELS:
		var carrier: Node3D = model.instantiate()
		carrier.scale = Vector3.ONE * 0.67
		crew.add_child(carrier)
		var animator := AnimationPlayer.new()
		carrier.add_child(animator)
		animator.add_animation_library("", NPCs._library())
		animator.play("Idle_A")
		crew_animations.append(animator)
	label = Label3D.new()
	label.position.y = 2.25
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 27
	label.pixel_size = 0.009
	label.outline_size = 9
	label.modulate = Color("f4e4b8")
	crew.add_child(label)
	refresh()


func refresh() -> void:
	var record: Dictionary = world.session.data.get("fort_relief", {})
	var plan: String = record.get("plan", "")
	var fighting: bool = plan == "defend" and not record.task and not Relief.finished(record)
	if fighting and last_plan != "defend":
		for index in RAIDER_IDS.size():
			var id: String = RAIDER_IDS[index]
			if world.session.data.kills.has(id): continue
			var enemy := Enemies.CampaignEnemy.new()
			enemy.world = world
			enemy.id = id
			enemy.kind = "ogre" if index == 1 else "skirmisher"
			if index == 1: enemy.visual_variant = "gate_ogre"
			enemy.position = position + Vector3(-1.5 + index * 3.0, 0.15, 12.0 + index * 3.0)
			world.add_child(enemy)
			world.enemies.append(enemy)
			raiders.append(enemy)
	elif not fighting:
		_remove_raiders()
	var effects := Relief.effects(record)
	crew.visible = (plan == "escort" and not Relief.finished(record)) or effects.relief_crews == "fort_refuge"
	if crew.visible:
		progress = 1.0 if record.task else float(record.get("escort_progress", 0.0))
		label.text = "RELIEF CREWS AT REFUGE" if progress >= 1.0 else "RELIEF CREWS · STAY CLOSE"
	elif effects.gate_watch == "holding":
		crew.visible = true
		label.text = "NESSA’S GATE WATCH"
		progress = 0.0
	last_plan = plan
	_place_crew()


func task_ready(record: Dictionary) -> bool:
	if record.get("plan") == "defend":
		return RAIDER_IDS.all(func(id): return world.session.data.kills.has(id))
	if record.get("plan") == "escort": return progress >= 1.0
	return false


func _physics_process(delta: float) -> void:
	if not is_instance_valid(world.player) or not world.app.playing(): return
	var record: Dictionary = world.session.data.get("fort_relief", {})
	if record.get("plan") != "escort" or Relief.finished(record) or progress >= 1.0: return
	var player: Vector3 = world.player.position - position
	var near := Vector2(player.x, player.z - crew.position.z).length() <= 8.0
	var at_refuge := player.z <= ARRIVAL + 2.5
	var moving := near and (player.z < crew.position.z - 1.0 or at_refuge)
	for animator in crew_animations:
		var clip := "Walking_A" if moving else "Idle_A"
		if animator.current_animation != clip: animator.play(clip, 0.15)
	if moving:
		var previous := progress
		progress = minf(1.0, progress + delta * 0.24)
		record.escort_progress = progress
		if floori(previous * 4.0) != floori(progress * 4.0):
			world.app.autosave_pending = true
		_place_crew()
		if progress >= 1.0:
			label.text = "RELIEF CREWS AT REFUGE"
			for animator in crew_animations: animator.play("Idle_A", 0.15)


func _place_crew() -> void:
	crew.position.z = lerpf(DEPARTURE, ARRIVAL, progress)
	for index in CREW_MODELS.size():
		var carrier: Node3D = crew.get_child(index)
		carrier.position = Vector3(-0.98 + index * 1.96, 0, -index * 0.52)
		carrier.rotation.y = PI


func _remove_raiders() -> void:
	for actor in raiders:
		if not is_instance_valid(actor): continue
		world.enemies.erase(actor)
		actor.set_physics_process(false)
		actor.queue_free()
	raiders.clear()


func _exit_tree() -> void:
	if not landing_source_retained: _remove_raiders()
