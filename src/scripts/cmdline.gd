@tool
extends SceneTree
class_name GDTCommandLine

const TESTS_FLAG = "--gdt-run-tests"
const TIMEOUT = 10

var timeout_scheduled = false
var start = 0

func _init() -> void:
	start = Time.get_unix_time_from_system()
	
	if is_test_mode():
		
		timeout_scheduled = true
		await create_timer(1.5).timeout
		enable_plugin()

func _process(_delta: float) -> bool:
	if not timeout_scheduled:
		return false
	
	if Time.get_unix_time_from_system() > start + TIMEOUT:
		printerr("[GodotTogether] Test mode timeout. Quitting.")
		quit(1)
		return true
	
	return false

func enable_plugin() -> void:
	while not root:
		await process_frame
	
	while root.get_child_count() == 0:
		await process_frame
	
	if not EditorInterface.is_plugin_enabled("GodotTogether"):
		EditorInterface.set_plugin_enabled("GodotTogether", true)

static func is_test_mode() -> bool:
	return TESTS_FLAG in OS.get_cmdline_args()
