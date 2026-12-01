extends SceneTree

const Player = preload("res://src/player/player.gd")
const CoastalTraffic = preload("res://src/world/coastal_traffic.gd")
const FontFace = preload("res://assets/fonts/Barlow-Regular.ttf")
const TitleFace = preload("res://assets/fonts/CrimsonText-Regular.ttf")
const INPUT = "res://build/asset-review/input/"
const OUTPUT = "build/asset-review/"
const SCENES = ["fane", "crossing", "yard"]
const TITLES = ["Sunken Fane", "Southern footbridge", "Wayfarer’s Rest"]
const STONE = Color("424a45")
const EARTH = Color("4c5340")
const FOOTSTEP = "audio/s1-kenney/footstep02.ogg"
const AMBIENCE = [
	"audio/s2-spritepilot/cave.ogg",
	"audio/s2-spritepilot/river.ogg",
	"audio/s2-spritepilot/campfire.ogg",
]
const SWORD = "audio/s3-vd-sounds/swing_light_01.wav"
const DONKEY_SCALE = 0.40
const FANE_SCALE = 0.75
const BRIDGE_WIDTH_SCALE = 1.35
const BRIDGE_FILE = "bridge/EA03_Prop_Pier_03b.glb"
const BRIDGE_PALETTE = "models/bridge/EA02_LPNP-Slavika_Colorsheet_v1.png"

class ReviewSession extends RefCounted:
	var data = {
		"position": [0.0, 0.0, 0.0], "yaw": 0.0,
		"calling": "Fighter", "space": "dungeon", "lantern": false, "tick": 0,
	}

var stage: Node3D
var audition: AudioStreamPlayer
var selected := 0
var capturing := false
var broken := false

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--measure" in args:
		_measure_models()
		_measure_audio()
		quit(1 if broken else 0)
		return
	capturing = "--capture" in args
	root.window_input.connect(_input)
	_show(0)
	if not capturing:
		return
	for index in SCENES.size():
		if index != 0:
			_show(index)
		for frame in 4:
			await RenderingServer.frame_post_draw
		var path: String = OUTPUT + SCENES[index] + ".png"
		if root.get_texture().get_image().save_png(path) != OK:
			push_error("Could not write " + path)
			broken = true
		else:
			print("Captured ", path)
	quit(1 if broken else 0)

func _input(event: InputEvent) -> void:
	if capturing or not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.keycode:
		KEY_LEFT: _show(posmod(selected - 1, SCENES.size()))
		KEY_RIGHT: _show(posmod(selected + 1, SCENES.size()))
		KEY_0: audition.stop()
		KEY_1: _audition(FOOTSTEP)
		KEY_2: _audition(AMBIENCE[selected])
		KEY_3: _audition(SWORD)
		KEY_ESCAPE: quit()

func _read_audio(file: String) -> AudioStream:
	var path := ProjectSettings.globalize_path(INPUT + file)
	if file.ends_with(".ogg"):
		return AudioStreamOggVorbis.load_from_file(path)
	return AudioStreamWAV.load_from_file(path)

func _audition(file: String) -> void:
	var stream := _read_audio(file)
	if stream == null:
		push_error("Could not decode review audio: " + file)
		return
	if file in AMBIENCE and stream is AudioStreamOggVorbis:
		stream.loop = true
	audition.stream = stream
	audition.play()

func _measure_audio() -> void:
	for file: String in [FOOTSTEP, SWORD] + AMBIENCE:
		var stream := _read_audio(file)
		if stream == null or stream.get_length() <= 0:
			push_error("Could not decode review audio: " + file)
			broken = true
		else:
			print(file, "  %.2f s" % stream.get_length())

func _show(index: int) -> void:
	selected = index
	if is_instance_valid(stage):
		root.remove_child(stage)
		stage.queue_free()
	stage = Node3D.new()
	stage.name = TITLES[index]
	root.add_child(stage)
	audition = AudioStreamPlayer.new()
	audition.volume_db = -12.0
	stage.add_child(audition)
	_light(index == 0)
	match SCENES[index]:
		"fane": _fane()
		"crossing": _crossing()
		"yard": _yard()

func _light(interior: bool) -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("202624") if interior else Color("26342e")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("c6d0dd") if interior else Color("e4e9d2")
	environment.ambient_light_energy = 0.41
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	stage.add_child(world_environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-49, -31, 0)
	sun.light_color = Color("fff0d4") if interior else Color("fff2d9")
	sun.light_energy = 0.57 if interior else 0.72
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 28.0
	stage.add_child(sun)

