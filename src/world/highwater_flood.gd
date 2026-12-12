extends Node3D
## The trapped lights and water belong to the sluice, not the combat arena.
## Only the live turn of the wheel plays the release. Loads pose the gate directly.

const Evidence := preload("res://src/world/evidence_props.gd")
const SEA := Color("89f2ec")
const HOME := Color("ffda8e")
const DURATION := 3.8
const HEIGHT := 2.84
const LANTERNS := 36

var bars := Node3D.new()
var lights := MultiMeshInstance3D.new()
var glow := OmniLight3D.new()
var water := Node3D.new()
var _stars := StandardMaterial3D.new()
var _crest := Evidence.unlit(SEA)
var _release: Tween


func _ready() -> void:
	# Centre the moving parts on the middle arch behind the handwheel.
	add_child(bars)
	add_child(water)
	var bar := BoxMesh.new()
	bar.size = Vector3(0.14, HEIGHT, 0.18)
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color("435563")
	iron.metallic = 0.52
	var band := BoxMesh.new()
	band.size = Vector3(4.2, 0.12, 0.14)
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color("dfae62")
	for i in range(-4, 5):
		_part(bars, bar, iron, Vector3(i * 0.47, HEIGHT * 0.5, 0.0))
	for y: float in [0.46, 1.96]:
		_part(bars, band, brass, Vector3(0, y, 0.14))
	var flood := BoxMesh.new()
	flood.size = Vector3(4.2, HEIGHT, 0.08)
	_part(water, flood, Evidence.unlit(Color("32909d")), Vector3(0, HEIGHT * 0.5, -0.32))
	var ripple := BoxMesh.new()
	ripple.size = Vector3(4.2, 0.055, 0.03)
	for y: float in [0.5, 1.28, 2.5, 2.63, 2.82]:
		_part(water, ripple, _crest, Vector3(0, y, -0.24))
	var diamond := BoxMesh.new()
	diamond.size = Vector3(0.43, 0.43, 0.14)
	for side in [-1, 1]:
		var jewel := _part(self, diamond, _crest, Vector3(side * 2.46, 2.15, 0.67))
		jewel.rotation.z = PI / 4.0
	glow.position = Vector3(0, 2.5, 3.0)
	glow.omni_range = 9.5
	add_child(glow)
	_build_lights()


func _part(parent: Node3D, mesh: Mesh, material: Material, at: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.position = at
	parent.add_child(part)
	return part


func _build_lights() -> void:
	var spark := SphereMesh.new()
	spark.radius = 0.115
	spark.height = 0.39
	spark.radial_segments = 6
	spark.rings = 3
	_stars.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_stars.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_stars.vertex_color_use_as_albedo = true
	lights.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lights.material_override = _stars
	lights.multimesh = MultiMesh.new()
	lights.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	lights.multimesh.use_colors = true
	lights.multimesh.mesh = spark
	lights.multimesh.instance_count = LANTERNS
	add_child(lights)


func set_drained(drained: bool, animate: bool) -> void:
	if _release != null: _release.kill()
	if drained and animate:
		_release = create_tween()
		_release.tween_method(_flow, 0.0, 1.0, DURATION)
	else:
		_flow(1.0 if drained else 0.0)


func _flow(progress: float) -> void:
	# The grille lifts first. Cold lights fan out across the deck as the
	# water falls, turn the colour of hearths, then rise out of sight.
	var lift := smoothstep(0.0, 0.40, progress)
	var fall := smoothstep(0.16, 0.90, progress)
	bars.position.y = lift * HEIGHT
	bars.scale.y = maxf(0.001, 1.0 - lift)
	bars.visible = lift < 1.0
	water.scale.y = maxf(0.001, 1.0 - fall)
	water.visible = fall < 1.0
	_crest.albedo_color = SEA.lerp(HOME, fall)
	glow.light_color = _crest.albedo_color
	glow.light_energy = 1.6 + sin(PI * progress) * 3.8
	lights.visible = progress < 1.0
	if not lights.visible: return
	for index in LANTERNS:
		var fraction := float(index) / LANTERNS
		var t := clampf((progress - 0.31 * fraction) / 0.69, 0.0, 1.0)
		var angle := index * 2.40 + t * 1.45
		var radius := 0.6 + 7.4 * sin(t * PI * 0.70)
		var pos := Vector3(cos(angle) * radius, 1.5 + 0.36 * (index % 4) + t * t * 6.2,
			0.28 + sin(angle) * radius * 0.65 + t * 7.6)
		var size := 0.37 + 0.97 * sin(PI * t)
		lights.multimesh.set_instance_transform(index, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), pos))
		var tint := SEA.lerp(HOME, smoothstep(0.08, 0.46, t))
		lights.multimesh.set_instance_color(index, Color(tint, 1.0 - smoothstep(0.66, 1.0, t)))
