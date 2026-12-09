extends Node3D

const Generator = preload("res://src/world/generator.gd")
const DistrictSession = preload("res://src/game/session.gd")
const Dawnfire = preload("res://src/world/dawnfire.gd")
const Player = preload("res://src/player/player.gd")
const SkinnedModel = preload("res://src/player/skinned_model.gd")
const PlayerCombat = preload("res://src/combat/player_combat.gd")
const InteractionCue = preload("res://src/world/interaction_cue.gd")
const Enemy = preload("res://src/combat/enemy.gd")
const DistrictEncounters = preload("res://src/world/district_encounters.gd")
const BellWarden = preload("res://src/combat/bell_warden.gd")
const FaneSluice = preload("res://src/world/fane_sluice.gd")
const FaneArt = preload("res://src/world/fane_art.gd")
const FaneStandingStones = preload("res://src/world/fane_standing_stones.gd")
const FootbridgeArt = preload("res://src/world/footbridge_art.gd")
const DraftMule = preload("res://src/world/draft_mule.gd")
const SurfacePalette = preload("res://src/world/surface_palette.gd")
const ScenicAccents = preload("res://src/world/scenic_accents.gd")
const SettlementLayout = preload("res://src/world/settlement_layout.gd")
const CastleSites = preload("res://src/world/castle_sites.gd")
const Roadside = preload("res://src/world/roadside.gd")
const Terrain = preload("res://src/world/terrain.gd")
const DistrictLandscape = preload("res://src/world/district_landscape.gd")
const River = preload("res://src/world/river.gd")
const EvidenceProps = preload("res://src/world/evidence_props.gd")
const HushWorld = preload("res://src/world/hush_world.gd")
const MapExploration = preload("res://src/game/map_exploration.gd")
const TorchFlame = preload("res://src/world/torch_flame.gd")
const BRAZIER_LIGHT_ENERGY = 0.85
const FORT_CENTER = Vector3(150, 0, 100)
const FORT_HALF = 21.0
const WEST_WATCHTOWER = Vector3(-165, 0, 20)
const EAST_WATCHTOWER = Vector3(120, 0, -5)
static var cached_grass_material: ShaderMaterial
static var cached_landscape: RefCounted
static var cached_landscape_manifest: Dictionary = {}

class DistrictPlan extends RefCounted:
	var manifest: Dictionary
var app: Node
var session: RefCounted
var router: RefCounted
var player: CharacterBody3D
var geometry: Node3D
var environment: WorldEnvironment
var sunlight: DirectionalLight3D
var rain: CPUParticles3D
var evidence_positions: Dictionary = {}
var evidence_focus: MeshInstance3D
var placed_lantern: Node3D
var lantern_marks: Array[Node3D] = []
var brazier_fires: Array[Dictionary] = []
var cart: Node3D
var draft_mule: Node3D
var enemies: Array = []
var district_encounters: Node
var bell_warden: CharacterBody3D
var dawn_raider: CharacterBody3D
var dawn_alarm_target: Area3D
var dawn_ward_target: Area3D
var dawn_alarm_lamp: Node3D
var dawn_ward_flame: MeshInstance3D
var dawn_ember: Node3D
var dawn_ward_light: OmniLight3D
var dawn_rift: Node3D
var fane_skirmisher: CharacterBody3D
var projectiles: Array[Dictionary] = []
var bolt_target_marker: MeshInstance3D
var interaction_cue: InteractionCue
var labels: Array[Label3D] = []
var npcs: Dictionary = {}
var crossings: Dictionary = {}
var crossing_guidance: Dictionary = {}
var navigation_ready = false
var spawn_checked = false
var spawn_failed = false
var hush_staging = false
var hush_world: Node3D
var navigation_dirty = false
var navigation: NavigationRegion3D
var road_paths: Array = []
var roadside_details: Array = []
var terrain_hills: Array = []
var river_profile: Dictionary = {}
var terrain_field: Dictionary = {}
var district_attachment: RefCounted
var surface_host: Node3D
var map_exploration := MapExploration.new()
var landscape_only := false
var settlement_yards: Array = []
var settlement_houses: Array[Vector3] = []
var road_material: ShaderMaterial
var material_cache: Dictionary = {}
var inn_roofs: Array[MeshInstance3D] = []
var inn_roof_batches: Array[MultiMeshInstance3D] = []
var inn_roof_faded := false
var fort_south_walls: Array[MeshInstance3D] = []
var fort_building_roofs: Array = []
var dungeon_occluders: Array[MeshInstance3D] = []
var current_authority = ""
var delivered_grain: Node3D
var village_storehouse: Node3D
var wagon_grain: Node3D
var case_notice: Label3D
var waystone_label: Label3D
var pulse = 0.0
var npc_idle_library: AnimationLibrary

func _ready() -> void:
	geometry = Node3D.new()
	if surface_host == null: geometry.add_to_group("navigation_geometry")
	add_child(geometry)
	if surface_host == null: _environment()
	if session.has_hush():
		hush_world = HushWorld.new()
		hush_world.world = self
		geometry.add_child(hush_world)
	match session.data.space:
		"surface": _surface()
		"dungeon": _dungeon()
	if hush_world != null: hush_world.build()
	if session.data.space == "surface" and session.has_hush():
		district_encounters = DistrictEncounters.new()
		district_encounters.world = self
		add_child(district_encounters)
	evidence_focus = EvidenceProps.focus_marker(geometry)
	evidence_focus.layers = InteractionCue.SCENE_LAYER
	if surface_host != null:
		player = surface_host.player
		_update_surveyor_props()
		_update_crossings()
		return
	player = Player.new()
	player.app = app
	player.world = self
	player.session = session
	player.router = router
	add_child(player)
	_update_surveyor_props()
	if rain != null: _update_surface_weather()
	current_authority = session.data.authority
	_update_crossings()
	if session.data.space == "hush":
		# The rescue road has authored lanes and no navigation mesh consumers.
		navigation_ready = true
	else:
		_navigation()
	call_deferred("_recover_spawn")

func material(colour: Color, roughness: float = 0.92) -> StandardMaterial3D:
	var key = colour.to_html()
	if material_cache.has(key): return material_cache[key]
	var mat = StandardMaterial3D.new()
	var image = Image.create(32, 32, false, Image.FORMAT_RGB8)
	for y in 32:
		for x in 32:
			var variation = float((x * 13 + y * 7 + x * y) % 17 - 8) * 0.006
			var stripe = -0.07 if y % 16 == 0 else 0.0
			image.set_pixel(x, y, colour * (1.0 + variation + stripe))
	mat.albedo_texture = ImageTexture.create_from_image(image)
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3.ONE * 0.45
	mat.albedo_color = Color.WHITE
	mat.roughness = roughness
	material_cache[key] = mat
	return mat

func _grass_material() -> ShaderMaterial:
	# Two repeating, world-aligned maps give the meadow small grass marks and
	# broad variation without visible seams where the two terrain slabs meet.
	# Cache across scene rebuilds; generation does not touch world RNG.
	if cached_grass_material != null: return cached_grass_material
	var rng = RandomNumberGenerator.new()
	rng.seed = 82723
	var detail = Image.create(256, 256, false, Image.FORMAT_RGB8)
	var base = Color("637d58")
	for y in 256:
		for x in 256:
			var variation = rng.randf_range(-0.012, 0.012)
			detail.set_pixel(x, y, base * (1.0 + variation))
	# Short, broken strokes read as grass from above without a checkerboard.
	for tuft in 1000:
		var cx = rng.randi_range(0, 255)
		var cy = rng.randi_range(0, 255)
		var shade = rng.randf_range(0.91, 1.08)
		for blade in rng.randi_range(2, 4):
			var bx = cx + rng.randi_range(-3, 3)
			var by = cy + rng.randi_range(-3, 3)
			var lean = rng.randi_range(-1, 1)
			for segment in rng.randi_range(2, 4):
				var px = posmod(bx + int(segment * lean / 3), 256)
				var py = posmod(by + segment, 256)
				detail.set_pixel(px, py, base * shade)
	detail.generate_mipmaps()
	var detail_tex = ImageTexture.create_from_image(detail)
	# Periodic interpolated value noise keeps the low-frequency map seamless.
	var values = PackedFloat32Array()
	for i in 64: values.append(rng.randf())
	var broad = Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var ix = x / 8
			var iy = y / 8
			var fx = smoothstep(0.0, 1.0, float(x % 8) / 8.0)
			var fy = smoothstep(0.0, 1.0, float(y % 8) / 8.0)
			var a = lerpf(values[iy * 8 + ix], values[iy * 8 + (ix + 1) % 8], fx)
			var b = lerpf(values[((iy + 1) % 8) * 8 + ix], values[((iy + 1) % 8) * 8 + (ix + 1) % 8], fx)
			var value = lerpf(a, b, fy)
			broad.set_pixel(x, y, Color(value, value, value))
	broad.generate_mipmaps()
	var broad_tex = ImageTexture.create_from_image(broad)
	var shader = Shader.new()
	shader.code = """
shader_type spatial;
#include "res://src/world/district_leaf_litter.gdshaderinc"
uniform sampler2D grass_detail : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D grass_broad : repeat_enable, filter_linear_mipmap;
uniform bool district_colour = false;
varying vec4 district_tint;
varying vec3 grass_world_position;
varying vec3 grass_world_normal;
void vertex() {
	district_tint = COLOR;
	grass_world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	grass_world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}
void fragment() {
	vec2 uv_world = grass_world_position.xz;
	vec3 detail = texture(grass_detail, uv_world * 0.08).rgb;
	float broad = texture(grass_broad, uv_world * 0.008).r;
	vec3 n = normalize(grass_world_normal);
	// Directional slope contrast and a restrained higher-ground tint help
	// the overhead camera show changing height without hard contour bands.
	float slope_light = clamp(dot(n.xz, vec2(-0.55, -0.83)), -0.7, 0.7);
	float elevation = smoothstep(0.05, 3.5, grass_world_position.y);
	vec3 meadow = detail * mix(vec3(0.88, 0.92, 0.88), vec3(1.07, 1.04, 0.96), broad);
	vec3 higher_ground = meadow * vec3(1.10, 1.07, 0.94);
	vec3 grass = mix(meadow, higher_ground, elevation) * (1.0 + 0.55 * slope_light);
	ALBEDO = district_colour ? mix(grass, district_tint.rgb, district_tint.a) : grass;
	if (district_colour) {
		ALBEDO = district_leaf_litter(ALBEDO, uv_world, district_tint.a);
	}
	ROUGHNESS = 1.0;
}
"""
	var mat = ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("grass_detail", detail_tex)
	mat.set_shader_parameter("grass_broad", broad_tex)
	cached_grass_material = mat
	return mat

static func plan_district(manifest: Dictionary) -> RefCounted:
	if cached_landscape != null and cached_landscape_manifest == manifest: return cached_landscape
	var planner: Node3D = load("res://src/world/world.gd").new()
	var plan := DistrictPlan.new()
	plan.manifest = manifest
	planner.session = plan
	planner.landscape_only = true
	planner.district_attachment = DistrictLandscape.new(manifest)
	planner._prepare_surface_plan()
	cached_landscape = planner.district_attachment
	cached_landscape_manifest = manifest.duplicate(true)
	planner.free()
	return cached_landscape

func traveller_position() -> Vector3:
	return to_local(player.global_position) if surface_host != null else player.position

func exploration_area() -> String:
	return session.data.space

func exploration_cell_origin() -> PackedInt64Array:
	return PackedInt64Array([0, 0])

func box(parent: Node3D, pos: Vector3, size: Vector3, colour: Color, solid: bool = true) -> MeshInstance3D:
	var visual = MeshInstance3D.new()
	var mesh = BoxMesh.new()
	mesh.size = size
	visual.mesh = mesh
	visual.material_override = material(colour)
	visual.position = pos
	parent.add_child(visual)
	if solid:
		var body = StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		var collider = CollisionShape3D.new()
		var shape = BoxShape3D.new()
		shape.size = size
		collider.shape = shape
		body.add_child(collider)
		visual.add_child(body)
	return visual

func shift_surface_origin(shift: Vector3) -> void:
	position -= shift
	for enemy in enemies:
		if is_instance_valid(enemy):
			enemy.home -= shift
			enemy.reset_physics_interpolation()

func _surface_slab(parent: Node3D, pos: Vector3, size: Vector3, colour: Color) -> MeshInstance3D:
	# Ground, roads and some slab tops otherwise occupy the same depth. Lift
	# only the visible mesh; keep the collision at ground level so neither
	# doorway traversal nor saved player positions acquire an extra step.
	var slab = box(parent, pos, size, colour)
	slab.name = "SurfaceSlab"
	var lift = 0.08
	slab.position.y += lift
	for child in slab.get_children():
		if child is StaticBody3D:
			child.position.y -= lift
	return slab

func cylinder(parent: Node3D, pos: Vector3, bottom: float, top: float, height: float, colour: Color) -> MeshInstance3D:
	var visual = MeshInstance3D.new()
	var mesh = CylinderMesh.new()
	mesh.bottom_radius = bottom
	mesh.top_radius = top
	mesh.height = height
	mesh.radial_segments = 7
	visual.mesh = mesh
	visual.position = pos
	visual.material_override = material(colour)
	parent.add_child(visual)
	return visual

func sign_text(parent: Node3D, pos: Vector3, text: String, size: int = 36, colour: Color = Color("ece2c5")) -> Label3D:
	var label = Label3D.new()
	label.text = text
	label.position = pos
	label.font_size = size
	label.pixel_size = 0.014
	label.modulate = colour
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.outline_size = 8
	parent.add_child(label)
	labels.append(label)
	return label

func target(parent: Node3D, pos: Vector3, id: String, title: String, kind: String = "object", radius: float = 0.7) -> Area3D:
	var area = Area3D.new()
	area.position = pos
	area.collision_layer = 8
	area.collision_mask = 0
	var interaction := {"id": id, "title": title, "kind": kind}
	if surface_host != null: interaction.opening_site = true
	area.set_meta("interaction", interaction)
	var collider = CollisionShape3D.new()
	var shape = SphereShape3D.new()
	shape.radius = radius
	collider.shape = shape
	area.add_child(collider)
	parent.add_child(area)
	return area

