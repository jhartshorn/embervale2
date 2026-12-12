extends Node3D
## One clock per chamber. Tidewatch floods both low platforms, then exposes
## them. Stillmere fires a single jet across alternate sides of each basin.
## The same rectangles drive the painted warnings and the actual contact.

const Q := preload("res://src/game/authored_quest.gd")
const Props := preload("res://src/world/evidence_props.gd")
const Water := preload("res://src/world/river_water.gdshader")
const WARN := 2.1
const EBB := 3.2
const HIGH := 2.3
const BURST := 0.45
const WARNING := Color("ffc375")
const FOAM := Color("befcef")
# Floor height followed by the flooded rectangles. Neither route has a
# compulsory hit. The Sea Gate west walk and Stillmere's centre run stay dry.
const TIDE := [
	[0.0, Rect2(21.05, -24, 4.9, 6.0)],
	[0.0, Rect2(14.5, -34.9, 5.4, 8.8)],
]
const JETS := {
	Q.PRESSURE_GALLERY_INTAKE: [
		[1.9, Rect2(-20.95, -20, 6.85, 4.4), Rect2(14.1, -20, 6.85, 4.4)],
		[1.9, Rect2(-4.8, -44, 4.8, 7.9), Rect2(0, -44, 4.8, 7.9)],
	],
	Q.PRESSURE_GALLERY_BRIDGE: [
		[0.3, Rect2(0.0, -94.0, 5.0, 5.35), Rect2(7.0, -94.0, 5.0, 5.35)],
	],
	Q.PRESSURE_GALLERY_BALANCE: [
		[0.3, Rect2(6.1, -112, 5.0, 7.9), Rect2(11.1, -112, 5.0, 7.9)],
	],
	Q.PRESSURE_GALLERY_DELIVERY: [
		[-1.3, Rect2(-35.95, -160, 6.85, 5), Rect2(14.1, -160, 6.85, 5)],
		[-1.3, Rect2(-15, -185.9, 7, 8.85), Rect2(-8, -185.9, 7, 8.85)],
	],
}

var world: Node3D
var tide := false
var clock := 0.0
var side := 0
var lanes: Array[Dictionary] = []
var _lesson := false
var _near := false
var _hit_player := false
var _hit_guard := false
var _motion := true


func _ready() -> void:
	_motion = world.app.settings.get("bob", 1.0) > 0.0
	tide = world.active_area == "sea_gate"


func set_stage(stage: String) -> void:
	for lane in lanes: lane.root.queue_free()
	lanes.clear()
	clock = 0.0
	side = 0
	_near = false
	_hit_guard = false
	_hit_player = false
	if tide and stage not in [Q.SEA_GATE_TEST, Q.SEA_GATE_DISPATCH]: return
	var rows: Array = TIDE if tide else JETS.get(stage, [])
	for row: Array in rows:
		for i in range(1, row.size()):
			var strip: Rect2 = row[i]
			if stage == Q.PRESSURE_GALLERY_INTAKE and strip.position.y == -20:
				var room: Rect2 = world.interior.ROOMS["intake_west" if i == 1 else "intake_east"][0]
				strip.position.x = room.position.x + 0.08
				strip.size.x = room.size.x - 0.16
			_build_lane(strip, row[0], i - 1)
	set_physics_process(not lanes.is_empty())


