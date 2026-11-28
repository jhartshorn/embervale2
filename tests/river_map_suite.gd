extends SceneTree

const Generator = preload("res://src/world/generator.gd")
const River = preload("res://src/world/river.gd")
const MapWater = preload("res://src/app/map_water.gd")
const Session = preload("res://src/game/session.gd")
var checks = 0
var failures: Array[String] = []

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures.append(label); printerr("FAIL · " + label)

func project(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)

func _initialize() -> void:
	for seed in ["00000000", "00000001"]:
		var manifest = Generator.make(seed)
		var profile = River.create(manifest)
		var points = MapWater.outline(profile, project)
		check(points.size() == 182, seed + " map uses every bank sample")
		var matching = true
		for i in 91:
			var z = -180.0 + float(i) * 4.0
			var edges = River.edges(profile, z)
			if not points[i].is_equal_approx(Vector2(edges.x, z)) or not points[181-i].is_equal_approx(Vector2(edges.y, z)): matching = false
		check(matching, seed + " map matches the exact world bank samples")
		var bounds = Rect2(-12, -50, 24, 100)
		var clipped = MapWater.polygons(profile, bounds, project)
		var valid = not clipped.is_empty()
		for polygon in clipped:
			for p in polygon:
				if not bounds.grow(0.01).has_point(p): valid = false
		check(valid, seed + " map water clips to the viewport")
		var session = Session.new(seed)
		session.data.cargo = "player"
		var probe_z = 136.0
		var east = River.edges(profile, probe_z).y
		session.data.position = [east - 0.1, 0.1, probe_z]
		check(session._delivery_topic() == "carry_grain", seed + " quest does not treat water as east bank")
		session.data.position = [east + 0.1, 0.1, probe_z]
		check(session._delivery_topic() == "hand_over", seed + " quest recognizes the actual east bank")
	print("RIVER_MAP_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