func actor_visual(parent: Node3D, colour: Color, civilian: bool = true) -> void:
	cylinder(parent, Vector3(0, 0.78, 0), 0.28, 0.21, 0.85, colour)
	var head = MeshInstance3D.new()
	var sphere = SphereMesh.new()
	sphere.radius = 0.20
	sphere.height = 0.43
	sphere.radial_segments = 10
	sphere.rings = 5
	head.mesh = sphere
	head.position.y = 1.42
	head.material_override = material(Color("bb9c7d") if civilian else Color("b5b0a0"))
	parent.add_child(head)
	for side in [-1, 1]:
		box(parent, Vector3(side * 0.075, 1.46, 0.175), Vector3(0.035, 0.04, 0.025), Color("27332b"), false)
	for side in [-1, 1]:
		box(parent, Vector3(side * 0.13, 0.2, 0), Vector3(0.16, 0.45, 0.18), Color("3c3e36"), false)
		var arm = box(parent, Vector3(side * 0.32, 0.82, 0), Vector3(0.13, 0.65, 0.15), colour.darkened(0.1), false)
		arm.rotation.z = side * 0.1

func set_actor_colour(parent: Node3D, colour: Color) -> void:
	var body = parent.get_child(0) as MeshInstance3D
	if body != null: body.material_override = material(colour)

func _npc(role: String, colour: Color) -> void:
	var actor = Node3D.new()
	actor.position = Generator.position(session.manifest, role)
	# Public-facing roles stand outside the closed doors of their buildings.
	# Keep the manifest anchors used by deliveries and existing saves.
	if role in ["miller", "reeve", "recipient"]: actor.position.z += 3.0
	geometry.add_child(actor)
	_npc_visual(actor, role, colour)
	var role_title = {"recipient": "Storekeeper", "keeper": "Fane keeper", "officer": "Hold officer"}.get(role, role.capitalize())
	target(actor, Vector3.UP, role, "%s · %s" % [session.manifest.names[role], role_title], "npc", 0.85)
	npcs[role] = {"node": actor, "home": actor.position}

func _npc_visual(actor: Node3D, role: String, colour: Color) -> void:
	# The free Adventurers characters share the player's medium rig. Give each
	# story role a consistent silhouette without affecting targeting or movement.
	var models = {"innkeeper": "Rogue", "carter": "Ranger", "reeve": "Rogue_Hooded",
		"miller": "Barbarian", "ferryman": "Ranger", "officer": "Knight",
		"keeper": "Mage", "recipient": "Rogue"}
	var visual = Node3D.new()
	visual.name = "NpcVisual"
	visual.scale = Vector3.ONE * 0.68
	actor.add_child(visual)
	var model = load("res://assets/kaykit/%s.glb" % models[role]).instantiate()
	SkinnedModel.batch(model)
	visual.add_child(model)
	# Each role gets a soft tint while retaining the original textured outfit.
	# Overrides are duplicated per actor so shared imported materials stay intact.
	for mesh in model.find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count():
			var source = mesh.get_active_material(surface)
			if source is BaseMaterial3D:
				var tinted = source.duplicate()
				tinted.albedo_color = Color.WHITE.lerp(colour, 0.25)
				mesh.set_surface_override_material(surface, tinted)
	if npc_idle_library == null:
		npc_idle_library = AnimationLibrary.new()
		var source_scene = load("res://assets/kaykit/Rig_Medium_General.glb").instantiate()
		var idle: Animation = source_scene.get_node("AnimationPlayer").get_animation("Idle_A").duplicate(true)
		for track in range(idle.get_track_count() - 1, -1, -1):
			if not str(idle.track_get_path(track)).begins_with("Rig_Medium/Skeleton3D:"):
				idle.remove_track(track)
		idle.loop_mode = Animation.LOOP_LINEAR
		npc_idle_library.add_animation("Idle_A", idle)
		source_scene.free()
	var animation = AnimationPlayer.new()
	animation.name = "AnimationPlayer"
	model.add_child(animation)
	animation.add_animation_library("", npc_idle_library)
	animation.play("Idle_A")
	# Stable offsets avoid every villager breathing in perfect synchrony.
	animation.seek(float(absi(role.hash()) % 100) / 100.0 * npc_idle_library.get_animation("Idle_A").length, true)

func _environment() -> void:
	environment = WorldEnvironment.new()
	var env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky = Sky.new()
	if session.data.space in ["dungeon", "hush"]:
		# Keep the procedural fog backdrop. Colour ambient light and the colour
		# background let these spaces skip full sky radiance textures.
		sky.radiance_size = Sky.RADIANCE_SIZE_32
	var atmosphere = ProceduralSkyMaterial.new()
	atmosphere.sky_top_color = Color("547f91")
	atmosphere.sky_horizon_color = Color("dfc694")
	atmosphere.ground_bottom_color = Color("333f34")
	atmosphere.ground_horizon_color = Color("b6aa80")
	sky.sky_material = atmosphere
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("bac5b4")
	env.ambient_light_energy = 0.62
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = true
	env.fog_light_color = Color("a6b4a3")
	env.fog_density = 0.003
	environment.environment = env
	add_child(environment)
	sunlight = DirectionalLight3D.new()
	sunlight.rotation_degrees = Vector3(-23, -42, 0)
	sunlight.light_color = Color("ffdda1")
	sunlight.light_energy = 1.5
	sunlight.shadow_enabled = true
	sunlight.directional_shadow_max_distance = 80
	add_child(sunlight)
	if session.data.space == "dungeon":
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color("111917")
		env.ambient_light_color = Color("c5d5dc")
		env.ambient_light_energy = 0.45
		env.fog_light_color = Color("192c2d")
		env.fog_density = 0.014
		sunlight.rotation_degrees = Vector3(-55, -36, 0)
		sunlight.light_color = Color("cedfef")
		sunlight.light_energy = 0.28
		sunlight.shadow_enabled = false
	elif session.data.space == "hush":
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color("20233a")
		env.ambient_light_color = Color("c2c8f5")
		env.ambient_light_energy = 0.68
		env.fog_light_color = Color("686f99")
		env.fog_density = 0.013
		sunlight.light_color = Color("a9b6ff")
		sunlight.light_energy = 0.65
	else:
		_build_rain()

func _build_rain() -> void:
	rain = CPUParticles3D.new()
	rain.name = "LocalRain"
	rain.amount = 192
	rain.lifetime = 0.7
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(17.0, 1.2, 15.0)
	rain.direction = Vector3(0.24, -1.0, 0.03)
	rain.spread = 1.0
	rain.gravity = Vector3.ZERO
	rain.initial_velocity_min = 15.0
	rain.initial_velocity_max = 18.0
	rain.local_coords = false
	var streak = BoxMesh.new()
	streak.size = Vector3(0.026, 0.58, 0.026)
	streak.material = EvidenceProps.unlit(Color(0.68, 0.81, 0.89, 0.52))
	rain.mesh = streak
	rain.particle_flag_align_y = true
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rain.emitting = false
	rain.hide()
	add_child(rain)

func _inside_inn(p: Vector3) -> bool:
	var offset = p - SettlementLayout.house_center(session.manifest, "inn")
	return absf(offset.x) < 4.2 and offset.z > -5.0 and offset.z < 6.4 and offset.y < 3.0

func is_indoors() -> bool:
	if session.data.space == "dungeon": return true
	if player == null: return false
	var p = traveller_position()
	if _inside_inn(p): return true
	for tower in [WEST_WATCHTOWER, EAST_WATCHTOWER]:
		var offset: Vector3 = p - tower
		if absf(offset.x) < 1.4 and absf(offset.z) < 1.4 and offset.y < 3.3: return true
	for building in fort_building_roofs:
		var offset: Vector3 = p - building.center
		if absf(offset.x) < 4.2 and absf(offset.z) < 4.2 and offset.y < 3.25: return true
	return false

func _update_surface_weather() -> void:
	var minute = float(posmod(int(session.data.tick), 1440 * 90)) / 90.0
	var daylight = smoothstep(300.0, 390.0, minute) * (1.0 - smoothstep(1080.0, 1260.0, minute))
	var fog = 1.0 - smoothstep(330.0, 390.0, minute) * (1.0 - smoothstep(1170.0, 1230.0, minute))
	var raining: bool = session.weather() == "Rain"
	var overcast = float(raining) * (1.0 - fog)
	sunlight.light_energy = 0.10 + daylight * lerpf(0.7, 0.36, overcast)
	sunlight.light_color = Color("ffdda1").lerp(Color("c1d4e5"), overcast)
	sunlight.rotation_degrees.x = -10 - daylight * 48
	var env = environment.environment
	env.ambient_light_energy = 0.32 + daylight * lerpf(0.25, 0.18, overcast)
	env.ambient_light_color = Color("bac5b4").lerp(Color("a5bac8"), overcast)
	env.fog_light_color = Color("a6b4a3").lerp(Color("8da9b9"), overcast)
	env.fog_density = lerpf(lerpf(0.003, 0.006, overcast), 0.012, fog)
	var exposed = raining and not is_indoors()
	if exposed:
		rain.position = player.position + Vector3.UP * 8.0
		if not rain.emitting:
			rain.restart()
			rain.emitting = true
	elif rain.emitting:
		rain.emitting = false
	rain.visible = exposed

# Build both shores and the water from the same world-space samples used by
# the terrain. A low, softly feathered bank replaces the previous straight,
# raised box strips. The water's foam and fast streaks mark the current.
func _river_surface() -> void:
	var water_vertices = PackedVector3Array()
	var water_indices = PackedInt32Array()
	var water_uvs = PackedVector2Array()
	var bank_vertices = PackedVector3Array()
	var bank_colors = PackedColorArray()
	var bank_indices = PackedInt32Array()
	var rows: Array = river_profile.rows
	for i in rows.size():
		var z = River.Z_MIN + float(i) * River.STEP
		var edges: Vector2 = rows[i]
		var nearest_crossing = INF
		for crossing_z in river_profile.crossings: nearest_crossing = minf(nearest_crossing, absf(z - crossing_z))
		var bank_alpha = lerpf(0.6, 1.0, smoothstep(6.0, 12.0, nearest_crossing))
		water_vertices.append(Vector3(edges.x, -0.52, z))
		water_vertices.append(Vector3(edges.y, -0.52, z))
		water_uvs.append(Vector2(0.0, z))
		water_uvs.append(Vector2(1.0, z))
		for side in [-1, 1]:
			var x = edges.x if side < 0 else edges.y
			var outward = float(side)
			var variation = 0.30 * sin(z / 19.0 + float(side))
			bank_vertices.append(Vector3(x - outward * 0.70, -0.51, z))
			bank_vertices.append(Vector3(x + outward * 0.35, 0.025, z))
			bank_vertices.append(Vector3(x + outward * (2.8 + variation), 0.025, z))
			bank_colors.append(Color(0.36, 0.38, 0.30, 0.90 * bank_alpha))
			bank_colors.append(Color(0.50, 0.48, 0.36, 0.86 * bank_alpha))
			bank_colors.append(Color(0.50, 0.48, 0.36, 0.0))
	for i in range(rows.size() - 1):
		var w = i * 2
		water_indices.append_array(PackedInt32Array([w,w+1,w+2, w+1,w+3,w+2]))
		for side in 2:
			var a = i * 6 + side * 3
			var b = a + 6
			for band in 2:
				bank_indices.append_array(PackedInt32Array([a+band,b+band,a+band+1,a+band+1,b+band,b+band+1]))
	var water_arrays = []
	water_arrays.resize(Mesh.ARRAY_MAX)
	water_arrays[Mesh.ARRAY_VERTEX] = water_vertices
	var water_normals = PackedVector3Array()
	water_normals.resize(water_vertices.size())
	water_normals.fill(Vector3.UP)
	water_arrays[Mesh.ARRAY_NORMAL] = water_normals
	water_arrays[Mesh.ARRAY_TEX_UV] = water_uvs
	water_arrays[Mesh.ARRAY_INDEX] = water_indices
	var water_mesh = ArrayMesh.new()
	water_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, water_arrays)
	var water_shader = Shader.new()
	water_shader.code = """
shader_type spatial;
render_mode cull_disabled;
void fragment() {
	float flow = UV.y - TIME * 3.0;
	float ripples = sin(UV.x * 67.0 + flow * 0.43) * sin(UV.x * 133.0 - flow * 0.23);
	float streaks = smoothstep(0.6, 1.0, ripples);
	float shoreline = min(UV.x, 1.0 - UV.x);
	float foam = 1.0 - smoothstep(0.017, 0.04, shoreline + sin(flow * 1.8) * 0.007);
	ALBEDO = mix(vec3(0.14, 0.30, 0.34) + streaks * vec3(0.08, 0.12, 0.12), vec3(0.62, 0.71, 0.64), foam);
	EMISSION = vec3(0.05, 0.07, 0.07) * foam;
	ROUGHNESS = 0.76;
}
"""
	var water_material := ShaderMaterial.new()
	water_material.shader = water_shader
	var water = MeshInstance3D.new()
	water.name = "RiverWater"
	water.mesh = water_mesh
	water.material_override = water_material
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	geometry.add_child(water)
	var bank_arrays = []
	bank_arrays.resize(Mesh.ARRAY_MAX)
	bank_arrays[Mesh.ARRAY_VERTEX] = bank_vertices
	var bank_normals = PackedVector3Array()
	bank_normals.resize(bank_vertices.size())
	bank_normals.fill(Vector3.UP)
	bank_arrays[Mesh.ARRAY_NORMAL] = bank_normals
	bank_arrays[Mesh.ARRAY_COLOR] = bank_colors
	bank_arrays[Mesh.ARRAY_INDEX] = bank_indices
	var bank_mesh = ArrayMesh.new()
	bank_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, bank_arrays)
	var bank_shader = Shader.new()
	bank_shader.code = """
shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never;
void fragment() { ALBEDO = COLOR.rgb; ALPHA = COLOR.a; ROUGHNESS = 1.0; }
"""
	var bank_material = ShaderMaterial.new()
	bank_material.shader = bank_shader
	var banks = MeshInstance3D.new()
	banks.name = "RiverBanks"
	banks.mesh = bank_mesh
	banks.material_override = bank_material
	banks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	geometry.add_child(banks)
	# Follow the curves with a narrow, low lip that meets the crossing decks.
	for side in [-1, 1]:
		var faces = PackedVector3Array()
		for i in range(rows.size() - 1):
			var z0 = River.Z_MIN + float(i) * River.STEP
			var z1 = z0 + River.STEP
			var e0: Vector2 = rows[i]
			var e1: Vector2 = rows[i + 1]
			var x0 = e0.x if side < 0 else e0.y
			var x1 = e1.x if side < 0 else e1.y
			var lo0 = minf(x0 - float(side) * 0.5, x0 + float(side) * 1.5)
			var hi0 = maxf(x0 - float(side) * 0.5, x0 + float(side) * 1.5)
			var lo1 = minf(x1 - float(side) * 0.5, x1 + float(side) * 1.5)
			var hi1 = maxf(x1 - float(side) * 0.5, x1 + float(side) * 1.5)
			var a = Vector3(lo0, 0.05, z0)
			var b = Vector3(hi0, 0.05, z0)
			var c = Vector3(lo1, 0.05, z1)
			var d = Vector3(hi1, 0.05, z1)
			faces.append_array(PackedVector3Array([a,b,c,b,d,c]))
		var body = StaticBody3D.new()
		body.name = "WestBankCollision" if side < 0 else "EastBankCollision"
		body.collision_layer = 1
		body.collision_mask = 0
		var shape = CollisionShape3D.new()
		var mesh_shape = ConcavePolygonShape3D.new()
		mesh_shape.set_faces(faces)
		shape.shape = mesh_shape
		body.add_child(shape)
		# The terrain beneath already supplies navigation geometry; adding the
		# overlapping 5 cm strip to the bake would create duplicate nav edges.
		add_child(body)