func _player(at: Vector3, yaw: float) -> Node3D:
	var player := Player.new()
	player.session = ReviewSession.new()
	player.session.data.position = [at.x, at.y, at.z]
	player.session.data.yaw = yaw
	stage.add_child(player)
	player.set_physics_process(false)
	player.lamp.hide()
	player.weapon.hide()
	player.animator.advance(0.0)
	print("Fighter capsule %.2f m high × %.2f m wide, camera %.0f°" %
		[player.capsule.height, player.capsule.radius * 2.0, player.camera.fov])
	return player

func _box(at: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	stage.add_child(instance)
	return instance

func _colour(colour: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	return material

func _image_texture(file: String, mipmaps := false) -> ImageTexture:
	var path := ProjectSettings.globalize_path(INPUT + file)
	var image := Image.new()
	if image.load(path) != OK:
		push_error("Missing review image: " + path)
		broken = true
		return null
	if mipmaps:
		image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func _tile(name: String, at: Vector3, size: Vector2, repeat_m: float, vertical := false) -> void:
	var tint := Color.WHITE
	match name:
		"t1_cobblestone": tint = Color("a5a097")
		"t1_forest_floor": tint = Color("a4aa94")
		"t2_wood_planks": tint = Color("b4abb0")
	var material := _colour(tint)
	material.albedo_texture = _image_texture("textures/" + name + ".png", true)
	material.uv1_scale = Vector3(size.x / repeat_m, size.y / repeat_m, 1.0)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var mesh := PlaneMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	if vertical:
		instance.rotation.x = PI / 2.0
	stage.add_child(instance)

func _model(path: String) -> Node3D:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var absolute := ProjectSettings.globalize_path(INPUT + "models/" + path)
	var status := document.append_from_file(absolute, state)
	if status == OK:
		var scene := document.generate_scene(state) as Node3D
		if scene != null:
			return scene
	push_error("Could not read review model %s (%s)" % [absolute, error_string(status)])
	broken = true
	return Node3D.new()

func _place(model: Node3D, at: Vector3, factor: Vector3, yaw := 0.0) -> Node3D:
	model.scale = factor
	model.rotation.y = yaw
	stage.add_child(model)
	model.position = at
	return model

func _bounds(model: Node3D) -> AABB:
	var first := true
	var result := AABB()
	for child in model.find_children("*", "MeshInstance3D", true, false):
		if child.mesh == null:
			continue
		var box: AABB = model.global_transform.affine_inverse() * child.global_transform * child.get_aabb()
		result = box if first else result.merge(box)
		first = false
	return result

func _measure_models() -> void:
	for folder in ["", "dungeon/", "bridge/"]:
		var directory := DirAccess.open(INPUT + "models/" + folder)
		if directory == null:
			push_error("Missing review model folder: " + folder)
			broken = true
			continue
		for file in directory.get_files():
			if file.get_extension().to_lower() not in ["glb", "gltf"]:
				continue
			var model := _model(folder + file)
			root.add_child(model)
			print(folder + file, "  ", _bounds(model))
			model.free()

func _wagon(at: Vector3, yaw: float) -> void:
	var traffic := CoastalTraffic.new()
	stage.add_child(traffic)
	traffic._build_wagon()
	traffic.wagon.position = at
	traffic.wagon.rotation.y = yaw

func _legend(detail: String) -> void:
	var canvas := CanvasLayer.new()
	stage.add_child(canvas)
	var top := ColorRect.new()
	top.color = Color("17201fe8")
	top.size = Vector2(1280, 86)
	canvas.add_child(top)
	_label(top, "EMBERVALE 2  /  ASSET SCALE REVIEW", Vector2(30, 9), 15, FontFace, Color("add2bf"))
	_label(top, TITLES[selected], Vector2(28, 27), 38, TitleFace, Color("f1e7ce"))
	_label(top, "%02d / %02d" % [selected + 1, SCENES.size()], Vector2(1180, 30), 22, FontFace, Color("add2bf"))
	var bottom := ColorRect.new()
	bottom.color = Color("17201ff0")
	bottom.position = Vector2(0, 655)
	bottom.size = Vector2(1280, 65)
	canvas.add_child(bottom)
	_label(bottom, detail, Vector2(30, 8), 20, FontFace, Color("f1e7ce"))
	var controls := "   ·   ← / → scenes   ·   1 footsteps   2 ambience   3 combat   0 stop   ·   Esc close" if not capturing else ""
	_label(bottom, "Fighter · 1.75 m collision height · Campaign camera" + controls,
		Vector2(30, 35), 16, FontFace, Color("add2bf"))

func _label(parent: Control, value: String, at: Vector2, size: int, font: Font, ink: Color) -> void:
	var label := Label.new()
	label.text = value
	label.position = at
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", ink)
	parent.add_child(label)

func _fane() -> void:
	_box(Vector3(0, -0.25, 0), Vector3(22, 0.48, 17), _colour(STONE))
	_tile("t2_round_tiles", Vector3(0, 0.005, -0.6), Vector2(3, 6), 2.0)
	_box(Vector3(-5.35, 1.17, -2.8), Vector3(1.7, 2.38, 0.72), _colour(STONE))
	_box(Vector3(3.1, -0.01, 1.9), Vector3(2.45, 0.05, 2.45), _colour(Color("222927")))
	for entry in [
		["wall_doorway", Vector3(0, 0, -2.8), FANE_SCALE, 0.0],
		["wall_broken", Vector3(3.0, 0, -2.8), FANE_SCALE, 0.0],
		["wall", Vector3(-3.0, 0, -2.8), FANE_SCALE, 0.0],
		["barrel_large", Vector3(-4.0, 0.04, -1.42), 0.45, -0.2],
		["chest", Vector3(3.05, 0.04, -1.45), 0.55, -0.26],
		["column", Vector3(3.95, 0.04, -1.55), FANE_SCALE, 0.0],
		["table_medium", Vector3(-2.5, 0.04, 0.5), 0.85, -0.12],
		["torch_lit", Vector3(1.1, 1.8, -2.32), 0.60, 0.0],
		["floor_tile_large", Vector3(-3.0, 0, 1.0), FANE_SCALE, 0.0],
		["floor_tile_big_grate", Vector3(3.1, 0.01, 1.9), FANE_SCALE, 0.0],
	]:
		var model := _place(_model("dungeon/" + entry[0] + ".gltf"), entry[1], Vector3.ONE * entry[2], entry[3])
		if entry[0] == "wall_doorway":
			var leaf := model.find_child("wall_doorway_door", true, false) as Node3D
			if leaf != null:
				leaf.hide()
	_tile("t2_stone_wall", Vector3(-5.35, 1.18, -2.43), Vector2(1.7, 2.36), 2.0, true)
	_player(Vector3(0, 0.01, 0.45), 2.65)
	_legend("M1 · 3 m wall modules and 1.49 m doorway     /     T2 · stone at 2 m per repeat")

func _crossing() -> void:
	var water := _colour(Color("285662"))
	var bank_material := _colour(EARTH)
	_box(Vector3(0, -0.65, 0), Vector3(27, 0.1, 19), water)
	for bank in [-1.0, 1.0]:
		_box(Vector3(bank * 10.1, -0.18, 0), Vector3(7.6, 0.36, 19), bank_material)
		_tile("t1_cobblestone", Vector3(bank * 8.8, 0.006, 0), Vector2(5.0, 2.8), 2.0)
	# A continuous deck closes the visible gaps between the authored planks.
	# This comparison slab stands in for the existing campaign deck.
	_box(Vector3(0, -0.21, 0), Vector3(13.42, 0.18, 2.86), _colour(Color("5c442c")))
	var palette := _colour(Color("ccc2b5"))
	palette.albedo_texture = _image_texture(BRIDGE_PALETTE)
	palette.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	for x in [-3.32, 3.32]:
		var bridge := _place(_model(BRIDGE_FILE), Vector3(x + 3.366, -1.55, 1.60), Vector3(1, 1, BRIDGE_WIDTH_SCALE))
		for mesh in bridge.find_children("*", "MeshInstance3D", true, false):
			mesh.material_override = palette
	_player(Vector3(-1.1, 0.004, 0), 1.95)
	_legend("M2 · two 6.77 m modules, widened 35%     /     Continuous deck underneath")

func _yard() -> void:
	_box(Vector3(0, -0.25, 0), Vector3(22, 0.48, 17), _colour(EARTH))
	_tile("t1_cobblestone", Vector3(0, 0.008, -0.3), Vector2(9.4, 8.6), 2.0)
	_tile("t1_forest_floor", Vector3(6.4, 0.009, -0.6), Vector2(3.35, 8), 1.0)
	_box(Vector3(-6.1, -0.04, -0.4), Vector3(2.7, 0.10, 6), _colour(Color("74573a")))
	_tile("t2_wood_planks", Vector3(-6.1, 0.015, -0.4), Vector2(2.7, 6), 2.0)
	_wagon(Vector3(-2.6, 0.01, -1.4), PI / 2.0)
	var donkey := _place(_model("donkey.glb"), Vector3(1.4, 0.01, -1.4), Vector3.ONE * DONKEY_SCALE, PI / 2.0)
	for child in donkey.find_children("*", "AnimationPlayer", true, false):
		if child.has_animation("Idle"):
			child.get_animation("Idle").loop_mode = Animation.LOOP_LINEAR
			child.play("Idle")
			child.advance(0.0)
			break
	_player(Vector3(0, 0.01, 0.8), 2.65)
	_legend("M3 · 1.58 m to the mule’s ear tips     /     T1 · 2 m cobbles and 1 m leaf litter     /     T2 · 2 m timber")
