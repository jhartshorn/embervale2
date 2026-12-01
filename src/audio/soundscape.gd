extends Node

enum AmbientLayer { RIVER, RAIN, HEARTH, CAVE, OCEAN, FOREST, WIND }

const CoastalPlan = preload("res://src/world/coastal_plan.gd")
const DistrictLandscape = preload("res://src/world/district_landscape.gd")
const AMBIENT_STREAMS = [
	preload("res://assets/audio/spritepilot-ambient/river.ogg"),
	preload("res://assets/audio/spritepilot-ambient/rain.ogg"),
	preload("res://assets/audio/spritepilot-ambient/campfire.ogg"),
	preload("res://assets/audio/spritepilot-ambient/cave.ogg"),
]
const OVERLAND_STREAM_PATHS = [
	"res://assets/audio/spritepilot-ambient/ocean.ogg",
	"res://assets/audio/spritepilot-ambient/forest.ogg",
	"res://assets/audio/spritepilot-ambient/wind.ogg",
]
const HARD_STEPS = [
	preload("res://assets/audio/kenney-rpg/footstep00.ogg"),
	preload("res://assets/audio/kenney-rpg/footstep02.ogg"),
]
const GROUND_STEPS = [
	preload("res://assets/audio/kenney-rpg/footstep04.ogg"),
	preload("res://assets/audio/kenney-rpg/footstep06.ogg"),
]
const LOCAL_COMBAT = {
	"swing": "res://assets/audio/local-combat/swing_light_01.wav",
	"block": "res://assets/audio/local-combat/shield_block_iron_01.wav",
}
const AMBIENCE_SILENCE = 0.002

var app: Node
var bed: AudioStreamPlayer
var playback: AudioStreamGeneratorPlayback
var ambient_players: Array[AudioStreamPlayer] = []
var overland_terrain: Node3D
var overland_gains := Vector4.ZERO
var until_overland_sample := 0.0
var local_combat: Dictionary[String, AudioStream] = {}
var next_hard_step = 0
var next_ground_step = 0
var phase = 0.0
var elapsed = 0.0
var noise = RandomNumberGenerator.new()
var sample_cache: Dictionary = {}
var bus: StringName
var volume_level = -1.0
var note_phase = 0.0
var low_noise = 0.0

func _exit_tree() -> void:
	if bed != null:
		bed.stop()
		bed.stream = null
	for layer in ambient_players:
		layer.stop()
		layer.stream = null
	playback = null
	var index = AudioServer.get_bus_index(bus)
	if index > 0: AudioServer.remove_bus(index)

func _ready() -> void:
	noise.seed = 73519
	bus = StringName("Embervale Sound %d" % get_instance_id())
	var index = AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(index, bus)
	set_volume(float(app.settings.get("volume", 0.5)))
	bed = AudioStreamPlayer.new()
	var generator = AudioStreamGenerator.new()
	generator.mix_rate = 22050
	generator.buffer_length = 0.3
	bed.stream = generator
	bed.bus = bus
	bed.volume_db = -13
	add_child(bed)
	for stream: AudioStreamOggVorbis in AMBIENT_STREAMS:
		_add_ambient_layer(stream)
	if is_instance_valid(app.world) and app.world.has_method("is_campaign"):
		overland_terrain = app.world.terrain
		for path: String in OVERLAND_STREAM_PATHS:
			_add_ambient_layer(load(path))
	for cue: String in LOCAL_COMBAT:
		var path: String = LOCAL_COMBAT[cue]
		if ResourceLoader.exists(path, "AudioStream"):
			var stream := ResourceLoader.load(path, "AudioStream") as AudioStream
			if stream != null:
				local_combat[cue] = stream
	update_pause()

func _add_ambient_layer(stream: AudioStreamOggVorbis) -> void:
	var layer := AudioStreamPlayer.new()
	layer.stream = stream
	layer.bus = bus
	layer.volume_db = linear_to_db(AMBIENCE_SILENCE)
	add_child(layer)
	ambient_players.append(layer)

