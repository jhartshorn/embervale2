extends RefCounted
## Read the same geography and combat state used by the world. Never run an
## enemy's perception or targeting code from the audio clock.

const Threat := preload("res://src/audio/story_threat.gd")
const Quest := preload("res://src/game/authored_quest.gd")
const STAGES := ["commons", "orchard", "fen", "cemetery"]
const COMBAT := ["pursuit", "hunt", "siege", "boss", "champion", "crown"]
const LEGACY_REGIONS := {
	"Western Hearths": "hearth", "River March": "lake", "Eastern Holds": "ridge", "Pale Reach": "upland",
	"Woodland": "forest", "Uplands": "hills", "Meadow": "plains", "Moorland": "mire",
	"Coastal Valley": "basin", "Coastal Flats": "coast", "The Sea": "coast",
}


static func story(journey: Node) -> String:
	var world: Node3D = journey.world
	if not is_instance_valid(world) or not world.spawn_checked: return ""
	if journey.modal == "camp": return "camp"
	if journey.modal == "dialogue" and journey.page_title.text == Quest.ENDING_TITLE: return "victory"
	var threat := Threat.current(journey)
	if threat == "boss": return "boss"
	if threat == "pursuit":
		if world.active_area != "surface": return "siege"
		return "hunt" if journey.session.patrol_night() else "pursuit"
	if world.active_area != "surface":
		if world.active_area == "headworks" and Quest.finished(journey.session.quest): return "victory"
		return world.active_area
	if world.is_indoors(): return "camp"
	var point: Vector2 = world.global_map_point()
	return journey.geography.biome_at(point.x, point.y)


static func survival(run: Node) -> String:
	if run.state == "results": return "defeat" if run.health <= 0 else "victory"
	if run.state not in ["run", "pause", "upgrade", "cashout", "cache", "event"]: return "lobby"
	# The horde is always in pursuit. Each stage has its own action score.
	var cue: String = STAGES[run.run_setup.stage]
	for mob in run.horde.mobs:
		if mob.hp <= 0.0: continue
		if mob.kind == &"boss": return "crown"
		if mob.champion: cue = "champion"
	return cue


static func legacy(host: Node) -> String:
	var world: Node3D = host.world
	if not is_instance_valid(world) or not is_instance_valid(world.player): return ""
	var space: String = host.session.data.space
	var chased := false
	for enemy in world.enemies:
		if not is_instance_valid(enemy) or enemy.hp <= 0 or enemy.get("guard_focus") != null: continue
		if enemy.get("retreating"): continue
		if enemy.has_method("engaged"):
			if not enemy.engaged(): continue
		elif enemy.phase not in ["chase", "windup", "active", "impact", "recovery"]:
			continue
		if enemy.id == "fane/bell_warden" or enemy.get("visual_variant") == "burial_guardian": return "boss"
		chased = true
	if chased: return "pursuit" if space == "surface" else "siege"
	if space == "hush": return "hush"
	if space == "dungeon": return "fane"
	if world.is_indoors(): return "camp"
	if world.has_method("is_campaign"):
		var point: Vector3 = world.player.position
		return LEGACY_REGIONS.get(world.terrain.region_at(point.x, point.z), "hearth")
	return "lake"
