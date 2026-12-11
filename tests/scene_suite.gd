extends SceneTree

const App = preload("res://src/app/main.gd")
const CameraRouteInput = preload("res://tests/camera_route_input.gd")
var failures: Array[String] = []
var checks = 0
var app: Node

func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures.append(description)
		printerr("FAIL · " + description)

func _initialize() -> void:
	call_deferred("run")

func frames(count: int) -> void:
	for index in count: await physics_frame

func check_screen_controls(player: CharacterBody3D) -> void:
	var start := player.position
	var yaw := player.rotation.y
	var old_emulation: bool = app.router.emulation
	var camera: Camera3D = player.camera
	app.router.emulation = true
	app.router.emulated_keys[KEY_RIGHT] = true
	await frames(3)
	check(player.facing_direction().dot(camera.global_basis.x) > 0.999
		and player.position.distance_to(start) < 0.05, "right-stick input aims toward screen-right from rest")
	app.router.clear()
	app.router.emulated_keys[KEY_W] = true
	await frames(18)
	var displacement := player.position - start
	var forward := -camera.global_basis.z
	check(Vector2(displacement.x, displacement.z).length() > 0.5
		and Vector2(displacement.x, displacement.z).normalized().dot(Vector2(forward.x, forward.z).normalized()) > 0.999,
		"forward input moves consistently toward the top of the oblique view")
	app.router.clear()
	app.router.emulation = old_emulation
	player.position = start
	player.rotation.y = yaw
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	await frames(3)

func choose(id: StringName) -> bool:
	for button in app.menu_buttons:
		if button.name == id:
			button.grab_focus()
			app._route("ui_accept")
			return true
	return false

func page_contains(needle: String) -> bool:
	for label in app.modal_root.find_children("*", "Label", true, false):
		if label.text.replace("’", "'").contains(needle.replace("’", "'")):
			return true
	return false

func check_title_ui() -> void:
	# Let deferred focus and container layout settle: title copy must not be
	# scrolled above the viewport when its first controller button is focused.
	await process_frame
	await process_frame
	var intro: Label
	for label in app.modal_root.find_children("*", "Label", true, false):
		if label.text.contains("Three days ago"):
			intro = label
			break
	var scrolls = app.modal_root.find_children("*", "ScrollContainer", true, false)
	check(intro != null and not scrolls.is_empty(), "title has its introductory text and scroll region")
	if intro != null and not scrolls.is_empty():
		var text_area: Rect2 = intro.get_global_rect()
		var view: Rect2 = root.get_visible_rect()
		var visible = view.grow(1.0).encloses(text_area)
		var ancestor = intro.get_parent()
		while ancestor != null:
			if ancestor is ScrollContainer:
				visible = visible and ancestor.get_global_rect().grow(1.0).encloses(text_area)
			ancestor = ancestor.get_parent()
		check(visible and scrolls[0].scroll_vertical == 0, "title introduction is fully visible on first opening")
	check(app.menu_buttons.size() > 1 and root.gui_get_focus_owner() == app.menu_buttons[0], "title initially focuses its first action")
	if app.menu_buttons.size() > 1:
		var old_emulation: bool = app.router.emulation
		app.router.emulation = false
		var event = InputEventKey.new()
		event.physical_keycode = KEY_DOWN
		event.pressed = true
		app._input(event)
		check(root.gui_get_focus_owner() == app.menu_buttons[1], "keyboard moves focus between title actions")
		app.router.emulation = true
		event = InputEventKey.new()
		event.physical_keycode = KEY_UP
		event.pressed = true
		app._input(event)
		check(root.gui_get_focus_owner() == app.menu_buttons[0], "controller emulation moves focus between title actions")
		# The opening stays at the story, but later focus changes must bring
		# actions into view if enlarged text makes the title scrollable.
		app._move_focus(-1)
		await process_frame
		await process_frame
		var last = app.menu_buttons[-1]
		check(root.gui_get_focus_owner() == last and scrolls[0].get_global_rect().grow(1.0).encloses(last.get_global_rect()), "title keeps the selected action visible when navigating")
		app._move_focus(1)
		await process_frame
		app.router.clear()
		app.router.emulation = old_emulation

func check_journal_tracking_ui() -> void:
	var saved: Dictionary = app.session.data.duplicate(true)
	var old_autosave: bool = app.autosave_pending
	var old_source: String = app.router.source
	var old_device: int = app.router.active_device
	var old_emulation: bool = app.router.emulation
	# Earlier fixtures enable controller emulation; exercise the actual keyboard
	# and controller routing paths rather than the emulation-only key map.
	app.router.emulation = false
	app.session.unlock_quest("side/ferry")
	app.session.data.discovered.erase("ferryman")
	app._character_menu(2)
	await process_frame
	await process_frame
	var scrolls = app.modal_root.find_children("*", "ScrollContainer", true, false)
	check(not scrolls.is_empty() and scrolls[0].scroll_vertical == 0 and scrolls[0].follow_focus, "first journal opening starts at the top and continues following focus")
	check(page_contains("Main quests") and page_contains("Side quests"), "journal distinguishes main and side quests")
	var side = app.modal_root.find_child("QuestButton_side_ferry", true, false)
	check(side is Button, "unlocked side quest offers a track button")
	if side is Button:
		side.grab_focus()
		var key = InputEventKey.new()
		key.physical_keycode = KEY_ENTER
		key.pressed = true
		var command: String = app.router.parse(key, true)
		app._route(command)
		check(command == "ui_accept" and app.session.tracked_quest_id() == "side/ferry" and app.autosave_pending, "keyboard can select a side quest and queue its save")
		await process_frame
		await process_frame
		var selected = app.modal_root.find_child("QuestButton_side_ferry", true, false)
		check(selected is Button and root.gui_get_focus_owner() == selected, "journal keeps keyboard/controller focus on the newly tracked side quest")
		check(app.minimap.visible_quest_marker().is_empty(), "minimap does not mark undiscovered side quest target")
		var slot: String = app.store.new_slot()
		check(app.store.save_session(app.session, slot), "selected journal quest saves while menu is open")
		var restored = app.store.load_session(slot)
		check(restored != null and restored.tracked_quest_id() == "side/ferry", "quest selected in the journal survives save/load")
		app.session.discover("ferryman")
		var mini_marker: Dictionary = app.minimap.visible_quest_marker()
		app._character_menu(4)
		var full_marker: Dictionary = app.current_map.visible_quest_marker()
		check(mini_marker.get("id", "") == "ferryman" and full_marker.get("id", "") == "ferryman" and mini_marker.position.is_equal_approx(full_marker.position), "minimap and full map show the same discovered tracked target")
		await process_frame
		await process_frame
		var map: Control = app.current_map
		var pointer := InputEventMouseMotion.new()
		pointer.position = map.get_global_transform_with_canvas() * map.point(full_marker.position)
		pointer.global_position = pointer.position
		root.push_input(pointer, true)
		await process_frame
		await process_frame
		check(map.inspection.text == full_marker.name, "the district map names the focused ferry below the terrain")
		pointer.position = Vector2(1, 1)
		pointer.global_position = pointer.position
		root.push_input(pointer, true)
		await process_frame
		await process_frame
		check(map.inspection.text == map.inspection.HINT, "leaving the district map clears the name after idle frames")
	app._character_menu(2)
	var main = app.modal_root.find_child("QuestButton_main_receipt", true, false)
	check(main is Button, "main quest offers a track button")
	if main is Button:
		main.grab_focus()
		var button = InputEventJoypadButton.new()
		button.device = 0
		button.button_index = JOY_BUTTON_A
		button.pressed = true
		app.router.active_device = 0
		var command: String = app.router.parse(button, true)
		app._route(command)
		check(command == "ui_accept" and app.session.tracked_quest_id() == "main/receipt", "controller can select the main quest")
	app.session.data = saved
	app.autosave_pending = old_autosave
	app.router.active_device = old_device
	app.router.source = old_source
	app.router.emulation = old_emulation
	app._close()
	await process_frame

func skinned_geometry(model: Node) -> Vector2i:
	var geometry := Vector2i.ZERO
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if part.skin == null: continue
		var mesh := part.mesh as ArrayMesh
		for surface in mesh.get_surface_count():
			geometry += Vector2i(mesh.surface_get_array_len(surface), mesh.surface_get_array_index_len(surface))
	return geometry

func check_avatar(player: CharacterBody3D, model_name: String) -> void:
	var model: Node = player.avatar.get_child(0)
	check(model.scene_file_path.ends_with("/" + model_name + ".glb"), "the " + model_name + " model is selected for the calling")
	var skeleton = model.get_node_or_null("Rig_Medium/Skeleton3D")
	check(skeleton is Skeleton3D and skeleton.find_bone("root") >= 0, "the character has an imported skeleton")
	var skinned_meshes := model.find_children("*", "MeshInstance3D", true, false).filter(func(mesh): return mesh.skin != null)
	check(not skinned_meshes.is_empty(), "the visible character mesh is skinned")
	check(skinned_meshes.size() == 1 and skinned_meshes[0].material_overlay != null,
		"the avatar uses one skinned mesh with its occlusion passes")
	var source := (load(model.scene_file_path) as PackedScene).instantiate()
	check(skinned_geometry(model) == skinned_geometry(source), "avatar batching retains all source vertices and indices")
	source.free()
	check(player.weapon.get_parent() is BoneAttachment3D and player.weapon.get_parent().bone_name == "handslot.r", "the equipped weapon follows the hand bone")
	check(player.animator.has_animation("Idle_A") and player.animator.has_animation("Walking_A") and player.animator.has_animation("Running_A"), "idle and locomotion clips are imported")

func check_npc_models() -> void:
	var models = {}
	for role in ["innkeeper", "carter", "reeve", "miller", "ferryman", "officer", "keeper", "recipient"]:
		check(app.world.npcs.has(role), "NPC exists: " + role)
		if not app.world.npcs.has(role): continue
		var actor: Node3D = app.world.npcs[role].node
		var visual = actor.get_node_or_null("NpcVisual")
		check(visual != null and visual.get_child_count() > 0, "NPC has an imported visual: " + role)
		if visual == null or visual.get_child_count() == 0: continue
		var model: Node = visual.get_child(0)
		check(model.scene_file_path.ends_with(".glb"), "NPC uses an imported character model: " + role)
		models[model.scene_file_path] = true
		var meshes = model.find_children("*", "MeshInstance3D", true, false)
		check(meshes.any(func(mesh): return mesh.skin != null), "NPC model has a skinned mesh: " + role)
		check(meshes.size() == 1 and meshes[0].get_active_material(0) != meshes[0].mesh.surface_get_material(0),
			"the batched NPC retains its personal tint: " + role)
		var animator = model.get_node_or_null("AnimationPlayer")
		check(animator is AnimationPlayer and animator.current_animation == "Idle_A" and animator.is_playing(), "NPC plays idle animation: " + role)
	check(models.size() >= 4, "NPC roles use several distinct character models")