func set_volume(value: float) -> void:
	value = clampf(value, 0.0, 1.0)
	if value == volume_level: return
	volume_level = value
	var index = AudioServer.get_bus_index(bus)
	AudioServer.set_bus_mute(index, value == 0.0)
	if value > 0.0: AudioServer.set_bus_volume_db(index, linear_to_db(value))
	update_pause()

func update_pause() -> void:
	if bed == null: return
	var silent: bool = not app.playing() or volume_level == 0.0
	if playback == null:
		if silent: return
		bed.play()
		playback = bed.get_stream_playback()
	if bed.stream_paused != silent: bed.stream_paused = silent
	for layer in ambient_players:
		if layer.stream_paused != silent:
			layer.stream_paused = silent

func _fade_ambience(layer: AudioStreamPlayer, target: float, blend: float) -> void:
	var current := db_to_linear(layer.volume_db)
	var gain := lerpf(current, target, blend)
	if absf(gain - target) < AMBIENCE_SILENCE: gain = target
	if gain <= AMBIENCE_SILENCE:
		if layer.playing:
			layer.stop()
			layer.volume_db = linear_to_db(AMBIENCE_SILENCE)
		return
	if not is_equal_approx(gain, current): layer.volume_db = linear_to_db(gain)
	if not layer.playing: layer.play()

func _process(delta: float) -> void:
	if app.session == null: return
	set_volume(float(app.settings.get("volume", 0.5)))
	if playback == null or bed.stream_paused: return
	elapsed += delta
	var dungeon = app.session.data.space == "dungeon"
	var hush: bool = app.session.data.space == "hush"
	var indoors: bool = dungeon or app.world.is_indoors()
	var position: Vector3 = app.world.player.position
	var blend = 1.0 - exp(-3.0 * delta)
	var outdoors: bool = not indoors and not hush
	var raining: bool = outdoors and app.session.weather() == "Rain"
	var river_presence := 0.0
	if overland_terrain != null:
		_update_overland_ambience(position, outdoors, raining, delta, blend)
		river_presence = overland_gains.x
	elif outdoors:
		river_presence = _bank_proximity(app.session.river_edges(position.z), position.x)
	_fade_ambience(ambient_players[AmbientLayer.RIVER], 0.25 * river_presence, blend)
	_fade_ambience(ambient_players[AmbientLayer.RAIN], 0.18 if raining else 0.0, blend)
	_fade_ambience(ambient_players[AmbientLayer.HEARTH], 0.16 if not dungeon and not hush and app.world._inside_inn(position) else 0.0, blend)
	_fade_ambience(ambient_players[AmbientLayer.CAVE], 0.22 if dungeon else 0.0, blend)
	var note_step = (65.4 if dungeon else 98.0) * TAU / 22050.0
	var frames = mini(playback.get_frames_available(), 4096)
	for index in frames:
		phase += 1.0 / 22050
		note_phase += note_step
		var drone = sin(note_phase) * 0.06 + sin(note_phase * 1.5) * 0.025
		var white = noise.randf_range(-1.0, 1.0)
		low_noise = lerpf(low_noise, white, 0.08)
		var air = low_noise * (0.06 if indoors else 0.09)
		var sample_value = drone * (0.7 + sin(phase * 0.23) * 0.3) + air
		playback.push_frame(Vector2(sample_value, sample_value))
	if elapsed > 12:
		elapsed = 0
		var notes = [196.0, 220.0, 261.6, 293.7, 349.2] if dungeon else [196.0, 220.0, 246.9, 293.7, 329.6]
		tone(notes[int(app.session.data.tick / 720) % notes.size()], 1.5, 0.12)

func _bank_proximity(banks: Vector2, x: float) -> float:
	var distance := maxf(0.0, maxf(banks.x - x, x - banks.y))
	return 1.0 - clampf(distance / 26.0, 0.0, 1.0)

func _update_overland_ambience(position: Vector3, outdoors: bool, raining: bool, delta: float, blend: float) -> void:
	if outdoors:
		until_overland_sample -= delta
		if until_overland_sample <= 0.0:
			overland_gains = _sample_overland(position, raining)
			until_overland_sample = 0.16
	else:
		overland_gains = Vector4.ZERO
		until_overland_sample = 0.0
	_fade_ambience(ambient_players[AmbientLayer.OCEAN], 0.29 * overland_gains.y, blend)
	_fade_ambience(ambient_players[AmbientLayer.FOREST], 0.15 * overland_gains.z, blend)
	_fade_ambience(ambient_players[AmbientLayer.WIND], 0.055 * overland_gains.w, blend)

