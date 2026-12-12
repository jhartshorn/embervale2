extends Node3D
## The four furnishing groups leave a clear cross through the room. Positions
## are local to this floor, including when the outdoor origin has moved.

const Art := preload("res://src/world/authored_settlement_art.gd")
const Furnishings := preload("res://src/world/authored_home_furnishings.gd")
const ROOMS := preload("res://src/world/authored_home_catalogue.gd").ROOMS
const SPAWN := Vector3(0, 0.15, 3.45)
const EXIT := Vector3(0, 0.12, 4.98)
const TIMBER := Color("60402e")
const OAK := Color("96613d")
const BRASS := Color("e8ae53")
const CREAM := Color("f6dda1")
const SLATE := Color("45434a")
const STONE := Color("958371")
const DUSK := Color("344e7a")
const ROSE := Color("e08472")
const TINTS := {
	"wayfarers_rest": Color("c64836"), "alder_hollow": Color("3c7a54"),
	"brine_head": Color("39709c"), "tidewatch": Color("237f85"),
	"mirecross": Color("56784e"), "briarstead": Color("296958"),
	"brackenfold": Color("9c4865"), "windmere": Color("a9502c"),
	"glasswell": Color("187e89"), "dunewatch": Color("a74436"),
	"reedharbor": Color("395d90"), "highwater": Color("444876"),
}

var building_id: String
var minutes := 480.0
var motion := 1.0
var _readings: Array[Dictionary] = []
var _art: Art
var _fabric: Color
var _style: String
var _daylight := OmniLight3D.new()
var _pane := StandardMaterial3D.new()
var _last_daylight := -1.0


static func title(id: String) -> String:
	return ROOMS[id][0] if ROOMS.has(id) else ""


func _ready() -> void:
	var plan: Array = ROOMS[building_id]
	_style = plan[1]
	_fabric = TINTS[building_id.rsplit("_", true, 1)[0]]
	_art = Art.new(self)
	_build_shell()
	_runner()
	_rear_wall()
	_door()
	var crafts := Furnishings.new(_art, _fabric, motion)
	for index in 4:
		var group: Array = plan[index + 2]
		var side := -1 if index % 2 == 0 else 1
		var row := -1 if index < 2 else 1
		var at := Vector3(4.14 * side, 0, 2.89 * row)
		crafts.furnish(group[0], at)
		if group.size() == 3:
			var focus := Vector3(side * 3.12, 0.12, row * 1.26)
			_readings.append({"id": "home_note_%s_%s" % [building_id, index],
				"position": focus, "prompt": group[1], "speaker": title(building_id), "message": group[2]})
			_bookmark(focus + Vector3(-0.57 * side, 0, 0.18 * row))
	_art.finish()
	_daylight.position = Vector3(0, 3, -3.7)
	_daylight.omni_range = 9.0
	add_child(_daylight)
	set_minutes(minutes)


func targets() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for reading in _readings:
		var target := reading.duplicate()
		target.position = to_global(reading.position)
		result.append(target)
	return result


func set_minutes(value: float) -> void:
	minutes = value
	var hour := fposmod(value, 1440.0) / 60.0
	var day := smoothstep(5.0, 8.0, hour) * (1.0 - smoothstep(17.0, 20.0, hour))
	if is_equal_approx(day, _last_daylight): return
	_last_daylight = day
	var sky := DUSK.lerp(ROSE, day * 2.0) if day < 0.5 else ROSE.lerp(Color("fdf7ca"), day * 2.0 - 1.0)
	_pane.albedo_color = sky
	_daylight.light_color = sky
	_daylight.light_energy = lerpf(0.16, 0.64, day)


