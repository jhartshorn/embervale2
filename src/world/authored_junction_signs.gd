extends Node3D

const LOAD_RADIUS := 105.0
const RELEASE_RADIUS := 148.0
const SIGN_FONT := preload("res://assets/fonts/Barlow-Regular.ttf")
const INK := Color("292b25")
const PAPER := Color("f5edcf")
const PINE := Color("705c43")
const SANDALWOOD := Color("8d624d")
const SLATE := Color("55575a")

# Each arrow uses the first control point of the road leaving the fork.
# The separate post positions keep the signs beside the mapped road tread.
const JUNCTIONS := [
	[Vector2(25, 9), Vector2(31, -1), [
		["Alder Bridge", Vector2(49, 33)], ["Mirecross via Saltfen", Vector2(17, 42)],
		["Wayfarer’s Rest", Vector2(0, 0)]]],
	[Vector2(-355, 200), Vector2(-353, 187), [
		["Saltfen Causeway", Vector2(-468, 220)], ["Wayfarer’s Rest", Vector2(-298, 169)]]],
	[Vector2(-501, -425), Vector2(-495, -437), [
		["Briarstead · forest road", Vector2(-605, -480)], ["Alder Hollow", Vector2(-451, -364)]]],
	[Vector2(-1024, 180), Vector2(-1016, 166), [
		["Briarstead", Vector2(-1080, 55)], ["Saltfen Causeway", Vector2(-920, 220)]]],
	[Vector2(-1750, -900), Vector2(-1754, -912), [
		["Brackenfold via Larchglass", Vector2(-1870, -986)], ["Mirecross", Vector2(-1690, -688)],
		["Alder Hollow", Vector2(-1610, -820)]]],
	[Vector2(-1910, -1125), Vector2(-1921, -1137), [
		["Larchglass Grove", Vector2(-2030, -1135)], ["Brackenfold · upper road", Vector2(-1840, -1270)],
		["Briarstead", Vector2(-1870, -986)]]],
	[Vector2(-1600, -1540), Vector2(-1591, -1553), [
		["Stillmere · west shore", Vector2(-1405, -1490)], ["Windmere via Bellwether", Vector2(-1710, -1670)],
		["Briarstead · upper road", Vector2(-1680, -1370)]]],
	[Vector2(-690, -1480), Vector2(-694, -1494), [
		["Stillmere Outlook", Vector2(-560, -1528)], ["Reedharbor via the dam", Vector2(-520, -1350)],
		["Brackenfold", Vector2(-874, -1510)]]],
	[Vector2(-1300, -2520), Vector2(-1305, -2535), [
		["Highwater · upper road", Vector2(-1060, -2770)], ["Stillmere Outlook", Vector2(-1070, -2560)],
		["Bellwether Tor", Vector2(-1490, -2455)]]],
	[Vector2(920, -1300), Vector2(914, -1314), [
		["Highwater · east shore", Vector2(945, -1420)], ["Glasswell · dune road", Vector2(1098, -1310)],
		["Brackenfold via the dam", Vector2(690, -1234)], ["Sunken Fane", Vector2(979, -1190)]]],
	[Vector2(610, -2970), Vector2(602, -2983), [
		["Highwater Headworks", Vector2(635, -2994)], ["Reedharbor · east shore", Vector2(774, -2850)],
		["Windmere", Vector2(302, -2860)]]],
	[Vector2(1435, -1195), Vector2(1448, -1191), [
		["Glasswell", Vector2(1560, -1320)], ["Dunewatch · salt road", Vector2(1510, -1115)],
		["Reedharbor", Vector2(1280, -1205)]]],
	[Vector2(2090, -1990), Vector2(2098, -1986), [
		["Broken Sundial", Vector2(2230, -2100)], ["Reedharbor", Vector2(1957, -1805)]]],
	[Vector2(2550, -1050), Vector2(2561, -1057), [
		["Broken Sundial · dune road", Vector2(2475, -1265)], ["Reedharbor · salt road", Vector2(2390, -995)],
		["Tidewatch · coast road", Vector2(2465, -813)]]],
]

var geography: RefCounted
var _active := {}
var _materials := {}
var _arrow: ArrayMesh
var _pole: BoxMesh


