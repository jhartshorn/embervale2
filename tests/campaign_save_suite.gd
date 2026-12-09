extends SceneTree
const Session = preload("res://src/game/campaign_session.gd")
const Store = preload("res://src/save/campaign_store.gd")
const Route = preload("res://src/world/campaign_route.gd")
const Landscape = preload("res://src/world/district_landscape.gd")

class PublicationStore extends Store:
 var fail_at := ""
 var failed_temporary := ""

 func _verify_staged_checkpoint(path: String, expected: PackedByteArray, parts: Dictionary) -> Dictionary:
  if not fail_at.is_empty():
   failed_temporary = path
   if fail_at == "replace_stage":
    # Simulate another valid same-size payload replacing the staged bytes.
    var before := FileAccess.get_file_as_string(path)
    var envelope: Dictionary = JSON.parse_string(before)
    var payload: String = envelope.payload
    var altered := payload.replace('"coin":99', '"coin":98')
    var after := before.replace(payload.json_escape(), altered.json_escape()).replace(envelope.sha256, altered.sha256_text())
    assert(before != after and after.to_utf8_buffer().size() == expected.size())
    var file := FileAccess.open(path, FileAccess.WRITE)
    assert(file != null)
    file.store_string(after)
    file.close()
    assert(super._read_history(path).state.coin == 98)
   elif fail_at == "verify":
    var file := FileAccess.open(path, FileAccess.WRITE)
    assert(file != null)
    file.store_string("interrupted checkpoint write")
    file.close()
   else:
    # A file cannot replace a directory, even when running with full permissions.
    assert(DirAccess.make_dir_absolute(path.get_basename() + ".json") == OK)
  return super._verify_staged_checkpoint(path, expected, parts)

class ReuseStore extends Store:
 var history_reads: Array[String] = []

 func _read_history(path: String) -> Dictionary:
  if path.get_extension() == "json": history_reads.append(path.get_file())
  return super._read_history(path)