func check_heart_hud() -> void:
	var meter = app.hearts
	check(is_instance_valid(meter) and meter.is_visible_in_tree() and meter.mouse_filter == Control.MOUSE_FILTER_IGNORE, "heart HUD is visible without intercepting input")
	check(meter.health_quarters == 12 and meter.max_quarters == 12, "heart HUD begins with three full hearts")
	var before_hp: int = app.session.data.hp
	var before_max: int = app.session.data.max_hearts
	app.session.data.hp = 9
	await process_frame
	await process_frame
	check(meter.health_quarters == 9 and meter.max_quarters == 12, "heart HUD follows quarter-heart damage")
	app.session.data.max_hearts = 5
	app.session.data.hp = 17
	await process_frame
	await process_frame
	check(meter.health_quarters == 17 and meter.max_quarters == 20, "heart HUD supports additional hearts")
	# Verify the requested depletion sequence as visible red quadrants. Godot's
	# screen y axis points down: NW is left/top and SE is right/bottom.
	var fills = [[], ["nw"], ["nw", "sw"], ["nw", "sw", "se"], ["nw", "sw", "se", "ne"]]
	for amount in range(5):
		check(meter._filled_quadrants(amount) == fills[amount], "heart red quadrants at %d quarters" % amount)
	var square = PackedVector2Array([Vector2(0, 0), Vector2(4, 0), Vector2(4, 4), Vector2(0, 4)])
	for item in [["nw", Vector2(0, 0)], ["ne", Vector2(2, 0)], ["sw", Vector2(0, 2)], ["se", Vector2(2, 2)]]:
		var polygon: PackedVector2Array = meter._quadrant_polygon(square, Vector2(2, 2), item[0])
		var minimum = Vector2(INF, INF)
		var maximum = Vector2(-INF, -INF)
		for vertex in polygon:
			minimum = Vector2(minf(minimum.x, vertex.x), minf(minimum.y, vertex.y))
			maximum = Vector2(maxf(maximum.x, vertex.x), maxf(maximum.y, vertex.y))
		check(polygon.size() >= 3 and minimum.is_equal_approx(item[1]) and maximum.is_equal_approx(item[1] + Vector2(2, 2)), "heart quadrant is clipped to the correct region: " + item[0])
	meter.set_health(9, 12)
	check(meter._heart_amount(0) == 4 and meter._heart_amount(1) == 4 and meter._heart_amount(2) == 1, "damage depletes the rightmost heart first")
	meter.set_health(8, 12)
	check(meter._heart_amount(1) == 4 and meter._heart_amount(2) == 0, "depleting a full heart preserves earlier hearts")
	app.session.data.max_hearts = before_max
	app.session.data.hp = before_hp
	await process_frame
	await process_frame

func check_surface_minimap() -> void:
	var map = app.minimap
	check(is_instance_valid(map) and map.get_parent() == app.hud and map.is_visible_in_tree(), "minimap appears with the gameplay HUD")
	check(map.mouse_filter == Control.MOUSE_FILTER_IGNORE and map.size.x > 0 and map.size.y > 0, "minimap does not intercept pointer input and has a visible size")
	var player = app.world.player
	var old_position: Vector3 = player.global_position
	var old_rotation: float = player.rotation.y
	var landmark = old_position + Vector3(8, 0, -10)
	var first: Vector2 = map.point(landmark)
	check(map.point(old_position).is_equal_approx(map.size / 2.0), "minimap centers the live player")
	player.global_position = old_position + Vector3(4, 0, 3)
	var shifted: Vector2 = map.point(landmark)
	check(shifted.x < first.x and shifted.y < first.y and map.point(player.global_position).is_equal_approx(map.size / 2.0), "minimap follows live player movement")
	player.rotation.y += PI / 2
	check(map.point(landmark).is_equal_approx(shifted), "minimap remains north-up when the player turns")
	player.global_position = old_position
	player.rotation.y = old_rotation
	var saved: Array = app.session.data.discovered.duplicate()
	app.session.data.discovered = ["inn"]
	var ids = map.visible_landmarks().map(func(item): return item.id)
	check("inn" in ids and "fane" not in ids and "fort" not in ids, "surface minimap omits undiscovered places")
	app.session.discover("fort")
	ids = map.visible_landmarks().map(func(item): return item.id)
	check("fort" in ids, "surface minimap includes a newly discovered fort")
	app.session.data.discovered = saved
	var bounds: Rect2 = map.map_rect().grow(-2.0)
	var clipped: PackedVector2Array = map._clip_line(bounds.position - Vector2(20, -10), bounds.end + Vector2(20, -10), bounds)
	check(clipped.size() == 2 and bounds.grow(0.001).has_point(clipped[0]) and bounds.grow(0.001).has_point(clipped[1]), "minimap clips roads to its interior")
	check(map._clip_line(bounds.position - Vector2(30, 30), bounds.position - Vector2(10, 10), bounds).is_empty(), "minimap omits roads outside its interior")

func check_town_buildings() -> void:
	var buildings = get_nodes_in_group("town_buildings")
	var inns = get_nodes_in_group("enterable_inn")
	check(buildings.size() == app.world.SettlementLayout.house_centers(app.session.manifest).size(), "every reserved settlement building has a Kenney assembly")
	check(inns.size() == 1, "exactly one town building has an enterable inn")
	var complete = true
	var textured = true
	var doors_match = true
	var roles = {}
	for building in buildings:
		var kit = building.get_node_or_null("KenneyTownKit")
		if kit == null or not kit.scale.is_equal_approx(Vector3.ONE * 3.0):
			complete = false
			continue
		var paths = {}
		for piece in kit.get_children():
			if not piece.scene_file_path.begins_with("res://assets/scenery/kenney-town/"):
				complete = false
				continue
			paths[piece.scene_file_path.get_file()] = true
			for mesh in piece.find_children("*", "MeshInstance3D", true, false):
				for surface in mesh.mesh.get_surface_count():
					var mat = mesh.get_active_material(surface)
					if not mat is BaseMaterial3D or mat.albedo_texture == null: textured = false
		roles[str(paths.keys())] = true
		# At body height the inn's actual threshold must be open while all other
		# houses remain closed. Test the collision, not just the visible door.
		var a = building.global_position + Vector3(0, 1.15, 7.2)
		var b = building.global_position + Vector3(0, 1.15, 6.2)
		var hit = app.world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))
		if hit.is_empty() != building.is_in_group("enterable_inn"): doors_match = false
	check(complete, "all buildings use consistently scaled Kenney pieces")
	check(textured, "Kenney building materials retain their shared colour-map texture")
	check(doors_match, "the inn doorway is open and other building doors are physically closed")
	check(roles.size() >= 3, "town buildings use several role-specific or seeded designs")

func check_inn_interactions() -> void:
	var player = app.world.player
	var original_position: Vector3 = player.position
	var original_rotation: float = player.rotation.y
	var targets = {}
	for area in app.world.geometry.find_children("*", "Area3D", true, false):
		if not area.has_meta("interaction"): continue
		var id = str(area.get_meta("interaction").id)
		if id in ["innkeeper", "ledger"]: targets[id] = area
	for id in ["innkeeper", "ledger"]:
		var reached = false
		if targets.has(id):
			var area: Area3D = targets[id]
			for offset in [Vector3(0, 0, 1.7), Vector3(1.7, 0, 0), Vector3(-1.7, 0, 0), Vector3(0, 0, -1.7)]:
				player.position = Vector3(area.global_position.x, 0.1, area.global_position.z) + offset
				player.rotation.y = atan2(offset.x, offset.z)
				var query = PhysicsShapeQueryParameters3D.new()
				query.shape = player.capsule
				query.transform = Transform3D(Basis.IDENTITY, player.global_position + Vector3.UP * 0.9)
				query.collision_mask = 1
				query.exclude = [player.get_rid()]
				if not app.world.get_world_3d().direct_space_state.intersect_shape(query).is_empty(): continue
				if app.world.focused().get("id") != id: continue
				app._route("interact")
				reached = app.modal == ("dialogue" if id == "innkeeper" else "evidence")
				if not app.modal.is_empty(): app._close()
				if reached: break
		check(reached, "inn " + id + " is reachable and interactive from unblocked ground")
	player.position = original_position
	player.rotation.y = original_rotation

func mesh_opacity(mesh: MeshInstance3D, alpha: float) -> bool:
	if not mesh.visible or mesh.mesh == null or mesh.mesh.get_surface_count() == 0: return false
	for surface in mesh.mesh.get_surface_count():
		var mat = mesh.material_override if mesh.material_override != null else mesh.get_active_material(surface)
		if not mat is BaseMaterial3D or absf(mat.albedo_color.a - alpha) > 0.01: return false
		if alpha < 1.0 and mat.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA: return false
	return true

func opaque_inn_roof() -> bool:
	var batches: Array = app.world.inn_roof_batches
	var pieces: Array = app.world.inn_roofs.filter(func(roof): return roof.has_meta("town_batch"))
	if batches.is_empty() or pieces.is_empty(): return false
	for batch: MultiMeshInstance3D in batches:
		var instances := batch.multimesh
		var material := batch.material_override as BaseMaterial3D
		if not batch.is_visible_in_tree() or instances == null or instances.mesh == null or material == null: return false
		if not is_equal_approx(material.albedo_color.a, 1.0) or material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: return false
		var originals := pieces.filter(func(roof): return roof.mesh == instances.mesh and roof.get_active_material(0) == material)
		if originals.is_empty() or originals.size() != instances.instance_count: return false
	for roof: MeshInstance3D in app.world.inn_roofs:
		if roof.has_meta("town_batch"):
			if roof.is_visible_in_tree(): return false
		elif not roof.is_visible_in_tree() or not mesh_opacity(roof, 1.0):
			return false
	return true

func group_opacity(group: Node, alpha: float) -> bool:
	var meshes = group.find_children("*", "MeshInstance3D", true, false)
	if meshes.is_empty(): return false
	return meshes.all(func(mesh): return mesh_opacity(mesh, alpha))

