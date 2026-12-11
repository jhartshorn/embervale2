extends Node3D

signal stream_stage_timed(stage: StringName, key: Vector2i, elapsed_usec: int)

# The four regions share one world-space height function, so generation order
# and chunk boundaries cannot change their shape. Roads and settlement centres
# are protected from hills and scenery.
const AuthoredGeography = preload("res://src/world/authored_geography.gd")
const Generator = preload("res://src/world/generator.gd")
const CampaignScenery = preload("res://src/world/campaign_scenery.gd")
const CampaignTowns = preload("res://src/world/campaign_towns.gd")
const CampaignForts = preload("res://src/world/campaign_forts.gd")
const CampaignNPCs = preload("res://src/world/campaign_npcs.gd")
const CampaignCoast = preload("res://src/world/campaign_coast.gd")
const DistrictLandscape = preload("res://src/world/district_landscape.gd")
const CoastalPlan = preload("res://src/world/coastal_plan.gd")
const CoastalMesh = preload("res://src/world/coastal_mesh.gd")
const ValleyRoutes = preload("res://src/world/valley_routes.gd")
const ValleySites = preload("res://src/world/valley_sites.gd")
const SplitCrownSite = preload("res://src/world/split_crown_site.gd")
const SplitCrown = preload("res://src/game/split_crown.gd")
const Terrain = preload("res://src/world/terrain.gd")
const AbandonedMine = preload("res://src/game/abandoned_mine.gd")
const AbandonedMineSite = preload("res://src/world/abandoned_mine_site.gd")
const Landscape = preload("res://src/world/authored_landscape.gd")
const GroundShader = preload("res://src/world/campaign_ground.gdshader")
const LEAF_LITTER_PATH = "res://assets/scenery/ground/cozy_forest_floor.png"
const GROUND_STONE_PATH = "res://assets/scenery/fane/round_tiles.png"
const DISTRICT_WAYPOST = DistrictLandscape.HIGHWAY_CONNECTION
const WAYPOST_LABEL_MASK = 1 << 1
const CHUNK_SIZE = SplitCrown.CHUNK_SIZE
const STREAM_SEAM_MARGIN := 8.0
const COLLIDER_VERTEX_SNAP := 0.0001
const RETURN_GROUND_ARRAYS := &"return_ground_arrays"
const CELLS = 16
const COASTAL_CELLS = int(CHUNK_SIZE / CoastalPlan.TERRAIN_SAMPLE_SPACING)
const REGIONS = ["Western Hearths", "River March", "Eastern Holds", "Pale Reach"]
const WILDERNESS = ["Woodland", "Uplands", "Meadow", "Moorland"]
const REGION_MEADOW = [Color("959e64"), Color("809766"), Color("91916e"), Color("809399")]
const REGION_HEATH = [Color("b3a672"), Color("9c9c6b"), Color("ad9467"), Color("9186a1")]
const REGION_WOODLAND = [Color("617e4f"), Color("507358"), Color("636d52"), Color("5c7279")]
const REGION_ROCK = [Color("a59a76"), Color("89947c"), Color("a59a83"), Color("929fa9")]
const WILD_MEADOW = Color("869771")
const WILD_HEATH = Color("a29971")
const WILD_WOODLAND = Color("506e4d")
const WILD_ROCK = Color("9b936f")
const PACKED_ROAD = Color("aa9b7c")
const VALLEY_ROAD = Color("9d8c70")
const DUSTY_VERGE = Color("a49b73")
const TOWN_X = [0.0, 512.0, 1024.0, 1408.0]

