extends Node3D

# A primed relay can always be tried again. Only turning the wheel saves the rescue.
signal delivered

const Listener = preload("res://src/world/listener_presence.gd")
const Relief = preload("res://src/game/fort_relief.gd")
const CATCH_RADIUS := 1.85
const SNARE := Vector3(-1.65, 0, 0.52)
const SNARE_RADIUS := 1.55
const LIGHT_RANGE := 3.35
const WHEEL_REACH := 2.8
const PULL_SECONDS := 3.0

var world: Node3D
var flame: Node3D
var wheel: Node3D
var tether: MeshInstance3D
var thorns := Node3D.new()
var ally := ""
var carrying := false
var at_wheel := false
var pull := 0.0
var resting_point: Vector3
var source: Vector3


func start(campaign_world: Node3D, fire: Node3D, handle: Node3D) -> void:
	name = "ListenerDraw"
	world = campaign_world
	flame = fire
	wheel = handle
	var work: Dictionary = world.session.data.get("thornrest_work", {})
	if work.get("plan") == "anchor" and work.get("outcome") == "completed":
		ally = "Thornrest’s crew"
	elif Relief.effects(world.session.data.get("fort_relief", {})).support == "fort_watch":
		ally = "Nessa’s watch"
	source = _ground(Listener.RELAY_OFFSET) + Vector3.UP * 1.96
	resting_point = _ground(Listener.RELAY_OFFSET + Vector3(-1.08, 0, 0.86)) + Vector3.UP * 1.36
	tether = _mesh(self, BoxMesh.new(), _glow(Color("db8aff")))
	_build_snare()
	_pull_flame(0.0)


func _ground(offset: Vector3) -> Vector3:
	var at := to_global(offset)
	at.y = world.terrain.height_at(at.x, at.z)
	return to_local(at)


func _physics_process(delta: float) -> void:
	if not world.spawn_checked or not world.app.playing(): return
	if not carrying:
		if pull < 1.0: _pull_flame(delta)
		return
	var feet := to_local(world.player.global_position)
	if _distance(feet, Vector3.ZERO) > 15.0:
		_lose_fire("The Dawnfire slipped away. Catch it again by the relay.")
	elif _snared() and _distance(feet, SNARE) < SNARE_RADIUS:
		_lose_fire("The thorns took the fire. Catch it again, then go around or use your lantern.")
	elif _distance(feet, wheel.position) <= WHEEL_REACH:
		at_wheel = true
		set_physics_process(false)
		thorns.hide()
		flame.position = wheel.position + Vector3.UP * 1.69
		delivered.emit()
		_feedback("The Dawnfire caught! Turn the wheel.", 880.0)
	else:
		flame.position = feet + Vector3.UP * 2.16


func _pull_flame(delta: float) -> void:
	var motion := clampf(float(world.app.settings.get("bob", 1.0)), 0.0, 1.0)
	pull = minf(1.0, pull + delta / PULL_SECONDS) if motion > 0.0 else 1.0
	flame.position = (Vector3.UP * 1.43).lerp(resting_point, smoothstep(0.0, 1.0, pull))
	flame.position.y += sin(pull * PI) * 0.8 * motion
	tether.position = (source + flame.position) * 0.5
	tether.scale = Vector3(0.075, 0.075, source.distance_to(flame.position))
	tether.look_at(to_global(source))


func _lose_fire(message: String) -> void:
	carrying = false
	tether.show()
	thorns.hide()
	pull = 1.0
	_pull_flame(0.0)
	_feedback(message, 165.0)


func _snared() -> bool:
	return ally.is_empty() and thorns.visible


