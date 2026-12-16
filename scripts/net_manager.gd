extends Node
## LAN / Radmin VPN multiplayer manager (autoloaded as `NetManager`).
## Built on ENetMultiplayerPeer: host-authoritative roster, chat/event relay and
## lightweight 10 Hz state snapshots. Singleplayer simply stays in "offline" mode.

signal players_changed
signal session_started
signal session_ended(reason: String)
signal join_failed(reason: String)
signal status_changed
signal feed_added(entry: Dictionary)

const DEFAULT_PORT := 7777
const MAX_PLAYERS := 6
const DEFAULT_NAME := "Angler"
const DEFAULT_IP := "127.0.0.1"
const MIN_PORT := 1024
const MAX_PORT := 65535
const STATE_HZ := 10.0
const CHAT_MAX_LEN := 160
const NAME_MAX_LEN := 20
const FEED_MAX := 40
const CONFIG_PATH := "user://midnight_fishing_net.cfg"

## "offline" | "connecting" | "host" | "client"
var mode := "offline"
## pid -> {"id": int, "name": String, "rod": String, "loc": String, "state": Dictionary}
var players: Dictionary = {}
## Latest visual/gameplay state of the local angler (fed by main.gd every frame).
var local_state: Dictionary = {}
## Chat + event feed shared by the HUD (kept here so it survives language rebuilds).
## Entries: {"kind": "chat"|"event"|"system"|"error", "sender": String, "text": String}
var feed: Array = []
var player_name := DEFAULT_NAME
var last_ip := DEFAULT_IP
var last_port := DEFAULT_PORT
var last_error := ""

var _peer: ENetMultiplayerPeer = null
var _sync_timer := 0.0


func _ready() -> void:
	load_config()
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	set_process(true)


# =============================================================================
# State helpers
# =============================================================================

func is_online() -> bool:
	return mode == "host" or mode == "client"


func is_host() -> bool:
	return mode == "host"


func is_busy() -> bool:
	return mode != "offline"


func my_id() -> int:
	if is_online():
		return multiplayer.get_unique_id()
	return 1


func player_count() -> int:
	return players.size()


func host_location() -> String:
	if mode == "host":
		return str(local_state.get("loc", ""))
	if mode == "client" and players.has(1):
		var p: Dictionary = players[1]
		var st = p.get("state", {})
		if st is Dictionary and not (st as Dictionary).is_empty():
			return str((st as Dictionary).get("loc", p.get("loc", "")))
		return str(p.get("loc", ""))
	return ""


func local_ip_hint() -> String:
	for addr in IP.get_local_addresses():
		var a := str(addr)
		if a == "" or a.begins_with("127.") or a.find(":") >= 0 or a == "0.0.0.0":
			continue
		return a
	return "127.0.0.1"


func set_local_state(state: Dictionary) -> void:
	local_state = state


func clamp_port(port: int) -> int:
	if port < MIN_PORT or port > MAX_PORT:
		return DEFAULT_PORT
	return port


func sanitize_name(raw: String) -> String:
	var s := raw.replace("\n", " ").replace("\r", " ").replace("\t", " ").strip_edges()
	s = s.left(NAME_MAX_LEN).strip_edges()
	if s == "":
		s = DEFAULT_NAME
	return s


func sanitize_chat(raw: String) -> String:
	var s := raw.replace("\n", " ").replace("\r", " ").replace("\t", " ").strip_edges()
	return s.left(CHAT_MAX_LEN)


func load_config() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) != OK:
		return
	player_name = sanitize_name(str(cfg.get_value("net", "name", DEFAULT_NAME)))
	last_ip = str(cfg.get_value("net", "ip", DEFAULT_IP))
	last_port = clamp_port(int(cfg.get_value("net", "port", DEFAULT_PORT)))


func _save_config() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("net", "name", player_name)
	cfg.set_value("net", "ip", last_ip)
	cfg.set_value("net", "port", last_port)
	cfg.save(CONFIG_PATH)


# =============================================================================
# Host / join / disconnect
# =============================================================================

func host(port: int = DEFAULT_PORT, p_name: String = "") -> bool:
	if mode != "offline":
		disconnect_peer()
	if p_name.strip_edges() != "":
		player_name = sanitize_name(p_name)
	last_port = clamp_port(port)
	last_ip = DEFAULT_IP
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(last_port, MAX_PLAYERS - 1)
	if err != OK:
		last_error = "host_failed"
		status_changed.emit()
		return false
	_peer = peer
	multiplayer.multiplayer_peer = peer
	mode = "host"
	last_error = ""
	feed.clear()
	players.clear()
	var my := multiplayer.get_unique_id()
	var st: Dictionary = local_state
	players[my] = {
		"id": my,
		"name": player_name,
		"rod": str(st.get("rod", "")),
		"loc": str(st.get("loc", "")),
		"state": st,
	}
	_sync_timer = 0.0
	_save_config()
	players_changed.emit()
	status_changed.emit()
	session_started.emit()
	_add_feed({"kind": "system", "sender": "", "text": Loc.t("Room created. Waiting for anglers on port %d…") % last_port})
	return true


