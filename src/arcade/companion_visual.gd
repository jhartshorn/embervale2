extends MeshInstance3D
## The field bird, shrine statuettes and collection portraits all use the same
## plumage and equipment. The profile view shows the face, the overhead view
## shows the crest, wing markings and cargo.

const Parts = preload("res://src/arcade/landmarks.gd")
const Power = preload("res://src/arcade/companion_power.gd")
const FEATHERS := Color("ffe8ac")
const GOLD := Color("ffc145")
const INK := Color("302038")
const FONT = preload("res://assets/fonts/Barlow-Regular.ttf")
var _form := ""
var _previous := Vector2.INF


func sync(point: Vector2, facing: Vector2, elapsed: float, motion: bool, grown: bool, form: String) -> void:
	visible = point.is_finite()
	if not visible:
		_previous = Vector2.INF
		return
	if mesh == null or _form != form:
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh = _bird(form)
		_form = form
	var bearing := facing
	if form == "war" and _previous.is_finite() and point.distance_squared_to(_previous) > 0.05:
		bearing = _previous.direction_to(point)
	_previous = point
	var beat := sin(elapsed * 9.0) if motion else 0.0
	position = Vector3(point.x, 0.27 + 0.09 * beat, point.y)
	rotation = Vector3(beat * 0.07, atan2(bearing.x, bearing.y), beat * 0.05)
	scale = Vector3.ONE * (1.0 if grown else 0.74)


static func _bird(form: String) -> Mesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var round := Parts._round(true)
	var box := BoxMesh.new()
	var plumage := FEATHERS if form.is_empty() else Color("fff4d9")
	var trim: Color = GOLD if form.is_empty() else Power.FORMS[form].color
	var accent := trim.darkened(0.4)
	# Pear-shaped body, arched neck, swept tail and two-tone bill.
	Parts._part(s, round, Vector3(0, 0.72, -0.12), Vector3(0.62, 0.54, 0.79), plumage)
	Parts._part(s, round, Vector3(0, 0.96, -0.73), Vector3(0.35, 0.20, 0.46), trim)
	Parts._part(s, round, Vector3(0, 1.15, 0.41), Vector3(0.28, 0.60, 0.27), plumage)
	Parts._part(s, round, Vector3(0, 1.58, 0.48), Vector3(0.41, 0.40, 0.43), plumage)
	Parts._part(s, round, Vector3(0, 1.43, 0.91), Vector3(0.23, 0.08, 0.27), Color("bd5327"))
	Parts._part(s, round, Vector3(0, 1.51, 0.91), Vector3(0.25, 0.10, 0.29), Color("ff9b30"))
	for side: int in [-1, 1]:
		Parts._part(s, round, Vector3(0.29 * side, 1.64, 0.76), Vector3(0.073, 0.098, 0.080), INK)
		Parts._part(s, round, Vector3(0.32 * side, 1.68, 0.81), Vector3.ONE * 0.027, Color.WHITE)
		Parts._part(s, round, Vector3(0.27 * side, 0.18, 0.13), Vector3(0.22, 0.09, 0.34), Color("f08a2d"))
		Parts._part(s, round, Vector3(0.52 * side, 0.83, -0.22), Vector3(0.24, 0.37, 0.65), accent, -0.1 * side)
		for i in 3:
			Parts._part(s, round, Vector3((0.63 + i * 0.05) * side, 1.01 - i * 0.13, -0.25 + i * 0.14),
				Vector3(0.135, 0.128, 0.55 - i * 0.09), trim.lightened(0.18 * i), -0.20 * side)
	Parts._part(s, Parts._drum(), Vector3(0, 1.20, 0.41), Vector3(0.34, 0.18, 0.34), accent)
	Parts._part(s, round, Vector3(0, 1.17, 0.74), Vector3.ONE * 0.12, GOLD)
	match form:
		"war":
			# Dark helmet with a swept red horsehair crest.
			Parts._part(s, round, Vector3(0, 1.81, 0.42), Vector3(0.47, 0.33, 0.47), Color("50465d"))
			Parts._part(s, Parts._drum(), Vector3(0, 1.78, 0.44), Vector3(0.50, 0.09, 0.50), GOLD)
			for i in 4:
				Parts._part(s, round, Vector3(0, 2.24 - 0.04 * i * i, 0.49 - 0.29 * i),
					Vector3(0.15, 0.23, 0.32), Color("ed3242").lightened(0.07 * i))
		"guardian":
			var halo := TorusMesh.new()
			halo.inner_radius = 0.49
			halo.outer_radius = 0.61
			halo.rings = 20
			halo.ring_segments = 4
			Parts._part(s, halo, Vector3(0, 2.22, 0.44), Vector3.ONE, GOLD)
			Parts._part(s, round, Vector3(0, 1.19, -0.31), Vector3(0.57, 0.15, 0.58), Color("18797d"))
			Parts._part(s, box, Vector3(0, 1.35, -0.31), Vector3(0.77, 0.09, 0.23), trim)
			Parts._part(s, box, Vector3(0, 1.36, -0.31), Vector3(0.23, 0.09, 0.77), trim)
		"treasure":
			Parts._part(s, Parts._drum(), Vector3(0, 1.84, 0.45), Vector3(0.58, 0.10, 0.58), Color("97532e"))
			Parts._part(s, Parts._drum(0.74), Vector3(0, 1.99, 0.45), Vector3(0.39, 0.30, 0.39), GOLD)
			Parts._part(s, box, Vector3(0, 1.25, -0.36), Vector3(0.93, 0.43, 0.65), Color("733928"))
			Parts._part(s, round, Vector3(0, 1.46, -0.36), Vector3(0.52, 0.23, 0.37), Color("db873c"))
			for side: int in [-1, 1]:
				Parts._part(s, box, Vector3(0.29 * side, 1.37, -0.36), Vector3(0.12, 0.54, 0.69), GOLD)
		"storm":
			for side: int in [-1, 1]:
				Parts._part(s, Parts._drum(0.0), Vector3(0.36 * side, 2.02, 0.42),
					Vector3(0.20, 0.63, 0.21), trim, 0, Vector3(0.25 * side, 0, -0.38))
				Parts._part(s, box, Vector3(0.71 * side, 1.05, -0.25), Vector3(0.18, 0.13, 1.04),
					Color("7d53ec"), -0.70 * side)
				Parts._part(s, box, Vector3(0.98 * side, 1.13, -0.72), Vector3(0.17, 0.11, 0.69),
					trim, 0.55 * side)
		_:
			for i in 3:
				Parts._part(s, round, Vector3(0, 1.99 - i * 0.075, 0.4 - i * 0.12), Vector3(0.10, 0.10, 0.23), GOLD)
	return Parts._finish(s)


