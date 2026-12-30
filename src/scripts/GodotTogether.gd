@tool
extends EditorPlugin
class_name GodotTogether

signal session_started
signal session_ended

enum Permission {
	EDIT_SCRIPTS,
	EDIT_SCENES,
	DELETE_SCENES,
	DELETE_SCRIPTS,
	ADD_CUSTOM_FILES,
	MODIFY_CUSTOM_FILES
}

enum ConnectionMethod {
	ENET,
	STEAM
}

const PROTOCOL_VERSION = 6
const SUPPORTED_ENGINE_VERSION = [4, 8, 0]

const MIN_DISK_SPACE = 1024 * 1024 * 500 + 1 # 500 MB

const ENABLE_MULTIPLAYER_OVERRIDE = true
const ENABLE_CUSTOM_LOGGER = true
const ENABLE_ENCRYPTION = true

const TARGET_PLUGIN_PATH = "res://addons/GodotTogether" 
const _META_LOCK_NAME = "gdt_lock"

var gui_scene = load("res://addons/GodotTogether/src/scenes/GUI/GUI.tscn")
var chat_scene = load("res://addons/GodotTogether/src/scenes/GUI/chat/chat.tscn")

var client = GDTClient.new(self, "client")
var server = GDTServer.new(self, "server")
var dual = GDTDual.new(self, "dual")

var file_sync = GDTFileSync.new(self, "file_sync")
var node_sync = GDTNodeSync.new(self, "node_sync")
var script_sync = GDTScriptSync.new(self, "script_sync")

# Do not access this directly, use get_gui()
# Godot will randomly throw a "Cyclic reference" error
var gui: GodotTogetherGUI = null
var chat: GDTChat = null

var button = GDTMenuButton.new()
var toaster: EditorToaster = EditorInterface.get_editor_toaster()

var settings = GDTSettings.new(self, "settings")
var script_security = GDTScriptSecurity.new(self, "script_security")
var updater = GDTUpdater.new(self, "updater")
var tests = GDTUnitTests.new(self, "tests")
var debug = GDTDebug.new(self, "debug")
var extras = GDTExtras.new(self, "extras")
var steam = GDTSteam.new(self, "steam")

var crypto: GDTCrypto = GDTCrypto.new(self, "crypto")
var editor_node: GDTEditorNode = GDTEditorNode.new()
var logger: GDTLogger = null
var mp_override: GDTMultiplayerExtension = null

var connection_method: ConnectionMethod = ConnectionMethod.ENET
var plugin_started := false
var components = []

func _enter_tree() -> void:
	await get_tree().process_frame
	
	if not init_check():
		printerr("GodotTogether will not run")
		return
	
	if not init_scene_nodes():
		printerr("GodotTogether can't run due to scene errors.")
		printerr("Try restarting Godot and if it still doesn't work, file a bug report.")
		return
	
	if not start_check():
		printerr("GodotTogether will not run.")
		return
	
	name = "GodotTogether"
	plugin_started = true
	
	if ENABLE_MULTIPLAYER_OVERRIDE:
		mp_override = GDTMultiplayerExtension.new(self, SceneMultiplayer.new())
		get_tree().set_multiplayer(mp_override, GDTMultiplayerExtension.ROOT_PATH)
	
	if ENABLE_CUSTOM_LOGGER:
		logger = GDTLogger.new()
		logger.attach()
		logger.error_spam_detected.connect(_error_spam)
	
	init_components()
	setup_menu_button()
	settings.load_settings()
	
	if not check_path(): return
	if not create_lock(): return
	if not check_disk_space(): return
	
	await get_tree().process_frame
	
	if GDTCommandLine.is_release_check_mode():
		print("[GodotTogether] Performing release check")
		
		if get_plugin_version() == "unreleased":
			printerr("Plugin version can't be 'unreleased' on release")
			get_tree().quit(1)
			return
		
		print("[GodotTogether] Build check ok")
	
	var is_test_mode = GDTCommandLine.is_test_mode()
	
	if is_test_mode:
		tests.quit_on_finish = true
		
		if GDTCommandLine.should_prepare_test_environment():
			tests.prepare_test_environment()
			await get_tree().process_frame
	
	if settings.get_setting("dev/run_tests_on_start") or is_test_mode:
		tests.run_boot_tests()
	
	setup_chat()
	
	GDTScriptWarning.new(self).setup()
	GDTSceneWarning.setup(self)
	
	post_check_components()
	
	if GDTCommandLine.is_signing_mode():
		updater.sign_build_cmdline()
	


func _exit_tree() -> void:
	if not plugin_started:
		return
	
	close_connection()
	
	if gui:
		gui.cleanup()
	
	if settings:
		settings.save_if_changed()
	
	if chat:
		remove_control_from_bottom_panel(chat)
		chat.queue_free()
	
	if button:
		button.queue_free()
	
	if logger:
		logger.detach()
	
	if mp_override:
		get_tree().set_multiplayer(SceneMultiplayer.new(), GDTMultiplayerExtension.ROOT_PATH)
		mp_override.cleanup()
	
	cleanup_components()
	release_lock()


