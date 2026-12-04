extends RefCounted

# Scripted journeys use compass waypoints. Project their routed input into
# the live view so they can follow the same roads as the camera turns indoors.
class RouteInput extends RefCounted:
	var source: RefCounted
	var camera: Camera3D
	var guard_held: bool:
		get: return source.guard_held

	func movement() -> Vector2:
		return screen_direction(source.movement())

	func look() -> Vector2:
		return screen_direction(source.look())

	func screen_direction(direction: Vector2) -> Vector2:
		var right := camera.global_basis.x
		var back := right.cross(Vector3.UP)
		var world := Vector3(direction.x, 0.0, direction.y)
		return Vector2(world.dot(right), world.dot(back))


static func use_for(player: CharacterBody3D) -> void:
	if player.router is RouteInput: return
	var steering := RouteInput.new()
	steering.source = player.router
	steering.camera = player.camera
	player.router = steering
