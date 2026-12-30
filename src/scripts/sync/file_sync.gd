@tool
extends GDTComponent
class_name GDTFileSync

signal scan_started
signal scan_complete
signal received_file(path: String, size: int, position: int)

const DOWNLOAD_TIMEOUT: float = 30.0
const CHUNK_SIZE: int = 1024 * 100 # 100 kB
const CHUNKS_PER_DOWNLOAD_ITER: int = 16
const MAX_SCRIPT_SIZE: int = 1024 * 1024 * 3 # 3 MB
const MAX_PATH_LEN: int = 4096
const MAX_ABORTED_TRANSFERS: int = 256 # per peer

var scan_timer = Timer.new()
var internal_scan_timer = Timer.new()

var file_write_mutex := Mutex.new()
var file_size_wait_mutex := Mutex.new()

var aborted_file_transfers = {
	# [peer id]: [paths...]
}

var file_mod_times := {}
var reimport_queue = []

var total_received_bytes: int = 0
var last_received_file: String = ""
var last_dropped_file: String = "" # some chunks were lost
var last_file_write_time: float = 0.0
var downloading_project: bool = false

var debug_block_exact_offset: int = -1

func _ready() -> void:
	update_timer_wait_times()
	main.get_settings().settings_changed.connect(update_timer_wait_times)
	
	scan_timer.timeout.connect(scan_files)
	add_child(scan_timer)
	scan_timer.start()
	
	add_child(internal_scan_timer)
	internal_scan_timer.timeout.connect(_internal_scan)
	internal_scan_timer.start()
	
	EditorInterface.get_resource_filesystem().filesystem_changed.connect(scan_files)
	main.get_gui().external_file_change_dialog.got_external_changes.connect(_gd_got_external_changes)
	
	ignore_last_changes()
	report_ready()


func _internal_scan() -> void:
	if not main: return
	if not DisplayServer.window_is_focused(): return
	
	main.editor_node.force_filesystem_scan()
	
	if not downloading_project:
		_release_import_queue()


func _release_import_queue() -> void:
	if not reimport_queue:
		return
	
	var rfs = EditorInterface.get_resource_filesystem()
	var tree = get_tree()
	
	rfs.scan()
	
	await tree.process_frame
	
	while rfs.is_importing() or rfs.is_scanning():
		await tree.process_frame
	
	var files = []
	
	for i in reimport_queue:
		# Fixes error message:
		# "BUG: File queued for import, but can't be imported, importer for type '' not found."
		if not FileAccess.file_exists(i + ".import"):
			continue
		
		if ResourceLoader.exists(i):
			continue
			
		files.append(i)
	
	if files:
		rfs.reimport_files(files)
	
	reimport_queue.clear()
	EditorInterface.get_resource_filesystem().scan.call_deferred()

func queue_reimport(path: String) -> void:
	if path in reimport_queue:
		return
	
	reimport_queue.append(path)


func update_timer_wait_times() -> void:
	internal_scan_timer.wait_time = 1
	scan_timer.wait_time = main.get_settings().get_setting("sync/file_scan_interval")


func ignore_last_changes() -> void:
	file_mod_times = GDTFiles.get_file_modification_times()


func reset() -> void:
	total_received_bytes = 0
	last_received_file = ""
	last_dropped_file = ""
	downloading_project = false
	aborted_file_transfers.clear()


func cleanup_user(id: int) -> void:
	aborted_file_transfers.erase(id)


func update_file(path: String) -> void:
	if not FileAccess.file_exists(path):
		file_mod_times.erase(path)
		return
	
	file_mod_times[path] = FileAccess.get_modified_time(path)


func pause() -> void:
	scan_timer.paused = true


func resume() -> void:
	ignore_last_changes()
	scan_timer.paused = false


func scan_files() -> void:
	if not can_sync_files(): return
	
	if main.get_settings().get_setting("dev/log_file_scans"):
		print("Scanning files...")
	
	scan_started.emit()
	
	var new_times = GDTFiles.get_file_modification_times()
	
	for path in new_times:
		# (New file) or (File changed)
		if (not path in file_mod_times) or (file_mod_times[path] < new_times[path]):
			_file_changed(path)
	
	for path in file_mod_times:
		if not path in new_times:
			_file_removed(path)
	
	file_mod_times = new_times
	scan_complete.emit()


