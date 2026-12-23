@tool
extends VBoxContainer
class_name GDTDevMenuSync

const MAX_TIME_RESOLUTION = 64

var main: GodotTogether = null
var first_run = true

var file_scan_durations = []

var _last_file_scan_time = 0

func _process(_delta: float) -> void:
	if not main: return
	if not is_visible_in_tree(): return
	
	$nodeCount.text = "Total nodes: %s" % main.node_sync.node_data_dict.size()
	$nodeTime.text = "Avg node scan time: %s s" % main.node_sync.get_avg_scan_time()
	$nodeObjCache.text = "Last object cache size: %s" % main.node_sync.last_object_cache_size
	$nodeRegexCache.text = "Property regex cache size: %s" % main.node_sync.regex_cache.size()
	$nodeIgnoreCache.text = "Ignored property cache size: %s" % main.node_sync.ignored_props_cache.size()
	$nodeCanSync.text = "Is allowed to run: %s" % main.node_sync.can_sync_nodes()
	
	var cur_editor = EditorInterface.get_script_editor().get_current_editor()
	var cur_script = EditorInterface.get_script_editor().get_current_script()
	var cur_script_text = "<none>"
	
	if cur_script:
		if cur_script is Script:
			cur_script_text = cur_script.resource_path
			
			if not GDTValidator.is_path_safe(cur_script.resource_path):
				cur_script_text += " (unsafe)"
				
			if main.script_sync.is_script_suppressed(cur_script.resource_path):
				cur_script_text += "(SUPPRESSED!)"
		else:
			cur_script_text = str(cur_script)
	
	$scriptCurrent.text = "Current script: %s" % cur_script_text
	$scriptEditor.text = "Script editor: %s" % cur_editor
	$scriptEditorSetUp.text = "Editor set up: %s" % main.script_sync.editor_is_set_up(cur_editor)
	$scriptCodeEditor.text = "Script code editor: %s" % main.get_gui().script_editor_mgr.get_code_editor()
	
	$fileCount.text = "Total files: %s" % main.file_sync.file_mod_times.size()
	$fileTime.text = "Avg file scan time: %s s" % GDTUtils.avg(file_scan_durations)
	$fileCanSync.text = "Is allowed to run: %s" % main.file_sync.can_sync_files()
	$filesInitSynced.text = "Files initially synced: %s" % main.client.is_fully_synced

	$filesDownloaded.text = "Total received bytes: %s" % main.file_sync.total_received_bytes
	
	if main.client.server_data:
		$filesDownloadSize.text = "Download size: %s" % main.client.server_data.get_project_download_size()

	$lastDroppedFile.text = "Last dropped file: %s" % main.file_sync.last_dropped_file
	$lastFileWriteElapsed.text = "Time since last write: %s" % (Time.get_unix_time_from_system() - main.file_sync.last_file_write_time)

	main.file_sync.debug_block_exact_offset = $fileSpecificOffsetBlock/value.value

func setup() -> void:
	if not main:
		printerr("Profiler setup failed because main is null") 
		return
	
	main.file_sync.scan_started.connect(_file_scan_started)
	main.file_sync.scan_complete.connect(_file_scan_complete)

func _file_scan_started() -> void:
	_last_file_scan_time = Time.get_unix_time_from_system()

func  _file_scan_complete() -> void:
	if _last_file_scan_time == 0:
		return
		
	var now = Time.get_unix_time_from_system()
	file_scan_durations.append(now - _last_file_scan_time)
	
	if file_scan_durations.size() > MAX_TIME_RESOLUTION:
		file_scan_durations.pop_front()

func _on_enabled_pressed() -> void:
	if first_run:
		setup()
		first_run = false

func _on_btn_scripts_pressed() -> void:
	var scripts = EditorInterface.get_script_editor().get_open_scripts()
	
	for script in scripts:
		print(script)

	print("-- Total %s scripts --" % scripts.size())

func _on_btn_script_editors_pressed() -> void:
	var editors = EditorInterface.get_script_editor().get_open_script_editors()
	
	for editor in editors:
		prints(editor)

	print("-- Total %s editors --" % editors.size())

func _on_btn_editors_and_scripts_pressed() -> void:
	var scripts = EditorInterface.get_script_editor().get_open_scripts()
	var editors = main.get_gui().script_editor_mgr.get_open_script_editors_strict()
	
	if scripts.size() != editors.size():
		printerr("Script and editor arrays don't match in size!")
		return
		
	for script in scripts:
		var editor = main.get_gui().script_editor_mgr.get_editor_by_path(script.resource_path)
		
		if not editor:
			printerr("Missing editor for %s" % script)
			continue
		
		print("%s\n%s\n" % [script, editor])
	
		var script2 = main.get_gui().script_editor_mgr.get_script_from_editor(editor)
		
		if script2 != script:
			printerr("Mismatch when retrieving script from %s" % editor)
			printerr("%s != %s" % [script2, script])

func _on_btn_files_pressed() -> void:
	var dict = main.file_sync.file_mod_times
	
	for path in dict.keys():
		prints(path, dict[path])
