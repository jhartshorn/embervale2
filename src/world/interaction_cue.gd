extends MeshInstance3D

# Scene-only cues and short-lived hazard warnings share this layer.
const SCENE_LAYER := 1 << 1
const DIAMOND := [Vector3.UP, Vector3.RIGHT, Vector3.DOWN, Vector3.LEFT]
const EDGE := Color(0.16, 0.12, 0.07, 0.92)
const GOLD := Color(0.96, 0.82, 0.54, 0.94)


func _ready() -> void:
	name = "InteractionCue"
	layers = SCENE_LAYER
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.vertex_color_use_as_albedo = true
	var diamond := ImmediateMesh.new()
	diamond.surface_begin(Mesh.PRIMITIVE_TRIANGLES, material)
	_add_ring(diamond, 0.27, 0.22, EDGE)
	_add_ring(diamond, 0.22, 0.14, GOLD)
	_add_ring(diamond, 0.14, 0.10, EDGE)
	diamond.surface_end()
	mesh = diamond


func _add_ring(diamond: ImmediateMesh, outer: float, inner: float, colour: Color) -> void:
	diamond.surface_set_color(colour)
	for index in DIAMOND.size():
		var start: Vector3 = DIAMOND[index]
		var end: Vector3 = DIAMOND[(index + 1) % DIAMOND.size()]
		diamond.surface_add_vertex(start * outer)
		diamond.surface_add_vertex(end * outer)
		diamond.surface_add_vertex(end * inner)
		diamond.surface_add_vertex(start * outer)
		diamond.surface_add_vertex(end * inner)
		diamond.surface_add_vertex(start * inner)


func point_at(area: Area3D, actor: bool) -> void:
	global_position = area.global_position + Vector3.UP * (0.95 if actor else 0.42)
	show()
