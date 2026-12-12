extends "res://tests/authored_campaign_suite.gd"
## Mac visual regression tour. Use the real Story camera, actors, quest stage,
## HUD and floor plans with temporary stores and deterministic viewpoints.

const VIEWS := {
	"fane": [
		[Quest.SUNKEN_FANE, Vector3(0, 0, 12)],
		[Quest.SUNKEN_FANE, Vector3(-12, 0, 2)],
		[Quest.SUNKEN_FANE, Vector3(2, 0, -18)],
		[Quest.FANE_ARCHIVE_RECORD, Vector3(28, 0, -9)],
		[Quest.FANE_THRESHOLD, Vector3(17, 0, -17)],
	],
	"hush": [
		[Quest.HUSH_LAMP_FOCUS, Vector3(0, 0, 12)],
		[Quest.HUSH_LAMP_FOCUS, Vector3(-15, 0, -2)],
		[Quest.HUSH_ECHO_TRIAL, Vector3(-21.5, 0, -19)],
		[Quest.HUSH_ECHO_TRIAL, Vector3(0, 0, -22)],
		[Quest.HUSH_SHADOW_GUARD, Vector3(21, 0, -17)],
	],
	"sea_gate": [
		[Quest.SEA_GATE_PRIME, Vector3(0, 4, 13)],
		[Quest.SEA_GATE_PRIME, Vector3(0, 1, -2)],
		[Quest.SEA_GATE_SHUTTER, Vector3(22, 0, -8)],
		[Quest.SEA_GATE_TEST, Vector3(16, 0, -18)],
		[Quest.SEA_GATE_SPILLWAY, Vector3(14, 0, -29)],
	],
	"pressure_gallery": [
		[Quest.PRESSURE_GALLERY_INTAKE, Vector3(0, 1.9, 5)],
		[Quest.PRESSURE_GALLERY_INTAKE, Vector3(-23, 1.9, -14)],
		[Quest.PRESSURE_GALLERY_BRIDGE, Vector3(2, 0.3, -91)],
		[Quest.PRESSURE_GALLERY_BALANCE, Vector3(10, 0.3, -107)],
		[Quest.PRESSURE_GALLERY_DELIVERY, Vector3(6, -1.3, -163)],
	],
	"headworks": [
		[Quest.HEADWORKS_THRESHOLD, Vector3(0, 2.4, 21)],
		[Quest.HEADWORKS_THRESHOLD, Vector3(7.5, 2.4, -14)],
		[Quest.HEADWORKS_THRESHOLD, Vector3(24, 2.4, -16)],
		[Quest.HEADWORKS_SLUICE_TEST, Vector3(-9, -1, -21)],
		[Quest.HEADWORKS_SLUICE, Vector3(-6, -1, -35)],
	],
	"headworks_hush": [
		[Quest.HEADWORKS_HUSH_REFLECTOR, Vector3(0, 0, 16)],
		[Quest.HEADWORKS_HUSH_REFLECTOR, Vector3(-16, 0, -6)],
		[Quest.HEADWORKS_HUSH_SIGNAL, Vector3(-22, 0, -19)],
		[Quest.HEADWORKS_HUSH_SIGNAL, Vector3(-7, 0, -28)],
		[Quest.HEADWORKS_HUSH_WARD, Vector3(18, 0, -26)],
	],
}
const OUTPUT := "res://build/dungeon-review/"
var sheet := Image.create_empty(3 * 480, 2 * 270, false, Image.FORMAT_RGB8)


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Dungeon review needs a rendered window.")
		quit(1)
		return
	var directory := OS.get_cache_dir().path_join("embervale-interiors-%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	var app := App.new()
	root.add_child(app)
	app.store = LegacyStore.new(directory.path_join("legacy"))
	app.authored_store = ReplayStore.new(directory.path_join("story"))
	await process_frame
	if _press_button(app, "Story Mode") and _press_button(app, "New journey · Fighter"):
		var journey: Node = app.authored
		for frame in 600:
			if journey.playing(): break
			paused = false
			journey.suspended = false
			await process_frame
		if not _check(journey.playing(), "Story Mode finished loading"):
			quit(1)
			return
		for area: String in VIEWS:
			var index := 0
			for view: Array in VIEWS[area]:
				journey.notice_seconds = 0.0
				journey.suspended = false
				paused = false
				journey.session.quest.stage = view[0]
				journey.session.enter_area(area, "entry")
				journey._mount_world()
				var player: CharacterBody3D = journey.world.player
				_place_player(player, view[1] + Vector3.UP * 0.1, 0)
				for tick in 14:
					journey.suspended = false
					paused = false
					await physics_frame
				_check(player.is_on_floor(), area + " floor at " + str(view[1]))
				if index == 0:
					journey._atlas()
					await _capture(area, 0)
					journey.dismiss_dialogue()
				index += 1
				await _capture(area, index)
			_check(sheet.save_png(OUTPUT + area + ".png") == OK, area + " sheet")
	app.queue_free()
	await _frames(5)
	for failure in failures: printerr("FAIL · " + failure)
	print("Dungeon views · ", checks, " checks · ", failures.size(), " failures")
	quit(int(not failures.is_empty()))


func _capture(area: String, index: int) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var shot := root.get_texture().get_image()
	_check(shot.save_png(OUTPUT + area + "-" + str(index) + ".png") == OK, area + " capture")
	shot.convert(Image.FORMAT_RGB8)
	shot.resize(480, 270, Image.INTERPOLATE_LANCZOS)
	sheet.blit_rect(shot, Rect2i(0, 0, 480, 270), Vector2i((index % 3) * 480, floori(index / 3.0) * 270))
