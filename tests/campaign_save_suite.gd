extends SceneTree
const Session = preload("res://src/game/campaign_session.gd")
const Store = preload("res://src/save/campaign_store.gd")
func _initialize():
 var path = OS.get_cache_dir().path_join("embervale-campaign-test-" + str(OS.get_process_id()))
 var store = Store.new(path)
 var game = Session.new("00000001", "Mage")
 assert(game.manifest.seed == "00000001")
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
 for slot in ["test", "distant"]:
  for name in DirAccess.get_files_at(path.path_join(slot)): DirAccess.remove_absolute(path.path_join(slot).path_join(name))
  DirAccess.remove_absolute(path.path_join(slot))
 DirAccess.remove_absolute(path)
 print("CAMPAIGN_SAVE_CHECK PASSED")
 quit()