func _initialize():
 var path = OS.get_cache_dir().path_join("embervale-campaign-test-" + str(OS.get_process_id()))
 var store = Store.new(path)
 var game = Session.new("00000001", "Mage")
 assert(game.manifest.seed == "00000001")
 assert(game.data.enemy_hp.is_empty() and game.data.kills.is_empty())
 # A schema-one checkpoint from before enemies gains empty combat records.
 var legacy = game.snapshot()
 legacy.state.erase("enemy_hp")
 legacy.state.erase("kills")
 legacy.revision = "1"
 var legacy_path = path.path_join("legacy")
 DirAccess.make_dir_recursive_absolute(legacy_path)
 var legacy_json = JSON.stringify(legacy)
 var legacy_file = FileAccess.open(legacy_path.path_join("a.json"), FileAccess.WRITE)
 legacy_file.store_string(JSON.stringify({"payload": legacy_json, "sha256": legacy_json.sha256_text()}))
 legacy_file.close()
 var legacy_loaded = store.load_session("legacy")
 assert(legacy_loaded != null and legacy_loaded.data.enemy_hp.is_empty() and legacy_loaded.data.kills.is_empty())
 # Kills and partial enemy health persist through the regular dual-copy store.
 var wounded_id = "enemy/-101024/921600/0"
 var dead_id = "enemy/-101025/921600/0"
 var ogre_id = "nessa/gate/1"
 game.data.enemy_hp[wounded_id] = 17
 game.data.enemy_hp[ogre_id] = 101
 game.data.enemy_hp[dead_id] = 0
 game.data.kills[dead_id] = true
 assert(store.save_session(game, "combat"))
 var combat = store.load_session("combat")
 assert(combat != null and combat.data.enemy_hp[wounded_id] == 17 and combat.data.enemy_hp[ogre_id] == 101 and combat.data.kills[dead_id])
 var invalid_combat = combat.snapshot()
 invalid_combat.revision = "1"
 invalid_combat.state.enemy_hp[wounded_id] = 0
 assert(not store.validate(invalid_combat).is_empty())
 invalid_combat = combat.snapshot()
 invalid_combat.revision = "1"
 invalid_combat.state.kills[dead_id] = false
 assert(not store.validate(invalid_combat).is_empty())
 invalid_combat = combat.snapshot()
 invalid_combat.revision = "1"
 invalid_combat.state.kills["enemy/bad/921600/0"] = true
 assert(not store.validate(invalid_combat).is_empty())
 # Isolate the existing checkpoint assertions from the combat fixture.
 game.data.enemy_hp.clear()
 game.data.kills.clear()
 game.data.position = [1024.0, 5.0, -512.0]
 game.data.hp = 9
 assert(store.save_session(game, "test"))
 game.data.coin = 77
 assert(store.save_session(game, "test"))
 var loaded = store.load_session("test")
 assert(loaded != null and loaded.data.calling == "Mage" and loaded.data.coin == 77 and loaded.data.hp == 9)
 assert(loaded.data.origin_chunk == [8, -4] and loaded.data.position == [0.0, 5.0, 0.0])
 assert(loaded.data.last_safe_position == [-1024.0, 0.1, 512.0])
 var file = FileAccess.open(path.path_join("test/b.json"), FileAccess.WRITE)
 file.store_string("broken")
 file.close()
 loaded = store.load_session("test")
 assert(loaded != null and loaded.data.coin == 38)
 loaded.data.position = [33.0, 3.0, 42.0]
 loaded.data.origin_chunk = [-101024, 921600]
 assert(store.save_session(loaded, "distant"))
 var distant = store.load_session("distant")
 assert(distant != null and distant.data.origin_chunk == [-101024, 921600] and distant.data.position == [33.0, 3.0, 42.0])
 var invalid = distant.snapshot()
 invalid.revision = "1"
 invalid.state.origin_chunk = [1099511627777, 0]
 assert(not store.validate(invalid).is_empty())
 assert(store.load_session("test").data.coin == 38)
 var future = game.snapshot()
 future.schema = 2
 future.revision = "2"
 var encoded = JSON.stringify(future)
 file = FileAccess.open(path.path_join("test/b.json"), FileAccess.WRITE)
 file.store_string(JSON.stringify({"payload": encoded, "sha256": encoded.sha256_text()}))
 file.close()
 assert(store.load_session("test") == null)
 assert(store.error.contains("unsupported schema"))
 assert(not store.save_session(game, "test"))
 assert(store.error.contains("unsupported schema"))
 # A primary slot from before the Hush record and road catalog keeps its
 # saved fallback recipe and opens with the village present.
 var old_primary = Session.new("00000001", "Mage", Session.PRIMARY_GEOGRAPHY)
 old_primary.data.erase("court_breach")
 var fallback_district = Session.DistrictSession.new("00000001", "Mage")
 fallback_district.manifest = Session.Generator.make("00000001", true)
 fallback_district.data.position = [-92.0, 0.3, -20.0]
 fallback_district.data.last_safe_position = [-93.0, 0.2, -20.0]
 fallback_district.data.yaw = 0.25
 old_primary.capture_district(fallback_district)
 old_primary.data.campaign_space = "district"
 old_primary.data.origin_chunk = [4, 0]
 old_primary.data.position = [38.0, 0.15, 0.0]
 old_primary.data.last_safe_position = old_primary.data.position.duplicate()
 var first_route = old_primary.snapshot()
 first_route.revision = "1"
 first_route.manifest.route = Route.make(fallback_district.manifest)
 assert(store.validate(first_route).is_empty())
 var migrated_route = store.restore_snapshot(first_route)
 assert(migrated_route.manifest.route == Route.make(fallback_district.manifest, true))
 old_primary.manifest.erase("route")
 assert(store.save_session(old_primary, "legacy-primary"))
 old_primary = store.load_session("legacy-primary")
 assert(not old_primary.data.has("court_breach"))
 assert(old_primary.manifest.route == Route.make(fallback_district.manifest, true))
 assert(old_primary.manifest.route != Route.make(Session.Generator.make("00000001"), true))
 assert(old_primary.data.campaign_space == "overland" and old_primary.data.yaw == 0.25)
 assert(old_primary.data.origin_chunk == [4, -4])
 assert(old_primary.data.position == [52.0, 0.3, 108.0])
 assert(old_primary.data.last_safe_position == [51.0, 0.2, 108.0])
 var district = store.restore_district(old_primary)
 assert(district.has_hush() and district.data.hush.site == "present")
 assert(not district.data.has("festival"))
 assert(district.data.hush.crossing == "hidden" and district.hush_people().size() == 3)
 old_primary.capture_district(district)
 assert(store.save_session(old_primary, "legacy-primary"))
 assert(store.load_session("legacy-primary").data.district.state.hush.site == "present")
 assert(store.load_session("legacy-primary").manifest.route == old_primary.manifest.route)
 var altered = old_primary.snapshot()
 altered.revision = "1"
 altered.manifest.route.sites.nessa_fort.position_cm[0] += 20000
 assert(store.validate(altered).contains("campaign roads do not match"))
 altered = old_primary.snapshot()
 altered.revision = "1"
 altered.state.road_story = {"nessa_fort": "orders"}
 assert(store.validate(altered).contains("expedition is incomplete"))
 altered.state.road_story = {"pale_court": "tablet"}
 assert(store.validate(altered).contains("Invalid King’s Road progress"))
 var new_primary = Session.new("00000001", "Mage", Session.PRIMARY_GEOGRAPHY)
 assert(new_primary.data.district.state.has("festival"))
 check_unified_surface(new_primary, store)
 var future_court = new_primary.snapshot()
 future_court.revision = "1"
 future_court.state.court_breach.version += 1
 assert(store.validate(future_court).contains("different generator"))
 altered = new_primary.snapshot()
 altered.revision = "1"
 altered.state.district.state.festival = {"version": 1, "briefing": "halia", "steps": []}
 assert(store.validate(altered).contains("market crisis is not available"))
 altered.state.district.state.festival.steps = ["family_hold"]
 assert(store.validate(altered).contains("Invalid market festival record"))
 var future_route = old_primary.snapshot()
 future_route.revision = "3"
 future_route.manifest.route.version += 1
 var future_path = path.path_join("legacy-primary/a.json")
 var future_road_json = JSON.stringify(future_route)
 file = FileAccess.open(future_path, FileAccess.WRITE)
 file.store_string(JSON.stringify({"payload": future_road_json, "sha256": future_road_json.sha256_text()}))
 file.close()
 assert(store.load_session("legacy-primary") == null and store.error.contains("different generator"))
 assert(not store.save_session(old_primary, "legacy-primary") and store.error.contains("different generator"))
 check_history(path)
 check_publication_failures(path)
 check_history_collisions(path)
 check_verified_history_reuse(path)
 check_exploration_roundtrip(path)
 for slot in ["test", "distant", "legacy", "combat", "legacy-primary", "history", "publication", "collisions", "reuse", "exploration"]:
  for name in DirAccess.get_files_at(path.path_join(slot)): DirAccess.remove_absolute(path.path_join(slot).path_join(name))
  DirAccess.remove_absolute(path.path_join(slot))
 DirAccess.remove_absolute(path)
 print("CAMPAIGN_SAVE_CHECK PASSED")
 quit()

