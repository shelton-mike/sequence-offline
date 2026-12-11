extends Node

signal connection_status_changed(status_text: String, is_connected: bool)
signal match_ready()

var nearby: Object = null
var is_host := false
var is_connected := false
var match_in_progress := false

func _ready() -> void:
	if Engine.has_singleton("NearbyBridge"):
		nearby = Engine.get_singleton("NearbyBridge")
		nearby.peer_connected.connect(_on_peer_connected)
		nearby.peer_disconnected.connect(_on_peer_disconnected)
		nearby.payload_received.connect(_on_payload_received)
		nearby.connection_error.connect(_on_connection_error)

	GameManager.move_rejected.connect(_on_host_move_rejected)

func host_game() -> void:
	is_host = true
	is_connected = false
	if nearby == null:
		emit_signal("connection_status_changed", "ERROR: NearbyBridge plugin not loaded in APK.", false)
		return
	OS.request_permissions()
	emit_signal("connection_status_changed", "Advertising room... Waiting for Player 2.", false)
	nearby.startAdvertising("HostPlayer")

func join_game() -> void:
	is_host = false
	is_connected = false
	if nearby == null:
		emit_signal("connection_status_changed", "ERROR: NearbyBridge plugin not loaded in APK.", false)
		return
	OS.request_permissions()
	emit_signal("connection_status_changed", "Searching for nearby Host...", false)
	nearby.startDiscovery()

func request_rematch() -> void:
	if is_host:
		GameManager.start_new_game()
		if nearby:
			nearby.sendJson(GameManager.get_sync_payload_for_player_2())
	else:
		if nearby:
			nearby.sendJson(JSON.stringify({ "type": "REQUEST_REMATCH" }))

func cancel_or_leave() -> void:
	is_connected = false
	match_in_progress = false
	if nearby:
		nearby.stopAll()
	emit_signal("connection_status_changed", "Disconnected.", false)

func _on_peer_connected(_endpoint_id: String, _status: String) -> void:
	is_connected = true
	emit_signal("connection_status_changed", "Connected!", true)

	if is_host:
		if not match_in_progress:
			match_in_progress = true
			GameManager.start_new_game()
		if nearby:
			nearby.sendJson(GameManager.get_sync_payload_for_player_2())
		emit_signal("match_ready")
	else:
		match_in_progress = true
		emit_signal("match_ready")

func _on_peer_disconnected(_endpoint_id: String) -> void:
	is_connected = false
	if match_in_progress:
		if is_host:
			emit_signal("connection_status_changed", "Player 2 disconnected. Waiting to reconnect...", false)
			if nearby:
				nearby.startAdvertising("HostPlayer")
		else:
			emit_signal("connection_status_changed", "Lost connection to Host. Reconnecting...", false)
			if nearby:
				nearby.startDiscovery()
	else:
		emit_signal("connection_status_changed", "Peer disconnected.", false)

func _on_connection_error(error_msg: String) -> void:
	is_connected = false
	emit_signal("connection_status_changed", "Error: " + error_msg, false)

func _on_host_move_rejected(player_id: int, reason: String) -> void:
	if is_host and player_id == 2 and nearby:
		nearby.sendJson(JSON.stringify({
			"type": "MOVE_REJECTED",
			"reason": reason
		}))

func _on_payload_received(json_text: String) -> void:
	var data: Dictionary = JSON.parse_string(json_text)
	if data == null:
		return

	var msg_type: String = data.get("type", "")

	if is_host:
		if msg_type == "PLAY_CARD":
			if GameManager.submit_move(2, data["card"], int(data["row"]), int(data["col"])):
				if nearby:
					nearby.sendJson(GameManager.get_sync_payload_for_player_2())
		elif msg_type == "EXCHANGE_DEAD_CARD":
			if GameManager.exchange_dead_card(2, data["card"]):
				if nearby:
					nearby.sendJson(GameManager.get_sync_payload_for_player_2())
		elif msg_type == "REQUEST_REMATCH":
			GameManager.start_new_game()
			if nearby:
				nearby.sendJson(GameManager.get_sync_payload_for_player_2())
	else:
		if msg_type == "FULL_SYNC":
			var raw_scores: Dictionary = data.get("scores", {})
			var parsed_scores := {
				1: int(raw_scores.get("1", 0)),
				2: int(raw_scores.get("2", 0))
			}
			GameManager.locked_cells = data.get("locked", [])
			GameManager.emit_signal("hand_updated", 2, data.get("hand", []))
			GameManager.emit_signal("board_updated", data.get("chips", []), parsed_scores, int(data.get("turn", 1)))

			var winner := int(data.get("winner", 0))
			if winner > 0:
				GameManager.emit_signal("game_over", winner)
		elif msg_type == "MOVE_REJECTED":
			GameManager.emit_signal("move_rejected", 2, data.get("reason", "Action rejected."))
