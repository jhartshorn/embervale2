extends Node

var app: Node
var bed: AudioStreamPlayer
var playback: AudioStreamGeneratorPlayback
var phase = 0.0
var elapsed = 0.0
var noise = RandomNumberGenerator.new()
var sample_cache: Dictionary = {}

func _exit_tree() -> void:
	if bed != null:
		bed.stop()
		bed.stream = null
	playback = null

func _ready() -> void:
	noise.seed = 73519
	bed = AudioStreamPlayer.new()
	var generator = AudioStreamGenerator.new()
	generator.mix_rate = 22050
	generator.buffer_length = 0.3
	bed.stream = generator
	bed.volume_db = -13
	add_child(bed)
	bed.play()
	playback = bed.get_stream_playback()

func _process(delta: float) -> void:
	if playback == null or app.session == null: return
	elapsed += delta
	var volume = float(app.settings.get("volume", 0.5))
	var dungeon = app.session.data.space == "dungeon"
	var root_note = 65.4 if dungeon else 98.0
	var frames = mini(playback.get_frames_available(), 4096)
	for index in frames:
		phase += 1.0 / 22050
		var drone = sin(phase * root_note * TAU) * 0.06 + sin(phase * root_note * 1.5 * TAU) * 0.025
		var wind = noise.randf_range(-1, 1) * (0.015 if dungeon else 0.025)
		var sample_value = (drone * (0.7 + sin(phase * 0.23) * 0.3) + wind) * volume
		playback.push_frame(Vector2(sample_value, sample_value))
	if elapsed > 12 and app.playing():
		elapsed = 0
		var notes = [196.0, 220.0, 261.6, 293.7, 349.2] if dungeon else [196.0, 220.0, 246.9, 293.7, 329.6]
		tone(notes[int(app.session.data.tick / 720) % notes.size()], 1.5, 0.12)

func tone(frequency: float, duration: float = 0.25, volume: float = 0.3, position: Variant = null) -> void:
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
	var player: Node
	if position is Vector3:
		player = AudioStreamPlayer3D.new()
		player.position = position
		player.max_distance = 110
		player.unit_size = 12
	else: player = AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = linear_to_db(maxf(0.001, volume * float(app.settings.get("volume", 0.5))))
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()

# Short, cached synthetic cues remain distinct from the ambient drone. They
# avoid per-frame oscillators and use the existing master-volume setting.
func combat(cue: String, position: Variant = null) -> void:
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
	var settings_volume = clampf(float(app.settings.get("volume", 0.5)), 0.0, 1.0)
	if settings_volume <= 0.0: return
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
	var player: Node
	if position is Vector3:
		player = AudioStreamPlayer3D.new()
		player.position = position
		player.max_distance = 35.0
		player.unit_size = 8.0
	else:
		player = AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = linear_to_db(settings_volume * float(profile[4]))
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