func check_unified_surface(journey: RefCounted, store: RefCounted) -> void:
 var district: RefCounted = store.restore_district(journey)
 var offset := Landscape.offset_for(district.manifest)
 var position: Array = journey.data.position
 var origin: Array = journey.data.origin_chunk
 assert(journey.data.campaign_space == "overland" and district.manifest.geography_recipe == Session.Generator.CAMPAIGN_GEOGRAPHY)
 assert(Vector2(position[0] + origin[0] * Session.CHUNK_SIZE, position[2] + origin[1] * Session.CHUNK_SIZE)
  == Vector2(district.data.position[0], district.data.position[2]) + offset)

 journey.bind_surface_district(district)
 journey.advance(901)
 assert(district.data.tick == Session.START_TICK + 901 and district.data.cart.status == "approaching")
 assert(journey.data.tick == district.data.tick)
 district.data.coin = 87
 journey.commit_surface_district()
 assert(journey.data.coin == 87)
 var pose := Vector3(-90.0, 3.5, -24.0)
 journey.sync_surface_district(pose, pose, PI)
 journey.sync_surface_district(Vector3(110000.0, 3.5, 0.0), Vector3(110000.0, 3.5, 0.0), PI)
 assert(district.data.position == [-90.0, 3.5, -24.0])
 var checkpoint: Dictionary = journey.snapshot()
 checkpoint.revision = "1"
 assert(store.validate(checkpoint).is_empty() and checkpoint.state.district.state.tick is String)
 var replacement: Dictionary = journey.data.duplicate(true)
 replacement.district.state.discovered.append("bridge")
 journey.data = replacement
 journey.sync_surface_district(pose, pose, PI)
 assert("bridge" in district.data.discovered and is_same(journey.data.district.state, district.data))
 journey.bind_surface_district(null)
 assert(journey.data.district.state.tick is String)