func check_fort_wall_ground_clearance() -> void:
	# Compare the actual imported, transformed triangles with the grass slab;
	# the visible base planes previously lay exactly on the grass at y=0.
	var forts = get_nodes_in_group("fort_site")
	check(forts.size() == 1, "fort exists for ground-clearance inspection")
	if forts.size() != 1: return
	var kit = forts[0].get_node_or_null("CastleWalls")
	var ground = app.world.geometry.get_node_or_null("EastTerrain") as MeshInstance3D
	check(kit != null and ground != null, "fort wall kit and grass ground exist")
	if kit == null or ground == null: return
	var fort: Vector3 = app.world.FORT_CENTER
	var ground_top: float = app.world.terrain_height(fort.x, fort.z)
	var wall_pieces = 0
	var tower_pieces = 0
	var floor_triangles = 0
	var coplanar_triangles = 0
	var materials_retained = true
	for piece in kit.get_children():
		var path: String = piece.scene_file_path
		if absf(piece.position.y) > 0.0001: continue
		if path.ends_with("/wall.glb"): wall_pieces += 1
		elif path.ends_with("/tower-square-mid-windows.glb"): tower_pieces += 1
		else: continue
		for visual in piece.find_children("*", "MeshInstance3D", true, false):
			for surface in visual.mesh.get_surface_count():
				var material = visual.get_active_material(surface)
				if not material is BaseMaterial3D or material.albedo_texture == null: materials_retained = false
				var arrays = visual.mesh.surface_get_arrays(surface)
				var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
				for i in range(0, indices.size(), 3):
					var a: Vector3 = visual.global_transform * vertices[indices[i]]
					var b: Vector3 = visual.global_transform * vertices[indices[i + 1]]
					var c: Vector3 = visual.global_transform * vertices[indices[i + 2]]
					if maxf(a.y, maxf(b.y, c.y)) - minf(a.y, minf(b.y, c.y)) > 0.0001: continue
					if absf(a.y - ground_top) < 0.001: coplanar_triangles += 1
					if absf(a.y - (ground_top + 0.08)) < 0.001: floor_triangles += 1
	check(wall_pieces > 0 and tower_pieces == 6, "fort perimeter walls, corner towers and gatehouse bases are inspected")
	check(floor_triangles > 0 and coplanar_triangles == 0, "fort wall and tower base triangles render above the grass")
	check(materials_retained, "lifted fort wall meshes retain their textured materials")

func tower_overhead_count(mesh: Mesh) -> int:
	var count = 0
	for surface in mesh.get_surface_count():
		var arrays = mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for i in range(0, indices.size(), 3):
			var a = vertices[indices[i]]
			var b = vertices[indices[i + 1]]
			var c = vertices[indices[i + 2]]
			if minf(a.y, minf(b.y, c.y)) > 0.75 and maxf(a.y, maxf(b.y, c.y)) - minf(a.y, minf(b.y, c.y)) < 0.0001: count += 1
	return count

func check_watchtower_traversal() -> void:
	var towers = get_nodes_in_group("castle_watchtower")
	check(towers.size() >= 2, "both small castle watchtowers exist")
	var player = app.world.player
	var original_position: Vector3 = player.position
	var original_velocity: Vector3 = player.velocity
	player.set_physics_process(false)
	for tower in towers:
		var label: String = str(tower.global_position)
		check(not tower.roof_parts.is_empty(), "watchtower has roof groups: " + label)
		player.global_position = tower.global_position + Vector3(0, 0.1, 3.5)
		await process_frame
		await process_frame
		check(tower.roof_parts.all(func(roof): return group_opacity(roof, 1.0)), "watchtower roof opaque outside: " + label)
		var roof_mesh: MeshInstance3D = tower.roof_parts[0].find_children("*", "MeshInstance3D", true, false)[0]
		var original_override = roof_mesh.get_surface_override_material(0)
		var original_arch_override = tower.arch_mesh.get_surface_override_material(0)
		check(tower_overhead_count(tower.arch_mesh.mesh) > 0 and mesh_opacity(tower.arch_mesh, 1.0), "tower arch contains an opaque upper floor outside: " + label)
		# Sweep the actual capsule through the entrance, rather than checking
		# just an opening's nominal width or a ray through its centre.
		var inward = player.move_and_collide(Vector3(0, 0, -3.0))
		check(inward == null and player.global_position.z < tower.global_position.z + 0.6, "player capsule enters watchtower: " + label)
		await process_frame
		await process_frame
		check(tower.roof_parts.all(func(roof): return group_opacity(roof, 0.2)), "watchtower roof fades inside: " + label)
		check(mesh_opacity(tower.arch_mesh, 0.2), "tower shell and its built-in ceiling become translucent inside: " + label)
		var outward = player.move_and_collide(Vector3(0, 0, 3.0))
		check(outward == null and player.global_position.z > tower.global_position.z + 3.0, "player capsule exits watchtower: " + label)
		await process_frame
		await process_frame
		check(tower.roof_parts.all(func(roof): return group_opacity(roof, 1.0)) and mesh_opacity(tower.arch_mesh, 1.0) and tower.arch_mesh.get_surface_override_material(0) == original_arch_override and roof_mesh.get_surface_override_material(0) == original_override, "watchtower materials and ceiling restore outside: " + label)
	player.position = original_position
	player.velocity = original_velocity
	player.set_physics_process(true)

func check_fort_traversal() -> void:
	var forts = get_nodes_in_group("fort_site")
	check(forts.size() == 1, "one playable fort exists")
	if forts.size() != 1: return
	var player = app.world.player
	var center: Vector3 = forts[0].global_position
	var old_position: Vector3 = player.position
	var old_velocity: Vector3 = player.velocity
	player.set_physics_process(false)
	var half: float = app.world.FORT_HALF
	player.global_position = center + Vector3(0, 0.1, half + 5)
	await process_frame
	await process_frame
	check(not app.world.fort_south_walls.is_empty() and app.world.fort_south_walls.all(func(wall): return mesh_opacity(wall, 1.0)), "fort approach walls are opaque outside")
	var entry = player.move_and_collide(Vector3(0, 0, -10))
	check(entry == null and player.global_position.z < center.z + half, "player capsule passes through the fort gate")
	await process_frame
	await process_frame
	check(app.world.fort_south_walls.all(func(wall): return mesh_opacity(wall, 0.2)), "south fort walls fade to reveal the player inside")
	var exit = player.move_and_collide(Vector3(0, 0, 10))
	check(exit == null and player.global_position.z > center.z + half, "player capsule can leave through the fort gate")
	await process_frame
	await process_frame
	check(app.world.fort_south_walls.all(func(wall): return mesh_opacity(wall, 1.0)), "south fort walls restore outside")
	player.global_position = center + Vector3(10, 0.1, half + 3)
	var wall_hit = player.move_and_collide(Vector3(0, 0, -6))
	check(wall_hit != null, "intact fort wall blocks the actual player capsule")
	player.position = old_position
	player.velocity = old_velocity
	player.set_physics_process(true)

func check_fort_buildings() -> void:
	var buildings = get_nodes_in_group("fort_building")
	check(buildings.size() == 2 and app.world.fort_building_roofs.size() == 2, "fort contains enterable barracks and stores")
	var player = app.world.player
	var old_position: Vector3 = player.position
	var old_velocity: Vector3 = player.velocity
	player.set_physics_process(false)
	for record in app.world.fort_building_roofs:
		var center: Vector3 = record.center
		var label = str(center)
		check(not record.meshes.is_empty(), "fort building has roof meshes: " + label)
		player.global_position = center + Vector3(0, 0.1, 7)
		await process_frame
		await process_frame
		check(record.meshes.all(func(roof): return mesh_opacity(roof, 1.0)), "fort building roof opaque outside: " + label)
		var inward = player.move_and_collide(Vector3(0, 0, -5))
		check(inward == null and player.global_position.z < center.z + 4.2, "player capsule enters fort building: " + label)
		await process_frame
		await process_frame
		check(record.meshes.all(func(roof): return mesh_opacity(roof, 0.08)), "fort building roof fades inside: " + label)
		var outward = player.move_and_collide(Vector3(0, 0, 5))
		check(outward == null and player.global_position.z > center.z + 5, "player capsule exits fort building: " + label)
		await process_frame
		await process_frame
		check(record.meshes.all(func(roof): return mesh_opacity(roof, 1.0)), "fort building roof restores outside: " + label)
	player.position = old_position
	player.velocity = old_velocity
	player.set_physics_process(true)

func check_castle_road_connectivity() -> void:
	var roads: Array = app.world.road_paths
	var edges: Array = []
	for i in roads.size(): edges.append([])
	for i in roads.size():
		for j in range(i + 1, roads.size()):
			if road_touches_road(roads[i], roads[j]):
				edges[i].append(j)
				edges[j].append(i)
	# Crossing decks are physical roads rather than generated road meshes.
	for id in ["bridge", "causeway", "footbridge"]:
		var crossing: Vector3 = app.Session.Generator.position(app.session.manifest, id)
		for west in road_indices_at(crossing + Vector3(-17, 0, 0)):
			for east in road_indices_at(crossing + Vector3(17, 0, 0)):
				edges[west].append(east)
				edges[east].append(west)
	var inn: Vector3 = app.Session.Generator.position(app.session.manifest, "inn") + Vector3(0, 0, -0.5)
	var reached = {}
	var pending = road_indices_at(inn)
	while not pending.is_empty():
		var i: int = pending.pop_back()
		if reached.has(i): continue
		reached[i] = true
		pending.append_array(edges[i])
	for site in get_nodes_in_group("castle_watchtower"):
		var threshold: Vector3 = site.global_position + Vector3(0, 0, 1.7)
		check(road_indices_at(threshold).any(func(index): return reached.has(index)), "watchtower door connects to the inn road network: " + str(site.global_position))
	for site in get_nodes_in_group("fort_building"):
		var threshold: Vector3 = site.global_position + Vector3(0, 0, 4.5)
		check(road_indices_at(threshold).any(func(index): return reached.has(index)), "fort building door connects to the inn road network: " + str(site.global_position))
	for point in [app.world.FORT_CENTER + Vector3(0, 0, app.world.FORT_HALF), Vector3(150, 0, 103)]:
		check(road_indices_at(point).any(func(index): return reached.has(index)), "fort gate and yard connect to the inn road network: " + str(point))

# Compare actual rendered tops and collider tops in the generated surface scene.
# This catches coplanar floors without changing capsule traversal or save poses.
func check_surface_slab(center: Vector3, size: Vector3, description: String, exposed: bool = true) -> void:
	var slab: MeshInstance3D
	var ground = app.world.geometry.get_node_or_null("WestTerrain" if center.x < 0 else "EastTerrain") as MeshInstance3D
	for candidate in app.world.geometry.find_children("*", "MeshInstance3D", true, false):
		if not candidate.mesh is BoxMesh: continue
		var dimensions: Vector3 = candidate.mesh.size
		var point: Vector3 = candidate.global_position
		if candidate.name == "SurfaceSlab" and dimensions.is_equal_approx(size) and absf(point.x - center.x) < 0.01 and absf(point.z - center.z) < 0.01:
			slab = candidate
	check(slab != null and ground != null, description + " and underlying ground exist")
	if slab == null or ground == null: return
	var ground_top: float = app.world.terrain_height(center.x, center.z)
	if exposed:
		var visual_top = slab.global_position.y + slab.mesh.size.y / 2
		check(slab.visible and visual_top >= ground_top + 0.075, description + " renders above the terrain")
	else:
		check(not slab.visible, description + " is hidden beneath the Fane flagstones")
	var colliders = slab.find_children("*", "CollisionShape3D", true, false)
	check(colliders.size() == 1 and colliders[0].shape is BoxShape3D, description + " retains its collision box")
	if colliders.size() == 1 and colliders[0].shape is BoxShape3D:
		var collision_top = colliders[0].global_position.y + colliders[0].shape.size.y / 2
		check(absf(collision_top - ground_top) < 0.001, description + " collision remains at ground level")

