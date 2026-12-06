extends SceneTree

# An in-memory Mac playtest using the campaign player, combat and enemy actors.
const CampaignWorld = preload("res://src/world/campaign_world.gd")
const CampaignSession = preload("res://src/game/campaign_session.gd")
const CampaignEnemies = preload("res://src/world/campaign_enemies.gd")
const Player = preload("res://src/player/player.gd")
const Router = preload("res://src/input/router.gd")
const Soundscape = preload("res://src/audio/soundscape.gd")
const CombatHud = preload("res://src/app/combat_hud.gd")
const HeartMeter = preload("res://src/app/heart_meter.gd")
const FONT = preload("res://assets/fonts/Barlow-Regular.ttf")
const GROUND = preload("res://assets/scenery/ground/cozy_forest_floor.png")
const KINDS = ["skirmisher", "charger", "goblin", "ogre", "troll", "wraith"]
const NAMES = ["Skeleton Rogue", "Skeleton Warrior", "Goblin", "Ogre", "Troll", "Wraith"]

class Arena extends CampaignWorld:
	var enemy_labels: Array[Label3D] = []

	func _ready() -> void:
		_create_environment()
		var ground := _box(Vector3(0.0, -0.25, 0.0), Vector3(40.0, 0.5, 40.0), Color("617659"))
		var material := ground.material_override as StandardMaterial3D
		material.albedo_texture = GROUND
		material.uv1_scale = Vector3(16, 16, 16)
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		for side in [-1, 1]:
			_box(Vector3(19.0 * side, 0.65, 0.0), Vector3(0.7, 1.3, 38.0), Color("69776e"))
			_box(Vector3(0.0, 0.65, 19.0 * side), Vector3(38.0, 1.3, 0.7), Color("69776e"))
		for point in [Vector3(-6, 0.8, -9), Vector3(6, 0.8, -8), Vector3(8, 0.8, 6)]:
			_box(point, Vector3(1.3, 1.6, 1.3), Color("68716b"))
		_spawn_player()
		spawn_checked = true

	func _physics_process(delta: float) -> void:
		_update_projectiles(delta)

	func _process(_delta: float) -> void:
		_update_bolt_marker()

	func coastal_hazard(_point: Vector3) -> String:
		return ""

	func is_indoors() -> bool:
		return false

	func _box(point: Vector3, dimensions: Vector3, colour: Color) -> MeshInstance3D:
		var body := StaticBody3D.new()
		body.position = point
		var shape := BoxShape3D.new()
		shape.size = dimensions
		var collider := CollisionShape3D.new()
		collider.shape = shape
		body.add_child(collider)
		var mesh := BoxMesh.new()
		mesh.size = dimensions
		var material := StandardMaterial3D.new()
		material.albedo_color = colour
		var model := MeshInstance3D.new()
		model.mesh = mesh
		model.material_override = material
		body.add_child(model)
		add_child(body)
		return model

	func apply_light(night: bool) -> void:
		session.data.tick = 22 * 60 * 90 if night else 12 * 60 * 90
		sunlight.light_energy = 0.10 if night else 0.80
		sunlight.light_color = Color("bac4e4") if night else REGION_LIGHT[0][0]
		sunlight.rotation_degrees.x = -10.0 if night else -58.0
		environment.environment.ambient_light_energy = 0.32 if night else 0.57
		environment.environment.ambient_light_color = Color("abbdd0") if night else REGION_LIGHT[0][1]
		environment.environment.fog_light_color = Color("99aab4") if night else REGION_LIGHT[0][2]
		environment.environment.fog_density = 0.012 if night else 0.003
		player.lamp.visible = night

	func place_enemies(encounter: int) -> void:
		var right: Vector3 = player.camera.global_basis.x
		var back := right.cross(Vector3.UP)
		if encounter == KINDS.find("wraith") + 1:
			_box(right * 2.7 - back * 3.5 + Vector3.UP * 0.9, Vector3(1.5, 1.8, 1.5), Color("748078"))
		for index in KINDS.size():
			if encounter > 0 and encounter != index + 1: continue
			var enemy := CampaignEnemies.CampaignEnemy.new()
			enemy.world = self
			enemy.kind = KINDS[index]
			enemy.id = "preview/%s" % enemy.kind
			enemy.roaming = true
			var line_position := (float(index) - 2.5) * 3.0 if encounter == 0 else 0.0
			enemy.position = right * line_position - back * (4.0 if encounter == 0 else 6.0) + Vector3.UP * 0.1
			enemy.rotation.y = atan2(back.x, back.z)
			add_child(enemy)
			enemies.append(enemy)
			var label := Label3D.new()
			label.text = NAMES[index].trim_prefix("Skeleton ")
			label.font = FONT
			label.font_size = 30
			label.outline_size = 7
			label.pixel_size = 0.017
			label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			label.no_depth_test = true
			add_child(label)
			label.position = enemy.position - back * 1.9 + Vector3.UP * 0.15
			enemy_labels.append(label)

	func show_labels(visible_labels: bool) -> void:
		for label: Label3D in enemy_labels:
			label.visible = visible_labels