# The main thread and worker each own their noise resources and sample caches.
# The job returns packed arrays. Scene nodes and physics resources are installed
# only by the terrain node on the main thread.
class TerrainSamples extends RefCounted:
	var seed: String
	var coastal_plan: RefCounted
	var campaign_coast: RefCounted
	var district_attachment: RefCounted
	var valley_routes: ValleyRoutes
	var authored: AuthoredGeography
	var noise: FastNoiseLite
	var lattice_cache: Dictionary = {}

	func _init(world_seed: String, coast: RefCounted, campaign: RefCounted,
			attachment: RefCounted = null, routes: ValleyRoutes = null, geography: AuthoredGeography = null) -> void:
		authored = geography
		seed = world_seed
		coastal_plan = coast
		campaign_coast = campaign
		district_attachment = attachment
		valley_routes = routes
		if valley_routes == null and campaign != null and attachment != null:
			valley_routes = ValleyRoutes.new()
		noise = FastNoiseLite.new()
		noise.seed = Generator.fnv("campaign-height|" + seed)
		noise.frequency = 0.007
		noise.fractal_octaves = 3

	# Existing towns keep their reserved centres as the highway extends.
	func town_centres(x: float) -> Array[float]:
		var centres: Array[float] = []
		for center in TOWN_X: centres.append(center)
		var candidate = roundi(x / 512.0) * 512.0
		if candidate <= -1024.0 or candidate >= 2048.0: centres.append(candidate)
		return centres

	# Integer lattice noise keeps variation at remote origins.
	func _lattice_noise(global_x: float, global_z: float) -> float:
		var gx = global_x / 128.0
		var gz = global_z / 128.0
		var ix = floori(gx)
		var iz = floori(gz)
		var tx = smoothstep(0.0, 1.0, gx - ix)
		var tz = smoothstep(0.0, 1.0, gz - iz)
		var values: Array[float] = []
		for row in 2:
			for column in 2:
				var key = "%d|%d" % [ix + column, iz + row]
				if not lattice_cache.has(key):
					if lattice_cache.size() >= 2048: lattice_cache.clear()
					var value = Generator.fnv("campaign-lattice|" + seed + "|" + key)
					lattice_cache[key] = float(value) / 4294967295.0 * 2.0 - 1.0
				values.append(lattice_cache[key])
		return lerpf(lerpf(values[0], values[1], tx), lerpf(values[2], values[3], tx), tz)

	func _world_noise(global_x: float, global_z: float) -> float:
		var distance = maxf(absf(global_x), absf(global_z))
		if distance >= 8192.0: return _lattice_noise(global_x, global_z)
		var original = noise.get_noise_2d(global_x, global_z)
		if distance <= 4096.0: return original
		return lerpf(original, _lattice_noise(global_x, global_z), smoothstep(4096.0, 8192.0, distance))

	# Share the same world-space field between terrain and foliage. The finer
	# scale breaks up clearings and woodland edges without following chunk IDs.
	func woodland_at(global_x: float, global_z: float) -> float:
		if authored != null: return authored.woodland_at(global_x, global_z)
		var broad := _world_noise(global_x * 0.62 + 990.0, global_z * 0.62 - 1560.0)
		var detail := _world_noise(global_x * 2.8 - 1380.0, global_z * 2.8 + 880.0)
		return smoothstep(-0.29, 0.28, broad * 0.86 + detail * 0.34)

	func height_at(global_x: float, global_z: float) -> float:
		if authored != null: return authored.height_at(global_x, global_z)
		if coastal_plan != null: return coastal_plan.height_at(global_x, global_z)
		var mask := _road_and_town_mask(global_x, global_z)
		var overland := 0.0
		if mask > 0.0:
			var h := maxf(0.0, (_world_noise(global_x, global_z) + 1.0) * 6.0 + 2.0 * sin(global_x / 105.0) * cos(global_z / 95.0))
			if campaign_coast != null:
				var upland := smoothstep(-0.35, 0.60, _world_noise(global_x * 0.49 + 660.0, global_z * 0.49 - 590.0))
				var ridges := 1.0 - absf(_world_noise(global_x * 1.06 - 217.0, global_z * 1.06 + 681.0))
				h += upland * (5.0 + 14.0 * smoothstep(0.55, 0.95, ridges))
			overland = h * mask * CampaignForts.ground_weight(global_x, global_z)
		if valley_routes != null:
			var weight := valley_routes.ground_weight(global_x, global_z)
			if weight < 1.0: overland = lerpf(valley_routes.ground_height(global_z), overland, weight)
		if campaign_coast != null:
			overland = campaign_coast.blend_height(global_x, global_z, overland)
		if district_attachment != null:
			overland *= district_attachment.ground_weight(global_x, global_z)
			overland = district_attachment.valley.carve(global_x, global_z, overland)
		return overland

	func _road_and_town_mask(x: float, z: float) -> float:
		var distance := absf(z)
		var road := smoothstep(12.0, 55.0, distance)
		if road == 0.0 or distance >= 90.0: return road
		# Each town feather increases with radius, so only the nearest matters.
		var nearest := INF
		for centre: float in TOWN_X:
			nearest = minf(nearest, absf(x - centre))
		var remote := roundi(x / 512.0) * 512.0
		if remote <= -1024.0 or remote >= 2048.0:
			nearest = minf(nearest, absf(x - remote))
		return minf(road, smoothstep(55.0, 90.0, sqrt(pow(nearest, 2.0) + z * z)))

	static func water_level(coast: RefCounted, attachment: RefCounted, x: float, z: float) -> float:
		var coastal: float = coast.water_level(x, z) if coast != null else -20.0
		return maxf(coastal, attachment.valley.water_level(x, z)) if attachment != null else coastal

	func water_arrays(ground: Array, tile: Vector2, origin_x: float, origin_z: float, coastal: bool) -> Array:
		if authored != null:
			var inland := authored.river_intersects(tile, CHUNK_SIZE) or authored.inland_water_intersects(tile, CHUNK_SIZE)
			if not coastal and not inland: return []
			var authored_level := func(x: float, z: float) -> float:
				return authored.water_level(origin_x + x, origin_z + z) if inland else 0.0
			return CoastalMesh.water_arrays(ground[Mesh.ARRAY_VERTEX], ground[Mesh.ARRAY_INDEX], null, origin_z, authored_level)
		if not coastal and (district_attachment == null or not district_attachment.valley.intersects_block(tile, CHUNK_SIZE)):
			return []
		var z_offset := origin_z - CampaignCoast.CENTER.y if coastal else origin_z
		var level := func(x: float, z: float) -> float:
			return water_level(campaign_coast, district_attachment, origin_x + x, origin_z + z)
		return CoastalMesh.water_arrays(ground[Mesh.ARRAY_VERTEX], ground[Mesh.ARRAY_INDEX], null, z_offset, level)

	func region_index(longitude: float, latitude: float) -> int:
		if authored != null: return authored.region_index(longitude, latitude)
		var region = floori((longitude + 256.0) / 512.0)
		if longitude >= -512.0 and longitude <= 1536.0 and latitude >= -512.0 and latitude <= 512.0:
			return clampi(region, 0, REGIONS.size() - 1)
		var latitude_band = 0
		if absf(latitude) > 512.0:
			latitude_band = signi(latitude) * ceili((absf(latitude) - 512.0) / 512.0)
		return posmod(region + latitude_band, REGIONS.size())

	func _region_ground(x: float, z: float, woodland: float, rock: float, dry: float) -> Color:
		# Keep the four heartlands legible while blending the terrain across
		# story region boundaries and into the surrounding wilderness.
		var band := clampf(x / 512.0, 0.0, 3.0)
		var west := floori(band)
		var east := mini(west + 1, REGIONS.size() - 1)
		var blend := smoothstep(0.39, 0.61, band - float(west))
		var meadow: Color = REGION_MEADOW[west].lerp(REGION_MEADOW[east], blend)
		var forest: Color = REGION_WOODLAND[west].lerp(REGION_WOODLAND[east], blend)
		var stone: Color = REGION_ROCK[west].lerp(REGION_ROCK[east], blend)
		var grass := meadow.lerp(forest, woodland)
		var wild_grass := WILD_MEADOW.lerp(WILD_WOODLAND, woodland)
		if dry > 0.0:
			# Dry glades and warm litter show through under the canopy too.
			var heath: Color = REGION_HEATH[west].lerp(REGION_HEATH[east], blend)
			var warmth := dry * lerpf(0.86, 0.59, woodland)
			grass = grass.lerp(heath, warmth)
			wild_grass = wild_grass.lerp(WILD_HEATH, warmth)
		var outside := maxf(maxf(-512.0 - x, x - 1536.0), absf(z) - 512.0)
		var wild := smoothstep(-48.0, 192.0, outside)
		return grass.lerp(wild_grass, wild).lerp(stone.lerp(WILD_ROCK, wild), rock)

	func _coastal_ground_details(plan: RefCounted, x: float, z: float, y: float, cliff: float, woodland: float = 0.0) -> Vector2:
		var clearance: float = y - plan.water_height(z)
		var road := 1.0 - smoothstep(3.2, 7.0, absf(z - plan.road_z(x)))
		var beach := (1.0 - smoothstep(0.45, 2.5, clearance)) * (1.0 - smoothstep(26.0, 52.0, absf(z - plan.shore_z(x))))
		var visible := smoothstep(-0.35, 0.3, clearance) * (1.0 - road)
		var leaves := woodland * smoothstep(2.5, 5.0, clearance) * (1.0 - cliff)
		return Vector2(leaves, maxf(beach * 0.55, cliff * 0.85)) * visible

	func mesh_arrays(origin: Vector2, origin_x: float, origin_z: float,
			cancelled: Callable = Callable()) -> Array:
		# The primary world uses the coastal sample spacing on both sides of
		# each block edge so its height, collision and water meshes meet exactly.
		var cells := COASTAL_CELLS if authored != null or coastal_plan != null or campaign_coast != null else CELLS
		var vertices = PackedVector3Array()
		var normals = PackedVector3Array()
		var colours = PackedColorArray()
		var detail_uv = PackedVector2Array()
		var detail_weights = PackedVector2Array()
		var indices = PackedInt32Array()
		var pattern_frequency := 4.8 if campaign_coast != null else 2.1
		var pattern_contrast := 0.16 if campaign_coast != null else 0.10
		var can_cancel := cancelled.is_valid()
		var spacing := CHUNK_SIZE / float(cells)
		var stride := cells + 3
		var authored_heights := PackedFloat32Array()
		if authored != null:
			# Sample the shared edge and one neighbour past it once. Normals use
			# visibly resolved slopes and agree even across independently built tiles.
			authored_heights.resize(stride * stride)
			for iz in stride:
				if can_cancel and cancelled.call(): return []
				var z := origin_z + origin.y + (iz - 1) * spacing
				for ix in stride:
					var x := origin_x + origin.x + (ix - 1) * spacing
					authored_heights[iz * stride + ix] = height_at(x, z)
		for iz in cells + 1:
			if can_cancel and cancelled.call(): return []
			for ix in cells + 1:
				var x = origin.x + ix * CHUNK_SIZE / cells
				var z = origin.y + iz * CHUNK_SIZE / cells
				var global_x = origin_x + x
				var global_z = origin_z + z
				var height_index := (iz + 1) * stride + ix + 1
				var y := authored_heights[height_index] if authored != null else height_at(global_x, global_z)
				vertices.append(Vector3(x, y, z))
				var slope_x: float
				var slope_z: float
				if authored != null:
					slope_x = (authored_heights[height_index + 1] - authored_heights[height_index - 1]) / (2.0 * spacing)
					slope_z = (authored_heights[height_index + stride] - authored_heights[height_index - stride]) / (2.0 * spacing)
				else:
					slope_x = height_at(global_x + 0.5, global_z) - height_at(global_x - 0.5, global_z)
					slope_z = height_at(global_x, global_z + 0.5) - height_at(global_x, global_z - 0.5)
				normals.append(Vector3(-slope_x, 1.0, -slope_z).normalized())
				var slope := Vector2(slope_x, slope_z).length()
				if authored != null:
					var appearance := authored.ground_appearance(global_x, global_z, y, slope)
					colours.append(appearance[0])
					detail_weights.append(appearance[1])
					detail_uv.append(appearance[2])
					continue
				detail_uv.append(Vector2(x, z))
				var cliff := smoothstep(0.28, 0.72, slope)
				if coastal_plan != null:
					colours.append(CoastalMesh.land_color(coastal_plan, global_x, global_z, y, slope))
					detail_weights.append(_coastal_ground_details(coastal_plan, global_x, global_z, y, cliff))
					continue
				var woodland := woodland_at(global_x, global_z)
				var rock := cliff * smoothstep(2.0, 12.0, y)
				var terrain_pattern := _world_noise(global_x * pattern_frequency + 300.0, global_z * pattern_frequency)
				var variation := 1.0 + terrain_pattern * pattern_contrast
				var dry := 0.0
				var verge := 0.0
				var highway_edge := absf(global_z)
				if campaign_coast != null:
					var elevation := smoothstep(4.0, 17.0, y)
					dry = smoothstep(-0.26, 0.31, terrain_pattern + elevation * 0.23)
					if highway_edge > 5.0 and highway_edge < 22.0:
						# Vary the worn edge and shoulder together so the road keeps
						# a clear core while the surrounding ground picks up its dust.
						highway_edge -= terrain_pattern * 4.7
						var shoulder := 1.0 - smoothstep(7.0, 17.0, highway_edge)
						# Open ground holds more dust than the woodland or rising bank.
						var ground_cover := maxf(woodland * 0.21, minf(slope * 0.9, 0.30))
						verge = shoulder * (0.60 - ground_cover)
				var base := _region_ground(global_x, global_z, woodland, rock, dry)
				var road := maxf(1.0 - smoothstep(5.0, 10.0, highway_edge), CampaignForts.road_weight(global_x, global_z))
				var approach_weight: float = campaign_coast.access_road_weight(global_x, global_z) if campaign_coast != null else 0.0
				var valley_road := valley_routes.road_weight(global_x, global_z) if valley_routes != null else 0.0
				var road_weight := maxf(road, approach_weight)
				var colour := (base * variation).lerp(DUSTY_VERGE, verge)
				colour = colour.lerp(VALLEY_ROAD * variation, valley_road).lerp(PACKED_ROAD, road_weight)
				# A signed channel distinguishes woodland colour from low
				# meadow grain while using the same diffuse map and sample.
				var foliage := smoothstep(0.45, 0.88, woodland) - 0.28 * (1.0 - woodland)
				var details := Vector2(foliage * (1.0 - rock), rock) * (1.0 - maxf(road_weight, valley_road))
				if campaign_coast != null:
					var coast_weight: float = campaign_coast.coast_weight(global_x, global_z)
					if coast_weight > 0.0:
						var coast_point = Vector2(global_x, global_z) - campaign_coast.CENTER
						var shore_colour = CoastalMesh.land_color(campaign_coast.plan, coast_point.x, coast_point.y, y, slope)
						var shore_weight := coast_weight * (1.0 - approach_weight)
						colour = colour.lerp(shore_colour, shore_weight)
						var shore_detail := _coastal_ground_details(campaign_coast.plan, coast_point.x, coast_point.y, y, cliff, details.x)
						details = details.lerp(shore_detail, shore_weight)
				if district_attachment != null:
					var wet: float = district_attachment.valley.wetland_weight(global_x, global_z)
					if wet > 0.0:
						var level: float = district_attachment.valley.water_level(global_x, global_z)
						var bank := Color("aa9974").lerp(Color("718259"), smoothstep(0.2, 2.3, y - level))
						colour = colour.lerp(bank * variation, wet)
					var branch: float = district_attachment.branch_stain(global_x, global_z)
					colour = colour.lerp(DistrictLandscape.BRANCH_COLOUR, branch)
					details *= (1.0 - wet) * (1.0 - branch)
				colours.append(colour)
				detail_weights.append(details)
		for iz in cells:
			for ix in cells:
				var a = iz * (cells + 1) + ix
				var b = a + 1
				var c = a + cells + 1
				var d = c + 1
				for vertex in [a, b, c, b, d, c]: indices.append(vertex)
		var arrays = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colours
		arrays[Mesh.ARRAY_TEX_UV] = detail_uv
		arrays[Mesh.ARRAY_TEX_UV2] = detail_weights
		arrays[Mesh.ARRAY_INDEX] = indices
		return arrays


