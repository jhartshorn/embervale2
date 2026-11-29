extends RefCounted

const BRASS = Color("bc9552")
const INK = Color("776041")
const PAPER = Color("f1d49b")
const LANTERN_LIGHT = Color("a2f0dc")

static func unlit(colour: Color) -> StandardMaterial3D:
	var material = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = colour
	if colour.a < 1.0: material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return material

static func _box(parent: Node3D, position: Vector3, size: Vector3, colour: Color, glow: bool = false) -> MeshInstance3D:
	var mesh = BoxMesh.new()
	mesh.size = size
	var visual = MeshInstance3D.new()
	visual.position = position
	visual.mesh = mesh
	var material = unlit(colour) if glow else StandardMaterial3D.new()
	material.albedo_color = colour
	visual.material_override = material
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(visual)
	return visual

static func _torus(parent: Node3D, position: Vector3, inner: float, outer: float, colour: Color) -> MeshInstance3D:
	var mesh = TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	mesh.rings = 16
	mesh.ring_segments = 6
	var visual = MeshInstance3D.new()
	visual.position = position
	visual.mesh = mesh
	visual.material_override = unlit(colour)
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(visual)
	return visual

static func lantern(parent: Node3D, position: Vector3) -> Node3D:
	var prop = Node3D.new()
	prop.name = "SurveyorLantern"
	prop.position = position
	parent.add_child(prop)
	_box(prop, Vector3(0, 0.07, 0), Vector3(0.55, 0.14, 0.5), BRASS)
	_box(prop, Vector3(0, 0.65, 0), Vector3(0.52, 0.14, 0.47), BRASS)
	_box(prop, Vector3(0, 0.36, 0), Vector3(0.39, 0.48, 0.34), LANTERN_LIGHT, true)
	for x in [-0.21, 0.21]:
		for z in [-0.18, 0.18]:
			_box(prop, Vector3(x, 0.36, z), Vector3(0.065, 0.52, 0.065), BRASS)
	_torus(prop, Vector3(0, 0.81, 0), 0.12, 0.19, BRASS).rotation.x = PI / 2
	return prop

static func build(parent: Node3D, position: Vector3, id: String) -> Node3D:
	if id == "lantern": return lantern(parent, position)
	var prop = Node3D.new()
	prop.name = id.capitalize().replace(" ", "")
	prop.position = position
	parent.add_child(prop)
	match id:
		"ledger":
			_box(prop, Vector3(0, 0.04, 0), Vector3(0.95, 0.08, 0.64), Color("784f42"))
			for side in [-1, 1]:
				var page = _box(prop, Vector3(side * 0.22, 0.13, 0), Vector3(0.43, 0.12, 0.57), PAPER)
				page.rotation.z = side * 0.12
				for line in 3:
					_box(page, Vector3(0, 0.063, -0.14 + line * 0.11), Vector3(0.24, 0.014, 0.03), INK)
		"tally":
			_box(prop, Vector3(0, 0.15, 0), Vector3(0.92, 0.18, 0.45), Color("98734a")).rotation.y = -0.23
			for mark in 4:
				_box(prop, Vector3(-0.23 + mark * 0.13, 0.25, 0), Vector3(0.04, 0.026, 0.22), PAPER).rotation.y = -0.23
		"order":
			_box(prop, Vector3(0, 0.13, 0), Vector3(0.73, 0.13, 0.66), PAPER).rotation.y = 0.28
			_box(prop, Vector3(0, 0.23, 0), Vector3(0.79, 0.075, 0.10), Color("aa5147")).rotation.y = 0.28
			_box(prop, Vector3(0.1, 0.27, 0.02), Vector3(0.18, 0.08, 0.18), Color("a14238")).rotation.y = 0.78
		"mechanism":
			_box(prop, Vector3(0, 0.28, 0), Vector3(0.78, 0.5, 0.65), Color("54746c"))
			_torus(prop, Vector3(0, 0.62, 0), 0.33, 0.48, BRASS)
			for angle in [0.0, PI / 2]:
				_box(prop, Vector3(0, 0.62, 0), Vector3(0.73, 0.07, 0.08), BRASS).rotation.y = angle
		"register":
			_box(prop, Vector3(0, 0.42, 0), Vector3(1.0, 0.83, 0.32), Color("899b83")).rotation.x = -0.24
			for line in 3:
				_box(prop, Vector3(-0.05, 0.34 + line * 0.14, 0.21 - line * 0.034), Vector3(0.68, 0.04, 0.03), PAPER)
	return prop

static func marks(parent: Node3D, position: Vector3) -> Node3D:
	var prop = Node3D.new()
	prop.name = "RevealedSurveyMarks"
	prop.position = position
	parent.add_child(prop)
	_torus(prop, Vector3.ZERO, 0.18, 0.25, LANTERN_LIGHT)
	for side in [-1, 1]:
		_box(prop, Vector3(0, 0, side * 0.35), Vector3(0.07, 0.04, 0.15), LANTERN_LIGHT, true)
		_box(prop, Vector3(side * 0.35, 0, 0), Vector3(0.15, 0.04, 0.07), LANTERN_LIGHT, true)
	return prop

static func focus_marker(parent: Node3D) -> MeshInstance3D:
	var marker = _torus(parent, Vector3.ZERO, 0.85, 0.94, Color(0.97, 0.87, 0.64, 0.85))
	marker.name = "EvidenceFocus"
	marker.hide()
	return marker