class Preview extends Node:
	var world: Arena
	var session: RefCounted
	var router := Router.new()
	var audio: Node
	var settings := {"volume": 0.38}
	var autosave_pending := false
	var started := false
	var defeated := false
	var dark := false
	var encounter := 0
	var calling := "Fighter"
	var heading: Label
	var message: Label
	var hearts: Control
	var combat_hud: Control
	var notice := 0.0

	func _ready() -> void:
		Engine.max_fps = 60
		get_window().title = "Embervale 2 · Enemy roster preview"
		var canvas := CanvasLayer.new()
		add_child(canvas)
		var panel := PanelContainer.new()
		var background := StyleBoxFlat.new()
		background.bg_color = Color(0.045, 0.065, 0.056, 0.94)
		background.set_content_margin_all(12)
		panel.add_theme_stylebox_override("panel", background)
		canvas.add_child(panel)
		panel.position = Vector2(16, 16)
		var stack := VBoxContainer.new()
		panel.add_child(stack)
		heading = _label(stack, 24)
		var controls := _label(stack, 19)
		controls.text = "[ / ] Encounter    Enter Fight / pause    Home Reset    N Night    Tab Calling"
		var movement := _label(stack, 19)
		movement.text = "WASD Move    Arrows Aim    RMB Guard    F Ability    1 / 2 Shove / Ward"
		message = _label(stack, 19)
		message.custom_minimum_size.y = 23
		hearts = HeartMeter.new()
		hearts.left_aligned = true
		hearts.custom_minimum_size = Vector2(0, 30)
		stack.add_child(hearts)
		combat_hud = CombatHud.new()
		combat_hud.framed = false
		stack.add_child(combat_hud)
		_reset()
		audio = Soundscape.new()
		audio.app = self
		add_child(audio)
		Input.joy_connection_changed.connect(router.joy_connection_changed)

	func _label(parent: Container, size: int) -> Label:
		var label := Label.new()
		label.add_theme_font_override("font", FONT)
		label.add_theme_font_size_override("font_size", size)
		label.add_theme_color_override("font_color", Color("f5efdc"))
		parent.add_child(label)
		return label

	func _reset() -> void:
		if is_instance_valid(world):
			remove_child(world)
			world.queue_free()
		started = false
		defeated = false
		notice = 0.0
		session = CampaignSession.new("00000000", calling)
		session.data.position = [0.0, 0.1, 0.0]
		session.data.yaw = atan2(Player.OUTDOOR_OFFSET.x, Player.OUTDOOR_OFFSET.z)
		world = Arena.new()
		world.app = self
		world.session = session
		world.router = router
		add_child(world)
		world.apply_light(dark)
		world.place_enemies(encounter)
		_refresh_caption()
		if is_instance_valid(audio): audio.update_pause()

	func playing() -> bool:
		return started and not defeated

	func toast(value: String) -> void:
		notice = 2.0
		message.text = value

	func hurt_flash() -> void:
		toast("You were hit.")

	func defeat(_point: Vector3) -> void:
		defeated = true
		_refresh_caption()
		audio.update_pause()

	func _refresh_caption() -> void:
		var label: String = "Mixed pack" if encounter == 0 else NAMES[encounter - 1]
		heading.text = "%s · %s · %s" % [label, calling, "Night" if dark else "Day"]
		if defeated: message.text = "Defeated. Press Home to reset."
		elif started: message.text = ""
		else: message.text = "Press Enter to fight."
		world.show_labels(not started and not defeated)

	func _input(event: InputEvent) -> void:
		if world == null: return
		if event is InputEventKey and event.pressed and not event.echo:
			match event.physical_keycode:
				KEY_BRACKETLEFT, KEY_BRACKETRIGHT:
					encounter = posmod(encounter + (-1 if event.physical_keycode == KEY_BRACKETLEFT else 1), KINDS.size() + 1)
					_reset.call_deferred()
					return
				KEY_HOME:
					_reset.call_deferred()
					return
				KEY_N:
					dark = not dark
					world.apply_light(dark)
					_refresh_caption()
					return
				KEY_TAB:
					calling = "Mage" if calling == "Fighter" else "Fighter"
					_reset.call_deferred()
					return
				KEY_ENTER:
					if not defeated:
						started = not started
						_refresh_caption()
						audio.update_pause()
					return
				KEY_ESCAPE:
					get_tree().quit()
					return
		var action: String = router.parse(event, false)
		if playing() and not action.is_empty(): world.player.action(action)

	func _physics_process(delta: float) -> void:
		if not playing(): return
		session.advance()
		router.triggers()
		if notice > 0.0:
			notice -= delta
			if notice <= 0.0: message.text = ""
		if world.enemies.is_empty():
			message.text = "Encounter cleared. Home resets the fight."

	func _process(_delta: float) -> void:
		if session == null: return
		hearts.set_health(session.data.hp, session.max_hp())
		var avatar: CharacterBody3D = world.player
		var resource: String = "magicka" if calling == "Mage" else "stamina"
		combat_hud.update_status(calling, session.data[resource], 100, router.hint("primary"),
			router.hint("heavy"), avatar.combat_cost("heavy"), 1.0)

