@tool
extends VBoxContainer

var main: GodotTogether = null


func _process(_delta: float) -> void:
	if not main: return
	if not visible: return
	
	var now = Time.get_unix_time_from_system()
	
	var reason_code = main.client.disconnect_reason
	var reason_str = "<unrecognized>"
	var reason_strings = GDTUser.DisconnectReason.keys()
	
	if reason_code < reason_strings.size():
		reason_str = reason_strings[reason_code]
	
	$sessionActive.text = "Session active: %s" % main.is_session_active()
	$disconnectReason.text = "last disconnect reason: %s (%s)" % [reason_code, reason_str]
	$pingTime.text = "Time since ping from server: %s" % (now - main.client.last_received_ping)
	
	$hasMultiplayer.text = "Has multiplayer: %s (if this is false, some values may not update)" % (multiplayer != null)
	
	if multiplayer:
		var has_peer = multiplayer.has_multiplayer_peer()
		$hasPeer.text = "Has peer: %s" % has_peer
		
		if has_peer:
			var status = multiplayer.multiplayer_peer.get_connection_status()
			$peerStatus.text = "Peer status: %s" % status
			
			if status != MultiplayerPeer.ConnectionStatus.CONNECTION_DISCONNECTED:
				$isServer.text = "Is server: %s" % (has_peer and multiplayer.is_server())	
				$peerCount.text = "Peer count: %s" % multiplayer.get_peers().size()
				$id.text = "Unique id: %s" % multiplayer.get_unique_id()
		else:
			$peerStatus.text = "Peer status: no peer"
			$id.text = "Unique id: unknown"
			$peerCount.text = "Peer count: 0"
	
	if main.mp_override:
		$polling.text = "Polls per frame: %s" % main.mp_override.polls_per_frame
		main.mp_override.debug_block_poll_chance = $blockPollChance/value.value
		main.mp_override.debug_block_poll_frames_max = $blockPollFrames/value.value
		
		main.mp_override.debug_packet_loss_chance = $packetLossChance/value.value
		main.mp_override.debug_packet_loss_min = $packetLossCountRange/min.value
		main.mp_override.debug_packet_loss_max = $packetLossCountRange/max.value
		
		main.mp_override.debug_block_poll = $disablePoll.button_pressed


func _on_visibility_changed() -> void:
	if not main: return
	
	var text = "global: %s" % main.get_global_rpc_checksum()
	
	for i in main.components:
		if not i: continue
		text += "\n- %s: %s" % [i.name, GDTUtils.get_rpc_checksum(i)] 
	
	
	$rpcChecksum.text = text


func _on_ignore_alive_ping_pressed() -> void:
	if not main: return
	
	main.client.ignore_alive_ping = $ignoreAlivePing.button_pressed


func _on_btn_rpc_config_pressed() -> void:
	if not main: return
	
	for i in main.components:
		var script: Script = i.get_script()
		if not script: continue
		
		var conf = script.get_rpc_config()
		var funcs = conf.keys()
		if not funcs: continue
		
		print("----==== %s (%s RPC funcs) ====----" % [i.name, funcs.size()])
		
		var max_name_len = 0
		
		for func_name in funcs:
			if func_name.length() > max_name_len:
				max_name_len = func_name.length()
		
		for func_name in funcs:
			var sep = " ".repeat(max_name_len - func_name.length())
			var conf_str = str(conf[func_name]).replace("{ ", "{").replace(" }", "}")
			print("%s: %s%s" % [func_name, sep, conf_str])
		
		print("")


func _on_btn_copy_rpc_global_pressed() -> void:
	DisplayServer.clipboard_set(str(main.get_global_rpc_checksum()))


func _on_btn_copy_rpc_all_pressed() -> void:
	DisplayServer.clipboard_set($rpcChecksum.text)


func _on_btn_ping_pressed() -> void:
	main.server._c2s_connection_alive.rpc_id(1)
	main.client._s2c_connection_alive.rpc()
