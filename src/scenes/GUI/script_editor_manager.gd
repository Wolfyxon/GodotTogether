@tool
extends GDTComponent
class_name GDTScriptEditorManager

signal script_position_changed

const NATIVE_FONT_SIZE: int = 21

var main_editor: ScriptEditor = null

func _ready() -> void:
	main_editor = EditorInterface.get_script_editor()
	
	main_editor.editor_script_changed.connect(_script_changed)
	
	_script_changed(main_editor.get_current_script())
	report_ready()

func _script_changed(_script: Script) -> void:
	if not _script: return
	if not main: return
	
	var current = main_editor.get_current_editor()
	
	if current and not current.is_queued_for_deletion():
		setup_editor(current)

func setup_editor(editor: ScriptEditorBase) -> void:
	var control = editor.get_base_editor()
	
	if not control is CodeEdit: 
		return
	
	GDTUtils.try_connect(
		control.caret_changed, 
		_editor_caret_position_changed.bind(control)
	)

func get_script_from_editor(editor: ScriptEditorBase) -> Script:
	if not editor:
		GDTUtils.printerr_stack("editor is null")
		return
	
	if editor.is_queued_for_deletion():
		return
	
	var editors = get_open_script_editors_strict()
	var scripts = main_editor.get_open_scripts()
	
	if editors.size() != scripts.size():
		return
	
	var idx = editors.find(editor)
	
	if idx < 0:
		return
	
	if scripts and idx < scripts.size():
		var res = scripts[idx]
		
		if not res or res.is_queued_for_deletion():
			return
		
		return res
	
	return

func get_open_script_editors_strict() -> Array:
	var res = []
	var editors = EditorInterface.get_script_editor().get_open_script_editors()
	
	for i in editors:
		if not i: continue
		if i.is_queued_for_deletion(): continue
		
		if i.get_class() == "ScriptTextEditor":
			res.append(i)
	
	return res

# Not path!!!
func get_editor_file_name(editor: ScriptEditorBase) -> String:
	if editor.is_queued_for_deletion(): return ""
	
	var tabc = editor.get_parent()
	
	if not tabc or not tabc is TabContainer:
		push_warning("Parent of script editor is not a TabContainer! Using a risky method! Report this!")
		return estimate_file_name_from_node_name(editor.name)
		
	tabc = tabc as TabContainer
	
	var idx = editor.get_index()
	
	return tabc.get_tab_title(idx).replace("(*)", "")

static func estimate_file_name_from_node_name(text: String) -> String:
	if not text: 
		return text
	
	if text == "_":
		return text
	
	var regex = RegEx.create_from_string("_(?=[^_]*$)")
	
	if not regex:
		GDTUtils.printerr_stack("RegEx compile error")
		return ""
	
	var res = regex.search(text)
	
	if not res:
		return text
	
	var idx = res.get_start()
	
	if idx != -1:
		text = text.substr(0, idx) + "." + text.substr(idx + 1)
	
	return text

func check_editor_path_match(editor: ScriptEditorBase, script_path: String) -> bool:
	if not editor.name or editor.name.contains("@"):
		return true # trust me bro
	
	return get_editor_file_name(editor) == script_path.get_file()

func get_editor_by_path(script_path: String) -> ScriptEditorBase:
	if not script_path:
		return
	
	var scripts = main_editor.get_open_scripts()
	var editors = get_open_script_editors_strict()
	
	if scripts.size() != editors.size():
		return
	
	var idx = -1
	
	for i in scripts.size():
		var script = scripts[i]
		
		if not script or script.is_queued_for_deletion():
			continue
			
		if script.resource_path == script_path:
			idx = i
			break
	
	if editors.size() <= idx: return
	if idx < 0: return
	
	var editor = editors[idx]
	
	if not editor or editor.is_queued_for_deletion():
		return
	
	if not check_editor_path_match(editor, script_path):
		return
	
	return editor

func _editor_caret_position_changed(_control: CodeEdit) -> void:
	if not main: return
	script_position_changed.emit()

