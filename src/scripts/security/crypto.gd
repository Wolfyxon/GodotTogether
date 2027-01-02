@tool
extends GDTComponent
class_name GDTCrypto

# "Crypto" refers to "cryptography" (encryption and such)
# Don't freak out.

const KEY_SIZE: int = 2048
const CHUNK_SIZE: int = 64

var own_key: CryptoKey = null

# NOTE: Reusing a Crypto object seems to cause more performance issues

func _ready() -> void:
	rotate_global_seed()
	report_ready()


func reset() -> void:
	own_key = null


func generate_rsa_async(size: int) -> CryptoKey:
	var data = {
		"key": null
	}
	
	var fn = func():
		data.key = Crypto.new().generate_rsa(size)
	
	var t = Thread.new()
	t.start(fn)
	
	var tree = get_tree()
	
	while t.is_alive():
		await tree.process_frame
	
	t.wait_to_finish()
	
	return data.key


func generate_key() -> void:
	own_key = await generate_rsa_async(KEY_SIZE)

	if not own_key:
		GDTUtils.printerr_stack("Failed to geneate RSA%s key" % KEY_SIZE)


func get_public_key_string() -> String:
	if not own_key:
		return ""
	
	return own_key.save_to_string(true)


func get_server_key() -> CryptoKey:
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
	
	return Crypto.new().constant_time_compare(trusted_buf, received_buf)


func rotate_global_seed() -> void:
	var arr = Crypto.new().generate_random_bytes(int(32.0 / 8.0)).to_int32_array()
	
	if arr.size() != 1:
		GDTUtils.printerr_stack("int array size %s != 1" % arr.size())
		return
	
	seed(arr[0])


func encrypt_dict(key: CryptoKey, dict: Dictionary) -> Array:
	if not dict:
		GDTUtils.printerr_stack("Empty dict not supported")
		return []
	
	var chunks = []
	
	var json = JSON.stringify(dict, "", false)
	var buf = json.to_utf8_buffer()
	
	if not buf:
		GDTUtils.printerr_stack("Buffer is empty")
		return []
	
	var chunk_count = max(ceil(float(buf.size()) / CHUNK_SIZE), 1)
	var crypto = Crypto.new()
	
	for i in chunk_count:
		var slice = buf.slice(i * CHUNK_SIZE, i * CHUNK_SIZE + CHUNK_SIZE)
		var chunk = crypto.encrypt(key, slice)
		
		if not chunk:
			GDTUtils.printerr_stack("Failed to encrypt chunk")
			return []
		
		chunks.append(chunk)
	
	return chunks


func decrypt_dict(key: CryptoKey, chunks: Array) -> Dictionary:
	if key.is_public_only():
		GDTUtils.printerr_stack("Cannot decrypt with public key")
		return {}
	
	var json_buf: PackedByteArray = []
	var crypto = Crypto.new()
	
	for chunk in chunks:
		var decrypted = crypto.decrypt(key, chunk)
		
		if not decrypted:
			return {}
			
		json_buf.append_array(decrypted)
	
	var json = json_buf.get_string_from_utf8()
	
	if not json:
		GDTUtils.printerr_stack("Got empty JSON")
		return {}
		
	var res = JSON.parse_string(json)
	
	if not res:
		GDTUtils.printerr_stack("Failed to parse decrypted JSON: %s" % json)
		return {}
	
	if typeof(res) != TYPE_DICTIONARY:
		GDTUtils.printerr_stack("Got invalid type %s" % typeof(res))
		return {}
	
	return res