func _sample_overland(position: Vector3, raining: bool) -> Vector4:
	var terrain := overland_terrain
	var x: float = terrain._global_x(position.x)
	var z: float = terrain._global_z(position.z)
	var river: float = terrain.river_wetland_at(position.x, position.z)
	if terrain.district_attachment != null:
		var district := DistrictLandscape.to_district(Vector3(x, position.y, z))
		if absf(district.z) <= DistrictLandscape.CORE.y:
			var banks := DistrictLandscape.River.edges(terrain.district_attachment.river_profile, district.z)
			river = maxf(river, _bank_proximity(banks, district.x))
	var coast: RefCounted = terrain.campaign_coast
	var ocean := 0.0
	if coast != null:
		var weight := smoothstep(0.48, 0.95, float(coast.coast_weight(x, z)))
		if weight > 0.0:
			var water := _coastal_proximity(coast.plan, x - coast.CENTER.x, z - coast.CENTER.y) * weight
			river = maxf(river, water.x)
			ocean = water.y
	elif terrain.coastal_plan != null and CoastalPlan.contains(x, z):
		var water := _coastal_proximity(terrain.coastal_plan, x, z)
		river = maxf(river, water.x)
		ocean = water.y
	river *= 1.0 - ocean
	var town_distance := INF
	for centre: float in terrain._town_centres(x):
		town_distance = minf(town_distance, Vector2(x - centre, z).length())
	var rural := smoothstep(55.0, 100.0, town_distance)
	var canopy := smoothstep(0.30, 0.82, float(terrain.woodland_at(position.x, position.z)))
	var minute := fposmod(float(app.session.data.tick) / 90.0, 1440.0)
	var daylight := smoothstep(360.0, 420.0, minute) * (1.0 - smoothstep(1140.0, 1200.0, minute))
	var quiet := (1.0 - smoothstep(0.15, 0.85, maxf(ocean, river))) * (0.55 if raining else 1.0)
	var birds := canopy * daylight if not raining else 0.0
	var forest := rural * birds * quiet
	var wind := rural * (1.0 - 0.67 * canopy) * (1.0 - smoothstep(0.40, 0.90, birds)) * quiet
	return Vector4(river, ocean, forest, wind)

func _coastal_proximity(plan: RefCounted, x: float, z: float) -> Vector2:
	var main := absf(x - float(plan.river_x(z))) - float(plan.river_half_width(z))
	var nearest := main
	if z < plan.confluence_z:
		var tributary := absf(x - float(plan.tributary_x(z))) - float(plan.tributary_half_width(z))
		nearest = minf(nearest, tributary)
	var shore := float(plan.shore_z(x)) - z
	return Vector2(1.0 - smoothstep(0.0, 44.0, nearest), 1.0 - smoothstep(4.0, 90.0, shore))

func tone(frequency: float, duration: float = 0.25, volume: float = 0.3, position: Variant = null) -> void:
	set_volume(float(app.settings.get("volume", 0.5)))
	if volume_level <= 0.0: return
	var key = "%s/%s" % [frequency, duration]
	var stream: AudioStreamWAV
	if sample_cache.has(key): stream = sample_cache[key]
	else:
		stream = AudioStreamWAV.new()
		stream.format = AudioStreamWAV.FORMAT_16_BITS
		stream.mix_rate = 22050
		var data = PackedByteArray()
		var frames = int(duration * 22050)
		data.resize(frames * 2)
		for index in frames:
			var time = float(index) / 22050
			var envelope = minf(time * 90, 1.0) * exp(-time * 5.0 / duration)
			var sample_value = sin(time * frequency * TAU) + sin(time * frequency * 2.01 * TAU) * 0.2
			data.encode_s16(index * 2, int(sample_value * envelope * 18000))
		stream.data = data
		sample_cache[key] = stream
	_play_sample(stream, volume, position, 110.0, 12.0)

func feedback(accepted: bool) -> void:
	tone(659.3 if accepted else 174.6, 0.18 if accepted else 0.24, 0.27)

