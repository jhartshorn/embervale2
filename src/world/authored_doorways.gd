extends Node3D
## Door positions live in the same rebasing frame as the buildings. The
## casements share a single batch and only the nearest porches cast light.

const Almanac := preload("res://src/game/authored_almanac.gd")
const Home := preload("res://src/world/authored_home.gd")
const Regional := preload("res://src/world/authored_regional_sites.gd")
const Art := preload("res://src/world/authored_settlement_art.gd")
const Tidewatch := preload("res://src/world/authored_tidewatch_town.gd")
const LOFT := "wayfarers_rest_0"

var doors := {}
var _panes := MultiMeshInstance3D.new()
var _glass := StandardMaterial3D.new()
var _lamps: Array[OmniLight3D] = []
var _sources: Array[Vector3] = []
var _windows: Array[Transform3D] = []
var _near: Array[Dictionary] = []
var _last := Vector2.INF


func _ready() -> void:
	var sites: Dictionary = get_parent().places
	for town: String in Regional.TOWNS:
		var houses: Array = Regional.TOWNS[town].houses
		for i in houses.size():
			var house: Array = houses[i]
			var size: Vector3 = house[1]
			var rise := 0.37 if house[2] == "stilt" else 0.0
			_register(town + "_" + str(i), sites[town] + house[0], size.z * 0.5, house[3],
				Vector2(size.x * 0.5 - 1.0, size.y * 0.57 + rise))
	_register("wayfarers_rest_1", Vector2(-15, -12), 4.5, 0, Vector2(3, 1.57))
	_register("tidewatch_0", sites.tidewatch + Vector2(-4.5, -10), 4.5, 0, Vector2(3, 1.57))
	for i in Tidewatch.HOUSES.size():
		var house: Array = Tidewatch.HOUSES[i]
		var size: Vector3 = house[1]
		_register("tidewatch_" + str(i + 1), sites.tidewatch + house[0], 0.0, house[3],
			Vector2(size.x * 0.5 - 1.0, size.y * 0.57))
	_register("alder_hollow_0", sites.alder_hollow + Vector2(-9.5, 0.3), 3.24, PI / 2.0)
	_register("brine_head_0", Vector2(887, 108.7), 1.76)
	_register("windmere_mill", sites.windmere + Vector2(-13, -9), 1.9)
	_register("dunewatch_west", sites.dunewatch + Vector2(-17, -12), 1.925)
	_register("dunewatch_east", sites.dunewatch + Vector2(8, -10), 1.925)
	_register("highwater_tower", sites.highwater + Vector2(-9, -16), 2.155)
	_inn(get_parent().inn)
	_glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = BoxMesh.new()
	batch.instance_count = _windows.size()
	_panes.multimesh = batch
	_panes.material_override = _glass
	_panes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_panes)
	for i in 4:
		var lamp := OmniLight3D.new()
		lamp.light_color = Color("ffb360")
		lamp.omni_range = 6.7
		lamp.hide()
		add_child(lamp)
		_lamps.append(lamp)


func _register(id: String, centre: Vector2, depth: float, turn := 0.0, window := Vector2.ZERO) -> void:
	var basis := Basis(Vector3.UP, turn)
	var face: Vector3 = get_parent().ground(centre) + basis.z * depth
	var entry := face + basis.z * 0.35
	doors[id] = {"id": id, "entry": entry, "at": Vector2(entry.x, entry.z), "normal": Vector2(basis.z.x, basis.z.z)}
	_sources.append(face + basis * Vector3(-0.7, 1.83, 1.05))
	if window != Vector2.ZERO: _casements(face, basis, window, depth == 4.5)


func _casements(face: Vector3, turn: Basis, window: Vector2, large: bool) -> void:
	var scale_factor := 1.57 if large else 1.0
	var size := Vector3(0.25, 0.19, 0.025) * scale_factor
	for side in [-1, 1]:
		var centre := face + turn * Vector3(side * window.x, window.y, 0.115)
		for x in [-1, 1]:
			for y in [-1, 1]:
				var offset := Vector3(x * 0.169, y * 0.144, 0) * scale_factor
				_windows.append(Transform3D(turn.scaled_local(size), centre + turn * offset))


