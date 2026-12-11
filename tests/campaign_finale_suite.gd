extends SceneTree

const Finale = preload("res://src/game/campaign_finale.gd")
const Story = preload("res://src/game/campaign_story.gd")
const Festival = preload("res://src/game/festival_emergency.gd")
const Rescue = preload("res://src/game/hush_rescue.gd")

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	_check_legacy_and_seal()
	_check_restoration()
	_check_open_roads()
	_check_bargain()
	_check_dawn_relays()
	_check_dawn_watch()
	for failure in failures: push_error(failure)
	print("CAMPAIGN_FINALE_CHECK %s · %d checks · %d failures"
		% ["PASSED" if failures.is_empty() else "FAILED", checks, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _check_legacy_and_seal() -> void:
	var district := _expedition()
	var road := _court_route("tablet", "anchor")
	var legacy := road.duplicate()
	legacy.last_relay = "seal"
	_check(Finale.valid({}, legacy, district), "legacy route-only seal remains valid")
	_check(Finale.ending({}, legacy) == "seal" and Finale.summary({}, legacy).contains("sealed"), "legacy epilogue still names its ending")
	var incomplete := road.duplicate()
	incomplete.erase("pale_court")
	_check(Finale.endings({}, incomplete, district).is_empty(), "cannot commit before obtaining the Court method")
	_check(Finale.preparation({}, "western_relay", {}, district).has("align"), "repairs can start before clearing the Court")
	_check(Finale.preparation({}, "pale_court", incomplete, district).is_empty(), "housing instructions require the Court record")
	var failed_escort := {"plan": "refuge", "outcome": "failed"}
	_check(Story.valid_thornrest(failed_escort, road), "a failed escort keeps the fallback Court lead")
	_check(not Story.valid_thornrest(failed_escort, _court_route("tablet", "refuge")),
		"a failed escort cannot record a successful Thornrest watch")
	_check(Story.valid_thornrest({}, _court_route("tablet", "refuge")),
		"an earlier completed refuge keeps its available Thornrest support")
	var choices := Finale.endings({}, road, district)
	_check(choices.size() == 4 and choices.seal.available, "closure tablet reaches seal without preparation or allies")
	_check(not choices.restore.available and choices.restore.detail.contains("Western Road relay"), "restoration lists unfinished relay")
	_check(not choices.open.available and choices.open.detail.contains("Nobody is free to guard"),
		"open road explains why no guard can be recruited")
	var fort_record := {}
	_check(Finale.prepare(fort_record, "last_relay", "rally_surface", road, district, "relief_crews").accepted
		and fort_record.preparation.surface_watch == "relief_crews", "rescued Nessa crews can support the surface crossing")
	_check(Finale.valid(fort_record, road, district, "relief_crews") and not Finale.valid(fort_record, road, district),
		"later support must come from a committed fort outcome")
	_check(not choices.bargain.available and choices.bargain.detail.contains("Listener’s terms"),
		"offer points to the terms that must be read")
	var original := district.duplicate(true)
	var result := _commit({}, "seal", road, district)
	_check(result.passage == "sealed" and original == district, "seal records closure without changing rescue outcomes")


func _check_restoration() -> void:
	var district := _expedition()
	var road := _court_route("register", "anchor")
	var record := {}
	_check(not Finale.prepare(record, "western_relay", "couple", road, district).accepted and record.is_empty(),
		"cannot secure a coupling before alignment")
	for relay: String in Finale.RELAYS:
		_prepare(record, relay, "align", road, district)
		_check(not Finale.endings(record, road, district).restore.available, "alignment alone does not fix the relay")
		_prepare(record, relay, "couple", road, district)
	_check(not Finale.endings(record, road, district).restore.available, "restoration still needs the housing directions")
	_prepare(record, "pale_court", "study_housing", road, district)
	_check(Finale.endings(record, road, district).restore.available, "all three live relays enable restoration")
	var before := district.duplicate(true)
	_check(_commit(record, "restore", road, district).passage == "stabilised" and before == district,
		"restoration keeps crossings usable without inventing returned people")


func _check_open_roads() -> void:
	var district := _expedition()
	var road := _court_route("tablet", "anchor")
	_check(Finale.hush_watch_departure(district, ["miri"], "").is_empty(),
		"Miri leaving alone does not close the watch option")
	var first_warning := Finale.hush_watch_departure(district, ["miri", "tavin"], "")
	_check(first_warning.contains("The Open Roads") and first_warning.contains("Bringing Tavin home closes that option"),
		"the crossing confirmation names the ending and distinguishes the departing volunteer from Miri")
	var fest := {}
	_check(Festival.act(fest, "workbench", "unsettled").accepted, "festival briefing supplies backup volunteers")
	_check(Festival.act(fest, "volunteers", "unsettled").accepted, "festival volunteers reached the refuge")
	_check(Festival.act(fest, "withdraw", "unsettled").accepted, "festival survives closing the opportunity")
	district.festival = fest
	var record := {}
	_tune_all(record, road, district)
	_prepare(record, "last_relay", "survey_lane", road, district)
	_prepare(record, "last_relay", "rally_surface", road, district)
	_check(record.preparation.surface_watch == "festival", "actual festival volunteers can guard the surface")
	_check(not Finale.endings(record, road, district).open.available, "surface commitment alone cannot open the road")
	_check(Finale.preparation(record, "hush_notice", road, district).is_empty(), "ask Hush group on their side")
	_cross(district, "hush")
	_prepare(record, "hush_notice", "rally_hush", road, district)
	_check(Finale.endings(record, road, district).is_empty(), "no final confirmation from inside the Hush")
	_cross(district, "surface")
	_check(Finale.endings(record, road, district).open.available, "lane and two commitments enable an open route")
	var stale_district := district.duplicate(true)
	_extract(stale_district, ["tavin"])
	_check(Finale.valid(record, road, stale_district), "prior consent remains recorded after Tavin returns")
	_check(not Finale.endings(record, road, stale_district).open.available, "absent guard invalidates open choice")
	_check(Finale.endings(record, road, stale_district).seal.available, "absent guard leaves seal accessible")
	var old_records := district.duplicate(true)
	_cross(district, "hush")
	_check(Rescue.act(district, "follow", "tavin").accepted and Rescue.act(district, "wait", "elin").accepted,
		"both eligible watchers can be away from their posts before commitment")
	_cross(district, "surface")
	_check(_commit(record, "open", road, district).passage == "guarded", "open roads preserves guarded passage")
	_check(Finale.hush_watchers(district) == ["tavin", "elin"] and Finale.HUSH_WATCH.all(func(id):
		return district.hush.people[id].status == "watch" and district.hush.people[id].anchor == Rescue.GATHER),
		"commitment posts both pledged neighbours even if they were previously waiting or following")
	_check(Finale.valid(record, road, old_records) and Finale.hush_watchers(old_records) == ["tavin", "elin"],
		"older committed saves still read both default posted watchers")
	var old_moved := old_records.duplicate(true)
	_cross(old_moved, "hush")
	_check(Rescue.act(old_moved, "wait", "elin").accepted and Finale.valid(record, road, old_moved)
		and Finale.hush_watchers(old_moved) == ["tavin"], "an older manual order keeps its watcher off duty")
	_check(Finale.hush_watch_departure(district, ["tavin"], "open").contains("leaves one neighbour on watch"),
		"the crossing previews reduced coverage after commitment")
	var reassigned := district.duplicate(true)
	_cross(reassigned, "hush")
	_check(Rescue.act(reassigned, "follow", "tavin").accepted and Rescue.act(reassigned, "wait", "elin").accepted
		and Finale.hush_watchers(reassigned).is_empty(), "following and waiting both take a watcher off duty")
	_check(not Rescue.act(reassigned, "watch", "miri").accepted, "Miri cannot be assigned someone else’s post")
	_check(Rescue.act(reassigned, "watch", "elin").accepted and Rescue.validate(reassigned).is_empty()
		and Finale.hush_watchers(reassigned) == ["elin"], "an explicit order restores coverage at the gathering point")
	var preserved: Dictionary = JSON.parse_string(JSON.stringify(reassigned))
	_check(Finale.valid(record, road, preserved) and Finale.hush_watchers(preserved) == ["elin"],
		"reloading current coverage preserves the original two commitments")
	var uncommitted := road.duplicate()
	uncommitted.erase("last_relay")
	_check(not Finale.valid({}, uncommitted, preserved), "the alternate watch order requires a committed guarded crossing")
	_extract(district, ["tavin"])
	_check(Finale.valid(record, road, district), "later post-ending rescue preserves the historical commitment")
	_check(Finale.hush_watch_summary(district).contains("Elin is guarding") and Finale.hush_watchers(district) == ["elin"],
		"the remaining neighbour still holds the far side")
	_check(Finale.hush_watch_departure(district, ["elin"], "open").contains("will stay open"),
		"the last watcher can come home without closing the passage")
	_extract(district, ["elin"])
	_check(Finale.valid(record, road, district) and record.result.passage == "guarded"
		and Finale.hush_watch_summary(district).contains("No one is guarding"),
		"the committed outcome survives the last watcher leaving and the crossing reports current coverage")


func _check_bargain() -> void:
	var district := _expedition()
	var road := _court_route("register", "refuge")
	var before: int = district.potions
	var record := {}
	_prepare(record, "last_relay", "terms/miri", road, district)
	_check(Finale.endings(record, road, district).bargain.detail.contains("Miri"), "confirmation names the person and terms")
	var stale_district := district.duplicate(true)
	_extract(stale_district, ["miri"])
	_check(not Finale.endings(record, road, stale_district).bargain.available, "physically rescuing the named person voids the offer")
	_check(not Finale.commit(record, "bargain", road, stale_district).accepted, "void offer cannot transfer anybody")
	var partial_road := road.duplicate()
	var partial := district.duplicate(true)
	var partial_record := record.duplicate(true)
	_check(_commit(partial_record, "bargain", partial_road, partial).returned == ["miri"], "bargain names exactly one recorded person")
	_check(partial.hush.people.miri.status == "returned" and partial.hush.people.tavin.status == "missing", "bargain transfers only the named survivor")
	_check(partial.potions == before and Rescue.validate(partial).is_empty(), "single rescue leaves a valid group state")
	_extract(district, ["elin", "tavin"])
	_check(district.potions == before, "reward waits for all three")
	_check(_commit(record, "bargain", road, district).passage == "listener", "bargain retains the Listener’s passage")
	_check(district.hush.reward_claimed and district.potions == before + 1 and Rescue.validate(district).is_empty(),
		"bargain completing the group grants the draught exactly once")
	_check(not Finale.commit(record, "bargain", road, district).accepted and district.potions == before + 1,
		"retry leaves previously returned people and draught intact")


func _check_dawn_relays() -> void:
	var district := _expedition()
	var state := {"district": {"state": district}}
	district.festival = {}
	for action in ["halia", "volunteers", "workers"]:
		_check(Festival.act(district.festival, action, "").accepted, "save two market groups " + action)
	Finale.connect_allies(state)
	_check(not state.has("finale"), "a legacy journey never gains automatic stones")
	district.dawn_quest = true
	Finale.connect_allies(state)
	_check(not state.has("finale"), "the eastern trail waits for Miri")
	_extract(district, ["miri"])
	Finale.connect_allies(state)
	_check(state.finale.preparation == {"western_relay": "ready"} and Finale.valid(state.finale, {}, district),
		"two rescues light just the Western stone on Miri’s return")
	var road := {"thornrest": "anchor", "pale_court": "tablet"}
	state.road_story = road
	state.thornrest_work = {"plan": "anchor", "outcome": "completed"}
	state.relay_release = "primed"
	Finale.connect_allies(state)
	var record: Dictionary = state.finale
	_check(record.preparation.forest_relay == "ready" and not record.preparation.has("last_relay")
		and not record.preparation.has("lane"), "Thornrest alone lights the Forest stone without bypassing the Listener")
	_check(not Finale.prepare(record, "last_relay", "light", road, district).accepted,
		"the Court stone cannot be lit like a roadside stone")
	state.relay_release = "ready"
	Finale.connect_allies(state)
	_check(not Finale.endings(record, road, district).restore.available, "three lights still need the Crown instructions")
	_prepare(record, "pale_court", "study_housing", road, district)
	var resumed: Dictionary = JSON.parse_string(JSON.stringify(state))
	var original := resumed.duplicate(true)
	Finale.connect_allies(resumed)
	_check(resumed == original and Finale.valid(resumed.finale, resumed.road_story, resumed.district.state),
		"resuming the journey preserves every preparation and survivor")
	_commit(record, "restore", road, district)


func _check_dawn_watch() -> void:
	var district := _expedition()
	_extract(district, ["miri"])
	district.dawn_quest = true
	district.festival = {}
	for action in ["halia", "volunteers", Festival.WITHDRAW]:
		_check(Festival.act(district.festival, action, "").accepted, "save volunteers only " + action)
	var road := {"thornrest": "anchor", "pale_court": "shutoff"}
	var state := {"district": {"state": district}, "road_story": road, "relay_release": "ready",
		"thornrest_work": {"plan": "refuge", "outcome": "withdrawn"}}
	Finale.connect_allies(state)
	var record: Dictionary = state.finale
	_check(record.preparation == {"last_relay": "ready", "lane": true},
		"withdrawals earn neither roadside stone")
	var manual := record.duplicate(true)
	manual.preparation.western_relay = "aligned"
	for stone in ["western_relay", "forest_relay"]:
		_prepare(manual, stone, "light", road, district)
		_check(Finale.preparation(manual, stone, road, district).is_empty(), "a woken stone needs no second action")
	_prepare(manual, "pale_court", "study_housing", road, district)
	_check(Finale.endings(manual, road, district).restore.available, "the player can restore both missed stones by hand")
	var alone := district.duplicate(true)
	alone.festival.steps = [Festival.WITHDRAW]
	_check(not Finale.prepare(record, "last_relay", "signal_watch", road, alone).accepted,
		"a withdrawn crew cannot answer the lantern")
	_prepare(record, "last_relay", "signal_watch", road, district)
	_check(record.preparation.surface_watch == "festival" and not Finale.valid(record, road, alone),
		"the saved watch depends on the volunteers actually rescued")
	var different_route := {"thornrest": "refuge", "pale_court": "shutoff"}
	_check(not Finale.valid(record, different_route, district)
		and not Finale.endings(record, different_route, district).open.available,
		"a pledge from the market cannot stand in for a different route’s Thornrest watch")
	var unlit := record.duplicate(true)
	unlit.preparation.erase("last_relay")
	_check(not Finale.endings(unlit, road, district).open.available,
		"a marked lane and both watches still need the Court stone")
	var rescued := district.duplicate(true)
	_extract(rescued, ["elin"])
	_check(not Finale.commit(record, "open", road, rescued).accepted and Finale.valid(record, road, rescued),
		"bringing Elin home voids the proposal without invalidating its checkpoint")
	var terms := record.duplicate(true)
	_prepare(terms, "last_relay", "terms/elin", road, district)
	_check(not Finale.endings(terms, road, rescued).bargain.available
		and Finale.preparation(terms, "last_relay", road, rescued).has("terms/tavin"),
		"the Listener can still offer Tavin after Elin has come home")
	var choices := Finale.endings(record, road, district)
	_check(choices.open.available and not choices.restore.available, "guards can hold a single stone but cannot stabilise it")
	_commit(record, "open", road, district)
	_check(Finale.hush_watchers(district) == ["tavin", "elin"] and district.hush.people.miri.status == "returned",
		"the lantern posts both neighbours and leaves Miri safe")
	var before := state.duplicate(true)
	Finale.connect_allies(state)
	_check(state == before, "revisiting the valley never rewrites a committed ending")


func _court_route(source: String, assignment: String) -> Dictionary:
	return {"nessa_fort": "orders", "thornrest": assignment, "pale_court": source}


func _expedition() -> Dictionary:
	var district := {"completed": true, "hush": Rescue.new_record(), "space": "surface", "last_safe_space": "surface",
		"lantern": true, "potions": 3}
	for action in ["visit", "take_village", "boundary", "lysa", "route_diagram"]:
		_check(Rescue.act(district, action, "").accepted, "prepare expedition " + action)
	district.space = "dungeon"
	for action in ["read_mark", "upgrade"]:
		_check(Rescue.act(district, action, "").accepted, "prepare lantern " + action)
	district.space = "surface"
	_check(Rescue.act(district, "reveal", "").accepted, "reveal threshold")
	_cross(district, "hush")
	_check(Rescue.act(district, "miri_witness", "").accepted, "confirm actual residents")
	_cross(district, "surface")
	_check(Rescue.validate(district).is_empty(), "fixture establishes a valid Hush expedition")
	return district


func _extract(district: Dictionary, people: Array) -> void:
	_cross(district, "hush")
	for id in people:
		_check(Rescue.act(district, "follow", id).accepted, "ask survivor to follow " + id)
		_check(Rescue.gather(district, id, Rescue.ENTRY), "escort to the arch " + id)
	_cross(district, "surface", people)


func _cross(district: Dictionary, destination: String, people: Array = []) -> void:
	_check(Rescue.transfer(district, destination, Vector3.ZERO, people).accepted, "cross to " + destination)


func _tune_all(record: Dictionary, road: Dictionary, district: Dictionary) -> void:
	for relay: String in Finale.RELAYS:
		_prepare(record, relay, "align", road, district)
		_prepare(record, relay, "couple", road, district)


func _prepare(record: Dictionary, station: String, action: String, road: Dictionary, district: Dictionary) -> void:
	_check(Finale.prepare(record, station, action, road, district).accepted, "prepare " + station + " " + action)
	_check(Finale.valid(JSON.parse_string(JSON.stringify(record)), road, district), "prepared facts survive reload " + action)


func _commit(record: Dictionary, id: String, road: Dictionary, district: Dictionary) -> Dictionary:
	_check(Finale.endings(record, road, district).get(id, {}).get("available", false), "offers prepared ending " + id)
	_check(Finale.commit(record, id, road, district).accepted, "commits ending " + id)
	road.last_relay = id
	var resumed: Dictionary = JSON.parse_string(JSON.stringify(record))
	_check(Finale.valid(resumed, road, district), "ending validates on reload " + id)
	_check(Finale.summary(resumed, road).begins_with(Finale.TITLES[id]), "ending recap label " + id)
	_check(Finale.ending(resumed, road) == id and Finale.endings(resumed, road, district).is_empty(),
		"resolved ending remains final " + id)
	var tampered := resumed.duplicate(true)
	tampered.result.passage = "changed"
	_check(not Finale.valid(tampered, road, district), "mismatched passage invalidates the result " + id)
	return resumed.get("result", {})


func _check(pass_case: bool, context: String) -> void:
	checks += 1
	if not pass_case: failures.append(context)
