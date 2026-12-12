extends RefCounted

const MAX_MOBS := 144
const WAVE_SECONDS := 30.0
const CHAMPION_SECONDS := 60.0
const CHAMPIONS_PER_CROWN := 5
const RETIRE_DISTANCE := 38.0
const PACK_ENTRY_MIN := 12.5
const PACK_ENTRY_MAX := 19.5
const CROSSFIRE_START := 14.0
const CROSSFIRE_WARNING := 2.5
const CROSSFIRE_ACTIVE := 0.6
const CROSSFIRE_HALF_WIDTH := 3.0
const CROSSFIRE_DAMAGE := 24

enum CrossfirePhase { OFF, WARNING, ACTIVE }
const BOSS_WAVE := 10
const HONK_RADIUS := 5.8
const HONK_WINDUP := 0.9
const CROWN_HONK_RECOVERY := 5.3
const ENRAGE_HONK_DELAY := 0.6
const ENRAGED_HONK_RECOVERY := 3.8
const SPIT_WINDUP := 0.62
const POTSHOT_SPEED := 8.3
const STRAIGHT_DISTANCE := 12.0
const MAX_POTSHOTS := 42
const POTSHOT_HIT_RADIUS_SQUARED := 0.62
const POTSHOT_ANGLES := [0.0]
const CHAMPION_POTSHOT_ANGLES := [-0.25, 0.0, 0.25]
const CELL_SIZE := 2.0
const PLAYER_CONTACT_RADIUS := 0.42
const RUSH_ACTIVE_SECONDS := 0.34
const GOOSE_RUSH_SECONDS := 0.76
const CROWNED_RUSH_SECONDS := 0.91
const CROWN_NAMES := ["Crowned goose", "Gooseberry Queen", "Grand Soupremacy", "Necromancer General"]
const CROWN_IDS := [&"boss", &"queen", &"soup", &"general"]
const CROWN_HP := [1350.0, 1550.0, 1750.0, 1900.0]
const JAM_RADIUS := 1.45
const JAM_SECONDS := 4.0
const MAX_JAM := 48
const ROYAL_COMMAND := 1.05
const FLOCK_WINDUP := 0.81
const BOIL_WINDUP := 0.82
const SUMMON_WINDUP := 1.18
const VOLLEY_SPOKES := 8
const MAX_GRAVES := 12
const CROWN_RUSH_RECOVERY := 2.9
const ENRAGED_RUSH_RECOVERY := 1.9
const RUSH_WINDUP_SPEED := 0.14
const RUSH_SPEED := 2.8
const NEIGHBORS := [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1),
	Vector2i(-1, 0), Vector2i.ZERO, Vector2i(1, 0),
	Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1)]

const KINDS := [&"skull", &"goose", &"pot", &"boss"]
const WAVES := [
	"The Hollowed clock in", "Aggressive poultry", "The pots unionize",
	"An absolute honkstorm", "The kitchen flanks", "Skeletons fan out",
	"Goose court attacks from two sides", "Poultry fan out", "The last quiet minute",
	"The Goose has flankers",
]
const FILE := [0.0, 0.34, -0.34, 0.68, -0.68]
const FAN := [0.0, 0.72, -0.72, 1.44, -1.44]
const PINCER_SEPARATION := 2.4
const PINCER := [0.0, PINCER_SEPARATION, 0.34, PINCER_SEPARATION + 0.34, -0.34]
const CUT_OFF_ANGLES := [0.04, 0.28, 0.88, 1.11, 1.55]
const CUT_OFF_DISTANCES := [PACK_ENTRY_MIN, 16.8, 13.5, 18.5, 16.0]
const FORMATIONS := [FILE, FILE, FAN, FILE, PINCER, FAN, PINCER, FAN, FILE, PINCER]