func can_sync_files() -> bool:
	return (
		main != null and
		not scan_timer.paused and 
		(
			(main.client.is_active() and main.client.is_fully_synced)
			or
			main.server.is_active()
		) and
		not main.get_settings().get_setting("dev/disable_real_time_file_sync")
	)


func is_change_logging_enabled() -> bool:
	return (
		main and main.get_settings() and
		main.get_settings().get_setting("dev/log_file_changes")
	)


func is_file_net_logging_enabled() -> bool:
	return main.settings.get_setting("dev/log_file_net")


func _gd_got_external_changes(_paths: Array) -> void:
	if not main: return
	
	var settings = main.get_settings()
	if not settings: return
	
	if not main.is_session_active() and not settings.get_setting("dev/allow_file_reload_outside_sessions"):
		return
	
	if not settings.get_setting("files/auto_reload_files"):
		return
	
	main.get_gui().external_file_change_dialog.reload()


func _file_changed(path: String) -> void:
	if is_change_logging_enabled():
		print("File changed: %s" % path)
	
	if main.client.is_active():
		client_send_file_to_server(path)
	
	elif main.server.is_active():
		server_broadcast_file_at_path(path)


func _file_removed(path: String) -> void:
	if is_change_logging_enabled():
		print("File removed: %s" % path)
	
	if main.client.is_active():
		_c2s_request_file_delete.rpc_id(1, path)

	elif main.server.is_active():
		server_broadcast_file_delete(path)

func download_project_files(server_info: GDTServerAuthResponse) -> bool:
	if downloading_project:
		GDTUtils.printerr_stack("Project already downloading")
		return false
	
	downloading_project = true
	var res = await _do_download_project_files(server_info)
	downloading_project = false
	
	return res

func _do_download_project_files(server_info: GDTServerAuthResponse) -> bool:
	var tree = get_tree()
	var paths = server_info.get_files_to_download()
	
	if is_file_net_logging_enabled():
		print("Requesting download of %s files" % paths.size())
	
	var download_size = server_info.get_project_download_size()
	
	for i in paths.size():
		var path = paths[i]
		var file_size = server_info.get_file_size(path)
		
		var ok = false
		
		if i % 16 == 0:
			await tree.create_timer(0.05).timeout
		if i % 64 == 0:
			await tree.create_timer(0.1).timeout
		
		# TODO: Cleanup this stairy spaghetti
		for attempt in max(64, int(file_size / float(1024 * 1024))):
			if not main.is_session_active():
				return false
			
			var start_time = Time.get_unix_time_from_system()
			var current_downloaded_bytes = total_received_bytes
			var offset := 0
			
			if attempt != 0 and FileAccess.file_exists(path):
				offset = max(0, FileAccess.get_size(path))
			
			client_request_file(path, offset)
			
			while (
				main and main.is_session_active() and
				total_received_bytes - current_downloaded_bytes < file_size - offset and
				total_received_bytes < download_size and
				last_dropped_file != path and
				(
					Time.get_unix_time_from_system() < start_time + DOWNLOAD_TIMEOUT or
					get_time_since_last_write() < DOWNLOAD_TIMEOUT
				)
			):
				await tree.process_frame
			
			if not main.is_session_active():
				return false
			
			if (
				Time.get_unix_time_from_system() > start_time + DOWNLOAD_TIMEOUT and
				get_time_since_last_write() > DOWNLOAD_TIMEOUT
			):
				GDTUtils.printerr_stack("Downloading '%s' timed out" % path)
				return false
			
			if last_dropped_file == path:
				push_warning("File %s was dropped. Retrying" % path)
				_c2s_cancel_file_transfer.rpc_id(1, path)
				last_dropped_file = ""
				
				await tree.create_timer(5).timeout
				
				for wait_i in 5:
					if last_dropped_file != path:
						break
					
					last_dropped_file = ""
					await tree.create_timer(1).timeout
				
				await tree.create_timer(1).timeout
				continue
			
			ok = true
			break
		
		if not ok:
			printerr("Too many attempts to download %s" % path)
			return false

	return true


