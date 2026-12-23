@tool
extends GDTNodeWrapper
class_name GDTDocumentList

var node: Control = null

var _list: ItemList = null

func _wrapper_init() -> void:
	node = get_editor_node("DocumentList")
	get_list()


func get_list() -> ItemList:
	if _list:
		return _list
		
	_list = GDTUtils.get_descendant_with_class(node, "ItemList")
	
	if not _list:
		GDTUtils.printerr_stack("Failed to get ItemList node")
	
	return _list


func get_item_index_of_path(path: String) -> int:
	var list = get_list()
	
	if not list:
		return -1
		
	for i in list.item_count:
		var tip = list.get_item_tooltip(i)
		
		if not tip.begins_with("res://"):
			continue
		
		if tip == path:
			return i
	
	return -1
