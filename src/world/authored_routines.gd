extends Node3D
## The clock determines the current leg of each errand. A traveller who
## arrives from the far side of a mountain catches the villagers mid-shift
## without any animation, collision or pathfinding work in distant towns.

const Art := preload("res://src/world/authored_settlement_art.gd")
const Evidence := preload("res://src/world/evidence_props.gd")
const Tidewatch := preload("res://src/world/authored_tidewatch_town.gd")
const Harbour := preload("res://src/world/authored_harbour.gd")
# While the Sea Gate is open, Rusk sends both crews to the high street.
const DOCKHANDS := {
	"local_nell": [Vector2(-23, -14.5), "I left a basket of fry on the pier. If the tide comes that high they’ll get a second chance."],
	"local_tobin": [Vector2(-20.6, -13.2), "Both crews are here. Rusk says we stay off the piers till the sea gate’s shut."],
}
const WALK_SPEED := 1.42
const ARRIVAL := 87.0
const DEPARTURE := 102.0
# Start minute, next change, destination index and number of rounds.
# Shifts meet at the square. Overnight rounds are only for watchkeepers.
const SHIFTS := [
	[330, 480, 0, 2], [480, 675, 0, 3], [675, 790, 1, 1],
	[790, 975, 0, 3], [975, 1105, 1, 2], [1105, 1280, 2, 2], [1280, 1770, 2, 7],
]
const TITLES := {"wayfarers_rest": "Mara", "tidewatch": "Captain Rusk"}
const NIGHT_WATCH := ["tidewatch", "brine_crew", "region_dunewatch", "region_highwater", "local_wick"]

# Extra neighbours start their rounds at different times from the named
# residents. These are local offsets from the same town centres as the map.
const NEIGHBOURS := {
	"wayfarers_rest": [
		["local_ren", "Ren the Baker", "Barbarian", Vector2(12.5, -3.6), 8.0],
		["local_netty", "Netty Pearmain", "Ranger", Vector2(8.4, -0.8), 13.0],
	],
	"tidewatch": [
		["local_wick", "Wick", "Knight", Vector2(-8.2, 5), 21.0],
		["local_kit", "Kit the Fishmonger", "Rogue_Hooded", Vector2(-19.3, -3.1), 4.0],
		["local_ors", "Ors the Shipwright", "Barbarian", Vector2(-21.9, 0.5), 29.0],
		["local_nell", "Nell", "Ranger", Vector2(-12.3, 16.5), 15.0],
		["local_tobin", "Tobin", "Rogue", Vector2(3.4, 26.0), 27.0],
	],
	"mirecross": [["local_linn", "Linn the Smoker", "Ranger", Vector2(-9.6, 0.7), 10.0]],
	"briarstead": [["local_tarn", "Tarn", "Barbarian", Vector2(-9.8, 3.5), 24.0]],
	"brackenfold": [["local_bet", "Bet the Spinner", "Rogue", Vector2(3, -9.9), 17.0]],
	"windmere": [["local_fenn", "Fenn the Miller", "Knight", Vector2(-11.8, -4.1), 32.0]],
	"glasswell": [["local_aru", "Aru Belles", "Rogue", Vector2(-6.9, -6.3), 12.0]],
	"dunewatch": [["local_yara", "Yara", "Mage", Vector2(-11.6, 0.8), 18.0]],
	"reedharbor": [["local_leif", "Leif", "Rogue_Hooded", Vector2(11.7, -4.5), 26.0]],
	"highwater": [["local_till", "Till", "Mage", Vector2(8, 1.5), 8.0]],
}