func get_time_since_last_write() -> float:
	return Time.get_unix_time_from_system() - last_file_write_time


func abort_file_transfer(peer_id: int, path: String) -> void:
	if not main.is_session_active():
		return
	
	var path_len = path.length()
	
	if path_len > MAX_PATH_LEN:
		GDTUtils.printerr_stack("Path too long: %s" % path_len)
		return
	
	var arr: Array = aborted_file_transfers.get_or_add(peer_id, [])
	
	if path in arr:
		return
	
	if not FileAccess.file_exists(path):
		return
	
	if arr.size() >= MAX_ABORTED_TRANSFERS:
		arr.pop_front()
	
	arr.append(path)


static func read_chunks_callback(
	path: String, 
	fn: Callable,
	start := 0,
	size := -1,
	chunk_size := CHUNK_SIZE
) -> void:
	var file = FileAccess.open(path, FileAccess.READ)
	
	if not file:
		GDTUtils.printerr_stack(
			"Unable to open file: '%s': %s" % 
			[path, error_string(FileAccess.get_open_error())]
		)
		return
	
	var current_pos = start
	
	file.seek(start)
	
	while true:
		var size_to_read = chunk_size
		
		if size != -1:
			var remaining = (start + size) - current_pos
			size_to_read = min(chunk_size, remaining)

			if size_to_read <= 0:
				break
		
		var buf = file.get_buffer(size_to_read)
		var read_size = buf.size()
		
		if read_size <= 0:
			break
		
		var res = await fn.call(buf, current_pos)
		current_pos += read_size
		
		if res == false: # Must be explicit == false
			break


func wait_for_file_size(
	path: String, 
	expected_size: int, 
	timeout := 5.0
) -> bool:
	file_size_wait_mutex.lock()
	
	var tree = get_tree()
	var size = -1
	var time_end = Time.get_ticks_msec() + timeout * 1000
	
	while Time.get_ticks_msec() < time_end:
		size = FileAccess.get_size(path)
		
		if size == -1:
			file_size_wait_mutex.unlock()
			return false
		
		if size >= expected_size:
			file_size_wait_mutex.unlock()
			return true
			
		await tree.process_frame
	
	file_size_wait_mutex.unlock()
	return false


func is_transfer_aborted_for_file(peer_id: int, path: String) -> bool:
	return (
		(peer_id in aborted_file_transfers) and
		path in aborted_file_transfers[peer_id]
	)


func release_file_transfer_abort(peer_id: int, path: String) -> void:
	if not peer_id in aborted_file_transfers:
		return
		
	aborted_file_transfers[peer_id].erase(path)


