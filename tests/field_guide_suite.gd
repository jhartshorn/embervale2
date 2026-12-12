extends SceneTree

const Guide = preload("res://src/app/quest_guide.gd")
const Quest = preload("res://src/game/authored_quest.gd")
const Combat = preload("res://src/app/combat_hud.gd")
const Minimap = preload("res://src/app/authored_minimap.gd")

var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	run.call_deferred()


func check(success: bool, message: String) -> void:
	checks += 1
	if not success: failures.append(message)


func check_objective_symbols() -> void:
	var mini := Minimap.new()
	mini._point = Vector2(40, -10)
	for extent in [116, 172]:
		mini.size = Vector2.ONE * extent
		var centre := mini.size * 0.5
		var radius := mini._radius()
		for metres: float in [Minimap.OUTDOOR_RADIUS, Minimap.INDOOR_RADIUS]:
			for offset: Vector2 in [Vector2.ZERO, Vector2(1, -1), Vector2(6, 8), Vector2.UP * metres]:
				mini._target = mini._point + offset
				var dot := mini._objective_marker(metres)
				check(dot.arrow.is_zero_approx() and dot.point.is_equal_approx(centre + offset * (radius / metres)),
					"Keep the dot at its exact position, including arrival and the rim")
			for offset: Vector2 in [Vector2.UP * (metres + 0.01), Vector2.ONE * metres, Vector2(-100, 300)]:
				mini._target = mini._point + offset
				var arrow := mini._objective_marker(metres)
				check(arrow.arrow.is_equal_approx(offset.normalized()) and centre.direction_to(arrow.point).is_equal_approx(arrow.arrow)
					and is_equal_approx(centre.distance_to(arrow.point), radius - Minimap.ARROW_INSET),
					"A target beyond the circular crop points outwards on its direct bearing")
	mini._target = Vector2.INF
	check(not mini._objective_marker(Minimap.OUTDOOR_RADIUS).point.is_finite(), "A hidden objective draws no marker")
	mini.free()


func check_story_pin(guide: Guide, camera: Camera3D) -> void:
	var marker := {"id": Quest.HUSH_KEEPER, "position": Vector3(0, 0, -9), "pin_anchor": Vector3(1, 1.5, -11)}
	guide.update_target(Vector3.ZERO, camera, marker, 1.0)
	var projected := camera.unproject_position(marker.pin_anchor)
	check(guide.shows_pin() and guide._pin.x == projected.x and guide._pin.y < projected.y, "Pin sits above the actor, clear of the interaction point")
	marker.pin_anchor.x += 1.0
	guide.update_target(Vector3.ZERO, camera, marker, 1.0)
	check(guide._pin.x > projected.x, "Pin follows a moving actor even when the heading is unchanged")
	marker.pin_anchor = Vector3.INF
	guide.update_target(Vector3.ZERO, camera, marker, 1.0)
	check(not guide._pin.is_finite(), "No floating pin for an unloaded prop or a checkpoint retry")
	marker.erase("pin_anchor")
	marker.via = "Road bend"
	guide.update_target(Vector3.ZERO, camera, marker, 1.0)
	check(not guide._pin.is_finite(), "Story never pins a road waypoint")
	marker.erase("via")
	var below := camera.project_position(guide.size * Vector2(0.5, 1.02), 9.0)
	for point: Vector3 in [below, Vector3(30, 0, -9), Vector3(0, 0, 9), Vector3(0, 0, -camera.far - 1)]:
		marker.position = point
		guide.update_target(Vector3.ZERO, camera, marker, 1.0)
		check(not guide._pin.is_finite() and guide._direction.is_zero_approx() and guide.visible,
			"Off-screen targets keep only their heading in the field at %s" % point)


func run() -> void:
	check_objective_symbols()
	var camera := Camera3D.new()
	root.add_child(camera)
	var guide := Guide.new()
	guide.top_inset = 18
	guide.controller = true
	root.add_child(guide)
	var legacy := {"id": "example", "position": Vector3(0, 0, -9), "via": "Follow the road"}
	guide.update_target(Vector3.ZERO, camera, legacy, 1.0)
	check(guide._pin.is_finite() and guide._direction == Vector2.UP and guide._detail.contains(legacy.via),
		"Other modes retain their field guide")
	guide.story_mode = true
	check_story_pin(guide, camera)
	for viewport in [Vector2i(1280, 720), Vector2i(960, 540), Vector2i(720, 405)]:
		root.content_scale_size = viewport
		await process_frame
		if viewport == Vector2i(720, 405):
			var actor := {"id": Quest.HUSH_KEEPER, "position": Vector3(0, 0, -3), "prompt": "Speak to Iven"}
			guide.update_target(Vector3.ZERO, camera, actor, 1.4, "R1", actor.id)
			check(guide.shows_pin() and guide.use_nearby_prompt() and not guide.card_bounds().has_area(),
				"A compact interaction leaves the diamond clear and puts the prompt below")
		var region := Rect2(18, 18, 270, 83)
		var minimap := Rect2(viewport.x - 190, 18, 172, 172)
		for id: String in Quest.STAGES:
			var marker := Quest.objective({"stage": id})
			marker.position = Vector3(0, 0, -9)
			guide.update_target(Vector3.ZERO, camera, marker, 1.4, "", "", region, minimap)
			var card := guide.card_bounds()
			check(guide._pin.is_finite() and guide._direction.is_zero_approx() and guide._detail.is_empty()
				and guide._leading_width == Guide.END_PADDING, "Story marks a visible target without adding a bearing or distance to the heading")
			check(root.get_visible_rect().encloses(card) and not card.intersects(region.grow(7))
				and not card.intersects(minimap.grow(7)) and guide.action_text == marker.action,
				"%s at %s must fit at 140%% and retain the journal objective" % [id, viewport])
			marker.position = Vector3(0, 0, -1)
			if Quest.automatic(id):
				guide.update_target(Vector3.ZERO, camera, marker, 1.4, "", "", region, minimap)
				check(marker.input.is_empty() and guide._binding.is_empty() and not guide._heading.is_empty(),
					id + " uses a crossing or combat without a puzzle prompt")
				continue
			marker.prompt = Quest.prompt(id)
			guide.update_target(Vector3.ZERO, camera, marker, 1.4, "R1", id, region, minimap)
			card = guide.card_bounds()
			check(guide._heading == marker.prompt and guide._detail == "" and guide._binding == "R1"
				and root.get_visible_rect().encloses(card) and not card.intersects(region) and not card.intersects(minimap),
				"%s at %s must fit the remapped interaction, without repeating the objective" % [id, viewport])
	guide.update_target(Vector3.ZERO, camera, {}, 1.4)
	check(not guide.visible and not guide._pin.is_finite() and not guide.card_bounds().has_area(), "Hiding guidance also clears its occupied space")
	var combat := Combat.new()
	root.add_child(combat)
	combat.controller = true
	combat.update_status("Mage", 23, 100, "X", "Y", 24, 1.4)
	check(not combat.special_available and combat.quick_control.has_node("BindingGlyphs")
		and combat.special_control.has_node("BindingGlyphs"), "Both combat prompts render at low mana")
	combat.update_status("Mage", 24, 100, "Y", "X", 24, 1.4)
	check(combat.special_available and combat.quick_control.text == "Y Quick"
		and combat.special_control.text == "X Special", "Layout switch and cost threshold take effect together")
	print("FIELD_GUIDE_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