# The three stops for each resident are their work, break and evening post.
# A straight walk from the starting position to each stop stays in open yard
# space. The final two columns give their departure minute and a work gesture.
const STOPS := {
	"wayfarers_rest": [Vector2(6.5, -1.1), Vector2(3.7, 7.4), Vector2(-2.1, -3.3), 16, "Interact"],
	"local_ren": [Vector2(8.5, -3.7), Vector2(14.9, -3.8), Vector2(13.9, -4.5), 9, "PickUp"],
	"local_iven": [Vector2(12.4, -1.6), Vector2(1.45, 5.55), Vector2(0.4, -2.4), 12, "PickUp"],
	"local_netty": [Vector2(5.2, 7.1), Vector2(11.4, -0.8), Vector2(2.9, -2.9), 11, "PickUp"],
	"tidewatch": [Vector2(6.6, -2.6), Vector2(-6.8, 4.8), Vector2(1.8, 6.9), 8, "Interact"],
	"brine_crew": [Vector2(9.8, 8.1), Vector2(11.1, -3.2), Vector2(4, 9.5), 13, "PickUp"],
	"local_wick": [Vector2(-11.9, 5.2), Vector2(-5.9, -2.5), Vector2(-11.7, 9.6), 18, "Interact"],
	"local_kit": [Vector2(-17.9, -6.1), Vector2(-21.1, -7.5), Vector2(-19.1, 1.1), 8, "PickUp"],
	"local_ors": [Vector2(-24.7, 0.9), Vector2(-22.7, -7.4), Vector2(-23.7, 4.9), 13, "Interact"],
	"local_nell": [Vector2(-12.3, 30), Vector2(-12.3, 22), Vector2(-12.3, 18), 4, "PickUp"],
	"local_tobin": [Vector2(3.4, 45), Vector2(3.4, 38), Vector2(3.4, 30), 6, "Interact"],
	"region_mirecross": [Vector2(3.8, -5.7), Vector2(1.2, 9.2), Vector2(8.9, -3.2), 5, "Interact"],
	"local_linn": [Vector2(-6.8, 0.8), Vector2(-5.8, 7.2), Vector2(-12.1, 1.6), 8, "PickUp"],
	"region_briarstead": [Vector2(7.3, -3.8), Vector2(1.4, -7.9), Vector2(-2.1, -10.4), 11, "Interact"],
	"local_tarn": [Vector2(-10.8, 5.8), Vector2(-4.5, 3.6), Vector2(-13.9, 5.7), 12, "PickUp"],
	"region_brackenfold": [Vector2(-6.8, 7.6), Vector2(-9.2, 6.1), Vector2(4.3, 9.3), 13, "PickUp"],
	"local_bet": [Vector2(-0.4, -10.8), Vector2(5.1, -4.1), Vector2(1.8, -13.1), 6, "Interact"],
	"region_windmere": [Vector2(-10.1, -5.6), Vector2(-5.5, -6.3), Vector2(-5.6, 10.2), 7, "Interact"],
	"region_windmere_cooper": [Vector2(5, 7.1), Vector2(10.4, 3.9), Vector2(11, 2.2), 18, "PickUp"],
	"local_fenn": [Vector2(-14.4, -6.5), Vector2(-10.3, -1.8), Vector2(-11.1, -5.9), 7, "PickUp"],
	"region_glasswell": [Vector2(-2.1, -7.4), Vector2(6.4, 6.9), Vector2(-4.8, -0.3), 10, "Interact"],
	"region_glasswell_keeper": [Vector2(7.4, 4.5), Vector2(3.8, -1.6), Vector2(7, -9.5), 17, "PickUp"],
	"local_aru": [Vector2(-8.1, -4.3), Vector2(-9.8, -1.4), Vector2(-8.2, -2.1), 10, "Interact"],
	"region_dunewatch": [Vector2(5.7, -6.6), Vector2(11.7, 0.4), Vector2(6.3, 6.8), 6, "Interact"],
	"local_yara": [Vector2(-8.8, -1.5), Vector2(-4.3, 4.3), Vector2(-14.7, -1.3), 14, "PickUp"],
	"region_reedharbor": [Vector2(-8.8, 8.3), Vector2(-10.4, -4.3), Vector2(-10.5, -4.7), 6, "Interact"],
	"region_reedharbor_mender": [Vector2(15.8, 5.9), Vector2(8.3, -4.8), Vector2(6.1, -6.2), 16, "PickUp"],
	"local_leif": [Vector2(13.2, -6.2), Vector2(10.7, 6.3), Vector2(14.1, -7.2), 8, "PickUp"],
	"region_highwater": [Vector2(-8.2, -9.6), Vector2(-6.4, 6.2), Vector2(-5.9, -6.3), 12, "Interact"],
	"local_till": [Vector2(9.4, -2.8), Vector2(3.5, 9.7), Vector2(4, 12.7), 7, "PickUp"],
}