func _build_shell() -> void:
	var stone := _style in ["stone", "tower", "clay"]
	var floor_colour := Color("976949") if _style == "clay" else (Color("62564c") if stone else Color("bb875c"))
	var wall := Color("c89967") if _style == "clay" else (Color("8e8376") if stone else Color("c8a983"))
	if _style in ["stilt", "mill", "barn"]: wall = Color("ab805c")
	_art.box(Vector3(0, -0.21, 0), Vector3(13.32, 0.42, 11.33), floor_colour, Basis.IDENTITY, int(stone))
	_art.solid(Vector3(0, -0.23, 0), Vector3(13.3, 0.46, 11.3))
	_art.box(Vector3(0, 1.94, -5.53), Vector3(13.28, 3.88, 0.31), wall, Basis.IDENTITY, 1 if stone else 2)
	for side in [-1, 1]:
		# Cut the side walls down in steps as they approach the camera.
		_art.solid(Vector3(6.5 * side, 2.5, 0), Vector3(0.32, 5.0, 11.28))
		_art.solid(Vector3(0, 2.5, 5.51 * side), Vector3(13.28, 5.0, 0.32))
		for step in 4:
			var z := -4.11 + 2.74 * step
			var high := [3.87, 2.5, 1.31, 0.62][step] as float
			var root := Vector3(6.5 * side, 0, z)
			_art.box(root + Vector3.UP * high / 2, Vector3(0.31, high, 2.74), wall, Basis.IDENTITY, int(stone))
			_art.box(root + Vector3.UP * high, Vector3(0.48, 0.15, 2.76), TIMBER)
			_art.box(root + Vector3(0, high * 0.5, 1.32), Vector3(0.45, high, 0.21), TIMBER)
			_art.box(root + Vector3(0, high + 0.10, 1.32), Vector3(0.46, 0.09, 0.24), BRASS)
		_art.box(Vector3(6.32 * side, 0.2, 0), Vector3(0.26, 0.4, 10.8), TIMBER)
		_art.box(Vector3(3.81 * side, 0.17, 5.39), Vector3(5.45, 0.37, 0.41), TIMBER)
		_art.box(Vector3(3.81 * side, 0.35, 5.39), Vector3(5.50, 0.09, 0.45), OAK)
	for y in [0.22, 1.03, 3.85]:
		_art.box(Vector3(0, y, -5.31), Vector3(13.36, 0.23, 0.49), TIMBER)
	for x in [-6.41, -5.27, -2.04, 2.04, 5.27, 6.41]:
		_art.box(Vector3(x, 1.96, -5.24), Vector3(0.33, 4.12, 0.43), TIMBER)
		for y in [0.4, 3.64]:
			_art.box(Vector3(x, y, -5.22), Vector3(0.41, 0.13, 0.49), BRASS)
	if _style == "tower":
		for side in [-1, 1]:
			for row in [-1, 1]:
				var at := Vector3(side * 6.06, 0, row * 5.02)
				var high := 3.9 if row < 0 else 0.63
				var angle := Basis(Vector3.UP, -side * row * PI / 4)
				_art.box(at + Vector3.UP * high * 0.5, Vector3(1.64, high, 0.45), STONE, angle, 1)
				_art.box(at + Vector3.UP * high, Vector3(1.7, 0.17, 0.56), SLATE, angle)
				_art.solid(at + Vector3.UP, Vector3(1.64, 2, 0.45), angle)


func _runner() -> void:
	# Narrow woven runner or a hard-wearing compass inlay for the watch.
	var compass := _style in ["tower", "mill", "clay"]
	var dye := _fabric if not compass else _fabric.darkened(0.16)
	var length := 5.4 if compass else 7.75
	_art.box(Vector3(0, 0.016, 0.26), Vector3(3.28, 0.03, length), dye, Basis.IDENTITY, 2)
	for side in [-1, 1]:
		for x in [1.28, 1.49]:
			_art.box(Vector3(side * x, 0.033, 0.26), Vector3(0.074, 0.012, length), CREAM)
		for n in 21:
			_art.box(Vector3((n - 10) * 0.148, 0.021, 0.26 + side * length * 0.5),
				Vector3(0.064, 0.013, 0.31), CREAM if n % 2 == 0 else BRASS)
		for n in range(-2, 3):
			var pos := Vector3(side * 1.39, 0.044, 0.26 + n * 0.179 * length)
			_art.box(pos, Vector3(0.18, 0.013, 0.18), BRASS, Basis(Vector3.UP, PI / 4))
	if compass:
		for i in 8:
			var turn := Basis(Vector3.UP, i * PI / 4)
			var ray := 1.19 if i % 2 == 0 else 0.83
			for j in 4:
				_art.box(Vector3(0, 0.048, 0.26) + turn * Vector3(0, 0, ray * (0.12 + j * 0.24)),
					Vector3(0.34 - j * 0.08, 0.02, ray * 0.24), BRASS if i % 2 == 0 else CREAM, turn)
		_art.oval(Vector3(0, 0.066, 0.26), Vector3(0.67, 0.045, 0.67), dye)
	else:
		for n in [-1, 0, 1]:
			for i in 3:
				var span := 1.17 - i * 0.33
				_art.box(Vector3(0, 0.04 + i * 0.009, 0.26 + n * 2.12), Vector3(span, 0.012, span),
					[BRASS, dye, CREAM][i], Basis(Vector3.UP, PI / 4), 2)