@rpc("authority", "reliable", "call_remote", GDTDual.NetChannel.FILES)
func write_file(
	path: String, 
	buffer: PackedByteArray,
	offset: int = 0,
	truncate := true
) -> void:
	last_file_write_time = Time.get_unix_time_from_system()
	
	if offset == debug_block_exact_offset:
		printerr(
			"Blocking %s because debug_block_exact_offset is %s" % 
			[path, debug_block_exact_offset]
		)
		return
	
	if not main.client.validate_s2c(true): 
		return
	
	main.client.got_ping()
	
	var buf_size = buffer.size()
	
	if buf_size > CHUNK_SIZE:
		GDTUtils.printerr_stack("Buffer is greater than chunk size. This will cause problems")
	
	if offset < 0:
		GDTUtils.printerr_stack("File offset cannot be negative")
		return
	
	if offset != 0 and truncate:
		GDTUtils.printerr_stack(
			"Offset only supported with truncate off. Offset: %s Truncate: %s Path: %s" %
			[offset, truncate, path]
		)
		
		return
	
	if not GDTValidator.is_path_safe(path):
		printerr("Server tried to write at unsafe location: %s" % path)
		return
	
	if is_file_net_logging_enabled():
		print("Received file %s pos: %s len: %s" % [path, offset, buf_size])
	
	GDTFiles.ensure_dir_exists(path)
	
	if path.get_extension() == "gd":
		if offset > MAX_SCRIPT_SIZE or buf_size > MAX_SCRIPT_SIZE:
			GDTUtils.printerr_stack("File %s exceeds the maximum script size" % path)
			return
		
		if offset != 0:
			var f = FileAccess.open(path, FileAccess.READ)
			
			if not f:
				GDTUtils.printerr_stack(
					"Unable to read %s for chunk sanitization: %s" % 
					[path, error_string(FileAccess.get_open_error())]
				)
				
				return
			
			var pre_buffer = f.get_buffer(offset)
			var post_buffer = buffer.duplicate()
			
			buffer = []
			buffer.append_array(pre_buffer)
			buffer.append_array(post_buffer)
			
			truncate = true
			offset = 0
		
		buffer = main.script_security.sanitize_buffer(buffer)
	
	var mode = FileAccess.WRITE
	
	if not truncate:
		mode = FileAccess.READ_WRITE
	
	received_file.emit(path, buf_size, offset)
	total_received_bytes += buf_size
	last_received_file = path
	
	if offset != 0:
		if not await wait_for_file_size(path, offset):
			if not main.is_session_active():
				return
			
			var size = FileAccess.get_size(path)
			
			GDTUtils.printerr_stack(
				"Offset (%s) greater than file length (%s): %s" % 
				[offset, size, path]
			)
			
			last_dropped_file = path
			_c2s_cancel_file_transfer.rpc_id(1, path)
			
			return
	
	file_write_mutex.lock()
	
	var file = FileAccess.open(path, mode)
	var err = FileAccess.get_open_error()

	if not file:
		GDTUtils.printerr_stack(
			"Failed to open %s: %s\nOffset: %s Truncate: %s" % 
			[path, error_string(err), offset, truncate]
		)
		
		file_write_mutex.unlock()
		return
	
	if offset != 0:
		file.seek(file.get_length())
	
	pause()
	
	if not file.store_buffer(buffer):
		GDTUtils.printerr_stack("Failed to write data into %s" % path)
		
	queue_reimport.call_deferred(path)
	
	resume.call_deferred()
	
	file_write_mutex.unlock()
	
	if path.get_extension() == "gd":
		EditorInterface.get_script_editor().reload_open_files.call_deferred()
		main.script_security.check_for_tool_script(path, buffer)


@rpc("authority", "reliable", "call_remote", GDTDual.NetChannel.FILES)
func delete_file(path: String) -> void:
	if not main.client.validate_s2c(true): 
		return
	
	main.client.got_ping()
	
	if not GDTValidator.is_path_safe(path):
		printerr("Server tried to delete file at unsafe location: %s" % path)
		return
	
	if is_file_net_logging_enabled():
		print("Received file delete: %s" % path)
	
	var dir = DirAccess.open("res://")
	
	if not dir:
		printerr("Unable to acces project directory for file removal")
		return
		
	var err = dir.remove(path)
	
	if err != OK:
		printerr("Error code %s removing file %s" % [err, path])
		return
	
	update_file(path)


func server_broadcast_file_write(
	path: String, 
	buffer: PackedByteArray, 
	offset: int = 0,
	truncate := true,
	sender := 0
) -> void:
	main.server.auth_rpc(write_file, [path, buffer, offset, truncate], [sender])


func server_broadcast_file_at_path(path: String, sender := 0) -> void:
	read_chunks_callback(path, func(buf: PackedByteArray, i: int):
		server_broadcast_file_write(
			path, 
			buf, 
			i,
			i == 0,
			sender
		)
	)


func server_broadcast_file_delete(path: String, sender := 0) -> void:
	main.server.auth_rpc(delete_file, [path], [sender])


