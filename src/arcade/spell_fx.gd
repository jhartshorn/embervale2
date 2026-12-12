extends Node3D

const Parts = preload("res://src/arcade/landmarks.gd")
const SPELL_SHADER = preload("res://src/arcade/spell_fx.gdshader")
const COLORS := {
	"chain": Color("ffd378"), "beam": Color("ffb45e"),
	"wheels": Color("ffe776"), "rolling": Color("ffc455"),
	"echo": Color("85dfff"), "stun": Color("63f7eb"),
	"cluster": Color("f597fd"), "poison": Color("c1fa6e"), "pool": Color("c1fa6e"),
	"storm": Color("ac96ff"), "verdict": Color("e4b9ff"),
	"lantern": Color("ffc574"), "cheese": Color("eab045"), "bell": Color("51cfff"),
	"turnip": Color("f075ff"), "thunder": Color("a68aff"),
	"wide_sweep": Color("8beb95"), "focused_bolt": Color("ff9db7"),
}
const DURATION := {
	"chain": 0.30, "beam": 0.16, "wheels": 0.25, "rolling": 0.24,
	"echo": 0.39, "stun": 0.62, "cluster": 0.34, "poison": 0.49, "pool": 0.46,
	"storm": 0.40, "verdict": 0.36,
	"lantern": 0.29, "cheese": 0.29, "bell": 0.46, "turnip": 0.48, "thunder": 0.33,
	"wide_sweep": 0.45, "focused_bolt": 0.33,
}
const STAR := 0.0
const TURNIP := 0.125
const COMET := 0.25
const LIGHTNING := 0.5
const SEAL := 0.75
const MAX_CASTS := 16
const MAX_TRACES := 80
const MAX_SEALS := 24

class Cast:
	var spell: String
	var origin: Vector2
	var targets: Array[Vector2]
	var range_radius: float
	var duration: float
	var age := 0.0

var wheel := Vector2.INF
var _wheel_model: MeshInstance3D
var _wheel_last := Vector2.INF
var _wheel_spin := 0.0
var _wheel_heading := 0.0
var _casts: Array[Cast] = []
var _traces: MultiMesh
var _seals: MultiMesh
var _trace_count := 0
var _seal_count := 0


func _ready() -> void:
	var material := ShaderMaterial.new()
	material.shader = SPELL_SHADER
	# Enemy warnings remain on top of spell colours when they overlap.
	material.render_priority = -1
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.0, 2.0)
	_traces = _make_pool(plane, MAX_TRACES, material)
	_seals = _make_pool(_seal_mesh(), MAX_SEALS, material)


func cast(spell: String, point: Vector2, targets: Array[Vector2], radius: float) -> void:
	if _casts.size() == MAX_CASTS:
		_casts.pop_front()
	var effect := Cast.new()
	effect.spell = spell
	effect.origin = point
	effect.targets = targets
	effect.range_radius = radius
	effect.duration = DURATION[spell]
	_casts.append(effect)


func sync(delta: float, motion: bool, caster: Vector2, elapsed: float, orbit: Dictionary) -> void:
	_trace_count = 0
	_seal_count = 0
	for index in range(_casts.size() - 1, -1, -1):
		var effect := _casts[index]
		effect.age += delta
		var progress := effect.age / effect.duration
		if progress >= 1.0:
			_casts.remove_at(index)
			continue
		if effect.spell == "beam":
			# Sweep the ray with the caster between damage ticks.
			effect.targets[0] += caster - effect.origin
			effect.origin = caster
		_draw_cast(effect, progress, motion)
	if wheel.is_finite():
		_roll_wheel(motion)
	elif _wheel_last.is_finite():
		_wheel_model.visible = false
		_wheel_last = Vector2.INF
	if not orbit.is_empty():
		var count: int = orbit.targets
		var radius: float = orbit.radius
		for index in count:
			var twin: bool = orbit.get("twin", false)
			var angle := orbit_angle(elapsed, index, count, twin)
			var point := caster + Vector2.from_angle(angle) * radius * orbit_fraction(index, twin)
			_seal(point, 0.52, angle, COLORS.cheese, 0.55, 0.045)
	_traces.visible_instance_count = _trace_count
	_seals.visible_instance_count = _seal_count


func _roll_wheel(motion: bool) -> void:
	if _wheel_model == null:
		_wheel_model = MeshInstance3D.new()
		_wheel_model.mesh = _brie()
		_wheel_model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_wheel_model)
	if _wheel_last.is_finite():
		var travel := wheel - _wheel_last
		if travel.length_squared() > 0.0001:
			_wheel_heading = atan2(travel.x, travel.y)
			_wheel_spin = fmod(_wheel_spin + travel.length() / 0.93, TAU)
		if motion:
			_beam(_wheel_last, wheel, 1.18, COMET, COLORS.rolling, 0.81, 0.0, 0.42)
	_wheel_last = wheel
	_wheel_model.visible = true
	_wheel_model.position = Vector3(wheel.x, 0.96, wheel.y)
	var axle := Basis(Vector3.UP, _wheel_heading) * Basis(Vector3.BACK, -1.04)
	_wheel_model.basis = axle * Basis(Vector3.UP, _wheel_spin if motion else 0.0)
	_seal(wheel, 1.30, 0.0, COLORS.rolling, 0.72, 0.12)