class Mob:
	var kind: StringName
	var point: Vector2
	var facing := Vector2.DOWN
	var knockback := Vector2.ZERO
	var hp: float
	var max_hp: float
	var speed: float
	var damage: int
	var body_radius: float
	var born := 0.0
	var flash := 0.0
	var phase := 0.0
	var rush_in := 0.0
	var honk_in := 2.4
	var honk_charge := 0.0
	var honk_hit := false
	var spit_in := 1.3
	var spit_charge := 0.0
	var champion := false
	var enraged := false
	var stun := 0.0
	var speed_factor := 1.0
	var crown := 0
	var command_in := 0.72
	var command_left := 0.0
	var command_duration := 0.0
	var command_issued := false
	var command_count := 0
	var volleys := 0
	var jet_angle := 0.0
	var last_jam := Vector2.INF
	var summoned := false
	var march := 0.0
	var mini := false
	var royal_charge := false
	var destination := Vector2.INF

	func stun_for(seconds: float) -> void:
		if champion or kind == &"boss" or seconds <= 0.0:
			return
		stun = maxf(stun, seconds)
		phase = 0.0
		spit_charge = 0.0
		march = 0.0
		royal_charge = false
		rush_in = maxf(rush_in, 0.65)
		spit_in = maxf(spit_in, 0.65)

	func rush_speed() -> float:
		return speed * speed_factor * (1.85 if royal_charge else 1.0)

	func marching_spokes() -> int:
		return 12 if enraged else 9

	func march_heading(index: int) -> Vector2:
		# During the tell, preview the same formation the next cast will use.
		var cast := command_count + int(command_left > 0.0)
		return facing.rotated((index + 0.5 * (cast % 2)) * TAU / marching_spokes())

	func contact_reach() -> float:
		return body_radius + PLAYER_CONTACT_RADIUS

	func is_winding_up() -> bool:
		return phase > RUSH_ACTIVE_SECONDS

	func rush_warning_distance(delta: float) -> float:
		var windup_seconds := maxf(0.0, phase - RUSH_ACTIVE_SECONDS)
		if delta <= 0.0:
			return rush_speed() * (windup_seconds * RUSH_WINDUP_SPEED + RUSH_ACTIVE_SECONDS * RUSH_SPEED)
		# Movement checks the phase after decrementing it, including on the last charge frame.
		var windup_frames := maxi(0, ceili(windup_seconds / delta) - 1)
		var rush_frames := ceili(phase / delta) - windup_frames
		return rush_speed() * delta * (windup_frames * RUSH_WINDUP_SPEED + rush_frames * RUSH_SPEED)

	func potshot_angles() -> Array:
		return CHAMPION_POTSHOT_ANGLES if champion else POTSHOT_ANGLES

	func hit(damage_amount: float, push: Vector2) -> void:
		hp -= damage_amount
		flash = 0.13
		knockback = push
		if kind == &"boss" and not enraged and hp > 0.0 and hp <= max_hp * 0.5:
			enraged = true
			command_in = minf(command_in, 0.65)
			honk_in = minf(honk_in, ENRAGE_HONK_DELAY)
			rush_in = minf(rush_in, ENRAGED_RUSH_RECOVERY)

class Potshot:
	var point: Vector2
	var previous_point := Vector2.INF
	var heading: Vector2
	var damage: int
	var life := 2.15

class Jam:
	var point: Vector2
	var life := JAM_SECONDS

var mobs: Array[Mob] = []
var potshots: Array[Potshot] = []
var speed_factor := 1.0
var jam: Array[Jam] = []
var _graves: Array[Mob] = []
var rng := RandomNumberGenerator.new()
var region: int
var wave := 1
var next_spawn := 0.15
var next_champion := CHAMPION_SECONDS
var last_impact_source := &""
var crossfire := false
var lane_phase := CrossfirePhase.OFF
var lane_direction := Vector2.RIGHT
var lane_seconds := 0.0
var lane_origin := Vector2.ZERO
var _lane_wave := -1
var _pack_index := 0
var _last_entry := Vector2.ZERO
var _straight_distance := 0.0
var _stride := Vector2.ZERO
var _lane_offset: int
var _bins := {}