func update_nearby(point: Vector2, immediate: bool = false) -> void:
	for index: int in _active.keys():
		var marker: Vector2 = JUNCTIONS[index][1]
		if marker.distance_squared_to(point) > RELEASE_RADIUS * RELEASE_RADIUS:
			var post: Node3D = _active[index]
			remove_child(post)
			post.queue_free()
			_active.erase(index)
	for index in JUNCTIONS.size():
		if _active.has(index): continue
		var marker: Vector2 = JUNCTIONS[index][1]
		if marker.distance_squared_to(point) <= LOAD_RADIUS * LOAD_RADIUS:
			_mount(index)
			if not immediate: break


func _mount(index: int) -> void:
	var record: Array = JUNCTIONS[index]
	var junction: Vector2 = record[0]
	var marker: Vector2 = record[1]
	var branches: Array = record[2]
	var post := Node3D.new()
	post.name = "RoadJunction"
	post.position = Vector3(marker.x, geography.height_at(marker.x, marker.y) - 0.1, marker.y)
	var biome: String = geography.biome_at(marker.x, marker.y)
	var wood := SANDALWOOD if biome == "desert" else (SLATE if biome == "upland" else PINE)
	var top := 1.66 + (branches.size() - 1) * 0.70
	if _pole == null:
		_pole = BoxMesh.new()
		_pole.size = Vector3(0.19, 1, 0.18)
	_mesh(post, _pole, Vector3(0, (top + 0.19) * 0.5, 0), wood).scale.y = top + 0.19
	if _arrow == null: _arrow = _arrow_mesh()
	for n in branches.size():
		var branch: Array = branches[n]
		var direction: Vector2 = (branch[1] - junction).normalized()
		var height := top - n * 0.70
		var at := Vector3(direction.x * 0.88, height, direction.y * 0.88)
		var signboard := _mesh(post, _arrow, at, wood.lightened(0.15 if n % 2 == 0 else 0.04))
		signboard.rotation.y = atan2(-direction.y, direction.x)
		_label(post, at, branch[0])
	_active[index] = post
	add_child(post)


func _label(post: Node3D, at: Vector3, destination: String) -> void:
	var label := Label3D.new()
	label.position = at + Vector3.UP * 0.20
	label.text = destination
	label.font = SIGN_FONT
	label.font_size = 27
	label.pixel_size = 0.011
	label.outline_size = 6
	label.modulate = PAPER
	label.outline_modulate = INK
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.visibility_range_end = 48.0
	post.add_child(label)


func _mesh(post: Node3D, mesh: Mesh, at: Vector3, colour: Color) -> MeshInstance3D:
	if not _materials.has(colour):
		var material := StandardMaterial3D.new()
		material.albedo_color = colour
		material.roughness = 0.92
		_materials[colour] = material
	var detail := MeshInstance3D.new()
	detail.mesh = mesh
	detail.position = at
	detail.material_override = _materials[colour]
	detail.visibility_range_end = 75.0
	post.add_child(detail)
	return detail


static func _arrow_mesh() -> ArrayMesh:
	var outline := PackedVector2Array([Vector2(-1.16, -0.13), Vector2(0.69, -0.13),
		Vector2(0.69, -0.22), Vector2(1.16, 0), Vector2(0.69, 0.22),
		Vector2(0.69, 0.13), Vector2(-1.16, 0.13)])
	var triangles := Geometry2D.triangulate_polygon(outline)
	var face := SurfaceTool.new()
	face.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in [-0.058, 0.058]:
		for n in triangles.size():
			var index: int = triangles[triangles.size() - n - 1] if z > 0 else triangles[n]
			var point := outline[index]
			face.add_vertex(Vector3(point.x, point.y, z))
	for n in outline.size():
		var from := outline[n]
		var to := outline[(n + 1) % outline.size()]
		var a := Vector3(from.x, from.y, -0.058)
		var b := Vector3(to.x, to.y, -0.058)
		var c := Vector3(to.x, to.y, 0.058)
		var d := Vector3(from.x, from.y, 0.058)
		for point: Vector3 in [a, d, b, d, c, b]: face.add_vertex(point)
	face.generate_normals()
	return face.commit()