class TerrainJob extends RefCounted:
	var key: Vector2i
	var generation: int
	var seed: String
	var origin_x: float
	var origin_z: float
	var arrays: Array
	var faces: PackedVector3Array
	var water: Array
	var coastal_water := false
	var authored: AuthoredGeography
	var district_attachment: RefCounted
	var valley_routes: ValleyRoutes
	var profile_stages := false
	var ground_prepare_usec := 0
	var water_prepare_usec := 0

	func prepare() -> void:
		var started := Time.get_ticks_usec() if profile_stages else 0
		var origin = Vector2(key.x * CHUNK_SIZE, key.y * CHUNK_SIZE)
		var coast = CampaignCoast.new(seed) if authored == null else null
		var samples = TerrainSamples.new(seed, null, coast, district_attachment, valley_routes, authored)
		arrays = samples.mesh_arrays(origin, origin_x, origin_z)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX].duplicate()
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		# Match the vertex snapping of Godot's mesh-derived collision shape.
		for index in vertices.size():
			vertices[index] = vertices[index].snappedf(COLLIDER_VERTEX_SNAP)
		faces.resize(indices.size())
		for index in indices.size():
			faces[index] = vertices[indices[index]]
		if started != 0:
			ground_prepare_usec = Time.get_ticks_usec() - started
			started = Time.get_ticks_usec()
		var tile := Vector2(origin_x + origin.x, origin_z + origin.y)
		coastal_water = authored.coast_intersects(tile, CHUNK_SIZE) if authored != null \
			else samples.campaign_coast.intersects_block(tile, CHUNK_SIZE)
		water = samples.water_arrays(arrays, tile, origin_x, origin_z, coastal_water)
		if started != 0: water_prepare_usec = Time.get_ticks_usec() - started


class PreviewGroundJob extends RefCounted:
	var key: Vector2i
	var arrays: Array
	var prepare_usec := 0
	var _cancelled := false
	var _lock := Mutex.new()

	func prepare(sampler: TerrainSamples, origin_x: float, origin_z: float, trace: bool) -> void:
		var started := Time.get_ticks_usec() if trace else 0
		arrays = sampler.mesh_arrays(Vector2(key) * CHUNK_SIZE, origin_x, origin_z, _is_cancelled)
		if trace: prepare_usec = Time.get_ticks_usec() - started

	func cancel() -> void:
		_lock.lock()
		_cancelled = true
		_lock.unlock()

	func _is_cancelled() -> bool:
		_lock.lock()
		var stopped := _cancelled
		_lock.unlock()
		return stopped


