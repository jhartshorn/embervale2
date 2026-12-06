extends RefCounted

# These are the reviewed costumes in the same model-space idle pose. Attach
# each piece to the bone under it so the same rig carries it through combat.
const COSTUMES := {
	"dawn_raider": {"height": 1.62, "reference_height": 2.307949, "armour": Color("402f34"),
		"cloth": Color("742b25"), "trim": Color("bd7643"), "light": Color("ff8f52"), "weapon_scale": 1.0},
	"fane_guardian": {"height": 2.06, "reference_height": 2.635088, "armour": Color("284548"),
		"cloth": Color("283d4e"), "trim": Color("86a59b"), "light": Color("75e8df"), "weapon_scale": 1.22},
	"surface_guardian": {"height": 1.92, "reference_height": 2.692618, "armour": Color("46564b"),
		"cloth": Color("364d3a"), "trim": Color("9ba77c"), "light": Color("b2ef97"), "weapon_scale": 1.05},
}
const REFERENCE_POSE_SECONDS := 0.35


static func dress(model: Node3D, weapon: Node3D, variant: String) -> void:
	var costume: Dictionary = COSTUMES[variant]
	model.get_parent().scale = Vector3.ONE * (float(costume.height) / float(costume.reference_height))
	weapon.scale = Vector3.ONE * float(costume.weapon_scale)
	var animator: AnimationPlayer = model.get_node("AnimationPlayer")
	var rig: Skeleton3D = model.get_node("Rig/Skeleton3D")
	animator.seek(REFERENCE_POSE_SECONDS, true)
	rig.force_update_all_bone_transforms()

	var armour := _material(costume.armour, 0.46)
	var trim := _material(costume.trim, 0.48)
	var glow := _material(costume.light, 0.0, 0.55)
	var cloak := _material(costume.cloth)
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var part_name := String(part.name).to_lower()
		if part_name.ends_with("eyes"):
			part.material_override = glow
		elif part_name.ends_with("cape") or part_name.ends_with("cloak"):
			part.material_override = cloak
		elif part_name.ends_with("hood") or part_name.ends_with("helmet"):
			part.material_override = armour

	var head := _mount(model, rig, "head", "HeadOrnaments")
	match variant:
		"dawn_raider":
			_raider(model, rig, head, armour, trim, glow)
		"fane_guardian":
			_fane(model, rig, head, armour, trim, glow)
		"surface_guardian":
			_surface(model, rig, head, armour, trim, glow)
	animator.seek(0.0, true)


static func _mount(model: Node3D, rig: Skeleton3D, bone: String, label: String) -> Node3D:
	var attachment := BoneAttachment3D.new()
	attachment.bone_name = bone
	rig.add_child(attachment)
	var in_model := model.global_transform.affine_inverse() * rig.global_transform
	var reference := in_model * rig.get_bone_global_pose(rig.find_bone(bone))
	var ornaments := Node3D.new()
	ornaments.name = label
	ornaments.transform = reference.affine_inverse()
	attachment.add_child(ornaments)
	return ornaments


static func _raider(model: Node3D, rig: Skeleton3D, head: Node3D, armour: Material, trim: Material, glow: Material) -> void:
	_gem(head, Vector3(0, 1.96, 0.47), Vector3(0.14, 0.23, 0.09), trim).rotation_degrees.z = 7.0
	_gem(head, Vector3(0, 1.97, 0.51), Vector3(0.055, 0.10, 0.035), glow)
	var shoulder := _mount(model, rig, "upperarm.l", "RaiderShoulder")
	for index in range(3):
		var offset := Vector3(0.49 + 0.085 * index, 1.18 - 0.09 * index, 0.05)
		var size := Vector3(0.30 - 0.035 * index, 0.22, 0.39)
		_gem(shoulder, offset, size, armour).rotation_degrees.z = -20.0 + 10.0 * index
	var mark := BoxMesh.new()
	mark.size = Vector3(0.05, 0.15, 0.03)
	_piece(shoulder, mark, Vector3(0.48, 1.29, 0.29), glow).rotation_degrees.z = -25.0


