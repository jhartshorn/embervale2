extends RefCounted
## Every available action has a map position, including choices in unloaded
## yards. A live resident's current position takes precedence over their post.

const Stories := preload("res://src/game/authored_side_quests.gd")
const Regional := preload("res://src/world/authored_regional_sites.gd")
const Props := preload("res://src/world/authored_side_sites.gd").PROPS
const Coast := preload("res://src/world/authored_coast_story.gd")
const BRINE := {
	Coast.BRIEFED: [Coast.LOG_ID, Coast.LOG],
	Coast.INSPECTED: [Coast.SIGNAL_ID, Coast.SIGNAL],
	Coast.LIT: [Coast.CREW_ID, Coast.CREW],
}


static func for_story(world: Node3D, story: Dictionary) -> PackedVector2Array:
	var points := PackedVector2Array()
	if story.is_empty() or story.get("complete", false): return points
	if not story.has("id"):
		var contact: Array = BRINE.get(world.session.coast_story, [])
		if not contact.is_empty(): points.append(_point(world, contact[0], contact[1]))
		return points
	var steps: Array = Stories.QUESTS[story.id].steps
	var index := Stories.step(world.session.side_quests, story.id)
	if index >= steps.size(): return points
	var stage: Dictionary = steps[index]
	var centre: Vector2 = world._landmarks[stage.site].point
	for id: String in stage.options:
		points.append(_point(world, id, centre + _offset(stage.site, id)))
	return points


static func _point(world: Node3D, id: String, surveyed: Vector2) -> Vector2:
	if world.active_area == "surface":
		var target: Vector3 = world.anchor(id)
		if target.is_finite():
			var local: Vector3 = world.surface.to_local(target)
			return Vector2(local.x, local.z)
	return surveyed


static func _offset(site: String, id: String) -> Vector2:
	if Props.has(id): return Props[id][1]
	var key := id.trim_prefix(Regional.SITE_PREFIX)
	if Regional.Works.SITES.has(site):
		var at: Vector3 = Regional.Works.SITES[site].art.CONTACTS[key]
		return Vector2(at.x, at.z)
	for resident: Array in Regional.TOWNS[site].residents:
		if resident[0] == key: return resident[1]
	return Vector2.ZERO