func check_history(path: String) -> void:
 var store = Store.new(path)
 var journey = Session.new("00000001", "Mage")
 journey.data.coin = 71
 assert(store.save_session(journey, "history"))
 journey.data.coin = 72
 assert(store.save_session(journey, "history"))
 journey.data.coin = 73
 assert(store.save_checkpoint(journey, "history"))
 var first_id: String = store.last_checkpoint.id
 var first_timestamp: float = store.last_checkpoint.timestamp
 journey.data.coin = 74
 assert(store.save_checkpoint(journey, "history", "manual"))
 var manual_id: String = store.last_checkpoint.id
 journey.data.coin = 75
 assert(store.save_checkpoint(journey, "history"))
 var newest_id: String = store.last_checkpoint.id
 var history_path := path.path_join("history")
 # A clock tie still shows later revisions first.
 for id in [manual_id, newest_id]:
  rewrite_history(history_path.path_join(id + ".json"), func(payload, metadata):
   payload.checkpoint.timestamp = first_timestamp
   metadata.timestamp = first_timestamp)

 # A restarted store sees both old copies and every new checkpoint.
 store = Store.new(path)
 var entries: Array = store.list_checkpoints().filter(func(entry): return entry.slot == "history")
 assert(entries.size() == 5)
 assert(entries[0].id == newest_id and entries[0].kind == "auto")
 assert(entries[1].id == manual_id and entries[1].kind == "manual")
 assert(entries[1].seed == "00000001" and entries[1].calling == "Mage")
 assert(entries[1].timestamp > 0 and entries[1].tick == journey.data.tick)
 assert(entries[2].id == first_id and entries[2].kind == "auto")
 assert(entries[3].kind == "legacy" and entries[4].kind == "legacy")
 assert(store.load_checkpoint("history", "a").data.coin == 71)
 assert(store.load_checkpoint("history", "b").data.coin == 72)
 assert(store.load_checkpoint("history", first_id).data.coin == 73)
 assert(store.load_checkpoint("history", manual_id).data.coin == 74)
 assert(store.load_session("history").data.coin == 75)
 assert(store.load_checkpoint("history", "../history/a") == null)

 # Saving after loading an earlier point leaves newer history intact.
 var earlier = store.load_checkpoint("history", first_id)
 earlier.data.coin = 76
 assert(store.save_checkpoint(earlier, "history", "manual"))
 assert(store.load_checkpoint("history", newest_id).data.coin == 75)
 assert(store.load_session("history").data.coin == 76)
 var latest_path: String = history_path.path_join(store.last_checkpoint.id + ".json")
 var temporary := FileAccess.open(latest_path.get_basename() + ".tmp", FileAccess.WRITE)
 temporary.store_string(FileAccess.get_file_as_string(latest_path))
 temporary.close()
 var damaged := FileAccess.open(latest_path, FileAccess.WRITE)
 damaged.store_string("interrupted write")
 damaged.close()
 assert(store.load_checkpoint("history", store.last_checkpoint.id) == null)
 assert(store.load_session("history").data.coin == 75)
 entries = store.list_checkpoints().filter(func(entry): return entry.slot == "history")
 assert(entries.size() == 5)
 earlier.data.coin = -1
 assert(not store.save_checkpoint(earlier, "history", "manual"))
 assert(store.load_checkpoint("history", first_id).data.coin == 73)
 assert(store.load_session("history").data.coin == 75)

 # Recomputed checksums cannot make an invalid game state loadable.
 for id in [manual_id, newest_id]:
  var invalid_path := history_path.path_join(id + ".json")
  rewrite_history(invalid_path, func(payload, _metadata): payload.state.coin = -1)
  assert(store._read_history(invalid_path).state.coin == -1)
  assert(store.load_checkpoint("history", id) == null)
 assert(store.load_session("history").data.coin == 73)