func get_code_editor(editor_base: ScriptEditorBase = null) -> CodeEdit:
	if editor_base == null:
		editor_base = main_editor.get_current_editor()
	
	if not editor_base: return
	if editor_base.is_queued_for_deletion(): return
	
	var control = editor_base.get_base_editor()
	if not control: return
	if control.is_queued_for_deletion(): return
	
	if control is CodeEdit:
		return control
	
	return

func get_current_line() -> int:
	var editor = get_code_editor()
	
	if not editor:
		return 0
	
	return editor.get_caret_line()

func get_current_column() -> int:
	var editor = get_code_editor()
	
	if not editor:
		return 0
	
	return editor.get_caret_column()

func save_text_edit_state(edit: TextEdit) -> Dictionary:
	if edit.is_queued_for_deletion():
		GDTUtils.printerr_stack("Cannot save. Given TextEdit is queued for deletion")
		return {}
	
	var last_text = edit.text
	var caret_idxes = []
	var selection_end_idxs = []
	
	for caret_i in edit.get_caret_count():
		var line = edit.get_caret_line(caret_i)
		var column = edit.get_caret_column(caret_i)
		var idx = GDTUtils.line_column_to_index(last_text, line, column)
		
		caret_idxes.append(idx)
		
		var sel_line_end = edit.get_selection_to_line(caret_i)
		var sel_column_end = edit.get_selection_to_column(caret_i)
		
		if sel_line_end == line and sel_column_end == column:
			continue 
		
		var end_idx = GDTUtils.line_column_to_index(last_text, sel_line_end, sel_column_end)
		
		selection_end_idxs.append(end_idx)
	
	return {
		"last_text": edit.text,
		"caret_idxes": caret_idxes,
		"selection_end_idxs": selection_end_idxs,
		"scroll_v": edit.scroll_vertical,
		"scroll_h": edit.scroll_horizontal
	}

func restore_text_edit_state(edit: TextEdit, data: Dictionary) -> void:
	if edit.is_queued_for_deletion():
		return
	
	if not data:
		GDTUtils.printerr_stack("Unable to restore state. Got empty dictionary")
		return
	
	var caret_idxes = data["caret_idxes"]
	var selection_end_idxs = data["selection_end_idxs"]
	var last_text = data["last_text"]
	
	# TODO: Recalculate caret positions to text differences
	
	edit.scroll_horizontal = data["scroll_h"]
	edit.scroll_vertical = data["scroll_v"]
	
	for caret_i in caret_idxes.size():
		var idx = caret_idxes[caret_i]
		
		# Caret will jump to pos 0 if it's set to the end of text
		# even if it doesn't overflow
		if idx >= edit.text.length() - 1:
			idx = edit.text.length() - 2
		
		var lc = GDTUtils.index_to_line_column(last_text, idx)
		
		edit.set_caret_line(lc[0], true, true, 0, caret_i)
		edit.set_caret_column(lc[1], true, caret_i)
	
	for caret_i in selection_end_idxs.size():
		var lc_start = GDTUtils.index_to_line_column(last_text, caret_idxes[caret_i])
		var lc_end = GDTUtils.index_to_line_column(last_text, selection_end_idxs[caret_i])
		
		var line = lc_start[0] 
		var col = lc_start[1]
		var line_end = lc_end[0]
		var col_end = lc_end[1]
		
		edit.select(line, col, line_end, col_end, caret_i)
		
func get_font_size() -> int:
	var code = get_code_editor()
	
	if code:
		return code.get_theme_font_size("font_size")

	return NATIVE_FONT_SIZE

func get_font_scale() -> float:
	return float(get_font_size()) / float(NATIVE_FONT_SIZE)

func update_text_edit(edit: TextEdit, text: String) -> void:
	if edit.text == text: 
		return
	
	var state = save_text_edit_state(edit)
	
	edit.text = text
	
	restore_text_edit_state(edit, state)
