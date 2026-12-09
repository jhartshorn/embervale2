extends SceneTree

const Campaign = preload("res://src/app/campaign_app.gd")
const Store = preload("res://src/save/campaign_store.gd")
const Session = preload("res://src/game/campaign_session.gd")

class ControlledStore extends Store:
	var started := Semaphore.new()
	var resume := Semaphore.new()
	var reject := false
	var delay_msec := 40

	func write_frozen_checkpoint(snapshot: Dictionary, slot: String) -> Dictionary:
		started.post()
		resume.wait()
		# A synchronous save without a drain would publish while this waits.
		OS.delay_msec(delay_msec)
		if reject: snapshot.state.coin = -1
		return super.write_frozen_checkpoint(snapshot, slot)


class TestStore extends Store:
	var reject := false

	func save_session(session: RefCounted, slot: String) -> bool:
		if reject:
			error = "Test synchronous write failed."
			return false
		return super.save_session(session, slot)


class TestCampaign extends Campaign:
	var worker: ControlledStore
	var interrupt_site_landing := false

	func _load_settings() -> void:
		settings.volume = 0.0

	func _save_settings() -> void:
		pass

	func _new_periodic_store() -> Store:
		worker = ControlledStore.new(store.directory)
		return worker

	func _mount_journey() -> void:
		super._mount_journey()
		if interrupt_site_landing:
			_handle_lifecycle_notification(NOTIFICATION_APPLICATION_FOCUS_OUT)


var events: Array[Dictionary] = []
var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	run.call_deferred()


func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition: failures.append(description)


func wait_for_completion(count: int) -> void:
	var deadline := Time.get_ticks_msec() + 5000
	while events.size() < count and Time.get_ticks_msec() < deadline:
		await process_frame
	check(events.size() == count, "automatic checkpoint completion %d arrives on the main thread" % count)


func wait_for_worker(worker: ControlledStore) -> bool:
	var deadline := Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < deadline:
		if worker.started.try_wait(): return true
		await process_frame
	return false


func run() -> void:
	var directory := OS.get_cache_dir().path_join("embervale-periodic-save-%d" % OS.get_process_id())
	var campaign := TestCampaign.new()
	root.add_child(campaign)
	campaign.store = TestStore.new(directory)
	campaign.periodic_checkpoint_completed.connect(func(event: Dictionary): events.append(event))
	campaign._begin(Session.PRIMARY_GEOGRAPHY, "00000000")
	for frame in 24: await physics_frame
	campaign.set_physics_process(false)
	var slot: String = campaign.slot
	var opened: RefCounted = campaign.store.load_session(slot)
	check(opened != null and campaign.store.last_checkpoint.get("revision") == 1 and events.is_empty(),
		"the initial checkpoint is available synchronously")
	campaign.session.data.coin = 51
	check(campaign._queue_periodic_checkpoint(), "queue an automatic checkpoint with a detached snapshot")
	check(await wait_for_worker(campaign.worker) and campaign.store.load_session(slot).data.coin == 38 and events.is_empty()
		and not campaign.tick_autosave(1.0, true, true), "a pending writer leaves frames and the prior checkpoint available")
	campaign.session.data.coin = 63
	campaign.autosave_pending = true
	campaign.worker.resume.post()
	await wait_for_completion(1)
	check(campaign.store.load_session(slot).data.coin == 51 and campaign.autosave_pending,
		"publication uses the frozen coin and keeps later pending progress")
	if not events.is_empty():
		var first := events[0]
		check(first.saved and first.dispatch_started_usec <= first.dispatch_finished_usec
			and first.started_usec <= first.published_usec and first.published_usec <= first.finished_usec,
			"completion reports dispatch and atomic publication timing")

	check(campaign._queue_periodic_checkpoint(), "queue the newer automatic snapshot before a manual save")
	check(await wait_for_worker(campaign.worker), "the older writer is already running before the manual save")
	campaign.session.data.coin = 89
	campaign.worker.resume.post()
	check(campaign._write_checkpoint("manual"), "an immediate manual save waits for the older writer")
	var entries: Array[Dictionary] = campaign.store.list_checkpoints()
	check(entries.size() == 4 and entries[0].kind == "manual" and entries[0].revision == 4
		and campaign.store.load_session(slot).data.coin == 89
		and campaign.store.load_checkpoint(slot, entries[1].id).data.coin == 63,
		"manual save publishes last and the preceding automatic revision keeps its original state")

	campaign.session.data.coin = 95
	check(campaign._queue_periodic_checkpoint(), "queue automatic progress before a rejected manual save")
	check(await wait_for_worker(campaign.worker), "the older writer is already running before the rejected manual save")
	campaign.session.data.coin = 97
	campaign.autosave_pending = true
	campaign.worker.resume.post()
	campaign.store.reject = true
	check(not campaign._write_checkpoint("manual") and campaign.autosave_pending
		and campaign.store.error == "Test synchronous write failed."
		and campaign.store.load_session(slot).data.coin == 95 and campaign.session.data.coin == 97,
		"draining an automatic save before a rejected manual write keeps newer pending progress")
	campaign.store.reject = false

	campaign.worker.reject = true
	campaign.session.data.coin = 102
	check(campaign._queue_periodic_checkpoint(), "queue a background write that will fail validation")
	campaign.worker.resume.post()
	await wait_for_completion(4)
	check(events.size() == 4 and not events[3].saved and events[3].published_usec == 0
		and campaign.autosave_pending and campaign.session.data.coin == 102
		and campaign.store.load_session(slot).data.coin == 95,
		"rejected work retains the previous file and rearms the live checkpoint")
	campaign.worker.reject = false
	check(campaign._queue_periodic_checkpoint(), "queue the retained progress again")
	campaign.worker.resume.post()
	await wait_for_completion(5)
	check(campaign.store.last_checkpoint.revision == 6 and campaign.store.load_session(slot).data.coin == 102,
		"retry publishes the live progress exactly once")

	var original: RefCounted = campaign.session
	var destination: RefCounted = campaign.store.load_session(slot)
	campaign.session.data.coin = 112
	campaign.worker.reject = true
	campaign.worker.delay_msec = 100
	check(campaign._queue_periodic_checkpoint(), "queue a write before a site landing changes the current journey")
	check(await wait_for_worker(campaign.worker), "the source checkpoint is still pending when landing starts")
	campaign.worker.resume.post()
	campaign.interrupt_site_landing = true
	await campaign._try_journey_landing(destination, slot, "", true)
	check(events.size() == 6 and not events[5].saved and campaign.session == original
		and campaign.autosave_pending and campaign.session.data.coin == 112
		and campaign.store.load_session(slot).data.coin == 102,
		"an interrupted site landing restores pending progress from a rejected source checkpoint")
	campaign.queue_free()
	await process_frame
	var folder := directory.path_join(slot)
	for file in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	DirAccess.remove_absolute(directory)
	print("CAMPAIGN_PERIODIC_SAVE_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
