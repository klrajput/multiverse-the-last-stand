class_name LanSession
extends Node
## T13 LAN transport: ENet host/join, lobby RPCs, reliable events and
## unreliable input/snapshots. Pure lobby rules live in LanRoster; this node only
## moves data between the host and clients. Path must match on both peers
## (main adds it as "LanSession").

signal lobby_changed(state: Dictionary)
signal joined(slot: int)
signal join_failed(reason: String)
signal match_started(config: Dictionary)
signal input_received(slot: int, payload: Dictionary)
signal snapshot_received(payload: Dictionary)
signal event_received(event: Dictionary)
signal restart_received()
signal restart_requested_by_peer(peer_id: int)
signal peer_left(peer_id: int, slot: int, in_match: bool)
signal host_left()

var is_host: bool = false
var in_match: bool = false
var my_slot: int = -1
var my_peer_id: int = 0
var roster: LanRoster = LanRoster.new()
var _in_lobby: bool = false
var _closing: bool = false
var _address: String = ""
var _port: int = LanProtocol.DEFAULT_PORT
var _pending_hero: String = "volt"


static func local_ip() -> String:
	var fallback: String = "127.0.0.1"
	var candidates: Array[String] = []
	for raw: String in IP.get_local_addresses():
		if raw.contains(":") or raw.begins_with("127.") or raw.begins_with("169.254."):
			continue
		candidates.append(raw)
	for prefix in ["192.168.", "10.", "172."]:
		for address: String in candidates:
			if address.begins_with(prefix):
				return address
	if not candidates.is_empty():
		return candidates[0]
	return fallback


func host_game(port: int, hero_id: String, player_name: String = "") -> bool:
	close()
	var peer := ENetMultiplayerPeer.new()
	var err: int = peer.create_server(clampi(port, 1024, 65535), LanProtocol.MAX_PLAYERS - 1)
	if err != OK:
		join_failed.emit("Could not host on port %d (error %d)" % [port, err])
		return false
	multiplayer.multiplayer_peer = peer
	_bind_transport()
	is_host = true
	in_match = false
	_in_lobby = true
	my_slot = 0
	my_peer_id = 1
	_port = port
	_pending_hero = hero_id
	_closing = false
	roster.host(1, hero_id)
	lobby_changed.emit(roster.to_dict())
	return true


func join_game(address: String, port: int, hero_id: String) -> bool:
	close()
	_address = address.strip_edges()
	if _address == "":
		_address = "127.0.0.1"
	_port = clampi(port, 1024, 65535)
	_pending_hero = hero_id if LanRoster.HERO_IDS.has(hero_id) else "volt"
	var peer := ENetMultiplayerPeer.new()
	var err: int = peer.create_client(_address, _port)
	if err != OK:
		join_failed.emit("Could not connect to %s:%d (error %d)" % [_address, _port, err])
		_reset_transport()
		return false
	multiplayer.multiplayer_peer = peer
	_bind_transport()
	is_host = false
	in_match = false
	_in_lobby = false
	my_slot = -1
	my_peer_id = 0
	_closing = false
	roster.clear()
	return true


func close() -> void:
	_closing = true
	_reset_transport()
	is_host = false
	in_match = false
	_in_lobby = false
	my_slot = -1
	my_peer_id = 0
	roster.clear()
	_closing = false


func get_port() -> int:
	return _port


func get_address() -> String:
	return _address


func set_my_hero(hero_id: String) -> void:
	if in_match or my_peer_id == 0 or not LanRoster.HERO_IDS.has(hero_id):
		return
	if is_host:
		if roster.set_hero(1, hero_id):
			_broadcast_lobby()
	else:
		_rpc_request_hero.rpc_id(1, hero_id)


func set_ready(ready: bool) -> void:
	if is_host or in_match or my_peer_id == 0:
		return
	_rpc_request_ready.rpc_id(1, ready)


func set_difficulty(value: String) -> void:
	if not is_host or in_match:
		return
	if roster.set_difficulty(value):
		_broadcast_lobby()


func host_start_match(duration_override: float = -1.0) -> bool:
	if not is_host or in_match or not roster.can_start():
		return false
	var config: Dictionary = roster.build_match_config(randi_range(1, 1000000), duration_override)
	config["host_peer_id"] = 1
	in_match = true
	if multiplayer.get_peers().size() > 0:
		_rpc_start_match.rpc(config)
	match_started.emit(config)
	return true


func send_input(payload: Dictionary) -> void:
	if is_host or not in_match or my_peer_id == 0:
		return
	_rpc_input.rpc_id(1, payload)


func send_snapshot(payload: Dictionary) -> void:
	if not is_host or not in_match or multiplayer.get_peers().size() == 0:
		return
	_rpc_snapshot.rpc(payload)


func send_event(event: Dictionary) -> void:
	if not is_host or not in_match or multiplayer.get_peers().size() == 0:
		return
	_rpc_event.rpc(event)


func notify_restart() -> void:
	if not is_host:
		return
	if multiplayer.get_peers().size() > 0:
		_rpc_restart.rpc()


func request_restart() -> void:
	if is_host or not in_match or my_peer_id == 0:
		return
	_rpc_request_restart.rpc_id(1)


# ------------------------------- transport plumbing -------------------------------


