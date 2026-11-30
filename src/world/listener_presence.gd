extends Node3D

const RELAY_OFFSET = Vector3(4.4, 0, -1.4)
const CLOAK_BASE = Color("594765")
const CLOAK_EDGE = Color("bba4cf")
const HOOD_INTERIOR = Color("30273e")
const PALE_LIGHT = Color("e2d6ef")
const SECTIONS = 10

var figure: Node3D
var phase := 0.0
var motion := 1.0:
	set(value):
		motion = clampf(value, 0.0, 1.0)
		if not is_instance_valid(figure): return
		set_process(motion > 0.0)
		_apply_motion()


func _ready() -> void:
	name = "ListenerPresence"
	figure = Node3D.new()
	add_child(figure)
	_add_cloak()
	_add_hood()
	_add_trailing_edges()
	set_process(motion > 0.0)


func _process(delta: float) -> void:
	phase = fposmod(phase + delta * 1.15, TAU)
	_apply_motion()


func _apply_motion() -> void:
	figure.position.y = sin(phase) * 0.11 * motion
	figure.rotation.y = sin(phase) * 0.065 * motion


func _add_cloak() -> void:
	# Each ring specifies height and two radii. The open hem breaks into
	# points while the narrow shoulders and hood give it a human silhouette.
	var rings: Array[Vector3] = [
		Vector3(0.41, 0.09, 0.09), Vector3(0.78, 0.40, 0.21),
		Vector3(1.30, 0.46, 0.25), Vector3(1.93, 0.56, 0.28),
		Vector3(2.17, 0.39, 0.27), Vector3(2.41, 0.30, 0.23),
		Vector3(2.64, 0.25, 0.20), Vector3(2.80, 0.01, 0.015),
	]
	var vertices := PackedVector3Array()
	var colours := PackedColorArray()
	var indices := PackedInt32Array()
	for ring in rings.size():
		var profile := rings[ring]
		for segment in SECTIONS:
			var angle := TAU * float(segment) / SECTIONS
			var fold := cos(angle)
			var height := profile.x + (0.12 * sin(angle * 3.0) if ring < 2 else 0.0)
			var drift := -0.15 * (1.0 - float(ring) / (rings.size() - 1))
			vertices.append(Vector3(fold * profile.y + drift, height, sin(angle) * profile.z))
			var light := 0.19 + absf(fold) * 0.54 + float(ring) * 0.027
			colours.append(CLOAK_BASE.lerp(CLOAK_EDGE, light))
			if ring == 0: continue
			var next := (segment + 1) % SECTIONS
			var lower := (ring - 1) * SECTIONS
			var upper := ring * SECTIONS
			indices.append_array(PackedInt32Array([lower + segment, lower + next, upper + segment,
				upper + segment, lower + next, upper + next]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := _unlit(Color.WHITE)
	material.vertex_color_use_as_albedo = true
	_add_piece(mesh, Vector3.ZERO, material)


func _add_hood() -> void:
	var recess := SphereMesh.new()
	recess.radius = 0.17
	recess.height = 0.48
	recess.radial_segments = 12
	recess.rings = 6
	var interior := _add_piece(recess, Vector3(0, 2.43, 0.208), _unlit(HOOD_INTERIOR))
	interior.scale.z = 0.27
	var line := BoxMesh.new()
	line.size = Vector3(0.20, 0.025, 0.025)
	var glimmer := _add_piece(line, Vector3(0.014, 2.47, 0.258), _unlit(PALE_LIGHT))
	glimmer.rotation.z = 0.06


func _add_trailing_edges() -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([
		Vector3(-0.37, 1.74, 0.12), Vector3(-0.57, 0.54, 0.12), Vector3(-0.72, 0.92, 0.10),
		Vector3(0.40, 1.51, 0.11), Vector3(0.62, 0.50, -0.02), Vector3(0.62, 0.96, 0.10),
	])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_add_piece(mesh, Vector3.ZERO, _unlit(Color(0.77, 0.66, 0.86, 0.36)))


func _unlit(colour: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = colour
	if colour.a < 1.0: material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return material


func _add_piece(mesh: Mesh, point: Vector3, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.position = point
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	figure.add_child(node)
	return node
