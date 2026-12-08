extends RefCounted

const OWNER_SUFFIX := ".owner"


static func path_for(profile_path: String) -> String:
	return ProjectSettings.globalize_path(profile_path).simplify_path() + ".lock"


static func acquire(profile_path: String) -> String:
	var lock_path := path_for(profile_path)
	var token := Crypto.new().generate_random_bytes(16).hex_encode()
	var owner := "%d-%s%s" % [OS.get_process_id(), token, OWNER_SUFFIX]
	var staging := "%s.%s.tmp" % [lock_path, token]
	if DirAccess.make_dir_absolute(staging) != OK: return ""
	var marker := FileAccess.open(staging.path_join(owner), FileAccess.WRITE)
	if marker == null:
		DirAccess.remove_absolute(staging)
		return ""
	marker.close()
	# Publish a nonempty directory. On Mac an existing owner cannot be
	# replaced by a directory rename, and an empty released lock can be reused.
	var moved := DirAccess.rename_absolute(staging, lock_path)
	if moved != OK and _reap_dead_owner(lock_path):
		moved = DirAccess.rename_absolute(staging, lock_path)
	if moved == OK: return owner
	_remove_owner(staging, owner)
	return ""


static func release(profile_path: String, owner: String) -> void:
	if not owner.is_empty():
		_remove_owner(path_for(profile_path), owner)


static func _remove_owner(directory: String, owner: String) -> bool:
	if DirAccess.remove_absolute(directory.path_join(owner)) != OK: return false
	# A writer may have already acquired the now-empty directory. Removing
	# only an empty directory never removes that writer's ownership.
	DirAccess.remove_absolute(directory)
	return true


static func _reap_dead_owner(lock_path: String) -> bool:
	var parent := DirAccess.open(lock_path.get_base_dir())
	if parent == null or parent.is_link(lock_path.get_file()) or not DirAccess.dir_exists_absolute(lock_path):
		return false
	var files := DirAccess.get_files_at(lock_path)
	if files.size() != 1 or not DirAccess.get_directories_at(lock_path).is_empty(): return false
	var owner := files[0]
	if not owner.ends_with(OWNER_SUFFIX): return false
	var parts := owner.trim_suffix(OWNER_SUFFIX).split("-", false)
	if parts.size() != 2 or not parts[0].is_valid_int() or parts[1].length() != 32 \
			or not parts[1].is_valid_hex_number(false):
		return false
	var pid := parts[0].to_int()
	var current_pid := OS.get_process_id()
	if pid <= 1 or pid > 0x7fffffff or pid == current_pid: return false
	# Godot's process-status API only observes its own child processes.
	# Include our PID so a failed status query cannot look like a dead owner.
	var output: Array = []
	if OS.execute("/bin/ps", ["-p", "%d,%d" % [current_pid, pid], "-o", "pid="], output, true) != 0:
		return false
	var found_current := false
	for line: String in "".join(output).split("\n", false):
		var value := line.strip_edges()
		if not value.is_valid_int() or value.to_int() == pid: return false
		found_current = found_current or value.to_int() == current_pid
	# Address the old marker by its unique name, even if another instance
	# has reclaimed the directory while this instance was checking the PID.
	return found_current and _remove_owner(lock_path, owner)
