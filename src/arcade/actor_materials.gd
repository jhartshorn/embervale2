extends RefCounted

static var _colored: Dictionary[StandardMaterial3D, StandardMaterial3D] = {}
static var _aligned: Dictionary[StandardMaterial3D, StandardMaterial3D] = {}


static func align_for_renderer() -> bool:
	return OS.get_name() == "macOS" and RenderingServer.get_current_rendering_method() == "gl_compatibility"


static func apply_vertex_colors(part: MeshInstance3D, align_emission: bool) -> void:
	for surface in part.mesh.get_surface_count():
		var source := part.get_active_material(surface) as StandardMaterial3D
		if source != null:
			part.set_surface_override_material(surface, with_vertex_colors(source, align_emission))


static func with_vertex_colors(source: StandardMaterial3D, align_emission: bool) -> StandardMaterial3D:
	if source.vertex_color_use_as_albedo and (not align_emission or source.emission_enabled):
		return source
	var variants := _aligned if align_emission else _colored
	var material: StandardMaterial3D = variants.get(source)
	if material == null:
		material = source.duplicate()
		material.vertex_color_use_as_albedo = true
		# The Mage draws the same Compatibility program as the champions.
		# A formerly non-emissive surface still contributes zero emission.
		if align_emission and not source.emission_enabled:
			material.emission_enabled = true
			material.emission_energy_multiplier = 0.0
		variants[source] = material
	return material
