extends RefCounted

const Generator = preload("res://src/world/generator.gd")
const DistrictLandscape = preload("res://src/world/district_landscape.gd")
const CoastalPlan = preload("res://src/world/coastal_plan.gd")
const CampaignCoast = preload("res://src/world/campaign_coast.gd")
const ValleyRoutes = preload("res://src/world/valley_routes.gd")
const HushWorld = preload("res://src/world/hush_world.gd")
const WAYFARERS_REST := "wayfarers_rest"
const JOURNEY_START := "journey_start"
const FANE_REFUGE := "fane_refuge"


static func primary(seed: String, district: Dictionary) -> Array[Dictionary]:
	var offset := DistrictLandscape.offset_for(district)
	var inn := Generator.position(district, "inn")
	var footbridge := Generator.position(district, "footbridge")
	var fane := HushWorld.anchor_position(district, {}, "surface_refuge")
	var branch := DistrictLandscape.connection_points(district)
	var coast := CampaignCoast.new(seed)
	var bridge := coast.bridge_coordinates()
	var bridge_approach := float(coast.plan.bridge_half_span) + 38.0
	var camps: Array[Dictionary] = [
		_camp(WAYFARERS_REST, "Wayfarer’s Rest", offset + Vector2(inn.x, inn.z + 6.0)),
		_camp("wayfarers_road", "Wayfarer’s Road Camp", branch[1] + Vector2(-4, -8)),
		_camp("footbridge_east_camp", "East Bank Camp", offset + Vector2(footbridge.x + 27.0, footbridge.z + 3.0)),
		_camp(FANE_REFUGE, "Fane Refuge", offset + Vector2(fane.x, fane.z)),
		_camp("western_hearths", "Western Hearths Camp", Vector2(0, 8)),
		_camp("hearth_watch_road", "Hearth Watch Camp", Vector2(176, 8)),
		_camp("coastal_fork", "Coastal Fork Camp", Vector2(380, -8)),
		_camp("march_road", "March Road Camp", Vector2(548, 8)),
		_camp("river_march_east", "River March East Camp", Vector2(748, 8)),
		_camp("eastern_road", "Eastern Road Camp", Vector2(944, 8)),
		_camp("east_hold_crossing", "Eastern Hold Crossroads Camp", Vector2(1100, 8)),
		_camp("nessa_approach", "Nessa’s Fort Approach Camp", Vector2(1196, -19)),
		_camp("thornrest", "Thornrest Camp", Vector2(1240, 8)),
		_camp("last_road", "Last Road Camp", Vector2(1440, 8)),
		_camp("pale_court_approach", "Pale Court Approach Camp", Vector2(1480, -21)),
		_camp("coastal_ramp", "Coastal Ramp Camp", Vector2(CampaignCoast.ROAD_FORK.x, 155)),
		_camp("coastal_turn", "Coastal Turn Camp", Vector2(CampaignCoast.ROAD_FORK.x - 5.0, 310)),
		_camp("coastal_lane", "Coastal Lane Camp", _coast_road(coast, 544.0)),
		_camp("wagon_bridge_west", "Wagon Bridge West Camp", _coast_road(coast, bridge.x - bridge_approach)),
		_camp("wagon_bridge_east", "Wagon Bridge East Camp", _coast_road(coast, bridge.x + bridge_approach)),
	]
	for id in ["alderbrook", "pinewatch", "millfield", "kilnward", "dunridge", "lantern_hold", "moorcross"]:
		var site: Dictionary = ValleyRoutes.SITES[id]
		var common := Vector2(0, 5.5) if site.kind == "fort" else Vector2(0, -4.2)
		camps.append(_camp(id, site.title + " Hearth", site.position + common))
	return camps


static func coastal(seed: String) -> Array[Dictionary]:
	var coast := CoastalPlan.create(seed)
	var eastern_x: float = coast.bridge_center.x + coast.bridge_half_span + 38.0
	return [
		_camp(JOURNEY_START, "Coastal Road Camp", Vector2(0, coast.road_z(0.0))),
		_camp("coastal_west", "West Road Camp", Vector2(-170.0, coast.road_z(-170.0) - 4.0)),
		_camp("coastal_east", "East Bank Camp", Vector2(eastern_x, coast.road_z(eastern_x) - 4.0)),
	]


static func overland() -> Array[Dictionary]:
	return [
		_camp(JOURNEY_START, "Western Hearths Camp", Vector2.ZERO),
		_camp("hearth_watch_road", "Hearth Watch Camp", Vector2(176, 8)),
		_camp("river_march", "River March Camp", Vector2(512, 8)),
		_camp("eastern_holds", "Eastern Holds Camp", Vector2(1024, 8)),
		_camp("pale_reach", "Pale Reach Camp", Vector2(1408, 8)),
	]


static func find(refuges: Array[Dictionary], id: String) -> Dictionary:
	for camp in refuges:
		if camp.id == id: return camp
	return {}


static func _coast_road(coast: RefCounted, x: float) -> Vector2:
	return Vector2(x, coast.road_south_at(x) - 4.0)


static func _camp(id: String, camp_name: String, position: Vector2) -> Dictionary:
	return {"id": id, "name": camp_name, "position": position}
