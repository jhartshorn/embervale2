extends Node3D
## Two batches for all craft. Only the working boats need course updates.
## Moorings, routes and sea level are local to the rebasing surface.

const Boat := preload("res://src/world/authored_fishing_boat.gd")
const Waterline := preload("res://src/world/authored_fishing_boat.gdshader")
const BERTHS := [
	Vector3(663.4, 0.06, 158.3), Vector3(658.7, 3.05, 178),
	Vector3(687.6, 3.20, 168), Vector3(694, 1.61, 175.3),
]
# Map point and tangent handle at each mark. A common course keeps the
# boats spaced through the narrow mouth, even when the last one comes home.
const CHANNEL := [
	Vector4(672, 166, 0, 4.6), Vector4(672, 192, 0, 11),
	Vector4(690, 216, 10, 0), Vector4(698, 206, 0, -9),
	Vector4(679, 183, 0, -9), Vector4(679, 166, 0, -4.6),
	Vector4(672, 166, 0, 4.6),
]
const WEST_BANK := [
	Vector4(634, 225, 7, -15), Vector4(657, 206, 9, 0),
	Vector4(650, 226, -11, 11), Vector4(634, 225, 7, -15),
]
const EAST_BANK := [
	Vector4(707, 201, 0, -10), Vector4(733, 186, 13, 0),
	Vector4(732, 205, -16, 6), Vector4(707, 201, 0, -10),
]

# Route, speed, initial fraction, scale and colours. The green sail is
# Iona’s brother, who can return once the Brine Head passage is lit.
enum { INLET, WEST, EAST }
const SAILINGS := [
	[INLET, 2.05, 0.96, 0.90, Color("c84627")],
	[INLET, 2.05, 0.29, 1.08, Color("8352ac")],
	[INLET, 2.05, 0.63, 0.84, Color("ec9224")],
	[WEST, 1.74, 0.35, 1.06, Color("4575ae")],
	[EAST, 2.48, 0.76, 1.16, Color("a42d43")],
	[INLET, 2.05, 0.79, 1.00, Color("438560")],
]

var motion := 1.0:
	set(value):
		if motion == value: return
		motion = clampf(value, 0.0, 1.0)
		if _sails:
			_coat.set_shader_parameter("motion", motion)
			set_process(visible and motion > 0.0)
var _sails: MultiMesh
var _coat := ShaderMaterial.new()
var _routes: Array[Curve2D] = []
var _elapsed := 0.0
var _lit := false


func _ready() -> void:
	set_active(false)


func set_active(active: bool) -> void:
	if active and not _sails: _launch()
	visible = active
	set_process(active and motion > 0.0)


func set_signal(lit: bool) -> void:
	_lit = lit
	if _sails:
		_sails.visible_instance_count = SAILINGS.size() if _lit else SAILINGS.size() - 1
		_steer()


func _launch() -> void:
	for marks: Array in [CHANNEL, WEST_BANK, EAST_BANK]:
		_routes.append(_course(marks))
	_coat.shader = Waterline
	_coat.set_shader_parameter("motion", motion)
	var tenders := _batch("MooredSkiffs", false, BERTHS.size())
	for i in BERTHS.size():
		tenders.set_instance_transform(i, mooring(i))
	_sails = _batch("WorkingBoats", true, SAILINGS.size())
	set_signal(_lit)


static func mooring(index: int) -> Transform3D:
	var berth: Vector3 = BERTHS[index]
	var basis := Basis(Vector3.UP, berth.y).scaled(Vector3.ONE * 0.88)
	return Transform3D(basis, Vector3(berth.x, 0, berth.z))


func _batch(title: String, fishing: bool, count: int) -> MultiMesh:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	# Compatibility multiplies vertex colours by the MultiMesh tint.
	batch.use_colors = true
	batch.mesh = Boat.model(fishing)
	batch.instance_count = count
	for i in count:
		# Iona’s brother has a matching jib. The other boats carry white jibs.
		var colour: Color = SAILINGS[i][4]
		colour.a = 1.0 if i == SAILINGS.size() - 1 else 0.0
		batch.set_instance_custom_data(i, colour)
		batch.set_instance_color(i, Color.WHITE)
	var visual := MultiMeshInstance3D.new()
	visual.name = title
	visual.multimesh = batch
	visual.material_override = _coat
	visual.extra_cull_margin = 0.5
	add_child(visual)
	return batch


static func _course(marks: Array) -> Curve2D:
	var curve := Curve2D.new()
	curve.bake_interval = 0.25
	for mark: Vector4 in marks:
		var handle := Vector2(mark.z, mark.w)
		curve.add_point(Vector2(mark.x, mark.y), -handle, handle)
	return curve


func _process(delta: float) -> void:
	_elapsed += delta * motion
	_steer()


func _steer() -> void:
	for i in _sails.visible_instance_count:
		_sails.set_instance_transform(i, pose(i, _elapsed))


func pose(index: int, seconds: float) -> Transform3D:
	var plan: Array = SAILINGS[index]
	var route := _routes[plan[0]]
	var length := route.get_baked_length()
	var at := fposmod(seconds * plan[1] + plan[2] * length, length)
	var p := route.sample_baked(at)
	# Look both ways across the seam to keep the bow steady on tight turns.
	var heading := route.sample_baked(fposmod(at + 0.6, length)) - route.sample_baked(fposmod(at - 0.6, length))
	var basis := Basis(Vector3.UP, atan2(-heading.x, -heading.y)).scaled(Vector3.ONE * plan[3])
	return Transform3D(basis, Vector3(p.x, 0.0, p.y))
