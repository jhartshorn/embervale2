extends SceneTree

const CampaignCoast = preload("res://src/world/campaign_coast.gd")
const CampaignForts = preload("res://src/world/campaign_forts.gd")
const Route = preload("res://src/world/campaign_route.gd")
const Generator = preload("res://src/world/generator.gd")
const River = preload("res://src/world/river.gd")
const SEEDS = 256
const RELEASE_SEEDS = 2048

var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	var seed_count := RELEASE_SEEDS if "--release-seeds" in OS.get_cmdline_user_args() else SEEDS
	for index in seed_count:
		# An odd multiplier permutes the 32-bit space. Keep both reference
		# profiles explicit and sample high bits in the release sweep.
		var value := (index * 2654435761) & 0xFFFFFFFF if seed_count == RELEASE_SEEDS and index >= 2 else index
		_check_manifest(Generator.make("%08X" % value))
	for seed in ["00000000", "00000001"]:
		_check_manifest(Generator.make(seed, true))
	for failure in failures.slice(0, 20): push_error(failure)
	print("CAMPAIGN_ROUTE_CHECK %s · %d seeds and two safe fallback recipes · %d checks · %d failures"
		% ["PASSED" if failures.is_empty() else "FAILED", seed_count, checks, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _check_manifest(district: Dictionary) -> void:
	var route := Route.make(district)
	var seed: String = route.seed
	_check(route == Route.make(district.duplicate(true)), seed + " seed and recipe reproduce the manifest")
	var visited_regions := {}
	var visited_chapters := {}
	var ids := {}
	var coast := CampaignCoast.new(seed)
	for id: String in route.sites:
		var site := Route.site(route, id)
		visited_regions[site.region] = true
		visited_chapters[int(site.chapter)] = true
		_check(id == "wayfarers_rest" or _connected(route, "wayfarers_rest", id, _all_gates),
			seed + " connected story anchor " + id)
		if site.space == "overland":
			_check(_protected_point(Route.position(route, id), coast), seed + " protected site " + id)
	for link: Dictionary in route.links:
		_check(not ids.has(link.id), seed + " unique link " + str(link.id))
		ids[link.id] = true
		if Route.site(route, link.from).space != "overland" or Route.site(route, link.to).space != "overland":
			continue
		_check(_protected_road(route, link, coast), seed + " protected road " + str(link.id))
	_check(visited_regions.size() == 4 and visited_chapters.size() == 8, seed + " spans four regions and eight chapters")
	var profile := River.create(district)
	for crossing in ["bridge", "causeway", "footbridge"]:
		var a := Route.position(route, crossing + "_west")
		var b := Route.position(route, crossing + "_east")
		var shore := River.edges(profile, a.z)
		_check(a.z == Generator.position(district, crossing).z and a.z == b.z and a.x < shore.x and b.x > shore.y,
			seed + " crossing approaches match the saved district " + crossing)
	var fallback := Route.next_link(route, "wayfarers_rest", "meres_end")
	_check(fallback.get("to") == "footbridge_west", seed + " footbridge available with both wagon crossings closed")
	var restored := Route.next_link(route, "wayfarers_rest", "meres_end",
		func(link): return link.gate == "district_bridge")
	_check(restored.get("to") == "bridge_west", seed + " reopening the span updates the route")
	_check(not _connected(route, "wayfarers_rest", "hush_meres_end", _surface_only), seed + " no route into a hidden threshold")
	_check(_connected(route, "hush_meres_end", "wayfarers_rest", _surface_only), seed + " known Hush exit survives a closed entry")
	_check(_connected(route, "wayfarers_rest", "last_relay", _surface_only), seed + " no optional ally gates Court access")
	_check(_connected(route, "last_relay", "wayfarers_rest", _surface_only), seed + " no relay decision gates the walk west")


func _connected(route: Dictionary, source: String, destination: String, gates: Callable) -> bool:
	var current := source
	var seen := {}
	while current != destination and not seen.has(current):
		seen[current] = true
		var step := Route.next_link(route, current, destination, gates)
		if step.is_empty(): return false
		current = step.to
	return current == destination


func _protected_road(route: Dictionary, link: Dictionary, coast: RefCounted) -> bool:
	var points := [Route.position(route, link.from)]
	for cm: Array in link.waypoints_cm:
		points.append(Vector3(cm[0], cm[1], cm[2]) / 100.0)
	points.append(Route.position(route, link.to))
	for index in range(1, points.size()):
		var a: Vector3 = points[index - 1]
		var b: Vector3 = points[index]
		var samples := maxi(1, ceili(a.distance_to(b) / 4.0))
		for sample in samples + 1:
			if not _protected_point(a.lerp(b, float(sample) / samples), coast): return false
	return true


func _protected_point(point: Vector3, coast: RefCounted) -> bool:
	var level := absf(point.z) <= 12.0 or is_zero_approx(CampaignForts.ground_weight(point.x, point.z))
	return level and coast.water_level(point.x, point.z) < -0.18


func _all_gates(_link: Dictionary) -> bool:
	return true


func _surface_only(link: Dictionary) -> bool:
	return link.gate == "receipt_settled"


func _check(pass_case: bool, context: String) -> void:
	checks += 1
	if not pass_case: failures.append(context)