var seed = "00000000"
# Integer world origin keeps player and meshes close to zero.
var origin_chunk_x: int = 0
var origin_chunk_z: int = 0
var focus: Node3D
var map_preview := false
var preview_changed := false
var _preview_job: PreviewGroundJob
var _preview_task := -1
var _preview_window := Rect2i()
var include_stone_circles := false
var stone_circle_records: Dictionary = {}
var stone_circle_sites: Dictionary = {}
var include_abandoned_mines := false
var abandoned_mine_records: Dictionary = {}
var abandoned_mine_sites: Dictionary = {}
var legacy_circle: Dictionary = {}
# Load the checkpoint window directly, before a player node exists.
var initial_position = Vector3.ZERO
# Returning to the surface can reuse the previous window's ground buffers.
var return_ground: Dictionary = {}
var chunks: Dictionary = {}
var authored_geography: AuthoredGeography
var coastal_plan: RefCounted
var campaign_coast: RefCounted
var district_attachment: RefCounted
var water_material: ShaderMaterial
var river_material: ShaderMaterial
var samples: TerrainSamples
var wanted: Dictionary = {}
var stream_job: TerrainJob
var stream_task = -1
var stream_generation = 0
var landing_source_retained := false
var pending_town := Callable()
var pending_town_key := Vector2i.ZERO
var pending_town_frame := -1
var ground_material: ShaderMaterial
var door_material: StandardMaterial3D
var previous_chunk = Vector2i(2147483647, 2147483647)

func _ready() -> void:
	samples = TerrainSamples.new(seed, coastal_plan, campaign_coast, district_attachment, null, authored_geography)
	if authored_geography == null and include_stone_circles:
		legacy_circle = SplitCrown.site(stone_circle_records.get(SplitCrown.ID, {}))
	if authored_geography != null:
		ground_material = Landscape.ground(load(LEAF_LITTER_PATH))
		water_material = Landscape.water()
		river_material = water_material
		_set_landscape_origin()
	else:
		ground_material = ShaderMaterial.new()
		ground_material.shader = GroundShader
		ground_material.set_shader_parameter("leaf_litter", load(LEAF_LITTER_PATH))
		ground_material.set_shader_parameter("ground_stone", load(GROUND_STONE_PATH))
	door_material = StandardMaterial3D.new()
	door_material.albedo_color = Color("594734")
	if authored_geography == null and (coastal_plan != null or campaign_coast != null):
		water_material = ShaderMaterial.new()
		water_material.shader = preload("res://src/world/coastal_water.gdshader")
	if authored_geography == null and district_attachment != null:
		river_material = ShaderMaterial.new()
		river_material.shader = preload("res://src/world/river_water.gdshader")
	if river_material != null:
		var host := get_parent()
		if "app" in host and is_instance_valid(host.app) and "settings" in host.app:
			river_material.set_shader_parameter("motion", clampf(float(host.app.settings.get("bob", 1.0)), 0.0, 1.0))
	if not map_preview:
		update_chunks(to_local(focus.global_position) if is_instance_valid(focus) else initial_position)
	return_ground = {}

func _set_landscape_origin() -> void:
	var offset := Vector2(origin_chunk_x, origin_chunk_z) * CHUNK_SIZE
	ground_material.set_shader_parameter("map_origin", offset)
	water_material.set_shader_parameter("map_origin", offset)


func _process(_delta: float) -> void:
	if not is_instance_valid(focus): return
	follow_position(to_local(focus.global_position))

# Normal travel, including an origin shift, can stream the fringe once the
# player's current tile is present. Explicit repositioning uses update_chunks.
func follow_position(position: Vector3) -> void:
	if campaign_coast == null and authored_geography == null:
		update_chunks(position)
	else:
		_stream_chunks(position)

func _exit_tree() -> void:
	if _preview_job != null:
		_preview_job.cancel()
		_take_preview_job()
	if not landing_source_retained: pending_town = Callable()
	# A queued job owns its own sample state and never calls into this node.
	# Reap it even if this world was closed before its result was needed.
	if stream_task != -1:
		WorkerThreadPool.wait_for_task_completion(stream_task)
		stream_task = -1
		stream_job = null

func is_playable(position: Vector3) -> bool:
	if not position.is_finite(): return false
	var point := Vector2(_global_x(position.x), _global_z(position.z))
	if authored_geography != null: return authored_geography.bounds().has_point(point)
	return coastal_plan == null or CoastalPlan.contains(point.x, point.y)

func _global_x(x: float) -> float:
	return float(origin_chunk_x) * CHUNK_SIZE + x

func _global_z(z: float) -> float:
	return float(origin_chunk_z) * CHUNK_SIZE + z

func region_index(x: float, z: float = 0.0) -> int:
	return samples.region_index(_global_x(x), _global_z(z))

func region_at(x: float, z: float) -> String:
	var global_x = _global_x(x)
	var global_z = _global_z(z)
	if authored_geography != null: return authored_geography.region_at(global_x, global_z)
	if coastal_plan != null:
		if global_z >= coastal_plan.shore_z(global_x): return "The Sea"
		if global_z >= CoastalPlan.SEA_REACH_Z: return "Coastal Flats"
		return "Coastal Valley"
	if campaign_coast != null:
		var coast_region: String = campaign_coast.local_region(global_x, global_z)
		if not coast_region.is_empty(): return coast_region
	if global_x >= -512.0 and global_x <= 1536.0 and global_z >= -512.0 and global_z <= 512.0:
		return REGIONS[region_index(x, z)]
	return WILDERNESS[region_index(x, z)]

func _town_centres(x: float) -> Array[float]:
	return samples.town_centres(x)

func height_at(x: float, z: float) -> float:
	return samples.height_at(_global_x(x), _global_z(z))

func woodland_at(x: float, z: float) -> float:
	return samples.woodland_at(_global_x(x), _global_z(z))

func _campaign_water_level(x: float, z: float) -> float:
	return circle_water_level(_global_x(x), _global_z(z))


func in_district_current(position: Vector3) -> bool:
	if district_attachment == null or position.y >= -0.32: return false
	var local: Vector3 = district_attachment.district_position(Vector3(_global_x(position.x), position.y, _global_z(position.z)))
	return DistrictLandscape.River.contains(district_attachment.river_profile, local)


func is_submerged(position: Vector3, tolerance: float) -> bool:
	if authored_geography != null:
		return position.y < _campaign_water_level(position.x, position.z) - tolerance
	if coastal_plan != null:
		return position.y < coastal_plan.water_height(_global_z(position.z)) - tolerance
	return (campaign_coast != null or district_attachment != null) \
		and position.y < _campaign_water_level(position.x, position.z) - tolerance


func circle_water_level(gx: float, gz: float) -> float:
	if authored_geography != null: return authored_geography.water_level(gx, gz)
	return TerrainSamples.water_level(campaign_coast, district_attachment, gx, gz)


func river_wetland_at(x: float, z: float) -> float:
	if district_attachment == null: return 0.0
	return district_attachment.valley.wetland_weight(_global_x(x), _global_z(z))