func join(ip: String = DEFAULT_IP, port: int = DEFAULT_PORT, p_name: String = "") -> bool:
	if mode != "offline":
		disconnect_peer()
	if p_name.strip_edges() != "":
		player_name = sanitize_name(p_name)
	var host_ip := ip.strip_edges()
	if host_ip == "":
		host_ip = DEFAULT_IP
	last_ip = host_ip
	last_port = clamp_port(port)
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(host_ip, last_port)
	if err != OK:
		last_error = "connect_failed"
		status_changed.emit()
		join_failed.emit("connect_failed")
		return false
	_peer = peer
	multiplayer.multiplayer_peer = peer
	mode = "connecting"
	last_error = ""
	feed.clear()
	players.clear()
	_save_config()
	status_changed.emit()
	return true


func disconnect_peer(silent: bool = false) -> void:
	if mode == "offline":
		return
	var reason := "left"
	if mode == "connecting":
		reason = "cancelled"
	if silent:
		reason = ""
	_reset_session(reason)


func _reset_session(reason: String) -> void:
	var p := _peer
	_peer = null
	mode = "offline"
	players.clear()
	_sync_timer = 0.0
	if p != null:
		p.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	players_changed.emit()
	status_changed.emit()
	if reason != "":
		session_ended.emit(reason)


# =============================================================================
# Peer signal handlers
# =============================================================================

func _on_peer_connected(_id: int) -> void:
	# Clients announce themselves through _rpc_register once they are ready.
	pass


func _on_peer_disconnected(id: int) -> void:
	if mode != "host":
		return
	if not players.has(id):
		return
	var left_name := str(players[id].get("name", DEFAULT_NAME))
	players.erase(id)
	_rpc_roster.rpc(players)
	players_changed.emit()
	status_changed.emit()
	_broadcast_host_event({"kind": "left", "name": left_name})


func _on_connected_to_server() -> void:
	if mode != "connecting":
		return
	_rpc_register.rpc_id(1, player_name, str(local_state.get("rod", "")), str(local_state.get("loc", "")))


func _on_connection_failed() -> void:
	if mode != "connecting":
		return
	last_error = "connect_failed"
	_reset_session("connect_failed")
	join_failed.emit("connect_failed")


func _on_server_disconnected() -> void:
	if mode == "client" or mode == "connecting":
		last_error = "host_closed" if mode == "client" else "connect_failed"
		_reset_session("host_closed")


# =============================================================================
# Roster RPCs (client -> host register, host -> clients roster)
# =============================================================================

@rpc("any_peer", "call_remote", "reliable")
func _rpc_register(p_name: String, rod: String, loc: String) -> void:
	if mode != "host":
		return
	var id := multiplayer.get_remote_sender_id()
	if id <= 1:
		return
	if not players.has(id) and players.size() >= MAX_PLAYERS:
		# Room is full: reject the newcomer by closing the connection.
		_rpc_rejected.rpc_id(id, "full")
		_peer.disconnect_peer(id)
		return
	var clean := sanitize_name(p_name)
	players[id] = {"id": id, "name": clean, "rod": rod, "loc": loc, "state": {}}
	_rpc_roster.rpc(players)
	players_changed.emit()
	status_changed.emit()
	_broadcast_host_event({"kind": "joined", "name": clean})


@rpc("authority", "call_remote", "reliable")
func _rpc_rejected(reason: String) -> void:
	if mode != "client" and mode != "connecting":
		return
	last_error = "room_full" if reason == "full" else "rejected"
	_reset_session("rejected")


@rpc("authority", "call_remote", "reliable")
func _rpc_roster(new_players: Dictionary) -> void:
	if mode != "connecting" and mode != "client":
		return
	var first: bool = mode == "connecting"
	players = new_players
	if first:
		mode = "client"
		last_error = ""
	players_changed.emit()
	status_changed.emit()
	if first:
		session_started.emit()


# =============================================================================
# State snapshots (10 Hz)
# =============================================================================

func _process(delta: float) -> void:
	if mode == "offline" or mode == "connecting":
		return
	_sync_timer -= delta
	if _sync_timer > 0.0:
		return
	_sync_timer = 1.0 / STATE_HZ
	push_state_now()