func river_shore(water_position: Vector3, from_x: float) -> Vector3:
	var z = clampf(water_position.z, River.Z_MIN + 1.0, River.Z_MAX - 1.0)
	var edges = River.edges(river_profile, z)
	var x = edges.x - 3.6 if from_x < (edges.x + edges.y) / 2.0 else edges.y + 3.6
	return Vector3(x, terrain_height(x, z) + 0.1, z)

func _river_warnings() -> void:
	for z in [-136.0, -103.0, -26.0, 29.0, 119.0, 152.0]:
		var edges = River.edges(river_profile, z)
		for side in [-1, 1]:
			var x = edges.x - 1.4 if side < 0 else edges.y + 1.4
			var post = Vector3(x, terrain_height(x, z), z)
			box(geometry, post + Vector3.UP * 0.65, Vector3(0.3, 1.3, 0.3), Color("6a5040"), false)
			sign_text(geometry, post + Vector3.UP * 1.55, "STRONG CURRENT\nUse a bridge", 17, Color("ffd59b"))

# Small, nonblocking clumps make the bank less ruler-straight. They use the
# already licensed meadow grass and rock meshes, spatially batched by type.
func _river_details() -> void:
	var paths = ["res://assets/scenery/nature/Grass_2_A_Color1.gltf", "res://assets/scenery/nature/Rock_2_A_Color1.gltf"]
	var batches: Array[MultiMeshInstance3D] = []
	var transforms: Array = [[], []]
	for path in paths:
		var source = load(path).instantiate()
		var visual: MeshInstance3D = source.get_child(0)
		var batch = MultiMeshInstance3D.new()
		batch.multimesh = MultiMesh.new()
		batch.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		batch.multimesh.mesh = visual.mesh
		var muted: StandardMaterial3D = visual.mesh.surface_get_material(0).duplicate()
		muted.albedo_color = Color(0.65, 0.72, 0.61)
		batch.material_override = muted
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		batches.append(batch)
		source.free()
	var seed: String = session.manifest.seed
	for index in range(4, river_profile.rows.size() - 4):
		var z = River.Z_MIN + float(index) * River.STEP
		var near_crossing = false
		for crossing_z in river_profile.crossings:
			if absf(z - crossing_z) < 16.0: near_crossing = true; break
		if near_crossing: continue
		var edges: Vector2 = river_profile.rows[index]
		for side in [-1, 1]:
			var key = "river/bank/%d/%d" % [index, side]
			var roll = Generator.draw(seed, "scenery", key)
			if roll % 100 >= 36: continue
			var edge = edges.x if side < 0 else edges.y
			var offset = 1.2 + float((roll >> 8) % 191) / 100.0
			var x = edge + float(side) * offset
			var point = Vector2(x,z)
			var reserved = false
			for anchor in session.manifest.positions.values():
				if point.distance_to(Vector2(anchor[0], anchor[2]) / 100.0) < 12.0: reserved = true; break
			if reserved: continue
			for road in road_paths:
				var pts: PackedVector3Array = road.points
				for j in range(1, pts.size()):
					var nearest = Geometry2D.get_closest_point_to_segment(point, Vector2(pts[j-1].x,pts[j-1].z), Vector2(pts[j].x,pts[j].z))
					if point.distance_to(nearest) < float(road.width) * 0.5 + float(road.verge) + 4.0: reserved = true; break
				if reserved: break
			if reserved: continue
			var kind = 1 if (roll >> 16) % 4 == 0 else 0
			var count = 1 if kind == 1 else 2 + int((roll >> 20) % 2)
			for n in count:
				var local_roll = Generator.draw(seed, "scenery", key + "/clump", n)
				var px = x + (float(local_roll % 91) - 45.0) / 100.0
				var pz = z + (float((local_roll >> 8) % 171) - 85.0) / 100.0
				var desired_height = (0.25 + float((local_roll >> 17) % 25) / 100.0) if kind == 1 else (0.55 + float((local_roll >> 17) % 40) / 100.0)
				var scale = desired_height / maxf(0.01,batches[kind].multimesh.mesh.get_aabb().size.y)
				var angle = float((local_roll >> 22) % 360) * TAU / 360.0
				transforms[kind].append(Transform3D(Basis(Vector3.UP, angle).scaled(Vector3.ONE * scale), Vector3(px,terrain_height(px,pz),pz)))
	for kind in batches.size():
		var batch = batches[kind]
		batch.name = "RiverBankGrass" if kind == 0 else "RiverBankRocks"
		batch.multimesh.instance_count = transforms[kind].size()
		for i in transforms[kind].size(): batch.multimesh.set_instance_transform(i,transforms[kind][i])
		geometry.add_child(batch)

func _prepare_surface_plan() -> void:
	if district_attachment != null and not district_attachment.river_profile.is_empty():
		river_profile = district_attachment.river_profile
	else:
		river_profile = River.create(session.manifest)
	settlement_houses = SettlementLayout.house_centers(session.manifest)
	var stage = Generator.position(session.manifest, "cart_staging")
	var approach = Generator.position(session.manifest, "cart_approach")
	var delivery = Generator.position(session.manifest, "recipient") + Vector3(-6, 0, 3)
	for id in ["bridge", "causeway", "footbridge"]:
		var p = Generator.position(session.manifest, id)
		if not landscape_only: _build_crossing(id, p)
		# Extend the approach under each deck edge so there is no grass gap.
		_road(p + Vector3(-20, 0, 0), p + Vector3(-17, 0, 0), 2.8 if id == "footbridge" else 3.7, 0.0)
		_road(p + Vector3(17, 0, 0), p + Vector3(20, 0, 0), 2.8 if id == "footbridge" else 3.7, 0.0)
		if id == "footbridge":
			_road_between(stage, p + Vector3(-20, 0, 0), 2.8)
			_road_between(p + Vector3(20, 0, 0), delivery, 2.8)
	if district_attachment == null:
		_road_between(Generator.position(session.manifest, "footbridge") + Vector3(20, 0, 0), Generator.position(session.manifest, "fane"), 2.8)
	else:
		_road_polyline(SettlementLayout.fane_path(session.manifest), 2.8)
	# Freight roads share their exact obstacle-avoiding route with the wagon.
	_road_polyline(SettlementLayout.approach_path(session.manifest), 3.7)
	for authority in ["repair", "hold"]:
		var route = SettlementLayout.cart_path(session.manifest, authority)
		for index in range(1, route.size()):
			# The crossing itself is a physical deck, not a grass road.
			if route[index - 1].x <= -17 and route[index].x >= 17 and absf(route[index - 1].z - route[index].z) < 0.01: continue
			_road(route[index - 1], route[index], 3.7, 0.0)
	_add_settlement_frontages()
	_castle_sites()
	roadside_details = Roadside.build(self, not landscape_only)
	if district_attachment != null:
		if landscape_only: district_attachment.prepare(self)
		return
	terrain_hills = Terrain.create_hills(self)
	terrain_field = Terrain.build_field(self, terrain_hills)

func _surface() -> void:
	_prepare_surface_plan()
	if surface_host == null:
		_river_surface()
		Terrain.add_ground(geometry, terrain_field, _grass_material())
		_river_details()
	_river_warnings()

	_house(SettlementLayout.house_center(session.manifest, "inn"), Color("8f6f48"), "THE WAYFARER'S REST", true)
	_house(SettlementLayout.house_center(session.manifest, "reeve"), Color("a28f6b"), "THE REEVE", false)
	_house(SettlementLayout.house_center(session.manifest, "miller"), Color("957d58"), "MILL & PROVISIONS", false)
	var village_present = hush_world == null or session.data.hush.site == "present"
	if village_present:
		_mere_storehouse("MERE'S END · STOREHOUSE" if hush_world != null else "MERE'S END")
		delivered_grain = Node3D.new()
		geometry.add_child(delivered_grain)
		delivered_grain.position = Generator.position(session.manifest, "recipient") + Vector3(-3, 0, 3)
		for index in 3:
			cylinder(delivered_grain, Vector3(index * 0.65, 0.45, 0), 0.32, 0.24, 0.9, Color("b3a176"))
		sign_text(delivered_grain, Vector3(0.5, 1.6, 0), "WINTER GRAIN · DELIVERED", 17)
	case_notice = sign_text(geometry, Generator.position(session.manifest, "reeve") + Vector3(0, 3, 0), "", 19)
	for center: Vector3 in settlement_houses.slice(4):
		_house(center, Color("8a9271") if center.x > 0.0 else Color("8e8c69"), "", false)
	for pair in [["innkeeper", "965b40"], ["carter", "8b8650"], ["reeve", "5b6073"], ["miller", "b39a64"],
		["ferryman", "536d6b"], ["officer", "58656f"], ["keeper", "7a8a66"], ["recipient", "aa775a"]]:
		if pair[0] == "recipient" and not village_present: continue
		_npc(pair[0], Color(pair[1]))
	_object(Generator.position(session.manifest, "inn") + Vector3(2, 0.9, 0), "ledger", "The innkeeper's private account")
	_object(npcs.miller.home + Vector3(2, 0.9, 0), "tally", "Weighhouse tally")
	_object(npcs.reeve.home + Vector3(2, 0.9, 0), "order", "Inspect the reeve's dispatch")
	var stone = Generator.position(session.manifest, "stone")
	cylinder(geometry, stone + Vector3.UP, 0.6, 0.25, 2.1, Color("8e9680"))
	target(geometry, stone + Vector3.UP, "stone", "Inspect the old waystone")
	evidence_positions["stone"] = stone + Vector3.UP * 0.10
	var stone_marks = EvidenceProps.marks(geometry, stone + Vector3(0, 0.91, 0.46))
	stone_marks.rotation.x = PI / 2
	lantern_marks.append(stone_marks)
	waystone_label = sign_text(geometry, stone + Vector3(0, 2.4, 0), "◯      __________      →\nPast the river. Follow the chimneys.", 16)
	var fane := Generator.position(session.manifest, "fane")
	FaneStandingStones.build(geometry, fane, terrain_height)
	# The buried landing retains the level floor used by the entrance.
	_surface_slab(geometry, fane + Vector3(0, -0.15, -1), Vector3(9, 0.3, 10), Color("838b76")).hide()
	target(geometry, fane + Vector3(0, 1.2, -3), "descend", "Enter the Sunken Fane", "portal", 2.1)
	_fire(fane + Vector3(4, 1, -2))
	var inn := Generator.position(session.manifest, "inn")
	_fire(inn + Vector3(-3, 1.2, -5))
	if session.data.has("dawn_quest"): _build_dawn_opening()
	if district_attachment != null:
		ScenicAccents.inn(geometry, inn)
	_cart()
	if surface_host == null:
		_tree_field()
		_grass_field()
	var patrols := [["surface/watch", Vector3(44, 0.1, 49), "skirmisher", ""]]
	if not session.has_hush():
		patrols.append(["surface/guardian", Vector3(84, 0.1, 62), "charger", "surface_guardian"])
	for patrol in patrols:
		var post: Vector3 = patrol[1]
		if surface_host != null: post.y = terrain_height(post.x, post.z) + 0.1
		_enemy(patrol[0], post, patrol[2], true, patrol[3])
	if district_attachment == null:
		for i in 14:
			var p = Vector3(-205 + i * 33, -2, -195 - (i % 3) * 12)
			cylinder(geometry, p + Vector3.UP * 14, 24, 0, 30 + (i % 4) * 8, Color("647363"))
	var west_guide := Vector3(-68, 0, -24) + Generator.position(session.manifest, "inn") - Vector3(-106, 0, -35)
	_signpost(west_guide, "MILL · SOUTH\nREEVE'S OFFICE · NORTH")
	var milestone = Vector3(94, 0, -25)
	if surface_host != null: milestone.y = terrain_height(milestone.x, milestone.z)
	_signpost(milestone, "◯                         →\nMere's End", true)
	target(geometry, milestone + Vector3(0, 1.65, 0), "blank_sign", "Inspect the blank road sign", "object", 0.85)

func _build_dawn_opening() -> void:
	var alarm := _dawn_ground("dawn_alarm")
	cylinder(geometry, alarm + Vector3.UP * 0.42, 0.2, 0.16, 0.84, Color("6b5643"))
	dawn_alarm_lamp = EvidenceProps.lantern(geometry, alarm + Vector3.UP * 0.84)
	dawn_alarm_target = target(geometry, alarm + Vector3.UP * 1.1, "dawn_alarm", "Sound the alarm")
	sign_text(geometry, alarm + Vector3.UP * 1.95, "ALARM", 20)

	var ward := _dawn_ground("dawn_ward")
	cylinder(geometry, ward + Vector3.UP * 0.42, 0.30, 0.21, 0.84, Color("685964"))
	cylinder(geometry, ward + Vector3.UP * 0.9, 0.26, 0.5, 0.22, Color("826557"))
	dawn_ward_target = target(geometry, ward + Vector3.UP * 1.1, "dawn_ward", "Light the inn ward")
	sign_text(geometry, ward + Vector3.UP * 1.92, "INN WARD", 20)
	dawn_ember = Dawnfire.new()
	dawn_ember.position = ward + Vector3.UP * 1.18
	dawn_ember.scale = Vector3.ONE * 0.37
	geometry.add_child(dawn_ember)
	var phase := float(brazier_fires.size()) * 1.73
	dawn_ward_flame = TorchFlame.create(ward + Vector3.UP * 1.02, phase)
	geometry.add_child(dawn_ward_flame)
	dawn_ward_light = OmniLight3D.new()
	dawn_ward_light.position = ward + Vector3.UP * 1.38
	dawn_ward_light.light_color = Color("ffc075")
	dawn_ward_light.omni_range = 10.0
	geometry.add_child(dawn_ward_light)
	brazier_fires.append({"flame": dawn_ward_flame, "light": dawn_ward_light, "phase": phase})

	dawn_rift = Node3D.new()
	dawn_rift.name = "InnYardRift"
	dawn_rift.position = _dawn_ground(DistrictSession.DAWN_RAIDER) + Vector3.BACK * 2.6
	geometry.add_child(dawn_rift)
	var violet := EvidenceProps.unlit(Color("865fb3"))
	for index in 3:
		var shard := box(dawn_rift, Vector3((index - 1) * 0.43, 1.1, 0), Vector3(0.2, 2.0, 0.16),
			Color("865fb3"), false)
		shard.rotation.z = deg_to_rad(-21.0 if index == 1 else 17.0)
		shard.material_override = violet
	refresh_dawn_opening()

