extends GDTNodeWrapper
class_name GDTFileSystemDockExtended

var node: FileSystemDock = null
var _tree: Tree = null

func _wrapper_init() -> void:
	node = EditorInterface.get_file_system_dock()
	open_file("res://addons/GodotTogether/CONTRIBUTING.md")

func get_tree_node() -> Tree:
	if _tree:
		return _tree
	
	_tree = GDTUtils.get_descendant_with_class(node, "Tree")
	
	return _tree

func get_tree_root() -> TreeItem:
	var tree = get_tree_node()
	if not tree: return
	
	return tree.get_root()

func get_file_item(path: String) -> TreeItem:
	if not path.begins_with("res://"):
		return get_file_item("res://" + path)
	
	var root = get_tree_root()
	if not root: return
	
	var split = path.split("/", false)
	var cur: TreeItem = root
	
	for i in split:
		if i == "res:":
			i = "res://"
		
		var found = false
		
		for child in cur.get_children():
			if child.get_text(0) == i:
				cur = child
				found = true
				break
		
		if not found:
			return
		
	if cur == root:
		return
	
	return cur

# Allows for opening files normally not openable by available APIs
func open_file(path: String) -> void:
	var item = get_file_item(path)
	
	if not item: 
		GDTUtils.printerr_stack("File or its item not found: %s" %  path)
		return
	
	var tree = get_tree_node()
	tree.set_selected(item, 0)
	tree.item_activated.emit()
