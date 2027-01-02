@tool
extends GDTComponent
class_name GDTSteam

signal lobby_join_request(lobby_id: int)

enum SetupStatus {
	OK,
	INTERNAL_ERROR,
	NOT_STARTED,
	NOT_AVAILABLE,
	NO_STEAM_CLIENT,
	STEAM_CLIENT_OUTDATED,
	APP_ID_MISMATCH
}

enum Result {
	NONE,
	OK,
	FAIL,
	NO_CONNECTION,
	TIMEOUT,
	LIMIT_EXCEEDED,
	ACCESS_DENIED
}

enum JoinResult {
	# From Steam API
	NONE,
	OK = 1,
	NOT_FOUND,
	NOT_ALLOWED,
	FULL,
	ERROR,
	BANNED,
	LIMITED_ACCOUNT,
	CLAN_DISABLED,
	COMMUNITY_BAN,
	BLOCKED_YOU,
	BLOCKED,
	RATE_LIMIT = 15,
}

const SETUP_STATUS_MAP = {
	SetupStatus.OK: "Steam started successfully",
	SetupStatus.INTERNAL_ERROR: "Internal error. Steam may not be installed or your antivirus is blocking the addon.",
	SetupStatus.NOT_STARTED: "Setup not started",
	SetupStatus.NOT_AVAILABLE: "Steam addon is not available",
	SetupStatus.NO_STEAM_CLIENT: "Steam is not running",
	SetupStatus.STEAM_CLIENT_OUTDATED: "Steam is outdated",
	SetupStatus.APP_ID_MISMATCH: "Bug! Steam app ID is different than expected"
}

const JOIN_RESULT_MAP = {
	JoinResult.OK: "Joined successfully",
	JoinResult.NOT_FOUND: "Lobby not found",
	JoinResult.NOT_ALLOWED: "Not allowed",
	JoinResult.FULL: "Lobby is full",
	JoinResult.ERROR: "Internal error. This is probably a bug.",
	JoinResult.BANNED: "You are banned from this lobby",
	JoinResult.LIMITED_ACCOUNT: "Your account isn't considered trusted",
	#JoinResult.CLAN_DISABLED: "" # idk what this is tbh
	JoinResult.COMMUNITY_BAN: "Your Steam account is community banned",
	JoinResult.BLOCKED_YOU: "The host blocked you",
	JoinResult.BLOCKED: "You blocked the host's account",
	JoinResult.RATE_LIMIT: "You are being rate limited by Steam. Wait a bit."
}

const APP_ID_GODOT: int = 404790 
const APP_ID_SPACEWAR: int = 480

const APP_ID: int = APP_ID_SPACEWAR
const INIT_META: String = "_initialized"

@onready var installer: GDTSteamInstaller = null

var dll_fix_attempted: bool = false
var pause_dll_fix: bool = false
var has_gdextension_error: bool = false

var last_status = SetupStatus.NOT_STARTED
var last_shutdown_time: float = 0.0
var current_lobby_id: int = 0
var peer: MultiplayerPeer = null

# WARNING: Do not use the 'Steam' singleton or any types here directly
#          The script must remain parsable when the godotsteam addon is not installed.

# NOTE: shutdownSteam() function doesn't properly shutdown the SDK and it only breaks
# things. Do not use it.

func _ready() -> void:
	installer = GDTSteamInstaller.new()
	installer.main = main
	add_child(installer)
	
	if main.logger:
		main.logger.got_known_error.connect(_logger_error)
	
	report_ready()


func _exit_tree() -> void:
	if installer:
		installer.queue_free()
	
	leave_lobby()
	

func _process(_delta: float) -> void:
	if is_ready():
		var steam = get_singleton()
		if not steam: return
		
		steam.run_callbacks()


