extends MultiplayerAPIExtension
class_name GDTMultiplayerExtension

const ROOT_PATH = NodePath("/root")

var main: GodotTogether = null
var base: MultiplayerAPI = null

var polls_per_frame: int = 0
var total_poll_count: int = 0
var recent_poll_count: int = 0

var debug_block_poll: bool = false
var debug_block_poll_frames: int = 0
var debug_block_poll_chance: float = 0.0
var debug_block_poll_frames_max: int = 0

var debug_packet_loss_chance: float = 0.0
var debug_packet_loss_min: int = 0
var debug_packet_loss_max: int = 0

var signal_connections = {}

func _init(_main: GodotTogether, base_api: MultiplayerAPI) -> void:
	if not _main:
		GDTUtils.printerr_stack("main is null")
		return
	
	if not base_api:
		GDTUtils.printerr_stack("base_api is null")
		return
	
	main = _main
	base = base_api
	base.root_path = ROOT_PATH
	
	if base is SceneMultiplayer:
		base.root_path = NodePath("/root")
	
	signal_connections = {
		main.get_tree().process_frame: _process,
		base.connected_to_server: func(): connected_to_server.emit(),
		base.connection_failed: func(): connection_failed.emit(),
		base.server_disconnected: func(): server_disconnected.emit(),
		base.peer_connected: func(id): peer_connected.emit(id),
		base.peer_disconnected: func(id): peer_disconnected.emit(id)
	}
	
	GDTUtils.try_connect_bulk(signal_connections)

func _process():
	polls_per_frame = recent_poll_count
	recent_poll_count = 0
	
	if debug_block_poll_frames != 0:
		debug_block_poll_frames -= 1
	
	if debug_block_poll_chance != 0:
		if randf_range(0, 1 / debug_block_poll_chance) <= 0.001:
			debug_block_poll_frames += randi_range(0, debug_block_poll_frames_max)
	
	if debug_packet_loss_chance != 0:
		var loss_min = min(debug_packet_loss_min, debug_packet_loss_max)
		var loss_max = max(debug_packet_loss_min, debug_packet_loss_max)
		
		for i in randi_range(loss_min, loss_max):
			_drop_packets()

func _drop_packets() -> void:
	if not is_active():
		return
	
	if randf_range(0, 1 / debug_packet_loss_chance) > 0.001:
		return
	
	if multiplayer_peer is ENetMultiplayerPeer:
		if multiplayer_peer.host:
			multiplayer_peer.host.service()

func is_active() -> bool:
	return (
		multiplayer_peer and
		multiplayer_peer.get_connection_status() == MultiplayerPeer.ConnectionStatus.CONNECTION_CONNECTED
	)

func cleanup() -> void:
	GDTUtils.disconnect_bulk(signal_connections)

# Function overrides

func _rpc(peer: int, object: Object, method: StringName, args: Array) -> Error:
	if main and main.get_settings().get_setting("dev/log_rpc_out"):
		print("Sending RPC to %d: %s::%s(%s)" % [peer, object, method, args])
	
	return base.rpc(peer, object, method, args)

func _poll():
	recent_poll_count += 1
	total_poll_count += 1
	
	if debug_block_poll:
		return OK
	
	if debug_block_poll_frames != 0:
		return OK
	
	return base.poll()

func _object_configuration_add(object, config: Variant) -> Error:
	return base.object_configuration_add(object, config)

func _object_configuration_remove(object, config: Variant) -> Error:
	return base.object_configuration_remove(object, config)

func _set_multiplayer_peer(peer: MultiplayerPeer):
	base.multiplayer_peer = peer

func _get_multiplayer_peer() -> MultiplayerPeer:
	return base.multiplayer_peer

func _get_unique_id() -> int:
	return base.get_unique_id()

func _get_remote_sender_id() -> int:
	return base.get_remote_sender_id()

func _get_peer_ids() -> PackedInt32Array:
	return base.get_peers()
