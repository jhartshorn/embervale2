extends RefCounted

const Generator = preload("res://src/world/generator.gd")
const HushWorld = preload("res://src/world/hush_world.gd")
const DistrictLandscape = preload("res://src/world/district_landscape.gd")
const SettlementLayout = preload("res://src/world/settlement_layout.gd")
const LEGACY_VERSION = 1
const VERSION = 2
const DISTRICT_ROAD = DistrictLandscape.HIGHWAY_CONNECTION
const DISTRICT_EXIT_OFFSET = Vector3(-7, 0, 8)
const REGION_WEST = "Western Hearths"
const REGION_RIVER = "River March"
const REGION_EAST = "Eastern Holds"
const REGION_PALE = "Pale Reach"


static func make(district: Dictionary, unified: bool = false) -> Dictionary:
	if district.is_empty(): return {}
	var sites: Dictionary = {}
	var links: Array[Dictionary] = []
	var inn := Generator.position(district, "inn")
	var village := Generator.position(district, "recipient")
	var fane := Generator.position(district, "fane")
	_site(sites, "wayfarers_rest", "Wayfarer’s Rest", REGION_RIVER, "surface", 1, inn)
	if not unified:
		_site(sites, "district_exit", "River March road sign", REGION_RIVER, "surface", 1, inn + DISTRICT_EXIT_OFFSET)
	_site(sites, "meres_end", "Mere’s End", REGION_RIVER, "surface", 1, _offset(village, HushWorld.MERE_ANCHORS.mere_square))
	_site(sites, "sunken_fane", "Sunken Fane entrance", REGION_RIVER, "surface", 3, fane)
	_site(sites, "fane_entry", "Fane entry stair", REGION_RIVER, "dungeon", 3, Vector3(0, 0, 5))
	_site(sites, "fane_lantern", "Surveyor’s lantern chamber", REGION_RIVER, "dungeon", 3, Vector3(0, 0, -18))
	_site(sites, "fane_threshold", "Fane threshold", REGION_RIVER, "surface", 3, _offset(fane, HushWorld.FANE_ANCHORS.fane_threshold))
	_site(sites, "fane_refuge", "Fane refuge", REGION_RIVER, "surface", 4, _offset(fane, HushWorld.FANE_ANCHORS.surface_refuge))
	_site(sites, "hush_return", "Hush return arch", REGION_RIVER, "hush", 4, _offset(village, HushWorld.MERE_ANCHORS.hush_entry) + Vector3.LEFT * 3.0)
	_site(sites, "hush_meres_end", "Mere’s End in the Hush", REGION_RIVER, "hush", 4, _offset(village, HushWorld.MERE_ANCHORS.mere_square))
	if not unified: _pair(links, "wayfarers_rest", "district_exit", "road")
	if unified:
		# Both footpaths meet at the dry east-bank approach.
		var bank := Generator.position(district, "footbridge") + Vector3.RIGHT * 20.0
		var village_path := SettlementLayout.cart_route(district, bank, village + Vector3(-6, 0, 3))
		var fane_path := SettlementLayout.fane_path(district)
		village_path.reverse()
		village_path.pop_back()
		village_path.append_array(fane_path)
		_pair(links, "meres_end", "sunken_fane", "footpath", village_path)
	else:
		_pair(links, "meres_end", "sunken_fane", "road")
	_pair(links, "sunken_fane", "fane_entry", "stair")
	_pair(links, "fane_entry", "fane_lantern", "corridor")
	_pair(links, "sunken_fane", "fane_threshold", "footpath")
	_pair(links, "fane_threshold", "fane_refuge", "footpath")
	_link(links, "fane_threshold", "hush_return", "threshold", [], "hush_revealed")
	_link(links, "hush_return", "fane_refuge", "threshold")
	_pair(links, "hush_return", "hush_meres_end", "footpath")
	for crossing in ["bridge", "causeway", "footbridge"]:
		var centre := Generator.position(district, crossing)
		var west: String = crossing + "_west"
		var east: String = crossing + "_east"
		var title: String = "Footbridge" if crossing == "footbridge" else ("Causeway" if crossing == "causeway" else "Main span")
		_site(sites, west, title + " west bank", REGION_RIVER, "surface", 1, centre + Vector3.LEFT * 20)
		_site(sites, east, title + " east bank", REGION_RIVER, "surface", 1, centre + Vector3.RIGHT * 20)
		var gate: String = "" if crossing == "footbridge" else "district_" + crossing
		_pair(links, west, east, crossing, [], gate)
		_pair(links, "wayfarers_rest", west, "road", [Vector3(-25, 0, centre.z)])
		_pair(links, east, "meres_end", "road", [Vector3(30, 0, centre.z)])
		_pair(links, east, "sunken_fane", "road", [Vector3(30, 0, centre.z)])

	if unified:
		var reeve := Generator.position(district, "reeve")
		_site(sites, "festival_market", "Western market", REGION_RIVER, "surface", 2,
			_offset(reeve, HushWorld.MARKET_ANCHORS.festival_workbench))
		_site(sites, "festival_refuge", "Market refuge", REGION_RIVER, "surface", 2,
			_offset(reeve, HushWorld.MARKET_ANCHORS.festival_refuge))
		_pair(links, "wayfarers_rest", "festival_market", "road")
		_pair(links, "festival_market", "festival_refuge", "footpath")
	else:
		_overland(sites, "festival_market", "Western market", REGION_WEST, 2, 24, -4)
	_overland(sites, "western_relay", "Western road relay", REGION_WEST, 8, 100, 4)
	_overland(sites, "district_road", "Wayfarer’s Rest road", REGION_RIVER, 1, DISTRICT_ROAD.x, DISTRICT_ROAD.y)
	_overland(sites, "returned_village", "Returned village", REGION_EAST, 6, 1100, -4)
	_overland(sites, "nessa_fort", "Nessa’s fort", REGION_EAST, 5, 1200, -54)
	_overland(sites, "varek_watchtower", "Varek’s watchtower", REGION_EAST, 5, 1200, -76)
	_overland(sites, "thornrest", "Thornrest", REGION_EAST, 6, 1240, -4)
	_overland(sites, "forest_of_bells", "Forest of Bells", REGION_EAST, 6, 1260, -4)
	_overland(sites, "forest_relay", "Forest relay", REGION_EAST, 8, 1270, 4)
	_overland(sites, "pale_court", "Pale Court", REGION_PALE, 7, 1480, -54)
	_overland(sites, "last_relay", "Last Road relay", REGION_PALE, 8, 1480, -33)

	var highway: Array[String] = ["western_relay", "district_road",
		"returned_village", "thornrest", "forest_of_bells", "forest_relay", "last_relay"]
	if not unified: highway.push_front("festival_market")
	for index in range(1, highway.size()):
		var west := highway[index - 1]
		var east := highway[index]
		var west_x := float(sites[west].position_cm[0]) / 100.0
		var east_x := float(sites[east].position_cm[0]) / 100.0
		_pair(links, west, east, "road", [Vector3(west_x, 0, 0), Vector3(east_x, 0, 0)])
	_pair(links, "returned_village", "nessa_fort", "fort_road", [Vector3(1100, 0, 0), Vector3(1200, 0, 0)])
	_pair(links, "thornrest", "nessa_fort", "fort_road", [Vector3(1240, 0, 0), Vector3(1200, 0, 0)])
	_pair(links, "nessa_fort", "varek_watchtower", "fort_gate")
	_pair(links, "last_relay", "pale_court", "fort_road")
	if unified:
		_project_surface(sites, links, district)
		var branch: Array[Vector3] = []
		for point in DistrictLandscape.connection_points(district):
			branch.append(Vector3(point.x, 0, point.y))
		_pair(links, "wayfarers_rest", "district_road", "road", branch)
	else:
		_link(links, "district_exit", "district_road", "district_gate", [], "receipt_settled")
		_link(links, "district_road", "district_exit", "district_gate")
	return {"version": VERSION if unified else LEGACY_VERSION, "seed": district.seed, "sites": sites, "links": links}


