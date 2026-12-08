@abstract
extends RefCounted
class_name GDTEncodableData

const ID_KEY = "_gdt_object"
const ENCRYPTED_CHUNKS_KEY = "_gdt_encrypted"

@abstract
func get_encodable_fields() -> Array

func to_dict() -> Dictionary:
	var fields = get_encodable_fields()
	
	var dict = {
		ID_KEY: 1
	}

	for field in fields:
		dict[field] = self[field]
	
	return dict

func to_dict_encrypted(crypto: GDTCrypto, key: CryptoKey) -> Dictionary:
	var dict = to_dict()
	var chunks = crypto.encrypt_dict(key, dict)
	
	if not chunks:
		GDTUtils.printerr_stack("Dict encryption failed")
		return {}
	
	return {
		ID_KEY: 1,
		ENCRYPTED_CHUNKS_KEY: chunks
	}

func apply_dict(dict: Dictionary) -> bool:
	if is_dict_encrypted(dict):
		GDTUtils.printerr_stack("Data dict is encrypted")
		return false
	
	var fields = get_encodable_fields()
	
	for field in fields:
		if not field in dict: 
			continue
		
		self[field] = dict[field]
	
	return true

static func decrypt_dict(crypto: GDTCrypto, key: CryptoKey, encrypted: Dictionary) -> Dictionary:
	if not is_dict_encrypted(encrypted):
		GDTUtils.printerr_stack("Dict not encrypted")
		return encrypted
	
	var dict = crypto.decrypt_dict(key, encrypted[ENCRYPTED_CHUNKS_KEY])
	return dict

static func is_data_dict(dict: Dictionary) -> bool:
	return ID_KEY in dict

static func is_dict_encrypted(dict: Dictionary) -> bool:
	return ENCRYPTED_CHUNKS_KEY in dict