func footstep(hard_surface: bool, running: bool) -> void:
	set_volume(float(app.settings.get("volume", 0.5)))
	if volume_level <= 0.0: return
	var stream: AudioStream
	if hard_surface:
		stream = HARD_STEPS[next_hard_step]
		next_hard_step = (next_hard_step + 1) % HARD_STEPS.size()
	else:
		stream = GROUND_STEPS[next_ground_step]
		next_ground_step = (next_ground_step + 1) % GROUND_STEPS.size()
	var volume = (0.13 if hard_surface else 0.17) * (1.0 if running else 0.68)
	_play_sample(stream, volume, null, 35.0, 8.0, noise.randf_range(0.96, 1.04))

# Short, cached synthetic cues remain distinct from the ambient drone. They
# avoid per-frame oscillators and use the existing master-volume setting.
func combat(cue: String, position: Variant = null, gain: float = 1.0) -> void:
	set_volume(float(app.settings.get("volume", 0.5)))
	if volume_level <= 0.0: return
	var local_stream: AudioStream = local_combat.get(cue)
	if local_stream != null:
		_play_sample(local_stream, gain * (0.20 if cue == "swing" else 0.16), position, 35.0, 8.0)
		return
	var profiles = {
		"swing": [0.16, 190.0, 95.0, 0.72, 0.23],
		"cast": [0.23, 440.0, 720.0, 0.18, 0.21],
		"block": [0.18, 470.0, 230.0, 0.42, 0.30],
		"hurt": [0.20, 120.0, 65.0, 0.28, 0.27],
		"ward": [0.28, 300.0, 540.0, 0.12, 0.22],
		"shove": [0.18, 125.0, 65.0, 0.62, 0.25],
		"empty": [0.12, 230.0, 170.0, 0.10, 0.18],
		"enemy_warning": [0.18, 250.0, 175.0, 0.15, 0.19],
		"enemy_hit": [0.14, 200.0, 115.0, 0.55, 0.25],
		"enemy_death": [0.30, 180.0, 75.0, 0.38, 0.23],
	}
	if not profiles.has(cue): return
	var profile: Array = profiles[cue]
	var cache_key = "combat/" + cue
	var stream: AudioStreamWAV
	if sample_cache.has(cache_key): stream = sample_cache[cache_key]
	else:
		stream = AudioStreamWAV.new()
		stream.format = AudioStreamWAV.FORMAT_16_BITS
		stream.mix_rate = 22050
		var duration: float = profile[0]
		var count = int(duration * stream.mix_rate)
		var bytes = PackedByteArray()
		bytes.resize(count * 2)
		var random = RandomNumberGenerator.new()
		random.seed = hash(cache_key)
		var oscillator = 0.0
		var filtered_noise = 0.0
		for i in count:
			var t = float(i) / maxf(1.0, float(count - 1))
			var freq = lerpf(float(profile[1]), float(profile[2]), t)
			oscillator += freq * TAU / stream.mix_rate
			filtered_noise = lerpf(filtered_noise, random.randf_range(-1.0, 1.0), 0.28)
			var envelope = minf(t * 25.0, 1.0) * pow(1.0 - t, 1.7)
			var wave = (sin(oscillator) * (1.0 - float(profile[3])) + filtered_noise * float(profile[3])) * envelope
			bytes.encode_s16(i * 2, int(clampf(wave, -1.0, 1.0) * 22000.0))
		stream.data = bytes
		sample_cache[cache_key] = stream
	_play_sample(stream, gain * float(profile[4]), position, 35.0, 8.0)

func _play_sample(stream: AudioStream, volume: float, position: Variant, max_distance: float, unit_size: float, pitch: float = 1.0) -> void:
	var player: Node
	if position is Vector3:
		player = AudioStreamPlayer3D.new()
		player.position = position
		player.max_distance = max_distance
		player.unit_size = unit_size
		player.process_mode = Node.PROCESS_MODE_PAUSABLE
	else:
		player = AudioStreamPlayer.new()
	player.stream = stream
	player.bus = bus
	player.volume_db = linear_to_db(volume)
	player.pitch_scale = pitch
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