func _logger_error(err: GDTLogger.KnownError) -> void:
	if err != GDTLogger.KnownError.STEAM_GDEXTENSION_FAIL:
		return
	
	has_gdextension_error = true
	
	if pause_dll_fix:
		return
	
	if main.get_settings() and main.get_settings().get_setting("dev/steam/disable_sdk_fix"):
		return
	
	if dll_fix_attempted:
		return
	
	dll_fix_attempted = true
	
	if not try_fix_dll():
		return
	
	if not await main.get_gui().confirm(
		GDTUtils.join([
			"Steam API failed to load and GodotTogether attempted to fix it by disabling the original DLL file.",
			"A restart is required to try loading it again.",
			"Continue?"
		], "\n")
	):
		return
	
	EditorInterface.restart_editor()


func _steam_shutting_down() -> void:
	# This signal fires twice for some reason
	var now = Time.get_unix_time_from_system()
	
	if now - last_shutdown_time < 0.1:
		return
	
	last_shutdown_time = now
	
	var msg = GDTUtils.join([
		"Steam is shutting down!",
		"You must completely close Godot, otherwise it will not finish shutting down."
	], "\n")
	
	push_warning("[GodotTogether] %s" % msg)
	
	var gui = main.get_gui()
	
	if gui:
		gui.alert(msg)


func _invitied(inviter: int, lobby: int, _game: int) -> void:
	print("[GodotTogether:Steam] You were invited by %s to lobby %s" % [inviter, lobby])


func _join_requested(lobby_id: int, _friend_id: int) -> void:
	print("[GodotTogether:Steam] You are requesting to join lobby %s" % lobby_id)
	lobby_join_request.emit(lobby_id)


func _lobby_joined(lobby: int, permissions: int, locked: bool, response: int) -> void:
	print(
		"[GodotTogether:Steam] Lobby join result %s perms %s locked %s res %s" % 
		[lobby, permissions, locked, response]
	)


func leave_lobby():
	var steam = get_singleton()
	
	if steam and current_lobby_id != 0:
		steam.leaveLobby(current_lobby_id)
		current_lobby_id = 0
		
	if peer:
		peer.close()
		peer = null


func create_peer() -> MultiplayerPeer:
	peer = ClassDB.instantiate("SteamMultiplayerPeer")
	return peer


func setup() -> SetupStatus:
	await setup_env()
	setup_project_settings()
	last_status = await setup_steam_api()
	
	if last_status == SetupStatus.OK:
		setup_signals()
	
	if last_status != SetupStatus.OK:
		return last_status
	
	var id = get_app_id()
	
	if id == 0:
		GDTUtils.printerr_stack("App ID is 0")
		return SetupStatus.INTERNAL_ERROR
	
	if id != APP_ID:
		GDTUtils.printerr_stack("App ID mismatch %s != %s" % [id, APP_ID])
		return SetupStatus.APP_ID_MISMATCH
	
	return last_status


func setup_signals() -> void:
	var steam = get_singleton()
	if not steam: return
	
	GDTUtils.try_connect_bulk({
		steam.steam_shutdown: _steam_shutting_down,
		steam.lobby_invite: _invitied,
		steam.join_requested: _join_requested,
		steam.lobby_joined: _lobby_joined
	})


func setup_env() -> void:
	# Env variables sometimes don't get changed in time
	_set_app_id_env()
	await get_tree().process_frame
	_set_app_id_env()
	await get_tree().process_frame


func _set_app_id_env() -> void:
	OS.set_environment("SteamAppId", str(APP_ID))
	OS.set_environment("SteamGameId", str(APP_ID))


func setup_project_settings() -> void:
	var settings = get_settings_singletonn()
	
	if not settings:
		GDTUtils.printerr_stack("Steam settings singleton not available")
		return
	
	var min_channels = GDTDual.NetChannel.size() + 2
	
	if settings.max_channels < min_channels:
		settings.max_channels = min_channels


