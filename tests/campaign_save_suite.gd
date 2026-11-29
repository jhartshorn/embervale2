extends SceneTree
const Session = preload("res://src/game/campaign_session.gd")
const Store = preload("res://src/save/campaign_store.gd")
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
 game.data.enemy_hp[wounded_id] = 17
 game.data.enemy_hp[dead_id] = 0
 game.data.kills[dead_id] = true
 assert(store.save_session(game, "combat"))
 var combat = store.load_session("combat")
 assert(combat != null and combat.data.enemy_hp[wounded_id] == 17 and combat.data.kills[dead_id])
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
 for slot in ["test", "distant", "legacy", "combat"]:
  for name in DirAccess.get_files_at(path.path_join(slot)): DirAccess.remove_absolute(path.path_join(slot).path_join(name))
  DirAccess.remove_absolute(path.path_join(slot))
 DirAccess.remove_absolute(path)
 print("CAMPAIGN_SAVE_CHECK PASSED")
 quit()
