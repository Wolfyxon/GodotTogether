@abstract
extends GDTNodeWrapper
class_name GDTExternalChangeDialogBase

signal got_external_changes(paths: Array)
signal changes_ignored
signal changes_resaved
signal changes_reloaded

var node: ConfirmationDialog
var tree: Tree

var last_reload_time := 0.0

func _wrapper_init() -> void:
	_acquire_node()
	
	if not node: 
		return
	
	_setup_signals()

@abstract
func _acquire_node() -> void

@abstract
func _check_dialog(dialog: ConfirmationDialog) -> bool

# Godot commit: 63b7e027254e6b77b3d1036c89973060fb5be088
# Source: editor/editor_node.cpp line: 9648
# and:    editor/script/script_editor_plugin.cpp line: 4308
# Structure: 
#	ConfirmationDialog:
#		VBoxContainer
#			Label ("The following files are newer on disk:")
#			Tree
#			Label ("What action should be taken?)
# Buttons:
#	<Cancel>: Do nothing.
#	<Confirm>: Reload
#	"resave"
func _check_and_use(dialog: ConfirmationDialog) -> bool:
	if not dialog or dialog.is_queued_for_deletion():
		return false
	
	# Do not check strings. Will break with other languages than English.
	
	if dialog.get_child_count() == 0:
		return false
	
	var vbox = null
	
	for i in dialog.get_children():
		if i is VBoxContainer:
			vbox = i
	
	if not vbox: return false
	if vbox.get_child_count() != 3: return false
	
	var file_tree = vbox.get_child(1)
	if not file_tree is Tree: return false
	
	if not _check_dialog(dialog):
		return false
	
	node = dialog
	tree = file_tree
	
	return true

func _setup_signals() -> void:
	node.custom_action.connect(func(action: String):
		if action == "resave":
			_resaved()
	)
	node.canceled.connect(_cancelled)
	node.confirmed.connect(_reloaded)
	
	node.visibility_changed.connect(_window_visibility_changed)

func _window_visibility_changed():
	if node.visible:
		_got_changes(get_paths())

func _got_changes(paths: Array) -> void:
	got_external_changes.emit(paths)

func _cancelled():
	changes_ignored.emit()

func _resaved():
	changes_resaved.emit()

func _reloaded():
	EditorInterface.get_selection().clear()
	last_reload_time = Time.get_unix_time_from_system()
	
	changes_reloaded.emit()

func ignore_and_resave() -> void:
	if not node or node.is_queued_for_deletion():
		GDTUtils.printerr_stack("Cannot reload and resave. Node null or deleted")
		return
	
	node.custom_action.emit("resave")

func ignore_without_saving() -> void:
	if not node or node.is_queued_for_deletion():
		GDTUtils.printerr_stack("Cannot ignore changes. Node null or deleted")
		return
	
	node.hide()

func reload() -> void:
	last_reload_time = Time.get_unix_time_from_system()
	
	if not node or node.is_queued_for_deletion():
		GDTUtils.printerr_stack("Cannot reload. Node null or deleted")
		return
	
	await node.get_tree().process_frame
	node.confirmed.emit()

func get_raw_paths() -> Array:
	if not tree or tree.is_queued_for_deletion():
		GDTUtils.printerr_stack("Cannot get paths. Tree node null or deleted")
		return []
	
	var res = []
	var root = tree.get_root()
	
	if not root:
		return res
	
	for i in root.get_children():
		res.append(i.get_text(0))
	
	return res

@abstract
func get_paths() -> Array