func push_state_now() -> void:
	if mode != "host" and mode != "client":
		return
	if local_state.is_empty():
		return
	var my := my_id()
	if players.has(my):
		players[my]["state"] = local_state
		players[my]["rod"] = str(local_state.get("rod", players[my].get("rod", "")))
		players[my]["loc"] = str(local_state.get("loc", players[my].get("loc", "")))
	if mode == "host":
		if not players.is_empty():
			_rpc_snapshot.rpc(players)
	else:
		_rpc_send_state.rpc_id(1, local_state)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_send_state(state: Dictionary) -> void:
	if mode != "host":
		return
	var id := multiplayer.get_remote_sender_id()
	if not players.has(id):
		return
	players[id]["state"] = state
	players[id]["rod"] = str(state.get("rod", players[id].get("rod", "")))
	players[id]["loc"] = str(state.get("loc", players[id].get("loc", "")))


@rpc("authority", "call_remote", "reliable")
func _rpc_snapshot(snap: Dictionary) -> void:
	if mode != "client":
		return
	players = snap


# =============================================================================
# Chat + shared event feed
# =============================================================================

func send_chat(text: String) -> void:
	var clean := sanitize_chat(text)
	if clean == "" or not is_online():
		return
	if mode == "host":
		_host_chat(my_id(), player_name, clean)
	else:
		_rpc_submit_chat.rpc_id(1, clean)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_submit_chat(text: String) -> void:
	if mode != "host":
		return
	var id := multiplayer.get_remote_sender_id()
	if not players.has(id):
		return
	var clean := sanitize_chat(text)
	if clean == "":
		return
	_host_chat(id, str(players[id].get("name", DEFAULT_NAME)), clean)


func _host_chat(id: int, from_name: String, text: String) -> void:
	# rpc() only reaches remote peers, so the host adds its own feed line here.
	_rpc_chat.rpc(id, from_name, text)
	_add_feed({"kind": "chat", "sender": from_name, "text": "%s: %s" % [from_name, text]})


@rpc("authority", "call_remote", "reliable")
func _rpc_chat(_id: int, from_name: String, text: String) -> void:
	_add_feed({"kind": "chat", "sender": from_name, "text": "%s: %s" % [from_name, text]})


## Reports a lake event. Offline it becomes a local feed line, online it is relayed by the host.
func broadcast_event(ev: Dictionary) -> void:
	var kind := str(ev.get("kind", ""))
	if kind == "":
		return
	if mode == "host":
		var copy := ev.duplicate(true)
		copy["name"] = player_name
		_broadcast_host_event(copy)
	elif mode == "client":
		_rpc_submit_event.rpc_id(1, ev)
	else:
		var local := ev.duplicate(true)
		local["name"] = player_name
		_add_feed({"kind": "event", "sender": "", "text": format_event(local)})


@rpc("any_peer", "call_remote", "reliable")
func _rpc_submit_event(ev: Dictionary) -> void:
	if mode != "host":
		return
	var id := multiplayer.get_remote_sender_id()
	if not players.has(id):
		return
	var copy := ev.duplicate(true)
	copy["name"] = str(players[id].get("name", DEFAULT_NAME))
	_broadcast_host_event(copy)


func _broadcast_host_event(ev: Dictionary) -> void:
	# rpc() only reaches remote peers; the host records the event locally.
	if not players.is_empty():
		_rpc_event.rpc(ev)
	_add_feed({"kind": "event", "sender": "", "text": format_event(ev)})


@rpc("authority", "call_remote", "reliable")
func _rpc_event(ev: Dictionary) -> void:
	_add_feed({"kind": "event", "sender": "", "text": format_event(ev)})


func format_event(ev: Dictionary) -> String:
	var who := str(ev.get("name", DEFAULT_NAME))
	match str(ev.get("kind", "")):
		"catch":
			var sid := str(ev.get("species", ""))
			var sp: Dictionary = GameData.SPECIES.get(sid, {})
			var sname: String = Loc.t(str(sp.get("name", sid)))
			return Loc.t("%s caught %s (%.1f kg)!") % [who, sname, float(ev.get("kg", 0.0))]
		"release":
			var sid2 := str(ev.get("species", ""))
			var sp2: Dictionary = GameData.SPECIES.get(sid2, {})
			var sname2: String = Loc.t(str(sp2.get("name", sid2)))
			return Loc.t("%s released %s (%.1f kg).") % [who, sname2, float(ev.get("kg", 0.0))]
		"joined":
			return Loc.t("%s joined the lake.") % who
		"left":
			return Loc.t("%s left the lake.") % who
	return ""


func add_system_line(text: String, kind: String = "system") -> void:
	_add_feed({"kind": kind, "sender": "", "text": text})


func _add_feed(entry: Dictionary) -> void:
	if str(entry.get("text", "")) == "":
		return
	feed.append(entry)
	if feed.size() > FEED_MAX:
		feed.pop_front()
	feed_added.emit(entry)


# =============================================================================
# Focused test helpers
# =============================================================================

func reset_feed_for_test() -> void:
	feed.clear()
