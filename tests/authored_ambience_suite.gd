extends SceneTree

const Ambience := preload("res://src/audio/authored_ambience.gd")
# From the entrance to a landmark along each route.
const ROUTES := {
	"fane": [Vector2(0, 12.6), Vector2(3, -21)],
	"hush": [Vector2(0, 14.8), Vector2(0, -25)],
	"sea_gate": [Vector2(0, 15.2), Vector2(23, -20)],
	"pressure_gallery": [Vector2(0, 11), Vector2(-8, -182)],
	"headworks": [Vector2(0, 25), Vector2(-6, -36)],
	"headworks_hush": [Vector2(0, 18), Vector2(-6, -28)],
}
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		push_error(description)


func _run() -> void:
	var mix := Ambience.new()
	root.add_child(mix)
	var paths := {}
	for area: String in ROUTES:
		var route: Array = ROUTES[area]
		mix.update(area, route[0], null, 2.0, true)
		_check(mix.layers.size() == 2 and mix.layers.has(area), area + " fades out the previous room")
		if not mix.layers.has(area): continue
		var layer: AudioStreamPlayer = mix.layers[area]
		var stream: AudioStreamOggVorbis = layer.stream
		_check(not paths.has(stream.resource_path), area + " has its own sound")
		paths[stream.resource_path] = true
		var playback := stream.instantiate_playback()
		playback.start(stream.get_length() - 0.02)
		var samples := playback.mix_audio(1.0, 4096)
		_check(playback.get_loop_count() == 1 and samples.size() == 4096 and not samples[-1].is_zero_approx(),
			area + " decodes through the loop boundary")
		playback.stop()
		var initial_gain := layer.volume_db
		mix.update(area, route[1], null, 1.0, true)
		_check(mix.layers[area] == layer and layer.volume_db > initial_gain + 3.0,
			area + " brings the landmark closer without restarting")
		await process_frame
	mix.update("headworks", Vector2.ZERO, null, 2.0, true)
	mix.release_flood()
	mix.update("headworks", Vector2.ZERO, null, 0.3, false)
	_check(mix._rush == 4.5, "dialogue preserves the release")
	mix.update("headworks", Vector2.ZERO, null, 0.3, true)
	_check(mix.layers.has("sea") and mix._rush < 4.5, "the release plays on returning to the wheel")
	mix.update("camp", Vector2.ZERO, null, 3.0, true)
	_check(mix._rush == 0.0 and mix.layers.keys() == ["hearth"], "leaving stops the rush and machinery")
	mix.volume = 0.0
	mix.update("hush", Vector2.ZERO, null, 2.0, true)
	_check(mix.layers.is_empty(), "muted rooms retire the previous layers and start no new ones")
	mix.queue_free()
	await process_frame
	OS.delay_msec(100)
	await process_frame
	print("Dungeon ambience · %d rooms · %d failures" % [ROUTES.size(), failures])
	quit(1 if failures else 0)
