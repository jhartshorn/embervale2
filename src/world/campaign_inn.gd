extends StaticBody3D

const CastleSites = preload("res://src/world/castle_sites.gd")

var terrain: Node3D
var roof_meshes: Array[MeshInstance3D] = []
var faded = false

func _process(_delta: float) -> void:
	if terrain == null or not is_instance_valid(terrain.focus): return
	var local: Vector3 = to_local(terrain.focus.global_position)
	var inside = absf(local.x) < 4.2 and absf(local.z) < 4.2 and local.y < 3.0
	if inside == faded: return
	faded = inside
	for mesh in roof_meshes:
		if is_instance_valid(mesh): CastleSites.set_faded(mesh, faded, CastleSites.ROOF_CUTAWAY_OPACITY)