func check_publication_failures(path: String) -> void:
 var store := PublicationStore.new(path)
 var game := Session.new()
 const SLOT := "publication"
 var folder := path.path_join(SLOT)
 assert(store.save_checkpoint(game, SLOT, "manual"))
 var first := store.last_checkpoint.duplicate()
 var first_path := folder.path_join(first.id + ".json")
 var original := FileAccess.get_file_as_string(first_path)
 game.data.coin = 99
 for failure in ["verify", "replace_stage", "publish"]:
  store.fail_at = failure
  assert(not store.save_checkpoint(game, SLOT, "manual"))
  var expected := "Cannot publish" if failure == "publish" else "Checkpoint verification failed"
  assert(store.error.begins_with(expected))
  assert(not FileAccess.file_exists(store.failed_temporary))
  assert(store.last_checkpoint == first and store.list_checkpoints().filter(
   func(entry): return entry.slot == SLOT).size() == 1)
  assert(store.load_session(SLOT).data.coin == 38 and FileAccess.get_file_as_string(first_path) == original)
  if failure == "publish":
   assert(DirAccess.remove_absolute(store.failed_temporary.get_basename() + ".json") == OK)
 store.fail_at = ""

 # A completely written temporary file left by process death stays unpublished.
 var orphan := folder.path_join("checkpoint_0000000000000000009_0000000000000000.tmp")
 write_fixture(orphan, original)
 rewrite_history(orphan, func(payload, _metadata):
  payload.revision = "9"
  payload.state.coin = 900)
 var orphan_bytes := FileAccess.get_file_as_string(orphan)
 assert(store._read_history(orphan).state.coin == 900)
 assert(store.list_checkpoints().filter(func(entry): return entry.slot == SLOT).size() == 1)
 assert(store.load_session(SLOT).data.coin == 38)
 assert(store.save_checkpoint(game, SLOT, "manual") and store.last_checkpoint.revision == 2)
 assert(store.load_session(SLOT).data.coin == 99 and FileAccess.get_file_as_string(orphan) == orphan_bytes)

 # An unavailable save directory never changes the file occupying that path.
 var blocked := path.path_join("blocked")
 write_fixture(blocked, "keep this file")
 var unavailable := Store.new(blocked)
 # Godot logs this deliberately triggered filesystem error before returning it.
 var print_errors := Engine.print_error_messages
 Engine.print_error_messages = false
 var saved := unavailable.save_checkpoint(game, SLOT)
 Engine.print_error_messages = print_errors
 assert(not saved and unavailable.error == "Cannot create the save directory.")
 assert(FileAccess.get_file_as_string(blocked) == "keep this file")
 assert(DirAccess.remove_absolute(blocked) == OK)


