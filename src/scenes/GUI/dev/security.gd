@tool
extends VBoxContainer

var main: GodotTogether = null

func _on_visibility_changed() -> void:
	if not main: return
	
	var key = main.crypto.get_server_key()
	
	if not key:
		$serverKey.text = ""
	else:
		$serverKey.text = key.save_to_string(true)
	
