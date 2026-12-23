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


func get_paths() -> Array:
	var res = []
	
	var list = get_list()
	if not list: return []
	
	for i in list.item_count:
		var tip = sanitize_tooltip(list.get_item_tooltip(i))
		
		if tooltip_is_script(tip):
			res.append(tip)
	
	return res


func tooltip_is_script(tooltip: String) -> bool:
	return tooltip.begins_with("res://")


func sanitize_tooltip(tooltip: String) -> String:
	return tooltip.replace("(*)", "")

func get_item_index_of_path(path: String) -> int:
	var list = get_list()
	
	if not list:
		return -1
		
	for i in list.item_count:
		var tip = sanitize_tooltip(list.get_item_tooltip(i))
		
		if not tooltip_is_script(tip):
			continue
		
		if tip == path:
			return i
	
	return -1