# Call before moving the player. Keep the chunks that overlap the destination
# window and return the offset to subtract from the player and local save poses.
func rebase(position: Vector3) -> Vector3:
	var displacement := _chunk_key(position)
	if displacement == Vector2i.ZERO: return Vector3.ZERO
	var shift := Vector3(displacement.x, 0.0, displacement.y) * CHUNK_SIZE
	if pending_town.is_valid():
		var relative_key := pending_town_key - displacement - _chunk_key(position - shift)
		if absi(relative_key.x) <= 1 and absi(relative_key.y) <= 1:
			_install_pending_town()
		else:
			pending_town = Callable()
	origin_chunk_x += displacement.x
	origin_chunk_z += displacement.y
	if authored_geography != null: _set_landscape_origin()
	stream_generation += 1
	var shifted_chunks: Dictionary = {}
	for key: Vector2i in chunks:
		shifted_chunks[key - displacement] = chunks[key]
	chunks = shifted_chunks
	previous_chunk = Vector2i(2147483647, 2147483647)
	_update_window(_chunk_key(position - shift))
	for chunk: Node3D in chunks.values():
		chunk.position -= shift
		chunk.reset_physics_interpolation()
		for child in chunk.get_children():
			if child is CampaignNPCs: child.shift_origin(shift)
		# The player moves and runs camera queries later in this same physics tick.
		# Godot normally sends these transform notifications after the tick.
		for collider: CollisionObject3D in chunk.find_children("*", "CollisionObject3D", true, false):
			collider.force_update_transform()
	return shift

func _chunk_key(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / CHUNK_SIZE), floori(point.z / CHUNK_SIZE))


func capture_return_ground() -> Dictionary:
	var ground := {}
	for key: Vector2i in chunks:
		var chunk: Node3D = chunks[key]
		# Rebased chunks keep mesh vertices in their original local coordinates.
		if chunk.position == Vector3.ZERO and chunk.has_meta(RETURN_GROUND_ARRAYS):
			ground[key] = chunk.get_meta(RETURN_GROUND_ARRAYS)
	return {
		"seed": seed, "geography": _ground_geography(),
		"origin": Vector2i(origin_chunk_x, origin_chunk_z), "chunks": ground,
	}


func _ground_geography() -> String:
	return AuthoredGeography.ID if authored_geography != null else ""


# Explicit repositioning needs a complete window before physics resumes.
func update_chunks(position: Vector3) -> void:
	if samples == null: return
	_update_window(_chunk_key(position))
	_install_pending_town()
	if chunks.size() == wanted.size(): return
	var ground: Dictionary = {}
	if (return_ground.get("seed") == seed and return_ground.get("geography", "") == _ground_geography()
			and return_ground.get("origin") == Vector2i(origin_chunk_x, origin_chunk_z)):
		ground = return_ground.chunks
	for key in wanted:
		if not chunks.has(key): chunks[key] = _build_chunk(key, ground.get(key, []))

func _update_window(center: Vector2i) -> void:
	if center == previous_chunk: return
	previous_chunk = center
	wanted.clear()
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var key = center + Vector2i(dx, dz)
			if not is_playable(Vector3(key.x * CHUNK_SIZE, 0.0, key.y * CHUNK_SIZE)): continue
			wanted[key] = true
	_prune_chunks(center)

func _prune_chunks(center: Vector2i) -> void:
	var started := _stream_stage_clock()
	for key in chunks.keys():
		if wanted.has(key): continue
		var chunk: Node3D = chunks[key]
		stone_circle_sites.erase(chunk.get_meta(&"stone_circle_id", ""))
		abandoned_mine_sites.erase(chunk.get_meta(&"abandoned_mine_id", ""))
		remove_child(chunk)
		chunk.queue_free()
		chunks.erase(key)
	if pending_town.is_valid() and not chunks.has(pending_town_key): pending_town = Callable()
	_record_chunk_stage(&"prune", started, center)

func preview_area(area: Rect2) -> bool:
	# Sample one new atlas tile at a time off the render thread. The atlas
	# owns its own World3D and only installs tiles still visible.
	preview_changed = false
	var first := _chunk_key(Vector3(area.position.x, 0.0, area.position.y))
	var last := _chunk_key(Vector3(area.end.x, 0.0, area.end.y))
	var centre := area.get_center()
	var window := Rect2i(first, last - first + Vector2i.ONE)
	if _preview_window != window:
		_preview_window = window
		wanted.clear()
		for z in range(first.y, last.y + 1):
			for x in range(first.x, last.x + 1):
				var key := Vector2i(x, z)
				var edge := Vector2(key) * CHUNK_SIZE
				if is_playable(Vector3(edge.x, 0.0, edge.y)): wanted[key] = true
		_prune_chunks(_chunk_key(Vector3(centre.x, 0.0, centre.y)))
	if _preview_job != null:
		if not wanted.has(_preview_job.key): _preview_job.cancel()
		if not WorkerThreadPool.is_task_completed(_preview_task): return true
		var prepared := _take_preview_job()
		if wanted.has(prepared.key) and not prepared.arrays.is_empty():
			if prepared.prepare_usec > 0:
				stream_stage_timed.emit(&"preview_ground_worker", prepared.key, prepared.prepare_usec)
			var chunk := _build_chunk(prepared.key, prepared.arrays)
			# Keep atlas copies out of the game's scene-tree queries.
			for node in chunk.find_children("*", "", true, false):
				for group in node.get_groups(): node.remove_from_group(group)
			chunks[prepared.key] = chunk
			preview_changed = true
	var nearest := Vector2i.ZERO
	var distance := INF
	for key: Vector2i in wanted:
		if chunks.has(key): continue
		var gap := centre.distance_squared_to((Vector2(key) + Vector2.ONE * 0.5) * CHUNK_SIZE)
		if gap < distance:
			distance = gap
			nearest = key
	if distance == INF: return false
	_preview_job = PreviewGroundJob.new()
	_preview_job.key = nearest
	var sampler := TerrainSamples.new(seed, coastal_plan, campaign_coast, district_attachment,
		samples.valley_routes, authored_geography)
	var prepare := _preview_job.prepare.bind(sampler, _global_x(0.0), _global_z(0.0), stream_stage_timed.has_connections())
	_preview_task = WorkerThreadPool.add_task(prepare, true, "Prepare atlas terrain")
	return true

func _take_preview_job() -> PreviewGroundJob:
	WorkerThreadPool.wait_for_task_completion(_preview_task)
	_preview_task = -1
	var prepared := _preview_job
	_preview_job = null
	return prepared

func _stream_window_center(position: Vector3, player_chunk: Vector2i) -> Vector2i:
	# Keep the resident fringe when a road or small corrections cross a seam
	# repeatedly. The previous window still contains the player's ground.
	var relative := Vector2(position.x, position.z) - Vector2(previous_chunk) * CHUNK_SIZE
	if relative.x >= -STREAM_SEAM_MARGIN and relative.x < CHUNK_SIZE + STREAM_SEAM_MARGIN:
		player_chunk.x = previous_chunk.x
	if relative.y >= -STREAM_SEAM_MARGIN and relative.y < CHUNK_SIZE + STREAM_SEAM_MARGIN:
		player_chunk.y = previous_chunk.y
	return player_chunk

