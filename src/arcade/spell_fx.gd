extends Node3D

const SPELL_SHADER = preload("res://src/arcade/spell_fx.gdshader")
const COLORS := {
	"lantern": Color("ffc574"), "cheese": Color("eab045"), "bell": Color("51cfff"),
	"turnip": Color("f075ff"), "thunder": Color("a68aff"),
	"wide_sweep": Color("8beb95"), "focused_bolt": Color("ff9db7"),
}
const DURATION := {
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
		_draw_cast(effect, progress, motion)
	if not orbit.is_empty():
		var count: int = orbit.targets
		var radius: float = orbit.radius
		for index in count:
			var angle := orbit_angle(elapsed, index, count)
			var point := caster + Vector2.from_angle(angle) * radius * 0.77
			_seal(point, 0.52, angle, COLORS.cheese, 0.55, 0.045)
	_traces.visible_instance_count = _trace_count
	_seals.visible_instance_count = _seal_count


static func orbit_angle(elapsed: float, index: int, count: int) -> float:
	return elapsed * 3.4 + TAU * index / count


func _draw_cast(effect: Cast, progress: float, motion: bool) -> void:
	var color: Color = COLORS[effect.spell]
	var fade := 1.0 - smoothstep(0.22, 1.0, progress)
	var sweep := progress if motion else 1.0
	var angle := sweep * 0.72
	var origin := effect.origin
	var radius := effect.range_radius
	match effect.spell:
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
		"cheese":
			_seal(origin, radius * lerpf(0.72, 1.0, sweep), -angle, color, fade * 0.78, 0.14)
			for target in effect.targets:
				_flare(target, 0.64, angle, color, fade * 0.75, 0.66)
		"bell", "wide_sweep":
			_seal(origin, radius * lerpf(0.36, 1.0, sweep), angle, color, fade * 0.86, 0.15)
			_seal(origin, radius * lerpf(0.12, 0.84, sweep), -angle, color, fade * 0.56, 0.11)
			_flare(origin, 1.25 + sweep * 0.6, angle, color, fade * 0.85, 0.77)
		"turnip":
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
	pool.custom_aabb = AABB(Vector3(-55, -1, -55), Vector3(110, 6, 110))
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
