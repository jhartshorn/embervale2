extends Node3D
## Overhead silhouettes for the three travelling Crowns. Meshes are shared
## across overtime repeats. Pose and material clocks follow the simulation.

const Horde = preload("res://src/arcade/horde.gd")
const Parts = preload("res://src/arcade/landmarks.gd")
const BISQUE = preload("res://src/arcade/bisque.gdshader")
const GOLD := Color("ffbf43")
const BERRY := Color("d21d60")
const PETAL := Color("ffe6d2")
const MINT := Color("66ffe5")

static var _meshes := {}
var _left: MeshInstance3D
var _right: MeshInstance3D
var _coronet: MeshInstance3D
var _broth: ShaderMaterial


func configure(region: int) -> void:
	match region:
		1:
			_left = _attach("Plumage", _plumage, Vector3(0.58, 1.28, -0.37))
			_right = _attach("Plumage", _plumage, Vector3(-0.58, 1.28, -0.37))
			_right.scale.x = -1.0
		2:
			var soup := MeshInstance3D.new()
			var disc := Parts._drum()
			disc.radial_segments = 24
			soup.mesh = disc
			soup.position.y = 2.88
			soup.scale = Vector3(1.39, 0.07, 1.39)
			_broth = ShaderMaterial.new()
			_broth.shader = BISQUE
			soup.material_override = _broth
			add_child(soup)
			_coronet = _attach("Supper", _supper, Vector3.UP * 2.96)
		3:
			_coronet = _attach("Phylacteries", _phylacteries, Vector3.UP * 2.75)


func pose(mob: Horde.Mob, elapsed: float, motion: bool) -> void:
	var gather := 1.0 - mob.command_left / mob.command_duration if mob.command_left > 0.0 else 0.0
	var clock := elapsed if motion else 0.0
	match mob.crown:
		1:
			var lift := 0.20 + 0.76 * gather + 0.12 * sin(clock * 5.0)
			_left.rotation.z = lift
			_right.rotation.z = -lift
			_left.rotation.y = 0.42 * (1.0 - gather)
			_right.rotation.y = -_left.rotation.y
		2:
			_coronet.rotation.y = clock * (1.55 if mob.enraged else 0.74)
			_coronet.position.y = 2.96 + 0.09 * sin(clock * 6.0) + gather * 0.15
			_broth.set_shader_parameter("clock", clock)
		3:
			_coronet.rotation.y = clock * (-1.2 if mob.enraged else -0.58)
			_coronet.position.y = 2.75 + gather + 0.15 * sin(clock * 3.0)
			_coronet.scale = Vector3.ONE * (1.0 + 0.23 * gather)


func _attach(label: String, build: Callable, origin: Vector3) -> MeshInstance3D:
	if not _meshes.has(label):
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		build.call(surface)
		_meshes[label] = Parts._finish(surface)
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = _meshes[label]
	node.position = origin
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func _plumage(s: SurfaceTool) -> void:
	# Two overlapping rows of flight feathers, rose-gold edges and a berry clasp.
	for i in 7:
		var yaw := -0.35 + i * 0.19
		var root := Vector3(0.52, 0.0, -0.08 - 0.16 * i)
		var shaft := Vector3.RIGHT.rotated(Vector3.UP, yaw)
		var length := 1.14 - 0.065 * i
		Parts._part(s, Parts._round(true), root + shaft * 0.44,
			Vector3(length, 0.14, 0.25), BERRY, yaw)
		Parts._part(s, Parts._round(true), root + shaft * 0.28 + Vector3.UP * 0.075,
			Vector3(length * 0.91, 0.15, 0.25), PETAL if i % 2 == 0 else Color("f9a6b7"), yaw)
		Parts._part(s, Parts._round(), root + Vector3.UP * 0.18,
			Vector3(0.52, 0.14, 0.23), GOLD, yaw)
	for i in 4:
		var point := Vector3(0.3 + 0.26 * (i % 2), 0.37, -0.16 - 0.32 * floorf(i / 2.0))
		Parts._part(s, Parts._round(true), point, Vector3.ONE * 0.22, BERRY)
		Parts._part(s, Parts._round(), point + Vector3(-0.08, 0.18, -0.04), Vector3.ONE * 0.06, PETAL)


func _supper(s: SurfaceTool) -> void:
	# Crown the rim with gold points. Croutons, carrots and peas orbit in the broth.
	for i in 8:
		var yaw := i * TAU / 8
		var radial := Vector3.BACK.rotated(Vector3.UP, yaw)
		var brace := radial * 1.36
		Parts._part(s, Parts._drum(0.08), brace + Vector3.UP * 0.18,
			Vector3(0.29, 0.86, 0.26), GOLD, yaw, radial * 0.25)
		Parts._part(s, Parts._round(), brace + radial * 0.25 + Vector3.UP * 0.61,
			Vector3.ONE * 0.13, Color("e24724"))
		var garnish := radial * (0.62 + 0.28 * sin(yaw * 3))
		Parts._part(s, BoxMesh.new(), garnish, Vector3(0.37, 0.24, 0.27),
			Color("ffdb8e") if i % 2 == 0 else Color("fa6921"), yaw + 0.45)
		Parts._part(s, Parts._round(), garnish + radial * 0.39,
			Vector3.ONE * 0.14, Color("7bb645"))
	Parts._part(s, Parts._drum(), Vector3(0.73, 0.70, 0.27), Vector3(0.09, 1.9, 0.09),
		Color("723517"), 0.0, Vector3(0.99, 0, 0))
	Parts._part(s, Parts._round(true), Vector3(1.79, 1.70, 0.27), Vector3(0.31, 0.49, 0.16), Color("c27e42"))


func _phylacteries(s: SurfaceTool) -> void:
	for i in 5:
		var yaw := TAU * i / 5.0
		var radial := Vector3.BACK.rotated(Vector3.UP, yaw)
		var point := radial * 1.87
		Parts._part(s, Parts._round(true), point, Vector3(0.33, 0.35, 0.28), Color("e4f5d5"), yaw)
		Parts._part(s, BoxMesh.new(), point + Vector3.DOWN * 0.25, Vector3(0.36, 0.33, 0.30), PETAL, yaw)
		for side: float in [-1.0, 1.0]:
			var eye := point + Vector3(0.13 * side, 0.12, 0.22).rotated(Vector3.UP, yaw)
			Parts._part(s, Parts._round(), eye, Vector3.ONE * 0.105, Color("3e1360"))
		for j in 4:
			var spark := radial.rotated(Vector3.UP, -j * 0.16) * 1.87
			Parts._part(s, Parts._drum(0.05), spark + Vector3.UP * 0.38,
				Vector3(0.23, 0.75, 0.23) * (1.0 - j * 0.20), MINT)
