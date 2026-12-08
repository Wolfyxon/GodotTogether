@tool
extends GDTComponent
class_name GDTCrypto

const KEY_SIZE = 4096

var core: Crypto = Crypto.new()
var own_key: CryptoKey = null

func _ready() -> void:
	rotate_global_seed()
	report_ready()

func reset() -> void:
	own_key = null

func generate_key() -> void:
	own_key = core.generate_rsa(KEY_SIZE)
	
	if not own_key:
		GDTUtils.printerr_stack("Failed to geneate RSA%s key" % KEY_SIZE)

func get_public_key_string() -> String:
	if not own_key:
		return ""
	
	return own_key.save_to_string(true)

func get_server_public_key() -> CryptoKey:
	if not main:
		return
		
	if main.client.is_active():
		if not main.client.init_server_data:
			return
		
		return main.client.init_server_data.get_public_key()
		
	if main.server.is_active():
		return own_key
	
	return

func constant_time_compare_str(trusted_str: String, received_str: String) -> bool:
	var trusted_buf = trusted_str.to_utf8_buffer()
	var received_buf = received_str.to_utf8_buffer()
	
	return core.constant_time_compare(trusted_buf, received_buf)

func rotate_global_seed() -> void:
	var arr = core.generate_random_bytes(int(32.0 / 8.0)).to_int32_array()
	
	if arr.size() != 1:
		GDTUtils.printerr_stack("int array size %s != 1" % arr.size())
		return
	
	seed(arr[0])