func _init(seed_value: int, enable_crossfire := false, stage_id := 0) -> void:
	rng.seed = seed_value ^ 0x61CADE
	region = stage_id
	crossfire = enable_crossfire
	_lane_offset = posmod(seed_value, 4)


func wave_title() -> String:
	if wave == BOSS_WAVE and region > 0:
		return ["", "The Queen calls her flock", "The soup is boiling", "The graves stir"][region]
	return WAVES[mini(wave, BOSS_WAVE) - 1] if wave <= BOSS_WAVE else "Overtime · %d" % (wave - BOSS_WAVE)


func next_champion_kind() -> StringName:
	var minute := roundi(next_champion / CHAMPION_SECONDS)
	if minute % CHAMPIONS_PER_CROWN == 0:
		return &"boss"
	return &"pot" if minute % 2 == 0 else &"goose"


func next_crown_time() -> float:
	var period := CHAMPION_SECONDS * CHAMPIONS_PER_CROWN
	return ceilf(next_champion / period) * period


static func champion_name(kind: StringName) -> String:
	match kind:
		&"boss": return "Crowned goose"
		&"pot": return "Soup pot champion"
		_: return "Goose champion"


static func crown_name(stage_id: int) -> String:
	return CROWN_NAMES[stage_id]


func ground_speed(point: Vector2) -> float:
	for patch in jam:
		if patch.point.distance_squared_to(point) < JAM_RADIUS * JAM_RADIUS:
			return 0.60
	return 1.0


func record_defeat(mob: Mob) -> void:
	if region != 3 or mob.champion or mob.kind == &"boss" or mob.summoned:
		return
	if _graves.size() >= MAX_GRAVES:
		_graves.pop_front()
	_graves.append(mob)


func advance(delta: float, elapsed: float, player: Vector2) -> void:
	wave = 1 + floori(elapsed / WAVE_SECONDS)
	if crossfire:
		_advance_crossfire(elapsed, player)
	_trim_trail(player)
	if elapsed >= next_champion and (mobs.size() < MAX_MOBS or _retire_mob(player)):
		var kind := next_champion_kind()
		next_champion += CHAMPION_SECONDS
		var heading := rng.randf_range(0.0, TAU)
		if _running_straight():
			heading = _stride.angle() + sin(heading) * 0.22
		var champion := spawn(kind, player + Vector2.from_angle(heading) * 16.0, wave, true)
		champion.rush_in = 0.7 if _running_straight() else 1.0
	next_spawn -= delta
	if next_spawn <= 0.0 and mobs.size() < MAX_MOBS - 2:
		next_spawn = maxf(0.56, 1.05 - (wave - 1) * 0.043)
		_spawn_pack(elapsed, player)
	_index_mobs()
	for patch in jam:
		patch.life -= delta
	while not jam.is_empty() and jam.front().life <= 0.0:
		jam.pop_front()
	# Summons begin moving next tick. Never iterate a growing array.
	for index in mobs.size():
		_move_mob(mobs[index], player, delta)
	for index in range(potshots.size() - 1, -1, -1):
		var shot := potshots[index]
		shot.previous_point = shot.point
		shot.point += shot.heading * POTSHOT_SPEED * delta
		shot.life -= delta
		if shot.life <= 0.0:
			potshots.remove_at(index)