func _dawn_ground(id: String) -> Vector3:
	var point := DistrictSession.dawn_opening_position(session.manifest, id)
	point.y = terrain_height(point.x, point.z)
	return point

func refresh_dawn_opening() -> void:
	if dawn_alarm_target == null: return
	var active: bool = session.data.dawn_quest
	var protected_inn: bool = session.data.hush.site == "taken"
	var defeated: bool = session.data.kills.has(DistrictSession.DAWN_RAIDER)
	dawn_alarm_target.collision_layer = 0 if active else 8
	dawn_alarm_lamp.visible = not active
	dawn_ward_target.collision_layer = 8 if active and defeated and not protected_inn else 0
	dawn_ward_flame.visible = protected_inn
	dawn_ember.visible = active and not protected_inn
	dawn_ward_light.visible = protected_inn
	dawn_rift.visible = active and not protected_inn
	if active and not defeated and not is_instance_valid(dawn_raider):
		var point := _dawn_ground(DistrictSession.DAWN_RAIDER) + Vector3.UP * 0.1
		dawn_raider = _enemy(DistrictSession.DAWN_RAIDER, point, "skirmisher", false, "dawn_raider")
		dawn_raider.hp = mini(dawn_raider.hp, 28)

func _mere_storehouse(title: String) -> void:
	var previous := geometry.get_child_count()
	_house(SettlementLayout.house_center(session.manifest, "recipient"), Color("a49068"), title, false)
	if surface_host != null: village_storehouse = geometry.get_child(previous)

func _build_crossing(id: String, position: Vector3) -> void:
	var crossing = Node3D.new()
	crossing.name = id.capitalize().replace(" ", "")
	crossing.position = position
	geometry.add_child(crossing)
	var foot = id == "footbridge"
	var damaged = id == "bridge" and session.manifest.profile == 0
	var width = 3.2 if foot else 6.5
	var stone = Color("8b8165")
	var wood = Color("795b42")
	var dark_wood = Color("4e4031")
	var closed = Node3D.new()
	var repaired = Node3D.new()
	if damaged:
		# Each bank has a stone abutment and barricade. Repair lays timber
		# over the visible gap and flush with the original deck.
		crossing.add_child(closed)
		closed.name = "GapBarricades"
		crossing.add_child(repaired)
		repaired.name = "RepairTimbers"
		for side in [-1, 1]:
			_crossing_deck(crossing, side * 9.6, 14.8, width, stone, Color("7d7a66"), 1.0)
			var board = box(closed, Vector3(side * 2.4, 0.57, 0), Vector3(0.24, 1.15, width - 0.16), dark_wood)
			box(board, Vector3(0, 0.30, 0), Vector3(0.31, 0.23, width), Color("d49b59"), false)
		_crossing_deck(repaired, 0, 4.42, width, wood, dark_wood, 1.0)
		_crossing_planks(repaired, -2.1, 2.1, width)
	elif foot:
		var deck := _crossing_deck(crossing, 0, 34, width, wood, dark_wood, 0.62)
		if not FootbridgeArt.dress(crossing, deck, 34):
			_crossing_planks(crossing, -16.6, 16.6, width)
		closed.free()
		repaired.free()
	else:
		_crossing_deck(crossing, 0, 34, width, stone, Color("7d7a66"), 1.0)
		# High stone jambs and an open headroom frame distinguish the hold's
		# toll gate. Only the drop gate occupies the wagon opening.
		for side in [-1, 1]:
			box(crossing, Vector3(0, 2.35, side * 3.36), Vector3(1.45, 4.7, 0.7), Color("666d66"))
			box(crossing, Vector3(0, 4.75, side * 3.36), Vector3(1.65, 0.36, 0.9), stone, false)
		box(crossing, Vector3(0, 4.62, 0), Vector3(1.18, 0.58, 7.2), dark_wood)
		crossing.add_child(closed)
		closed.name = "DropGate"
		for upright in range(-4, 5):
			box(closed, Vector3(0, 1.76, upright * 0.70), Vector3(0.26, 3.5, 0.21), dark_wood, false)
		for y in [0.75, 2.25, 3.35]:
			box(closed, Vector3(0, y, 0), Vector3(0.31, 0.22, width - 0.25), wood, false)
		var gate_stop = box(closed, Vector3(0, 1.75, 0), Vector3(0.28, 3.5, width - 0.18), wood)
		gate_stop.mesh = null
		repaired.free()
	var signs: Array[Label3D] = []
	var targets: Array[Area3D] = []
	for side in [-1, 1]:
		var post = Vector3(side * 18.5, 0, -width / 2.0 - 0.8)
		box(crossing, post + Vector3.UP * 0.83, Vector3(0.27, 1.65, 0.27), dark_wood, false)
		var label = sign_text(crossing, post + Vector3.UP * 1.93, "FOOTBRIDGE\n" + ("Sunken Fane beyond" if side < 0 else "Foot traffic only") if foot else "", 18)
		signs.append(label)
		if not foot:
			var action = "repair" if damaged else ("gate" if side < 0 else "gate_east")
			var title = "Repair the damaged span" if damaged else "Inspect the hold gate"
			targets.append(target(crossing, Vector3(side * 18, 1, 0), action, title))
	if not foot:
		crossings[id] = closed
		crossing_guidance[id] = {"signs": signs, "targets": targets, "repair": repaired if damaged else null}

func _crossing_deck(parent: Node3D, center: float, length: float, width: float, deck_colour: Color, rail_colour: Color, rail_height: float) -> MeshInstance3D:
	var deck := _surface_slab(parent, Vector3(center, -0.15, 0), Vector3(length, 0.3, width), deck_colour)
	for side in [-1, 1]:
		box(parent, Vector3(center, 0.14 + rail_height / 2.0, side * width / 2.0), Vector3(length, rail_height, 0.25), rail_colour)
	return deck

func _crossing_planks(parent: Node3D, start: float, end: float, width: float) -> void:
	# A single mesh carries the crosswise plank joints at the overhead distance.
	var tool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for segment in range(ceili((end - start) / 0.55) + 1):
		var x = lerpf(start, end, float(segment) / ceili((end - start) / 0.55))
		var a = Vector3(x - 0.028, 0.085, -width / 2.0)
		var b = Vector3(x + 0.028, 0.085, -width / 2.0)
		var c = Vector3(x - 0.028, 0.085, width / 2.0)
		var d = Vector3(x + 0.028, 0.085, width / 2.0)
		for vertex in [a, b, c, b, d, c]:
			tool.set_normal(Vector3.UP)
			tool.add_vertex(vertex)
	var joints = MeshInstance3D.new()
	joints.mesh = tool.commit()
	joints.material_override = material(Color("524038"))
	joints.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(joints)


# Keep the story roads and wagon routes clear of these defensive sites.
func _castle_reserved(point: Vector2, margin: float = 0.0) -> bool:
	if absf(point.x - FORT_CENTER.x) < FORT_HALF + margin and absf(point.y - FORT_CENTER.z) < FORT_HALF + margin: return true
	for tower in [WEST_WATCHTOWER, EAST_WATCHTOWER]:
		if absf(point.x - tower.x) < 3.5 + margin and point.y > tower.z - 3.5 - margin and point.y < tower.z + 8.0 + margin: return true
	return false

func _castle_sites() -> void:
	# New foot roads connect to established routes without changing the wagon.
	var footbridge = Generator.position(session.manifest, "footbridge")
	_road_polyline([footbridge + Vector3(20, 0, 0), Vector3(35, 0, 105), Vector3(85, 0, 145), Vector3(150, 0, 145), Vector3(150, 0, 121), Vector3(150, 0, 94)], 4.0)
	_road_between(Vector3(-165, 0, 21.8), Generator.position(session.manifest, "cart_staging"), 3.0)
	_road_between(Vector3(120, 0, -3.2), Generator.position(session.manifest, "recipient") + Vector3(-6, 0, 3), 3.0)
	_settlement_yard(FORT_CENTER + Vector3(0, 0, 3), 501, 15.0, 11.0, "fort_yard")
	_road_polyline([Vector3(150, 0, 103), Vector3(138, 0, 103), Vector3(138, 0, 93)], 2.5)
	_road_polyline([Vector3(150, 0, 103), Vector3(162, 0, 103), Vector3(162, 0, 93)], 2.5)
	if landscape_only: return
	CastleSites.build_watchtower(self, WEST_WATCHTOWER, true)
	CastleSites.build_watchtower(self, EAST_WATCHTOWER, false)
	_fort()
	for entry in [[Vector3(37, 0, 105), "FORT · SOUTHEAST\nWESTERN ROAD · BACK"],
		[Vector3(-163, 0, 26), "WEST WATCHTOWER\nINN · EAST"],
		[Vector3(122, 0, 1), "EAST WATCHTOWER\nMERE'S END · NORTH"]]:
		var point: Vector3 = entry[0]
		if surface_host != null: point.y = terrain_height(point.x, point.z)
		_signpost(point, entry[1])

func _fort() -> void:
	var root = Node3D.new()
	root.name = "Fort"
	root.add_to_group("fort_site")
	root.position = FORT_CENTER
	geometry.add_child(root)
	var kit = Node3D.new()
	kit.name = "CastleWalls"
	kit.scale = Vector3.ONE * 3.5
	root.add_child(kit)
	# Shorten the end modules where the corner towers meet the walls. The
	# original full tiles occupied the same space as the tower meshes.
	for i in 12:
		var end_piece = i == 0 or i == 11
		var along = (-5.25 if i == 0 else 5.25) if end_piece else -5.5 + float(i)
		for side in [[Vector3(along, 0, -6), -PI / 2], [Vector3(-6, 0, along), 0.0], [Vector3(6, 0, along), PI]]:
			var wall = CastleSites.add_piece(kit, "wall", side[0], side[1])
			CastleSites.lift_ground_vertices(wall)
			if end_piece: wall.scale.z = 0.5
		# The two gatehouse towers occupy the next tile on either side of the
		# open gate. Do not put a full wall tile inside each tower as well.
		if i not in [4, 5, 6, 7]:
			var south: Node3D = CastleSites.add_piece(kit, "wall", Vector3(along, 0, 6), PI / 2)
			CastleSites.lift_ground_vertices(south)
			if end_piece: south.scale.z = 0.5
			for mesh in south.find_children("*", "MeshInstance3D", true, false): fort_south_walls.append(mesh)
	for x in [-6, 6]:
		for z in [-6, 6]:
			var base = CastleSites.add_piece(kit, "tower-square-mid-windows", Vector3(x, 0, z), -PI / 2)
			CastleSites.lift_ground_vertices(base)
			CastleSites.add_piece(kit, "tower-square-top", Vector3(x, 1.01, z))
	# A pair of gatehouse towers frames the seven-metre opening without an
	# overhead collider. Hide their meshes with the south wall when inside.
	for x in [-1.5, 1.5]:
		for level in 2:
			var post = CastleSites.add_piece(kit, "tower-square-mid-windows", Vector3(x, level * 1.01, 6), -PI / 2)
			if level == 0: CastleSites.lift_ground_vertices(post)
			for mesh in post.find_children("*", "MeshInstance3D", true, false): fort_south_walls.append(mesh)
		var top = CastleSites.add_piece(kit, "tower-square-top-roof" if x < 0 else "tower-square-top", Vector3(x, 2.02, 6))
		for mesh in top.find_children("*", "MeshInstance3D", true, false): fort_south_walls.append(mesh)
	# Thin collision walls retain the open gateway even when south visuals hide.
	for x in [-21.0, 21.0]:
		box(root, Vector3(x, 2, 0), Vector3(1.1, 4, 42), Color.WHITE).visible = false
	box(root, Vector3(0, 2, -21), Vector3(42, 4, 1.1), Color.WHITE).visible = false
	for side in [-1, 1]:
		box(root, Vector3(side * 12.25, 2, 21), Vector3(17.5, 4, 1.1), Color.WHITE).visible = false
	# The central watchhouse is enterable; its roof hides automatically.
	CastleSites.build_watchtower(self, FORT_CENTER + Vector3(0, 0, -8), true)
	_fort_building(FORT_CENTER + Vector3(-12, 0, -12), "BARRACKS", false)
	_fort_building(FORT_CENTER + Vector3(12, 0, -12), "STORES", true)
	sign_text(root, Vector3(0, 5, 22), "RIVER MARCH FORT", 26)
	# Supplies make the open yard read as a working military site. Their simple
	# colliders sit outside the principal north-south route.
	for i in 3:
		box(root, Vector3(-16 + i * 1.4, 0.65, 9), Vector3(1.1, 1.3, 1.1), Color("74664c"))
	for i in 3:
		box(root, Vector3(12 + i * 1.4, 0.65, 9), Vector3(1.1, 1.3, 1.1), Color("74664c"))

# Larger, enterable garrison buildings complement the stone perimeter. Both
# use the existing town kit scale, collision and individual roof visibility.
func _fort_building(center: Vector3, title: String, wood: bool) -> void:
	var root = Node3D.new()
	root.name = "Fort" + title.capitalize()
	root.position = center
	root.add_to_group("fort_building")
	geometry.add_child(root)
	_surface_slab(root, Vector3(0, -0.125, 0), Vector3(9, 0.25, 9), Color("594934"))
	for side in [-1, 1]:
		box(root, Vector3(side * 4.35, 1.5, 0), Vector3(0.3, 3, 9), Color.WHITE).visible = false
		box(root, Vector3(side * 2.55, 1.5, 4.35), Vector3(3.9, 3, 0.3), Color.WHITE).visible = false
	box(root, Vector3(0, 1.5, -4.35), Vector3(9, 3, 0.3), Color.WHITE).visible = false
	var ceiling = box(root, Vector3(0, 4.3, 0), Vector3(9, 0.3, 9), Color.WHITE)
	ceiling.visible = false
	var kit = Node3D.new()
	kit.scale = Vector3.ONE * 3.0
	root.add_child(kit)
	var wall = "wall-wood" if wood else "wall"
	var window = wall + "-window-shutters"
	for col in 3:
		var x = float(col) - 1.0
		_town_piece(kit, wall + "-doorway-square" if col == 1 else window, Vector3(x, 0, 1), -PI / 2)
		_town_piece(kit, wall, Vector3(x, 0, -1), PI / 2)
	for row in 3:
		var z = float(row) - 1.0
		_town_piece(kit, window if row == 1 else wall, Vector3(1, 0, z), 0)
		_town_piece(kit, wall, Vector3(-1, 0, z), PI)
	var meshes: Array[MeshInstance3D] = []
	var high = Generator.draw(session.manifest.seed, "scenery", "fort_roofs") % 2 == 0
	for col in 3:
		for row in 3:
			var grid = Vector3(float(col) - 1.0, 0, float(row) - 1.0)
			_town_piece(kit, "planks", grid)
			var roof = _town_piece(kit, "roof-high-gable" if high == wood else "roof-gable", grid + Vector3.UP, -PI / 2, true)
			for mesh in roof.find_children("*", "MeshInstance3D", true, false): meshes.append(mesh)
	fort_building_roofs.append({"center": center, "meshes": meshes})
	# Leave a direct route from the entrance to the rear of each room.
	for side in [-1, 1]:
		for i in 2:
			var size = Vector3(1.5, 0.5, 2.1) if not wood else Vector3(1.2, 1.0, 1.2)
			box(root, Vector3(side * 2.7, size.y / 2.0, -2.4 + i * 3.0), size, Color("705d42"))
	sign_text(root, Vector3(0, 3.0, 4.8), title, 22)

