extends GDTComponent
class_name GDTCrypto

var crypto: Crypto = Crypto.new()

func _ready() -> void:
	report_ready()
	
func constant_time_compare_str(trusted_str: String, received_str: String) -> bool:
	var trusted_buf = trusted_str.to_utf8_buffer()
	var received_buf = received_str.to_utf8_buffer()
	
	return crypto.constant_time_compare(trusted_buf, received_buf)
