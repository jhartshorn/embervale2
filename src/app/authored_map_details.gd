extends RefCounted
## The compass and close atlas views share the same survey coordinates.

const Harbour := preload("res://src/world/authored_harbour.gd")
const Map := preload("res://src/app/cartography.gd")

var _doors: Array
var _groves := PackedVector2Array()


func _init(world: Node3D) -> void:
	_doors = world.doorways.doors.values()
	for group: Array in world.surface.GROVES: _groves.append_array(group)


func groves(canvas: Control, area: Rect2, projection: Transform2D) -> void:
	for grove in _groves:
		if not area.has_point(grove): continue
		var trees := projection * grove
		for at in [trees, trees + Vector2(7, 5), trees + Vector2(-5, 5)]:
			canvas.draw_circle(at, 5.0, Color("183e2c"), true, -1.0, true)
			canvas.draw_circle(at + Vector2.UP, 3.5, Color("386342"), true, -1.0, true)


func buildings(canvas: Control, area: Rect2, projection: Transform2D, scale_px: float) -> void:
	if area.grow(44.0).has_point(Harbour.CENTRE):
		_draw_harbour(canvas, projection, scale_px)
	var nearby := area.grow(10.0)
	for door: Dictionary in _doors:
		if not nearby.has_point(door.at): continue
		var loft: bool = door.id == "wayfarers_rest_0"
		var roof: Vector2 = Vector2(-4, -10) if loft else door.at - door.normal * 3.5
		var across: Vector2 = door.normal.orthogonal() * 4.0 * scale_px
		var location := projection * roof
		canvas.draw_line(location - across, location + across, Map.INK, scale_px * 8.0, true)
		across *= 0.82
		canvas.draw_line(location - across, location + across, Color("c4744c"), scale_px * 6.0, true)
		location -= door.normal * 1.5 * scale_px
		canvas.draw_line(location - across, location + across, Color("f0bb78"), scale_px * 3.0, true)


func _draw_harbour(canvas: Control, projection: Transform2D, scale_px: float) -> void:
	for border in [true, false]:
		var width := Harbour.WIDTH * scale_px + (2.0 if border else 0.0)
		for path: Array in Harbour.WALKWAYS:
			var last: Vector3 = path[0]
			for i in range(1, path.size()):
				var p: Vector3 = path[i]
				canvas.draw_line(projection * Vector2(last.x, last.z), projection * Vector2(p.x, p.z),
					Map.INK if border else Color("c89660"), width, true)
				last = p
	var lamp := projection * Vector2(Harbour.LIGHT.x, Harbour.LIGHT.z)
	canvas.draw_circle(lamp, 8.0, Map.INK, true, -1.0, true)
	canvas.draw_line(lamp + Vector2.UP * 2.0, lamp + Vector2.DOWN * 5.0, Map.PAPER, 6.0)
	canvas.draw_line(lamp + Vector2(-3, 1), lamp + Vector2(3, 1), Color("c2432d"), 2.0)
	canvas.draw_circle(lamp + Vector2.UP * 4.0, 2.5, Map.GOLD, true, -1.0, true)
