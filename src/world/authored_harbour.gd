extends Node3D
## Deck centre lines in atlas coordinates. Walkers, the chart and the physical
## walkways all follow these grades, including after an origin shift.

const Horizon := preload("res://src/world/authored_harbour_sky.gdshader")
const Lighthouse := preload("res://src/world/authored_harbour_light.gd")
const Fleet := preload("res://src/world/authored_fishing_fleet.gd")
const Docks := preload("res://src/world/authored_dock_art.gd")
const Art := preload("res://src/world/authored_settlement_art.gd")
const Almanac := preload("res://src/game/authored_almanac.gd")
const CENTRE := Vector2(674, 169)
const DECK := 1.35
const LIGHT := Vector3(663, DECK, 189)
const GLASS := Vector3(666.0, DECK, 163.0)
const WIDTH := 4.0
# A rescued player's centre can rest just past a plank with one foot on it.
const EDGE := WIDTH * 0.5 + 0.4
const QUAY := [
	Vector3(667, 5.08, 138.5), Vector3(667, DECK, 151), Vector3(667, DECK, 164),
]
const EAST := [
	Vector3(684, 4.22, 149), Vector3(684, DECK, 160), Vector3(684, DECK, 177),
]
const WEST := [
	Vector3(655, 4.82, 150), Vector3(655, 4.82, 154), Vector3(655, DECK, 171),
	Vector3(655, DECK, 187),
]
const WALKWAYS := [
	QUAY, EAST, WEST,
	[Vector3(657, 4.82, 152), Vector3(665, DECK, 152)],
	[Vector3(682, DECK, 179), Vector3(700, DECK, 179)],
	[Vector3(653, DECK, 189), Vector3(659, DECK, 189)],
]
const SPYGLASS := "harbour_spyglass"
const BELL := "harbour_bell"

var light: Lighthouse
var fleet := Fleet.new()
var lookout := Camera3D.new()
var _horizon := ShaderMaterial.new()
var _built := false
var _last_bell := -200


static func deck_height(point: Vector2) -> float:
	# The two crews work along the long axis of their respective piers.
	var ramp: Array = EAST if point.x > 675.0 else QUAY
	var top: Vector3 = ramp[0]
	var foot: Vector3 = ramp[1]
	return lerpf(top.y, foot.y, clampf(inverse_lerp(top.z, foot.z, point.y), 0.0, 1.0))


func _ready() -> void:
	name = "TidewatchHarbour"
	hide()
	add_child(fleet)
	lookout.position = Vector3(672, 12.0, 148)
	lookout.rotation = Basis.looking_at(Vector3(3, -7, 41)).get_euler()
	lookout.fov = 49.0
	add_child(lookout)


func update_nearby(point: Vector2, minutes: float, motion: float) -> void:
	var active := point.distance_squared_to(CENTRE) < (155.0 if visible else 135.0) ** 2
	if not active and not visible: return
	if not _built:
		light = Lighthouse.new()
		light.position = LIGHT
		add_child(light)
		_build_horizon()
		var art := Art.new(self)
		Docks.new(art, Callable()).build(self)
		art.finish()
		_built = true
	visible = active
	fleet.motion = motion
	fleet.set_active(active)
	light.motion = motion
	light.set_night(1.0 - Almanac.daylight(minutes))
	light.set_active(active)


# Only the spyglass faces the horizon. One unlit backdrop beyond the
# terrain window adds a sky without changing the valley environment.
func _build_horizon() -> void:
	var backdrop := MeshInstance3D.new()
	var sky := QuadMesh.new()
	sky.size = Vector2(700, 200)
	backdrop.mesh = sky
	backdrop.position = Vector3(672, 12, 348)
	_horizon.shader = Horizon
	backdrop.material_override = _horizon
	backdrop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(backdrop)


func tint_horizon(haze: Color, minutes: float, cover: float) -> void:
	if not _built: return
	var night := 1.0 - Almanac.daylight(minutes)
	var hour := fposmod(minutes, 1440.0) / 60.0
	var dusk := 1.0 - smoothstep(0.2, 1.85, minf(absf(hour - 6.35), absf(hour - 18.8)))
	var blue := Color("438ac6").lerp(Color("101633"), night)
	_horizon.set_shader_parameter("haze", haze)
	_horizon.set_shader_parameter("zenith", blue.lerp(haze, cover))
	_horizon.set_shader_parameter("visibility", 1.0 - cover)
	_horizon.set_shader_parameter("night", night)
	_horizon.set_shader_parameter("dusk", dusk)


# The road navigator only knows dry land. Lead the traveller round the
# tower, across the two doglegs and up a gangway before handing back.
func shoreward(p: Vector2) -> Vector3:
	if not visible or p.y < 138.5: return Vector3.INF
	if p.y >= 184.6 and p.x >= 657 and p.x <= 667.4:
		if p.x > 660:
			var side := 185.75 if p.y < LIGHT.z else 192.25
			if absf(p.y - LIGHT.z) < 2.8 and p.x >= LIGHT.x:
				return Vector3(666.2, DECK, side)
			return Vector3(659.70, DECK, side)
		if absf(p.y - LIGHT.z) > 1.0 and p.x >= 659:
			return Vector3(659.70, DECK, 189)
		return Vector3(655, DECK, 189)
	# Get clear of the cargo, derricks and tripod before heading up a span.
	if absf(p.x - 655) <= EDGE and p.y >= 154:
		if p.y >= 171 and absf(p.x - 655) > 0.55:
			return Vector3(655, DECK, p.y)
		return Vector3(655, 4.82, 152)
	if p.x >= 655 - EDGE and p.x < 666 and absf(p.y - 152) <= EDGE:
		return Vector3(667, DECK, 152)
	if absf(p.x - 667) <= EDGE and p.y <= 164.4:
		if p.y >= 151 and absf(p.x - 667) > 0.55:
			return Vector3(667, DECK, p.y)
		return QUAY[0] + Vector3.FORWARD
	if absf(p.y - 179) <= EDGE and p.x > 685 and p.x <= 700.4:
		if absf(p.y - 179) > 0.55:
			return Vector3(p.x, DECK, 179)
		return Vector3(684, DECK, 179)
	if absf(p.x - 684) <= EDGE and p.y >= 149 and p.y <= 179 + EDGE:
		if p.y >= 160 and absf(p.x - 684) > 0.55:
			return Vector3(684, DECK, p.y)
		return EAST[0] + Vector3.FORWARD
	return Vector3.INF


func add_targets(result: Array[Dictionary]) -> void:
	if not visible: return
	result.append({"id": SPYGLASS, "position": to_global(GLASS + Vector3.UP * 0.18),
		"prompt": "Watch the fleet through the spyglass"})
	# Keep the sight ray just outside the mounting bracket.
	result.append({"id": BELL, "position": light.to_global(Lighthouse.BELL + Vector3.LEFT * 0.2),
		"prompt": "Ring the lighthouse bell"})


func ring(tick: int) -> bool:
	if tick - _last_bell < 90: return false
	_last_bell = tick
	light.ring_bell()
	return true
