@tool
extends VBoxContainer

var main: GodotTogether = null

var is_set_up = false

func _on_visibility_changed() -> void:
	if not visible: return
	if not main: return
	
	$available.text = "Installed: %s" % main.steam.is_installed_enabled()
	$version.text = "Addon version: %s" % main.steam.get_addon_version()
	$appId.text = "App ID: %s" % main.steam.get_app_id()
	$setupStatus.text = "Setup status: %s (%s)" % [main.steam.last_status, GDTSteam.SetupStatus.keys()[main.steam.last_status]]
	$gdextensionError.text = "GDExtension error: %s" % main.steam.has_gdextension_error
	
	if main.steam.is_ready():
		$username.text = "Username: %s" % main.steam.get_local_username()
	
	if not is_set_up:
		is_set_up = true
		main.settings.make_setting_control($showOtherApps, "dev/steam/show_other_app_lobbies")


func _process(_delta: float) -> void:
	if not is_visible_in_tree(): return
	if not main: return
	
	$lobbyId.text = "Current lobby: %s" % main.steam.current_lobby_id
	
	if main.steam.current_lobby_id > 0:
		var count = main.steam.get_singleton().getNumLobbyMembers(main.steam.current_lobby_id)
		$userCount.text = "Users in lobby: %s" % count
	else:
		$userCount.text = "Users in lobby: <no lobby>"
		
	$envAppId.text = "SteamAppId: %s" % OS.get_environment("SteamAppId")
	$envGameId.text = "SteamGameId: %s" % OS.get_environment("SteamGameId")


func _on_btn_start_pressed() -> void:
	var status = await main.steam.setup()
	var status_str = GDTSteam.setup_status_to_string(status)
	
	if status == GDTSteam.SetupStatus.OK:
		_on_visibility_changed()
	
	main.get_gui().alert(status_str)


func _on_btn_download_install_pressed() -> void:
	if not await main.get_gui().confirm("Download and install GodotSteam?"):
		return
	
	main.steam.installer.install()


func _on_btn_install_existing_pressed() -> void:
	main.steam.installer.install_existing()
