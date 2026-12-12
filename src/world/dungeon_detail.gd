extends RefCounted
## Repeated small pieces share one draw per shape and finish. All dressing
## hangs off the room, with movement and collision owned by the floor plan.

const GLOW := preload("res://src/world/dungeon_glow.gdshader")
const INK := Color("26333f")
const COPPER := Color("bd7846")
const GOLD := Color("f1be68")
const JADE := Color("438383")
const MOON := Color("79fff1")
const FLAME := Color("ffbf66")
const BONE := Color("deceae")

var veil := ShaderMaterial.new()
var _parent: Node3D
var _shapes := {}
var _instances := {}
var _shine := ShaderMaterial.new()
var _shade := SurfaceTool.new()
var _has_edges := false


func _init(parent: Node3D) -> void:
	_parent = parent
	var drum := CylinderMesh.new()
	drum.radial_segments = 12
	drum.rings = 0
	drum.height = 1.0
	var ring := TorusMesh.new()
	ring.inner_radius = 0.45
	ring.outer_radius = 0.5
	ring.rings = 36
	ring.ring_segments = 6
	var gem := SphereMesh.new()
	gem.radial_segments = 6
	gem.rings = 2
	gem.height = 1.0
	_shapes = {"box": BoxMesh.new(), "drum": drum, "ring": ring, "glass": gem, "glow": QuadMesh.new()}
	_shine.shader = GLOW
	veil.shader = preload("res://src/world/dungeon_veil.gdshader")
	_shade.begin(Mesh.PRIMITIVE_TRIANGLES)


func set_motion(enabled: bool) -> void:
	_shine.set_shader_parameter("motion", 1.0 if enabled else 0.0)
	veil.set_shader_parameter("motion", float(enabled))


func finish(enabled: bool) -> void:
	set_motion(enabled)
	for kind: String in _instances:
		var placements: Array = _instances[kind]
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_colors = true
		batch.use_custom_data = kind == "glow"
		batch.mesh = _shapes[kind]
		batch.instance_count = placements.size()
		for i in placements.size():
			batch.set_instance_transform(i, placements[i][0])
			batch.set_instance_color(i, placements[i][1])
			if kind == "glow":
				batch.set_instance_custom_data(i, Color(fposmod(i * 2.43, TAU), placements[i][2], 0))
		var group := MultiMeshInstance3D.new()
		group.name = "Interior" + kind.capitalize()
		group.multimesh = batch
		if kind == "glow":
			group.material_override = _shine
			group.extra_cull_margin = 0.6
		else:
			var surface := StandardMaterial3D.new()
			surface.vertex_color_use_as_albedo = true
			surface.vertex_color_is_srgb = true
			if kind == "glass": surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			group.material_override = surface
		if kind in ["glass", "glow", "ring"]:
			group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_parent.add_child(group)
	_instances.clear()
	if _has_edges:
		var fringe := MeshInstance3D.new()
		fringe.name = "WetMargins"
		fringe.mesh = _shade.commit()
		var material := StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		fringe.material_override = material
		fringe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_parent.add_child(fringe)
	_shade.clear()


func piece(kind: String, at: Vector3, size: Vector3, tint: Color, pose := Basis.IDENTITY, drift := 0.0) -> void:
	if not _instances.has(kind): _instances[kind] = []
	_instances[kind].append([Transform3D(pose * Basis.from_scale(size), at), tint, drift])


func glow(at: Vector3, width: float, tint: Color, drift := 0.0) -> void:
	piece("glow", at, Vector3(width, width, 1), tint, Basis(Vector3.RIGHT, -0.89), drift)


func lamp(at: Vector3, tint: Color, tall: bool) -> void:
	var height := 0.83 if tall else 0.56
	var band := GOLD if tint.r > tint.b else JADE
	piece("drum", at + Vector3.UP * 0.09, Vector3(0.63, 0.18, 0.63), INK)
	piece("drum", at + Vector3.UP * height * 0.5, Vector3(0.36, height, 0.36), INK)
	for y: float in [0.19, height - 0.11]:
		piece("drum", at + Vector3.UP * y, Vector3(0.40, 0.065, 0.40), band)
	var deck := at + Vector3.UP * height
	piece("drum", deck, Vector3(0.56, 0.12, 0.56), band)
	var centre := deck + Vector3.UP * 0.32
	piece("glass", centre, Vector3(0.40, 0.68, 0.40), tint.lightened(0.48))
	for side in [-1, 1]:
		piece("box", centre + Vector3.RIGHT * side * 0.22, Vector3(0.055, 0.55, 0.06), band)
	piece("drum", deck + Vector3.UP * 0.60, Vector3(0.49, 0.09, 0.49), INK)
	piece("drum", deck + Vector3.UP * 0.69, Vector3(0.25, 0.10, 0.25), band)
	glow(centre + Vector3(0, 0.18, 0.16), 2.55, Color(tint, 0.52))
	piece("glow", at + Vector3.UP * 0.045, Vector3(4.8, 4.8, 1), Color(tint, 0.34), Basis(Vector3.RIGHT, -PI / 2))


# Fade the masonry to a darker, wet edge, following the actual ramp grade.
func margin(a: Vector3, b: Vector3, inside: Vector3, width: float) -> void:
	_has_edges = true
	for index in [0, 1, 2, 0, 2, 3]:
		var inner: bool = index >= 2
		_shade.set_color(Color(0.025, 0.06, 0.10, 0.0 if inner else 0.54))
		var end := b if index in [1, 2] else a
		_shade.add_vertex(end + Vector3.UP * 0.009 + (inside * width if inner else Vector3.ZERO))


# The surveyors' brass rose repeats at thresholds, never in ward arenas.
func rose(at: Vector3, radius: float, metal: Color) -> void:
	for d: float in [0.32, 1.62, 1.85]:
		piece("ring", at + Vector3.UP * 0.011, Vector3(d * radius, 0.42, d * radius), metal)
	for i in 8:
		var turn := Basis(Vector3.UP, i * PI / 4)
		var reach := 0.58 if i % 2 == 0 else 0.40
		piece("box", at + turn * Vector3(radius * (0.16 + reach / 2), 0.014, 0),
			Vector3(radius * reach, 0.024, 0.095), metal, turn)
		piece("box", at + turn * Vector3(0.92 * radius, 0.017, 0), Vector3(0.23, 0.03, 0.23),
			metal, turn * Basis(Vector3.UP, PI / 4))


func marsh(at: Vector3, frost: bool) -> void:
	# Half-submerged lily pads and light caught between the reeds.
	var leaf := Color("487994") if frost else Color("467c67")
	var light := Color("c8b0ff") if frost else MOON
	for i in 9:
		var turn := Basis(Vector3.UP, 2.4 * i + at.z)
		var spot := at + turn * Vector3.RIGHT * (0.13 * i)
		var size := 0.33 + 0.16 * sin(i + at.x)
		piece("drum", spot, Vector3(size, 0.043, size * 0.83), leaf.lightened(0.12 * (i % 3)), turn)
		if i % 4: continue
		var height := spot + Vector3.UP * (0.65 + 0.38 * cos(i + at.z))
		glow(height, 0.27, light, 0.26)
		glow(height, 1.12, Color(light, 0.26), 0.26)
		for j in 5:
			var fan := Basis(Vector3.UP, TAU * j / 5)
			piece("glass", spot + fan * Vector3(0.082, 0.08, 0), Vector3(0.19, 0.11, 0.09),
				light, fan * Basis(Vector3.BACK, 0.44))
