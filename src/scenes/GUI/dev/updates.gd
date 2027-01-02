@tool
extends VBoxContainer

var main: GodotTogether = null

func _on_visibility_changed() -> void:
	if not main: return
	
	$releaseApiUrl/value.text = main.updater.GITHUB_RELEASE_URL
	$sourceUrl/value.text = main.updater.GITHUB_SOURCE_URL
	
	load_check_data()


func load_check_data() -> void:
	var res = main.updater.latest_result
	if not res: return
	
	var status_str = GDTUpdateCheckResult.ResultType.keys()[res.type]
	$checkStatus.text = "Check status: %s" % status_str
	$error.text = "Error: %s" % res.error
	
	var last_check = main.updater.get_last_check_time()
	var last_check_str = "never"
	
	if last_check > 0:
		last_check_str = Time.get_datetime_string_from_unix_time(last_check)
	
	$lastCheck.text = "Last check time: %s" % last_check_str
	$latestVersion.text = "Latest version: %s" % res.version
	$url/value.text = res.download_url


func _on_btn_source_pressed() -> void:
	if not main: return
	
	if not await main.get_gui().confirm(GDTUtils.join([
		"You are about to install an unstable not officially released",
		"version of the plugin.",
		"- It may contain errors that will require you to reinstall the plugin",
		"- It may contain features that have not yet been documented",
		"- People you want to collaborate with will likely also install this version",
		"- The authenticity of this version will not be verified",
		"",
		"Continue?"
	])):
		return
	
	main.updater.begin_source_code_update()


func _on_btn_sign_pressed() -> void:
	var private_key = $keyInput.text
	
	if not private_key:
		return main.get_gui().alert("Invalid private key")
	
	if main.updater.sign_build(private_key):
		main.get_gui().alert("Signature created and verified twice at \n%s" % main.updater.BUILD_SIG_PATH)
	else:
		main.get_gui().alert("Failed to sign build. Check console")


func _on_btn_verify_pressed() -> void:
	if not FileAccess.file_exists(main.updater.BUILD_PATH):
		main.get_gui().alert("Build does not exist")
		return
	
	if not FileAccess.file_exists(main.updater.BUILD_SIG_PATH):
		main.get_gui().alert("Signature does not exist")
		return
	
	if main.updater.verify_build():
		main.get_gui().alert("Signature OK")
	else:
		main.get_gui().alert("Verification failed")


func _on_btn_clear_update_data_pressed() -> void:
	main.get_settings().clear_update_cache()
	main.updater.check_cached()
	load_check_data()