static func _project_surface(sites: Dictionary, links: Array[Dictionary], district: Dictionary) -> void:
	var offset := DistrictLandscape.offset_for(district)
	var offset_cm := Vector2i(roundi(offset.x * 100), roundi(offset.y * 100))
	var local_sites := {}
	for id: String in sites:
		var anchor: Dictionary = sites[id]
		if anchor.space != "surface": continue
		local_sites[id] = true
		anchor.space = "overland"
		anchor.position_cm[0] += offset_cm.x
		anchor.position_cm[2] += offset_cm.y
	for link in links:
		if not local_sites.has(link.from) or not local_sites.has(link.to): continue
		for point: Array in link.waypoints_cm:
			point[0] += offset_cm.x
			point[2] += offset_cm.y


static func site(route: Dictionary, id: String) -> Dictionary:
	return route.get("sites", {}).get(id, {})


static func position(route: Dictionary, id: String) -> Vector3:
	var anchor := site(route, id)
	if anchor.is_empty(): return Vector3.INF
	var cm: Array = anchor.position_cm
	return Vector3(cm[0], cm[1], cm[2]) / 100.0


# Edges without a gate are always known to be traversable. The caller checks
# gated edges against current facts before the resolver can use them.
static func next_link(route: Dictionary, origin_id: String, destination_id: String, allowed: Callable = Callable()) -> Dictionary:
	if origin_id == destination_id or site(route, destination_id).is_empty() or site(route, origin_id).is_empty():
		return {}
	var open: Array[String] = [origin_id]
	var initial_edges := {origin_id: {}}
	var cursor := 0
	while cursor < open.size():
		var current := open[cursor]
		cursor += 1
		for link: Dictionary in route.links:
			var destination: String = link.to
			if link.from != current or initial_edges.has(destination): continue
			if not link.gate.is_empty() and (not allowed.is_valid() or not allowed.call(link)): continue
			var initial: Dictionary = link if current == origin_id else initial_edges[current]
			if destination == destination_id: return initial
			initial_edges[destination] = initial
			open.append(destination)
	return {}


static func _cm(point: Vector3) -> Array:
	return [roundi(point.x * 100), roundi(point.y * 100), roundi(point.z * 100)]


static func _offset(base: Vector3, offset: Vector2) -> Vector3:
	return base + Vector3(offset.x, 0, offset.y)


static func _site(sites: Dictionary, id: String, title: String, region: String, space: String, chapter: int, point: Vector3) -> void:
	sites[id] = {"title": title, "region": region, "space": space, "chapter": chapter, "position_cm": _cm(point)}


static func _overland(sites: Dictionary, id: String, title: String, region: String, chapter: int, x: float, z: float) -> void:
	_site(sites, id, title, region, "overland", chapter, Vector3(x, 0, z))


static func _link(links: Array[Dictionary], source: String, destination: String, kind: String, points: Array[Vector3] = [], gate: String = "") -> void:
	links.append({"id": source + "/" + destination, "from": source, "to": destination, "kind": kind,
		"waypoints_cm": points.map(_cm), "gate": gate})


static func _pair(links: Array[Dictionary], source: String, destination: String, kind: String, points: Array[Vector3] = [], gate: String = "") -> void:
	_link(links, source, destination, kind, points, gate)
	var reverse := points.duplicate()
	reverse.reverse()
	_link(links, destination, source, kind, reverse, gate)