# Main and side quest conversations still take priority. Off duty, neighbours
# talk about the work the player can see them doing and places worth visiting.
const LINES := {
	"wayfarers_rest": ["Netty saves the bruised fruit for me. Half the inn thinks my secret is cinnamon.",
		"The well water here is cold enough to set a cream. Try it on a hot day.",
		"Mind the last step. I leave the lamp out for the river hands."],
	"local_iven": ["Ren says I’m to keep an eye on the dough. I’ve marked the high water on the bowl.",
		"The well’s quiet now. I can hear the bucket bump the sides all the way down.",
		"I used to count the nights I’d been away. Now I count how many places to set. There’s always one for you."],
	"local_ren": ["One loaf for every wagon on the east road. I can tell how busy the bridge is by what’s left.",
		"Hear that wooden spoon? Little mill by the end stall. The sails catch if the flour gets wet.",
		"I knead the first batch before the birds wake. Takes both hands and all my patience."],
	"local_netty": ["A forked red ribbon means somebody left a little job unfinished. See the stones past Ren’s stall?",
		"Ren will trade a hot roll for a pear. He always asks for two.",
		"Every night I count the apples, and every morning one’s gone. Something small knows how to open a latch."],
	"tidewatch": ["A single bell brings the hands ashore. Two calls everyone up to the high street.",
		"Try a strip of smoked fish while it’s warm. The crew keep the pepper for themselves.",
		"The breakers hide the sound of oars. I count the returning lamps instead."],
	"brine_crew": ["Those flags dry faster than our coats. I can tell the ropes apart by touch now.",
		"The boats bring in silver fry for market. My brother always saves a few for the cat.",
		"Look past the white stones. That point of light over the bay is Brine Head."],
	"local_wick": ["A barrel rolled loose and beat us all to the shore. I check the wedges twice now.",
		"The hot fish goes first, then the tea. Nobody likes waiting for the kettle.",
		"Captain takes the bell side, I take the quay. We meet when the lamps need filling."],
	"local_kit": ["Ring the little bell by the lighthouse. The gulls think I’ve tipped out the fish heads. You’ll see.",
		"Ors says I owe him a fish pie. I say he owes me a boat. We meet in the middle over a roll.",
		"Sprat’s on the crate again. Scratch his chin for me, would you? He won’t let go of that fish."],
	"local_ors": ["The trick is to bend both sides while the wood’s still warm. I get through a lot of kettles.",
		"I built Kit a boat so light two hands could carry it. She filled it with pies and it took six.",
		"I leave the shed open. Have a look at the ribs on my bench next time you’re up Fish Row."],
	"local_nell": ["Take a look through the brass spyglass at the end of this pier. I can pick out my father’s boat before he can see me waving.",
		"Ten baskets up the slope. Ten empty ones back down. I take my break halfway.",
		"If Rusk sounds the warning, leave the catch and make for the high street. Fish can swim."],
	"local_tobin": ["My little finger fits through a new mesh. If my thumb gets through too, it’s time to mend it.",
		"Nell can tell whose net it is by the knots. I have to wait for somebody to complain.",
		"I’ve tied off the last patch. The light on the west wall will bring the last crew in."],
	"region_mirecross": ["A fresh reed makes a poor knot. Give it a morning in the wind.",
		"Those beds mark the last dry ground when the causeway floods.",
		"The fen folk bottle their own stars. Look for a green light on the road."],
	"local_linn": ["The trick is keeping the smoke cool enough to leave the skin silver.",
		"Blue jars for salt, green for mint. I mixed them up once. The crew still asks for mint fish.",
		"Cover the embers and they’ll keep till morning. The smell gives them away."],
	"region_briarstead": ["The sap goes in those casks before it sets. A warm hand is enough to soften it again.",
		"Bees come down the old road when the flowers open.",
		"I leave a crumb for the last pigeon. It never misses the house with the green roof."],
	"local_tarn": ["See how the rings lean to one side? That tree spent a lifetime holding up its neighbour.",
		"Someone’s been sending supper invitations by pigeon again. Look for the loft near the forest road.",
		"You can tell a dry log in the dark. Just knock the end and listen."],
	"region_brackenfold": ["A curl of wool on the hedge tells me which flock got out.",
		"Embers under the bread stone give the crust that colour.",
		"Late lambs keep me up. The loom by the road has a stripe for every day they made us wait."],
	"local_bet": ["This fleece takes a whole morning to dry. The sheep never seem to mind.",
		"I get a dye the colour of autumn from the last flowers in the bed.",
		"Hold a blanket up to the lamp. The finest ones show you the hill through the weave."],
	"region_windmere": ["I set spokes by the turn of the sails. The wind does the counting.",
		"The miller keeps a pair of sparrows in grain just to hear them quarrel.",
		"On still nights you can hear the ropes creak all the way from the wagon shelter."],
	"region_windmere_cooper": ["Tap the rim gently and listen. A loose hoop gives a second, smaller note.",
		"We split a loaf between shifts. The miller likes the heel.",
		"A full cask of grain sounds just like rain when you roll it."],
	"local_fenn": ["A handful off the top of the sack tells me how fine to set the stones.",
		"The children fly a red kite on the road to the north. I’ve used it to read the wind myself.",
		"The mill has a slow voice at night. I can sleep through the rumble but one loose peg wakes me."],
	"region_glasswell": ["See the tiny bubbles in that bottle? It’s the air the glass held when it cooled.",
		"Take water before the road east. Out there even the lizards wait for shade.",
		"The glass planets catch the last light long after the sun drops below the dunes."],
	"region_glasswell_keeper": ["The animals get the first water. Copper warms up quickly in the sun.",
		"The kiln crew counts every cup. That’s how they know to take a break.",
		"You can trace the buried water line by the cool stones."],
	"local_aru": ["Once the sand melts it looks like honey. That’s when I start turning the pipe.",
		"The well keeper lets me have the cracked jars. Another day in the kiln and they sing.",
		"That little orrery in the sand was our first commission. I made the smallest planet."],
	"region_dunewatch": ["I oil the pennant swivel before the caravan comes in. One stuck flag could cost us a whole day.",
		"Windward glass is the colour of water. Makes a thirsty caravan go quiet.",
		"At night I count arriving teams by the jingle of the lead animal’s bells."],
	"local_yara": ["I hang the cloth low so the wind carries the dust off without taking the laundry too.",
		"A pinch of salt in the tea helps on a long crossing.",
		"We pack the wagons by lamplight to be ready for the first cool wind."],
	"region_reedharbor": ["I mark the cask each time the lake rises. The deepest cut was my grandmother’s.",
		"The laundry tells me when the wind turns before I see a ripple on the lake.",
		"The old sounding rope goes stiff in the cold. We bring it up each evening."],
	"region_reedharbor_mender": ["A square knot will pull that tear shut. It opens again the moment you catch a fish.",
		"I buy one fish for the pot and one to show the apprentices where a net should give.",
		"Every house near the landing has a hook by the lamp for mending twine."],
	"local_leif": ["The catch is sold before the boats are dry. Everybody wants the first fish.",
		"I keep a strip of alder bark for the smoking rack. You can taste it in the skin.",
		"Bring the empty baskets in or the wind carries them all the way to the lake."],
	"region_highwater": ["We sight along the tower beam to read the distant gauges.",
		"Resin keeps the ice out of the lift cables. I buy a pot before every cold spell.",
		"An old lift cable sings when the snow is coming. Someone strung a whole harp of them up here."],
	"local_till": ["The little casks hold lamp oil. A spare wick goes under every lid.",
		"We get two breaks a day. I spend the first warming my hands and the second warming my feet.",
		"One lamp for each person on the ridge. Nobody shuts a door till they’re all back."],
}