func setup_steam_api() -> SetupStatus:
	if not is_installed_enabled(): 
		return SetupStatus.NOT_AVAILABLE
	
	var steam = get_singleton()
	
	if not steam:
		GDTUtils.printerr_stack("Steam addon detected, but 'Steam' singleton doesn't exist.")
		return SetupStatus.INTERNAL_ERROR
	
	if steam.has_meta(INIT_META):
		return SetupStatus.OK
	
	# Steam Godot version initializes the Steam SDK, which causes the wrong app ID
	# to be used.
	steam.steamShutdown()
	
	var res: Dictionary = steam.steamInitEx(APP_ID, true)
	
	if not res:
		GDTUtils.printerr_stack("Steam initialization response is empty")
		return SetupStatus.INTERNAL_ERROR
	
	var status: int = res["status"]
	
	if status != steam.STEAM_API_INIT_RESULT_OK:
		if status == steam.STEAM_API_INIT_RESULT_NO_STEAM_CLIENT:
			return SetupStatus.NO_STEAM_CLIENT
		if status == steam.STEAM_API_INIT_RESULT_VERSION_MISMATCH:
			return SetupStatus.STEAM_CLIENT_OUTDATED
		
		GDTUtils.printerr_stack("Steam setup failed with status: %s" % status)
		return SetupStatus.INTERNAL_ERROR
	
	steam.set_meta(INIT_META, true)
	
	for i in 5:
		steam.run_callbacks()
		await get_tree().process_frame
	
	for i in 64:
		steam.run_callbacks()
		get_app_id()
	
	return SetupStatus.OK


func create_lobby_async(max_clients := 10) -> Result:
	var steam = get_singleton()
	
	if not steam:
		GDTUtils.printerr_stack("Attempt to create lobby when Steam doesn't exist") 
		return Result.NONE
	
	if not create_peer():
		GDTUtils.printerr_stack("Unable to create SteamMultiplayerPeer peer")
		return Result.FAIL
	
	var start = func():
		await get_tree().process_frame
		steam.createLobby(steam.LOBBY_TYPE_FRIENDS_ONLY, max_clients)
	start.call()
	
	var res = await steam.lobby_created
	var status = res[0]
	current_lobby_id = res[1]
	
	if status != steam.RESULT_OK:
		printerr("Failed to create Steam lobby. Error: %s" % status)
		return Result.FAIL
	
	var peer_err = peer.host_with_lobby(current_lobby_id)
	
	if peer_err != OK:
		printerr("Unable to connect host peer to lobby. Error: %s" % peer_err)
		return Result.FAIL
	
	multiplayer.multiplayer_peer = peer
	
	return Result.OK


func join_lobby_async(lobby_id: int) -> JoinResult:
	var steam = get_singleton()
	
	if not steam:
		GDTUtils.printerr_stack("Attempt to join lobby when Steam doesn't exist")  
		return JoinResult.NONE
	
	if lobby_id == 0:
		GDTUtils.printerr_stack("Invalid lobby id: %s" % lobby_id)
		return JoinResult.ERROR
	
	if not create_peer():
		GDTUtils.printerr_stack("Unable to create SteamMultiplayerPeer peer")
		return JoinResult.ERROR
	
	print("Joining lobby %s" % lobby_id)
	
	steam.joinLobby.call_deferred(lobby_id)
	
	#lobby: int, permissions: int, locked: bool, response: int
	var res = await steam.lobby_joined 
	var join_response = res[3]
	
	if join_response != JoinResult.OK:
		GDTUtils.printerr_stack("Steam error: %s" % join_response)
		return join_response
	
	print("Joined successfully, starting peer")
	
	var peer_err = peer.connect_to_lobby(lobby_id)
	
	if peer_err != OK:
		GDTUtils.printerr_stack("Peeer error: %s" % peer_err)
		leave_lobby()
		return JoinResult.ERROR
	
	multiplayer.multiplayer_peer = peer
	
	print("Peer successfully initialized")
	
	return JoinResult.OK


func addon_exists() -> bool:
	return GDTSteamInstaller.addon_exists()


func is_installed_enabled() -> bool:
	return Engine.has_singleton("Steam")


func get_addon_version() -> String:
	var steam = get_singleton()
	if not steam: return ""
	
	return steam.get_godotsteam_version()


func get_app_id() -> int:
	var steam = get_singleton()
	
	if not steam: return 0
	if not steam.has_meta(INIT_META): return 0
	
	return steam.getAppID()


