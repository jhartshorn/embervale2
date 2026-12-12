extends Node

const CUES := {
	"rain": preload("res://assets/audio/spritepilot-ambient/rain.ogg"),
	"hearth": preload("res://assets/audio/spritepilot-ambient/campfire.ogg"),
	"forest": preload("res://assets/audio/spritepilot-ambient/forest.ogg"),
	"river": preload("res://assets/audio/spritepilot-ambient/river.ogg"),
	"sea": preload("res://assets/audio/spritepilot-ambient/ocean.ogg"),
	"wind": preload("res://assets/audio/spritepilot-ambient/wind.ogg"),
	"fane": preload("res://assets/audio/spritepilot-ambient/cave.ogg"),
	"hush": preload("res://assets/audio/spritepilot-ambient/cave.ogg"),
}
const SILENCE := 0.001

var volume := 0.65
var layers := {}
var _bell: AudioStreamWAV
var _knock: AudioStreamWAV
var _rush := 0.0


func update(area: String, point: Vector2, geography: RefCounted, delta: float, audible: bool,
		weather := "clear", indoors := false, daylight := 1.0) -> void:
	var target := {}
	if audible and area == "surface":
		var shore_distance := absf(float(geography.shore_z(point.x)) - point.y)
		var surf := 1.0 - smoothstep(25.0, 130.0, shore_distance)
		var biome: String = geography.biome_at(point.x, point.y)
		var wind := 0.18 if biome in ["plains", "desert", "upland", "ridge"] else 0.05
		target.sea = surf * 0.30
		target.wind = wind * (1.0 - surf)
		target.forest = 0.20 if biome == "forest" else (1.0 - surf) * 0.085
		var near_water: bool = geography.river_intersects(point - Vector2(17, 17), 34.0)
		target.river = 0.19 if near_water else (0.10 if biome in ["lake", "mire"] else 0.0)
		target.forest *= 0.27 + daylight * 0.73
		if weather in ["rain", "storm"]: target.rain = 0.30 if weather == "rain" else 0.45
		if weather in ["snow", "storm", "dust"]: target.wind += 0.25
		if indoors:
			for id in target: target[id] *= 0.18
			target.hearth = 0.145
	elif audible and area == "camp":
		target.hearth = 0.18
	elif audible:
		var cue := "hush" if area == "hush" else "fane"
		target[cue] = 0.18 if area == "hush" else 0.22
		if area == "hush": target.wind = 0.09
		if _rush > 0.0 and area == "dungeon":
			target.sea = 0.68 * smoothstep(0.0, 2.7, _rush)
			_rush = maxf(0.0, _rush - delta)
	if area != "dungeon": _rush = 0.0
	if volume > SILENCE:
		for id: String in target:
			if not layers.has(id) and target[id] > SILENCE: _start(id)
	for id: String in layers.keys():
		var layer: AudioStreamPlayer = layers[id]
		var gain := move_toward(db_to_linear(layer.volume_db), float(target.get(id, 0.0)) * volume, delta * 0.28)
		if gain < SILENCE and float(target.get(id, 0.0)) * volume < SILENCE:
			layer.stop()
			layer.queue_free()
			layers.erase(id)
		else:
			layer.volume_db = linear_to_db(maxf(gain, SILENCE))


func bell(pitch := 1.0) -> void:
	if volume < SILENCE: return
	if _bell == null: _bell = _bell_sample()
	_sound(_bell, 0.34, pitch)


func knock(pitch := 1.0, gain := 0.56) -> void:
	if volume < SILENCE: return
	if _knock == null: _knock = _knock_sample()
	_sound(_knock, gain, pitch)


func call_home(faint := false) -> void:
	knock()
	# Play through the short dialogue pause without depending on its duration.
	var taps := create_tween()
	taps.tween_interval(0.33)
	taps.tween_callback(knock.bind(0.93, 0.19 if faint else 0.50))


func release_flood() -> void:
	knock(0.62, 0.78)
	_rush = 4.5


func _sound(stream: AudioStreamWAV, gain: float, pitch: float) -> void:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.pitch_scale = pitch
	player.volume_db = linear_to_db(volume * gain)
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


func _knock_sample() -> AudioStreamWAV:
	# A sharp tap with the two lower resonances of a hollow wooden door.
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	var bytes := PackedByteArray()
	bytes.resize(2 * 5900)
	for index in 5900:
		var t := float(index) / stream.mix_rate
		var body := sin(TAU * 162 * t) * 0.56 + sin(TAU * 379 * t) * 0.30
		var tap := sin(TAU * 1137 * t) * exp(-260 * t) * 0.38
		var wave := (body * exp(-29 * t) + tap) * minf(t * 1200, 1.0)
		bytes.encode_s16(index * 2, roundi(wave * 25000.0))
	stream.data = bytes
	return stream


func _start(id: String) -> void:
	var player := AudioStreamPlayer.new()
	player.stream = CUES[id]
	player.volume_db = linear_to_db(SILENCE)
	if id == "hush": player.pitch_scale = 0.67
	add_child(player)
	player.play()
	layers[id] = player


func _bell_sample() -> AudioStreamWAV:
	const RATE := 22050
	const LENGTH := RATE * 2
	var bytes := PackedByteArray()
	bytes.resize(LENGTH * 2)
	for index in LENGTH:
		var t := float(index) / RATE
		var decay := exp(-3.3 * t) * minf(1.0, t * 170.0)
		var wave := sin(TAU * 204.0 * t) * 0.53 + sin(TAU * 459.0 * t) * 0.24 + sin(TAU * 610.0 * t) * 0.16
		bytes.encode_s16(index * 2, roundi(wave * decay * 29000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = bytes
	return stream