const WEATHER_LINES := {
	"local_ren": "A wet loaf makes good pudding. Don’t tell Mara I said so.",
	"local_netty": "The apple skins split in rain like this. The bruised ones go straight to the inn.",
	"local_wick": "I know the captain by his boots in this weather. He’s the only one with a squeak on both feet.",
	"local_kit": "Sprat asks for shelter, gets a piece of fish, then goes round to the next stall and asks for shelter.",
	"local_ors": "Water coming in from above is fine. It’s the other direction that keeps me up.",
	"local_nell": "Wet baskets weigh twice as much going up. Funny how they still feel heavy coming down.",
	"local_tobin": "One good thing about rain. It shows you every hole in the net.",
	"local_linn": "I keep my kindling in the eel traps. A little roof goes a long way in the wet.",
	"local_tarn": "The larches catch most of it. Then they tip it down the back of your collar.",
	"local_bet": "I brought the fleece down before the rain. The pegs can stay where they are.",
	"local_fenn": "The sacks are off the ground, the grain’s out of the wet. Now it’s my turn.",
	"local_aru": "Pull your collar up. The last time it blew like this I found sand in a sealed bottle.",
	"local_yara": "Wind like this takes the colour off the flags. Can’t say there’s much it leaves on the washing.",
	"local_leif": "The gulls came in before the boats. They always know when it’s going to turn.",
	"local_till": "I can count every bootprint from the tower in this weather. Good to know who’s made it home.",
}