func raise_lantern() -> bool:
	if at_wheel: return false
	var feet := to_local(world.player.global_position)
	if _distance(feet, Vector3.ZERO) > 15.0: return false
	if not carrying:
		if _distance(feet, flame.position) > CATCH_RADIUS:
			_feedback("Step closer to the flame, then raise your lantern.", 220.0)
			return true
		carrying = true
		tether.hide()
		thorns.show()
		if not ally.is_empty():
			_feedback(ally + " pinned the thorns. Carry the fire straight to the wheel!", 660.0)
		elif _distance(feet, SNARE) <= SNARE_RADIUS + 0.5:
			# An early interception can light the snare before it rises underfoot.
			thorns.hide()
			_feedback("Your flash broke the thorns! Carry the fire to the wheel.", 740.0)
		else:
			_feedback("Carry the fire around the thorns or break them with your lantern.", 660.0)
	elif _snared() and _distance(feet, SNARE) <= LIGHT_RANGE:
		thorns.hide()
		_feedback("The thorns broke. Take the fire to the wheel.", 740.0)
	elif _snared():
		_feedback("Move closer to light the thorns, or walk around.", 330.0)
	else:
		_feedback("Carry the fire to the wheel.", 440.0)
	return true


func guidance() -> Dictionary:
	if at_wheel: return {}
	var feet := to_local(world.player.global_position)
	if not carrying:
		if _distance(feet, flame.position) <= CATCH_RADIUS:
			return {"position": flame.global_position, "name": "Dawnfire", "action": "Catch the fire", "input": "lantern"}
		return {"position": flame.global_position, "name": "Dawnfire", "action": "Get close to the stolen flame"}
	if _snared():
		var near := _distance(feet, SNARE) <= LIGHT_RANGE
		var closest := Geometry2D.get_closest_point_to_segment(_xz(SNARE), _xz(feet), _xz(wheel.position))
		if closest.distance_to(_xz(SNARE)) < SNARE_RADIUS + 0.25:
			# Route around the nearer flank. A second lantern flash clears a direct path.
			var side := 1.0 if feet.z >= SNARE.z else -1.0
			var detour := _ground(SNARE + Vector3.BACK * side * 3.55)
			var mark := {"position": to_global(detour), "name": "Thorns", "action": "Carry the fire around the thorns"}
			if near:
				mark.action = "Light the thorns or go around"
				mark.input = "lantern"
			return mark
	return {"position": wheel.global_position, "name": "Release wheel", "action": "Carry the fire to the wheel"}


func _feedback(message: String, pitch: float) -> void:
	world.app.toast(message)
	if world.app.audio != null: world.app.audio.tone(pitch, 0.28, 0.28)


static func _xz(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)


static func _distance(a: Vector3, b: Vector3) -> float:
	return _xz(a).distance_to(_xz(b))


func _build_snare() -> void:
	add_child(thorns)
	thorns.hide()
	thorns.position = _ground(SNARE)
	var blocked := not ally.is_empty()
	var glow := _glow(Color("72e4c7") if blocked else Color("d87cf6"))
	var rim := TorusMesh.new()
	rim.inner_radius = SNARE_RADIUS - 0.08
	rim.outer_radius = SNARE_RADIUS + 0.04
	rim.rings = 24
	rim.ring_segments = 6
	_mesh(thorns, rim, glow).position.y = 0.10
	var thorn := CylinderMesh.new()
	thorn.radial_segments = 5
	thorn.rings = 1
	thorn.top_radius = 0.0
	thorn.bottom_radius = 0.15
	thorn.height = 1.0
	for i in 12:
		var direction := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 12.0)
		var spike := _mesh(thorns, thorn, glow)
		spike.scale.y = 0.14 if blocked else (0.90 if i % 2 == 0 else 0.56)
		spike.position = direction * SNARE_RADIUS + Vector3.UP * spike.scale.y * 0.42
		spike.rotation = Vector3(0.0, TAU * i / 12.0, 0.48)
	if blocked:
		var brace := BoxMesh.new()
		brace.size = Vector3(SNARE_RADIUS * 2.15, 0.08, 0.13)
		for side in [-1.0, 1.0]:
			var bar := _mesh(thorns, brace, glow)
			bar.position.y = 0.11
			bar.rotation.y = side * PI / 4.0


static func _glow(colour: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.emission_enabled = true
	material.emission = colour
	material.emission_energy_multiplier = 0.72
	return material


static func _mesh(parent: Node3D, mesh: Mesh, material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part