func _stream_chunks(position: Vector3) -> void:
	var player_chunk := _chunk_key(position)
	if chunks.has(player_chunk):
		_update_window(_stream_window_center(position, player_chunk))
	else:
		# A sudden move can skip outside all resident ground.
		update_chunks(position)
	if pending_town.is_valid():
		# Finish the previous tile before installing any other worker result.
		if not _town_is_distant(position, pending_town_key) or Engine.get_process_frames() != pending_town_frame:
			_install_pending_town()
		return
	if stream_task != -1:
		if not WorkerThreadPool.is_task_completed(stream_task): return
		WorkerThreadPool.wait_for_task_completion(stream_task)
		if stream_job.generation == stream_generation and wanted.has(stream_job.key) and not chunks.has(stream_job.key):
			if stream_job.profile_stages:
				stream_stage_timed.emit(&"ground_prepare", stream_job.key, stream_job.ground_prepare_usec)
				if stream_job.water_prepare_usec > 0:
					stream_stage_timed.emit(&"water_prepare", stream_job.key, stream_job.water_prepare_usec)
			chunks[stream_job.key] = _build_chunk(stream_job.key, stream_job.arrays,
				_town_is_distant(position, stream_job.key), stream_job)
		stream_task = -1
		stream_job = null
	var gap = INF
	var nearest := player_chunk
	for key in wanted:
		if chunks.has(key): continue
		var edge_x = key.x * CHUNK_SIZE
		var edge_z = key.y * CHUNK_SIZE
		var dx = position.x - clampf(position.x, edge_x, edge_x + CHUNK_SIZE)
		var dz = position.z - clampf(position.z, edge_z, edge_z + CHUNK_SIZE)
		var distance = dx * dx + dz * dz
		if distance >= gap: continue
		gap = distance
		nearest = key
	if gap == INF: return
	stream_job = TerrainJob.new()
	stream_job.key = nearest
	stream_job.generation = stream_generation
	stream_job.seed = seed
	stream_job.origin_x = _global_x(0.0)
	stream_job.origin_z = _global_z(0.0)
	stream_job.authored = authored_geography
	stream_job.district_attachment = district_attachment
	stream_job.valley_routes = samples.valley_routes
	stream_job.profile_stages = stream_stage_timed.has_connections()
	stream_task = WorkerThreadPool.add_task(stream_job.prepare, false, "Prepare campaign terrain")

func _town_is_distant(position: Vector3, key: Vector2i) -> bool:
	# Houses can extend into a neighbouring tile. Keep the settlement beyond
	# the live inset and the player between now and the next process frame.
	var tile := Rect2(Vector2(key) * CHUNK_SIZE, Vector2.ONE * CHUNK_SIZE)
	return not tile.grow(96.0).has_point(Vector2(position.x, position.z))

func _install_pending_town() -> void:
	if not pending_town.is_valid(): return
	var install := pending_town
	var started := _stream_stage_clock()
	var key := pending_town_key
	pending_town = Callable()
	install.call()
	_record_chunk_stage(&"scenery_town_install", started, key)

func _stream_stage_clock() -> int:
	return Time.get_ticks_usec() if stream_stage_timed.has_connections() else 0

func _record_chunk_stage(stage: StringName, started: int, key: Vector2i) -> int:
	if started == 0: return 0
	stream_stage_timed.emit(stage, key, Time.get_ticks_usec() - started)
	return Time.get_ticks_usec()

func _build_chunk(key: Vector2i, arrays: Array = [], defer_town: bool = false, prepared: TerrainJob = null) -> Node3D:
	var started := _stream_stage_clock()
	var origin = Vector2(key.x * CHUNK_SIZE, key.y * CHUNK_SIZE)
	var chunk = Node3D.new()
	chunk.name = "Chunk_%d_%d" % [origin_chunk_x + key.x, origin_chunk_z + key.y]
	if map_preview: chunk.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(chunk)
	started = _record_chunk_stage(&"chunk_node", started, key)
	if arrays.is_empty():
		arrays = samples.mesh_arrays(origin, _global_x(0.0), _global_z(0.0))
		started = _record_chunk_stage(&"ground_prepare", started, key)
	if (authored_geography != null or district_attachment != null) and not map_preview:
		chunk.set_meta(RETURN_GROUND_ARRAYS, arrays)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if indices.is_empty(): return chunk
	var mesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var visual = MeshInstance3D.new()
	visual.name = "Terrain"
	visual.mesh = mesh
	visual.material_override = ground_material
	chunk.add_child(visual)
	if not map_preview:
		var body = StaticBody3D.new()
		body.collision_layer = 1 | Terrain.CAMERA_GROUND_MASK
		body.collision_mask = 0
		var shape = CollisionShape3D.new()
		if prepared != null:
			# Use the same triangle order without reading the uploaded mesh back.
			var collision := ConcavePolygonShape3D.new()
			collision.set_faces(prepared.faces)
			shape.shape = collision
		else:
			shape.shape = mesh.create_trimesh_shape()
		body.add_child(shape)
		chunk.add_child(body)
	started = _record_chunk_stage(&"ground_install", started, key)
	var record_scenery_stage := _record_chunk_stage.bind(key) if started != 0 else Callable()
	if authored_geography != null:
		_install_authored_water(chunk, arrays, origin, prepared)
		_record_chunk_stage(&"water", started, key)
	elif coastal_plan != null:
		CoastalMesh.add_water(chunk, vertices, indices, coastal_plan, _global_z(0.0), water_material)
		started = _record_chunk_stage(&"water", started, key)
		CampaignScenery.build(self, chunk, key, origin, Callable(), [], record_scenery_stage)
		_record_chunk_stage(&"scenery", started, key)
	else:
		var circle := _plan_stone_circle(key) if include_stone_circles else {}
		if not circle.is_empty():
			stone_circle_sites[circle.id] = circle
			chunk.set_meta(&"stone_circle_id", circle.id)
		var mine := _plan_abandoned_mine(key) if include_abandoned_mines else {}
		if not mine.is_empty():
			abandoned_mine_sites[mine.id] = mine
			chunk.set_meta(&"abandoned_mine_id", mine.id)
		_add_scenery(chunk, key, origin, record_scenery_stage, defer_town)
		if not circle.is_empty(): _add_stone_circle(chunk, circle)
		if not mine.is_empty(): _add_abandoned_mine(chunk, mine)
		started = _record_chunk_stage(&"scenery", started, key)
		var global_origin = Vector2(_global_x(origin.x), _global_z(origin.y))
		if prepared != null:
			CoastalMesh.install_water(chunk, prepared.water, water_material if prepared.coastal_water else river_material)
		else:
			var has_coast: bool = campaign_coast != null and campaign_coast.intersects_block(global_origin, CHUNK_SIZE)
			var water := samples.water_arrays(arrays, global_origin, _global_x(0.0), _global_z(0.0), has_coast)
			CoastalMesh.install_water(chunk, water, water_material if has_coast else river_material)
		started = _record_chunk_stage(&"water", started, key)
		if campaign_coast != null and not map_preview:
			_add_campaign_wayposts(chunk, global_origin)
			_record_chunk_stage(&"signs", started, key)
	return chunk

func _install_authored_water(chunk: Node3D, ground: Array, origin: Vector2, prepared: TerrainJob) -> void:
	if prepared != null:
		CoastalMesh.install_water(chunk, prepared.water, water_material if prepared.coastal_water else river_material)
		return
	var tile := Vector2(_global_x(origin.x), _global_z(origin.y))
	var coast := authored_geography.coast_intersects(tile, CHUNK_SIZE)
	var water := samples.water_arrays(ground, tile, _global_x(0.0), _global_z(0.0), coast)
	CoastalMesh.install_water(chunk, water, water_material if coast else river_material)


func bank_scenery_reserved(point: Vector3, margin: float) -> bool:
	return _scenery_reserved(point, margin, 0.0)


