extends RefCounted
## Temporary effects live under the terrain root so a rebase moves spells
## along with the road. The cue colours stay distinct from amber danger zones.

const Cues := preload("res://src/combat/enemy_attack_cues.gd")
const Art := preload("res://src/world/authored_settlement_art.gd")
const GOLD := Color("ffdc8b")
const FROST := Color("a0ebff")
const MIST := Color("bbacff")
const FINISHES := {"waysteel": Color("f9da93"), "emberbound": Color("ff9663"), "stormbound": Color("85cbff")}


static func dress_weapon(weapon: Node3D, gear: String) -> void:
	for mesh: MeshInstance3D in weapon.find_children("*", "MeshInstance3D", true, false):
		if gear.is_empty():
			mesh.material_overlay = null
			continue
		var tint: Color = FINISHES[gear]
		mesh.material_overlay = Cues.material(Color(tint, 0.43))


static func _root(player: CharacterBody3D) -> Node3D:
	return player.world.surface if player.world.surface != null else player.world


static func shield(player: CharacterBody3D) -> void:
	var plate := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.68
	disc.bottom_radius = 0.60
	disc.height = 0.09
	disc.radial_segments = 8
	plate.mesh = disc
	plate.material_override = Cues.material(Color(GOLD, 0.52))
	plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plate.position = Vector3(-0.20, 0.92, -0.47)
	plate.rotation.x = -PI / 2.0
	player.add_child(plate)
	plate.add_child(Cues.ring(0.73, 0.09, GOLD))
	plate.add_child(Cues.ring(0.23, 0.10, GOLD))
	var impact := plate.create_tween()
	impact.tween_property(plate, "position:z", -1.32, 0.13)
	impact.tween_property(plate, "scale", Vector3.ONE * 0.12, 0.15)
	impact.tween_callback(plate.queue_free)


static func pulse(player: CharacterBody3D, centre: Vector3, radius: float, colour: Color) -> void:
	var rim := Cues.ring(radius, 0.12, Color(colour, 0.85))
	_root(player).add_child(rim)
	rim.global_position = centre + Vector3.UP * 0.16
	rim.scale.y = 0.45
	var tween := rim.create_tween()
	if player.app.settings.get("bob", 1.0) > 0:
		rim.scale = Vector3(0.36, 0.45, 0.36)
		tween.tween_property(rim, "scale", Vector3(1, 0.45, 1), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		tween.tween_interval(0.18)
	tween.tween_property(rim.material_override, "albedo_color:a", 0.0, 0.18)
	tween.tween_callback(rim.queue_free)


static func beam(player: CharacterBody3D, start: Vector3, finish: Vector3, colour: Color, lightning := false) -> void:
	var delta := finish - start
	if delta.length_squared() < 0.01: return
	var group := Node3D.new()
	_root(player).add_child(group)
	group.global_position = start
	var light := Cues.material(colour)
	var last := Vector3.ZERO
	var segments := 7 if lightning else 1
	var normal := delta.normalized().cross(Vector3.UP)
	for i in range(1, segments + 1):
		var point := delta * (float(i) / segments)
		if lightning and i < segments:
			point += normal * (0.22 if i % 2 else -0.22) + Vector3.UP * sin(i * 2.1) * 0.19
		var strip := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		var length := last.distance_to(point)
		mesh.size = Vector3(0.075, 0.075, length + 0.03) if lightning else Vector3(0.21, 0.12, length)
		strip.position = (last + point) * 0.5
		var forward := last.direction_to(point)
		strip.basis = Basis.looking_at(forward, Vector3.RIGHT if absf(forward.y) > 0.99 else Vector3.UP)
		strip.mesh = mesh
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		strip.material_override = light
		group.add_child(strip)
		last = point
	var fade := group.create_tween()
	fade.tween_interval(0.11)
	fade.tween_property(light, "albedo_color", colour.darkened(0.45), 0.10)
	fade.tween_callback(group.queue_free)


static func circle(player: CharacterBody3D, radius: float, colour: Color, follow := false) -> Node3D:
	var rim := Cues.ring(radius, 0.10, Color(colour, 0.8))
	if follow: player.add_child(rim)
	else: _root(player).add_child(rim)
	rim.global_position = player.global_position + Vector3.UP * 0.18
	for i in 6:
		var shard := MeshInstance3D.new()
		var crystal := PrismMesh.new()
		crystal.size = Vector3(0.18, 0.47, 0.16)
		shard.mesh = crystal
		shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shard.material_override = rim.material_override
		shard.position = (Vector3.FORWARD * radius + Vector3.UP * 0.15).rotated(Vector3.UP, i * PI / 3)
		rim.add_child(shard)
	return rim


static func spirit(player: CharacterBody3D, guardian: bool) -> Node3D:
	var parent := _root(player)
	var origin: Vector3 = player.global_position
	var model := "Knight" if guardian else "Mage"
	var actor := Art.resident(parent, parent.to_local(origin), "Hush" + model, model, player.rotation.y + PI)
	actor.scale = Vector3.ONE * (0.80 if guardian else 0.68)
	var tint := FROST if guardian else MIST
	var hand := BoneAttachment3D.new()
	hand.bone_name = "handslot.r"
	actor.get_node("Rig_Medium/Skeleton3D").add_child(hand)
	var weapon: PackedScene = preload("res://assets/kaykit/sword_1handed.gltf") if guardian else preload("res://assets/kaykit/staff.gltf")
	hand.add_child(weapon.instantiate())
	for mesh: MeshInstance3D in actor.find_children("*", "MeshInstance3D", true, false):
		var mat := Cues.material(Color(tint, 0.68))
		var original := mesh.get_active_material(0) as BaseMaterial3D
		if original: mat.albedo_texture = original.albedo_texture
		mat.emission_enabled = true
		mat.emission = tint * 0.28
		mesh.material_override = mat
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	actor.get_node("Routine").active = true
	var halo := Cues.ring(1.02, 0.10, tint)
	actor.add_child(halo)
	halo.position.y = 0.09
	return actor
