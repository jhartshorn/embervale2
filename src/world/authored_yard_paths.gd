extends RefCounted
## Each walk links a patch of road to the place people work. The same batch
## carries the short cross-paths between adjacent yards. Widths are in metres.

const Art := preload("res://src/world/authored_settlement_art.gd")
const Landscape := preload("res://src/world/authored_landscape.gd")
const WALKS := {
	"wayfarers_rest": [
		[Vector2(-2, 0), Vector2(-3.7, 7.1), 3.4],
		[Vector2(-6, 6.8), Vector2(5.9, 6.9), 2.9],
		[Vector2(3, 2), Vector2(4.6, 7.45), 2.5],
		[Vector2(3, 0), Vector2(15, -1.1), 3.5],
	],
	"hewn_pine": [
		[Vector2(-1, 4.8), Vector2(-7.3, 5.78), 2.8],
		[Vector2(0, 0.25), Vector2(6.4, -1.34), 3.0],
	],
	"sunspoke": [
		[Vector2(-1, 0), Vector2(-6.6, -1.88), 2.7],
		[Vector2(0, 1), Vector2(4.4, -0.3), 2.7],
		[Vector2(3, 2), Vector2(9.2, 2), 2.1],
	],
	"mirecross": [
		[Vector2(-1, -2), Vector2(2, -10.9), 2.8],
		[Vector2(1, 0), Vector2(11.1, -5.2), 2.7],
		[Vector2(-1, 1), Vector2(-8, 1), 2.9],
		[Vector2(-4, 1), Vector2(-7, 8.15), 2.4],
		[Vector2(-6, 5), Vector2(-13.6, 10.7), 2.3],
	],
	"briarstead": [
		[Vector2(-1, -1), Vector2(-1.3, -13.4), 2.7],
		[Vector2(-2, -12), Vector2(5, -12), 2.3],
		[Vector2(0, 0), Vector2(10.6, -5.8), 2.8],
		[Vector2(0, 0), Vector2(-10.4, 3.2), 3.0],
		[Vector2(-9.8, 3), Vector2(-10.2, 6), 2.6],
		[Vector2(1, 4), Vector2(-5, 9.45), 3.5],
	],
	"brackenfold": [
		[Vector2(-1, 0), Vector2(-12, -2.5), 3.2],
		[Vector2(-2, 1), Vector2(-13.8, 4.8), 3.0],
		[Vector2(2, 0), Vector2(3, -14.85), 2.8],
		[Vector2(8, 3), Vector2(9.6, -6.8), 2.4],
	],
	"windmere": [
		[Vector2(0, -1), Vector2(-0.65, -8), 4.4],
		[Vector2(-5, 2), Vector2(-13.1, -6.5), 3.3],
		[Vector2(-11, -4), Vector2(-0.1, -6.8), 2.4],
		[Vector2(1, 0), Vector2(3.2, 10.4), 3.6],
		[Vector2(11.6, -1.7), Vector2(9.1, 5), 3.1],
	],
	"glasswell": [
		[Vector2(0, 0), Vector2(-2, -11.45), 3.6],
		[Vector2(-2.1, -9.7), Vector2(4.6, -10), 2.6],
		[Vector2(3.7, -9.6), Vector2(6.2, -15.4), 2.6],
		[Vector2(-3, -4), Vector2(-12.1, -4.4), 3.1],
		[Vector2(-2, -2), Vector2(-12, 5.1), 2.8],
		[Vector2(-11, 4.6), Vector2(-16.6, 4.2), 2.8],
		[Vector2(0, 0), Vector2(7.8, 8.9), 3.9],
		[Vector2(7.1, 8.2), Vector2(14.6, 11.4), 2.7],
	],
	"dunewatch": [
		[Vector2(-2, -3), Vector2(-18.2, -2.4), 3.3],
		[Vector2(-8, 2), Vector2(-11.7, 10.3), 3.7],
		[Vector2(0, -1), Vector2(7.4, -7.55), 3.2],
		[Vector2(1, 0), Vector2(13.8, -0.6), 3.0],
		[Vector2(5.2, 0), Vector2(6.1, 9.7), 2.7],
	],
	"reedharbor": [
		[Vector2(-3, 1), Vector2(-2.7, 8.55), 3.8],
		[Vector2(-1, 0), Vector2(-14, -4.6), 3.1],
		[Vector2(-14, -4.6), Vector2(-19.4, -6.1), 2.6],
		[Vector2(-19, -5.6), Vector2(-19, -17.7), 2.5],
		[Vector2(6, 0), Vector2(15.8, 6.15), 3.1],
		[Vector2(7, 0), Vector2(9.4, -5.2), 2.7],
	],
	"highwater": [
		[Vector2(-2, 0), Vector2(-7.1, -9.5), 2.8],
		[Vector2(-6, -8), Vector2(-8.5, -13.1), 2.5],
		[Vector2(-0.8, -2.6), Vector2(-1.3, -14.45), 3.2],
		[Vector2(0, -10), Vector2(4.7, -11.05), 2.6],
		[Vector2(1, 1), Vector2(11.6, 0), 3.0],
		[Vector2(0, 1), Vector2(-6.4, 7.4), 2.7],
	],
}
static var _material: ShaderMaterial


static func centreline(walk: Array, t: float) -> Vector2:
	var a: Vector2 = walk[0]
	var b: Vector2 = walk[1]
	return a.lerp(b, t) + (b - a).orthogonal().normalized() * (0.42 * sin(PI * t))


static func build(id: String, art: Art, floor_at: Callable) -> void:
	if not WALKS.has(id): return
	var tint := Color("c5b293")
	if id in ["glasswell", "dunewatch", "sunspoke"]: tint = Color("e0ae78")
	if id in ["highwater", "reedharbor", "mirecross"]: tint = Color("959c97")
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base := 0
	for walk: Array in WALKS[id]:
		var a: Vector2 = walk[0]
		var b: Vector2 = walk[1]
		var cross := (b - a).orthogonal().normalized()
		var steps := ceili(a.distance_to(b) / 1.5)
		for i in steps + 1:
			var t := float(i) / steps
			var point := centreline(walk, t)
			var half := float(walk[2]) * (0.5 + 0.06 * cos(i * 1.5))
			for side in [-1, 0, 1]:
				var foot: Vector3 = floor_at.call(point + cross * (side * half))
				surface.set_normal(Vector3.UP)
				surface.set_color(tint)
				surface.set_uv(Vector2(side, minf(1.0, mini(i, steps - i))))
				surface.add_vertex(foot + Vector3.UP * 0.022)
			if i > 0:
				for index in [0, 1, 3, 1, 4, 3, 1, 2, 4, 2, 5, 4]:
					surface.add_index(base - 3 + index)
			base += 3
	if _material == null:
		_material = Landscape.yard_paths(Art.Rubble)
	var paving := MeshInstance3D.new()
	paving.name = "YardPaths"
	paving.mesh = surface.commit()
	paving.material_override = _material
	paving.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	paving.visibility_range_end = 74.0
	art.site.add_child(paving)
