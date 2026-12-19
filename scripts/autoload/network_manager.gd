extends Node

signal lobby_updated
signal connection_succeeded
signal connection_failed(reason: String)
signal upnp_status_changed(status_text: String, external_ip: String, lobby_code: String)
signal race_started_remote
signal shop_started_remote
signal kart_state_received(peer_id: int, state: Dictionary)
signal weapon_fired_remote(peer_id: int, slot: String, pos: Vector3, dir: Vector3, weapon_id: String)

const DEFAULT_PORT := 28765
const MAX_PLAYERS := 6

var peer: ENetMultiplayerPeer = null
var current_port: int = DEFAULT_PORT
var lan_ip: String = "127.0.0.1"
var external_ip: String = ""
var lobby_code: String = ""
var upnp_status: String = "Not started"
var is_hosting: bool = false

var _upnp_thread: Thread = null


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	lan_ip = _detect_lan_ip()


func _exit_tree() -> void:
	if _upnp_thread != null and _upnp_thread.is_started():
		_upnp_thread.wait_to_finish()


func is_network_active() -> bool:
	return peer != null and multiplayer.multiplayer_peer != null


func is_host() -> bool:
	return not is_network_active() or multiplayer.is_server()


func host_lobby(port: int, host_name: String, num_bots: int = 3) -> Error:
	close_network()
	current_port = port
	peer = ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_PLAYERS)
	if err != OK:
		peer = null
		return err
	multiplayer.multiplayer_peer = peer
	is_hosting = true

	GameState.local_player_name = host_name
	GameState.reset_cup(false, num_bots)
	GameState.local_player_id = 1
	GameState.register_player(1, host_name, false)
	GameState.populate_bots()

	lan_ip = _detect_lan_ip()
	lobby_code = encode_lobby_code(lan_ip, port)
	upnp_status = "Discovering UPnP router..."
	upnp_status_changed.emit(upnp_status, external_ip, lobby_code)
	_start_upnp_mapping(port)
	lobby_updated.emit()
	return OK


func join_direct_ip(ip: String, port: int, player_name: String) -> Error:
	close_network()
	current_port = port
	GameState.local_player_name = player_name
	GameState.is_solo_mode = false
	peer = ENetMultiplayerPeer.new()
	var err := peer.create_client(ip.strip_edges(), port)
	if err != OK:
		peer = null
		connection_failed.emit("Could not create client connection.")
		return err
	multiplayer.multiplayer_peer = peer
	is_hosting = false
	return OK


func join_by_code(code: String, player_name: String) -> Error:
	var decoded := decode_lobby_code(code)
	if not decoded["ok"]:
		connection_failed.emit(decoded["error"])
		return ERR_INVALID_PARAMETER
	return join_direct_ip(decoded["ip"], decoded["port"], player_name)


func close_network() -> void:
	if peer != null:
		peer.close()
		peer = null
	multiplayer.multiplayer_peer = null
	is_hosting = false
	external_ip = ""
	lobby_code = ""


# Compact shareable Lobby Code: WAR-XXXXXXXX-PPPP (hex IPv4 + hex port)
static func encode_lobby_code(ip: String, port: int) -> String:
	var parts := ip.split(".")
	if parts.size() != 4:
		return "WAR-7F000001-%04X" % (port & 0xFFFF)
	var b0 := clampi(int(parts[0]), 0, 255)
	var b1 := clampi(int(parts[1]), 0, 255)
	var b2 := clampi(int(parts[2]), 0, 255)
	var b3 := clampi(int(parts[3]), 0, 255)
	return "WAR-%02X%02X%02X%02X-%04X" % [b0, b1, b2, b3, port & 0xFFFF]


static func decode_lobby_code(code: String) -> Dictionary:
	var clean := code.strip_edges().to_upper()
	var parts := clean.split("-")
	if parts.size() != 3 or parts[0] != "WAR" or parts[1].length() != 8 or parts[2].length() != 4:
		return {"ok": false, "error": "Invalid Lobby Code format (expected WAR-XXXXXXXX-PPPP)"}
	var hex_ip := parts[1]
	var ip_bytes: Array[int] = []
	for i in range(4):
		var sub := hex_ip.substr(i * 2, 2)
		if not sub.is_valid_hex_number():
			return {"ok": false, "error": "Invalid hex in Lobby Code"}
		ip_bytes.append(sub.hex_to_int())
	if not parts[2].is_valid_hex_number():
		return {"ok": false, "error": "Invalid port in Lobby Code"}
	var port := parts[2].hex_to_int()
	var ip_str := "%d.%d.%d.%d" % [ip_bytes[0], ip_bytes[1], ip_bytes[2], ip_bytes[3]]
	return {"ok": true, "ip": ip_str, "port": port}


func _detect_lan_ip() -> String:
	for addr in IP.get_local_addresses():
		if addr.contains(".") and not addr.begins_with("127.") and not addr.begins_with("169.254."):
			return addr
	return "127.0.0.1"


func _start_upnp_mapping(port: int) -> void:
	if _upnp_thread != null and _upnp_thread.is_started():
		_upnp_thread.wait_to_finish()
	_upnp_thread = Thread.new()
	_upnp_thread.start(_upnp_worker.bind(port))