func check_exploration_roundtrip(path: String) -> void:
 const SLOT := "exploration"
 var store := Store.new(path)
 var game := Session.new("00000000", "Fighter", Session.PRIMARY_GEOGRAPHY)
 var surface := Store.MapExploration.new_cell_record()
 for z in range(-50, 50):
  for x in range(4100, 4200): surface["%d,%d" % [x, z]] = true
 surface["-4294967396,4294967409"] = true
 game.data.map_exploration = {"surface": surface, "hush": {"quoted \"cell\"\\": false}}
 assert(store.save_checkpoint(game, SLOT))
 var first_id: String = store.last_checkpoint.id
 game.data.coin = 76
 assert(store.save_checkpoint(game, SLOT))
 var first: RefCounted = store.load_checkpoint(SLOT, first_id)
 assert(first.data.map_exploration == game.data.map_exploration and first.data.coin == 38)
 var stable: RefCounted = store.load_session(SLOT)
 assert(stable.data.map_exploration == game.data.map_exploration and stable.data.coin == 76)
 var explored := Store.MapExploration.new()
 explored._load_cells(stable.data, "surface", PackedInt64Array([0, 0]))
 assert(Store.MapExploration.is_typed_cell_record(stable.data.map_exploration.surface))
 assert(Store.MapExploration.is_typed_cell_record(stable.snapshot().state.map_exploration.surface))
 surface.erase("4100,-50")
 surface["4200,-50"] = true
 assert(store.save_checkpoint(game, SLOT))
 var latest: RefCounted = Store.new(path).load_session(SLOT)
 assert(latest.data.map_exploration == game.data.map_exploration and stable.data.map_exploration.surface.has("4100,-50"))
 var changed_route: Dictionary = latest.snapshot()
 changed_route.revision = "4"
 assert(store.validate(changed_route).is_empty())
 changed_route.manifest.route.sites.wayfarers_rest.position_cm[0] += 1
 assert(store.validate(changed_route) == "The saved campaign roads do not match the district.")
 var published := path.path_join(SLOT).path_join(store.last_checkpoint.id + ".json")
 var legacy_reader := Store.DistrictStore.new()
 var payload := legacy_reader._decode_envelope(FileAccess.get_file_as_string(published))
 assert(payload.state.map_exploration == game.data.map_exploration and payload.state.coin == 76)
 # An unfamiliar legacy record must survive both observing and rewriting.
 game.data.map_exploration.hush["121,122"] = [false, "preserve"]
 explored._load_cells(game.data, "hush", PackedInt64Array([0, 0]))
 assert(not Store.MapExploration.is_typed_cell_record(game.data.map_exploration.hush))
 assert(store.save_checkpoint(game, SLOT))
 assert(store.load_session(SLOT).data.map_exploration == game.data.map_exploration)