class Resident:
	var id: String
	var actor: Node3D
	var animator: AnimationPlayer
	var start: Vector2
	var at := Vector2.INF
	var post: Vector3
	var heading: float
	var lamp: Node3D
	var offset: float
	var title: String
	var stop := -1
	var travelling := false
	var last_gesture := -1
	var walking_clip: String
	var idle_clip: String


var geography: RefCounted
var surface: Node3D
var regional_sites: Node3D
var coast: Node3D
var motion := 1.0
var harbour_warning := false
var retired_keeper := false
var _town := ""
var _centre := Vector2.ZERO
var pilot_station := Vector2.INF
var _locals: Array[Resident] = []
var _weather := ""
var _cat := Vector3.ZERO


func _ready() -> void:
	set_physics_process(false)


func update_nearby(point: Vector2, minutes: float, weather: String) -> void:
	if _town != "" and point.distance_squared_to(_centre) > DEPARTURE * DEPARTURE: _leave()
	if _town == "":
		for town: String in NEIGHBOURS:
			var centre: Vector2 = surface.places[town]
			if point.distance_squared_to(centre) <= ARRIVAL * ARRIVAL:
				_arrive(town, centre)
				break
	if _town == "": return
	_weather = weather
	var active := false
	for person in _locals:
		_schedule(person, point, minutes)
		active = active or person.travelling
	set_physics_process(active)