func _spawn_pack(elapsed: float, player: Vector2) -> void:
	var count := mini(4, 1 + floori(wave / 5.0))
	if elapsed < 1.0 or (wave >= 3 and rng.randf() < 0.27):
		count += 1
	var angle := rng.randf_range(0.0, TAU)
	var formation: Array = FORMATIONS[(wave - 1) % FORMATIONS.size()]
	_pack_index += 1
	var prior := _stride
	_stride = player - _last_entry
	if _stride.length_squared() < 4.0 or prior.normalized().dot(_stride.normalized()) < 0.75:
		_straight_distance = 0.0
	_straight_distance += _stride.length()
	_last_entry = player
	var special := _regional_pack(elapsed)
	if special != &"":
		count = mini(formation.size(), count + (3 if special == &"skull" else 1))
		formation = PINCER if special == &"pot" else FAN
	# A steady course gives the next pack time to cut ahead. Stagger
	# their approach on one side only so a change of bearing can beat them.
	var intercept := wave >= 3 and _pack_index % 3 == 0 and _running_straight()
	if intercept:
		angle = _stride.angle()
		count = maxi(count, 3 if wave < 7 else 4)
	elif _pack_index % 3 == 0 and _stride.length_squared() > 9.0:
		angle = _stride.angle() + sin(angle) * 0.36
	for index in mini(count, MAX_MOBS - 2 - mobs.size()):
		var distance := rng.randf_range(PACK_ENTRY_MIN, PACK_ENTRY_MAX)
		var heading: float = angle + formation[index]
		var kind := special if special != &"" else _roll_kind(elapsed)
		if intercept:
			var side := 1.0 if _pack_index % 2 == 0 else -1.0
			heading = angle + side * CUT_OFF_ANGLES[index]
			distance = CUT_OFF_DISTANCES[index]
			if special == &"" and index in [0, 2]:
				kind = &"goose" if index == 0 else &"pot"
		var mob := spawn(kind, player + Vector2.from_angle(heading) * distance, wave)
		if special == &"skull":
			mob.speed += 1.45
		if intercept and kind == &"pot":
			mob.spit_in = 0.0
		if intercept and kind == &"goose":
			mob.rush_in = 0.32 + 0.18 * index


func _running_straight() -> bool:
	return _straight_distance >= STRAIGHT_DISTANCE


func _regional_pack(elapsed: float) -> StringName:
	if elapsed >= 15.0:
		match region:
			1 when _pack_index % 4 == 0: return &"goose"
			2 when _pack_index % 5 == 0: return &"pot"
			3 when _pack_index % 4 == 0: return &"skull"
	return &""


func _trim_trail(player: Vector2) -> void:
	for index in range(mobs.size() - 1, -1, -1):
		var mob := mobs[index]
		if mob.point.distance_squared_to(player) < RETIRE_DISTANCE * RETIRE_DISTANCE or mob.hp <= 0.0:
			continue
		if not mob.champion:
			mobs.remove_at(index)
			continue
		# Champions cut across the runner's path, with their health and phase
		# intact. Re-enter through a fresh spawn tell, never mid-attack.
		var forward := _stride.normalized() if _running_straight() else mob.point.direction_to(player)
		mob.point = player + forward * 16.0
		mob.born = 0.0
		mob.phase = 0.0
		mob.honk_charge = 0.0
		mob.honk_hit = false
		mob.command_left = 0.0
		mob.command_issued = false
		mob.volleys = 0
		mob.last_jam = Vector2.INF
		mob.spit_charge = 0.0
		mob.knockback = Vector2.ZERO


func _advance_crossfire(elapsed: float, player: Vector2) -> void:
	var age := fposmod(elapsed, WAVE_SECONDS) - CROSSFIRE_START
	lane_phase = CrossfirePhase.OFF
	lane_seconds = 0.0
	if wave == 1 or age < 0.0 or age >= CROSSFIRE_WARNING + CROSSFIRE_ACTIVE:
		return
	if _lane_wave != wave:
		_lane_wave = wave
		lane_origin = player
	var angle := posmod(_lane_offset + wave - 2, 4) * PI / 4.0
	lane_direction = Vector2.from_angle(angle)
	lane_seconds = maxf(0.0, CROSSFIRE_WARNING - age)
	lane_phase = CrossfirePhase.WARNING if lane_seconds > 0.0 else CrossfirePhase.ACTIVE