func check_history_collisions(path: String) -> void:
 const SLOT := "collisions"
 const FIRST_WRITER := "checkpoint_0000000000000000002_0000000000000000"
 const SECOND_WRITER := "checkpoint_0000000000000000002_ffffffffffffffff"
 var store := Store.new(path)
 var game := Session.new()
 assert(store.save_checkpoint(game, SLOT))
 game.data.coin = 91
 assert(store.save_checkpoint(game, SLOT))
 var folder := path.path_join(SLOT)
 var first_path := folder.path_join(FIRST_WRITER + ".json")
 var second_path := folder.path_join(SECOND_WRITER + ".json")
 var first_time: float = store.last_checkpoint.timestamp
 assert(DirAccess.rename_absolute(folder.path_join(store.last_checkpoint.id + ".json"), first_path) == OK)
 write_fixture(second_path, FileAccess.get_file_as_string(first_path))
 rewrite_history(second_path, func(payload, metadata):
  payload.checkpoint.timestamp = first_time + 1.0
  payload.state.coin = 92
  metadata.timestamp = first_time + 1.0)
 assert(store.load_session(SLOT).data.coin == 92)
 rewrite_history(second_path, func(payload, metadata):
  payload.checkpoint.timestamp = first_time
  metadata.timestamp = first_time)
 assert(store.load_session(SLOT).data.coin == 91)
 assert(store.load_checkpoint(SLOT, FIRST_WRITER).data.coin == 91)
 assert(store.load_checkpoint(SLOT, SECOND_WRITER).data.coin == 92)

 # A valid checksum protects the body. The filename and header must agree too.
 rewrite_history(first_path, func(_payload, metadata): metadata.seed = "00000001")
 assert(store._read_history(first_path).is_empty() and store.load_checkpoint(SLOT, FIRST_WRITER) == null)
 assert(store.load_session(SLOT).data.coin == 92)
 rewrite_history(second_path, func(payload, _metadata): payload.revision = "3")
 assert(store._read_history(second_path).revision == "3" and store.load_checkpoint(SLOT, SECOND_WRITER) == null)
 assert(store.load_session(SLOT).data.coin == 38)
 var first_bytes := FileAccess.get_file_as_string(first_path)
 var second_bytes := FileAccess.get_file_as_string(second_path)
 game.data.coin = 93
 assert(store.save_checkpoint(game, SLOT) and store.last_checkpoint.revision == 3)
 assert(store.load_session(SLOT).data.coin == 93)
 assert(FileAccess.get_file_as_string(first_path) == first_bytes and FileAccess.get_file_as_string(second_path) == second_bytes)


func check_verified_history_reuse(path: String) -> void:
 const SLOT := "reuse"
 var store := ReuseStore.new(path)
 var game := Session.new()
 for coin in [110, 111, 112]:
  game.data.coin = coin
  assert(store.save_checkpoint(game, SLOT))
 assert(store.history_reads.is_empty(), "Appended checkpoints reuse verified prior summaries")
 var latest_id: String = store.last_checkpoint.id
 var file := path.path_join(SLOT).path_join(latest_id + ".json")
 var original := FileAccess.get_file_as_string(file)
 var envelope: Dictionary = JSON.parse_string(original)
 var unsupported: String = envelope.payload.replace('"schema":1,', '"schema":2,')
 assert(unsupported != envelope.payload)
 var replaced := original.replace(JSON.stringify(envelope.payload), JSON.stringify(unsupported)) \
  .replace(envelope.sha256, unsupported.sha256_text())
 assert(replaced.to_utf8_buffer().size() == original.to_utf8_buffer().size())
 write_fixture(file, replaced)
 assert(not store.save_checkpoint(game, SLOT) and store.error.contains("unsupported schema"))
 assert(store.history_reads == [latest_id + ".json"] and FileAccess.get_file_as_string(file) == replaced)
 assert(DirAccess.remove_absolute(file) == OK)

 # An independent store recreates the revision with a new immutable filename.
 var independent := Store.new(path)
 game.data.coin = 113
 assert(independent.save_checkpoint(game, SLOT) and independent.last_checkpoint.revision == 3)
 store.history_reads.clear()
 game.data.coin = 114
 assert(store.save_checkpoint(game, SLOT) and store.last_checkpoint.revision == 4)
 assert(store.history_reads == [independent.last_checkpoint.id + ".json"])
 assert(store.load_checkpoint(SLOT, independent.last_checkpoint.id).data.coin == 113)
 assert(store.load_session(SLOT).data.coin == 114)


static func write_fixture(path: String, contents: String) -> void:
 var file := FileAccess.open(path, FileAccess.WRITE)
 assert(file != null)
 file.store_string(contents)
 file.close()


func rewrite_history(path: String, update: Callable) -> void:
 var envelope: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
 var payload: Dictionary = JSON.parse_string(envelope.payload)
 update.call(payload, envelope.metadata)
 var encoded := JSON.stringify(payload)
 var body := JSON.stringify({"payload": encoded, "sha256": encoded.sha256_text()})
 var file := FileAccess.open(path, FileAccess.WRITE)
 file.store_string("{\"metadata\":" + JSON.stringify(envelope.metadata) + ",\n" + body.substr(1))
 file.close()
