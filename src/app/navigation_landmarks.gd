extends RefCounted

const CampaignForts = preload("res://src/world/campaign_forts.gd")
const CampaignRoute = preload("res://src/world/campaign_route.gd")
const Generator = preload("res://src/world/generator.gd")
const SettlementLayout = preload("res://src/world/settlement_layout.gd")
const ValleyRoutes = preload("res://src/world/valley_routes.gd")
const River = preload("res://src/world/river.gd")

const WAYFARERS_REST := "Wayfarer’s Rest"
const MERES_END := "Mere’s End"
# Bounds around the district's inn and village anchors include the commons and cottages.
const WAYFARERS_BOUNDS := Rect2(-76.0, -57.0, 125.0, 86.0)
const MERES_END_BOUNDS := Rect2(-30.0, -58.0, 93.0, 82.0)
const ROUTE_KINDS := {
	"wayfarers_rest": "inn",
	"meres_end": "hamlet",
	"sunken_fane": "ruin",
	"district_road": "waypost",
	"returned_village": "hamlet",
	"nessa_fort": "fort",
	"varek_watchtower": "fort",
	"thornrest": "hamlet",
	"pale_court": "fort",
}
const DISTRICT_KINDS := {
	"inn": "inn",
	"miller": "mill",
	"ferryman": "crossing",
	"recipient": "hamlet",
	"fane": "ruin",
	"bridge": "crossing",
	"causeway": "crossing",
	"footbridge": "crossing",
	"fort": "fort",
	"west_watchtower": "fort",
	"east_watchtower": "fort",
}


static func route_landmark_kind(id: String) -> String:
	return ROUTE_KINDS.get(id, "")


static func district_landmark_kind(id: String) -> String:
	return DISTRICT_KINDS.get(id, "")


static func route_landmark_position(route: Dictionary, id: String) -> Vector3:
	var position := CampaignRoute.position(route, id)
	return position + SettlementLayout.HOUSE_OFFSETS["inn"] if id == "wayfarers_rest" else position


static func district_landmark_position(manifest: Dictionary, id: String) -> Vector3:
	if id in ["inn", "miller"]: return SettlementLayout.house_center(manifest, id)
	return Generator.position(manifest, id)

static func district_river_waypoint(district: RefCounted, from: Vector3, destination: Vector3) -> Dictionary:
	if absf(from.x) > 220.0 or absf(destination.x) > 220.0: return {}
	if from.z < River.Z_MIN or from.z > River.Z_MAX: return {}
	if destination.z < River.Z_MIN or destination.z > River.Z_MAX: return {}
	var destination_bank: Vector2 = district.river_edges(destination.z)
	var direction := 0
	if destination.x >= destination_bank.y: direction = 1
	elif destination.x <= destination_bank.x: direction = -1
	if direction == 0: return {}
	var current_bank: Vector2 = district.river_edges(from.z)
	if from.x >= current_bank.y + 3.0 and direction == 1: return {}
	if from.x <= current_bank.x - 3.0 and direction == -1: return {}
	# Travellers on the destination bank need the bridge only while still on its deck.
	var near_bank: bool = from.x >= current_bank.y if direction == 1 else from.x <= current_bank.x
	var options := {"footbridge": "South footbridge"}
	if district.data.authority == "local" and district.manifest.profile == 0:
		options.bridge = "Repaired span"
	elif district.data.authority == "hold":
		options.causeway = "Northern causeway"
		if district.manifest.profile == 1: options.bridge = "Wagon bridge"
	var waypoint: Dictionary = {}
	var shortest := INF
	for id: String in options:
		var crossing := Generator.position(district.manifest, id)
		var lateral := absf(from.z - crossing.z)
		var on_deck := absf(from.x - crossing.x) < 17.5 and lateral < (1.3 if id == "footbridge" else 2.9)
		if near_bank and not on_deck: continue
		var approach := crossing - Vector3.RIGHT * direction * 18.5
		var exit := crossing + Vector3.RIGHT * direction * 18.5
		var length := _planar(from - approach).length() + _planar(destination - exit).length()
		if length >= shortest: continue
		shortest = length
		waypoint = {"position": exit if on_deck or lateral <= 0.8 else approach, "via": options[id]}
	return waypoint


static func settlement_name(terrain: Node3D, route: Dictionary, position: Vector3) -> String:
	if terrain.coastal_plan != null: return ""
	var point := Vector2(terrain._global_x(position.x), terrain._global_z(position.z))
	if route.get("version") == CampaignRoute.VERSION:
		var local_name := _district_name(point, CampaignRoute.position(route, "wayfarers_rest"),
			CampaignRoute.position(route, "meres_end"))
		if not local_name.is_empty(): return local_name
		for id in ["returned_village", "thornrest"]:
			if point.distance_squared_to(_planar(CampaignRoute.position(route, id))) <= 16.0 ** 2:
				return CampaignRoute.site(route, id).title
	if terrain.district_attachment != null and terrain.campaign_coast != null:
		for site: Dictionary in ValleyRoutes.SITES.values():
			if site.kind == "ruin": continue
			if point.distance_squared_to(site.position) <= float(ValleyRoutes.SITE_RADII[site.kind]) ** 2:
				return site.title
	for index in CampaignForts.CENTRES.size():
		var shift: Vector2 = point - CampaignForts.CENTRES[index]
		if absf(shift.x) > CampaignForts.HALF_WIDTH or absf(shift.y) > CampaignForts.HALF_WIDTH + 6.0: continue
		if route.get("version") == CampaignRoute.VERSION and index == 2:
			return CampaignRoute.site(route, "nessa_fort").get("title", CampaignForts.FORT_NAMES[index].capitalize())
		return CampaignForts.FORT_NAMES[index].capitalize()
	return ""


static func district_settlement_name(manifest: Dictionary, position: Vector3) -> String:
	return _district_name(_planar(position), Generator.position(manifest, "inn"), Generator.position(manifest, "recipient"))


static func _district_name(point: Vector2, inn: Vector3, village: Vector3) -> String:
	if inn.is_finite() and WAYFARERS_BOUNDS.has_point(point - _planar(inn)): return WAYFARERS_REST
	if village.is_finite() and MERES_END_BOUNDS.has_point(point - _planar(village)): return MERES_END
	return ""


static func _planar(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)