func contact_damage(player: Vector2) -> int:
	last_impact_source = &""
	var impact := 0
	for mob in mobs:
		if mob.stun > 0.0:
			continue
		var reach := mob.contact_reach()
		var distance := mob.point.distance_squared_to(player)
		var forming := mob.royal_charge and mob.is_winding_up()
		if not forming and mob.born > 0.45 and distance < reach * reach and mob.damage > impact:
			impact = mob.damage
			last_impact_source = CROWN_IDS[mob.crown] if mob.kind == &"boss" else mob.kind
			if mob.phase > 0.0 and not mob.is_winding_up():
				match mob.kind:
					&"goose": last_impact_source = &"goose_rush"
					&"boss": last_impact_source = &"crowned_rush"
		if mob.honk_hit and distance < HONK_RADIUS * HONK_RADIUS and mob.damage + 6 > impact:
			impact = mob.damage + 6
			last_impact_source = &"honk"
	for index in range(potshots.size() - 1, -1, -1):
		var shot := potshots[index]
		if shot.point.distance_squared_to(player) < POTSHOT_HIT_RADIUS_SQUARED:
			if shot.damage > impact:
				impact = shot.damage
				last_impact_source = &"potshot"
			potshots.remove_at(index)
	if lane_phase == CrossfirePhase.ACTIVE and absf((player - lane_origin).cross(lane_direction)) < CROSSFIRE_HALF_WIDTH \
			and CROSSFIRE_DAMAGE > impact:
		impact = CROSSFIRE_DAMAGE
		last_impact_source = &"crossfire"
	return impact


func deflect_potshot(previous_player: Vector2, player: Vector2) -> Vector2:
	var earliest := 1.0
	var chosen := -1
	var impact := Vector2.INF
	for index in potshots.size():
		var shot := potshots[index]
		var start := shot.previous_point if shot.previous_point.is_finite() else shot.point
		var offset := previous_player - start
		var distance := offset.length_squared() - POTSHOT_HIT_RADIUS_SQUARED
		var time := 0.0
		if distance >= 0.0:
			# Sweep the relative motion so a fast shot and dash can cross between ticks.
			var motion := player - shot.point - offset
			var speed_squared := motion.length_squared()
			var approach := offset.dot(motion)
			var discriminant := approach * approach - speed_squared * distance
			if approach >= 0.0 or discriminant <= 0.0:
				continue
			time = (-approach - sqrt(discriminant)) / speed_squared
		if time >= 0.0 and time < earliest:
			earliest = time
			chosen = index
			impact = start.lerp(shot.point, time)
	if chosen >= 0:
		potshots.remove_at(chosen)
	return impact


func reserve_event_pack(player: Vector2, count: int) -> bool:
	# Replace distant ordinary enemies while preserving two champion slots.
	while mobs.size() + count > MAX_MOBS - 2:
		if not _retire_mob(player):
			return false
	return true


func _retire_mob(player: Vector2) -> bool:
	var furthest := -1
	var distance := -1.0
	for index in mobs.size():
		var mob := mobs[index]
		if mob.champion or mob.destination.is_finite() or mob.royal_charge:
			continue
		var candidate := mob.point.distance_squared_to(player)
		if candidate > distance:
			furthest = index
			distance = candidate
	if furthest < 0:
		return false
	mobs.remove_at(furthest)
	return true