func _inn(inn: Node3D) -> void:
	var art := Art.new(inn)
	# A half-flight up the east wall, with brass-capped banisters.
	for i in 8:
		var at := Vector3(2.95, 0.16 + 0.23 * i, -0.92 - i * 0.40)
		art.box(at, Vector3(1.77, 0.26, 0.42), Color("915536"), Basis.IDENTITY, 2)
		art.box(at + Vector3(0, 0.11, 0.2), Vector3(1.8, 0.07, 0.055), Color("d9a354"))
		if i % 2 == 0:
			art.box(at + Vector3(-0.85, 0.42, 0), Vector3(0.12, 1.0, 0.12), Color("533425"))
	art.box(Vector3(2.1, 1.88, -2.28), Vector3(0.15, 0.14, 3.6), Color("66422a"), Basis(Vector3.RIGHT, 0.52))
	art.solid(Vector3(2.95, 1, -2.32), Vector3(1.76, 2, 3.15))
	art.box(Vector3(0, 0.095, 0), Vector3(1.78, 0.035, 7.75), Color("aa4330"))
	for x in [-0.79, 0.79]:
		art.box(Vector3(x, 0.12, 0), Vector3(0.07, 0.018, 7.56), Color("edbb7d"))
	for z in [-2.5, 0.0, 2.5]:
		art.box(Vector3(-2.45, 0.96, z), Vector3(0.62, 0.04, 1.32), Color("bb4833"))
		for x in [-3.05, -1.92]:
			art.oval(Vector3(x, 1.0, z), Vector3(0.24, 0.05, 0.21), Color("ffdfa3"))
			art.box(Vector3(x, 1.06, z + 0.35), Vector3(0.13, 0.22, 0.13), Color("b77839"))
	art.finish()
	_register(LOFT, Vector2(-1.05, -10.75), 0)
	var front := inn.position + Vector3(0, 0, 4.5)
	_casements(front, Basis.IDENTITY, Vector2(3, 1.57), true)
	_sources.append(front + Vector3(-1.15, 1.8, 1.1))
	_sources.append(get_parent().ground(Vector2(6, -2), 1.9))


func update_nearby(point: Vector2, minutes: float) -> void:
	var glow := 1.0 - Almanac.daylight(minutes)
	_panes.visible = glow > 0.01
	if _panes.visible: _glass.albedo_color = Color(1.0, 0.72, 0.31, glow * 0.88)
	if _last.distance_squared_to(point) >= 36.0:
		_last = point
		_near.clear()
		for door: Dictionary in doors.values():
			if point.distance_squared_to(door.at) < 100.0: _near.append(door)
		var here := Vector3(point.x, 0, point.y)
		var count := 0
		for pane: Transform3D in _windows:
			if here.distance_squared_to(Vector3(pane.origin.x, 0, pane.origin.z)) > 82.0 * 82.0: continue
			_panes.multimesh.set_instance_transform(count, pane)
			count += 1
		_panes.multimesh.visible_instance_count = count
		var close: Array[Vector3] = []
		for source in _sources:
			if point.distance_squared_to(Vector2(source.x, source.z)) < 48.0 * 48.0: close.append(source)
		here.y = get_parent().ground(point).y
		close.sort_custom(func(a: Vector3, b: Vector3): return a.distance_squared_to(here) < b.distance_squared_to(here))
		for i in _lamps.size():
			_lamps[i].visible = i < close.size()
			if i < close.size(): _lamps[i].position = close[i]
	for lamp in _lamps: lamp.light_energy = glow * 2.25


func targets(point: Vector2) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for door in _near:
		var delta: Vector2 = point - door.at
		if delta.length_squared() > 4.5 or delta.dot(door.normal) < -0.3: continue
		var verb := "Climb to " if door.id == LOFT else "Enter "
		result.append({"id": "door_" + door.id, "position": to_global(door.entry),
			"prompt": verb + Home.title(door.id)})
	return result
