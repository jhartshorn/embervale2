extends Node3D

const Guard = preload("res://src/combat/settlement_guard.gd")
const Sites = preload("res://src/world/garrison_sites.gd")
const Generator = preload("res://src/world/generator.gd")

const RESIDENT_LIMIT := 18
const SPAWN_RADIUS := 120.0
const RETAIN_RADIUS := 145.0
const REFRESH_SECONDS := 0.5

var world: Node3D
var guards: Dictionary = {}
var refresh_timer := 0.0


func _physics_process(delta: float) -> void:
	if not world.spawn_checked or not world.app.playing(): return
	refresh_timer -= delta
	if refresh_timer > 0.0: return
	refresh_timer = REFRESH_SECONDS
	_refresh()


func shift_origin(shift: Vector3) -> void:
	for guard in guards.values():
		if is_instance_valid(guard): guard.shift_origin(shift)
	refresh_timer = 0.0


func _refresh() -> void:
	var candidates: Array[Dictionary] = []
	var retained: Dictionary = {}
	var focus: Vector3 = world.player.global_position
	for site in Sites.loaded_sites(world):
		for index in site.posts.size():
			var id := "guard/%s/%d" % [site.id, index]
			var post: Array = site.posts[index]
			var offset: Vector2 = post[0]
			var draw := Generator.draw(world.session.manifest.seed, "garrison-posts", id)
			var jitter := Vector2((draw % 9) - 4, ((draw >> 8) % 9) - 4) * 0.10
			var home: Vector3 = site.center + Vector3(offset.x + jitter.x, 0.0, offset.y + jitter.y)
			if not world.terrain.chunks.has(world.terrain._chunk_key(home)): continue
			var distance := Vector2(home.x - focus.x, home.z - focus.z).length_squared()
			var existing = guards.get(id)
			if is_instance_valid(existing) and not existing.is_queued_for_deletion():
				if distance <= RETAIN_RADIUS * RETAIN_RADIUS: retained[id] = true
			elif distance <= SPAWN_RADIUS * SPAWN_RADIUS:
				home.y = world.terrain.height_at(home.x, home.z) + 0.10
				candidates.append({"id": id, "site": site, "home": home, "weapon": post[1], "distance": distance})
	for id: String in guards.keys():
		if retained.has(id): continue
		var guard = guards[id]
		if is_instance_valid(guard): guard.queue_free()
		guards.erase(id)
	candidates.sort_custom(func(a: Dictionary, b: Dictionary):
		return a.id < b.id if a.distance == b.distance else a.distance < b.distance)
	for candidate in candidates:
		if guards.size() >= RESIDENT_LIMIT: break
		_spawn(candidate)


func _spawn(candidate: Dictionary) -> void:
	var guard := Guard.new()
	guard.world = world
	guard.id = candidate.id
	guard.weapon = candidate.weapon
	guard.position = candidate.home
	guard.site_center = candidate.site.center
	guard.site_radius = candidate.site.radius
	guard.square_site = candidate.site.square
	add_child(guard)
	guards[guard.id] = guard