func spawn(kind: StringName, point: Vector2, difficulty: int, champion := false) -> Mob:
	var mob := Mob.new()
	mob.kind = kind
	mob.point = point
	mob.champion = champion
	mob.speed_factor = speed_factor
	var overtime := maxf(0.0, difficulty - 11.0)
	var scale_health := 1.0 + (difficulty - 1) * 0.172 + pow(overtime, 1.45) * 0.14
	match kind:
		&"goose":
			mob.max_hp = 25.0
			mob.speed = 4.2
			mob.damage = 10
			mob.body_radius = 0.62
		&"pot":
			mob.max_hp = 63.0
			mob.speed = 2.35
			mob.damage = 17
			mob.body_radius = 0.85
		&"boss":
			mob.crown = region
			mob.max_hp = CROWN_HP[region]
			mob.speed = 3.1
			mob.damage = 24
			mob.body_radius = 1.35
		_:
			mob.max_hp = 17.0
			mob.speed = 3.2
			mob.damage = 9
			mob.body_radius = 0.58
	if champion and kind != &"boss":
		mob.max_hp *= 3.4
		mob.body_radius *= 1.37
		mob.damage += 4
	mob.max_hp *= scale_health
	mob.damage += mini(17, floori((difficulty - 1) / 2.0))
	mob.speed += minf(1.85, (difficulty - 1) * 0.14) + rng.randf_range(-0.2, 0.22)
	mob.hp = mob.max_hp
	mob.rush_in = rng.randf_range(1.4, 3.3)
	mob.spit_in = rng.randf_range(0.7, 1.6)
	mobs.append(mob)
	return mob


func closest(point: Vector2, distance: float, count: int) -> Array[Mob]:
	var found: Array[Mob] = []
	var within := distance * distance
	for mob in mobs:
		if mob.hp > 0.0 and mob.born >= 0.32 and mob.point.distance_squared_to(point) <= within:
			found.append(mob)
	if count < MAX_MOBS:
		found.sort_custom(func(a: Mob, b: Mob) -> bool:
			return a.point.distance_squared_to(point) < b.point.distance_squared_to(point))
		if found.size() > count:
			found.resize(count)
	return found


func _roll_kind(elapsed: float) -> StringName:
	var roll := rng.randf()
	if wave == 1:
		return &"goose" if elapsed >= 16.0 and roll > 0.68 else &"skull"
	if wave > 2 and roll < (0.32 if wave % 4 == 3 else 0.17): return &"pot"
	if roll > (0.37 if wave % 4 == 0 else 0.67): return &"goose"
	return &"skull"


func _index_mobs() -> void:
	_bins.clear()
	for mob in mobs:
		var cell := Vector2i((mob.point / CELL_SIZE).floor())
		if not _bins.has(cell):
			_bins[cell] = []
		_bins[cell].append(mob)


