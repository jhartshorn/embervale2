extends Node3D

# Castle Kit 2.0 uses a 3.5 m module at the selected player scale. Keep
# each piece at its native size and scale only its common parent.
const KIT_SCALE = 3.5
const ROOF_CUTAWAY_OPACITY := 0.08
static var _materials: Dictionary = {}
static var _faded_materials: Dictionary = {}
static var _ground_lifted_meshes: Dictionary = {}
static var _piece_scenes: Dictionary[String, PackedScene] = {}
var world: Node3D
var roof_parts: Array[Node3D] = []
var arch_mesh: MeshInstance3D
var tower_sign: Node3D

# Preserve each instance's overrides and shadows; tint shared materials by
# duplicating them once, never mutating a material used by another building.
static func set_faded(mesh: MeshInstance3D, faded: bool, opacity: float = 0.2) -> void:
	if bool(mesh.get_meta("castle_faded", false)) == faded: return
	if faded:
		var originals: Array = []
		var instance_material = mesh.material_override
		for surface in mesh.mesh.get_surface_count():
			var override = mesh.get_surface_override_material(surface)
			originals.append(override)
			if instance_material == null:
				mesh.set_surface_override_material(surface, _fade_material(mesh.get_active_material(surface), opacity))
		mesh.set_meta("castle_original_instance_material", {"value": instance_material})
		if instance_material != null: mesh.material_override = _fade_material(instance_material, opacity)
		mesh.set_meta("castle_original_overrides", originals)
		mesh.set_meta("castle_original_shadow", mesh.cast_shadow)
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		mesh.material_override = mesh.get_meta("castle_original_instance_material").value
		var originals: Array = mesh.get_meta("castle_original_overrides")
		for surface in originals.size(): mesh.set_surface_override_material(surface, originals[surface])
		mesh.cast_shadow = mesh.get_meta("castle_original_shadow")
	mesh.set_meta("castle_faded", faded)

static func _fade_material(source: Material, opacity: float) -> Material:
	if not source is BaseMaterial3D: return source
	var variants: Dictionary = _faded_materials.get_or_add(opacity, {})
	var key := source.get_instance_id()
	if not variants.has(key):
		var transparent = source.duplicate()
		transparent.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		transparent.albedo_color.a *= opacity
		variants[key] = transparent
	return variants[key]

static func add_piece(parent: Node3D, model: String, pos: Vector3, rotation: float = 0.0) -> Node3D:
	if not _piece_scenes.has(model):
		_piece_scenes[model] = load("res://assets/scenery/kenney-castle/%s.glb" % model)
	var piece := _piece_scenes[model].instantiate() as Node3D
	piece.position = pos
	piece.rotation.y = rotation
	parent.add_child(piece)
	for mesh in piece.find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count():
			var source = mesh.get_active_material(surface)
			if source is BaseMaterial3D:
				var key = "%s:%d" % [model, surface]
				if not _materials.has(key):
					var muted = source.duplicate()
					muted.albedo_color *= Color("a1aeb3")
					muted.roughness = 0.95
					muted.metallic = 0.0
					_materials[key] = muted
				mesh.set_surface_override_material(surface, _materials[key])
	return piece

# Some Castle Kit modules include a flat base exactly at terrain height.
# Lift only their lowest vertices, as the inn's slab does for its visual top;
# reuse the generated mesh across all wall instances and keep collision fixed.
static func lift_ground_vertices(piece: Node3D) -> void:
	const LIFT = 0.08 / KIT_SCALE
	for visual in piece.find_children("*", "MeshInstance3D", true, false):
		var source: Mesh = visual.mesh
		var key = source.get_instance_id()
		if not _ground_lifted_meshes.has(key):
			var lifted = ArrayMesh.new()
			for surface in source.get_surface_count():
				var arrays = source.surface_get_arrays(surface)
				var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				for index in vertices.size():
					if absf(vertices[index].y) < 0.00001:
						vertices[index].y += LIFT
				arrays[Mesh.ARRAY_VERTEX] = vertices
				lifted.add_surface_from_arrays(source.surface_get_primitive_type(surface), arrays)
				lifted.surface_set_material(surface, source.surface_get_material(surface))
			_ground_lifted_meshes[key] = lifted
		visual.mesh = _ground_lifted_meshes[key]

static func build_watchtower(owner_world: Node3D, center: Vector3, roofed: bool = true) -> Node3D:
	var tower = load("res://src/world/castle_sites.gd").new()
	tower.name = "CastleWatchtower"
	tower.add_to_group("castle_watchtower")
	tower.world = owner_world
	tower.position = center
	owner_world.geometry.add_child(tower)
	tower._build(roofed)
	return tower

func _build(roofed: bool) -> void:
	# Collision follows the shell and south-facing entrance, not the decorative
	# mesh. The open arch is about 1.8 m wide; the 0.66 m capsule can pass.
	world._surface_slab(self, Vector3(0, -0.125, 0), Vector3(3.35, 0.25, 3.35), Color("777c72"))
	for side in [-1, 1]:
		world.box(self, Vector3(side * 1.52, 1.65, 0), Vector3(0.3, 3.3, 3.35), Color.WHITE).visible = false
		world.box(self, Vector3(side * 1.27, 1.65, 1.52), Vector3(0.5, 3.3, 0.3), Color.WHITE).visible = false
	# The arch module is open on both ends; close its north side with a real,
	# visible wall, creating an interior rather than a through passage.
	world.box(self, Vector3(0, 1.65, -1.52), Vector3(3.35, 3.3, 0.3), Color("8b9185"))
	var ceiling = world.box(self, Vector3(0, 3.45, 0), Vector3(3.2, 0.2, 3.2), Color.WHITE)
	ceiling.visible = false
	var kit = Node3D.new()
	kit.name = "CastleKit"
	kit.scale = Vector3.ONE * KIT_SCALE
	add_child(kit)
	var arch = add_piece(kit, "tower-square-arch", Vector3.ZERO, -PI / 2)
	# The ground-floor arch includes an overhead floor, so it must fade too;
	# hiding only the separate upper storey leaves the player obscured.
	arch_mesh = arch.find_children("*", "MeshInstance3D", true, false)[0]
	roof_parts.append(add_piece(kit, "tower-square-mid-windows", Vector3(0, 1, 0), -PI / 2))
	roof_parts.append(add_piece(kit, "tower-square-top-roof" if roofed else "tower-square-top", Vector3(0, 2, 0)))
	# Furniture leaves the centre and doorway clear.
	world.box(self, Vector3(-0.95, 0.35, -0.75), Vector3(0.7, 0.7, 0.65), Color("766044"))
	tower_sign = world.sign_text(self, Vector3(0, 3.75, 1.9), "WATCH POST", 16)

func _process(_delta: float) -> void:
	if world == null or world.player == null: return
	var offset = world.player.global_position - global_position
	var inside = absf(offset.x) < 1.4 and absf(offset.z) < 1.4
	set_faded(arch_mesh, inside)
	tower_sign.visible = not inside
	for part in roof_parts:
		for mesh in part.find_children("*", "MeshInstance3D", true, false): set_faded(mesh, inside)
