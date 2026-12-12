extends RefCounted
## Low drifts frame the work spaces, leaving the middle of each crossing clear.
## Reuse the local biome silhouettes, colours and motion preference.

const Art := preload("res://src/world/authored_settlement_art.gd")
const Flora := preload("res://src/world/authored_flora_meshes.gd")
# Species, foliage, flowers and centres of the beds.
const BEDS := {
	"mirecross": ["Bulrush", Color("8f9c50"), Color("c2b2ff"), [
		Vector2(-9, 10), Vector2(-9.9, 13), Vector2(-5.1, 14), Vector2(5, -12), Vector2(6.8, -10),
		Vector2(-2, -12), Vector2(14, -5), Vector2(-13, 4), Vector2(-3, 8), Vector2(11, 10)]],
	"briarstead": ["Bracken", Color("5f993e"), Color("f4a23c"), [
		Vector2(-7, -14), Vector2(-6.5, -11), Vector2(6, -8), Vector2(14, -4), Vector2(10, 4.5),
		Vector2(-15, 2), Vector2(-14, 8.7), Vector2(-11.7, 12.6), Vector2(-2.1, 13.1)]],
	"brackenfold": ["Thicket", Color("767331"), Color("cb75ae"), [
		Vector2(-16.9, 1.4), Vector2(-16.8, -4), Vector2(-15.1, -6.1), Vector2(-11.8, -6.4),
		Vector2(-5, 9), Vector2(-2, -13), Vector2(6.4, -8.9), Vector2(13.3, -5.8), Vector2(9.8, 10.7)]],
	"glasswell": ["Agave", Color("439978"), Color("ff7637"), [
		Vector2(11.8, 3.3), Vector2(14.2, 4), Vector2(16.9, 6.7), Vector2(16.5, 9.2), Vector2(14.6, 11.4),
		Vector2(-11.8, 2.2), Vector2(-7.6, -1.5), Vector2(10.9, -14.5)]],
	"dunewatch": ["Agave", Color("6b954f"), Color("ed8f56"), [
		Vector2(-9.8, -9), Vector2(3.5, -12.1), Vector2(10.8, -9.3), Vector2(15.8, -3.4),
		Vector2(-15, 12), Vector2(-9.6, 14.9), Vector2(12.8, 7.3)]],
	"reedharbor": ["Bulrush", Color("81994b"), Color("eb96b2"), [
		Vector2(-17, -14.2), Vector2(-12.6, -3.4), Vector2(-5.7, 8.3), Vector2(-5.9, 11.8),
		Vector2(1, 11.2), Vector2(3.2, 9.6), Vector2(12.7, 10), Vector2(7.8, 9.4), Vector2(14, -9.5)]],
	"highwater": ["Talus", Color("868278"), Color("cccfff"), [
		Vector2(-17.5, -4.3), Vector2(-9.2, -1.7), Vector2(-5.1, -15.1), Vector2(3.4, -16.1),
		Vector2(7.6, -14), Vector2(14, -3.9), Vector2(16.5, 1.1), Vector2(-9, 10), Vector2(5, 13)]],
}

static func build(id: String, art: Art, floor_at: Callable, motion: float) -> void:
	var paint := Flora.material(false, motion)
	var frames: Array[Transform3D] = []
	var flowers: Array[Transform3D] = []
	if id == "windmere":
		# Two cut edges of the wheat field behind the mill and wagon bay.
		for corner: Vector2 in [Vector2(-15, -17), Vector2(-3, -18.8)]:
			for row in 4:
				for i in 16:
					var p := corner + Vector2(0.52 * i + sin(row * 3 + i) * 0.09, row * 0.52)
					var foot: Vector3 = floor_at.call(p)
					var size := Vector3(0.75, 2.5 + 0.43 * sin(row + i * 3.5), 0.73)
					frames.append(Transform3D(Basis(Vector3.UP, i * 2.4).scaled_local(size), foot))
					if row == 3 and i % 3 == 0:
						flowers.append(Transform3D(Basis.IDENTITY, foot + Vector3.BACK * 0.7))
		_batch(art, paint, "Tussock", Color("f2b640"), frames)
		_batch(art, paint, "Blooms", Color("d63327"), flowers)
		return
	var bed: Array = BEDS[id]
	for centre: Vector2 in bed[3]:
		for i in 7:
			var p := centre + Vector2.from_angle(i * 2.4 + centre.x) * (0.19 * i)
			var size := 0.82 + 0.21 * cos(centre.y + i * 2.3)
			var frame := Transform3D(Basis(Vector3.UP, 1.45 * i).scaled_local(Vector3.ONE * size), floor_at.call(p))
			if i % 2 == 0: frames.append(frame)
			else: flowers.append(frame)
	_batch(art, paint, bed[0], bed[1], frames)
	_batch(art, paint, "Blooms", bed[2], flowers)


static func _batch(art: Art, paint: Material, kind: String, tint: Color, frames: Array[Transform3D]) -> void:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = Flora.library()[kind]
	batch.use_colors = true
	batch.use_custom_data = true
	batch.instance_count = frames.size()
	for i in frames.size():
		var shade := tint * (0.97 + 0.15 * cos(i * 3.8))
		shade.a = fposmod(i * 0.38, 1.0)
		batch.set_instance_custom_data(i, shade)
		batch.set_instance_color(i, Color.WHITE)
		batch.set_instance_transform(i, frames[i])
	var node := MultiMeshInstance3D.new()
	node.name = kind
	node.multimesh = batch
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = 55
	art.site.add_child(node)