func mesh_bounds_in(ancestor: Node3D, visual: Node) -> AABB:
	var result = AABB()
	var first = true
	for mesh in visual.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null: continue
		var relative: Transform3D = ancestor.global_transform.affine_inverse() * mesh.global_transform
		var bounds: AABB = relative * mesh.mesh.get_aabb()
		result = bounds if first else result.merge(bounds)
		first = false
	return result

func check_grass_ground() -> void:
	var west = app.world.geometry.get_node_or_null("WestTerrain") as MeshInstance3D
	var east = app.world.geometry.get_node_or_null("EastTerrain") as MeshInstance3D
	check(west != null and east != null, "both landscape banks remain present")
	if west == null or east == null: return
	check(west.material_override is ShaderMaterial and west.material_override == east.material_override, "both banks share the dedicated grass material")
	for ground in [west, east]:
		var shapes = ground.find_children("*", "CollisionShape3D", true, false)
		check(shapes.size() == 1 and shapes[0].shape is ConcavePolygonShape3D, "terrain mesh has matching collision")

func check_curved_river() -> void:
	var world = app.world
	var river = world.River
	var profile: Dictionary = world.river_profile
	var water = world.geometry.get_node_or_null("RiverWater") as MeshInstance3D
	var banks = world.geometry.get_node_or_null("RiverBanks") as MeshInstance3D
	check(not profile.is_empty() and water != null and banks != null, "curved river water and banks exist")
	if profile.is_empty() or water == null or banks == null: return
	var sample_rows: Array = profile.rows
	var varied = false
	var valid = sample_rows.size() == world.Terrain.Z_STEPS + 1
	var seam_match = true
	var water_flat = true
	var arrays = water.mesh.surface_get_arrays(0)
	var water_vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var west = world.geometry.get_node("WestTerrain") as MeshInstance3D
	var east = world.geometry.get_node("EastTerrain") as MeshInstance3D
	var west_vertices: PackedVector3Array = west.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var east_vertices: PackedVector3Array = east.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for i in sample_rows.size():
		var edges: Vector2 = sample_rows[i]
		if absf((edges.x + edges.y) * 0.5) > 0.5 or absf(edges.y - edges.x - 28.0) > 0.5: varied = true
		if edges.x >= edges.y or water_vertices.size() < (i + 1) * 2: valid = false; continue
		var left: Vector3 = west_vertices[i * (world.Terrain.X_STEPS + 1) + world.Terrain.X_STEPS]
		var right: Vector3 = east_vertices[i * (world.Terrain.X_STEPS + 1)]
		if absf(left.x - edges.x) > 0.001 or absf(right.x - edges.y) > 0.001 or absf(left.y) > 0.001 or absf(right.y) > 0.001: seam_match = false
		if absf(water_vertices[i*2].x - left.x) > 0.001 or absf(water_vertices[i*2+1].x - right.x) > 0.001: seam_match = false
		if absf(water_vertices[i*2].y - water_vertices[0].y) > 0.001 or absf(water_vertices[i*2+1].y - water_vertices[0].y) > 0.001: water_flat = false
	check(valid and varied, "river banks vary naturally and retain ordered widths")
	check(river.create(app.session.manifest) == profile and river.create(world.Generator.make("00000001")).rows != sample_rows, "river bends are repeatable and vary with the seed")
	check(seam_match, "water edges match the flat collision terrain banks at every row")
	check(water_flat, "demo river water stays level along the whole reach")
	var crossings_flat = true
	for id in ["bridge", "causeway", "footbridge"]:
		var crossing: Vector3 = world.Generator.position(app.session.manifest, id)
		for offset in [-10.0, 0.0, 10.0]:
			var edges: Vector2 = river.edges(profile, crossing.z + offset)
			if absf(edges.x + 14.0) > 0.001 or absf(edges.y - 14.0) > 0.001: crossings_flat = false
	check(crossings_flat, "all bridge approaches retain their original bank clearances")
	# Check an actual curved section away from all bridge colliders: land has
	# physics at each shore; the river itself has no hidden ground collider.
	var bank_collision = true
	var tested = 0
	for i in range(2, sample_rows.size()-2, 4):
		var z: float = river.Z_MIN + i * river.STEP
		var close = false
		for crossing_z in profile.crossings:
			if absf(z - float(crossing_z)) < 16.0: close = true
		if close: continue
		var edges: Vector2 = sample_rows[i]
		if absf((edges.x + edges.y) * 0.5) < 0.5: continue
		for x in [edges.x - 0.8, edges.y + 0.8]:
			var ray = PhysicsRayQueryParameters3D.create(Vector3(x, 2, z), Vector3(x, -2, z), 1)
			var hit = world.get_world_3d().direct_space_state.intersect_ray(ray)
			if hit.is_empty() or hit.position.y < -0.03 or hit.position.y > 0.06: bank_collision = false
		var middle = (edges.x + edges.y) * 0.5
		var water_ray = PhysicsRayQueryParameters3D.create(Vector3(middle, 2, z), Vector3(middle, -2, z), 1)
		if not world.get_world_3d().direct_space_state.intersect_ray(water_ray).is_empty(): bank_collision = false
		tested += 1
		if tested >= 4: break
	check(tested > 0 and bank_collision, "curved shores are solid while the river has no hidden floor")

func check_hill_terrain() -> void:
	var world = app.world
	var hills: Array = world.terrain_hills
	check(not hills.is_empty(), "seed produces gentle hills away from protected sites")
	if hills.is_empty(): return
	# The near-inn hill is intentionally cut by a flat settlement mask; find
	# a real west-to-east ascent rather than assuming its center is a summit.
	var hill: Dictionary = {}
	for candidate in hills:
		var p: Vector2 = candidate.center
		if world.terrain_height(p.x, p.y) > 2.5 and world.terrain_height(p.x, p.y) - world.terrain_height(p.x - 8.0, p.y) > 0.5:
			hill = candidate
			break
	check(not hill.is_empty(), "a hillside provides a clear physical ascent")
	if hill.is_empty(): return
	var center: Vector2 = hill.center
	var height: float = world.terrain_height(center.x, center.y)
	check(height > 2.5 and height <= 8.0, "hill has fivefold elevation")
	var ray = PhysicsRayQueryParameters3D.create(Vector3(center.x, height + 5.0, center.y), Vector3(center.x, -2.0, center.y), 1)
	var hit = world.get_world_3d().direct_space_state.intersect_ray(ray)
	check(not hit.is_empty() and absf(hit.position.y - height) < 0.03, "sampled hill height matches physical ground")
	var flat = true
	for road in world.road_paths:
		for point in road.points:
			if absf(world.terrain_height(point.x, point.z)) > 0.001: flat = false; break
	check(flat, "all road centerlines remain flat on raised terrain")
	for yard in world.settlement_yards:
		if absf(world.terrain_height(yard.center.x, yard.center.z)) > 0.001: flat = false
	check(flat, "settlement and fort yards remain flat")
	var player = world.player
	var original_position: Vector3 = player.position
	var original_velocity: Vector3 = player.velocity
	var original_ground: Vector3 = player.last_ground
	var old_emulation: bool = app.router.emulation
	var original_router: RefCounted = player.router
	CameraRouteInput.use_for(player)
	app.router.clear()
	app.router.emulation = true
	var start_x = center.x - 8.0
	player.position = Vector3(start_x, world.terrain_height(start_x, center.y) + 0.1, center.y)
	player.velocity = Vector3.ZERO
	await frames(15)
	var bottom_y: float = player.position.y
	app.router.emulated_keys[KEY_D] = true
	await frames(96)
	app.router.clear()
	check(player.position.x > start_x + 6.0 and player.position.y > bottom_y + 0.2 and player.is_on_floor(), "player walks uphill on the physical terrain")
	app.router.emulated_keys[KEY_A] = true
	await frames(102)
	app.router.clear()
	check(player.position.x < center.x - 5.0 and player.position.y < height - 0.1 and player.is_on_floor(), "player walks downhill on the physical terrain")
	player.router = original_router
	# A path on the synchronized navigation map must lead from this raised
	# ground to a real road, with neither endpoint silently projected far away.
	var nav_map: RID = world.navigation.get_navigation_map()
	for wait in 180:
		if world.navigation_ready and NavigationServer3D.map_get_iteration_id(nav_map) > 0: break
		await physics_frame
	await physics_frame
	var hill_point = Vector3(center.x, height, center.y)
	var road_point = Vector3.INF
	var best_distance = INF
	for road in world.road_paths:
		for point in road.points:
			if absf(point.x) < 20.0: continue
			var distance = Vector2(point.x - center.x, point.z - center.y).length()
			if distance < best_distance:
				best_distance = distance
				road_point = point
	var navigation_ok = false
	if world.navigation_ready and NavigationServer3D.map_get_iteration_id(nav_map) > 0 and road_point.is_finite():
		var closest_hill: Vector3 = NavigationServer3D.map_get_closest_point(nav_map, hill_point)
		var closest_road: Vector3 = NavigationServer3D.map_get_closest_point(nav_map, road_point)
		var path: PackedVector3Array = NavigationServer3D.map_get_path(nav_map, closest_hill, closest_road, true)
		navigation_ok = closest_hill.distance_to(hill_point) < 2.0 and closest_road.distance_to(road_point) < 2.0 and not path.is_empty() and path[-1].distance_to(closest_road) < 0.5
	check(navigation_ok, "synchronized navigation reaches the road from raised terrain")
	app.router.emulation = old_emulation
	player.position = original_position
	player.velocity = original_velocity
	player.last_ground = original_ground
	await frames(2)

