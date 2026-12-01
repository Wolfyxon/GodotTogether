@tool
extends GDTComponent
class_name GDTCrypto

var crypto: Crypto = Crypto.new()

func _ready() -> void:
	rotate_global_seed()
	report_ready()

func constant_time_compare_str(trusted_str: String, received_str: String) -> bool:
	var trusted_buf = trusted_str.to_utf8_buffer()
	var received_buf = received_str.to_utf8_buffer()
	
	return crypto.constant_time_compare(trusted_buf, received_buf)

func rotate_global_seed() -> void:
	var arr = crypto.generate_random_bytes(int(32.0 / 8.0)).to_int32_array()
	
	if arr.size() != 1:
		GDTUtils.printerr_stack("int array size %s != 1" % arr.size())
		return
	
	seed(arr[0])
