@tool
extends SceneTree
class_name GDTCommandLine

const TESTS_FLAG = "--gdt-run-tests"
const TEST_ENV_FLAG = "--gdt-test-env"
const RELEASE_CHECK_FLAG = "--gdt-release-check"
const SIGN_BUILD_FLAG = "--gdt-sign-build"

const SIGNING_KEY_ENV = "GDT_PRIVATE_KEY_PATH"

const TIMEOUT = 10

var timeout_scheduled = false
var start = 0


func _init() -> void:
	start = Time.get_unix_time_from_system()
	
	if is_cmdline_mode():
		print("[GodotTogether] Command line mode! Plugin will start after waiting.")
		timeout_scheduled = true
		await create_timer(3).timeout
		
		enable_plugin()


func _process(_delta: float) -> bool:
	if not timeout_scheduled:
		return false
	
	if Time.get_unix_time_from_system() > start + TIMEOUT:
		printerr("[GodotTogether] Command line timeout. Quitting.")
		quit(1)
		return true
	
	return false


func enable_plugin() -> void:
	while not root:
		await process_frame
	
	while root.get_child_count() == 0:
		await process_frame
	
	await process_frame
	await process_frame
	
	try_enable_plugin()
	await process_frame
	try_enable_plugin()


func try_enable_plugin() -> void:
	if not EditorInterface.is_plugin_enabled("GodotTogether"):
			EditorInterface.set_plugin_enabled("GodotTogether", true)


static func is_cmdline_mode() -> bool:
	for i in OS.get_cmdline_args():
		if i.begins_with("--gdt-"):
			return true
			
	return false


static func is_test_mode() -> bool:
	return TESTS_FLAG in OS.get_cmdline_args()


static func should_prepare_test_environment() -> bool:
	return TEST_ENV_FLAG in OS.get_cmdline_args()


static func is_release_check_mode() -> bool:
	return RELEASE_CHECK_FLAG in OS.get_cmdline_args()


static func is_signing_mode() -> bool:
	return SIGN_BUILD_FLAG in OS.get_cmdline_args()


static func get_signing_key_env() -> String:
	return OS.get_environment(SIGNING_KEY_ENV)
