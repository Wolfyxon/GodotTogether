extends GDTEncodableData
class_name GDTInitServerJoinResponse

var timestamp: int = 0
var public_key_str: String = ""

var _public_key: CryptoKey = null

func get_encodable_fields() -> Array:
	return [
		"timestamp",
		"public_key_str"
	]

func uses_encryption() -> bool:
	return not public_key_str.is_empty()

func get_public_key() -> CryptoKey:
	if not public_key_str:
		GDTUtils.printerr_stack("Public key string is empty")
		return
	
	if _public_key:
		return _public_key
	
	var k = CryptoKey.new()
	var err = k.load_from_string(public_key_str, true)
	
	if err != OK:
		GDTUtils.printerr_stack("Failed to load public key: %s: \n%s" % [error_string(err), public_key_str])
		return
	
	_public_key = k
	return k

static func create(main: GodotTogether) -> GDTInitServerJoinResponse:
	var res = GDTInitServerJoinResponse.new()
	
	res.timestamp = Time.get_unix_time_from_system()
	res.public_key_str = main.crypto.get_public_key_string()
	
	return res

static func from_dict(dict: Dictionary) -> GDTInitServerJoinResponse:
	var res = GDTInitServerJoinResponse.new()
	
	if not res.apply_dict(dict):
		return
	
	return res
