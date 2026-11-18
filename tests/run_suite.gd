extends SceneTree

const Generator = preload("res://src/world/generator.gd")
const Session = preload("res://src/game/session.gd")
const App = preload("res://src/app/main.gd")
const Router = preload("res://src/input/router.gd")
const Store = preload("res://src/save/store.gd")
var failures: Array[String] = []
var assertions = 0

func check(condition: bool, message: String) -> void:
	assertions += 1
	if not condition:
		failures.append(message)
		printerr("FAIL · " + message)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	check(Generator.fnv("") == 0x811C9DC5, "empty FNV vector")
	check(Generator.fnv("hello") == 0x4F9F2CAB, "hello FNV vector")
	check(Generator.canonical_seed("  ffffffff ") == "FFFFFFFF", "seed canonicalisation")
	check(Generator.canonical_seed("１２３４５６７８").is_empty(), "reject non-ASCII seed")
	for ordinal in 2048:
		var seed = "%08X" % ordinal
		var manifest = Generator.make(seed)
		check(Generator.validate(manifest).is_empty(), "manifest " + seed)
		check(Generator.digest(manifest) == Generator.digest(Generator.make(seed)), "repeatability " + seed)
	check(Generator.make("00000000").profile == 0, "reference seed zero")
	check(Generator.make("00000001").profile == 1, "reference seed one")
	check(Generator.validate(Generator.make("FFFFFFFF", true)).is_empty(), "safe fallback with maximum seed")
	var cast = {}
	for name in Generator.make("00000000").names.values(): cast[name] = true
	check(cast.size() == 8, "eight distinct speaking names")
	for profile in 2:
		var session = Session.new("%08X" % profile)
		check(session.data.tick == 95400, "initial clock")
		session.advance(900)
		check(session.data.cart.status == "approaching", "autonomous departure")
		session.advance(900)
		check(session.data.cart.status == "waiting", "blocked cart waits")
		session.command("agreement")
		session.advance(1)
		check(session.data.cart.status == "travelling", "opened crossing resumes cart")
		session.advance(2400)
		check(session.data.delivered and session.data.supply == 3, "offscreen delivery")
		var coin = session.data.coin
		session.command("reward")
		session.command("reward")
		check(session.data.coin == coin + 35, "reward exactly once")
		check(session.command("take_cargo").contains("accounted"), "arrival wins over stale pickup")
	var carried = Session.new()
	carried.command("take_cargo")
	carried.command("deliver")
	check(carried.data.authority == "unsettled", "foot delivery preserves authority")
	carried.command("materials")
	carried.command("repair")
	check(carried.data.authority == "local" and carried.data.delivered, "repair after foot delivery")
	for id in ["tally", "ledger", "order", "keeper"]: carried.add_evidence(id)
	check(carried.can_conclude(), "independent evidence route")
	carried.command("publish")
	var coin_after = carried.data.coin
	carried.command("restitution")
	check(carried.data.coin == coin_after, "case settlement once")
	carried.command("lantern")
	carried.command("mechanism")
	carried.command("register")
	check(carried.data.lantern and carried.data.mechanism, "shared exploration capability")
	var store = Store.new("user://qa_suite_saves")
	var slot = "suite_roundtrip"
	check(store.save_session(carried, slot), "snapshot write: " + store.error)
	var loaded = store.load_session(slot)
	check(loaded != null, "snapshot load: " + store.error)
	if loaded != null:
		check(loaded.data.case_outcome == "publish" and loaded.data.delivered, "outcome survives reload")
		check(loaded.manifest == carried.manifest, "manifest survives reload")
		check(loaded.data.tick == carried.data.tick, "clock survives reload")
	var legacy_slot = store.new_slot()
	var legacy = carried.snapshot()
	legacy.revision = "1"
	legacy.state.erase("completed")
	DirAccess.make_dir_recursive_absolute(store.directory.path_join(legacy_slot))
	write_fixture(store.directory.path_join(legacy_slot + "/a.json"), legacy)
	var legacy_session = store.load_session(legacy_slot)
	check(legacy_session != null and legacy_session.can_finish() and not legacy_session.data.get("completed", false), "older resolved checkpoints can still play the new return conversation")
	# Recovery keeps the previous complete copy when the newest write is cut.
	var recovery_slot = store.new_slot()
	check(store.save_session(carried, recovery_slot), "recovery baseline")
	carried.data.coin += 1
	check(store.save_session(carried, recovery_slot), "second recovery revision")
	var records = store.candidates(recovery_slot)
	var latest_path = store.directory.path_join(recovery_slot + "/" + records[0].copy + ".json")
	var file = FileAccess.open(latest_path, FileAccess.WRITE)
	file.store_string("{\"payload\":")
	file.close()
	var recovered = store.load_session(recovery_slot)
	check(recovered != null and recovered.data.coin == carried.data.coin - 1, "recover after truncated inactive copy")
	check(store.save_session(carried, recovery_slot), "rewrite failed copy without overwriting valid baseline")
	var incompatible_slot = store.new_slot()
	check(store.save_session(carried, incompatible_slot), "incompatibility baseline")
	var unsupported = carried.snapshot()
	unsupported.schema = 999
	unsupported.revision = "2"
	write_fixture(store.directory.path_join(incompatible_slot + "/b.json"), unsupported)
	check(store.load_session(incompatible_slot) == null and store.error.contains("unsupported"), "newer schema blocks silent fallback")
	check(not store.save_session(carried, incompatible_slot), "newer schema is preserved on accidental save")
	var variant = carried.snapshot()
	variant.revision = "1"
	variant.manifest.home = "A previously generated village"
	variant.manifest_hash = Generator.digest(variant.manifest)
	check(store.validate(variant).is_empty(), "stored geography and labels survive a new-game generator change")
	variant.state.hp = -1
	check(not store.validate(variant).is_empty(), "reject impossible health")
	variant.state.hp = 100
	variant.state.tick = "9223372036854775808"
	check(not store.validate(variant).is_empty(), "reject tick overflow")
	for malformed in [{"position": [0, 0]}, {"cart": false}, {"evidence": []}, {"selected_ability": 2}, {"hp": 1000}, {"delivered": "yes"}, {"completed": "yes"}, {"completed": true, "case_outcome": ""}]:
		var invalid = carried.snapshot()
		invalid.revision = "1"
		invalid.state.merge(malformed, true)
		check(not store.validate(invalid).is_empty(), "reject malformed saved state " + str(malformed))
	var unrevealed = Session.new()
	check(unrevealed.lead_target() == "carter", "a new journey points to the person offering the job")
	var opening_hint: String = unrevealed.current_hint(0)
	unrevealed.command("accept")
	check(unrevealed.lead_target() != "carter" and unrevealed.current_hint(0) != opening_hint, "accepting the job replaces the opening objective and hint")
	var after_accept: Dictionary = unrevealed.objectives()
	check(not str(after_accept.delivery).is_empty() and not str(after_accept.investigation).is_empty(), "the journal has separate delivery and investigation objectives")
	unrevealed.add_evidence("blank_sign")
	check(not unrevealed.can_conclude(), "the blank road sign establishes a question without proving an accusation")
	unrevealed.command("register")
	check(not unrevealed.data.evidence.has("register"), "unopened archive never grants charter evidence")
	unrevealed.command("publish")
	check(unrevealed.data.case_outcome.is_empty() and not unrevealed.data.case_reward, "unsupported accusation grants neither a reveal nor a reward")
	unrevealed.command("persuade")
	var roll = unrevealed.data.checks.reeve.roll
	unrevealed.command("persuade")
	check(unrevealed.data.checks.reeve.roll == roll, "persistent check cannot be rerolled")
	var alternate = Session.new("00000001", "Mage")
	for id in ["testimony", "signature"]: alternate.add_evidence(id)
	alternate.command("lantern")
	alternate.command("mechanism")
	alternate.command("register")
	alternate.command("stone")
	check(alternate.can_conclude(), "firsthand testimony and physical archive clues support the alternate route")
	alternate.command("restitution")
	alternate.command("finish")
	check(alternate.data.case_outcome == "restitution" and not alternate.data.get("completed", false), "the accusation can be resolved early, but a missing delivery keeps the quest open")
	alternate.command("take_cargo")
	alternate.command("deliver")
	alternate.command("finish")
	check(alternate.data.get("completed", false) and not alternate.data.reward_claimed, "the epilogue follows both story outcomes without requiring payment")
	var finished_slot = store.new_slot()
	check(store.save_session(alternate, finished_slot), "save the completed alternate path")
	var finished = store.load_session(finished_slot)
	check(finished != null and finished.data.get("completed", false) and finished.data.case_outcome == "restitution", "the completed epilogue and chosen resolution survive reload")
	var dying = Session.new()
	dying.data.coin = 39
	dying.defeat()
	check(dying.data.coin == 20 and dying.data.death_cache.coin == 19, "odd-coin defeat")
	dying.collect_cache()
	dying.collect_cache()
	check(dying.data.coin == 39, "cache pays once")
	dying.defeat()
	var first_cache = dying.data.death_cache.id
	dying.defeat()
	check(dying.data.death_cache.id != first_cache and dying.data.death_cache.coin == 10, "second defeat replaces the earlier coin cache")
	var router = Router.new()
	router.emulation = true
	var press = InputEventKey.new()
	press.physical_keycode = KEY_K
	press.pressed = true
	check(router.parse(press, true) == "ui_accept", "emulated lower face confirms without hardware")
	router.profile = "south_b"
	check(router.hint("interact") == "B", "ABXY glyph profile")
	router.emulated_keys[KEY_W] = true
	check(router.movement().y < 0, "emulated movement without joypad list")
	router.clear()
	check(router.movement().length() == 0, "emulation releases on clear")
	router.settings.joy = {"interact": JOY_BUTTON_Y}
	check(router.hint("ui_accept") == router.hint("interact"), "menu hints follow remapped confirmation")
	router.emulation = false
	router.source = "keyboard"
	router.pending_rebind = "interact"
	press.physical_keycode = KEY_W
	check(router.parse(press, true) == "rebind_reserved", "remapping cannot steal a fixed movement key")
	press.physical_keycode = KEY_SPACE
	check(router.parse(press, true) == "rebound" and router.hint("jump") == "E", "keyboard remapping swaps the conflicting gameplay binding")
	router.pending_rebind = "jump"
	press.physical_keycode = KEY_ESCAPE
	check(router.parse(press, true) == "rebound" and router.pending_rebind.is_empty(), "Escape cancels remapping")
	print("EMBERVALE_TEST_RESULT " + JSON.stringify({"assertions": assertions, "failures": failures, "manifest_hashes": {"00000000": Generator.digest(Generator.make("00000000")), "00000001": Generator.digest(Generator.make("00000001"))}}))
	quit(0 if failures.is_empty() else 1)

func write_fixture(path: String, payload: Dictionary) -> void:
	var encoded = JSON.stringify(payload)
	var file = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"payload": encoded, "sha256": encoded.sha256_text()}))
	file.close()