func get_local_username() -> String:
	var steam = get_singleton()
	
	if not steam: 
		GDTUtils.printerr_stack("Trying to get local username when Steam isn't available")
		return ""
	
	return steam.getFriendPersonaName(steam.current_steam_id)


func get_username(steam_id: int) -> String:
	var steam = get_singleton()
	
	if not steam:
		GDTUtils.printerr_stack("Trying to get username when Steam isn't available")
		return ""
	
	return steam.getFriendPersonaName(steam_id)


func is_ready() -> bool:
	return last_status == SetupStatus.OK


func get_singleton() -> Object:
	if not is_installed_enabled(): 
		return
	
	return Engine.get_singleton("Steam")


func get_settings_singletonn() -> Object:
	if not is_installed_enabled(): 
		return
		
	return Engine.get_singleton("SteamProjectSettings")


func get_friend_lobbies() -> Array:
	var res = []
	
	var steam = get_singleton()
	
	if not steam:
		GDTUtils.printerr_stack("Trying to get friend lobbies when Steam doesn't exist")
		return res
	
	for i in steam.getFriendCount():
		var id: int = steam.getFriendByIndex(i, steam.FRIEND_FLAG_IMMEDIATE)
		var game_info: Dictionary = steam.getFriendGamePlayed(id)
		if not game_info: continue
		
		if game_info["id"] != get_app_id() and not main.settings.get_setting("dev/steam/show_other_app_lobbies"): 
			continue
		
		var lobby_id = game_info["lobby"]
		if typeof(lobby_id) != TYPE_INT: continue
		
		if lobby_id == 0: continue
		
		res.append({
			"user_id": id,
			"user_name": steam.getFriendPersonaName(id),
			"lobby_id": lobby_id,
			"app_id": game_info["id"]
		})
	
	return res


func is_friend(steam_id: int) -> bool:
	var steam = get_singleton()
	
	if not steam:
		GDTUtils.printerr_stack("Can't check friend relationship. Steam not available")
		return false
	
	var rel = steam.getFriendRelationship(steam_id)
	
	return rel in [steam.FRIEND_RELATION_FRIEND, steam.FRIEND_RELATION_IGNORED]


func get_sdk_path_in_exe_dir() -> String:
	var path = OS.get_executable_path().get_base_dir()
	var dir = DirAccess.open(path)
	
	if not dir:
		GDTUtils.printerr_stack("Unable to access Godot's executable path")
		return ""
	
	for i in dir.get_files():
		if i == "steam_api64.dll" or i == "steam_api.dll":
			return path + "/" + i
			
	return ""


func is_steam_engine_version() -> bool:
	var info = Engine.get_version_info()
	return "build" in info and info["build"] == "steam"


func try_fix_dll() -> bool:
	if not has_gdextension_error:
		print("[GodotTogether] Steam SDK fix not needed. Reporting success.")
		return true
	
	dll_fix_attempted = true
	
	print("[GodotTogether] Trying to fix Steam SDK load errors")
	
	var path = get_sdk_path_in_exe_dir()
	
	if not path:
		printerr("Steam API DLL not found next to executable. Can't fix.")
		return false
	
	var new_path = path + ".gdt_disabled"
	var err = DirAccess.rename_absolute(path, new_path)
	
	if err != OK:
		printerr("Can't rename %s to %s: %s" % [path, new_path.get_file(), error_string(err)])
		return false
	
	print("[GodotTogether] Renamed %s to %s" % [path, new_path.get_file()])
	print("[GodotTogether] Steam API fix attempted. Restart required.")
	
	return true


static func setup_status_to_string(status: SetupStatus) -> String:
	if status < 0 or status > SetupStatus.size():
		return "Unknown error"
	
	return SETUP_STATUS_MAP[status]


static func join_result_to_string(result: JoinResult) -> String:
	if result in JOIN_RESULT_MAP:
		return JOIN_RESULT_MAP[result]
	
	if result >= 0 and result < JoinResult.size():
		return JoinResult.keys()[result]
	
	return "Unknown code: %s" % result
