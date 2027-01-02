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


func get_paths(scripts_only := true) -> Array:
	var res = []
	
	var list = get_list()
	if not list: return []
	
	var allow_paths = []
	
	if scripts_only:
		var scripts = EditorInterface.get_script_editor().get_open_scripts()
		
		for i in scripts:
			if not i: continue
			if i.is_queued_for_deletion(): continue
			
			if i.resource_path:
				allow_paths.append(i.resource_path)
	
	for i in list.item_count:
		var tip = sanitize_tooltip(list.get_item_tooltip(i))
		
		if not tooltip_is_script(tip):
			continue
		
		if scripts_only and not tip in allow_paths:
			continue
		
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
