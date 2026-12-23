@tool
extends VBoxContainer

@onready var tree_selector = $treeSelection

var main: GodotTogether = null
var node_callbacks = []

func _ready() -> void:
	while get_tree() and not main:
		await get_tree().process_frame
	
	if not main: return
	
	register_node("Root", GDTUtils.get_root())
	register_node("Base control", EditorInterface.get_base_control())
	
	register_node("Script editor", EditorInterface.get_script_editor())
	register_dynamic_node("Current script editor", EditorInterface.get_script_editor().get_current_editor)
	
	register_dynamic_node("Script editor list", func():
		var current = EditorInterface.get_script_editor().get_current_editor()
		if not current: return
		if current.is_queued_for_deletion(): return
		
		return current.get_parent()
	)
	
	register_dynamic_node(
		"Script editor document list",
		main.get_gui().script_editor_document_list.get_wrapped_node
	)
	
	register_node("FS dock", EditorInterface.get_file_system_dock())
	register_node("Inspector", EditorInterface.get_inspector())
	register_node("2D editor viewport", EditorInterface.get_editor_viewport_2d())
	register_node("3D editor viewport", EditorInterface.get_editor_viewport_3d())
	register_node("Canvas item editor viewport", GDTUtils.get_canvas_item_editor_viewport())

func register_dynamic_node(display_name: String, fn: Callable) -> void:
	tree_selector.add_item(display_name)
	node_callbacks.append(fn)

func register_node(display_name: String, node: Node) -> void:
	if not node:
		GDTUtils.printerr_stack("node is null")
		return
	
	var fn = func():
		return node
	
	register_dynamic_node(display_name, fn)

func _on_btn_load_tree_pressed() -> void:
	var fn = node_callbacks[tree_selector.selected]
	
	var node = fn.call()
	
	if not node:
		printerr("Node is null")
		return
	
	main.get_gui().scene_tree_editor.load_tree(node)

func _on_btn_classes_pressed() -> void:
	GDTDebug.dump_node_classes()

func _on_btn_reload_tree_pressed() -> void:
	main.get_gui().scene_tree_editor.reload_tree()
