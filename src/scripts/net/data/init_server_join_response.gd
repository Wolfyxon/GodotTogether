extends GDTEncodableData
class_name GDTInitServerJoinResponse

func get_encodable_fields() -> Array:
	return [
		
	]

static func create(main: GodotTogether) -> GDTInitServerJoinResponse:
	var res = GDTInitServerJoinResponse.new()
	
	return res

static func from_dict(dict: Dictionary) -> GDTInitServerJoinResponse:
	var res = GDTInitServerJoinResponse.new()
	
	if not res.apply_dict(dict):
		return
	
	return res