static func _brie() -> Mesh:
	# One baked mesh for the golden rind, ivory cut faces and pitted cheese.
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var round := Parts._drum()
	round.radial_segments = 24
	Parts._part(s, round, Vector3.ZERO, Vector3(0.93, 0.54, 0.93), Color("d87028"))
	Parts._part(s, round, Vector3.ZERO, Vector3(0.94, 0.38, 0.94), Color("fba537"))
	Parts._part(s, round, Vector3.ZERO, Vector3(0.88, 0.57, 0.88), Color("fff2be"))
	Parts._part(s, round, Vector3.ZERO, Vector3(0.79, 0.59, 0.79), Color("ffd657"))
	for index in 5:
		var yaw := index * TAU / 5.0
		var size := 0.15 if index % 2 else 0.09
		var center := Vector3(0.50, 0, 0).rotated(Vector3.UP, yaw)
		Parts._part(s, round, center, Vector3(size, 0.61, size), Color("c97a20"))
	return Parts._finish(s)


static func orbit_fraction(index: int, twin: bool) -> float:
	return (0.40 if index == 0 else 0.84) if twin else 0.77


static func orbit_angle(elapsed: float, index: int, count: int, twin := false) -> float:
	if twin:
		return -elapsed * 5.4 if index == 0 else elapsed * 3.8 + PI * (index - 1)
	return elapsed * 3.4 + TAU * index / count


func _draw_cast(effect: Cast, progress: float, motion: bool) -> void:
	var color: Color = COLORS[effect.spell]
	var fade := 1.0 - smoothstep(0.22, 1.0, progress)
	var sweep := progress if motion else 1.0
	var angle := sweep * 0.72
	var origin := effect.origin
	var radius := effect.range_radius
	match effect.spell:
		"chain":
			var last := origin
			for target in effect.targets:
				_beam(last, target, 0.90, COMET, color, fade, 0.25, 0.87)
				_flare(target, 0.79, angle, color, fade, 0.87)
				last = target
		"beam":
			var end := effect.targets[0]
			_beam(origin, end, radius * 3.8, COMET, color, fade, 0.0, 0.94)
			_beam(end, origin, radius * 3.8, COMET, color, fade, 0.0, 0.94)
			_flare(end, 0.83, angle, color, fade, 0.94)
		"storm", "verdict":
			var verdict := effect.spell == "verdict"
			if not verdict:
				_seal(origin, radius, angle, color, fade * 0.66, 0.14)
			for target in effect.targets:
				var start := target + Vector2(0.4, -4.3) if not verdict else origin
				_beam(start, target, 1.20 if not verdict else 2.1, LIGHTNING, color, fade, 0.31, 0.93)
				_flare(target, 1.48 if verdict else 0.92, angle, color, fade, 0.94)
				if verdict:
					_seal(target, 1.68, -angle, color, fade, 0.13)
		"pool":
			_seal(origin, radius, angle, color, fade * 0.62, 0.12)
			for index in 5:
				var offset := Vector2.from_angle(index * TAU / 5 + angle * 0.36) * radius
				_flare(origin + offset * (0.38 if index % 2 else 0.72), 0.58, angle, color, fade * 0.85, 0.31 + sweep * 0.43)
		"lantern", "thunder", "focused_bolt":
			var lightning := effect.spell != "lantern"
			for index in effect.targets.size():
				var target := effect.targets[index]
				var beam_color := color if index == 0 else color.darkened(0.10)
				var width := 1.25 if lightning else 0.85
				_beam(origin, target, width, LIGHTNING if lightning else COMET, beam_color,
					fade, index * 0.23 + (0.12 if lightning else 0.0), 1.06 if lightning else 0.79)
				_flare(target, 0.63 + sweep * 0.44, angle + index, color, fade * 0.90, 0.83)
				if lightning:
					_seal(target, 0.66 + sweep * 0.54, angle, color, fade * 0.77, 0.13)
			if lightning or effect.targets.size() > 1:
				_flare(origin, 0.73, -angle, color, fade * 0.64, 1.00)
		"cheese", "wheels", "rolling":
			if effect.spell == "wheels":
				_seal(origin, radius * 0.47, angle, color, fade * 0.78, 0.14)
			_seal(origin, radius * lerpf(0.72, 1.0, sweep), -angle, color, fade * 0.78, 0.14)
			for target in effect.targets:
				_flare(target, 0.64, angle, color, fade * 0.75, 0.66)
		"bell", "wide_sweep", "echo", "stun":
			if effect.spell == "stun":
				_seal(origin, radius, -angle, color, fade, 0.13)
			elif effect.spell == "echo":
				_seal(origin, radius * lerpf(1.0, 0.26, sweep), -angle, color, fade * 0.73, 0.11)
			_seal(origin, radius * lerpf(0.36, 1.0, sweep), angle, color, fade * 0.86, 0.15)
			_seal(origin, radius * lerpf(0.12, 0.84, sweep), -angle, color, fade * 0.56, 0.11)
			_flare(origin, 1.25 + sweep * 0.6, angle, color, fade * 0.85, 0.77)
		"turnip", "cluster", "poison":
			var target := effect.targets[0]
			var path_fade := fade * (1.0 - smoothstep(0.1, 0.68, progress))
			_beam(origin, target, 1.45, COMET, color, path_fade * 0.52, 0.92, 1.1)
			if motion and progress < 0.36:
				var flight := progress / 0.36
				var turnip := origin.lerp(target, flight)
				var height := 1.35 + sin(flight * PI) * 1.28
				_trace(turnip, Vector2.ONE * 0.66, flight * TAU, color, TURNIP,
					1.0 - smoothstep(0.72, 1.0, flight), 0.0, height)
			_flare(target, 1.32 + sweep * 0.52, -angle, color, fade, 0.9)
			_seal(target, radius * lerpf(0.6, 1.0, sweep), -angle, color, fade * 0.87, 0.17)
			if motion and progress < 0.7:
				for tip in 4:
					var bearing := tip * TAU / 4.0 + 0.48
					var ember := target + Vector2.from_angle(bearing) * sweep * radius * 0.75
					_flare(ember, 0.34 + (1.0 - sweep) * 0.25, bearing, color, fade * 0.67, 0.54)