func _move_mob(mob: Mob, player: Vector2, delta: float) -> void:
	mob.born += delta
	mob.flash = maxf(0.0, mob.flash - delta)
	if mob.stun > 0.0:
		mob.stun = maxf(0.0, mob.stun - delta)
		return
	if mob.born < 0.42:
		return
	mob.speed_factor = speed_factor
	var offset := (mob.destination if mob.destination.is_finite() else player) - mob.point
	var heading := offset.normalized()
	var speed := mob.speed * speed_factor
	if mob.march > 0.0:
		mob.march = maxf(0.0, mob.march - delta)
		mob.point += mob.facing * speed * delta
		return
	# Trailing champions close to attack distance. A charge always uses
	# its original speed so its telegraph stays accurate.
	if mob.champion and mob.phase <= 0.0:
		var trailing := _running_straight() and offset.dot(_stride) > 0.0
		var pursuit_range := 8.0 if trailing else 16.0
		if offset.length_squared() > pursuit_range * pursuit_range:
			speed = maxf(speed, 7.8 * speed_factor)
	if mob.crown > 0:
		_tick_command(mob, player, delta)
		if mob.command_left > 0.0 or mob.command_issued:
			return
	elif mob.kind == &"boss":
		_tick_honk(mob, offset.length_squared(), delta)
	elif mob.kind == &"pot":
		# Only aim ahead before the windup. Never track a sidestep once
		# the warning appears.
		if _running_straight() and mob.spit_in <= delta and mob.spit_charge <= 0.0 and offset.length_squared() < 172.0:
			var lead := minf(2.0, SPIT_WINDUP + (offset.length() - mob.body_radius) / POTSHOT_SPEED)
			heading = (offset + _stride.normalized() * 5.8 * lead).normalized()
		_tick_pot(mob, heading, offset.length_squared(), delta)
	if mob.honk_charge > 0.0 or mob.spit_charge > 0.0:
		speed *= 0.1
		if mob.spit_charge > 0.0:
			heading = mob.facing
	elif mob.kind == &"goose" or (mob.kind == &"boss" and mob.crown == 0):
		if mob.phase > 0.0:
			mob.phase = maxf(0.0, mob.phase - delta)
			speed = mob.rush_speed() * (RUSH_WINDUP_SPEED if mob.is_winding_up() else RUSH_SPEED)
			if mob.phase == 0.0:
				mob.royal_charge = false
			heading = mob.facing
		else:
			mob.rush_in -= delta
			if mob.rush_in <= 0.0 and offset.length_squared() < 90.0:
				mob.phase = CROWNED_RUSH_SECONDS if mob.kind == &"boss" else GOOSE_RUSH_SECONDS
				mob.rush_in = 4.8
				if mob.kind == &"boss":
					mob.rush_in = ENRAGED_RUSH_RECOVERY if mob.enraged else CROWN_RUSH_RECOVERY
	mob.facing = heading if heading != Vector2.ZERO else mob.facing
	var separation := Vector2.ZERO
	var cell := Vector2i((mob.point / CELL_SIZE).floor())
	for neighbor in NEIGHBORS:
		if not _bins.has(cell + neighbor):
			continue
		for other: Mob in _bins[cell + neighbor]:
			var away := mob.point - other.point
			var distance := away.length_squared()
			if distance > 0.0001 and distance < 1.4:
				separation += away * (1.4 - distance) / 1.4
	var motion := heading * speed + separation.limit_length(1.0) * 3.1 + mob.knockback
	mob.point += motion * delta
	mob.knockback = mob.knockback.move_toward(Vector2.ZERO, delta * 17.0)


func _tick_command(boss: Mob, player: Vector2, delta: float) -> void:
	boss.command_issued = false
	if boss.crown == 1 and boss.last_jam.distance_squared_to(boss.point) > 1.25:
		var patch := Jam.new()
		patch.point = boss.point
		if jam.size() >= MAX_JAM:
			jam.pop_front()
		jam.append(patch)
		boss.last_jam = boss.point
	if boss.command_left > 0.0:
		boss.command_left = maxf(0.0, boss.command_left - delta)
		if boss.command_left > 0.0:
			return
		boss.command_issued = true
		boss.command_count += 1
		boss.command_in = 2.55 if boss.enraged else 3.65
		match boss.crown:
			1: _royal_flock(boss)
			2: _boil_over(boss, player)
			3: _raise_dead(boss, player)
		return
	boss.command_in -= delta
	var aim := player - boss.point
	if boss.command_in > 0.0 or aim.length_squared() > 12.0 * 12.0:
		return
	if not aim.is_zero_approx():
		boss.facing = aim.normalized()
	match boss.crown:
		1: boss.command_duration = ROYAL_COMMAND
		2:
			boss.command_duration = BOIL_WINDUP
			boss.volleys = 4 if boss.enraged else 3
			boss.jet_angle = boss.facing.angle()
		3: boss.command_duration = SUMMON_WINDUP
	boss.command_left = boss.command_duration
	boss.knockback = Vector2.ZERO


func _summon(kind: StringName, point: Vector2) -> Mob:
	if mobs.size() >= MAX_MOBS - 2:
		return null
	var mob := spawn(kind, point, wave)
	mob.summoned = true
	return mob


