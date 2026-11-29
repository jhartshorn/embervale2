extends Node

var app: Node
var bed: AudioStreamPlayer
var playback: AudioStreamGeneratorPlayback
var phase = 0.0
var elapsed = 0.0
var noise = RandomNumberGenerator.new()
var sample_cache: Dictionary = {}
var bus: StringName
var volume_level = -1.0
var note_phase = 0.0
var low_noise = 0.0
var river_gain = 0.0
var rain_gain = 0.0
var hearth_gain = 0.0

func _exit_tree() -> void:
	if bed != null:
		bed.stop()
		bed.stream = null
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
	update_pause()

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

func _process(delta: float) -> void:
	if app.session == null: return
	set_volume(float(app.settings.get("volume", 0.5)))
	if playback == null or bed.stream_paused: return
	elapsed += delta
	var dungeon = app.session.data.space == "dungeon"
	var hush: bool = app.session.data.space == "hush"
	var indoors: bool = dungeon or app.world.is_indoors()
	var position: Vector3 = app.world.player.position
	var banks: Vector2 = app.session.river_edges(position.z)
	var bank_distance = maxf(0.0, maxf(banks.x - position.x, position.x - banks.y))
	var blend = 1.0 - exp(-3.0 * delta)
	river_gain = lerpf(river_gain, (1.0 - clampf(bank_distance / 26.0, 0.0, 1.0)) if not indoors and not hush else 0.0, blend)
	rain_gain = lerpf(rain_gain, 1.0 if not indoors and not hush and app.session.weather() == "Rain" else 0.0, blend)
	hearth_gain = lerpf(hearth_gain, 1.0 if not dungeon and not hush and app.world._inside_inn(position) else 0.0, blend)
	var note_step = (65.4 if dungeon else 98.0) * TAU / 22050.0
	var frames = mini(playback.get_frames_available(), 4096)
	for index in frames:
		phase += 1.0 / 22050
		note_phase += note_step
		var drone = sin(note_phase) * 0.06 + sin(note_phase * 1.5) * 0.025
		var white = noise.randf_range(-1.0, 1.0)
		low_noise = lerpf(low_noise, white, 0.08)
		var current = low_noise * river_gain * (0.30 + 0.09 * sin(phase * 2.1))
		var patter = (white - low_noise) * rain_gain * 0.048
		var crackle = signf(white) * pow(absf(white), 40.0) * hearth_gain * 0.085 if hearth_gain > 0.01 else 0.0
		var air = low_noise * (0.06 if indoors else 0.09)
		var drip = 0.0
		if dungeon:
			var drop_time = fmod(phase, 3.7)
			drip = sin(drop_time * 2800.0) * exp(-drop_time * 23.0) * 0.06
		var sample_value = drone * (0.7 + sin(phase * 0.23) * 0.3) + current + patter + crackle + air + drip
		playback.push_frame(Vector2(sample_value, sample_value))
	if elapsed > 12:
		elapsed = 0
		var notes = [196.0, 220.0, 261.6, 293.7, 349.2] if dungeon else [196.0, 220.0, 246.9, 293.7, 329.6]
		tone(notes[int(app.session.data.tick / 720) % notes.size()], 1.5, 0.12)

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
	combat("step_hard" if hard_surface else "step_ground", null, 1.0 if running else 0.68)

# Short, cached synthetic cues remain distinct from the ambient drone. They
# avoid per-frame oscillators and use the existing master-volume setting.
func combat(cue: String, position: Variant = null, gain: float = 1.0) -> void:
	set_volume(float(app.settings.get("volume", 0.5)))
	if volume_level <= 0.0: return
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
		"step_hard": [0.09, 215.0, 105.0, 0.67, 0.15],
		"step_ground": [0.13, 105.0, 55.0, 0.9, 0.19],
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

func _play_sample(stream: AudioStreamWAV, volume: float, position: Variant, max_distance: float, unit_size: float) -> void:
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
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