func _bind_transport() -> void:
	if not multiplayer.peer_connected.is_connected(_on_peer_connected):
		multiplayer.peer_connected.connect(_on_peer_connected)
	if not multiplayer.peer_disconnected.is_connected(_on_peer_disconnected):
		multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	if not multiplayer.connected_to_server.is_connected(_on_connected_to_server):
		multiplayer.connected_to_server.connect(_on_connected_to_server)
	if not multiplayer.connection_failed.is_connected(_on_connection_failed):
		multiplayer.connection_failed.connect(_on_connection_failed)
	if not multiplayer.server_disconnected.is_connected(_on_server_disconnected):
		multiplayer.server_disconnected.connect(_on_server_disconnected)


func _unbind_transport() -> void:
	if multiplayer.peer_connected.is_connected(_on_peer_connected):
		multiplayer.peer_connected.disconnect(_on_peer_connected)
	if multiplayer.peer_disconnected.is_connected(_on_peer_disconnected):
		multiplayer.peer_disconnected.disconnect(_on_peer_disconnected)
	if multiplayer.connected_to_server.is_connected(_on_connected_to_server):
		multiplayer.connected_to_server.disconnect(_on_connected_to_server)
	if multiplayer.connection_failed.is_connected(_on_connection_failed):
		multiplayer.connection_failed.disconnect(_on_connection_failed)
	if multiplayer.server_disconnected.is_connected(_on_server_disconnected):
		multiplayer.server_disconnected.disconnect(_on_server_disconnected)


func _reset_transport() -> void:
	_unbind_transport()
	var peer: MultiplayerPeer = multiplayer.multiplayer_peer
	multiplayer.multiplayer_peer = null
	if peer != null:
		peer.close()


func _broadcast_lobby() -> void:
	var state: Dictionary = roster.to_dict()
	lobby_changed.emit(state)
	if is_host and multiplayer.get_peers().size() > 0:
		_rpc_lobby_state.rpc(state)


func _on_peer_connected(_id: int) -> void:
	# Clients identify themselves with _rpc_register (hero choice included).
	pass


func _on_peer_disconnected(id: int) -> void:
	if not is_host:
		return
	var slot: int = roster.slot_of(id)
	if slot < 0:
		return
	roster.leave(id)
	if in_match:
		peer_left.emit(id, slot, true)
	else:
		_broadcast_lobby()


func _on_connected_to_server() -> void:
	if is_host or _closing:
		return
	my_peer_id = multiplayer.get_unique_id()
	_rpc_register.rpc_id(1, _pending_hero)


func _on_connection_failed() -> void:
	if is_host or _closing:
		return
	var address: String = _address
	var port: int = _port
	_reset_transport()
	my_peer_id = 0
	join_failed.emit("Could not reach host at %s:%d" % [address, port])


func _on_server_disconnected() -> void:
	if is_host or _closing:
		return
	_reset_transport()
	in_match = false
	my_slot = -1
	my_peer_id = 0
	host_left.emit()


# ------------------------------- RPCs -------------------------------


@rpc("any_peer", "call_remote", "reliable")
func _rpc_register(hero_id: String) -> void:
	if not is_host:
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if sender <= 1:
		return
	if in_match:
		_rpc_join_denied.rpc_id(sender, "A match is already in progress")
		return
	if roster.slot_of(sender) < 0:
		if roster.join(sender, hero_id) < 0:
			_rpc_join_denied.rpc_id(sender, "Lobby is full (4 players)")
			return
	_broadcast_lobby()


@rpc("authority", "call_remote", "reliable")
func _rpc_join_denied(reason: String) -> void:
	if is_host:
		return
	_reset_transport()
	my_peer_id = 0
	my_slot = -1
	join_failed.emit(reason)


@rpc("authority", "call_remote", "reliable")
func _rpc_lobby_state(state: Dictionary) -> void:
	if is_host or _closing:
		return
	roster.from_dict(state)
	var slot: int = roster.slot_of(my_peer_id)
	if slot >= 0:
		my_slot = slot
		if not _in_lobby:
			_in_lobby = true
			joined.emit(slot)
	lobby_changed.emit(roster.to_dict())


@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_hero(hero_id: String) -> void:
	if not is_host or in_match:
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if roster.set_hero(sender, hero_id):
		_broadcast_lobby()


@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_ready(ready: bool) -> void:
	if not is_host or in_match:
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if roster.set_ready(sender, ready):
		_broadcast_lobby()


@rpc("authority", "call_remote", "reliable")
func _rpc_start_match(config: Dictionary) -> void:
	if is_host or _closing:
		return
	in_match = true
	match_started.emit(config)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _rpc_input(payload: Dictionary) -> void:
	if not is_host or not in_match:
		return
	var sender: int = multiplayer.get_remote_sender_id()
	var slot: int = roster.slot_of(sender)
	if slot < 1:
		return
	input_received.emit(slot, payload)


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_snapshot(payload: Dictionary) -> void:
	if is_host or _closing:
		return
	snapshot_received.emit(payload)


@rpc("authority", "call_remote", "reliable")
func _rpc_event(event: Dictionary) -> void:
	if is_host or _closing:
		return
	event_received.emit(event)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_restart() -> void:
	if not is_host or not in_match:
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if roster.slot_of(sender) < 1:
		return
	restart_requested_by_peer.emit(sender)


@rpc("authority", "call_remote", "reliable")
func _rpc_restart() -> void:
	if is_host or _closing:
		return
	restart_received.emit()