static func _fane(model: Node3D, rig: Skeleton3D, head: Node3D, armour: Material, trim: Material, glow: Material) -> void:
	for side: float in [-1.0, 1.0]:
		var bone := "upperarm.l" if side > 0.0 else "upperarm.r"
		var shoulder := _mount(model, rig, bone, "TempleShoulder")
		_gem(shoulder, Vector3(side * 0.51, 1.13, 0.05), Vector3(0.45, 0.37, 0.52), armour).rotation_degrees.z = -side * 22.0
		_gem(shoulder, Vector3(side * 0.62, 1.26, 0.12), Vector3(0.26, 0.15, 0.47), trim)
		_spike(head, Vector3(side * 0.47, 1.91, 0.03), Vector3(side * 0.88, 2.37, -0.10), 0.11, trim)
		_spike(head, Vector3(side * 0.66, 2.29, -0.05), Vector3(side * 0.82, 2.59, 0.02), 0.075, trim)
	var helm_line := BoxMesh.new()
	helm_line.size = Vector3(0.51, 0.046, 0.055)
	_piece(head, helm_line, Vector3(0, 1.76, 0.50), glow)


static func _surface(model: Node3D, rig: Skeleton3D, head: Node3D, armour: Material, trim: Material, glow: Material) -> void:
	var mount := _mount(model, rig, "lowerarm.l", "ShieldArm")
	var shield := Node3D.new()
	shield.name = "RoadWatchShield"
	shield.position = Vector3(0.54, 0.83, 0.33)
	shield.rotation_degrees = Vector3(0.0, -14, -11)
	mount.add_child(shield)
	var outline := PackedVector2Array([Vector2(-0.43, 0.53), Vector2(0.43, 0.53), Vector2(0.40, -0.14),
		Vector2(0.23, -0.49), Vector2(0, -0.66), Vector2(-0.23, -0.49), Vector2(-0.40, -0.14)])
	shield.add_child(_shield_plate(outline, trim))
	var inset := PackedVector2Array()
	for point: Vector2 in outline: inset.append(point * 0.88)
	var face := _shield_plate(inset, armour)
	face.position.z = 0.041
	shield.add_child(face)
	_gem(shield, Vector3(0, 0.026, 0.12), Vector3(0.32, 0.43, 0.16), trim)
	_gem(shield, Vector3(0, 0.026, 0.22), Vector3(0.15, 0.22, 0.10), glow)
	_spike(head, Vector3(0, 1.99, -0.02), Vector3(0, 2.55, -0.22), 0.13, trim)
	_spike(head, Vector3(0, 2.22, -0.18), Vector3(0, 2.61, -0.55), 0.12, armour)


static func _shield_plate(outline: PackedVector2Array, material: Material) -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1, outline.size() - 1):
		for point: Vector2 in [outline[0], outline[i], outline[i + 1]]:
			surface.add_vertex(Vector3(point.x, point.y, 0.04))
		for point: Vector2 in [outline[i + 1], outline[i], outline[0]]:
			surface.add_vertex(Vector3(point.x, point.y, -0.04))
	for i in outline.size():
		var point := outline[i]
		var next := outline[(i + 1) % outline.size()]
		var front := Vector3(point.x, point.y, 0.04)
		var back := Vector3(point.x, point.y, -0.04)
		var front_next := Vector3(next.x, next.y, 0.04)
		var back_next := Vector3(next.x, next.y, -0.04)
		for vertex: Vector3 in [front, back, front_next, front_next, back, back_next]:
			surface.add_vertex(vertex)
	surface.generate_normals()
	var plate := MeshInstance3D.new()
	plate.mesh = surface.commit()
	plate.material_override = material
	return plate


static func _material(colour: Color, metallic := 0.0, emission := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.metallic = metallic
	material.roughness = 0.69
	if emission > 0.0:
		material.emission_enabled = true
		material.emission = colour
		material.emission_energy_multiplier = emission
	return material


static func _piece(parent: Node3D, mesh: Mesh, position: Vector3, material: Material) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.position = position
	piece.material_override = material
	parent.add_child(piece)
	return piece


static func _gem(parent: Node3D, position: Vector3, dimensions: Vector3, material: Material) -> MeshInstance3D:
	var shape := SphereMesh.new()
	shape.radius = 0.5
	shape.height = 1.0
	shape.radial_segments = 5
	shape.rings = 2
	var gem := _piece(parent, shape, position, material)
	gem.scale = dimensions
	return gem


static func _spike(parent: Node3D, start: Vector3, finish: Vector3, radius: float, material: Material) -> void:
	var shape := CylinderMesh.new()
	shape.bottom_radius = radius
	shape.top_radius = radius * 0.16
	shape.height = start.distance_to(finish)
	shape.radial_segments = 6
	shape.rings = 0
	var spike := _piece(parent, shape, (start + finish) * 0.5, material)
	spike.quaternion = Quaternion(Vector3.UP, (finish - start).normalized())
