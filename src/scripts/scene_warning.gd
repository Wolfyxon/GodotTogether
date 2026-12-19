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
	var scene = EditorInterface.get_edited_scene_root()
	
	if not scene:
		text = "Scenes without a root node are not synced!"
		tooltip_text = "Syncing scenes without a root node is not supported by GodotTogether."
		visible = true
	elif scene.scene_file_path.is_empty():
		text = "Unsaved scenes are not synced!"
		tooltip_text = "Save this scene to a file to make others see it."
		visible = true
	elif not GDTValidator.is_path_safe(scene.scene_file_path):
		text = "This scene is not synced for security."
		tooltip_text = "This scene belongs to a plugin or is at a location, GodotTogether deems unsafe."
		visible = true
	else:
		tooltip_text = ""
		visible = false


func add_to(new_container: int):
	container = new_container
	main.add_control_to_container(new_container, self)

func remove():
	main.remove_control_from_container(container, self)
	queue_free()

static func setup(_main: GodotTogether) -> void:
	GDTSceneWarning.new(_main).add_to(EditorPlugin.CONTAINER_CANVAS_EDITOR_MENU)
	GDTSceneWarning.new(_main).add_to(EditorPlugin.CONTAINER_SPATIAL_EDITOR_MENU)
	
