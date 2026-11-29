extends RefCounted

# Demo river geometry. World-space rows are canonical: rendered water, banks,
# terrain edges and maps sample the same piecewise-linear cross-sections. This
# is a single flat demonstration reach, not the full hydrology planner.
const Generator = preload("res://src/world/generator.gd")
const Z_MIN = -180.0
const Z_MAX = 180.0
const STEP = 4.0
const HALF_WIDTH = 14.0
const MAX_OFFSET = 6.0
const MAX_WIDTH_CHANGE = 2.0

static func create(manifest: Dictionary) -> Dictionary:
	var seed: String = manifest.seed
	var crossing_z: Array[float] = []
	for id in ["bridge", "causeway", "footbridge"]:
		crossing_z.append(Generator.position(manifest, id).z)
	var phase = float(Generator.draw(seed, "terrain", "river/curve") % 6284) / 1000.0
	var width_phase = float(Generator.draw(seed, "terrain", "river/width") % 6284) / 1000.0
	var rows: Array[Vector2] = []
	for i in int((Z_MAX - Z_MIN) / STEP) + 1:
		var z = Z_MIN + i * STEP
		var nearest = INF
		for crossing in crossing_z: nearest = minf(nearest, absf(z - crossing))
		# Flat, centred approaches protect the fixed bridge and wagon routes.
		var blend = smoothstep(14.0, 45.0, nearest)
		var center = MAX_OFFSET * sin(z / 38.0 + phase) * blend
		var half_width = HALF_WIDTH + MAX_WIDTH_CHANGE * sin(z / 29.0 + width_phase) * blend
		rows.append(Vector2(center - half_width, center + half_width))
	return {"version": 1, "seed": seed, "crossings": crossing_z, "rows": rows}

static func edges(profile: Dictionary, z: float) -> Vector2:
	var rows: Array = profile.rows
	var scaled = clampf((z - Z_MIN) / STEP, 0.0, float(rows.size() - 1))
	var index = mini(floori(scaled), rows.size() - 2)
	return rows[index].lerp(rows[index + 1], scaled - index)

static func contains(profile: Dictionary, position: Vector3) -> bool:
	if position.z < Z_MIN or position.z > Z_MAX: return false
	var shore = edges(profile, position.z)
	return position.x > shore.x and position.x < shore.y