func server_send_file(
	peer_id: int, 
	path: String,
	offset := 0,
	size := -1
) -> void:
	var data = {"i": 0}
	var tree = get_tree()
	
	if is_file_net_logging_enabled():
		print("Sending '%s' to %s" % [path, peer_id])
	
	release_file_transfer_abort(peer_id, path)
	
	read_chunks_callback(path, func(buf: PackedByteArray, cursor: int):
		if not main.server.is_active():
			return false
		
		var user = main.dual.get_user_by_id(peer_id)
		
		if not user: return false
		if not user.authenticated: return false
		if not user.is_peer_connected(): return false
		
		if is_transfer_aborted_for_file(peer_id, path):
			return false
		
		if is_file_net_logging_enabled():
			print("Sending chunk to client: %s %s pos: %s" % [peer_id, path, cursor])
		
		write_file.rpc_id(
			peer_id, 
			path, 
			buf, 
			cursor, 
			cursor == 0
		)
		
		if data.i % 16 == 0:
			await tree.create_timer(0.5).timeout
		
		if data.i % 64 == 0:
			await tree.create_timer(1).timeout
		
		data.i += 1
	, offset, size)


func client_send_file_to_server(
	path: String,
	offset := 0,
	size := -1
) -> void:
	read_chunks_callback(path, func(buf: PackedByteArray, pos: int):
		_c2s_request_file_write.rpc_id(
			1, 
			path, 
			buf, 
			pos, 
			pos == 0
		)
	, offset, size)


func client_request_file(
	path: String,
	offset := 0,
	size := -1
) -> void:
	if is_file_net_logging_enabled():
		print("Requesting file from server: '%s' pos: %s size: %s" % [path, offset, size])
	
	last_dropped_file = ""
	_c2s_request_file.rpc_id(1, path, offset, size)


@rpc("any_peer", "call_remote", "reliable")
func _c2s_request_file(
	path: String,
	offset := 0,
	size := -1
) -> void:
	var id = multiplayer.get_remote_sender_id()
	var user = main.dual.get_user_by_id(id)

	if not main.server.validate_c2s():
		return
	
	if not user:
		GDTUtils.printerr_stack("Got file request from peer without user: %s" % id) 
		return
	
	user.got_ping()
	
	if not user.authenticated: 
		GDTUtils.printerr_stack("File request from unauthenticated user: %s (%s)" % [user.name, id])
		return
	
	if not GDTValidator.is_path_safe(path):
		GDTUtils.printerr_stack(
			"User %s (%s) tried to request file at unsafe path: %s" %
			[user.name, id, path]
		)
		return
	
	if not FileAccess.file_exists(path):
		return
	
	server_send_file(id, path, offset, size)


@rpc("any_peer", "reliable", "call_remote", GDTDual.NetChannel.MAIN)
func _c2s_cancel_file_transfer(path: String) -> void:
	if not main.server.validate_c2s():
		return
	
	var id = multiplayer.get_remote_sender_id()
	
	if is_file_net_logging_enabled():
		print("User %s cancelled file request of %s" % [id, path])
	
	if not GDTValidator.is_path_safe(path):
		return
	
	abort_file_transfer(id, path)


@rpc("any_peer", "reliable", "call_remote", GDTDual.NetChannel.FILES)
func _c2s_request_file_write(
	path: String, 
	buffer: PackedByteArray, 
	offset: int = 0,
	truncate := true
) -> void:
	if not main.server.is_active(): return
	
	var id = multiplayer.get_remote_sender_id()
	
	var user = main.dual.get_user_by_id(id)
	if not user: return
	
	user.got_ping()
	
	if not user.has_permission(GodotTogether.Permission.MODIFY_CUSTOM_FILES):
		return
	
	if not GDTValidator.is_path_safe(path): 
		printerr("User %s tried to write file at unsafe location: %s" % [id, path])
		return
	
	if is_file_net_logging_enabled():
		print("Got file from client: %s %s pos: %s len: %s" % [id, path, offset, buffer.size()])
	
	write_file(path, buffer, offset, truncate)
	server_broadcast_file_write(path, buffer, offset, truncate, id)


@rpc("any_peer", "reliable", "call_remote", GDTDual.NetChannel.FILES)
func _c2s_request_file_delete(path: String) -> void:
	if not main.server.is_active(): return
	
	var id = multiplayer.get_remote_sender_id()
	
	if not main.server.caller_has_permission(GodotTogether.Permission.MODIFY_CUSTOM_FILES):
		return
	
	if not GDTValidator.is_path_safe(path): 
		printerr("User %s tried to delete file at unsafe location: %s" % [id, path])
		return
	
	delete_file(path)
	server_broadcast_file_delete(path, id)