func _rear_wall() -> void:
	_pane.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var glass := BoxMesh.new()
	glass.size = Vector3(2.34, 1.96, 0.055)
	glass.material = _pane
	for side in [-1, 1]:
		var at := Vector3(side * 3.64, 2.33, -5.26)
		var window := MeshInstance3D.new()
		window.mesh = glass
		window.position = at
		window.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(window)
		for x in [-1.16, -0.37, 0.37, 1.16]:
			_art.box(at + Vector3(x, 0, 0.12), Vector3(0.084, 2.02, 0.17), TIMBER)
		for y in [-1, 0.13, 1]:
			_art.box(at + Vector3(0, y, 0.12), Vector3(2.53, 0.115, 0.21), TIMBER)
		for edge in [-1, 1]:
			for i in 4:
				var drop := Vector3(edge * (0.92 + 0.13 * i), -0.21 + 0.04 * sin(i * 4), 0.27 + 0.09 * (i % 2))
				var colour := _fabric.lightened(0.14 if i % 2 == 0 else 0.0)
				_art.box(at + drop, Vector3(0.174, 2.7, 0.14), colour, Basis.IDENTITY, 2)
				_art.box(at + drop + Vector3.UP * -1.17, Vector3(0.18, 0.09, 0.152), CREAM)
			_art.box(at + Vector3(edge * 1.13, -0.37, 0.32), Vector3(0.59, 0.13, 0.31), BRASS)
		for gem in [-1, 1]:
			_art.box(at + Vector3(gem * 0.78, 0.13, 0.235), Vector3(0.26, 0.26, 0.07),
				_fabric, Basis(Vector3.BACK, PI / 4), 2)
	if _style in ["mill", "tower", "barn", "clay"]:
		_crest()
	else:
		_fireplace()


func _crest() -> void:
	_art.box(Vector3(0, 2.19, -5.03), Vector3(2.46, 2.94, 0.14), _fabric, Basis.IDENTITY, 2)
	var centre := Vector3(0, 2.39, -4.89)
	for i in 12:
		var turn := Basis(Vector3.BACK, TAU * i / 12)
		_art.box(centre + turn.y * 0.89, Vector3(0.51, 0.14, 0.17), BRASS, turn)
		_art.box(centre + turn.y * 0.52, Vector3(0.12, 0.47, 0.12), CREAM if i % 2 else OAK, turn)
	_art.oval(centre, Vector3(0.68, 0.68, 0.22), BRASS)
	for i in 7:
		_art.box(Vector3((i - 3) * 0.34, 0.65, -5.03), Vector3(0.12, 0.68, 0.071), CREAM)