func _scenery_reserved(point: Vector3, margin: float, water_buffer: float = 0.4) -> bool:
	var local := Vector2(point.x, point.z)
	# The old circle can straddle a seam. Reserve it regardless of whether
	# its anchor tile has streamed in ahead of this scenery.
	if not legacy_circle.is_empty() and SplitCrownSite.reserve(legacy_circle, local - _landmark_chunk_origin(legacy_circle), margin):
		return true
	for id: String in stone_circle_sites:
		if id == SplitCrown.ID: continue
		var site: Dictionary = stone_circle_sites[id]
		if SplitCrownSite.reserve(site, local - _landmark_chunk_origin(site), margin): return true
	for site: Dictionary in abandoned_mine_sites.values():
		if AbandonedMineSite.reserve(site, local - _landmark_chunk_origin(site), margin): return true
	return _landscape_scenery_reserved(_global_x(point.x), _global_z(point.z), point.y, margin, water_buffer)


func circle_scenery_reserved(x: float, z: float, height: float, margin: float) -> bool:
	if absf(z) < 11.0 + margin: return true
	if absf(z) < 46.0 + margin:
		for town: float in _town_centres(x):
			if absf(x - town) < 42.0 + margin: return true
	return _landscape_scenery_reserved(x, z, height, margin, 0.0)


func _landscape_scenery_reserved(x: float, z: float, height: float, margin: float, water_buffer: float) -> bool:
	if district_attachment != null and district_attachment.scenery_reserved(x, z, margin): return true
	if CampaignForts.is_reserved(x, z, margin): return true
	if samples.valley_routes != null and samples.valley_routes.is_reserved(x, z, margin): return true
	if campaign_coast == null: return false
	if campaign_coast.access_road_weight(x, z) > 0.10: return true
	var offset = Vector2(x, z) - campaign_coast.CENTER
	if campaign_coast.coast_weight(x, z) > 0.2 and absf(offset.y - campaign_coast.plan.road_z(offset.x)) <= 6.0 + margin:
		return true
	return height - circle_water_level(x, z) <= water_buffer + margin * 0.35

func _add_scenery(chunk: Node3D, key: Vector2i, origin: Vector2, record_stage: Callable, defer_town: bool) -> void:
	var chunk_x = _global_x(origin.x)
	var chunk_z = _global_z(origin.y)
	var spurs: Array[float] = []
	if chunk_z <= 0.0 and chunk_z + CHUNK_SIZE > -64.0:
		for center in CampaignForts.CENTRES:
			if center.x + 9.0 >= chunk_x and center.x - 9.0 < chunk_x + CHUNK_SIZE:
				spurs.append(center.x - float(origin_chunk_x) * CHUNK_SIZE)
	CampaignScenery.build(self, chunk, key, origin, _scenery_reserved, spurs, record_stage)
	var started := Time.get_ticks_usec() if record_stage.is_valid() else 0
	if samples.valley_routes != null:
		_add_valley_sites(chunk, Vector2(chunk_x, chunk_z))
	for center in CampaignForts.CENTRES:
		if center.x < chunk_x or center.x >= chunk_x + CHUNK_SIZE: continue
		if center.y < chunk_z or center.y >= chunk_z + CHUNK_SIZE: continue
		var local_center = Vector3(center.x - float(origin_chunk_x) * CHUNK_SIZE, 0, center.y - float(origin_chunk_z) * CHUNK_SIZE)
		CampaignForts.build(self, chunk, local_center)
	if defer_town and chunk_z <= 32.0 and chunk_z + CHUNK_SIZE > -32.0:
		for center in _town_centres(chunk_x + CHUNK_SIZE / 2):
			if center < chunk_x or center >= chunk_x + CHUNK_SIZE: continue
			pending_town = _add_town_sites.bind(chunk, chunk_x, chunk_z, record_stage)
			pending_town_key = key
			pending_town_frame = Engine.get_process_frames()
			break
	else:
		_add_town_sites(chunk, chunk_x, chunk_z, record_stage)
	if started != 0: record_stage.call(&"scenery_sites", started)


func _add_town_sites(chunk: Node3D, global_origin_x: float, global_origin_z: float, record_stage: Callable) -> void:
	var profile := record_stage.is_valid()
	for center in _town_centres(global_origin_x + CHUNK_SIZE / 2):
		if center < global_origin_x or center >= global_origin_x + CHUNK_SIZE: continue
		var local_center = center - float(origin_chunk_x) * CHUNK_SIZE
		if global_origin_z <= 0.0 and global_origin_z + CHUNK_SIZE > 0.0 and get_parent().has_method("is_campaign"):
			var residents_started := Time.get_ticks_usec() if profile else 0
			CampaignNPCs.build(self, chunk, local_center, int(center))
			if residents_started != 0: record_stage.call(&"scenery_residents", residents_started)
		if not map_preview and global_origin_z <= -8.0 and global_origin_z + CHUNK_SIZE > -8.0:
			_add_waypost(chunk, Vector3(local_center + 4, 0, -8.0 - float(origin_chunk_z) * CHUNK_SIZE))
		for side in [-1, 1]:
			var global_z = side * 32.0
			if global_z < global_origin_z or global_z >= global_origin_z + CHUNK_SIZE: continue
			var highway := Vector3(local_center, 0.0, -float(origin_chunk_z) * CHUNK_SIZE)
			var lanes_started := Time.get_ticks_usec() if profile else 0
			CampaignTowns.add_lanes(chunk, highway, side, region_index(highway.x, highway.z))
			if lanes_started != 0: record_stage.call(&"scenery_town_lanes", lanes_started)
			for offset in [-24.0, 0.0, 24.0]:
				var house_started := Time.get_ticks_usec() if profile else 0
				var house_position = Vector3(local_center + offset, 0, global_z - float(origin_chunk_z) * CHUNK_SIZE)
				var variant = Generator.draw(seed, "campaign", "town/%d/%d/%d" % [int(center), int(side), int(offset)]) % 3
				CampaignTowns.add_house(chunk, house_position, variant, side > 0, side < 0 and offset == 0.0,
					region_index(house_position.x, house_position.z), record_stage)
				if house_started != 0: record_stage.call(&"scenery_town_house", house_started)


func bracken_approach() -> String:
	return ValleyRoutes.bracken_approach(seed, _bracken_path_clear)


func _bracken_path_clear(points: Array) -> bool:
	if not ValleyRoutes.dry_approach(points, samples.height_at, circle_water_level): return false
	# Both authored routes stay in Bracken's chunk. Older discoveries can
	# keep a saved feature where the new ridge trail would otherwise go.
	var end: Vector2 = ValleyRoutes.SITES.bracken_stones.position
	var cell := (end / CHUNK_SIZE).floor()
	var key := SplitCrown.key(int(cell.x), int(cell.y))
	var mine_key := AbandonedMine.key(int(cell.x), int(cell.y))
	var circle := SplitCrown.site(stone_circle_records.get(key, {}), key)
	var saved_mine: Dictionary = abandoned_mine_records.get(mine_key, {})
	var mine := AbandonedMine.site(saved_mine, mine_key) if not saved_mine.is_empty() else {}
	for feature: Array in [[circle, SplitCrownSite.RESERVATION_RADIUS], [mine, AbandonedMineSite.SITE_RADIUS]]:
		var site: Dictionary = feature[0]
		if site.is_empty(): continue
		var point: Vector2 = cell * CHUNK_SIZE + site.position
		for index in range(1, points.size()):
			var closest := Geometry2D.get_closest_point_to_segment(point, points[index - 1], points[index])
			if point.distance_to(closest) < float(feature[1]) + 1.8: return false
	return true


