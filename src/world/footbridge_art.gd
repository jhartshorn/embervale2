extends RefCounted
## The bridge kit is installed locally under its publisher's terms.

const FOLDER = "res://assets/scenery/footbridge/local/"
const MODULE = FOLDER + "EA03_Prop_Pier_03b.glb"
const PALETTE = FOLDER + "EA02_LPNP-Slavika_Colorsheet_v1.png"
const MODULE_COUNT = 5
const MODULE_WIDTH_SCALE = 1.35


static func dress(parent: Node3D, deck: MeshInstance3D, length: float) -> bool:
	if not ResourceLoader.exists(MODULE) or not ResourceLoader.exists(PALETTE):
		return false
	var scene := load(MODULE) as PackedScene
	var palette := load(PALETTE) as Texture2D
	if scene == null or palette == null:
		return false
	var model := scene.instantiate()
	var source := model.find_child("EA03_Prop_Pier_03b", true, false) as MeshInstance3D
	var mesh: Mesh = source.mesh if source != null else null
	model.free()
	if mesh == null:
		return false
	var bounds := mesh.get_aabb()
	var stride := length / MODULE_COUNT
	var scale := Vector3(stride / bounds.size.x, 1.0, MODULE_WIDTH_SCALE)
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = MODULE_COUNT
	for index in MODULE_COUNT:
		var offset := Vector3((index + 0.5) * stride - length / 2.0, -1.48, 0.0)
		offset.x -= bounds.get_center().x * scale.x
		offset.z -= bounds.get_center().z * scale.z
		batch.set_instance_transform(index, Transform3D(Basis.from_scale(scale), offset))
	var material := StandardMaterial3D.new()
	material.albedo_texture = palette
	material.albedo_color = Color("b6a597")
	material.roughness = 0.94
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var planks := MultiMeshInstance3D.new()
	planks.name = "FootbridgeTimbers"
	planks.multimesh = batch
	planks.material_override = material
	planks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(planks)
	# Sink the solid visual backing below the plank tops. Its collision stays
	# at the old level, including over joins and open knots.
	deck.position.y -= 0.14
	for child in deck.get_children():
		if child is StaticBody3D:
			child.position.y += 0.14
	return true