func _fireplace() -> void:
	_art.box(Vector3(0, 1.88, -4.93), Vector3(2.12, 4.13, 0.89), STONE, Basis.IDENTITY, 1)
	_art.box(Vector3(0, 0.18, -4.39), Vector3(3.54, 0.38, 1.28), SLATE, Basis.IDENTITY, 1)
	_art.box(Vector3(0, 0.99, -4.42), Vector3(1.99, 1.39, 0.23), Color("291f26"))
	for side in [-1, 1]:
		for row in 4:
			_art.box(Vector3(side * 1.19, 0.49 + row * 0.37, -4.56),
				Vector3(0.63, 0.35, 0.97), STONE.lightened(0.12 * (row % 2)), Basis.IDENTITY, 1)
	_art.box(Vector3(0, 1.83, -4.54), Vector3(3.38, 0.27, 1.12), TIMBER)
	_art.box(Vector3(0, 2.89, -4.40), Vector3(0.91, 0.91, 0.22), BRASS, Basis(Vector3.BACK, PI / 4))
	_art.box(Vector3(0, 2.89, -4.25), Vector3(0.66, 0.66, 0.14), _fabric, Basis(Vector3.BACK, PI / 4), 2)
	for i in 5:
		var colour := Color("ff8e30") if i % 2 else CREAM
		_art.oval(Vector3((i - 2) * 0.27, 0.77, -4.16), Vector3(0.39, 0.67 + 0.47 * sin(i), 0.31), colour)
	_art.box(Vector3(0, 0.53, -3.93), Vector3(1.53, 0.24, 0.24), TIMBER, Basis(Vector3.BACK, 0.13))
	_art.solid(Vector3(0, 1.73, -4.59), Vector3(3.16, 3.6, 1.38))
	_lamp(Vector3(0, 1.05, -3.56), 4.25, 1.72, Color("ff9540"))


func _door() -> void:
	for side in [-1, 1]:
		var post := Vector3(1.29 * side, 0, 5.35)
		_art.box(post + Vector3.UP * 0.53, Vector3(0.29, 1.08, 0.42), TIMBER)
		for y in [0.92, 1.42]:
			_art.box(post + Vector3.UP * y, Vector3(0.39, 0.09, 0.41), BRASS)
		_art.box(post + Vector3.UP * 1.165, Vector3(0.26, 0.36, 0.27), CREAM)
		_art.box(Vector3(side * 0.18, 0.077, 4.84), Vector3(0.51, 0.066, 0.13), CREAM,
			Basis(Vector3.UP, 0.68 * side))
	_art.box(Vector3(0, 0.025, 4.88), Vector3(2.34, 0.059, 0.86), _fabric, Basis.IDENTITY, 2)
	_lamp(Vector3(0, 1.72, 4.84), 5.69, 0.85, Color("ffcc81"))


func _bookmark(at: Vector3) -> void:
	# A brass diamond sits on the near corner of each readable group.
	_art.box(at + Vector3.UP * 0.23, Vector3(0.11, 0.69, 0.11), TIMBER)
	_art.box(at + Vector3.UP * 0.61, Vector3(0.36, 0.36, 0.15), BRASS, Basis(Vector3.BACK, PI / 4))
	_art.box(at + Vector3.UP * 0.61, Vector3(0.18, 0.18, 0.19), CREAM, Basis(Vector3.BACK, PI / 4))
	_lamp(at + Vector3.UP * 1.12, 3.9, 0.79, Color("ffd895"))


func _lamp(at: Vector3, radius: float, energy: float, colour: Color) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.omni_range = radius
	lamp.light_color = colour
	lamp.light_energy = energy * 0.68
	add_child(lamp)


func show_room() -> void:
	# Frame the complete floor, including the exit, from the same north-up
	# angle as the player's indoor controls. Keep surface fog out of the room.
	var camera := Camera3D.new()
	var interior := Environment.new()
	# Keep the same depth fog and shadow shader variants as outside.
	# Fog starts beyond the cutaway, so the furnishings stay crisp.
	interior.fog_enabled = true
	interior.fog_mode = Environment.FOG_MODE_DEPTH
	interior.fog_depth_begin = 32.0
	interior.fog_depth_end = 46.0
	interior.background_mode = Environment.BG_COLOR
	interior.background_color = Color("181419")
	interior.fog_light_color = interior.background_color
	interior.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	interior.ambient_light_color = Color("ffebd7")
	interior.ambient_light_energy = 0.33
	camera.environment = interior
	camera.position = Vector3(0, 11, 12)
	camera.fov = 52.0
	camera.far = 48.0
	add_child(camera)
	camera.look_at(to_global(Vector3(0, 0.85, 0)))
	camera.make_current()
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-52, -32, 0)
	light.light_color = Color("ffe3ba")
	light.light_energy = 0.39
	light.shadow_enabled = true
	light.directional_shadow_max_distance = 29.0
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	light.directional_shadow_blend_splits = true
	add_child(light)