func _build_lane(rect: Rect2, y: float, index: int) -> void:
	var base := Node3D.new()
	base.name = "TidalWash" if tide else "PressureJet"
	base.position = Vector3(rect.get_center().x, y, rect.get_center().y)
	add_child(base)
	var width := rect.size.x
	var depth := rect.size.y
	var warning := Node3D.new()
	base.add_child(warning)
	var shadow := Color("ee944332")
	Props._box(warning, Vector3.UP * 0.043, Vector3(width, 0.022, depth), shadow, true)
	for edge in [-1, 1]:
		Props._box(warning, Vector3(edge * width * 0.5, 0.069, 0), Vector3(0.105, 0.035, depth), WARNING, true)
		Props._box(warning, Vector3(0, 0.069, edge * depth * 0.5), Vector3(width, 0.035, 0.105), WARNING, true)
	# Hatching stays visible even with motion off and without colour vision.
	var bars: Array[MeshInstance3D] = []
	for stripe in 5:
		var z := (stripe - 2) * depth / 5.0
		bars.append(Props._box(warning, Vector3(0, 0.070, z), Vector3(width * 0.84, 0.028, 0.1), WARNING, true))
	var wave := Node3D.new()
	base.add_child(wave)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_color(Color("3598b7") if tide else Color("52b5c4"))
	tool.set_normal(Vector3.UP)
	for sign_xy: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1),
			Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		tool.add_vertex(Vector3(width * sign_xy.x, 0.0, depth * sign_xy.y) * 0.5)
	var surface := MeshInstance3D.new()
	surface.mesh = tool.commit()
	var material := ShaderMaterial.new()
	material.shader = Water
	material.set_shader_parameter("motion", (1.8 if tide else 4.0) if _motion else 0.0)
	surface.material_override = material
	wave.add_child(surface)
	for i in 7:
		var crest := Vector3((i % 3 - 1) * 0.18 * width, 0.01, (i - 3) * depth * 0.143)
		Props._box(wave, crest, Vector3(width * 0.46, 0.04, 0.085), FOAM, true)
	warning.hide()
	wave.hide()
	lanes.append({"root": base, "rect": rect, "warning": warning, "bars": bars, "wave": wave, "side": index})


func _physics_process(delta: float) -> void:
	if not world.app.playing() or world.retry_checkpoint or world.session.data.hp <= 0: return
	var p: Vector3 = world.player.global_position
	if not _near:
		for lane in lanes:
			if lane.rect.grow(10.0).has_point(Vector2(p.x, p.z)):
				_near = true
				break
		if not _near: return
		if not _lesson:
			_lesson = true
			world.app.toast("Wait for the tide to ebb. Blue water drains energy." if tide
				else "Jump or leave the stripes. Jets stagger guards too.")
	advance(delta)


func advance(delta: float) -> void:
	var active_time := HIGH if tide else BURST
	if clock < WARN and clock + delta >= WARN:
		world.app.ambience.knock(0.56, 0.42)
	elif clock == 0:
		world.app.ambience.bell(0.78 if tide else 1.15)
	clock += delta
	if clock >= WARN + active_time + EBB:
		clock = 0.0
		side = 1 - side
		_hit_player = false
		_hit_guard = false
	var warning := clock < WARN
	var high := clock >= WARN and clock < WARN + active_time
	for lane in lanes:
		var live: bool = tide or side == lane.side
		lane.warning.visible = warning and live
		lane.wave.visible = high and live
		if warning and live:
			for i in lane.bars.size():
				lane.bars[i].visible = not _motion or i <= int(clock * 5.0 / WARN)
		if not high or not live: continue
		var progress := (clock - WARN) / active_time
		lane.wave.position.y = 0.15 + (0.16 * sin(progress * PI) if _motion else 0.0)
		# A jet lands once. A rising tide can catch a late arrival on the pier.
		if tide or clock - delta < WARN: _wash(lane)


func _wash(lane: Dictionary) -> void:
	var foot: Vector3 = world.player.global_position
	if not _hit_player and foot.y < lane.root.position.y + 0.54 and lane.rect.has_point(Vector2(foot.x, foot.z)):
		_hit_player = true
		if tide:
			var data: Dictionary = world.session.data
			var resource := "magicka" if data.calling == "Mage" else "stamina"
			data[resource] = maxi(0, data[resource] - 24)
			data.last_resource_spend = data.tick
			world.player.sprinting = false
			world.app.toast("Caught by the tide. Recover on dry boards.")
		else:
			world.player.receive_damage(1, lane.root.global_position + Vector3.UP)
	if tide: return
	var guard: CharacterBody3D = world.dungeon_guard
	if _hit_guard or not is_instance_valid(guard) or guard.hp <= 0: return
	var at := guard.global_position
	if not lane.rect.has_point(Vector2(at.x, at.z)): return
	if guard.phase in ["idle", "return"]: return
	_hit_guard = true
	guard.hit(24, Vector3.RIGHT if side == 0 else Vector3.LEFT)