# Check the terrain beneath actual rendered surfaces, not just road
# centerlines. A raised triangle under a flat overlay can hide its edges or
# reintroduce the earlier grass/road z-fighting regression.
func check_terrain_masks() -> void:
	var world = app.world
	var road_clear = true
	var yard_clear = true
	var nearby_road_hill = false
	var checked_roads = 0
	var checked_yards = 0
	for visual in world.geometry.find_children("*", "MeshInstance3D", true, false):
		var is_road: bool = visual.is_in_group("settlement_roads")
		var is_yard: bool = visual.is_in_group("settlement_yards")
		if not is_road and not is_yard: continue
		if visual.mesh == null: continue
		for surface in visual.mesh.get_surface_count():
			var vertices: PackedVector3Array = visual.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for vertex in vertices:
				var p: Vector3 = visual.global_transform * vertex
				var height: float = world.terrain_height(p.x, p.z)
				if is_road:
					checked_roads += 1
					if height > 0.01: road_clear = false
				else:
					checked_yards += 1
					if height > 0.01: yard_clear = false
	check(checked_roads > 0 and road_clear, "terrain stays beneath the full visible road and verge meshes")
	check(checked_yards > 0 and yard_clear, "terrain stays beneath the full settlement yard surfaces")
	var sites_clear = true
	for house in world.settlement_houses:
		for dx in [-6.0, 0.0, 6.0]:
			for dz in [-7.0, 0.0, 7.0]:
				if world.terrain_height(house.x + dx, house.z + dz) > 0.01: sites_clear = false
	var fort: Vector3 = world.FORT_CENTER
	for dx in [-21.0, 0.0, 21.0]:
		for dz in [-21.0, 0.0, 21.0]:
			if world.terrain_height(fort.x + dx, fort.z + dz) > 0.01: sites_clear = false
	check(sites_clear, "building footprints and fort remain level")
	var dressing_clear = true
	for item in world.roadside_details:
		for fraction in [-0.5, 0.0, 0.5]:
			var p: Vector3 = item.position + item.direction * float(item.length) * fraction
			if world.terrain_height(p.x, p.z) > 0.01: dressing_clear = false
	check(dressing_clear, "roadside fence, stone and plant footprints stay level")
	for road in world.road_paths:
		var points: PackedVector3Array = road.points
		for i in range(1, points.size() - 1, 3):
			var p: Vector3 = points[i]
			var tangent: Vector3 = (points[i + 1] - points[i - 1]).normalized()
			var side = Vector3(-tangent.z, 0, tangent.x)
			for direction in [-1.0, 1.0]:
				var q = p + side * direction * 15.0
				if world.terrain_height(q.x, q.z) > 0.2: nearby_road_hill = true
	check(nearby_road_hill, "raised ground can appear within 15 metres of a road")
	var start: Vector3 = app.Session.Generator.position(app.session.manifest, "inn") + Vector3(0, 0, 6)
	var nearby_start_hill = false
	for radius in [12.0, 18.0, 24.0, 26.0]:
		for n in 64:
			var angle = TAU * n / 64.0
			var p = Vector2(start.x + cos(angle) * radius, start.z + sin(angle) * radius)
			if world.terrain_height(p.x, p.y) > 0.2: nearby_start_hill = true
	check(nearby_start_hill, "raised ground is visible near the starting settlement")
	var slope_limit: float = cos(world.player.floor_max_angle)
	var all_walkable = true
	var triangles = 0
	for name in ["WestTerrain", "EastTerrain"]:
		var ground = world.geometry.get_node_or_null(name) as MeshInstance3D
		if ground == null: all_walkable = false; continue
		var arrays = ground.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for j in range(0, indices.size(), 3):
			var normal: Vector3 = (vertices[indices[j+1]] - vertices[indices[j]]).cross(vertices[indices[j+2]] - vertices[indices[j]])
			triangles += 1
			if normal.length_squared() < 0.000001 or absf(normal.normalized().y) + 0.0001 < slope_limit: all_walkable = false
	check(triangles > 0 and all_walkable, "terrain triangles stay within the player's walkable slope limit")
	var matches_collision = true
	var rays = 0
	for hill in world.terrain_hills:
		for offset in [Vector2.ZERO, Vector2(6, 0), Vector2(0, 6)]:
			var sample: Vector2 = hill.center + offset
			var height: float = world.terrain_height(sample.x, sample.y)
			if height < 0.25: continue
			var ray = PhysicsRayQueryParameters3D.create(Vector3(sample.x, height + 2.0, sample.y), Vector3(sample.x, height - 2.0, sample.y), 1)
			var hit = world.get_world_3d().direct_space_state.intersect_ray(ray)
			rays += 1
			if hit.is_empty() or absf(hit.position.y - height) > 0.03: matches_collision = false
			if rays >= 12: break
		if rays >= 12: break
	check(rays >= 6 and matches_collision, "sampled hillside heights match physical collision")

func grass_snapshot() -> Array[String]:
	var result: Array[String] = []
	var field = app.world.geometry.get_node_or_null("GrassFoliage")
	if field == null: return result
	for batch in field.get_children():
		if not batch is MultiMeshInstance3D or batch.multimesh == null: continue
		for index in batch.multimesh.instance_count:
			var transform: Transform3D = batch.multimesh.get_instance_transform(index)
			result.append(str(batch.position + transform.origin) + str(transform.basis))
	result.sort()
	return result

func check_grass_foliage() -> void:
	var field = app.world.geometry.get_node_or_null("GrassFoliage")
	check(field != null and field.get_child_count() > 1, "grass uses spatially separated batches")
	if field == null: return
	check(field.find_children("*", "CollisionObject3D", true, false).is_empty(), "decorative grass does not add collision")
	var inn = app.Session.Generator.position(app.session.manifest, "inn")
	var home_center = inn + Vector3(0, 0, -8)
	var count = 0
	for batch in field.get_children():
		if not batch is MultiMeshInstance3D or batch.multimesh == null: continue
		count += batch.multimesh.instance_count
	check(count > 0, "landscape has visible grass tufts")
	# The headless renderer does not expose uploaded instance transforms. Check
	# representative exclusion points rather than inspecting GPU-backed data.
	var reserved: Dictionary = app.world._grass_reserved_regions()
	var fane: Vector3 = app.Session.Generator.position(app.session.manifest, "fane")
	check(not app.world._grass_point_allowed(Vector2(0, 30), reserved), "river rejects grass placement")
	check(not app.world._grass_point_allowed(Vector2(home_center.x + 5, home_center.z + 5), reserved), "inn floor rejects grass placement")
	var road_covered = false
	for road in app.world.road_paths:
		var points: PackedVector3Array = road.points
		if points.size() < 3: continue
		var index = points.size() / 2
		var midpoint = Vector2(points[index].x, points[index].z)
		if absf(midpoint.x) < 20.0: continue
		var tangent = Vector2(points[index + 1].x - points[index - 1].x, points[index + 1].z - points[index - 1].z).normalized()
		var verge_point = midpoint + Vector2(-tangent.y, tangent.x) * (road.width / 2.0 + road.verge - 0.1)
		road_covered = not app.world._grass_point_allowed(midpoint, reserved) and not app.world._grass_point_allowed(verge_point, reserved)
		break
	check(road_covered, "curved road and its verge reject grass placement")
	check(not app.world._grass_point_allowed(Vector2(fane.x + 3, fane.z), reserved), "Fane entrance rejects grass placement")

# The wagon uses straight simulation routes. Measure those routes against the
# rendered curves, leaving space for the wagon's approximately 1.95m width.
func road_has_wagon_clearance(point: Vector3) -> bool:
	var p = Vector2(point.x, point.z)
	for road in app.world.road_paths:
		var points: PackedVector3Array = road.points
		# Reserve the full half-width of the cart plus the renderer's 0.23m
		# possible inward edge variation, not just its centre point.
		var clearance = float(road.width) * 0.5 - 0.975 - 0.23
		if clearance < 0: continue
		for index in range(1, points.size()):
			var a = Vector2(points[index - 1].x, points[index - 1].z)
			var b = Vector2(points[index].x, points[index].z)
			if p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)) <= clearance: return true
	return false

func distance_to_road(road: Dictionary, point: Vector2) -> float:
	var result = INF
	var points: PackedVector3Array = road.points
	for index in range(1, points.size()):
		var a = Vector2(points[index - 1].x, points[index - 1].z)
		var b = Vector2(points[index].x, points[index].z)
		result = minf(result, point.distance_to(Geometry2D.get_closest_point_to_segment(point, a, b)))
	return result

func road_touches_road(a: Dictionary, b: Dictionary) -> bool:
	# Roads can meet at a T-junction, so test each endpoint against every
	# segment of the other road, accounting for the actual core widths.
	var tolerance = (float(a.width) + float(b.width)) * 0.5 - 0.46
	for pair in [[a, b], [b, a]]:
		var points: PackedVector3Array = pair[0].points
		for point in [points[0], points[-1]]:
			if distance_to_road(pair[1], Vector2(point.x, point.z)) <= tolerance: return true
	return false

func road_indices_at(point: Vector3) -> Array[int]:
	var indices: Array[int] = []
	for i in app.world.road_paths.size():
		var road: Dictionary = app.world.road_paths[i]
		if distance_to_road(road, Vector2(point.x, point.z)) <= float(road.width) * 0.5 - 0.23:
			indices.append(i)
	return indices

# Check the actual visible triangles, including road shoulders and yard edges.
# Frontage paths may meet a door threshold but no painted surface should pass
# through the interior footprint of any building.
func triangle_hits_house(triangle: PackedVector2Array, center: Vector2) -> bool:
	var low = center - Vector2(5.98, 6.98)
	var high = center + Vector2(5.98, 6.98)
	var rect = Rect2(low, high - low)
	var left = minf(triangle[0].x, minf(triangle[1].x, triangle[2].x))
	var right = maxf(triangle[0].x, maxf(triangle[1].x, triangle[2].x))
	var top = minf(triangle[0].y, minf(triangle[1].y, triangle[2].y))
	var bottom = maxf(triangle[0].y, maxf(triangle[1].y, triangle[2].y))
	if right < low.x or left > high.x or bottom < low.y or top > high.y: return false
	for vertex in triangle:
		if rect.has_point(vertex): return true
	var corners = PackedVector2Array([low, Vector2(high.x, low.y), high, Vector2(low.x, high.y)])
	for corner in corners:
		if Geometry2D.is_point_in_polygon(corner, triangle): return true
	for i in 3:
		for j in 4:
			if Geometry2D.segment_intersects_segment(triangle[i], triangle[(i + 1) % 3], corners[j], corners[(j + 1) % 4]) != null: return true
	return false

func check_settlement_layout() -> void:
	var houses: Array[Vector3] = app.world.SettlementLayout.house_centers(app.session.manifest)
	check(app.world.settlement_yards.size() >= houses.size(), "each south-facing building has a settlement yard")
	var common_yards = app.world.settlement_yards.filter(func(yard): return yard.get("class") == "common")
	check(common_yards.size() == 2, "the village and destination have shared settlement greens")
	var all_frontages = true
	for house in houses:
		var threshold = house + Vector3(0, 0, 7)
		var found = false
		for road in app.world.road_paths:
			if road.get("class") != "frontage": continue
			var points: PackedVector3Array = road.points
			if points.size() >= 2 and points[0].distance_to(threshold) < 0.05 and points[-1].z > threshold.z:
				found = true
				break
		if not found: all_frontages = false
	check(all_frontages, "every building has a path leaving its south-facing doorway")
	var clean = true
	var detail = ""
	var road_meshes = 0
	var yard_meshes = 0
	for node in app.world.geometry.get_children():
		if not node is MeshInstance3D or not (node.is_in_group("settlement_roads") or node.is_in_group("settlement_yards")): continue
		if node.is_in_group("settlement_roads"): road_meshes += 1
		if node.is_in_group("settlement_yards"): yard_meshes += 1
		if not node.mesh is ArrayMesh: continue
		var arrays = node.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		for k in range(0, indices.size(), 3):
			var ia = indices[k]
			var ib = indices[k + 1]
			var ic = indices[k + 2]
			if not colors.is_empty() and maxf(colors[ia].a, maxf(colors[ib].a, colors[ic].a)) <= 0.001: continue
			var triangle = PackedVector2Array()
			for i in [ia, ib, ic]:
				var p: Vector3 = node.transform * vertices[i]
				triangle.append(Vector2(p.x, p.z))
			for house in houses:
				if triangle_hits_house(triangle, Vector2(house.x, house.z)):
					clean = false
					detail = "%s near %s" % [node.name, house]
					break
			if not clean: break
		if not clean: break
	check(road_meshes > 1 and yard_meshes == app.world.settlement_yards.size(), "all generated road and yard meshes are checked")
	check(clean, "road and yard meshes avoid every building footprint" + (": " + detail if not clean else ""))

