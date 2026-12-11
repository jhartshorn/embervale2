extends Node3D
## Overland light, with a short transition across biome boundaries. The
## depth haze reaches the far colour before the outer terrain window ends.

const Wings := preload("res://src/world/authored_wings.gdshader")
# Haze, skylight, direct light, sun strength, depth of the visible valley.
const VALE := [Color("b8cacc"), Color("a7b7c7"), Color("ffe1ad"), 0.76, 119.0]
const LIGHT := {
	"forest": [Color("8fb4a7"), Color("8eafbc"), Color("ffe2a1"), 0.66, 85.0],
	"mire": [Color("92b3a9"), Color("a2bbc0"), Color("f6deb2"), 0.54, 77.0],
	"basin": [Color("a3bace"), Color("989fbd"), Color("ffd5ac"), 0.72, 97.0],
	"ridge": [Color("a6bed1"), Color("a7b6d0"), Color("ffead3"), 0.77, 122.0],
	"hills": [Color("cfbfaa"), Color("afb7cb"), Color("ffce94"), 0.76, 115.0],
	"coast": [Color("accbd2"), Color("a1b6c8"), Color("ffebca"), 0.74, 121.0],
	"lake": [Color("9ebbc7"), Color("a2b1ce"), Color("ffe5c1"), 0.70, 113.0],
	"desert": [Color("dfb388"), Color("b4a4b6"), Color("ffdaa2"), 0.74, 102.0],
	"plains": [Color("cfccac"), Color("9daacc"), Color("ffdf9d"), 0.79, 123.0],
	"upland": [Color("afc4d9"), Color("9aa8c7"), Color("fff1d9"), 0.67, 110.0],
}

var sky := Environment.new()
var sun := DirectionalLight3D.new()
var _flock: MultiMeshInstance3D
var _wings := ShaderMaterial.new()
var _clock := 0.0
var _next_flight := 4.0
var _flight := -1.0
var _heading := Vector2.RIGHT
var _origin := Vector3.ZERO
var _biome := ""
var _motion := 1.0
var _light_energy := 0.0


func _ready() -> void:
	var ambience := WorldEnvironment.new()
	sky.background_mode = Environment.BG_COLOR
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_energy = 0.43
	sky.fog_enabled = true
	sky.fog_mode = Environment.FOG_MODE_DEPTH
	sky.fog_depth_begin = 21.0
	sky.fog_depth_curve = 1.34
	sky.fog_density = 1.0
	ambience.environment = sky
	add_child(ambience)
	sun.rotation_degrees = Vector3(-36, -57, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 47.0
	sun.directional_shadow_split_1 = 0.55
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.14
	sun.shadow_normal_bias = 2.2
	add_child(sun)
	_flock = _make_flock()
	add_child(_flock)
	# Headless playbacks don't draw flight paths or need per-frame light fades.
	set_process(DisplayServer.get_name() != "headless")


func follow(point: Vector2, geography: RefCounted, motion: float) -> void:
	var initial := _biome.is_empty()
	_biome = geography.biome_at(point.x, point.y)
	_motion = clampf(motion, 0.0, 1.0)
	if initial:
		_light(1.0)
		# Draw the zero-span flock with the opening scene, so the first
		# flight does not compile its material in the middle of a walk.
		_flock.position = Vector3(point.x, geography.height_at(point.x, point.y) + 4.0, point.y)
		_flock.show()
	if _motion == 0.0:
		_flock.hide()
		_flight = -1.0
		return
	if _clock < _next_flight: return
	# Take off in map space so the player can turn back or outrun the flock.
	# Sample the ridge ahead too, to avoid flying through a steep bank.
	var angle := 0.32 + 0.65 * sin(_clock) + (PI if sin(_clock * 0.38) < 0.0 else 0.0)
	_heading = Vector2.from_angle(angle)
	var centre := point + Vector2(6, -11)
	var altitude := -INF
	for i in range(-4, 5):
		var sample := centre + _heading * (i * 8.0)
		altitude = maxf(altitude, geography.height_at(sample.x, sample.y))
		altitude = maxf(altitude, geography.water_level(sample.x, sample.y))
	_next_flight = _clock + (43.0 if _biome in ["forest", "desert", "upland"] else 25.0) + 6.0 * sin(_clock)
	if altitude - float(geography.height_at(point.x, point.y)) > 9.0: return
	_origin = Vector3(centre.x, altitude + 6.4, centre.y)
	_flight = 0.0
	_flock.rotation.y = -angle - PI * 0.5
	_flock.multimesh.visible_instance_count = 3 if _biome in ["ridge", "desert", "upland"] else 6
	_wings.set_shader_parameter("plumage", Color("e6e4cd") if _biome in ["coast", "lake", "mire"] else Color("343541"))
	_move_flock()
	_flock.show()


func _process(delta: float) -> void:
	_clock += delta * _motion
	_light(1.0 - exp(-delta * 0.85))
	if _flight < 0.0: return
	_flight += delta * _motion
	if _flight > 11.0:
		_flight = -1.0
		_flock.hide()
	else:
		_move_flock()


func _light(blend: float) -> void:
	var colours: Array = LIGHT.get(_biome, VALE)
	sky.background_color = sky.background_color.lerp(colours[0], blend)
	sky.fog_light_color = sky.background_color
	sky.ambient_light_color = sky.ambient_light_color.lerp(colours[1], blend)
	sun.light_color = sun.light_color.lerp(colours[2], blend)
	sky.fog_depth_end = lerpf(sky.fog_depth_end, colours[4], blend)
	_light_energy = lerpf(_light_energy, colours[3], blend)
	var cloud := smoothstep(0.1, 1.0, sin(_clock * 0.139) * 0.72 + sin(_clock * 0.41) * 0.28)
	sun.light_energy = _light_energy * (1.0 - 0.19 * cloud)


func _move_flock() -> void:
	var offset := _heading * ((_flight - 5.5) * 6.5)
	_flock.position = _origin + Vector3(offset.x, sin(_flight * 0.81), offset.y)
	_wings.set_shader_parameter("flight", _flight)


func _make_flock() -> MultiMeshInstance3D:
	var shape := SurfaceTool.new()
	shape.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.0, 1.0]:
		var shoulder := Vector3(0.18 * side, 0.08, -0.06)
		var tip := Vector3(0.47 * side, 0.03, 0.15)
		var tail := Vector3(0.086 * side, 0, 0.29)
		var breast := Vector3(0.056 * side, -0.05, 0.015)
		var neck := Vector3(0, 0, -0.24)
		var back := Vector3(0, 0.05, 0.09)
		for v: Vector3 in [neck, breast, back, breast, tail, back, neck, shoulder, breast,
				shoulder, tip, breast, breast, tip, Vector3(0.17 * side, 0.0, 0.13)]:
			shape.add_vertex(v)
	var group := MultiMesh.new()
	group.transform_format = MultiMesh.TRANSFORM_3D
	group.mesh = shape.commit()
	group.instance_count = 6
	for i in group.instance_count:
		var offset := Vector3([0.0, -1.45, 1.2, 2.3, -2.9, 3.4][i], sin(i * 2.4) * 0.5, i * 0.78)
		group.set_instance_transform(i, Transform3D(Basis.IDENTITY, offset))
	var birds := MultiMeshInstance3D.new()
	birds.name = "ValleyFlight"
	_wings.shader = Wings
	birds.material_override = _wings
	birds.multimesh = group
	birds.extra_cull_margin = 1.3
	birds.hide()
	return birds
