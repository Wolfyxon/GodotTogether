@tool
extends GDTExternalChangeDialogBase
class_name GDTExternalScriptChangeDialog

func _check_dialog(dialog: ConfirmationDialog) -> bool:
	var cons = dialog.get_signal_connection_list("custom_action")
	
	var con_found = false
	
	for con in cons:
		if con and "callable" in con:
			var callable: Callable = con["callable"]
			
			if callable and typeof(callable) == TYPE_CALLABLE:
				if callable.get_method().contains("_resave_scripts"):
					con_found = true
					break
	
	if not con_found:
		return false
	
	return true

func _acquire_node() -> void:
	
	for i in EditorInterface.get_script_editor().get_children():
		# Godot 4.7
		if i is ConfirmationDialog and _check_and_use(i):
			break
	
		# Godot 4.8
		if i.get_class() == "DocumentEditorContainer":
			for ii in i.get_children():
				if ii is ConfirmationDialog and _check_and_use(ii):
					break
	
	if not node:
		GDTUtils.printerr_stack("Failed to find external script change window")

func get_paths() -> Array:
	var res = []
	
	var raw = get_raw_paths()
	var editor = EditorInterface.get_script_editor()
	var scripts = editor.get_open_scripts()
	
	for name: String in raw:
		if name.begins_with("res://"):
			res.append(name)
			continue
		
		var found = false
		
		for script in scripts:
			var path = script.resource_path
			
			if path.get_file() == name:
				res.append(path)
				found = true
				break
		
		if found:
			continue
		
		res.append(name)
	
	return res
