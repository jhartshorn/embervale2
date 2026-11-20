extends SceneTree
const Hydro = preload("res://src/world/hydrology.gd")
var checks = 0
var failures: Array[String] = []

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition: failures.append(message)

func _initialize() -> void:
	# High outlet and depression make an intentional level basin; at least one
	# cell has two children, so both tributaries share one junction level.
	var heights = [100, 100, 100, 100, 0, 100, 100, 100, 100]
	var p = Hydro.plan(Vector2i(-1, -1), 3, 3, heights, [0])
	check(not p.is_empty(), "plan is generated")
	check(Hydro.validate(p).is_empty(), "depression drains without uphill reaches or cycles")
	check(p.nodes[4].water_cm == 100 and p.nodes[4].ground_cm == 0, "filled depression holds level water")
	var child_counts = {}
	for i in p.nodes.size():
		var n = p.nodes[i]
		if n.parent >= 0:
			child_counts[n.parent] = child_counts.get(n.parent, 0) + 1
			check(n.water_cm >= p.nodes[n.parent].water_cm, "water does not rise downstream")
			check(n.rank > p.nodes[n.parent].rank, "parent order proves absence of cycles")
			check(n.area <= p.nodes[n.parent].area, "contributing area increases downstream")
			check(Hydro.reach_width_cm(p, i, 0, 2) <= Hydro.reach_width_cm(p, i, 1, 2) and Hydro.reach_width_cm(p, i, 1, 2) <= Hydro.reach_width_cm(p, i, 2, 2), "reach widens downstream")
			check(Hydro.reach_width_cm(p, i, 2, 2) == Hydro.node_width_cm(p.nodes[n.parent].area), "tributary width meets shared junction")
			check(Hydro.reach_height_cm(p, i, 0, 2) == n.water_cm and Hydro.reach_height_cm(p, i, 2, 2) == p.nodes[n.parent].water_cm, "reach ends match shared junction elevations")
	check(child_counts.values().any(func(n): return n >= 2), "fixture exercises a confluence")
	var chunk_index = Hydro.chunk_index(p, 1)
	var crossings = 0
	for i in p.nodes.size():
		var node = p.nodes[i]
		if node.parent < 0: continue
		var parent = p.nodes[node.parent]
		var a = Vector2i(node.x, node.z)
		var b = Vector2i(parent.x, parent.z)
		check(chunk_index[a].has(i) and chunk_index[b].has(i), "both sides receive same reach")
		var upstream_reach: int = chunk_index[a][chunk_index[a].find(i)]
		var downstream_reach: int = chunk_index[b][chunk_index[b].find(i)]
		check(Hydro.reach_height_cm(p, upstream_reach, 1, 1) == parent.water_cm and Hydro.reach_height_cm(p, downstream_reach, 1, 1) == parent.water_cm, "both chunks use the shared downstream height")
		crossings += 1
	check(crossings > 0 and chunk_index.has(Vector2i(-1, -1)), "negative-coordinate chunk crossings are included")
	check(Hydro.plan(Vector2i.ZERO, 2, 2, [1, 2], [0]).is_empty(), "rejects malformed grid")
	check(Hydro.plan(Vector2i.ZERO, 1, 1, [1], []).is_empty(), "requires a terminal outlet")
	check(Hydro.reach_height_cm(p, 0, 1, 2) == null, "cannot sample a terminal outlet as a reach")
	var broken = p.duplicate(true)
	broken.nodes[1].water_cm = -1
	check(not Hydro.validate(broken).is_empty(), "uphill reach is rejected")
	for seed in range(24):
		var a = Hydro.seeded(str(seed), Vector2i(-16, -16), 32, 32, [0, 31, 992, 1023])
		var b = Hydro.seeded(str(seed), Vector2i(-16, -16), 32, 32, [0, 31, 992, 1023])
		check(a == b, "same seed produces identical plan")
		check(Hydro.validate(a).is_empty(), "seeded plan drains monotonically")
		var ix = Hydro.chunk_index(a, 8, 5)
		var iy = Hydro.chunk_index(b, 8, 5)
		check(ix == iy, "chunk reach contracts are repeatable")
		var channel_children = {}
		var channel_count = 0
		for n in a.nodes:
			if n.parent >= 0 and n.area >= 2:
				channel_count += 1
				channel_children[n.parent] = channel_children.get(n.parent, 0) + 1
		check(channel_count > 0 and channel_children.values().any(func(n): return n >= 2) and Hydro.has_tributary(a, 2), "seed produces a branching stream network")
		var found_junction = false
		for parent in channel_children:
			if channel_children[parent] < 2: continue
			found_junction = true
			var target_width: int = Hydro.node_width_cm(a.nodes[parent].area)
			for i in a.nodes.size():
				var child: Dictionary = a.nodes[i]
				if child.parent != parent or child.area < 2: continue
				var start: int = Hydro.reach_width_cm(a, i, 0, 2)
				var middle: int = Hydro.reach_width_cm(a, i, 1, 2)
				var finish: int = Hydro.reach_width_cm(a, i, 2, 2)
				check(start <= middle and middle <= finish and finish == target_width, "tributaries widen continuously to common junction")
			break
		check(found_junction, "seed has a qualifying confluence")
	var other = Hydro.seeded("different", Vector2i(-16, -16), 32, 32, [0, 31, 992, 1023])
	var first = Hydro.seeded("0", Vector2i(-16, -16), 32, 32, [0, 31, 992, 1023])
	check(first != other, "different seeds vary terrain input")
	print("HYDROLOGY_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
