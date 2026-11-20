extends RefCounted

# Prototype finite-world drainage planner. Heights and coordinates are integer
# cells/cm; the plan is independent of the order in which terrain is streamed.
# This does not generate water meshes or simulate fluids.
const VERSION = 1
const Generator = preload("res://src/world/generator.gd")

static func _less(a: Dictionary, b: Dictionary) -> bool:
	return a.height < b.height or (a.height == b.height and a.index < b.index)

static func _push(heap: Array, item: Dictionary) -> void:
	heap.append(item)
	var i = heap.size() - 1
	while i > 0:
		var p = (i - 1) >> 1
		if not _less(heap[i], heap[p]): break
		var t = heap[i]; heap[i] = heap[p]; heap[p] = t
		i = p

static func _pop(heap: Array) -> Dictionary:
	var result: Dictionary = heap[0]
	var last: Dictionary = heap.pop_back()
	if heap.is_empty(): return result
	heap[0] = last
	var i = 0
	while true:
		var left = i * 2 + 1
		if left >= heap.size(): break
		var right = left + 1
		var child = right if right < heap.size() and _less(heap[right], heap[left]) else left
		if not _less(heap[child], heap[i]): break
		var t = heap[i]; heap[i] = heap[child]; heap[child] = t
		i = child
	return result

# `heights_cm` is row-major, finite, integer centimeters. Outlets are indices
# into it and are explicit terminal sinks. Empty/invalid input returns {}.
static func plan(origin: Vector2i, width: int, depth: int, heights_cm: Array, outlets: Array) -> Dictionary:
	if width < 1 or depth < 1 or width * depth != heights_cm.size() or outlets.is_empty(): return {}
	var count = width * depth
	for h in heights_cm:
		if not h is int: return {}
	var nodes: Array = []
	var visited = PackedByteArray()
	visited.resize(count)
	for i in count:
		@warning_ignore("integer_division")
		var z = i / width
		nodes.append({"x": origin.x + i % width, "z": origin.y + z, "ground_cm": heights_cm[i], "water_cm": 0, "parent": -2, "rank": -1, "area": 1})
	var heap: Array = []
	for outlet in outlets:
		if not outlet is int or outlet < 0 or outlet >= count: return {}
		if visited[outlet] != 0: continue
		visited[outlet] = 1
		nodes[outlet].water_cm = heights_cm[outlet]
		nodes[outlet].parent = -1
		_push(heap, {"height": heights_cm[outlet], "index": outlet})
	var rank = 0
	var settled: Array = []
	while not heap.is_empty():
		var entry = _pop(heap)
		var i: int = entry.index
		nodes[i].rank = rank
		rank += 1
		settled.append(i)
		var x = i % width
		@warning_ignore("integer_division")
		var z = i / width
		for d in [Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1)]:
			var nx = x + d.x
			var nz = z + d.y
			if nx < 0 or nz < 0 or nx >= width or nz >= depth: continue
			var j = nz * width + nx
			if visited[j] != 0: continue
			visited[j] = 1
			nodes[j].parent = i
			nodes[j].water_cm = maxi(heights_cm[j], nodes[i].water_cm)
			_push(heap, {"height": nodes[j].water_cm, "index": j})
	# Every parent was settled before its child: reverse order accumulates area.
	settled.reverse()
	for i in settled:
		var parent: int = nodes[i].parent
		if parent >= 0: nodes[parent].area += nodes[i].area
	return {"version": VERSION, "origin": origin, "width": width, "depth": depth, "nodes": nodes}

# Deterministic example coarse elevations, not a full-game landform generator.
static func seeded(seed: String, origin: Vector2i, width: int, depth: int, outlets: Array) -> Dictionary:
	var heights: Array = []
	for z in depth:
		for x in width:
			var key = "ev2/hydrology/1|%s|%d|%d" % [seed, origin.x + x, origin.y + z]
			heights.append(int(Generator.fnv(key) % 1201))
	return plan(origin, width, depth, heights, outlets)

# World cell coordinates; floor division handles chunks west/north of zero.
static func _floor_div(value: int, divisor: int) -> int:
	@warning_ignore("integer_division")
	var quotient = value / divisor
	if value < 0 and value % divisor != 0: quotient -= 1
	return quotient

static func _chunk(value: int, width: int) -> int:
	return _floor_div(value, width)