func _upnp_worker(port: int) -> void:
	var upnp := UPNP.new()
	var res := upnp.discover(1500, 2, "InternetGatewayDevice")
	var status := "LAN only (UPnP unavailable — use Direct IP or port-forward %d)" % port
	var ext_ip := ""
	if res == UPNP.UPNP_RESULT_SUCCESS and upnp.get_gateway() and upnp.get_gateway().is_valid_gateway():
		var map_res := upnp.add_port_mapping(port, port, "CombatCart", "UDP")
		if map_res == UPNP.UPNP_RESULT_SUCCESS:
			ext_ip = upnp.query_external_address()
			if ext_ip != "":
				status = "UPnP Port %d Open (Internet Ready)" % port
			else:
				status = "UPnP Mapped (LAN IP Active)"
	call_deferred("_on_upnp_finished", status, ext_ip, port)


func _on_upnp_finished(status: String, ext_ip: String, port: int) -> void:
	upnp_status = status
	external_ip = ext_ip
	if ext_ip != "":
		lobby_code = encode_lobby_code(ext_ip, port)
	else:
		lobby_code = encode_lobby_code(lan_ip, port)
	upnp_status_changed.emit(upnp_status, external_ip, lobby_code)


func _on_peer_connected(id: int) -> void:
	if multiplayer.is_server():
		# New client will send its name via rpc_register_client
		pass


func _on_peer_disconnected(id: int) -> void:
	GameState.remove_player(id)
	if multiplayer.is_server():
		_broadcast_full_state()
	lobby_updated.emit()


func _on_connected_to_server() -> void:
	GameState.local_player_id = multiplayer.get_unique_id()
	rpc_id(1, "rpc_register_client", GameState.local_player_name)
	connection_succeeded.emit()


func _on_connection_failed() -> void:
	close_network()
	connection_failed.emit("Connection timed out or refused.")


func _on_server_disconnected() -> void:
	close_network()
	connection_failed.emit("Host closed the lobby.")


@rpc("any_peer", "reliable")
func rpc_register_client(p_name: String) -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	GameState.register_player(sender, p_name, false)
	_broadcast_full_state()
	lobby_updated.emit()


func _broadcast_full_state() -> void:
	if not is_network_active() or not multiplayer.is_server():
		return
	rpc("rpc_sync_state", GameState.players, GameState.special_stock, GameState.current_race_index, GameState.cup_seed, GameState.bot_count)


@rpc("authority", "reliable")
func rpc_sync_state(p_players: Dictionary, p_stock: Dictionary, p_race_idx: int, p_seed: int, p_bots: int) -> void:
	GameState.players = p_players
	GameState.special_stock = p_stock
	GameState.current_race_index = p_race_idx
	GameState.cup_seed = p_seed
	GameState.bot_count = p_bots
	GameState.state_changed.emit()
	GameState.shop_stock_changed.emit()
	lobby_updated.emit()


func request_start_race() -> void:
	if is_network_active():
		if multiplayer.is_server():
			GameState.prepare_race_receipts_and_contracts()
			_broadcast_full_state()
			rpc("rpc_start_race")
	else:
		GameState.prepare_race_receipts_and_contracts()
		race_started_remote.emit()


@rpc("authority", "call_local", "reliable")
func rpc_start_race() -> void:
	race_started_remote.emit()


func request_open_shop() -> void:
	if is_network_active():
		if multiplayer.is_server():
			GameState.roll_round_shop_stock()
			GameState.run_bot_shopping()
			_broadcast_full_state()
			rpc("rpc_open_shop")
	else:
		GameState.roll_round_shop_stock()
		GameState.run_bot_shopping()
		shop_started_remote.emit()


@rpc("authority", "call_local", "reliable")
func rpc_open_shop() -> void:
	shop_started_remote.emit()


func request_buy_item(item_id: String) -> void:
	if is_network_active():
		rpc_id(1, "rpc_request_buy_item", item_id)
	else:
		GameState.purchase_item(GameState.local_player_id, item_id)


@rpc("any_peer", "call_local", "reliable")
func rpc_request_buy_item(item_id: String) -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender == 0:
		sender = 1
	if GameState.purchase_item(sender, item_id):
		_broadcast_full_state()


func send_shop_hover(item_id: String) -> void:
	GameState.shop_hovers[GameState.local_player_id] = item_id
	GameState.shop_hover_changed.emit(GameState.local_player_id, item_id)
	if is_network_active():
		rpc("rpc_shop_hover", item_id)


@rpc("any_peer", "unreliable_ordered")
func rpc_shop_hover(item_id: String) -> void:
	var sender := multiplayer.get_remote_sender_id()
	GameState.shop_hovers[sender] = item_id
	GameState.shop_hover_changed.emit(sender, item_id)


func send_kart_state(state: Dictionary) -> void:
	if is_network_active():
		rpc("rpc_kart_state", state)


@rpc("any_peer", "unreliable_ordered")
func rpc_kart_state(state: Dictionary) -> void:
	var sender := multiplayer.get_remote_sender_id()
	kart_state_received.emit(sender, state)


func send_weapon_fired(slot: String, pos: Vector3, dir: Vector3, weapon_id: String) -> void:
	if is_network_active():
		rpc("rpc_weapon_fired", slot, pos, dir, weapon_id)


@rpc("any_peer", "reliable")
func rpc_weapon_fired(slot: String, pos: Vector3, dir: Vector3, weapon_id: String) -> void:
	var sender := multiplayer.get_remote_sender_id()
	weapon_fired_remote.emit(sender, slot, pos, dir, weapon_id)