func _triangle_outside_buildings(a: Vector3, b: Vector3, c: Vector3) -> bool:
	# Fast rejection before precise clipping, including nearby houses.
	var min_x = minf(a.x, minf(b.x, c.x))
	var max_x = maxf(a.x, maxf(b.x, c.x))
	var min_z = minf(a.z, minf(b.z, c.z))
	var max_z = maxf(a.z, maxf(b.z, c.z))
	for house in settlement_houses:
		if max_x > house.x - 5.99 and min_x < house.x + 5.99 and max_z > house.z - 6.99 and min_z < house.z + 6.99:
			return false
	return true

func _clip_settlement_mesh(vertices: PackedVector3Array, colours: PackedColorArray, indices: PackedInt32Array) -> Array:
	# Subtract building rectangles from the actual triangles instead of
	# discarding whole triangles: the latter leaves visible triangular gaps
	# in the road and yard by corners. Preserve interpolated verge opacity.
	var out_vertices = PackedVector3Array()
	var out_colours = PackedColorArray()
	var out_normals = PackedVector3Array()
	var out_indices = PackedInt32Array()
	for index in range(0, indices.size(), 3):
		var a = vertices[indices[index]]
		var b = vertices[indices[index + 1]]
		var c = vertices[indices[index + 2]]
		var ca = colours[indices[index]]
		var cb = colours[indices[index + 1]]
		var cc = colours[indices[index + 2]]
		var pa = Vector2(a.x, a.z)
		var pb = Vector2(b.x, b.z)
		var pc = Vector2(c.x, c.z)
		var denominator = (pb - pa).cross(pc - pa)
		if absf(denominator) < 0.000001: continue
		var polygons: Array = [PackedVector2Array([pa, pb, pc])]
		if not _triangle_outside_buildings(a, b, c):
			for house in settlement_houses:
				var rectangle = PackedVector2Array([
					Vector2(house.x - 5.99, house.z - 6.99), Vector2(house.x + 5.99, house.z - 6.99),
					Vector2(house.x + 5.99, house.z + 6.99), Vector2(house.x - 5.99, house.z + 6.99)])
				var remaining: Array = []
				for polygon in polygons:
					remaining.append_array(Geometry2D.clip_polygons(polygon, rectangle))
				polygons = remaining
				if polygons.is_empty(): break
		for polygon in polygons:
			if polygon.size() < 3: continue
			var triangles = Geometry2D.triangulate_polygon(polygon)
			var offset = out_vertices.size()
			for point in polygon:
				var weight_b = (point - pa).cross(pc - pa) / denominator
				var weight_c = (pb - pa).cross(point - pa) / denominator
				var weight_a = 1.0 - weight_b - weight_c
				out_vertices.append(Vector3(point.x, a.y, point.y))
				out_normals.append(Vector3.UP)
				out_colours.append(ca * weight_a + cb * weight_b + cc * weight_c)
			for n in triangles: out_indices.append(offset + n)
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = out_vertices
	arrays[Mesh.ARRAY_NORMAL] = out_normals
	arrays[Mesh.ARRAY_COLOR] = out_colours
	arrays[Mesh.ARRAY_INDEX] = out_indices
	return arrays

func _road_polyline(points: Array, width: float) -> void:
	for i in range(1, points.size()):
		# The shared layout already bends around reserved building footprints.
		# Do not add a second curve which could cross the reserved space.
		_road(points[i - 1], points[i], width, 0.0)

func _road_between(a: Vector3, b: Vector3, width: float) -> void:
	_road_polyline(SettlementLayout.cart_route(session.manifest, a, b), width)

func _nearest_road_point(from: Vector3, houses: Array) -> Vector3:
	var best = from
	var best_distance = INF
	for path in road_paths:
		var points: PackedVector3Array = path.points
		for point in points:
			var reserved = false
			for house in houses:
				if absf(point.x - house.x) < 8.2 and absf(point.z - house.z) < 9.2:
					reserved = true
					break
			if reserved: continue
			var distance = from.distance_squared_to(point)
			if distance < best_distance:
				best_distance = distance
				best = point
	return best

func _add_settlement_frontages() -> void:
	var houses = settlement_houses
	# Shared greens around the established wagon and delivery junctions link
	# nearby lots without moving any saved quest or character anchors.
	_settlement_yard(Generator.position(session.manifest, "cart_staging"), 100, 10.0, 6.5, "common")
	_settlement_yard(Generator.position(session.manifest, "recipient") + Vector3(-6, 0, 3), 101, 9.0, 5.5, "common")
	for index in houses.size():
		var house: Vector3 = houses[index]
		# All houses face south (+Z). Preserve their footprints and put a small
		# worn yard immediately beyond each existing door.
		var front = house + Vector3.BACK * SettlementLayout.HOUSE_HALF.y
		var depth := SettlementLayout.frontage_depth(front, houses)
		var yard = front + Vector3.BACK * depth
		var connection = _nearest_road_point(yard, houses)
		_settlement_yard(yard, index)
		_road(front, yard, 2.5, 0.0, "frontage")
		if yard.distance_to(connection) > 0.1:
			var clearance := SettlementLayout.FRONTAGE_CLEARANCE if depth < SettlementLayout.FRONTAGE_DEPTH else SettlementLayout.CART_CLEARANCE
			_road_polyline(SettlementLayout.cart_route(session.manifest, yard, connection, clearance), 2.5)

func _settlement_yard(center: Vector3, index: int, base_x: float = 6.6, base_z: float = 3.2, yard_class: String = "frontage") -> void:
	# Irregular feathered patches suggest worn village greens rather than
	# painting a perfect circular disk over the whole settlement.
	var radius_x = base_x + float(Generator.draw(session.manifest.seed, "scenery", "yard_width", index) % 9) * 0.1
	var radius_z = base_z + float(Generator.draw(session.manifest.seed, "scenery", "yard_depth", index) % 7) * 0.1
	var count = 20
	var vertices = PackedVector3Array()
	var normals = PackedVector3Array()
	var colours = PackedColorArray()
	var indices = PackedInt32Array()
	var tint = Color("897b60")
	for ring in 3:
		var factor = [0.0, 0.64, 1.0][ring]
		for i in count:
			var angle = TAU * float(i) / count
			var r = 1.0 + 0.10 * sin(float(i) * 2.2 + float(index)) + 0.07 * sin(float(i) * 0.8 - float(index) * 2.0)
			vertices.append(Vector3(center.x + cos(angle) * radius_x * factor * r, 0.034, center.z + sin(angle) * radius_z * factor * r))
			normals.append(Vector3.UP)
			var color = tint
			color.a = [0.72, 0.62, 0.0][ring]
			colours.append(color)
	for ring in 2:
		for i in count:
			var next = (i + 1) % count
			var a = ring * count + i
			var b = ring * count + next
			var c = (ring + 1) * count + i
			var d = (ring + 1) * count + next
			indices.append_array([a, c, b, b, c, d])
	var arrays = _clip_settlement_mesh(vertices, colours, indices)
	if arrays[Mesh.ARRAY_INDEX].is_empty(): return
	settlement_yards.append({"center": center, "radius_x": radius_x * 1.2, "radius_z": radius_z * 1.2, "class": yard_class})
	if landscape_only: return
	var mesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var visual = MeshInstance3D.new()
	visual.name = "SettlementYard"
	visual.add_to_group("settlement_yards")
	visual.mesh = mesh
	visual.material_override = SurfacePalette.inn_yard(road_material) \
		if district_attachment != null and index == 0 else road_material
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	geometry.add_child(visual)

func _road_joint(center: Vector3, width: float) -> Array:
	# Rounded joins fill wedges at routing turns. Return geometry so each
	# road keeps its joins in a single draw call.
	var count = 16
	var vertices = PackedVector3Array()
	var colours = PackedColorArray()
	var indices = PackedInt32Array()
	for ring in 3:
		var radius = [0.0, width * 0.5, width * 0.5 + 1.0][ring]
		for i in count:
			var angle = TAU * float(i) / count
			vertices.append(Vector3(center.x + cos(angle) * radius, 0.035, center.z + sin(angle) * radius))
			var color = Color("897b60")
			color.a = [1.0, 0.72, 0.0][ring]
			colours.append(color)
	for ring in 2:
		for i in count:
			var next = (i + 1) % count
			var a = ring * count + i
			var b = ring * count + next
			var c = (ring + 1) * count + i
			var d = (ring + 1) * count + next
			indices.append_array([a, c, b, b, c, d])
	return [vertices, colours, indices]

func _road(a: Vector3, b: Vector3, width: float, bend_limit: float = 1.3, road_class: String = "road") -> void:
	var distance = Vector2(b.x - a.x, b.z - a.z).length()
	if distance < 0.01: return
	var dir = Vector3(b.x - a.x, 0, b.z - a.z).normalized()
	var side = Vector3(-dir.z, 0, dir.x)
	var count = maxi(2, ceili(distance / 1.5))
	# Use the endpoints and world seed for stable variation, not generation
	# order or stateful RNG. Freight paths pass a smaller bend limit so the
	# unchanged wagon path remains within the 3.7m road's visible core.
	var key = "%0.2f,%0.2f:%0.2f,%0.2f" % [a.x, a.z, b.x, b.z]
	var phase = float(Generator.draw(session.manifest.seed, "scenery", "road/" + key) % 360) * PI / 180.0
	var points = PackedVector3Array()
	var vertices = PackedVector3Array()
	var normals = PackedVector3Array()
	var colours = PackedColorArray()
	var indices = PackedInt32Array()
	var verge = 1.0
	var dirt = Color("897b60")
	for i in count + 1:
		var t = float(i) / count
		var bend = bend_limit * sin(PI * t) * sin(2.0 * PI * t + phase)
		var point = a.lerp(b, t) + side * bend
		point.y = 0.035
		points.append(Vector3(point.x, 0, point.z))
		# Two transparent shoulders blend organically with the grass; each
		# station also varies its edges and colour subtly along the route.
		var rough = sin(float(i) * 2.1 + phase) * 0.13 + sin(float(i) * 0.73 - phase) * 0.1
		var half_width = width * 0.5 + rough
		var positions = [-half_width - verge, -half_width, -half_width * 0.68, 0.0, half_width * 0.68, half_width, half_width + verge]
		var alphas = [0.0, 0.72, 0.96, 1.0, 0.96, 0.72, 0.0]
		var shade = 0.97 + 0.04 * sin(float(i) * 1.67 + phase)
		for j in positions.size():
			vertices.append(point + side * positions[j])
			normals.append(Vector3.UP)
			var colour = dirt * shade
			colour.a = alphas[j]
			colours.append(colour)
	for i in count:
		for j in 6:
			var n = i * 7 + j
			indices.append_array([n, n + 7, n + 1, n + 1, n + 7, n + 8])
	for end in [a, b]:
		var joint = _road_joint(end, width)
		var base = vertices.size()
		vertices.append_array(joint[0])
		colours.append_array(joint[1])
		for n in joint[2]: indices.append(base + n)
	road_paths.append({"points": points, "width": width, "verge": verge, "class": road_class})
	if landscape_only: return
	var arrays = _clip_settlement_mesh(vertices, colours, indices)
	if arrays[Mesh.ARRAY_INDEX].is_empty(): return
	var mesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if road_material == null:
		var shader = Shader.new()
		shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;
uniform sampler2D road_noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D road_detail : source_color, repeat_enable, filter_linear_mipmap;
varying vec2 road_world;
void vertex() {
	road_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}
