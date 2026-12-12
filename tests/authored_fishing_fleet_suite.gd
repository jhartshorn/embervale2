extends SceneTree
## Run with --headless --script res://tests/authored_fishing_fleet_suite.gd

const Geography := preload("res://src/world/authored_geography.gd")
const Harbour := preload("res://src/world/authored_harbour.gd")
const Fleet := preload("res://src/world/authored_fishing_fleet.gd")

var geo := Geography.new()
var fleet := Fleet.new()
var decks: Array[Rect2] = []
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, note: String) -> void:
	if not ok and not failures.has(note): failures.append(note)


func _run() -> void:
	root.add_child(fleet)
	_check(not fleet.is_processing() and fleet.get_child_count() == 0, "No distant activity")
	fleet.set_signal(true)
	fleet.set_active(true)
	_check(fleet.is_processing() and fleet.get_child_count() == 2, "Two batches in port")
	_check(fleet._sails.visible_instance_count == 6, "Restored signal brings home the green sail")
	fleet.set_signal(false)
	_check(fleet._sails.visible_instance_count == 5, "Local crews fish before the signal quest")
	for path: Array in Harbour.WALKWAYS:
		for i in range(1, path.size()):
			var a: Vector3 = path[i - 1]
			var b: Vector3 = path[i]
			var area := Rect2(Vector2(a.x, a.z), Vector2(b.x - a.x, b.z - a.z)).abs()
			var edge := Harbour.WIDTH * 0.5
			if a.x == b.x: decks.append(area.grow_individual(edge, 0, edge, 0))
			else: decks.append(area.grow_individual(0, edge, 0, edge))
	decks.append(Rect2(Harbour.LIGHT.x - 4, Harbour.LIGHT.z - 4, 8, 8))
	for i in Fleet.BERTHS.size():
		_check(_afloat(Fleet.mooring(i)), "Clear berth %d" % i)
	_check_courses()
	fleet.motion = 0.5
	fleet._process(1.0)
	_check(is_equal_approx(fleet._elapsed, 0.5), "Reduced motion slows the passage")
	fleet.motion = 0.0
	_check(not fleet.is_processing() and fleet._coat.get_shader_parameter("motion") == 0.0, "Motion off")
	fleet.set_active(false)
	fleet.motion = 1.0
	_check(not fleet.is_processing() and not fleet.visible, "Leaving port stops updates")
	fleet.set_active(true)
	_check(fleet.get_child_count() == 2 and fleet.is_processing(), "Revisit reuses both batches")
	for note in failures: printerr("FAIL · " + note)
	print("Fishing fleet · %d failures" % failures.size())
	quit(int(not failures.is_empty()))


func _check_courses() -> void:
	# Cover a full circuit of every course, including the turn across its seam.
	# The dummy headless renderer does not retain MultiMesh instance transforms.
	var in_port := false
	var offshore := false
	for step in 351:
		var seconds := step * 0.2
		for i in Fleet.SAILINGS.size():
			var at := fleet.pose(i, seconds)
			var next := fleet.pose(i, seconds + 0.2)
			var delta := next.origin - at.origin
			_check(_afloat(at), "Clear course %d" % i)
			_check(delta.length() > 0.2 and delta.length() < 0.6 and delta.dot(-at.basis.z) > 0.0,
				"Forward progress on course %d" % i)
			_check(at.basis.z.angle_to(next.basis.z) < 0.25, "Continuous steering on course %d" % i)
			for j in i:
				_check(at.origin.distance_to(fleet.pose(j, seconds).origin) > 6.0, "Separate traffic")
			for j in Fleet.BERTHS.size():
				_check(at.origin.distance_to(Fleet.mooring(j).origin) > 6.0, "Clear moorings")
			if i == 0:
				in_port = in_port or at.origin.z < 166
				offshore = offshore or at.origin.z > 200
	_check(in_port and offshore, "Channel connects the docks to open water")


func _afloat(at: Transform3D) -> bool:
	for offset: Vector3 in Fleet.Boat.RAIL:
		for side in [-1, 1]:
			var p := at * Vector3(offset.x * side, 0, offset.z)
			if geo.water_level(p.x, p.z) != 0.0 or geo.height_at(p.x, p.z) > -0.34: return false
			for deck in decks:
				if deck.has_point(Vector2(p.x, p.z)): return false
	return true
