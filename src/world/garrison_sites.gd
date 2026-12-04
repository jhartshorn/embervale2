extends RefCounted

const Forts = preload("res://src/world/campaign_forts.gd")
const Generator = preload("res://src/world/generator.gd")
const ValleyRoutes = preload("res://src/world/valley_routes.gd")

const TOWN_POSTS = [
	[Vector2(-46, -6), "bow"],
	[Vector2(-4, 12), "sword"],
	[Vector2(46, 6), "sword"],
]
const VILLAGE_POSTS = [
	[Vector2(-12, 5), "sword"],
	[Vector2(12, 5), "bow"],
]
const OUTPOST_POSTS = [
	[Vector2(-4, 6), "sword"],
	[Vector2(1.4, 6), "bow"],
	[Vector2(-5, 0), "bow"],
	[Vector2(5, 0), "sword"],
]
const FORT_POSTS = [
	[Vector2(-2, 22.5), "sword"],
	[Vector2(2.0, 15), "bow"],
	[Vector2(-10, 3), "bow"],
	[Vector2(10, 3), "sword"],
	[Vector2(0, 9), "sword"],
]


static func loaded_sites(world: Node3D) -> Array[Dictionary]:
	var sites: Array[Dictionary] = []
	var terrain: Node3D = world.terrain
	var origin_x: float = terrain._global_x(0.0)
	var origin_z: float = terrain._global_z(0.0)
	var focus_x: float = origin_x + world.player.global_position.x
	for x: float in terrain._town_centres(focus_x):
		_add_resident(sites, terrain, "town/%d" % roundi(x), Vector3(x - origin_x, 0, -origin_z),
			68.0, false, TOWN_POSTS)
	for point: Vector2 in Forts.CENTRES:
		var center := Vector3(point.x - origin_x, 0.0, point.y - origin_z)
		_add_resident(sites, terrain, "fort/%d" % roundi(point.x), center, 27.0, true, FORT_POSTS)
	if terrain.samples.valley_routes != null:
		for id: String in ValleyRoutes.SITES:
			var site: Dictionary = ValleyRoutes.SITES[id]
			if site.kind not in ["hamlet", "fort"]: continue
			var point: Vector2 = site.position
			var center := Vector3(point.x - origin_x, 0.0, point.y - origin_z)
			var posts: Array = OUTPOST_POSTS if site.kind == "fort" else VILLAGE_POSTS
			_add_resident(sites, terrain, "valley/" + id, center, ValleyRoutes.SITE_RADII[site.kind], false, posts)
	if "district_content" in world and world.opening_sites_active():
		_add_district(sites, world.district_content)
	return sites


static func _add_resident(sites: Array[Dictionary], terrain: Node3D, id: String, center: Vector3, radius: float,
		square: bool, posts: Array) -> void:
	if terrain.chunks.has(terrain._chunk_key(center)):
		sites.append({"id": id, "center": center, "radius": radius, "square": square, "posts": posts})


static func _add_district(sites: Array[Dictionary], district: Node3D) -> void:
	var manifest: Dictionary = district.session.manifest
	var inn := district.to_global(Generator.position(manifest, "inn"))
	sites.append({"id": "district/inn", "center": inn, "radius": 34.0, "square": false, "posts": VILLAGE_POSTS})
	if not district.session.has_hush() or district.session.data.hush.site == "present":
		var village := district.to_global(Generator.position(manifest, "recipient"))
		sites.append({"id": "district/recipient", "center": village, "radius": 35.0, "square": false, "posts": VILLAGE_POSTS})
	var fort := district.to_global(district.FORT_CENTER)
	sites.append({"id": "district/fort", "center": fort, "radius": district.FORT_HALF + 5.0, "square": true, "posts": FORT_POSTS})