func roadside_snapshot() -> String:
	var records: Array = []
	for item in app.world.roadside_details:
		records.append([item.kind, item.position, item.direction, item.length, item.road_index])
	return str(records)

func check_roadside_fence_weighting() -> void:
	var centers: Array = app.world.Roadside._settlement_centers(app.world)
	var expected_sites: Array = app.world.settlement_yards.filter(func(yard): return yard.get("class") in ["common", "fort_yard"])
	var all_included = not expected_sites.is_empty()
	for yard in expected_sites:
		var found = false
		for center in centers:
			if center.distance_to(yard.center) < 0.01:
				found = true
				break
		if not found: all_included = false
	check(all_included, "settlement greens and the fort influence roadside fence selection")
	# Compare the same site's probability at several distances; isolated site
	# checks avoid nearby settlements masking the falloff in this compact map.
	var site = Vector3.ZERO
	var near: float = app.world.Roadside._fence_probability(site, [site])
	var middle: float = app.world.Roadside._fence_probability(site + Vector3(60, 0, 0), [site])
	var far: float = app.world.Roadside._fence_probability(site + Vector3(130, 0, 0), [site])
	check(near > middle and middle > far and far > 0.0 and near < 1.0, "fences become more likely near a settlement while preserving variety")
	# The fort road is built late: verify the scenery budget actually reaches
	# it, rather than proving a probability that never gets applied there.
	if app.session.manifest.seed == "00000000":
		var fort_fences = app.world.roadside_details.filter(func(item): return item.kind == "fence" and item.position.distance_to(app.world.FORT_CENTER) < 70.0)
		check(not fort_fences.is_empty(), "the fort approach has generated roadside fencing")

func check_roadside_clearance() -> void:
	var details: Array = app.world.roadside_details
	check(not details.is_empty(), "roadside detail is present for seed " + app.session.manifest.seed)
	var batches = get_nodes_in_group("roadside_dressing")
	check(not batches.is_empty() and batches.all(func(node): return node is MultiMeshInstance3D and node.find_children("*", "CollisionObject3D", true, false).is_empty()), "roadside dressing batches add no blocking collision")
	var plants = details.filter(func(item): return item.kind == "plant")
	var plant_batch = app.world.geometry.get_node_or_null("RoadsidePlants") as MultiMeshInstance3D
	check(not plants.is_empty() and plant_batch != null and plant_batch.multimesh.instance_count > 0, "road verges include rendered plant sections")
	# Examine the generated boundary positions, not GPU readback (which is
	# unavailable on the headless renderer): a run should wander relative to
	# the road instead of following a fixed-distance parallel line.
	var offsets_by_run: Dictionary = {}
	for item in details:
		if not item.has("run"): continue
		var pts: PackedVector3Array = app.world.road_paths[item.road_index].points
		var i: int = item.sample
		var tangent: Vector3 = (pts[i + 1] - pts[i - 1]).normalized()
		var normal = Vector3(-tangent.z, 0, tangent.x)
		var offset: float = (item.original_position - pts[i]).dot(normal)
		if not offsets_by_run.has(item.run): offsets_by_run[item.run] = []
		offsets_by_run[item.run].append(offset)
	var uneven = false
	for offsets in offsets_by_run.values():
		if offsets.size() >= 2 and offsets.max() - offsets.min() > 0.2:
			uneven = true
			break
	check(uneven, "roadside runs vary their distance from the road")
	var roads_clear = true
	var places_clear = true
	var wagon_clear = true
	var roads: Array = app.world.road_paths
	var houses: Array[Vector3] = app.world.SettlementLayout.house_centers(app.session.manifest)
	var old_authority: String = app.session.data.authority
	var wagon_paths: Array = [app.session._approach_path()]
	for authority in ["local", "hold"]:
		app.session.data.authority = authority
		wagon_paths.append(app.session.cart_path())
		wagon_paths.append(app.session._legacy_cart_path())
	app.session.data.authority = old_authority
	for item in details:
		var center: Vector3 = item.position
		var direction: Vector3 = item.direction.normalized()
		for fraction in [-0.5, 0.0, 0.5]:
			var p: Vector3 = center + direction * float(item.length) * fraction
			var v = Vector2(p.x, p.z)
			for road in roads:
				var pts: PackedVector3Array = road.points
				for i in range(1, pts.size()):
					var q = Geometry2D.get_closest_point_to_segment(v, Vector2(pts[i-1].x, pts[i-1].z), Vector2(pts[i].x, pts[i].z))
					if v.distance_to(q) < float(road.width) * 0.5 + 0.4: roads_clear = false
			for house in houses:
				if absf(p.x-house.x) < 8 and absf(p.z-house.z) < 9: places_clear = false
			for yard in app.world.settlement_yards:
				var yc: Vector3 = yard.center
				var dx = (p.x-yc.x)/float(yard.radius_x)
				var dz = (p.z-yc.z)/float(yard.radius_z)
				if dx*dx+dz*dz < 1.0: places_clear = false
			for id in ["bridge", "causeway", "footbridge"]:
				var cross: Vector3 = app.Session.Generator.position(app.session.manifest, id)
				if Vector2(p.x-cross.x, p.z-cross.z).length() < 10: places_clear = false
			if absf(p.x-150) < 26 and absf(p.z-100) < 26: places_clear = false
			for path in wagon_paths:
				for i in range(1, path.size()):
					var q = Geometry2D.get_closest_point_to_segment(v, Vector2(path[i-1].x,path[i-1].z), Vector2(path[i].x,path[i].z))
					if v.distance_to(q) < 2.5: wagon_clear = false
	check(roads_clear, "roadside detail avoids all road corridors and junctions")
	check(places_clear, "roadside detail avoids buildings, yards, crossings and fort")
	check(wagon_clear, "roadside detail clears current and legacy wagon routes")

func check_road_connectivity() -> void:
	var roads: Array = app.world.road_paths
	var edges: Array = []
	for i in roads.size(): edges.append([])
	for i in roads.size():
		for j in range(i + 1, roads.size()):
			if road_touches_road(roads[i], roads[j]):
				edges[i].append(j)
				edges[j].append(i)
	for id in ["bridge", "causeway", "footbridge"]:
		var crossing: Vector3 = app.Session.Generator.position(app.session.manifest, id)
		# Each deck reaches 17m from the river centre; the road must meet its
		# edge. The test is about visual continuity, independent of gate state.
		var west = road_indices_at(crossing + Vector3(-17, 0, 0))
		var east = road_indices_at(crossing + Vector3(17, 0, 0))
		check(not west.is_empty() and not east.is_empty(), id + " road approaches reach both deck edges")
		for w in west:
			for e in east:
				edges[w].append(e)
				edges[e].append(w)
	var inn = app.Session.Generator.position(app.session.manifest, "inn") + Vector3(0, 0, -0.5)
	var start = road_indices_at(inn)
	var reached = {}
	var pending = start.duplicate()
	while not pending.is_empty():
		var i: int = pending.pop_back()
		if reached.has(i): continue
		reached[i] = true
		pending.append_array(edges[i])
	check(not start.is_empty(), "inn door meets the road network")
	check(not road_indices_at(inn + Vector3(0, 0, -0.5)).is_empty(), "inn approach reaches the raised floor threshold")
	for id in ["recipient", "fane"]:
		var targets = road_indices_at(app.Session.Generator.position(app.session.manifest, id))
		check(targets.any(func(index): return reached.has(index)), "inn-to-" + id + " roads connect through crossings")

func check_wagon_road_alignment() -> void:
	var session = app.session
	var original_authority: String = session.data.authority
	for authority in ["repair", "hold"]:
		session.data.authority = authority
		var path: Array[Vector3] = session._approach_path().duplicate()
		var travelling: Array[Vector3] = session.cart_path()
		for index in range(1, travelling.size()): path.append(travelling[index])
		var covered = true
		for index in range(1, path.size()):
			var a = path[index - 1]
			var b = path[index]
			var steps = maxi(1, ceili(a.distance_to(b)))
			for step in range(steps + 1):
				var point = a.lerp(b, float(step) / steps)
				# The crossing deck covers the river between the bank roads.
				if absf(point.x) < 19.0: continue
				if not road_has_wagon_clearance(point): covered = false; break
			if not covered: break
		check(covered, "curved road accommodates the wagon on " + authority + " route, seed " + session.manifest.seed)
	session.data.authority = original_authority

