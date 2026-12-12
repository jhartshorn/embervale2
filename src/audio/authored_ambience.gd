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


func bell() -> void:
	if volume < SILENCE: return
	if _bell == null: _bell = _bell_sample()
	var player := AudioStreamPlayer.new()
	player.stream = _bell
	player.volume_db = linear_to_db(volume * 0.34)
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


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