func _arrive(town: String, centre: Vector2) -> void:
	_town = town
	_centre = centre
	if TITLES.has(town):
		_register(town, surface.residents[town], TITLES[town])
		if town == "wayfarers_rest" and retired_keeper:
			var at := _foot("local_iven", centre + Vector2(5, -1.5))
			_register("local_iven", Art.resident(self, at, "Iven", "Rogue_Hooded", 0.15), "Iven")
		if town == "tidewatch":
			_register("brine_crew", coast.crew, "Iona")
			_cat = surface.ground(centre + Tidewatch.CAT, Tidewatch.CRATE_HEIGHT)
	else:
		var residents: Dictionary = regional_sites.residents(town)
		if residents.is_empty():
			_town = ""
			return
		for id: String in residents: _register(id, residents[id])
	for neighbour: Array in NEIGHBOURS[town]:
		var at := _foot(neighbour[0], centre + neighbour[3])
		var actor := Art.resident(self, at, neighbour[1], neighbour[2], 0.15)
		_register(neighbour[0], actor, neighbour[1], neighbour[4])


func _foot(id: String, at: Vector2) -> Vector3:
	if id in DOCKHANDS and not harbour_warning:
		return Vector3(at.x, Harbour.deck_height(at), at.y)
	return regional_sites._ground(at)


func _register(id: String, actor: Node3D, title := "", offset := 0.0) -> void:
	var person := Resident.new()
	person.id = id
	person.title = title
	person.offset = offset
	person.actor = actor
	person.animator = actor.get_node("Routine")
	person.animator.active = true
	var foot := to_local(actor.global_position)
	person.start = Vector2(foot.x, foot.z)
	person.walking_clip = "Walking_A" if _locals.size() % 2 == 0 else "Walking_B"
	person.idle_clip = "Idle_A" if _locals.size() % 2 == 0 else "Idle_B"
	_locals.append(person)


func _leave() -> void:
	for person in _locals:
		if not is_instance_valid(person.actor) or not person.actor.is_inside_tree(): continue
		if person.id.begins_with("local_"):
			person.actor.queue_free()
		else:
			person.animator.active = false
			person.actor.global_position = to_global(regional_sites._ground(person.start))
			if person.lamp: person.lamp.queue_free()
			person.actor.remove_meta("line")
	_locals.clear()
	_town = ""
	set_physics_process(false)


func _schedule(person: Resident, point: Vector2, minutes: float) -> void:
	var plan: Array = STOPS[person.id]
	var time := fposmod(minutes + person.offset, 1440.0)
	var clock := time + 1440.0 if time < 330.0 else time
	var shift: Array = SHIFTS[0]
	for candidate: Array in SHIFTS:
		if clock < candidate[1]:
			shift = candidate
			break
	var stop: int = shift[2]
	var rounds: int = shift[3]
	if shift[0] == 1280 and person.id not in NIGHT_WATCH:
		rounds = 1
	elif rounds > 1 and int(plan[3]) % 2 == 0:
		rounds += 1
	var duration := float(shift[1] - shift[0]) / rounds
	var phase := fposmod(clock - shift[0], duration)
	var destination: Vector2 = _centre + plan[stop]
	var distance := person.start.distance_to(destination)
	var depart: float = plan[3]
	var back := duration - 6.0 - depart * 0.28
	var outbound := phase - depart
	var inbound := back - phase
	var span := clampf(minf(outbound, inbound) * WALK_SPEED, 0.0, distance)
	var ashore := harbour_warning and person.id in DOCKHANDS
	var at: Vector2 = _centre + DOCKHANDS[person.id][0] if ashore else person.start.move_toward(destination, span)
	if ashore: span = 0.0
	if person.id == "region_mirecross" and pilot_station.is_finite():
		at = pilot_station
		span = 0.0
	var walking := span > 0.0 and span < distance
	var direction := destination - person.start
	if not walking and point.distance_squared_to(at) < 2.6 * 2.6:
		direction = point - at
	elif walking and inbound < outbound:
		direction *= -1.0
	elif span <= 0.0:
		direction = Vector2(0.15, 1.0)
	if person.at != at:
		person.at = at
		var foot := to_global(_foot(person.id, at))
		# Keep the intended foot relative to the surface when a terrain
		# rebase happens between the slow update and a walking frame.
		person.post = person.actor.get_parent().to_local(foot)
		if person.stop == -1 or person.actor.position.distance_squared_to(person.post) > 0.8:
			person.actor.position = person.post
			if person.id in DOCKHANDS: person.actor.reset_physics_interpolation()
	person.heading = atan2(direction.x, direction.y)
	person.travelling = person.actor.position.distance_squared_to(person.post) > 0.00001
	if not person.travelling: person.actor.rotation.y = person.heading
	# On the square keep the local history that first introduces each region.
	if person.id.begins_with("region_") and span == 0.0:
		person.actor.remove_meta("line")
	elif person.stop != stop or not person.actor.has_meta("line"):
		person.actor.set_meta("line", LINES[person.id][stop])
	person.stop = stop
	_set_lamp(person, time < 360.0 or time >= 1110.0)
	_animate(person, walking, span >= distance, phase, plan[4])