# Include a shared reach in both chunks that own its endpoints. Returned
# indices are lightweight; immutable plan data is the canonical contract.
static func chunk_index(world: Dictionary, chunk_width: int, min_area: int = 1) -> Dictionary:
	if chunk_width < 1 or not world.has("nodes"): return {}
	var index: Dictionary = {}
	var nodes: Array = world.nodes
	for i in nodes.size():
		var node: Dictionary = nodes[i]
		if node.parent < 0 or node.area < min_area: continue
		var target: Dictionary = nodes[node.parent]
		var a = Vector2i(_chunk(node.x, chunk_width), _chunk(node.z, chunk_width))
		var b = Vector2i(_chunk(target.x, chunk_width), _chunk(target.z, chunk_width))
		if not index.has(a): index[a] = []
		index[a].append(i)
		if a != b:
			if not index.has(b): index[b] = []
			index[b].append(i)
	return index

# Rivers are edges with contributing area at least `min_area`. Parent areas
# always include child areas, so tributaries join rather than end in midstream.
# Width is a monotone function of contributing cells; integer square root keeps
# the cross-platform result stable. Constants are prototype visual tuning.
static func node_width_cm(area: int) -> int:
	if area < 1: return 0
	var root = floori(sqrt(float(area)))
	while (root + 1) * (root + 1) <= area: root += 1
	while root * root > area: root -= 1
	return 100 + 40 * root

# Both adjoining reaches use the width of their common junction. A linear
# interpolation gives continuous gradual widening along the chosen channel.
static func reach_width_cm(world: Dictionary, source: int, numerator: int, denominator: int) -> Variant:
	if not world.has("nodes") or source < 0 or source >= world.nodes.size() or denominator <= 0 or numerator < 0 or numerator > denominator: return null
	var a: Dictionary = world.nodes[source]
	if a.parent < 0 or a.parent >= world.nodes.size(): return null
	var b: Dictionary = world.nodes[a.parent]
	var upstream = node_width_cm(a.area)
	var downstream = node_width_cm(b.area)
	return upstream + _floor_div((downstream - upstream) * numerator, denominator)

# Callers can reject a candidate basin that has no qualifying tributaries,
# rather than promising a branch for a one-cell or otherwise degenerate map.
static func has_tributary(world: Dictionary, min_area: int = 2) -> bool:
	if min_area < 1 or not world.has("nodes"): return false
	var children: Dictionary = {}
	for n in world.nodes:
		if n.parent < 0 or n.area < min_area: continue
		children[n.parent] = children.get(n.parent, 0) + 1
		if children[n.parent] >= 2: return true
	return false

# A rational position on a directed edge, sampled in integer centimeters.
# Both adjacent chunks read this same value; -1 means an invalid request.
static func reach_height_cm(world: Dictionary, source: int, numerator: int, denominator: int) -> Variant:
	if not world.has("nodes") or source < 0 or source >= world.nodes.size() or denominator <= 0 or numerator < 0 or numerator > denominator: return null
	var a: Dictionary = world.nodes[source]
	if a.parent < 0 or a.parent >= world.nodes.size(): return null
	var b: Dictionary = world.nodes[a.parent]
	return a.water_cm + _floor_div((b.water_cm - a.water_cm) * numerator, denominator)

static func validate(world: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	if world.get("version") != VERSION or not world.get("nodes") is Array:
		errors.append("Unsupported or invalid drainage plan")
		return errors
	var nodes: Array = world.nodes
	for i in nodes.size():
		var n: Dictionary = nodes[i]
		if n.water_cm < n.ground_cm: errors.append("Water below coarse ground at %d" % i)
		if n.parent == -1: continue
		if n.parent < 0 or n.parent >= nodes.size():
			errors.append("Invalid outlet at %d" % i)
			continue
		var downstream: Dictionary = nodes[n.parent]
		if n.water_cm < downstream.water_cm: errors.append("Uphill reach at %d" % i)
		if abs(n.x - downstream.x) + abs(n.z - downstream.z) != 1: errors.append("Nonadjacent reach at %d" % i)
		if n.area >= downstream.area: errors.append("Invalid contributing area at %d" % i)
		if n.rank <= downstream.rank: errors.append("Cycle or invalid ordering at %d" % i)
	return errors