static func altar(shrine: MeshInstance3D, form: String) -> void:
	var spec: Dictionary = Power.FORMS[form]
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	Parts._part(s, Parts._drum(), Vector3(0, 0.12, 0), Vector3(1.54, 0.24, 1.54), Parts.SHADE)
	Parts._part(s, Parts._drum(), Vector3(0, 0.26, 0), Vector3(1.45, 0.08, 1.45), spec.color)
	Parts._part(s, Parts._drum(), Vector3(0, 0.32, 0), Vector3(1.24, 0.08, 1.24), Parts.SHADE)
	shrine.mesh = Parts._finish(s)
	var statue := MeshInstance3D.new()
	statue.mesh = _bird(form)
	statue.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	statue.transform = Transform3D(Basis(Vector3.UP, 0.54), Vector3.UP * 0.35)
	shrine.add_child(statue)
	var caption := Label3D.new()
	caption.font = FONT
	caption.name = "Form"
	caption.text = spec.name
	caption.font_size = 44
	caption.outline_size = 12
	caption.pixel_size = 0.019
	caption.modulate = spec.color
	caption.outline_modulate = INK
	caption.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	# Face captions inward so the clock and Dash card stay clear on small screens.
	caption.position = Vector3(0, 0.4, 1.92) if spec.direction.y < 0 else Vector3(0, 4.8, 0)
	shrine.add_child(caption)


static func portrait(form: String, size := 128) -> SubViewportContainer:
	var frame := SubViewportContainer.new()
	frame.custom_minimum_size = Vector2.ONE * size
	frame.stretch = true
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.accessibility_name = Power.FORMS[form].name
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	viewport.msaa_3d = Viewport.MSAA_4X
	frame.add_child(viewport)
	var bird := MeshInstance3D.new()
	bird.mesh = _bird(form)
	viewport.add_child(bird)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.92
	viewport.add_child(camera)
	var focus := Vector3.UP * 1.23
	camera.look_at_from_position(focus + Vector3(3.3, 2.3, 4.5), focus)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-51.0, 68.0, 0.0)
	light.light_energy = 1.20
	viewport.add_child(light)
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("f5eaff")
	env.ambient_light_energy = 0.75
	camera.environment = env
	return frame