func _physics_process(delta: float) -> void:
	for person in _locals:
		if not person.travelling: continue
		var actor := person.actor
		actor.position = actor.position.move_toward(person.post, WALK_SPEED * delta * 1.1)
		actor.rotation.y = lerp_angle(actor.rotation.y, person.heading, minf(1.0, delta * 15.0))


func _animate(person: Resident, walking: bool, working: bool, phase: float, gesture: String) -> void:
	var animator := person.animator
	var clip := person.walking_clip if walking else person.idle_clip
	var pulse := floori(phase / 11.0)
	if working and person.stop != 2 and motion > 0.0:
		if pulse != person.last_gesture:
			person.last_gesture = pulse
			clip = gesture if person.stop == 0 else "Use_Item"
		elif animator.current_animation in ["Interact", "PickUp", "Use_Item"]: return
	if animator.current_animation != clip:
		animator.play(clip, 0.15, 0.88 if walking else 1.0)


func _set_lamp(person: Resident, night: bool) -> void:
	if not night:
		if person.lamp: person.lamp.hide()
		return
	if not person.lamp:
		person.lamp = Evidence.lantern(person.actor, Vector3(-0.42, 0.43, 0.15))
		person.lamp.scale = Vector3.ONE * 0.49
		for visual: GeometryInstance3D in person.lamp.find_children("*", "GeometryInstance3D", true, false):
			visual.visibility_range_end = 58.0
	person.lamp.show()


func targets(stage: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if _town == "tidewatch":
		result.append({"id": "local_sprat", "prompt": "Scratch Sprat’s chin", "position": to_global(_cat)})
	for person in _locals:
		if person.title == "" or person.id == "brine_crew" or person.id == stage: continue
		var id := person.id if person.id.begins_with("local_") else "local_" + person.id
		result.append({"id": id, "prompt": "Talk to " + person.title, "position": person.actor.global_position + Vector3.UP * 0.1})
	return result


func anchor(id: String) -> Vector3:
	if id == "local_sprat" and _town == "tidewatch": return to_global(_cat)
	for person in _locals:
		if id == person.id or id == "local_" + person.id: return person.actor.global_position + Vector3.UP * 0.1
	return Vector3.INF


func act(id: String) -> Dictionary:
	if id == "local_sprat" and _town == "tidewatch":
		var purr := "Sprat tips his chin up. He purrs so hard the little silver fish in his mouth starts to wag its tail."
		if _weather in ["rain", "storm"]: purr = "Sprat tucks his ears under your sleeve. The fish stays outside in the rain."
		return {"speaker": "Sprat", "message": purr}
	for person in _locals:
		if id != person.id and id != "local_" + person.id: continue
		if harbour_warning and person.id in DOCKHANDS:
			return {"speaker": person.title, "message": DOCKHANDS[person.id][1]}
		var line: String = person.actor.get_meta("line")
		if WEATHER_LINES.has(person.id) and _weather in ["rain", "storm", "dust", "snow"]:
			line = WEATHER_LINES[person.id]
		return {"speaker": person.title, "message": line}
	return {}