func run() -> void:
	app = App.new()
	root.add_child(app)
	await process_frame
	await process_frame
	check(app.modal == "title", "normal title entry")
	await check_title_ui()
	check(is_instance_valid(app.minimap) and not app.minimap.is_visible_in_tree(), "minimap is hidden at the title screen")
	check(not app.get_tree().quit_on_go_back, "Android Back is routed to in-game navigation instead of automatic process quit")
	app._load_menu()
	app._route("ui_cancel")
	check(app.modal == "title" and app.get_tree().paused, "cancelling title load returns to title without starting the preview world")
	# Replace a just-created preview before its deferred spawn check runs.
	app._new_world("00000000", "Fighter", false)
	app._begin()
	app._pause_menu()
	await frames(4)
	check(app.world.spawn_checked and app.session.data.tick == app.Session.START_TICK, "spawn validation finishes while the loading session is paused")
	app._close()
	await frames(15)
	check(app.world.player.is_on_floor(), "spawn settles on physical floor")
	await check_heart_hud()
	check_surface_minimap()
	check_grass_ground()
	check_curved_river()
	await check_hill_terrain()
	check_terrain_masks()
	check_grass_foliage()
	check_wagon_road_alignment()
	check_road_connectivity()
	check_settlement_layout()
	check_town_buildings()
	check_fort_wall_ground_clearance()
	await check_watchtower_traversal()
	await check_fort_traversal()
	await check_fort_buildings()
	check_castle_road_connectivity()
	check_roadside_fence_weighting()
	check_roadside_clearance()
	var original_roadside = roadside_snapshot()
	var original_grass = grass_snapshot()
	var original_roads = str(app.world.road_paths)
	var original_hills = str(app.world.terrain_hills)
	var original_field: Dictionary = app.world.terrain_field.duplicate(true)
	var inn_center: Vector3 = app.Session.Generator.position(app.session.manifest, "inn") + Vector3(0, 0, -8)
	var fane_center: Vector3 = app.Session.Generator.position(app.session.manifest, "fane") + Vector3(0, 0, -1)
	check_surface_slab(inn_center + Vector3(0, 0, 0.7), Vector3(9, 0.25, 12), "inn floor")
	check_surface_slab(fane_center, Vector3(9, 0.3, 10), "Fane entrance floor", false)
	check_avatar(app.world.player, "Knight")
	check_npc_models()
	check(opaque_inn_roof(), "the inn starts with opaque roof batches and their original materials")
	var cargo_before: String = app.session.data.cargo
	app.session.data.cargo = "wagon"
	# Wagon visibility updates in _process, which need not run once per
	# physics tick when a scene is busy loading.
	await process_frame
	await process_frame
	check(app.world.wagon_grain.visible and app.world.wagon_grain.get_child_count() == 3, "wagon cargo is visible as three sacks while the wagon carries it")
	var wagon_bounds = mesh_bounds_in(app.world.cart, app.world.cart.get_child(0))
	check(wagon_bounds.size.x > 1.4 and wagon_bounds.size.x < 3.0 and wagon_bounds.size.z > 2.5 and wagon_bounds.size.z < 6.0, "wagon dimensions suit the player and crossing")
	app.session.data.cargo = "player"
	await process_frame
	await process_frame
	check(not app.world.wagon_grain.visible, "wagon cargo disappears when carried by the player")
	app.session.data.cargo = cargo_before
	await process_frame
	await process_frame
	check(app.world.player.animator.current_animation == "Idle_A", "fighter plays the idle animation at rest")
	var surface_player: CharacterBody3D = app.world.player
	var surface_camera: Camera3D = surface_player.camera
	var exterior_offset := surface_camera.global_position - surface_player.global_position
	check(is_equal_approx(surface_camera.fov, 45.0) and exterior_offset.y > 14.0
		and Vector2(exterior_offset.x, exterior_offset.z).is_equal_approx(Vector2(-9.8, 18.2)),
		"outdoor gameplay starts with the wider, oblique framing")
	await check_screen_controls(surface_player)
	app._dialogue("recipient")
	check(choose(&"testimony"), "the recipient can give testimony before the carter offers the job")
	check(app.session.data.evidence.has("testimony") and not app.session.data.accepted, "early testimony records a lead without accepting the delivery")
	app._close()
	app._dialogue("reeve")
	check(not choose(&"present_case") and not choose(&"publish") and not choose(&"restitution"), "initial reeve dialogue omits unsupported accusations and resolutions")
	app._close()
	var tick = app.session.data.tick
	var animation_time = app.world.player.animator.current_animation_position
	var npc_animator: AnimationPlayer = app.world.npcs.carter.node.get_node("NpcVisual").get_child(0).get_node("AnimationPlayer")
	var npc_animation_time = npc_animator.current_animation_position
	app._route("inventory")
	await frames(6)
	check(not app.minimap.is_visible_in_tree(), "minimap is hidden while inventory is open")
	check(app.session.data.tick == tick, "inventory freezes world clock")
	check(is_equal_approx(app.world.player.animator.current_animation_position, animation_time), "inventory freezes the player animation")
	check(is_equal_approx(npc_animator.current_animation_position, npc_animation_time), "inventory freezes NPC animation")
	app._route("ui_cancel")
	await frames(6)
	check(app.minimap.is_visible_in_tree(), "minimap returns after the menu closes")
	check(app.session.data.tick > tick, "world resumes after menu")
	CameraRouteInput.use_for(surface_player)
	app.router.emulation = true
	app.router.emulated_keys[KEY_W] = true
	var start_z = app.world.player.position.z
	var skeleton: Skeleton3D = app.world.player.avatar.get_child(0).get_node("Rig_Medium/Skeleton3D")
	var root_bone = skeleton.find_bone("root")
	var initial_root = skeleton.get_bone_pose_position(root_bone)
	await frames(60)
	check(app.world.player.animator.current_animation == "Walking_A", "walking input plays the walk clip")
	check(absf(app.world.player.velocity.z + 5.25) < 0.1, "walking reaches the revised physical speed")
	check(is_equal_approx(app.world.player.animator.speed_scale, 1.0) and is_equal_approx(app.world.player.animator.get_playing_speed(), 1.5), "walking animation follows the faster pace")
	var middle_root = skeleton.get_bone_pose_position(root_bone)
	var eased_inside := false
	for frame in 60:
		await physics_frame
		eased_inside = eased_inside or (surface_camera.fov > 45.01 and surface_camera.fov < 54.99)
	var final_root = skeleton.get_bone_pose_position(root_bone)
	check(Vector2(middle_root.x - initial_root.x, middle_root.z - initial_root.z).length() < 0.2 and Vector2(final_root.x - initial_root.x, final_root.z - initial_root.z).length() < 0.2, "walk animation keeps the skeleton root in place")
	app.router.clear()
	check(app.world.player.position.z < start_z - 7, "ordinary walk through inn door")
	check(app.world.player.position.z > start_z - 11.5, "walk animation does not add motion to the physics controller")
	check(app.world.inn_roof_batches.all(func(batch): return not batch.is_visible_in_tree())
		and app.world.inn_roofs.all(func(roof): return roof.is_visible_in_tree() and mesh_opacity(roof, 0.08)),
		"inside the inn, the individual translucent roof pieces draw with the opaque roof batches hidden")
	await frames(48)
	var room_offset := Vector3(0.0, 11.5, 8.5)
	check(eased_inside and is_equal_approx(surface_camera.fov, 55.0)
		and (surface_camera.global_position - surface_player.global_position).is_equal_approx(room_offset),
		"walking through the inn door eases into the overhead camera")
	app.router.emulated_keys[KEY_S] = true
	await frames(63)
	app.router.clear()
	check(app.world.player.position.z > inn_center.z + 7.0 and app.world.player.position.z < inn_center.z + 10.0, "player can walk just outside the inn doorway")
	check(opaque_inn_roof(), "leaving the inn restores the opaque roof batches and their original materials")
	check(surface_camera.fov > 45.01 and surface_camera.fov < 54.99, "walking out eases back toward the wider framing")
	await frames(54)
	check(is_equal_approx(surface_camera.fov, 45.0), "exiting the inn restores the outdoor camera")
	app.world.player.sprinting = true
	app.router.emulated_keys[KEY_S] = true
	await frames(30)
	check(absf(app.world.player.velocity.z - 8.25) < 0.1, "running reaches the revised physical speed")
	check(app.world.player.animator.current_animation == "Running_A" and is_equal_approx(app.world.player.animator.get_playing_speed(), 1.5), "running animation follows the faster pace")
	app.router.clear()
	app.world.player.sprinting = false
	app.world.player.velocity = Vector3.ZERO
	check_inn_interactions()
	# Interaction must respect the character facing and scene collision, rather
	# than directly opening a named dialogue.
	var carter: Node3D = app.world.npcs.carter.node
	app.world.player.position = carter.position + Vector3(0, 0.1, 3)
	app.world.player.rotation.y = 0
	await frames(2)
	var action: Dictionary = app.world.focused()
	check(action.get("id") == "carter" and app.shortcut_label.text == app.router.hint("interact") + "  Speak to " + action.title,
		"the focused carter's name and current binding appear in the edge HUD")
	app._route("interact")
	check(app.modal == "dialogue" and app.modal_subject == "carter", "forward interaction reaches the actual carter")
	check(not app.session.data.accepted, "meeting the carter does not commit the player to her request")
	check(page_contains("Mere's End") and page_contains("grain"), "the carter names the cargo and its destination before acceptance")
	check(choose(&"accept"), "the carter's offer can be taken using menu confirm")
	check(app.session.data.accepted and app.session.data.evidence.has("receipt"), "accepting the offer records the signed receipt")
	app._close()
	app._route("journal")
	check(app.modal == "character" and app.page_index == 2 and choose(&"QuestLeads"), "journal opens detailed leads for the main quest")
	check(app.modal == "quest_leads" and page_contains("The grain delivery") and page_contains("The missing village"), "quest leads distinguish the delivery from the investigation")
	app._route("ui_cancel")
	app._hint_menu()
	check(app.modal == "hint" and page_contains(app.session.current_hint(0)) and not page_contains(str(app.session.case_definition.truth)), "a normal hint presents the current lead with the solution concealed")
	app._hint_menu(0, "investigation")
	check(page_contains(app.session.current_hint(0, "investigation")) and not page_contains(app.session.current_hint(0, "delivery")), "an investigation hint responds to missing evidence even while delivery is active")
	app._route("ui_cancel")
	app._close()
	app._route("map")
	check(app.modal == "character" and is_instance_valid(app.current_map) and not app.current_map.visible_quest_marker().is_empty(), "the map marks the known current lead")
	app._close()
	await check_journal_tracking_ui()
	# Each enemy type must remain readable, animated and telegraph its actual
	# attack while leaving the combat and collision controllers intact.
	var enemy_models = {}
	for mob in app.world.enemies:
		var model: Node = mob.mesh_root.get_child(0)
		enemy_models[model.scene_file_path] = true
		var meshes = model.find_children("*", "MeshInstance3D", true, false)
		check(model.scene_file_path.ends_with(".glb") and meshes.any(func(mesh): return mesh.skin != null), "enemy has a skinned model: " + mob.kind)
		var skins: Array = meshes.filter(func(mesh): return mesh.skin != null)
		var eyes := model.find_child("*_Eyes", true, false) as MeshInstance3D
		var glow := eyes.get_active_material(0) as StandardMaterial3D if eyes != null and eyes.mesh != null else null
		check(eyes in skins and eyes.is_visible_in_tree() and glow != null and glow.emission_enabled
			and glow.emission_energy_multiplier > 0.0 and glow.emission.get_luminance() > 0.0 and skins.size() > 1
			and skins.all(func(part): return part == eyes or part.get_active_material(0) != glow),
			"Hollowed eyes remain visible and separately emissive: " + mob.id)
		if mob.visual_variant.is_empty():
			check(skins.size() == 2, "the ordinary Hollowed body stays batched apart from its eyes: " + mob.id)
		elif mob.visual_variant == "surface_guardian":
			var cloak := model.find_child("*_Cloak", true, false) as MeshInstance3D
			check(cloak in skins and cloak.is_visible_in_tree() and cloak.material_override != null
				and glow != null and glow.emission.is_equal_approx(Color("b2ef97")),
				"the surface guardian keeps its separate costume cloak and green eye glow")
		check(mob.animator.is_playing(), "enemy animates: " + mob.kind)
		mob.phase = "idle"
		mob.phase_tick = 0
		app.world.player.position = mob.position + Vector3(0, 0.1, 1.5)
		await frames(2)
		check(mob.phase == "windup" and mob.telegraph.visible, "enemy warns during attack windup: " + mob.kind)
		check(mob.animator.current_animation.begins_with("1H_Melee_Attack"), "enemy plays an attack animation: " + mob.kind)
		mob.hit(0, Vector3.FORWARD)
		check(not mob.telegraph.visible, "stagger cancels the attack warning: " + mob.kind)
		mob.stagger = 0
		mob.phase = "idle"
		mob.phase_tick = 0
		mob.set_physics_process(false)
	check(enemy_models.size() >= 2, "enemy types use distinct models")
	# A stationary enemy isolates contact from AI movement. One swing may only
	# damage it once, and solid geometry must obstruct the next swing.
	var enemy = app.world.enemies[0]
	enemy.set_physics_process(false)
	app.world.player.position = enemy.position + Vector3(0, 0.1, 2)
	app.world.player.rotation.y = 0
	app.world.player.velocity = Vector3.ZERO
	app.router.emulation = false
	await frames(2)
	var hp = enemy.hp
	app._route("primary")
	await frames(3)
	check(app.world.player.animator.current_animation == "Melee_1H_Attack_Slice_Diagonal", "fighter attacks play the matching melee clip")
	await frames(37)
	check(enemy.hp == hp - 18, "one melee hit per swing through the actual attack timeline")
	var wall = app.world.box(app.world.geometry, enemy.position + Vector3(0, 1.5, 1), Vector3(3, 3, 0.3), Color.GRAY)
	await frames(2)
	hp = enemy.hp
	app._route("heavy")
	await frames(60)
	check(enemy.hp == hp, "solid wall obstructs melee damage")
	wall.queue_free()
	# Incoming damage is counted in quarter hearts, including powerful hits and
	# mitigation. Keep enough health to avoid triggering the defeat transition.
	app.session.data.hp = app.session.max_hp()
	app.session.data.armour = 2
	app.world.player.ward_ticks = 0
	app.router.guard_held = false
	hp = app.session.data.hp
	app.world.player.receive_damage(1, app.world.player.position + Vector3.BACK)
	check(hp - app.session.data.hp == 1, "ordinary hit removes exactly one quarter heart")
	hp = app.session.data.hp
	app.world.player.receive_damage(3, app.world.player.position + Vector3.BACK)
	check(hp - app.session.data.hp == 3, "strong hit can remove three quarter hearts")
	app.session.data.hp = app.session.max_hp()
	app.router.guard_held = true
	hp = app.session.data.hp
	app.world.player.receive_damage(4, app.world.player.position + Vector3.FORWARD)
	var guarded_damage = hp - app.session.data.hp
	hp = app.session.data.hp
	app.world.player.receive_damage(4, app.world.player.position + Vector3.BACK)
	check(guarded_damage == 2 and hp - app.session.data.hp == 4, "guard halves frontal damage in whole quarters and leaves the rear exposed")
	app.router.clear()
	for profile in 2:
		app.chosen_seed = "%08X" % profile
		app.chosen_calling = "Fighter" if profile == 0 else "Mage"
		app._begin()
		await frames(10)
		check_wagon_road_alignment()
		check_road_connectivity()
		check_settlement_layout()
		check_roadside_clearance()
		if profile == 0: check(roadside_snapshot() == original_roadside, "same seed reproduces roadside detail")
		else: check(roadside_snapshot() != original_roadside, "different seeds vary roadside detail")
		check(not app.world.terrain_hills.is_empty(), "surface has seeded hills for profile " + str(profile))
		if profile == 0: check(str(app.world.terrain_hills) == original_hills, "same seed recreates the same hills")
		else: check(str(app.world.terrain_hills) != original_hills, "different seeds vary the hills")
		if profile == 0: check(app.world.terrain_field == original_field, "same seed recreates masked terrain heights")
		else: check(app.world.terrain_field != original_field, "different seeds vary masked terrain heights")
		if profile == 0: check(str(app.world.road_paths) == original_roads, "the same seed recreates the same curved roads")
		else: check(str(app.world.road_paths) != original_roads, "another seed varies the road layout")
		if profile == 0: check(grass_snapshot() == original_grass, "the same seed recreates the same grass batch distribution")
		else: check(grass_snapshot() != original_grass, "another seed varies decorative grass batch distribution")
		if profile == 1: check_avatar(app.world.player, "Mage")
		var crossing: Vector3 = App.Session.Generator.position(app.session.manifest, "footbridge")
		app.world.player.position = Vector3(-19, 0.1, crossing.z)
		app.world.player.rotation.y = -PI / 2
		CameraRouteInput.use_for(app.world.player)
		app.router.emulation = true
		app.router.emulated_keys[KEY_D] = true
		for frame in 720:
			await physics_frame
			if app.world.player.position.x > 20.0: break
		app.router.clear()
		check(app.world.player.position.x > 17, "walking bank to bank over alternate crossing profile " + str(profile))
		check(app.session.data.hp == app.session.max_hp(), "alternate crossing requires no jump or damage")
		if profile == 1:
			app._route("primary")
			await frames(3)
			check(app.world.player.animator.current_animation == "Ranged_Magic_Shoot", "mage attacks play the matching spell clip")
			await frames(40)
			var saved_slot = app.store.new_slot()
			check(app.store.save_session(app.session, saved_slot), "save a Mage journey with the imported model")
			var restored = app.store.load_session(saved_slot)
			check(restored != null and restored.data.calling == "Mage", "the Mage calling survives save/load")
			if restored != null:
				app.session = restored
				app.slot = saved_slot
				app._new_world(restored.manifest.seed, restored.data.calling, false)
				await frames(15)
				check_avatar(app.world.player, "Mage")
	app._portal("dungeon", Vector3(0, 0.1, 3))
	await frames(10)
	check(app.world.player.is_on_floor(), "dungeon entry floor")
	check((app.world.player.camera.global_position - app.world.player.global_position).is_equal_approx(room_offset)
		and is_equal_approx(app.world.player.camera.fov, 55.0), "dungeon entry starts directly in the overhead framing")
	var saved_discovery: Array = app.session.data.discovered.duplicate()
	app.session.data.discovered = ["room/entry"]
	var dungeon_ids = app.minimap.visible_landmarks().map(func(item): return item.id)
	check(app.minimap.is_visible_in_tree() and "room/entry" in dungeon_ids and "room/archive" not in dungeon_ids and "inn" not in dungeon_ids, "dungeon minimap shows only discovered dungeon rooms")
	check(app.minimap.point(app.world.player.global_position).is_equal_approx(app.minimap.size / 2.0), "minimap follows the new world after entering the dungeon")
	app.session.data.discovered = saved_discovery
	var fane_ceilings = get_nodes_in_group("fane_ceiling")
	check(not fane_ceilings.is_empty() and fane_ceilings.all(func(ceiling): return not ceiling.visible), "Fane ceilings are fully invisible")
	if not fane_ceilings.is_empty():
		var ceiling: MeshInstance3D = fane_ceilings[0]
		var bodies = ceiling.find_children("*", "StaticBody3D", true, false)
		check(not bodies.is_empty() and bodies[0].collision_layer == 1 and not bodies[0].get_child(0).disabled, "invisible Fane ceiling retains physical collision")
	# Stand near a south-facing wall so the actual line from the player to the
	# elevated camera crosses it. It must fade, then restore when no longer in
	# the way; its collision body must remain active throughout.
	var dungeon_player = app.world.player
	dungeon_player.position = Vector3(4.5, 0.1, 5.7)
	dungeon_player.velocity = Vector3.ZERO
	await frames(3)
	await process_frame
	await process_frame
	check((dungeon_player.camera.global_position - dungeon_player.global_position).is_equal_approx(room_offset), "dungeon camera keeps its overhead framing beside a wall")
	var query = PhysicsRayQueryParameters3D.create(dungeon_player.global_position + Vector3.UP, dungeon_player.camera.global_position, 1)
	var excludes: Array[RID] = [dungeon_player.get_rid()]
	for roof in fane_ceilings:
		for body in roof.find_children("*", "StaticBody3D", true, false): excludes.append(body.get_rid())
	query.exclude = excludes
	var wall_hit = app.world.get_world_3d().direct_space_state.intersect_ray(query)
	var blocking_wall: MeshInstance3D
	if not wall_hit.is_empty() and wall_hit.collider.get_parent() is MeshInstance3D:
		blocking_wall = wall_hit.collider.get_parent()
	check(is_instance_valid(blocking_wall) and blocking_wall.is_in_group("dungeon_occluder") and mesh_opacity(blocking_wall, 0.2), "a wall actually crossing the dungeon camera view fades")
	dungeon_player.position = Vector3(0, 0.1, 0)
	dungeon_player.velocity = Vector3.ZERO
	await frames(3)
	await process_frame
	await process_frame
	check(is_instance_valid(blocking_wall) and mesh_opacity(blocking_wall, 1.0) and blocking_wall.get_child(0).collision_layer == 1, "a no-longer-occluding wall restores opacity and keeps collision")
	for dungeon_enemy in app.world.enemies:
		dungeon_enemy.set_physics_process(false)
	app.world.player.position = Vector3(0, 0.1, -15)
	app.world.player.rotation.y = 0
	await frames(2)
	app._route("interact")
	check(app.session.data.lantern, "the lantern can be taken from its actual pedestal")
	app.world.player.position = Vector3(0, 0.1, -36)
	var branch_side = 1 if app.session.manifest.rooms[-1].x > 0 else -1
	app.world.player.rotation.y = branch_side * PI / 2
	await frames(2)
	app._route("interact")
	check(app.session.data.mechanism, "the lantern opens the archive from its actual mechanism")
	app.world.player.position = Vector3(0, 0.1, -71)
	app.world.player.rotation.y = 0
	await frames(2)
	app._route("interact")
	check(app.modal == "evidence" and app.session.data.evidence.has("register"), "the archive register records and displays evidence through normal interaction")
	app._close()
	app.world.player.position = Vector3(0, 0.1, -36)
	app.world.player.rotation.y = -branch_side * PI / 2
	app.router.emulation = true
	app.router.emulated_keys[KEY_D if branch_side > 0 else KEY_A] = true
	await frames(270)
	app.router.clear()
	check(abs(app.world.player.position.x) > 10, "physical return chamber doorway")
	check(app.world.navigation_ready, "navigation bake finishes")
	var saved_coin = app.session.data.coin
	app.session.data.space = "surface"
	app.session.data.position = [-111.7, -5.0, -43.0]
	app._new_world(app.session.manifest.seed, app.session.data.calling, false)
	await frames(30)
	check(app.world.player.position.distance_to(Vector3(-106, 0, -29)) < 2, "invalid loaded pose recovers to a safe approach")
	check(app.session.data.coin == saved_coin and app.session.data.lantern, "pose recovery preserves coin and quest possessions")
	app._pause_menu()
	app.get_tree().paused = false
	app.queue_free()
	await process_frame
	print("EMBERVALE_SCENE_RESULT " + JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