func _initialize() -> void:
	call_deferred("_show")

func _show() -> void:
	var preview := Preview.new()
	root.add_child(preview)
	var args := OS.get_cmdline_user_args()
	if "--capture" in args:
		for mode in ["day", "night"]:
			preview.dark = mode == "night"
			preview.world.apply_light(preview.dark)
			preview._refresh_caption()
			if not await _capture(mode):
				quit(1)
				return
	if "--capture-tells" in args:
		for kind: String in ["ogre", "wraith"]:
			if not await _capture_tell(preview, kind):
				quit(1)
				return
	if "--capture" in args or "--capture-tells" in args:
		preview.queue_free()
		for frame in 3: await RenderingServer.frame_post_draw
		quit()

func _capture_tell(preview: Preview, kind: String) -> bool:
	preview.dark = true
	preview.encounter = KINDS.find(kind) + 1
	preview._reset()
	preview.started = true
	preview._refresh_caption()
	var enemy: CharacterBody3D = preview.world.enemies[0]
	for frame in 450:
		await physics_frame
		if enemy.phase == "windup" and enemy.phase_tick == 28:
			preview.started = false
			return await _capture(kind + "-tell")
	push_error("Couldn't reach the " + kind + " windup for capture.")
	return false

func _capture(label: String) -> bool:
	for frame in 6: await RenderingServer.frame_post_draw
	var path := "build/enemy-roster-%s.png" % label
	if root.get_texture().get_image().save_png(path) != OK:
		push_error("Could not write " + path)
		return false
	print("Captured ", path)
	return true