func _beam(from: Vector2, target: Vector2, width: float, kind: float, tint: Color,
		intensity: float, phase: float, height: float) -> void:
	var offset := target - from
	var middle := from.lerp(target, 0.5)
	_trace(middle, Vector2(width * 0.5, offset.length() * 0.5), atan2(offset.x, offset.y),
		tint, kind, intensity, phase, height)


func _flare(point: Vector2, size: float, angle: float, tint: Color, intensity: float, height: float) -> void:
	_trace(point, Vector2.ONE * size, angle, tint, STAR, intensity, 0.0, height)


func _trace(point: Vector2, sizes: Vector2, angle: float, tint: Color, kind: float,
		intensity: float, phase: float, height: float) -> void:
	if _trace_count >= MAX_TRACES or intensity < 0.015:
		return
	_set_instance(_traces, _trace_count, point, sizes, angle, tint, Color(kind, intensity, phase, 1), height)
	_trace_count += 1


func _seal(point: Vector2, radius: float, angle: float, tint: Color, intensity: float, height: float) -> void:
	if _seal_count >= MAX_SEALS or intensity < 0.015:
		return
	_set_instance(_seals, _seal_count, point, Vector2.ONE * radius, angle, tint,
		Color(SEAL, intensity, 0.0, 1), height)
	_seal_count += 1


func _set_instance(pool: MultiMesh, index: int, point: Vector2, sizes: Vector2, angle: float,
		tint: Color, params: Color, height: float) -> void:
	var basis := Basis(Vector3.UP, angle) * Basis.from_scale(Vector3(sizes.x, 1.0, sizes.y))
	pool.set_instance_transform(index, Transform3D(basis, Vector3(point.x, height, point.y)))
	pool.set_instance_color(index, tint)
	pool.set_instance_custom_data(index, params)


func _make_pool(mesh: Mesh, count: int, material: Material) -> MultiMesh:
	var pool := MultiMesh.new()
	pool.transform_format = MultiMesh.TRANSFORM_3D
	pool.use_colors = true
	pool.use_custom_data = true
	pool.mesh = mesh
	pool.instance_count = count
	pool.visible_instance_count = 0
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = pool
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return pool


func _seal_mesh() -> ArrayMesh:
	var vertices := PackedVector3Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	for step in 65:
		var chart := float(step) / 64.0
		var heading := Vector2.from_angle(chart * TAU)
		vertices.append(Vector3(heading.x, 0, heading.y) * 0.73)
		vertices.append(Vector3(heading.x, 0, heading.y) * 1.08)
		uv.append(Vector2(chart, 0))
		uv.append(Vector2(chart, 1))
		if step < 64:
			var start := step * 2
			indices.append_array(PackedInt32Array([start, start + 1, start + 2, start + 1, start + 3, start + 2]))
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = vertices
	data[Mesh.ARRAY_TEX_UV] = uv
	data[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	return mesh
