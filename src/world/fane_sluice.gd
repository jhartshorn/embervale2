extends Node3D

const EvidenceProps = preload("res://src/world/evidence_props.gd")
const FaneArt = preload("res://src/world/fane_art.gd")
const WHEEL_POSITION = Vector3(-5.45, 0, -18.9)
const RELEASE_POSITION = Vector3(1.0, 0, -45.8)
const LENS_POSITION = Vector3(-3.4, 0, -59.0)
const BASIN_POSITION = Vector3(-3.7, 0, -21.95)
const STONE = Color("7f8773")
const BRASS = Color("c8a364")
const SIGN_INK = Color("f6e4b9")
const ROUTE_INK = Color("a9ebdf")

var world: Node3D
var water: Node3D
var wheel: Node3D
var status: Label3D
var target: Area3D
var release: Node3D
var release_target: Area3D
var last_state := -1


static func applies(state: Dictionary) -> bool:
	var hush: Dictionary = state.get("hush", {})
	return hush.get("site") == "taken" and hush.get("fane_trial") is Dictionary


static func drained(state: Dictionary) -> bool:
	return applies(state) and state.hush.fane_trial.get("drained", false)


func can_reset_from(point: Vector3) -> bool:
	var offset := point - WHEEL_POSITION
	return Vector2(offset.x, offset.z).length_squared() <= 3.8 * 3.8 and absf(offset.y) < 0.5


func can_release_from(point: Vector3) -> bool:
	var offset := point - RELEASE_POSITION
	return point.z < -43.6 and Vector2(offset.x, offset.z).length_squared() <= 3.8 * 3.8 and absf(offset.y) < 0.5


func _ready() -> void:
	_build_basin()
	_build_control()
	_build_release()


func _build_basin() -> void:
	var basin := Node3D.new()
	basin.name = "RunoffBasin"
	basin.position = BASIN_POSITION
	add_child(basin)
	world.box(basin, Vector3(0, 0.032, 0), Vector3(2.28, 0.064, 4.06), Color("665c48"), false)
	for side in [-1.0, 1.0]:
		FaneArt.sluice_trim(world.box(basin, Vector3(1.2 * side, 0.3, 0), Vector3(0.19, 0.6, 4.22), STONE))
		FaneArt.sluice_trim(world.box(basin, Vector3(0, 0.3, 2.02 * side), Vector3(2.22, 0.6, 0.18), STONE))
	world.box(basin, Vector3(0, 0.069, 0.88), Vector3(1.4, 0.05, 0.48), Color("363d36"), false)
	for index in 5:
		world.box(basin, Vector3((index - 2) * 0.24, 0.105, 0.88), Vector3(0.07, 0.04, 0.44), STONE, false)

	water = Node3D.new()
	water.name = "HighWater"
	basin.add_child(water)
	_unlit_box(water, Vector3(0, 0.47, 0), Vector3(2.23, 0.045, 3.88), Color("3b7070"))
	for stripe in 4:
		_unlit_box(water, Vector3((stripe % 2 - 0.5) * 0.63, 0.496, (stripe - 1.5) * 0.91),
			Vector3(1.25, 0.008, 0.045), Color("75a3a0"))


func _build_control() -> void:
	var stand := Node3D.new()
	stand.name = "DrainWheel"
	stand.position = WHEEL_POSITION
	add_child(stand)
	world.box(stand, Vector3(0, 0.46, 0), Vector3(0.72, 0.92, 0.52), STONE, false)
	var axle := Node3D.new()
	axle.position = Vector3(0, 1.13, 0.24)
	stand.add_child(axle)
	wheel = Node3D.new()
	wheel.name = "Wheel"
	axle.add_child(wheel)
	var rim := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.33
	torus.outer_radius = 0.45
	torus.rings = 16
	torus.ring_segments = 6
	rim.mesh = torus
	rim.rotation.x = PI * 0.5
	rim.material_override = EvidenceProps.unlit(BRASS)
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wheel.add_child(rim)
	_unlit_box(wheel, Vector3.ZERO, Vector3(0.11, 0.8, 0.1), BRASS)
	_unlit_box(wheel, Vector3.ZERO, Vector3(0.8, 0.11, 0.1), BRASS)
	_unlit_box(wheel, Vector3(0.0, 0.4, 0.08), Vector3(0.16, 0.16, 0.16), SIGN_INK)
	status = world.sign_text(stand, Vector3(0.55, 2.18, 0), "", 23, SIGN_INK)
	target = world.target(stand, Vector3.UP * 1.08, "hush_sluice", "Turn the drain wheel", "hush", 0.67)


func _build_release() -> void:
	release = Node3D.new()
	release.name = "FarSideRelease"
	release.position = RELEASE_POSITION
	add_child(release)
	world.box(release, Vector3(0, 0.52, 0), Vector3(0.23, 1.04, 0.21), STONE, false)
	_unlit_box(release, Vector3(0, 1.07, 0), Vector3(0.48, 0.16, 0.18), BRASS)
	world.sign_text(release, Vector3.UP * 1.75, "FAR-SIDE RELEASE", 18, SIGN_INK)
	release_target = world.target(release, Vector3.UP, "hush_sluice_release", "Pull the far-side release", "hush", 0.57)


func _unlit_box(parent: Node3D, point: Vector3, size: Vector3, colour: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = EvidenceProps.unlit(colour)
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.position = point
	parent.add_child(piece)


func refresh(state: Dictionary) -> void:
	var low_water := drained(state)
	var passage_open: bool = low_water and state.mechanism
	var mark_known: bool = state.hush.evidence.has("read_mark")
	var finished: bool = state.hush.capability == "hush" or state.hush.fane_trial.get("warden_defeated", false)
	var stage := int(mark_known) + int(low_water) * 2 + int(finished) * 4 + int(passage_open) * 8
	if stage == last_state: return
	last_state = stage
	water.visible = not low_water
	wheel.rotation.z = -PI * 0.23 if low_water else 0.0
	release.visible = not passage_open
	release_target.collision_layer = 0 if passage_open else 8
	status.modulate = ROUTE_INK if low_water else SIGN_INK
	status.text = "DRAIN WHEEL\nFLOODED"
	if low_water:
		status.text = "ARCHIVE OPEN\nNORTH ↑" if passage_open else "DRAINED\nNORTH PEDESTAL"
	var prompt := "Turn the drain wheel" if mark_known else "Inspect the drain wheel"
	if low_water: prompt = "Inspect the drained archive" if finished else "Refill the archive"
	target.set_meta("interaction", {"id": "hush_sluice", "title": prompt, "kind": "hush"})
