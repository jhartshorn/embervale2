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
	var seeded := Generator.seeded_layout(manifest)
	var curve_period := 38.0
	var width_period := 29.0
	var bend := MAX_OFFSET
	var width_change := MAX_WIDTH_CHANGE
	if seeded:
		curve_period = 28.0 + float(Generator.draw(seed, "district-river-v1", "curve-period") % 27)
		width_period = 23.0 + float(Generator.draw(seed, "district-river-v1", "width-period") % 21)
		bend = 4.0 + float(Generator.draw(seed, "district-river-v1", "bend") % 41) * 0.1
		width_change = 1.6 + float(Generator.draw(seed, "district-river-v1", "width") % 13) * 0.1
	var rows: Array[Vector2] = []
	for i in int((Z_MAX - Z_MIN) / STEP) + 1:
		var z = Z_MIN + i * STEP
		var nearest = INF
		for crossing in crossing_z: nearest = minf(nearest, absf(z - crossing))
		# Flat, centred approaches protect the fixed bridge and wagon routes.
		var blend = smoothstep(14.0, 45.0, nearest)
		var center = bend * sin(z / curve_period + phase) * blend
		var half_width = HALF_WIDTH + width_change * sin(z / width_period + width_phase) * blend
		if seeded:
			# Preserve the marked dry approaches to the two freight routes.
			var bank_limit: float = HALF_WIDTH + 7.0 * blend
			rows.append(Vector2(maxf(-bank_limit, center - half_width), minf(bank_limit, center + half_width)))
			continue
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
