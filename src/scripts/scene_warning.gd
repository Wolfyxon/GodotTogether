@tool
extends Label
class_name GDTSceneWarning

var main: GodotTogether
var container: int


func _init(_main: GodotTogether) -> void:
	main = _main
	main.tree_exiting.connect(remove)


func _ready() -> void:
	modulate = Color(1.0, 0.767, 0.0)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _process(_delta: float) -> void:
	var msg = get_message()
	
	if msg:
		text = msg[0]
		tooltip_text = msg[1]
		show()
	else:
		text = ""
		tooltip_text = ""
		hide()


func get_message() -> Array:
	if not main: return []
	if not main.is_session_active(): return []
	
	var scene = EditorInterface.get_edited_scene_root()
	
	if main.client.is_active() and not main.client.is_fully_synced:
		return [
			"Project still downloading",
			"The project files are still downloading, so scenes are not being currently synced."
		]
	
	if not scene:
		return [
			"Not syncing scene without nodes!",
			"Syncing scenes without a root node is not supported by GodotTogether."
		]
	elif not scene.scene_file_path:
		return [
			"Unsaved scenes not synced!",
			"Save this scene to a file to make others see it."
		]
	elif not GDTValidator.is_path_safe(scene.scene_file_path):
		return [
			"Scene not synced for security.",
			"This scene belongs to a plugin or is at a location, GodotTogether deems unsafe."
		]
	
	return []

func add_to(new_container: int):
	container = new_container
	main.add_control_to_container(new_container, self)

func remove():
	main.remove_control_from_container(container, self)
	queue_free()

static func setup(_main: GodotTogether) -> void:
	GDTSceneWarning.new(_main).add_to(EditorPlugin.CONTAINER_CANVAS_EDITOR_MENU)
	GDTSceneWarning.new(_main).add_to(EditorPlugin.CONTAINER_SPATIAL_EDITOR_MENU)
	
