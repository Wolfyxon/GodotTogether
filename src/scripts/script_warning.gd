@tool
extends Button
class_name GDTScriptWarning

var main: GodotTogether = null

func _init(_main: GodotTogether) -> void:
	main = _main
	main.tree_exiting.connect(queue_free)

func setup() -> void:
	text = ""
	icon = load("res://addons/GodotTogether/src/img/warning.svg")
	tooltip_text = "GodotTogether error. Please report this!"
	
	var editor = EditorInterface.get_script_editor()
	var parent = GDTUtils.get_descendant_with_class(editor, "HBoxContainer")
	
	parent.add_child(self)
	parent.move_child(self, get_index() - 5)

func _ready() -> void:
	var t = Timer.new()
	t.autostart = true
	t.one_shot = false
	t.wait_time = 0.5
	t.timeout.connect(update)
	add_child(t)
	

func get_message() -> String:
	if not main: return ""
	if not main.get_gui(): return ""
	
	var editor_base = EditorInterface.get_script_editor()
	var editor_mgr = main.get_gui().script_editor_mgr
	
	var editor = editor_base.get_current_editor()
	var script = editor_base.get_current_script()
	
	if editor and not script:
		return "This is not a supported script file, so it will only sync when saved."
	
	if script:
		if not script.resource_path:
			return "This script is unsaved so it can't be synced."
		
		if not GDTValidator.is_path_safe(script.resource_path):
			return "This script is not synced for security reasons."
		
		var editor2 = editor_mgr.get_editor_by_path(script.resource_path)
		
		if not editor2:
			return "Bug!!! Unable to retrieve script editor for this script!"
	
	if script and not editor:
		return "Bug!!! Current script present but current editor missing!"
	
	return ""

func update() -> void:
	var msg = get_message()
	
	if not msg:
		hide()
		return
	
	visible = true
	tooltip_text = msg
