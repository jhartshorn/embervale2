extends SceneTree

const Guide = preload("res://src/app/quest_guide.gd")
const Quest = preload("res://src/game/authored_quest.gd")
const Combat = preload("res://src/app/combat_hud.gd")

var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	run.call_deferred()


func check(success: bool, message: String) -> void:
	checks += 1
	if not success: failures.append(message)


func run() -> void:
	var camera := Camera3D.new()
	root.add_child(camera)
	var guide := Guide.new()
	guide.top_inset = 18
	guide.controller = true
	root.add_child(guide)
	for viewport in [Vector2i(1280, 720), Vector2i(960, 540), Vector2i(720, 405)]:
		root.content_scale_size = viewport
		await process_frame
		var region := Rect2(18, 18, 270, 83)
		var minimap := Rect2(viewport.x - 190, 18, 172, 172)
		for id: String in Quest.STAGES:
			var marker := Quest.objective({"stage": id})
			marker.position = Vector3(0, 0, -9)
			guide.update_target(Vector3.ZERO, camera, marker, 1.4, "", "", region, minimap)
			var card := guide.card_bounds()
			check(root.get_visible_rect().encloses(card) and not card.intersects(region.grow(7))
				and not card.intersects(minimap.grow(7)) and guide.action_text == marker.action,
				"%s at %s must fit at 140%% and retain the journal objective" % [id, viewport])
			marker.position = Vector3(0, 0, -1)
			if Quest.automatic(id):
				guide.update_target(Vector3.ZERO, camera, marker, 1.4, "", "", region, minimap)
				check(marker.input.is_empty() and guide._binding.is_empty() and not guide._heading.is_empty(),
					id + " uses the route or combat without a puzzle prompt")
				continue
			marker.prompt = Quest.prompt(id)
			guide.update_target(Vector3.ZERO, camera, marker, 1.4, "R1", id, region, minimap)
			card = guide.card_bounds()
			check(guide._heading == marker.prompt and guide._detail == "" and guide._binding == "R1"
				and root.get_visible_rect().encloses(card) and not card.intersects(region) and not card.intersects(minimap),
				"%s at %s must fit the remapped interaction, without repeating the objective" % [id, viewport])
			marker.via = "Follow the road"
			guide.update_target(Vector3.ZERO, camera, marker, 1.4, "R1", id, region, minimap)
			check(guide._binding == "" and guide._detail.contains(marker.via), "A turn near %s is not a prompt" % id)
	guide.update_target(Vector3.ZERO, camera, {}, 1.4)
	check(not guide.visible and not guide.card_bounds().has_area(), "Hiding guidance also clears its occupied space")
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