func _royal_flock(boss: Mob) -> void:
	# A broad V, locked to the Queen's original bearing. Flying geese show
	# the whole lane as soon as they appear, including their spawn grace.
	for i in (5 if boss.enraged else 3):
		var wing := ceilf(i * 0.5) * (-1.0 if i % 2 == 0 else 1.0)
		var origin := boss.point + boss.facing * (1.6 - absf(wing) * 1.3)
		var goose := _summon(&"goose", origin + boss.facing.orthogonal() * wing * 2.8)
		if goose == null:
			break
		goose.facing = boss.facing
		goose.royal_charge = true
		goose.phase = RUSH_ACTIVE_SECONDS + FLOCK_WINDUP
		goose.rush_in = 3.2


func _boil_over(boss: Mob, player: Vector2) -> void:
	for i in VOLLEY_SPOKES:
		if potshots.size() >= MAX_POTSHOTS:
			break
		var shot := Potshot.new()
		shot.heading = Vector2.from_angle(boss.jet_angle + TAU * i / VOLLEY_SPOKES)
		shot.point = boss.point + shot.heading * boss.body_radius
		shot.damage = roundi(boss.damage * 0.68)
		potshots.append(shot)
	boss.volleys -= 1
	if boss.volleys > 0:
		boss.jet_angle += PI / VOLLEY_SPOKES
		boss.command_left = BOIL_WINDUP
		return
	for side: float in [-1.0, 1.0]:
		var point := boss.point + boss.facing.orthogonal() * side * 4.8
		if point.distance_squared_to(player) < 16.0:
			continue
		var pot := _summon(&"pot", point)
		if pot != null:
			pot.mini = true
			pot.body_radius *= 0.68
			pot.max_hp *= 0.65
			pot.hp = pot.max_hp
			pot.spit_in = 0.7


func _raise_dead(boss: Mob, player: Vector2) -> void:
	var remaining := 4 if boss.enraged else 2
	while not _graves.is_empty() and remaining > 0:
		var fallen: Mob = _graves.pop_back()
		var distance := fallen.point.distance_squared_to(player)
		if distance < 16.0 or distance > 324.0:
			continue
		if _summon(fallen.kind, fallen.point) == null:
			return
		remaining -= 1
	# The missing spoke leaves a visible opening. The host marches
	# outwards for two seconds before it can turn towards the player.
	for i in range(1, boss.marching_spokes()):
		var heading := boss.march_heading(i)
		var point := boss.point + heading * 2.3
		if point.distance_squared_to(player) < 10.0:
			continue
		var skull := _summon(&"skull", point)
		if skull == null:
			return
		skull.facing = heading
		skull.march = 2.0


func _tick_honk(mob: Mob, target_distance: float, delta: float) -> void:
	mob.honk_hit = false
	if mob.honk_charge > 0.0:
		mob.honk_charge = maxf(0.0, mob.honk_charge - delta)
		mob.honk_hit = mob.honk_charge == 0.0
		return
	mob.honk_in -= delta
	if mob.honk_in <= 0.0 and mob.phase <= 0.0 and target_distance <= 100.0:
		mob.honk_charge = HONK_WINDUP
		mob.honk_in = ENRAGED_HONK_RECOVERY if mob.enraged else CROWN_HONK_RECOVERY


func _tick_pot(mob: Mob, heading: Vector2, target_distance: float, delta: float) -> void:
	if mob.spit_charge > 0.0:
		mob.spit_charge = maxf(0.0, mob.spit_charge - delta)
		if mob.spit_charge == 0.0:
			for angle: float in mob.potshot_angles():
				if potshots.size() >= MAX_POTSHOTS:
					break
				var shot := Potshot.new()
				shot.heading = mob.facing.rotated(angle)
				shot.point = mob.point + shot.heading * mob.body_radius
				shot.damage = floori(mob.damage * 0.73)
				potshots.append(shot)
		return
	mob.spit_in -= delta
	if mob.spit_in <= 0.0 and target_distance < 172.0:
		mob.spit_charge = SPIT_WINDUP
		mob.spit_in = 3.7 if mob.champion else 5.2
		if heading != Vector2.ZERO:
			mob.facing = heading