void fragment() {
	float variation = texture(road_noise, road_world * 0.035).r;
	float detail = texture(road_detail, road_world * 0.12).r;
	ALBEDO = COLOR.rgb * mix(0.97, 1.03, variation) * (0.92 + 0.48 * detail);
	ALPHA = COLOR.a * mix(0.95, 1.0, variation * (1.0 - COLOR.a) + COLOR.a);
	ROUGHNESS = 1.0;
}
"""
		road_material = ShaderMaterial.new()
		road_material.shader = shader
		road_material.set_shader_parameter("road_noise", _grass_material().get_shader_parameter("grass_broad"))
		road_material.set_shader_parameter("road_detail", _grass_material().get_shader_parameter("grass_detail"))
	var visual = MeshInstance3D.new()
	visual.name = "RoadSurface"
	visual.add_to_group("settlement_roads")
	visual.mesh = mesh
	visual.material_override = road_material
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	geometry.add_child(visual)

# Kenney pieces use a common 3 m grid; the pack's texture is shared.
# Material copies are cached across houses so modular construction does not
# create hundreds of duplicate materials on Android.
var _town_materials: Dictionary = {}

func _town_piece(parent: Node3D, model: String, pos: Vector3, rotation: float = 0.0, roof: bool = false) -> Node3D:
	var piece: Node3D = load("res://assets/scenery/kenney-town/%s.glb" % model).instantiate()
	piece.position = pos
	piece.rotation.y = rotation
	parent.add_child(piece)
	for mesh in piece.find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count():
			var source = mesh.get_active_material(surface)
			if source is BaseMaterial3D:
				var tint = Color("829077") if roof else Color("baaa8c")
				var key = "%s:%s:%s" % [model, surface, tint.to_html()]
				if not _town_materials.has(key):
					var material = source.duplicate()
					material.albedo_color *= tint
					material.roughness = 0.95
					material.metallic = 0.0
					_town_materials[key] = material
				mesh.set_surface_override_material(surface, _town_materials[key])
		if roof and parent.get_parent().is_in_group("enterable_inn"):
			inn_roofs.append(mesh)
	return piece

func _batch_town_pieces(kit: Node3D, visuals: Array[Node], label: String) -> Array[MultiMeshInstance3D]:
	var groups := {}
	for visual: MeshInstance3D in visuals:
		if visual.mesh.get_surface_count() != 1: continue
		var key := [visual.mesh, visual.get_active_material(0)]
		if not groups.has(key): groups[key] = []
		groups[key].append(visual)
	var batches: Array[MultiMeshInstance3D] = []
	for group: Array in groups.values():
		if group.size() < 2: continue
		var first: MeshInstance3D = group[0]
		var instances := MultiMesh.new()
		instances.transform_format = MultiMesh.TRANSFORM_3D
		instances.mesh = first.mesh
		instances.instance_count = group.size()
		for index in group.size():
			var visual: MeshInstance3D = group[index]
			var relative := visual.transform
			var ancestor := visual.get_parent_node_3d()
			while ancestor != kit:
				relative = ancestor.transform * relative
				ancestor = ancestor.get_parent_node_3d()
			instances.set_instance_transform(index, relative)
			visual.set_meta("town_batch", true)
			visual.hide()
		var batch := MultiMeshInstance3D.new()
		batch.name = label + str(batches.size())
		batch.transform = kit.transform
		batch.material_override = first.get_active_material(0)
		batch.cast_shadow = first.cast_shadow
		batch.multimesh = instances
		kit.get_parent_node_3d().add_child(batch)
		batches.append(batch)
	return batches

func _update_inn_roof(inside: bool) -> void:
	if inn_roof_faded == inside: return
	inn_roof_faded = inside
	for batch in inn_roof_batches:
		batch.visible = not inside
	for roof in inn_roofs:
		CastleSites.set_faded(roof, inside, CastleSites.ROOF_CUTAWAY_OPACITY)
		if roof.has_meta("town_batch"): roof.visible = inside

func _house(pos: Vector3, _colour: Color, title: String, enterable: bool) -> void:
	var root = Node3D.new()
	root.name = "TownBuilding"
	root.add_to_group("town_buildings")
	if enterable: root.add_to_group("enterable_inn")
	root.position = pos
	geometry.add_child(root)
	# Keep the established 12×14 m settlement and wagon reservations as a
	# conservative envelope. This protects active routes saved by older builds.
	# The visible building is 9×12 m, aligned with the old south frontage.
	const FRONT = 6.7
	const BACK = -5.3
	const HALF_WIDTH = 4.5
	const WALL = 0.3
	_surface_slab(root, Vector3(0, -0.125, 0.7), Vector3(9, 0.25, 12), Color("594934"))
	for side in [-1, 1]:
		box(root, Vector3(side * (HALF_WIDTH - WALL / 2), 1.5, 0.7), Vector3(WALL, 3, 12), Color.WHITE).visible = false
	box(root, Vector3(0, 1.5, BACK + WALL / 2), Vector3(9, 3, WALL), Color.WHITE).visible = false
	for side in [-1, 1]:
		# The opening is 1.2 m wide, sufficient for the 0.66 m capsule.
		box(root, Vector3(side * 2.55, 1.5, FRONT - WALL / 2), Vector3(3.9, 3, WALL), Color.WHITE).visible = false
	if not enterable:
		box(root, Vector3(0, 1.5, FRONT - WALL / 2), Vector3(1.2, 3, WALL), Color.WHITE).visible = false
	var ceiling = box(root, Vector3(0, 4.3, 0.7), Vector3(9, 0.3, 12), Color.WHITE)
	ceiling.visible = false
	var kit = Node3D.new()
	kit.name = "KenneyTownKit"
	kit.position.z = 0.7
	kit.scale = Vector3.ONE * 3.0
	root.add_child(kit)
	# Important roles have fixed designs. Other homes vary deterministically with
	# their position rather than consuming the world-generation random stream.
	var wood = title == "MILL & PROVISIONS" or title.begins_with("MERE'S END") or (title.is_empty() and int(abs(pos.x)) % 2 == 0)
	var high_roof = title == "THE REEVE" or (title.is_empty() and int(abs(pos.x)) % 3 == 0)
	var wall = "wall-wood" if wood else "wall"
	var window = wall + "-window-shutters"
	var doorway = wall + ("-doorway-square" if enterable else "-door")
	for col in 3:
		var x = float(col) - 1.0
		_town_piece(kit, doorway if col == 1 else window, Vector3(x, 0, 1.5), -PI / 2)
		_town_piece(kit, wall, Vector3(x, 0, -1.5), PI / 2)
	for row in 4:
		var z = float(row) - 1.5
		_town_piece(kit, window if row in [1, 2] else wall, Vector3(1, 0, z), 0)
		_town_piece(kit, wall, Vector3(-1, 0, z), PI)
	_batch_town_pieces(kit, kit.find_children("*", "MeshInstance3D", true, false), "TownWalls")
	var roof_visuals: Array[Node] = []
	var floor_visuals: Array[Node] = []
	for col in 3:
		for row in 4:
			var grid = Vector3(float(col) - 1.0, 0, float(row) - 1.5)
			if enterable:
				var planks := _town_piece(kit, "planks", grid)
				if district_attachment != null:
					SurfacePalette.apply_inn_floor(planks)
				floor_visuals.append_array(planks.find_children("*", "MeshInstance3D", true, false))
			var roof := _town_piece(kit, "roof-high-gable" if high_roof else "roof-gable", grid + Vector3.UP, -PI / 2, true)
			roof_visuals.append_array(roof.find_children("*", "MeshInstance3D", true, false))
	var roof_batches := _batch_town_pieces(kit, roof_visuals, "TownRoof")
	if enterable:
		inn_roof_batches = roof_batches
		_batch_town_pieces(kit, floor_visuals, "InnFloor")
	_town_piece(kit, "chimney", Vector3(1.1, 1.25, -1.4), 0, true)
	if enterable:
		for index in 3:
			box(root, Vector3(-2.6, 0.8, -2.3 + index * 2.5), Vector3(2.0, 0.3, 1.3), Color("634b37"))
			for side in [-1, 1]: box(root, Vector3(-2.6, 0.3, -2.3 + index * 2.5 + side * 0.9), Vector3(2.1, 0.5, 0.4), Color("70553b"))
		_fire(pos + Vector3(3.6, 1.5, -3))
	if enterable or title.begins_with("MERE'S END"):
		var mount := Node3D.new()
		mount.name = "InnSign" if enterable else "StorehousePlaque"
		mount.position = Vector3(0, 2.36, FRONT + 0.42) if enterable else Vector3(0, 2.70, FRONT + 0.06)
		root.add_child(mount)
		var oak := Color("5e4531")
		var iron := Color("474039")
		if enterable:
			for side in [-1.0, 1.0]:
				box(mount, Vector3(1.26 * side, 0.58, -0.19), Vector3(0.09, 0.09, 0.56), iron, false)
				box(mount, Vector3(1.26 * side, 0.43, 0), Vector3(0.06, 0.31, 0.06), iron, false)
		box(mount, Vector3.ZERO, Vector3(3.64, 0.58, 0.14), oak, false)
		var plaque := sign_text(mount, Vector3(0, 0, 0.076), title, 23, Color("f1d8a5"))
		plaque.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		plaque.pixel_size = 0.010
		plaque.outline_size = 1

func _signpost(pos: Vector3, text: String, magical: bool = false) -> void:
	box(geometry, pos + Vector3(0, 1, 0), Vector3(0.18, 2, 0.18), Color("62533c"))
	box(geometry, pos + Vector3(0, 1.8, 0), Vector3(2.8, 0.75, 0.15), Color("796344"))
	sign_text(geometry, pos + Vector3(0, 2.5, 0), text, 20, Color("c4c197") if magical else Color("ece2c5"))

func _hide_ceiling(visual: MeshInstance3D) -> void:
	visual.add_to_group("fane_ceiling")
	# Keep the real collider for movement and combat, but do not draw a roof
	# over the overhead camera's view of the dungeon.
	visual.visible = false

func _dungeon_occluder(visual: MeshInstance3D) -> MeshInstance3D:
	visual.add_to_group("dungeon_occluder")
	dungeon_occluders.append(visual)
	return visual

func _update_dungeon_occlusion() -> void:
	if player == null or not is_instance_valid(player.camera): return
	var camera_position: Vector3 = player.camera.global_position
	var player_position: Vector3 = player.global_position
	var view_right: Vector3 = player.camera.global_basis.x
	for visual in dungeon_occluders:
		if not is_instance_valid(visual): continue
		var occludes = false
		if visual.visible:
			# Inspect the actual visual, not just its collider: pillars and
			# lintels may not have collision, and several walls can overlap the
			# player's silhouette from the overhead viewpoint. A small grid
			# catches the head, body and edges of the character.
			var inverse = visual.global_transform.affine_inverse()
			var start: Vector3 = inverse * camera_position
			var bounds: AABB = visual.get_aabb()
			for x in [-0.45, 0.0, 0.45]:
				for y in [0.25, 1.0, 1.7]:
					var silhouette_point := player_position + view_right * float(x) + Vector3.UP * float(y)
					if bounds.intersects_segment(start, inverse * silhouette_point):
						occludes = true
						break
				if occludes: break
		CastleSites.set_faded(visual, occludes)

func _object(pos: Vector3, id: String, title: String) -> void:
	box(geometry, pos - Vector3(0, 0.35, 0), Vector3(1.2, 0.75, 0.8), Color("685840"))
	var prop = EvidenceProps.build(geometry, pos + Vector3.UP * 0.04, id)
	if id == "lantern":
		placed_lantern = prop
		var light = OmniLight3D.new()
		light.name = "PedestalLight"
		light.position.y = 0.46
		light.light_color = EvidenceProps.LANTERN_LIGHT
		light.omni_range = 5.0
		light.light_energy = 1.0
		prop.add_child(light)
	if id == "mechanism":
		lantern_marks.append(EvidenceProps.marks(prop, Vector3.UP * 0.70))
	evidence_positions[id] = Vector3(pos.x, 0.10, pos.z)
	target(geometry, pos + Vector3.UP * 0.25, id, title, "evidence", 0.65)

func show_interaction_focus(target: Dictionary) -> void:
	var area: Area3D = target.get("focus_area")
	var use_evidence_ring := evidence_positions.has(target.get("id", ""))
	if not is_instance_valid(area) or use_evidence_ring:
		if interaction_cue != null: interaction_cue.hide()
		return
	if interaction_cue == null:
		interaction_cue = InteractionCue.new()
		add_child(interaction_cue)
	var actor: bool = target.get("kind") == "npc" or str(target.get("id", "")).begins_with("hush_person/")
	interaction_cue.point_at(area, actor)


func show_evidence_focus(id: String) -> void:
	evidence_focus.visible = evidence_positions.has(id)
	if evidence_focus.visible:
		evidence_focus.position = evidence_positions[id]

func _update_surveyor_props() -> void:
	var has_lantern: bool = session.data.lantern
	if placed_lantern != null: placed_lantern.visible = not has_lantern
	for mark in lantern_marks:
		mark.visible = has_lantern

func _fire(pos: Vector3) -> void:
	var stand_height = pos.y - 0.13
	cylinder(geometry, Vector3(pos.x, stand_height / 2.0, pos.z), 0.19, 0.12, stand_height, Color("615748"))
	cylinder(geometry, pos, 0.28, 0.52, 0.26, Color("785739"))
	var embers = cylinder(geometry, pos + Vector3.UP * 0.14, 0.40, 0.42, 0.045, Color("bb451d"))
	embers.material_override = EvidenceProps.unlit(Color("bb451d"))
	embers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var phase := float(brazier_fires.size()) * 1.73
	var flame := TorchFlame.create(pos + Vector3.UP * 0.15, phase)
	geometry.add_child(flame)
	var light = OmniLight3D.new()
	light.name = "BrazierLight"
	light.position = pos + Vector3.UP * 0.65
	light.light_color = Color("ffc075")
	light.omni_range = 10
	light.light_energy = BRAZIER_LIGHT_ENERGY
	geometry.add_child(light)
	brazier_fires.append({"flame": flame, "light": light, "phase": phase})

func _update_brazier_fires() -> void:
	if brazier_fires.is_empty(): return
	var motion := clampf(float(app.settings.get("bob", 1.0)), 0.0, 1.0)
	for fire in brazier_fires:
		TorchFlame.update(fire.flame, pulse, motion)
		var phase: float = fire.phase
		var flicker := 0.05 * sin(pulse * 6.4 + phase) + 0.025 * sin(pulse * 11.1 + phase * 1.7)
		fire.light.light_energy = BRAZIER_LIGHT_ENERGY + motion * flicker

func terrain_height(x: float, z: float) -> float:
	if surface_host != null:
		var point := position + Vector3(x, 0.0, z)
		return surface_host.terrain.height_at(point.x, point.z)
	return Terrain.height(terrain_field, x, z)

func _tree_field() -> void:
	# Each asset is batched into a single MultiMesh rather than instantiating a
	# scene per tree. Placement stays deterministic and retains the original
	# clearance around quest locations and the river crossings.
	var paths = [
		"res://assets/scenery/nature/Tree_1_C_Color1.gltf",
		"res://assets/scenery/nature/Tree_4_A_Color1.gltf",
		"res://assets/scenery/nature/Tree_Bare_1_C_Color1.gltf",
		"res://assets/scenery/nature/Rock_2_A_Color1.gltf",
		"res://assets/scenery/nature/Bush_1_A_Color1.gltf",
	]
	var batches: Array[MultiMeshInstance3D] = []
	var transforms: Array = [[], [], [], [], []]
	for path in paths:
		var source = load(path).instantiate()
		var visual: MeshInstance3D = source.get_child(0)
		var batch = MultiMeshInstance3D.new()
		batch.multimesh = MultiMesh.new()
		batch.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		batch.multimesh.mesh = visual.mesh
		var muted: StandardMaterial3D = visual.mesh.surface_get_material(0).duplicate()
		muted.albedo_color = Color(0.65, 0.72, 0.61)
		batch.material_override = muted
		batches.append(batch)
		source.free()
	for index in 210:
		var x = int(Generator.draw(session.manifest.seed, "terrain", "tree", index * 2) % 420) - 210
		var z = int(Generator.draw(session.manifest.seed, "terrain", "tree", index * 2 + 1) % 330) - 165
		var river_edges = River.edges(river_profile, float(z))
		if float(x) > river_edges.x - 10.0 and float(x) < river_edges.y + 10.0: continue
		var reserved = false
		for anchor in session.manifest.positions.values():
			if Vector2(x - anchor[0] / 100.0, z - anchor[2] / 100.0).length() < 18: reserved = true
		if _castle_reserved(Vector2(x, z), 5.0): reserved = true
		# Keep tree canopies and clustered props away from rendered roads.
		for road in road_paths:
			var pts: PackedVector3Array = road.points
			for j in range(1, pts.size()):
				var closest = Geometry2D.get_closest_point_to_segment(Vector2(x, z), Vector2(pts[j - 1].x, pts[j - 1].z), Vector2(pts[j].x, pts[j].z))
				if Vector2(x, z).distance_to(closest) < road.width * 0.5 + road.verge + 4.0: reserved = true; break
			if reserved: break
		if reserved: continue
		var selector = int(Generator.draw(session.manifest.seed, "scenery", "tree_kind", index) % 10)
		var kind = 2 if selector == 0 else (0 if selector < 5 else 1)
		var height = 5.5 + float(index % 5) * 0.7
		var scale = height / batches[kind].multimesh.mesh.get_aabb().size.y
		var angle = float(Generator.draw(session.manifest.seed, "scenery", "tree_rotation", index) % 360) * PI / 180.0
		transforms[kind].append(Transform3D(Basis(Vector3.UP, angle).scaled(Vector3.ONE * scale), Vector3(x, terrain_height(x, z), z)))
		# Smaller accents stay clustered by trees rather than obstructing routes.
		if index % 4 == 0:
			var prop_kind = 3 if index % 8 == 0 else 4
			var prop_height = 0.45 if prop_kind == 3 else 0.65
			var prop_scale = prop_height / batches[prop_kind].multimesh.mesh.get_aabb().size.y
			transforms[prop_kind].append(Transform3D(Basis(Vector3.UP, angle).scaled(Vector3.ONE * prop_scale), Vector3(x + 2.4, terrain_height(x + 2.4, z + 1.8), z + 1.8)))
	for index in paths.size():
		var batch = batches[index]
		batch.multimesh.instance_count = transforms[index].size()
		for i in transforms[index].size(): batch.multimesh.set_instance_transform(i, transforms[index][i])
		geometry.add_child(batch)

func _grass_reserved_regions() -> Dictionary:
	# The road renderer registers its actual sampled curves. Use those same
	# segments, including their soft verges, rather than approximating the
	# routes separately as straight lines.
	var inn = Generator.position(session.manifest, "inn")
	var recipient = Generator.position(session.manifest, "recipient")
	var road_cells: Dictionary = {}
	for road in road_paths:
		var points: PackedVector3Array = road.points
		var radius: float = road.width * 0.5 + road.verge + 0.5
		for i in range(points.size() - 1):
			var a = Vector2(points[i].x, points[i].z)
			var b = Vector2(points[i + 1].x, points[i + 1].z)
			var min_x = minf(a.x, b.x) - radius
			var max_x = maxf(a.x, b.x) + radius
			var min_z = minf(a.y, b.y) - radius
			var max_z = maxf(a.y, b.y) + radius
			var segment = [a, b, radius, min_x, max_x, min_z, max_z]
			# Index expanded segment bounds into 32 m cells so the thousands of
			# grass candidates only visit nearby road segments.
			for x in range(floori(min_x / 32.0), floori(max_x / 32.0) + 1):
				for z in range(floori(min_z / 32.0), floori(max_z / 32.0) + 1):
					var cell = Vector2i(x, z)
					if not road_cells.has(cell): road_cells[cell] = []
					road_cells[cell].append(segment)
	var houses: Array = [inn + Vector3(0, 0, -8), Generator.position(session.manifest, "reeve") + Vector3(0, 0, -5), Generator.position(session.manifest, "miller") + Vector3(0, 0, -6), recipient + Vector3(0, 0, -6)]
	# The Fane entrance also has a raised paved footprint.
	houses.append(Generator.position(session.manifest, "fane") + Vector3(0, 0, -1))
	for i in 4: houses.append(Vector3(94 + i * 11, 0, -68 - (i % 2) * 10))
	for i in 3: houses.append(Vector3(-141 - i * 12, 0, -63 - i * 4))
	return {"road_cells": road_cells, "houses": houses, "yards": settlement_yards}

func _grass_point_allowed(point: Vector2, reserved: Dictionary) -> bool:
	# Ground ends at the riverbanks; avoid floating tufts over water or crossings.
	var river_edges = River.edges(river_profile, point.y)
	if point.x > river_edges.x - 2.5 and point.x < river_edges.y + 2.5: return false
	if _castle_reserved(point, 1.0): return false
	for center in reserved.houses:
		if absf(point.x - center.x) < 7.0 and absf(point.y - center.z) < 8.0: return false
	for yard in reserved.yards:
		var center: Vector3 = yard.center
		var dx = (point.x - center.x) / yard.radius_x
		var dz = (point.y - center.z) / yard.radius_z
		if dx * dx + dz * dz < 1.0: return false
	var cell = Vector2i(floori(point.x / 32.0), floori(point.y / 32.0))
	for road in reserved.road_cells.get(cell, []):
		if point.x < road[3] or point.x > road[4] or point.y < road[5] or point.y > road[6]: continue
		if point.distance_squared_to(Geometry2D.get_closest_point_to_segment(point, road[0], road[1])) < road[2] * road[2]: return false
	for anchor in session.manifest.positions.values():
		if point.distance_squared_to(Vector2(anchor[0], anchor[2]) / 100.0) < 9.0: return false
	return true

func _grass_field() -> void:
	# Small, opaque KayKit tufts in spatial batches: a whole-world MultiMesh
	# cannot cull its individual instances. Placement is derived from the
	# existing seed and is cosmetic; it does not change the saved manifest.
	var mesh_assets: Array[Mesh] = []
	var materials: Array[Material] = []
	for file in ["Grass_1_A_Color1.gltf", "Grass_2_A_Color1.gltf"]:
		var source = load("res://assets/scenery/nature/" + file).instantiate()
		var visual: MeshInstance3D = source.get_child(0)
		mesh_assets.append(visual.mesh)
		var tinted: StandardMaterial3D = visual.mesh.surface_get_material(0).duplicate()
		tinted.albedo_color = Color(0.65, 0.72, 0.61)
		materials.append(tinted)
		source.free()
	var reserved = _grass_reserved_regions()
	var chunks: Dictionary = {}
	for gz in 72:
		for gx in 86:
			var ordinal = gz * 86 + gx
			var random = Generator.draw(session.manifest.seed, "scenery", "grass", ordinal)
			if random % 100 >= 48: continue
			var x = -212.5 + gx * 5.0 + float((random >> 8) % 351) / 100.0 - 1.75
			var z = -177.5 + gz * 5.0 + float((random >> 17) % 351) / 100.0 - 1.75
			var point = Vector2(x, z)
			if not _grass_point_allowed(point, reserved): continue
			var chunk = Vector2i(floori(x / 32.0), floori(z / 32.0))
			var kind = (random >> 27) % 2
			var key = Vector3i(chunk.x, kind, chunk.y)
			if not chunks.has(key): chunks[key] = []
			var angle = float((random >> 4) % 360) * PI / 180.0
			var scale = 0.38 + float((random >> 12) % 24) / 100.0
			var local = Vector3(x - chunk.x * 32.0, terrain_height(x, z), z - chunk.y * 32.0)
			chunks[key].append(Transform3D(Basis(Vector3.UP, angle).scaled(Vector3.ONE * scale), local))
	var foliage = Node3D.new()
	foliage.name = "GrassFoliage"
	geometry.add_child(foliage)
	for key in chunks:
		var batch = MultiMeshInstance3D.new()
		batch.name = "GrassChunk"
		batch.position = Vector3(key.x * 32.0, 0, key.z * 32.0)
		batch.multimesh = MultiMesh.new()
		batch.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		batch.multimesh.mesh = mesh_assets[key.y]
		batch.multimesh.instance_count = chunks[key].size()
		for i in chunks[key].size(): batch.multimesh.set_instance_transform(i, chunks[key][i])
		batch.material_override = materials[key.y]
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		batch.visibility_range_end = 80.0
		batch.visibility_range_end_margin = 12.0
		foliage.add_child(batch)

func _initial_cart_yaw(point: Vector3) -> float:
	var status: String = session.data.cart.status
	var route: Array[Vector3] = session._approach_path() if status in ["staging", "approaching"] else session.cart_path()
	var tangent := Vector3.FORWARD
	var nearest := INF
	for index in range(1, route.size()):
		var a := route[index - 1]
		var b := route[index]
		var distance := Geometry3D.get_closest_point_to_segment(point, a, b).distance_squared_to(point)
		if distance < nearest:
			nearest = distance
			tangent = b - a
	if status == "returning":
		tangent = -tangent
	return atan2(tangent.x, tangent.z)


func _cart() -> void:
	cart = Node3D.new()
	cart.position = session.cart_position()
	cart.rotation.y = _initial_cart_yaw(cart.position)
	add_child(cart)
	# The wagon is 1.95 m wide including wheels, leaving room on the
	# 3.7 m road and the 6.5 m freight crossing. Its long shafts are included
	# in the visual, but do not change the existing interaction or path logic.
	var wagon = load("res://assets/scenery/props/Prop_Wagon.gltf").instantiate()
	wagon.position.z = 1.14
	cart.add_child(wagon)
	draft_mule = DraftMule.new()
	cart.add_child(draft_mule)
	wagon_grain = Node3D.new()
	wagon_grain.name = "GrainCargo"
	cart.add_child(wagon_grain)
	var bag_scene = load("res://assets/scenery/props/Grain_Bag.glb")
	for pos in [Vector3(0, 0.84, -0.4), Vector3(0, 0.84, -1.0), Vector3(0, 0.84, -1.6)]:
		var bag = bag_scene.instantiate()
		bag.position = pos
		bag.scale = Vector3.ONE * 4.5
		wagon_grain.add_child(bag)
	target(cart, Vector3(0, 1.2, 0), "cart", "The grain wagon", "cart", 1.6)
	# A few small, non-blocking objects add life to the inn yard without
	# changing passage, target areas, or the seeded route.
	var inn = Generator.position(session.manifest, "inn")
	_yard_prop("Barrel.gltf", inn + Vector3(-5.2, 0, 2.5), 0.8, 0.25)
	_yard_prop("Crate_Wooden.gltf", inn + Vector3(-4.1, 0.04, 2.7), 0.8, -0.1)

func _yard_prop(file: String, pos: Vector3, scale_factor: float, angle: float) -> void:
	var prop = load("res://assets/scenery/props/" + file).instantiate()
	prop.position = pos
	prop.rotation.y = angle
	prop.scale = Vector3.ONE * scale_factor
	geometry.add_child(prop)

func _fane_wall(position: Vector3, size: Vector3, tint: Color) -> void:
	var wall := _dungeon_occluder(box(geometry, position, size, tint))
	FaneArt.dress_wall(wall, size, tint)


func _fane_floor(position: Vector3) -> void:
	var floor := box(geometry, position, Vector3(14, 0.6, 14), Color("637568"))
	FaneArt.dress_room(floor, Color("9ba998"))


func _dungeon() -> void:
	var branch_side = 1 if session.manifest.rooms[-1].x > 0 else -1
	for index in 5:
		var z = -index * 18.0
		_fane_floor(Vector3(0, -0.3, z))
		for side in [-1, 1]:
			if index == 2 and side == branch_side:
				for end in [-1, 1]:
					_fane_wall(Vector3(side * 7, 2.1, z + end * 4.7), Vector3(0.8, 4.2, 4.6), Color("9baea8"))
			else:
				_fane_wall(Vector3(side * 7, 2.1, z), Vector3(0.8, 4.2, 14), Color("9baea8"))
		_hide_ceiling(box(geometry, Vector3(0, 4.3, z), Vector3(15, 0.6, 15), Color("44584e")))
		for side in [-1, 1]:
			for end in [-1, 1]:
				_fane_wall(Vector3(side * 4.6, 2.1, z + end * 7), Vector3(4.6, 4.2, 0.8), Color("96aca3"))
		if index < 4:
			box(geometry, Vector3(0, -0.3, z - 9), Vector3(4.4, 0.6, 5), Color("798980"))
			for end in [-2.0, 2.0]:
				var sill = box(geometry, Vector3(0, 0.02, z - 9 + end), Vector3(3.8, 0.04, 0.35), Color("96a397"), false)
				sill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for side in [-1, 1]:
				_fane_wall(Vector3(side * 2.3, 2.1, z - 9), Vector3(0.5, 4.2, 5), Color("8d9f97"))
			_hide_ceiling(box(geometry, Vector3(0, 4.3, z - 9), Vector3(5, 0.6, 5), Color("44584e")))
		_fire(Vector3(-5.7, 1.2, z - 4))
		for x in [-4, 4]:
			var column := _dungeon_occluder(cylinder(geometry, Vector3(x, 1.8, z + 1.5), 0.45, 0.38, 3.6, Color("89947a")))
			FaneArt.dress_column(column, Color("a5b3a5"))
	_fane_floor(Vector3(branch_side * 18, -0.3, -36))
	_dungeon_occluder(FaneArt.threshold(geometry, Vector3(0, 0, -6.96)))
	FaneArt.inlay(geometry, Vector3(0, 0.022, -8.35), Vector2(3.65, 2.5))
	FaneArt.props(geometry)
	ScenicAccents.fane(geometry)
	FaneArt.threshold_light(geometry, Vector3(0, 2.2, -7.2))
	_hide_ceiling(box(geometry, Vector3(branch_side * 18, 4.3, -36), Vector3(14, 0.6, 14), Color("44584e")))
	for side in [-1, 1]:
		_fane_wall(Vector3(branch_side * 18, 2.1, -36 + side * 7), Vector3(14, 4.2, 0.8), Color("9baea8"))
	_fane_wall(Vector3(branch_side * 25, 2.1, -36), Vector3(0.8, 4.2, 14), Color("9baea8"))
	box(geometry, Vector3(branch_side * 11, -0.3, -36), Vector3(9, 0.6, 4), Color("637568"))
	_dungeon_occluder(box(geometry, Vector3(branch_side * 7, 3.6, -36), Vector3(0.9, 0.4, 3.5), Color("567060"), false))
	target(geometry, Vector3(0, 1.2, 5), "ascend", "Return to the marsh", "portal", 1.5)
	var plaque = Vector3(-3.3, 1.95, -5.5)
	box(geometry, plaque - Vector3(0, 0.26, 0.57), Vector3(4.9, 1.25, 0.12), Color("3f514b"), false)
	sign_text(geometry, plaque, "SURVEYOR'S LANTERN\nSECOND CHAMBER · NORTH", 28)
	_object(Vector3(0, 1, -18), "lantern", "The surveyor's lantern")
	_object(Vector3(-branch_side * 3, 1, -36), "mechanism", "Inspect the surveyor's pedestal")
	var door = _dungeon_occluder(box(geometry, Vector3(0, 1.7, session.FANE_ARCHIVE_GATE_Z),
		Vector3(4.5, 3.5, 0.7), Color("496a58")))
	crossings["archive"] = door
	_object(Vector3(0, 1, -74), "register", "Read the stone charter register")
	var return_stone = Vector3(branch_side * 19, 1.1, -36)
	cylinder(geometry, return_stone, 0.67, 0.42, 2.0, Color("687d71"))
	var return_marks = EvidenceProps.marks(geometry, return_stone + Vector3(0, -0.04, 0.55))
	return_marks.rotation.x = PI / 2
	lantern_marks.append(return_marks)
	evidence_positions["shortcut"] = Vector3(return_stone.x, 0.10, return_stone.z)
	target(geometry, return_stone, "shortcut", "The return waystone", "portal", 1.0)
	sign_text(geometry, Vector3(0, 2.8, -17), "A LIGHT FOR FORGOTTEN ROADS", 23)
	if not session.data.has("dawn_quest") or FaneSluice.drained(session.data):
		_spawn_fane_skirmisher()
	if FaneSluice.applies(session.data):
		_bell_warden_arena()
	else:
		_enemy("fane/guardian", Vector3(0, 0.1, -56), "charger", true, "fane_guardian")

func _spawn_fane_skirmisher() -> void:
	if is_instance_valid(fane_skirmisher) or session.data.kills.has("fane/skirmisher"): return
	fane_skirmisher = _enemy("fane/skirmisher", Vector3(1, 0.1, -29), "skirmisher")

func _bell_warden_arena() -> void:
	var preparation := BellWarden.PREPARATION
	box(geometry, preparation - Vector3.UP * 0.68, Vector3(1.35, 0.64, 0.80), Color("576e62"), false)
	sign_text(geometry, preparation + Vector3.UP * 0.78, "WARDEN APPROACH · REST", 20)
	target(geometry, preparation, "hush_fane_prep", "Rest and set a checkpoint")
	if session.data.hush.fane_trial.warden_defeated: return
	bell_warden = BellWarden.new()
	bell_warden.world = self
	bell_warden.position = BellWarden.HOME
	bell_warden.defeated.connect(app.on_bell_warden_defeated)
	add_child(bell_warden)
	enemies.append(bell_warden)

func _navigation() -> void:
	navigation = NavigationRegion3D.new()
	navigation.navigation_mesh = NavigationMesh.new()
	var mesh: NavigationMesh = navigation.navigation_mesh
	mesh.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_WITH_CHILDREN
	mesh.geometry_source_group_name = "navigation_geometry"
	mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	mesh.cell_size = 0.5
	mesh.cell_height = 0.25
	mesh.agent_radius = 0.5
	mesh.agent_height = 1.75
	mesh.agent_max_climb = 0.25
	add_child(navigation)
	navigation.bake_finished.connect(func(): navigation_ready = true)
	navigation.bake_navigation_mesh(true)

func _enemy(id: String, pos: Vector3, kind: String, regional_patrol: bool = true, visual_variant: String = "") -> CharacterBody3D:
	if session.data.kills.has(id): return null
	var regional: bool = regional_patrol and session.data.space == "surface" and session.has_hush()
	var enemy = DistrictEncounters.Patrol.new() if regional else Enemy.new()
	if regional: enemy.nocturnal = id.begins_with("night/")
	enemy.world = self
	enemy.id = id
	enemy.kind = kind
	enemy.visual_variant = visual_variant
	enemy.position = pos
	add_child(enemy)
	if surface_host != null:
		enemy.home = enemy.global_position
		surface_host.enemies.append(enemy)
		enemy.tree_entered.connect(func():
			if is_instance_valid(surface_host): surface_host.enemies.append(enemy))
		enemy.tree_exiting.connect(func():
			if is_instance_valid(surface_host): surface_host.enemies.erase(enemy))
	enemies.append(enemy)
	return enemy

func _update_crossings() -> void:
	for id in crossings:
		var barrier = crossings[id]
		var open: bool
		var state: String
		if id == "archive":
			open = session.data.mechanism and (not FaneSluice.applies(session.data) or FaneSluice.drained(session.data))
			state = str(open)
		else:
			open = session.data.authority == "local" if id == "bridge" and session.manifest.profile == 0 else session.data.authority == "hold"
			state = str(session.data.authority)
		if barrier.get_meta("state", "") == state: continue
		barrier.set_meta("state", state)
		var changed = barrier.get_meta("open", not open) != open
		barrier.set_meta("open", open)
		if id == "archive":
			barrier.visible = not open
			for child in barrier.get_children():
				if child is StaticBody3D: child.collision_layer = 0 if open else 1
		else:
			_set_crossing_piece(barrier, not open)
			var guidance: Dictionary = crossing_guidance[id]
			if guidance.repair != null: _set_crossing_piece(guidance.repair, open)
			for index in guidance.signs.size():
				guidance.signs[index].text = _crossing_sign(guidance.repair != null, open, index == 0)
				guidance.targets[index].collision_layer = 0 if open else 8
		if changed and navigation != null: navigation_dirty = true

func _set_crossing_piece(piece: Node3D, active: bool) -> void:
	piece.visible = active
	for body in piece.find_children("*", "StaticBody3D", true, false):
		body.collision_layer = 1 if active else 0

func _crossing_sign(damaged: bool, open: bool, west: bool) -> String:
	if damaged:
		if open: return "REPAIRED SPAN\nOpen to wagons"
		if session.data.authority == "hold": return "DAMAGED SPAN\nOpen hold crossing north"
		return "DAMAGED SPAN\n" + ("See the miller for timber" if west else "Footbridge south")
	if open: return "HOLD CROSSING\nOpen to wagons"
	if session.data.authority == "local": return "HOLD GATE CLOSED\nRepaired span south"
	return "HOLD GATE CLOSED\n" + ("Passes from the hold officer" if west else "Footbridge south")

func hold_gate_directions(east: bool) -> String:
	if session.data.authority == "local": return "The hold gate stayed closed. Use the repaired stone span farther south."
	if east: return "The officer issues wagon passes on the west bank. Follow this bank south to the footbridge."
	return "Speak to the hold officer on this bank, beside the northern causeway, for a wagon pass. The footbridge is south."

func focused() -> Dictionary:
	if player == null: return {}
	var hosted: bool = app.has_method("_hosted") and app._hosted()
	var gold: Dictionary = player.death_gold_focus("death_gold" if hosted else "cache")
	if not gold.is_empty(): return gold
	var origin: Vector3 = player.action_origin()
	var forward: Vector3 = player.facing_direction()
	var shape = SphereShape3D.new()
	shape.radius = 3.8
	var query = PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, origin)
	query.collision_mask = 8
	query.collide_with_bodies = false
	query.collide_with_areas = true
	var best_area: Area3D
	var best_distance = 3.8
	for hit in get_world_3d().direct_space_state.intersect_shape(query, 64):
		var target: Area3D = hit.collider
		if not target.has_meta("interaction") or not is_ancestor_of(target): continue
		var interaction: Dictionary = target.get_meta("interaction")
		if interaction.id == "lantern" and session.data.lantern: continue
		var delta: Vector3 = target.global_position - origin
		var horizontal = Vector3(delta.x, 0, delta.z)
		var distance = horizontal.length()
		if distance > best_distance or distance < 0.01: continue
		if forward.dot(horizontal / distance) < 0.35: continue
		if not visible_between(origin, target.global_position): continue
		best_area = target
		best_distance = distance
	if best_area == null: return {}
	var result: Dictionary = best_area.get_meta("interaction").duplicate()
	result.focus_area = best_area
	return result

func visible_between(a: Vector3, b: Vector3) -> bool:
	var hit = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))
	return hit.is_empty()

func hostiles_near(pos: Vector3, distance: float) -> bool:
	for enemy in enemies:
		if is_instance_valid(enemy) and enemy.hp > 0 and enemy.global_position.distance_to(pos) < distance: return true
	return false

func melee(attacker: Node3D, heavy: bool, hit_ids: Dictionary) -> void:
	PlayerCombat.melee(self, attacker, heavy, hit_ids)

func shove(origin: Vector3, forward: Vector3) -> void:
	PlayerCombat.shove(self, origin, forward)

func bolt_target(origin: Vector3, forward: Vector3) -> Node3D:
	return PlayerCombat.bolt_target(self, origin, forward)

func _update_bolt_marker() -> void:
	PlayerCombat.update_bolt_marker(self)

func fire_bolt(origin: Vector3, forward: Vector3, charged: bool = false) -> void:
	PlayerCombat.fire_bolt(self, origin, forward, charged)

func _physics_process(delta: float) -> void:
	if not app.playing(): return
	if hush_world != null and spawn_checked: hush_world.advance(delta)
	if surface_host == null:
		if spawn_checked: MapExploration.observe(self)
		PlayerCombat.update_projectiles(self, delta)

func _process(delta: float) -> void:
	pulse += delta
	if player == null: return
	_update_brazier_fires()
	if surface_host == null: _update_bolt_marker()
	_update_crossings()
	if navigation_dirty and not navigation.is_baking():
		navigation_dirty = false
		navigation_ready = false
		navigation.bake_navigation_mesh(true)
	if cart != null:
		wagon_grain.visible = session.data.cargo == "wagon"
		var old = cart.position
		cart.position = session.cart_position()
		var movement = cart.position - old
		if movement.length() > 0.001: cart.rotation.y = atan2(movement.x, movement.z)
		var mule_nearby := traveller_position().distance_squared_to(cart.position) < 40.0 * 40.0
		draft_mule.update_gait(Vector2(movement.x, movement.z).length(), delta, app.playing() and mule_nearby)
	if session.data.space == "surface":
		# Fade the roof only once the player has passed the building walls.
		var traveller := traveller_position()
		var inside_inn = _inside_inn(traveller)
		_update_inn_roof(inside_inn)
		var fort_offset = traveller - FORT_CENTER
		var inside_fort = absf(fort_offset.x) < FORT_HALF and absf(fort_offset.z) < FORT_HALF
		for wall in fort_south_walls: CastleSites.set_faded(wall, inside_fort)
		for building in fort_building_roofs:
			var offset: Vector3 = traveller - building.center
			var inside = absf(offset.x) < 4.2 and absf(offset.z) < 4.2
			for roof in building.meshes: CastleSites.set_faded(roof, inside, CastleSites.ROOF_CUTAWAY_OPACITY)
		for site in [["fort", FORT_CENTER, 40.0], ["west_watchtower", WEST_WATCHTOWER, 15.0], ["east_watchtower", EAST_WATCHTOWER, 15.0]]:
			if traveller.distance_to(site[1]) < site[2]: session.discover(site[0])
		if delivered_grain != null: delivered_grain.visible = session.data.delivered
		case_notice.text = "THE EXCLUSION ORDER · MADE PUBLIC" if session.data.case_outcome == "publish" else ("CONFESSION · RESTITUTION PROMISED" if session.data.case_outcome == "restitution" else "")
		if session.data.evidence.has("stone"):
			waystone_label.text = "◯      MERE'S END      →\nPast the river. Follow the chimneys."
		if surface_host == null: _update_surface_weather()
		var minute = int(session.data.tick / 90) % 1440
		for id in session.manifest.positions:
			if traveller.distance_to(Generator.position(session.manifest, id)) < 15: session.discover(id)
		for role in npcs:
			var actor: Node3D = npcs[role].node
			var home: Vector3 = npcs[role].home
			var evening = 0.0
			if minute >= 1080 and minute < 1260: evening = clampf((minute - 1080.0) / 8.0, 0.0, 1.0)
			var destination: Vector3 = home
			if role in ["innkeeper", "carter", "reeve", "miller"]:
				var role_index = ["innkeeper", "carter", "reeve", "miller"].find(role)
				destination = Generator.position(session.manifest, "inn") + Vector3(-4 + role_index * 3, 0, 11)
			var offset = Vector3(sin(float(session.data.tick) / 120 + home.x) * 0.35, 0, 0)
			actor.position = home.lerp(destination, evening) + offset
			if surface_host != null: actor.position.y = terrain_height(actor.position.x, actor.position.z)
	if session.data.space == "dungeon":
		_update_dungeon_occlusion()
		for room in session.manifest.rooms:
			if player.position.distance_to(Vector3(room.x, 0, room.z)) < 9: session.discover("room/" + room.id)
	for label in labels:
		if is_instance_valid(label): label.visible = player.global_position.distance_to(label.global_position) < 26
	_update_surveyor_props()
	refresh_hush()
	refresh_dawn_opening()

func take_surface_village() -> void:
	for node in [village_storehouse, delivered_grain, npcs.get("recipient", {}).get("node"), hush_world]:
		if is_instance_valid(node):
			node.get_parent().remove_child(node)
			node.queue_free()
	npcs.erase("recipient")
	delivered_grain = null
	hush_world = HushWorld.new()
	hush_world.world = self
	geometry.add_child(hush_world)
	hush_world.build()

func refresh_hush() -> void:
	if hush_world != null: hush_world.refresh()
	if session.data.space == "dungeon" and session.data.has("dawn_quest") and FaneSluice.drained(session.data):
		_spawn_fane_skirmisher()

func hush_anchor(id: String) -> Vector3:
	return HushWorld.anchor(self, id)

func hush_in_village(position: Vector3) -> bool:
	var center: Vector3 = HushWorld.anchor(self, "mere_square")
	return absf(position.x - center.x) <= 12.0 and position.z >= center.z - 15.0 and position.z <= center.z + 9.0

func hush_survivors_at_return() -> Array[String]:
	return hush_world.survivors_at_return() if hush_world != null else []

func hush_reached_anchors() -> Dictionary:
	return hush_world.reached_anchors() if hush_world != null else {}

func _recover_spawn() -> void:
	if not is_inside_tree(): return
	var scene_tree = get_tree()
	await scene_tree.physics_frame
	if not is_inside_tree(): return
	await scene_tree.physics_frame
	if not is_inside_tree() or player == null: return
	var query = PhysicsShapeQueryParameters3D.new()
	query.shape = player.capsule
	query.transform = Transform3D(Basis.IDENTITY, player.global_position + Vector3.UP * 0.9)
	query.collision_mask = 1
	query.exclude = [player.get_rid()]
	var blocked = not get_world_3d().direct_space_state.intersect_shape(query).is_empty()
	var ground_query = PhysicsRayQueryParameters3D.create(player.global_position + Vector3.UP * 0.3, player.global_position - Vector3.UP * 2, 1)
	var ground = get_world_3d().direct_space_state.intersect_ray(ground_query)
	if not blocked and not ground.is_empty():
		spawn_checked = true
	elif hush_staging:
		spawn_failed = true
	elif session.data.space == "surface" and River.contains(river_profile, player.position):
		# A checkpoint can predate the damaged deck's gap and barricades.
		var shore = river_shore(player.position, player.position.x)
		session.data.position = [shore.x, shore.y, shore.z]
		player.restore_pose()
		spawn_checked = true
		app.autosave_pending = true
		app.toast("Your journey resumes on the riverbank.")
	else:
		app.call_deferred("recover_saved_pose")
	if spawn_checked: MapExploration.observe(self)