func _add_valley_sites(chunk: Node3D, global_origin: Vector2) -> void:
	var area := Rect2(global_origin, Vector2.ONE * CHUNK_SIZE)
	var origin_shift := Vector2(_global_x(0.0), _global_z(0.0))
	for id: String in ValleyRoutes.SITES:
		var site: Dictionary = ValleyRoutes.SITES[id]
		if not area.has_point(site.position): continue
		var local: Vector2 = site.position - origin_shift
		ValleySites.build(self, chunk, id, site, Vector3(local.x, height_at(local.x, local.y), local.y))
	if map_preview: return
	ValleySites.build_bracken_markers(self, chunk, area, origin_shift)
	for point: Vector2 in ValleyRoutes.WAYPOSTS:
		if not area.has_point(point): continue
		var local := point - origin_shift
		_add_waypost(chunk, Vector3(local.x, height_at(local.x, local.y), local.y), ValleyRoutes.WAYPOSTS[point])


func _plan_stone_circle(key: Vector2i) -> Dictionary:
	var x := origin_chunk_x + key.x
	var z := origin_chunk_z + key.y
	if not legacy_circle.is_empty() and legacy_circle.chunk == [x, z]: return legacy_circle
	var id := SplitCrown.key(x, z)
	if stone_circle_records.has(id): return SplitCrown.site(stone_circle_records[id], id)
	return SplitCrownSite.plan_chunk(seed, self, x, z, legacy_circle)


func _plan_abandoned_mine(key: Vector2i) -> Dictionary:
	var x := origin_chunk_x + key.x
	var z := origin_chunk_z + key.y
	var id := AbandonedMine.key(x, z)
	if abandoned_mine_records.has(id): return AbandonedMine.site(abandoned_mine_records[id], id)
	return AbandonedMineSite.plan_chunk(seed, self, x, z, legacy_circle)


func _landmark_chunk_origin(site: Dictionary) -> Vector2:
	var coordinate: Array = site.chunk
	return Vector2(int(coordinate[0]) - origin_chunk_x, int(coordinate[1]) - origin_chunk_z) * CHUNK_SIZE


func circle_local_position(site: Dictionary) -> Vector2:
	return _landmark_chunk_origin(site) + Vector2(site.position)


func mine_local_position(site: Dictionary) -> Vector2:
	return _landmark_chunk_origin(site) + Vector2(site.position)


func dungeon_shelters(position: Vector3, margin: float) -> bool:
	var point := Vector2(position.x, position.z)
	for site: Dictionary in stone_circle_sites.values():
		if point.distance_squared_to(circle_local_position(site)) < (11.0 + margin) ** 2: return true
	for site: Dictionary in abandoned_mine_sites.values():
		if point.distance_squared_to(mine_local_position(site)) < (AbandonedMineSite.SITE_RADIUS + margin) ** 2: return true
	return false


func _add_stone_circle(chunk: Node3D, site: Dictionary) -> void:
	var local := circle_local_position(site)
	var anchor := Vector3(local.x, SplitCrownSite.ground_height_for(self, site), local.y)
	SplitCrownSite.build(chunk, site, anchor, self)
	if map_preview: return
	_add_dungeon_portal(chunk, "SplitCrownStair", anchor + SplitCrownSite.local_entry(site) + Vector3.UP * 1.15,
		"split_crown", site, "Descend into the ")


func _add_abandoned_mine(chunk: Node3D, site: Dictionary) -> void:
	var local := mine_local_position(site)
	var anchor := Vector3(local.x, AbandonedMineSite.ground_height_for(self, site), local.y)
	AbandonedMineSite.build(chunk, site, anchor, self)
	if map_preview: return
	var portal := anchor + AbandonedMineSite.local_entry(site)
	var offset := Vector2(portal.x - anchor.x, portal.z - anchor.z)
	portal.y = AbandonedMineSite.ground_height_for(self, site, offset) + 1.15
	_add_dungeon_portal(chunk, "AbandonedMineEntrance", portal, AbandonedMine.ID, site, "Enter ")


func _add_dungeon_portal(chunk: Node3D, name: String, position: Vector3, kind: String,
		site: Dictionary, title: String) -> void:
	var hatch := Area3D.new()
	hatch.name = name
	hatch.position = position
	hatch.collision_layer = 8
	hatch.collision_mask = 0
	hatch.set_meta("interaction", {
		"id": kind + "/descend", "kind": kind,
		"site_id": site.id, "title": title + site.name,
	})
	var shape := SphereShape3D.new()
	shape.radius = 1.8
	var collider := CollisionShape3D.new()
	collider.shape = shape
	hatch.add_child(collider)
	chunk.add_child(hatch)


func _add_campaign_wayposts(chunk: Node3D, global_origin: Vector2) -> void:
	var area = Rect2(global_origin, Vector2.ONE * CHUNK_SIZE)
	var origin_shift = Vector2(_global_x(0.0), _global_z(0.0))
	var coast_fork: Vector2 = campaign_coast.ROAD_FORK + Vector2(4.0, 6.0)
	if area.has_point(coast_fork):
		var local = coast_fork - origin_shift
		_add_waypost(chunk, Vector3(local.x, height_at(local.x, local.y), local.y), "SOUTH ↓  WAGON BRIDGE")
	var coast_turn := Vector2(campaign_coast.ROAD_FORK.x + 5.0, campaign_coast.fork_road_south - 5.0)
	if area.has_point(coast_turn):
		var local = coast_turn - origin_shift
		_add_waypost(chunk, Vector3(local.x, height_at(local.x, local.y), local.y), "EAST →  WAGON BRIDGE")
	if district_attachment != null:
		var branch_x: float = district_attachment.offset.x + DistrictLandscape.SOUTH_GATE.x
		for point in [Vector2(DISTRICT_WAYPOST.x + 6.0, -60.0), Vector2(branch_x + 6.0, -152.0)]:
			if area.has_point(point):
				var local: Vector2 = point - origin_shift
				_add_waypost(chunk, Vector3(local.x, height_at(local.x, local.y), local.y), "NORTH ↑  WAYFARER’S REST")
	if area.has_point(DISTRICT_WAYPOST):
		var local = DISTRICT_WAYPOST - origin_shift
		var position = Vector3(local.x, height_at(local.x, local.y), local.y)
		_add_waypost(chunk, position, "NORTH ↑  WAYFARER’S REST" if district_attachment != null else "WAYFARER’S REST")


func _add_waypost(parent: Node3D, position: Vector3, copy: String = "") -> void:
	var post = MeshInstance3D.new()
	var mesh = BoxMesh.new()
	mesh.size = Vector3(0.3, 2.4, 0.3)
	post.mesh = mesh
	post.position = position + Vector3.UP * 1.2
	post.material_override = door_material
	post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(post)
	var label = Label3D.new()
	label.name = "RegionWaypost"
	label.layers = WAYPOST_LABEL_MASK
	label.text = copy
	if copy.is_empty():
		label.text = region_at(position.x, position.z).to_upper()
		label.text += "\nEAST → " + region_at(position.x + 512.0, position.z).to_upper()
	label.position = position + Vector3.UP * 2.65
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 26
	label.pixel_size = 0.012
	label.outline_size = 9
	label.modulate = Color("fff2cf")
	label.outline_modulate = Color("253a2f")
	label.no_depth_test = true
	parent.add_child(label)
