extends SceneTree

const Rewards = preload("res://src/arcade/rewards.gd")
const Hud = preload("res://src/arcade/hud.gd")
const Wayfinder = preload("res://src/arcade/wayfinder.gd")
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for viewport: Vector2i in [Vector2i(720, 400), Vector2i(960, 540), Vector2i(1280, 720)]:
		root.content_scale_size = viewport
		var hud := Hud.new()
		hud.configure(1.4 if viewport.x < 1280 else 1.0)
		root.add_child(hud)
		var marker := Wayfinder.new()
		hud._run.add_child(marker)
		hud.show_run()
		# Approaching the first star from the north previously hid the whole mage.
		marker.point_to(null, Vector2(15, -4), Vector2(15, -1), "Upgrade", Color.GOLD, 1.4)
		if marker.visible:
			failures.append("The close-range label must yield to the mage")
		hud.update_controls("Left stick", "R1", "Start")
		for caption in ["Golden egg  123 m", "Ward  19 m", "Crown  27 m"]:
			var ward: bool = caption.begins_with("Ward")
			var boss: bool = caption.begins_with("Crown")
			hud.update_run({"elapsed": 151.0, "sauce_seconds": 6, "kills": 157, "level": 11, "xp": 28,
				"xp_goal": 51, "health": 100, "max_health": 100, "deflect": true, "notice": "Skeletons fan out",
				"objective": "" if ward else "Goose champion in 29 s",
				"boss_name": "Necromancer General", "curse": "Tickets ×3 · 12 s" if boss else "",
				"boss_health": 100, "boss_max_health": 150 if boss else 0, "boss_enraged": boss,
				"lane_prompt": "Leave lane · 2 s" if boss else "",
				"ward": "Hold ward 0/8 s · +3 tickets · 44\u00a0s\u00a0left" if ward else "",
				"abilities": ["Disrespectful Lantern 1"]})
			for frame in 4:
				await process_frame
			_check_directions(marker, caption, hud._text_scale)
			if boss and hud._vitals.get_parent().get_global_rect().intersects(hud._boss_card.get_global_rect()):
				failures.append("Crown overlaps boosts at %s" % viewport)
		await _check_drafts(hud)
		hud.queue_free()
		await process_frame
	print("ARCADE_WAYFINDER_RESULT ", JSON.stringify({"failures": failures}))
	quit(0 if failures.is_empty() else 1)


func _check_directions(marker: Wayfinder, caption: String, scale: float) -> void:
	var font_size := roundi((16 if marker.size.x < 900 else 19) * scale)
	var text_size := Wayfinder.FACE.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var half := (text_size * 0.5).ceil() + Vector2(9, 4)
	marker._measure_clearance(half)
	var margin := half + Vector2.ONE * (Wayfinder.ARROW_LENGTH + 8)
	var screen := Rect2(margin, marker.size - 2 * margin)
	for i in 72:
		marker._heading = Vector2.from_angle(TAU * i / 72)
		var point := marker._edge_position(screen)
		var label := Rect2(point.round() - half, half * 2).grow(Wayfinder.ARROW_LENGTH)
		var mage := Rect2(marker.size * 0.5 - Vector2(28, 32), Vector2(56, 64))
		var clear := point.is_finite() and root.get_visible_rect().encloses(label) and not label.intersects(mage)
		for card: Control in marker._cards:
			if card.is_visible_in_tree() and label.intersects(card.get_global_rect()):
				clear = false
		if not clear:
			failures.append("%s %s at %d degrees, position %s" % [marker.size, caption, 5 * i, point])


func _check_drafts(hud: Hud) -> void:
	var normal := Rewards.new(41, Rewards.WEAPONS)
	normal.ranks.bell = 2
	normal.ranks.thunder = 1
	for id in ["turnip", "lantern", "seconds", "boots", "thunder", "magnet"]:
		normal._offer(id)
		if normal._offers.size() == 3:
			hud.show_upgrades(normal._offers, "Enter", 2, ["turnip"])
			await _check_details(hud, normal._offers)
			normal._offers.clear()
	for spell: String in Rewards.WEAPONS:
		var rewards := Rewards.new(443, Rewards.WEAPONS, spell)
		rewards.ranks[spell] = 5
		rewards.ranks[Rewards.PAIRINGS[spell].perk] = 2
		rewards.evolved_spell = spell
		rewards.pending = 1
		var offers := rewards.choices()
		hud.show_upgrades(offers)
		await _check_details(hud, offers)


func _check_details(hud: Hud, offers: Array) -> void:
	var detail: Label = hud._overlay.find_child("UpgradeDetailDescription", true, false)
	for i in offers.size():
		hud._buttons[i].grab_focus()
		for frame in 5:
			await process_frame
		var view := root.get_visible_rect()
		var area := hud._upgrade_scroll.get_global_rect()
		var card := detail.get_global_rect()
		var footer: Rect2 = hud._upgrade_confirm_hint.get_parent().get_global_rect()
		if detail.text != offers[i].description or not view.encloses(card) or not view.encloses(footer) or area.intersects(card) or footer.intersects(card):
			failures.append("%s detail %s or footer %s clipped in %s" % [offers[i].name, card, footer, view])