func _error_spam() -> void:
	var msg = GDTUtils.join([
		"Godot is spamming errors in the console.",
		"This may be due to a bug in GodotTogether.",
		"If this only happens if the plugin is active, please report this."
	], "\n")
	
	gui.alert(msg)
	EditorInterface.get_editor_toaster().push_toast(msg, EditorToaster.SEVERITY_ERROR)


func init_scene_nodes() -> bool:
	var ok = true
	
	if not gui_scene:
		printerr("Failed to load GUI scene")
		ok = false
		
	if not chat_scene:
		printerr("Failed to load chat scene")
		ok = false
	
	if not ok:
		return false
	
	# Possible mitigation for dumb Godot type errors may be to assign the values after waiting 
	gui = gui_scene.instantiate() as GodotTogetherGUI
	chat = chat_scene.instantiate() as GDTChat
	
	return true


func init_components() -> void:
	components = [
		client, server, dual,
		file_sync, node_sync, script_sync,
		settings,
		gui,
		script_security,
		updater,
		crypto,
		tests,
		debug,
		extras,
		steam
	]
	
	# The array may become empty or null if an error occurs
	if not components:
		gui.get_menu_window().set_error_of_death(
			"Plugin failed to load", 
			"Error initializing components, please report this."
		)
		
		return
	
	var root = get_tree().root
	
	for i in components:
		i.main = self
		root.add_child(i)


func cleanup_components() -> void:
	for i in components:
		if i:
			i.queue_free()


func create_lock() -> bool:
	if EditorInterface.has_meta(_META_LOCK_NAME):
		GDTUtils.printerr_stack("Lock already set. Plugin will not run.")
		
		gui.get_menu_window().set_error_of_death(
			"Dead instance of the plugin detected", 
			GDTUtils.join([
				"Seems like a dead instance of GodotTogether is running the editor",
				"Please restart Godot to remove it, or the plugin will not work properly.",
				"",
				"If restarting doesn't help, please report this."
			], "\n")
		)
		
		return false
	
	EditorInterface.set_meta(_META_LOCK_NAME, true)
	
	return true


func release_lock() -> void:
	EditorInterface.remove_meta(_META_LOCK_NAME)


func get_global_rpc_checksum() -> int:
	var res = 0
	
	for i in components:
		if i:
			res += GDTUtils.get_rpc_checksum(i)
	
	return res


func check_disk_space() -> bool:
	var dir = DirAccess.open("res://")
	
	if not dir:
		GDTUtils.printerr_stack("Unable to open directory 'res://'. Skipping disk space check.")
		return true
	
	var space = dir.get_space_left()
	
	if space <= 0: # Not supporteed
		return true
	
	if space > MIN_DISK_SPACE:
		return true
	
	var msg = GDTUtils.join([
		"You have %s left on the disk where the project is stored." % String.humanize_size(space),
		"To make sure your system remains bootable, the plugin needs at least %s " +
		"to not fill up the disk with downloaded projects." % String.humanize_size(MIN_DISK_SPACE),
		"Please clean up some files."
	], "\n")
	
	gui.get_menu_window().set_error_of_death("Not enough disk space!", msg)
	
	return false


func post_check_components() -> void:
	await get_tree().create_timer(0.25).timeout
	await get_tree().process_frame
	
	var failed = []
	var errors = []
	
	for i in components:
		if i is GDTComponent and (not i.component_ready or i.component_errors):
			failed.append(i.name)
			
			if i.component_errors:
				for err in i.component_errors:
					var err_txt = "%s: %s" % [i.name, err]
					errors.append(err_txt)
	
	if not failed.is_empty():
		var failed_str = GDTUtils.join(failed, ", ")
		var err_str = "Diagnosis not available."
		
		if errors:
			err_str = "\n" + GDTUtils.join(errors, "\n")
		
		printerr("Some plugin components did not start: \n%s" % failed_str)
		printerr(err_str)
		printerr("Check for errors in _ready() and make sure _component_ready() is called")
		
		gui.get_menu_window().set_error_of_death(
			"Plugin failed to load",
			
			GDTUtils.join([
				"The following components did not start:",
				failed_str,
				err_str,
				"",
				"Please try restarting the plugin, Godot, and if it still doesn't work, file a bug report.",
				"Make sure to include the console output and errors you see on this screen."
			], "\n")
		)


func shutdown() -> void:
	EditorInterface.set_plugin_enabled("GodotTogether", false)


func restart() -> void:
	close_connection()

	EditorInterface.get_base_control().add_child(
		GDTRestarter.new()
	)
	
	if not self: return
	if not is_instance_valid(self): return
	
	var tree = get_tree()
	if not tree: return
	
	await tree.create_timer(1).timeout
	gui.alert("Godot is having problems restarting the plugin. Please do it manually")


