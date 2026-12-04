extends RefCounted

# Only the player's small skinned meshes take part. The GPU sees the same
# foreground depth for a tree canopy, a building and a hillside, including
# scenery that has no collider or lives in a shared MultiMesh.
const VISIBLE_AVATAR := """
shader_type spatial;
render_mode unshaded, depth_draw_never, fog_disabled;
stencil_mode write, 64;

void vertex() {
	// A small depth bias handles equal depth against the opaque avatar pass.
	Z_CLIP_SCALE = 0.9998;
}

void fragment() {
	// Mark the exact visible shape after all opaque scenery is drawn.
	ALPHA = 0.0;
}
"""

const HIDDEN_AVATAR := """
shader_type spatial;
render_mode unshaded, depth_test_inverted, depth_draw_never, fog_disabled;
stencil_mode read, write, compare_not_equal, 64;

uniform vec4 tint : source_color = vec4(0.98, 0.88, 0.63, 0.75);

void fragment() {
	// Fill once per pixel so overlapping skinned pieces keep one opacity.
	ALBEDO = tint.rgb;
	ALPHA = tint.a;
}
"""

const HIDDEN_EDGE := """
shader_type spatial;
render_mode unshaded, cull_front, depth_test_inverted, depth_draw_never, fog_disabled;
stencil_mode read, write, compare_not_equal, 64;

uniform vec4 ink : source_color = vec4(0.16, 0.19, 0.13, 0.86);

void vertex() {
	// Ignore contact with the ground under the avatar's expanded feet.
	vec4 eye_vertex = MODELVIEW_MATRIX * vec4(VERTEX + NORMAL * 0.055, 1.0);
	eye_vertex.xyz *= 1.0 - 0.09 / max(-eye_vertex.z, 0.2);
	POSITION = PROJECTION_MATRIX * eye_vertex;
}

void fragment() {
	// The marked body leaves only the expanded edge to draw on cover.
	ALBEDO = ink.rgb;
	ALPHA = ink.a;
}
"""

static var _overlay: ShaderMaterial


static func attach(model: Node3D) -> void:
	if _overlay == null:
		# The visible mask must precede the fill and expanded edge.
		_overlay = _make_pass(VISIBLE_AVATAR, 120)
		var hidden := _make_pass(HIDDEN_AVATAR, 121)
		hidden.next_pass = _make_pass(HIDDEN_EDGE, 122)
		_overlay.next_pass = hidden
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var visual := node as MeshInstance3D
		if visual.skin != null:
			visual.material_overlay = _overlay


static func _make_pass(code: String, priority: int) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = code
	var material := ShaderMaterial.new()
	material.shader = shader
	material.render_priority = priority
	return material