func is_session_active() -> bool:
	return (
		Engine.is_editor_hint() and
		
		multiplayer and
		multiplayer.has_multiplayer_peer() and
		(
			multiplayer.multiplayer_peer == client.client_peer
			or 
			multiplayer.multiplayer_peer == server.server_peer
		) and
		(
			(client.client_peer and GDTUtils.is_peer_connected(client.client_peer)) or 
			(server.server_peer and GDTUtils.is_peer_connected(server.server_peer))
		)
	)


func is_dev_version() -> bool:
	return FileAccess.file_exists("res://addons/GodotTogether/.dev")


func setup_menu_button() -> void:
	add_control_to_container(EditorPlugin.CONTAINER_TOOLBAR, button)
	
	button.get_parent().move_child(button, 1)
	button.pressed.connect(gui.open_menu)


func init_check() -> bool:
	var plugin_path = get_plugin_path()
	
	if not plugin_path:
		GDTUtils.printerr_stack("Failed to get plugin path. Ignoring path check.")
		return true
	
	if(
		(
			OS.get_name() != "Windows" and
			plugin_path != TARGET_PLUGIN_PATH
		)
		or
		(
			OS.get_name() == "Windows" and
			plugin_path.to_lower() != TARGET_PLUGIN_PATH.to_lower()
		)
	):
		var dir_name = plugin_path.get_file()
		
		printerr()
		printerr("-------------------- GodotTogether ---------------------")
		printerr("You named the plugin's directory wrong.")
		printerr("It MUST be 'GodotTogether', not '%s'." % dir_name)
		printerr("")
		printerr("Current path: '%s'" % plugin_path)
		printerr("Correct path: '%s'" % TARGET_PLUGIN_PATH)
		printerr("")
		printerr("Please fix the name, otherwise the plugin will not work.")
		printerr("--------------------------------------------------------")
		printerr()
		return false
	
	return true


func get_plugin_path() -> String:
	var script = get_script()
	
	if not script:
		GDTUtils.printerr_stack("Unable to get script")
		return ""
	
	script = script as Script
	
	if not script.resource_path:
		GDTUtils.printerr_stack("Script path is empty")
		return ""
	
	var split = script.resource_path.split("/")
	
	if split.size() < 4:
		GDTUtils.printerr_stack("Split path is too short: %s" % split)
		return ""
	
	if split[0] != "res:":
		GDTUtils.printerr_stack("1st path element is not 'res:' %s" % split)
		return ""
	
	if split[1]:
		GDTUtils.printerr_stack("2nd path element is not empty: %s" % split)
		return ""
	
	if split[2] != "addons":
		GDTUtils.printerr_stack("3rd path element is not 'addons': %s" % split)
		return ""
	
	var last_idx = split.size() - 1
	
	if split[last_idx] == "":
		split.remove_at(last_idx)
	
	return GDTUtils.join(split.slice(0, 4), "/")


func start_check() -> bool:
	if not gui:
		printerr("GUI is not available. Try restarting Godot.")
		return false
	
	if not gui.get_menu_window():
		printerr("get_menu_window() is not available and errors cannot be properly displayed")
		return false
	
	if OS.has_feature("standalone"):
		printerr(
			"GodotTogether ended up in your exported game. \n" +
			"It only wastes space and could slow it down. \n" +
			"Please update your export presets: \n" + 
			"Project -> Export -> <select> -> Resources -> Filters to exclude... -> Add `addons/GodotTogether/*`"
		)

		return false

	return true


func check_path() -> bool:
	var path: String = get_script().get_path()
	
	if path.begins_with("res://addons/GodotTogether/"):
		return true
	
	gui.get_menu_window().set_error_of_death(
		"You didn't install the plugin correctly",
		GDTUtils.join([
			"The plugin's directory must be named 'GodotTogether', not 'GodotTogether-main' or anything else.",
			"Please change it, or the plugin will not work.",
			"",
			"Restart the plugin when you're done.",
			"If you encounter issues, try also restarting Godot."
		], "\n")
	)
	
	return false


func setup_chat() -> void:
	chat.main = self

	var chat_btn = add_control_to_bottom_panel(chat, "Chat")
	chat_btn.tooltip_text = "Toggle GodotTogether chat"


func prepare_session() -> void:
	crypto.reset()
	file_sync.reset()
	
	node_sync.reset()
	script_sync.reset()
	
	EditorInterface.save_all_scenes()


func get_gui() -> GodotTogetherGUI:
	return gui


func get_chat() -> GDTChat:
	return chat


func get_settings() -> GDTSettings:
	return settings


func close_connection() -> void:
	if client:
		client.close_connection()
	
	if server:
		server.close_connection()
	
	multiplayer.multiplayer_peer = null
	
	steam.leave_lobby()
	post_session_end()


func session_start() -> void:
	session_started.emit()


func post_session_end() -> void:
	gui.scene_tree_editor.clear_colors()
	gui.scene_editor_tabs.clear_colors()
	
	dual.users.clear()
	dual.update_scene_colors()
	
	button.reset()
	dual.clear_avatars()
	
	gui.get_menu().users.clear()
	gui.get_menu().main_menu()

	session_ended.emit()
