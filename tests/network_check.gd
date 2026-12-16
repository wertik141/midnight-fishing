extends SceneTree
## LAN multiplayer check.
## 1) Offline/singleplayer safety, input sanitising, host lifecycle, feed rules.
## 2) Deterministic failover paths (connection failure, cancel while connecting).
## 3) Real loopback session: the autoload NetManager hosts while a second
##    NetManager (on its own SceneMultiplayer) joins over 127.0.0.1 — roster,
##    state snapshots, chat, shared events, leave and host-closed fallback.
## Run: godot --headless --path . --script res://tests/network_check.gd

const LOOP_PORT := 7783


func _initialize() -> void:
	_run.call_deferred()


func _fail(msg: String) -> void:
	print("NETWORK CHECK FAIL: " + msg)
	quit(1)


## Pumps the custom client API and the tree until `cond` is true or time runs out.
func _wait_for(api: SceneMultiplayer, cond: Callable, timeout_sec: float = 4.0) -> bool:
	var t0 := Time.get_ticks_msec()
	var limit := int(timeout_sec * 1000.0)
	while Time.get_ticks_msec() - t0 < limit:
		if api != null:
			api.poll()
		if cond.call():
			return true
		await process_frame
	if api != null:
		api.poll()
	return cond.call()


func _count_lines(feed: Array, needle: String) -> int:
	var hits := 0
	for entry in feed:
		if entry is Dictionary and str((entry as Dictionary).get("text", "")).contains(needle):
			hits += 1
	return hits


func _run() -> void:
	var net: Node = root.get_node_or_null("NetManager")
	if net == null:
		_fail("NetManager autoload is missing")
		return
	if net.is_busy():
		net.disconnect_peer(true)

	# =====================================================================
	# 1. Offline defaults, sanitising, feed and host lifecycle
	# =====================================================================
	if net.mode != "offline" or net.is_online():
		_fail("expected offline mode at start")
		return
	if net.my_id() != 1:
		_fail("offline id must be 1")
		return
	if net.sanitize_name("  Bob\n") != "Bob":
		_fail("sanitize_name strip failed")
		return
	if net.sanitize_name("") != "Angler":
		_fail("sanitize_name default failed")
		return
	if net.sanitize_name("x".repeat(50)).length() != net.NAME_MAX_LEN:
		_fail("sanitize_name length cap failed")
		return
	if net.sanitize_chat(" hi\r\n ").length() != 2:
		_fail("sanitize_chat failed")
		return
	if net.sanitize_chat("y".repeat(500)).length() != net.CHAT_MAX_LEN:
		_fail("sanitize_chat length cap failed")
		return
	if net.clamp_port(80) != net.DEFAULT_PORT or net.clamp_port(70000) != net.DEFAULT_PORT or net.clamp_port(7777) != 7777:
		_fail("clamp_port failed")
		return

	# Offline: catches still feed the local corner feed, chat is ignored.
	net.reset_feed_for_test()
	net.set_local_state({"loc": "lighthouse", "rod": "bamboo", "pos": Vector3.ZERO, "phase": 1})
	net.broadcast_event({"kind": "catch", "species": "perch", "kg": 0.8})
	if net.feed.size() != 1 or not str(net.feed[0].get("text", "")).contains("0.8"):
		_fail("offline broadcast_event should add one local catch line")
		return
	net.send_chat("should be ignored offline")
	if net.feed.size() != 1:
		_fail("chat must be ignored offline")
		return

	# Host lifecycle.
	var port := 7781
	net.reset_feed_for_test()
	if not bool(net.host(port, "Tester")) or net.mode != "host" or not net.is_online():
		_fail("host() failed to open a room on port %d (err=%s)" % [port, net.last_error])
		return
	if net.player_count() != 1 or not net.players.has(net.my_id()):
		_fail("host roster should contain the local angler")
		return
	if str(net.players[1].get("name", "")) != "Tester":
		_fail("host roster name mismatch")
		return
	net.push_state_now()
	var st: Dictionary = net.players[net.my_id()].get("state", {})
	if str(st.get("loc", "")) != "lighthouse":
		_fail("host state snapshot not updated")
		return
	for i in range(net.FEED_MAX + 10):
		net.add_system_line("line %d" % i)
	if net.feed.size() != net.FEED_MAX:
		_fail("feed should be capped at FEED_MAX")
		return
	net.send_chat("   ")
	var before: int = net.feed.size()
	net.send_chat("hello lake")
	var expected_size: int = mini(before + 1, net.FEED_MAX)
	if net.feed.size() != expected_size or _count_lines(net.feed, "hello lake") != 1:
		_fail("host chat must be echoed exactly once (size=%d, hits=%d)" % [net.feed.size(), _count_lines(net.feed, "hello lake")])
		return
	net.disconnect_peer()
	if net.mode != "offline" or net.players.size() != 0:
		_fail("disconnect_peer did not reset the session")
		return

	# =====================================================================
	# 2. Failover paths
	# =====================================================================
	# Connection failure reported by ENet while joining.
	var failed_box := [""]
	var on_join_failed := func(reason: String) -> void:
		failed_box[0] = reason
	net.join_failed.connect(on_join_failed)
	if not bool(net.join("127.0.0.1", 7799, "Client")) or net.mode != "connecting":
		_fail("join() should enter connecting mode")
		return
	net._on_connection_failed()
	net.join_failed.disconnect(on_join_failed)
	if net.mode != "offline" or net.last_error != "connect_failed" or failed_box[0] != "connect_failed":
		_fail("connection failure should fall back to offline with connect_failed (mode=%s err=%s)" % [net.mode, net.last_error])
		return
	# Cancelling while still connecting.
	var ended_box := [""]
	var on_ended := func(reason: String) -> void:
		ended_box[0] = reason
	net.session_ended.connect(on_ended)
	if not bool(net.join("127.0.0.1", 7799, "Client")) or net.mode != "connecting":
		_fail("second join() should enter connecting mode")
		return
	net.disconnect_peer()
	net.session_ended.disconnect(on_ended)
	if net.mode != "offline" or ended_box[0] != "cancelled":
		_fail("cancel while connecting should end session with 'cancelled' (mode=%s reason=%s)" % [net.mode, ended_box[0]])
		return

	# =====================================================================
	# 3. Real loopback session (host = autoload, client = custom MultiplayerAPI)
	# =====================================================================
	net.last_error = ""
	net.reset_feed_for_test()
	if not bool(net.host(LOOP_PORT, "HostA")):
		_fail("loopback host() failed (err=%s)" % net.last_error)
		return
	var api := SceneMultiplayer.new()
	var croot := Node.new()
	croot.name = "NetClientRoot"
	# Register before the subtree enters the tree so nodes cache this API.
	set_multiplayer(api, ^"/root/NetClientRoot")
	root.add_child(croot)
	var cnet: Node = load("res://scripts/net_manager.gd").new()
	cnet.name = "NetManager"
	croot.add_child(cnet)
	if cnet.multiplayer != api:
		_fail("client NetManager did not pick up the custom MultiplayerAPI")
		net.disconnect_peer(true)
		return
	if not bool(cnet.join("127.0.0.1", LOOP_PORT, "Guest")):
		_fail("loopback join() failed (err=%s)" % cnet.last_error)
		net.disconnect_peer(true)
		return
	var connected: bool = await _wait_for(api, func() -> bool:
		return cnet.mode == "client" and net.players.size() == 2 and cnet.players.size() == 2)
	if not connected:
		_fail("client did not connect (c.mode=%s host_players=%d c_players=%d c.err=%s)" % [cnet.mode, net.players.size(), cnet.players.size(), cnet.last_error])
		cnet.disconnect_peer(true)
		net.disconnect_peer(true)
		croot.queue_free()
		return
	var cid: int = cnet.my_id()
	if cid == 1 or not net.players.has(cid) or not cnet.players.has(1):
		_fail("roster missing peer ids (cid=%d)" % cid)
		return
	if str(net.players[cid].get("name", "")) != "Guest" or str(cnet.players[cid].get("name", "")) != "Guest":
		_fail("client name was not registered on both sides")
		return
	if str(cnet.players[1].get("name", "")) != "HostA":
		_fail("host entry missing on client")
		return

	# --- State sync both ways (10 Hz pump called directly) -----------------
	cnet.set_local_state({"loc": "lighthouse", "rod": "carbon", "pos": Vector3(1.0, 0.0, -2.0), "yaw": 0.5, "phase": 2})
	cnet.push_state_now()
	net.set_local_state({"loc": "lighthouse", "rod": "storm", "pos": Vector3(-1.0, 0.0, -1.0), "yaw": 0.0, "phase": 2})
	net.push_state_now()
	var synced: bool = await _wait_for(api, func() -> bool:
		var hs = net.players.get(cid, {}).get("state", {})
		var cs = cnet.players.get(1, {}).get("state", {})
		return hs is Dictionary and str(hs.get("rod", "")) == "carbon" and cs is Dictionary and str(cs.get("rod", "")) == "storm")
	if not synced:
		_fail("state snapshots were not exchanged between host and client")
		return
	if str(net.players[cid].get("rod", "")) != "carbon" or str(cnet.players[1].get("loc", "")) != "lighthouse":
		_fail("roster rod/location mirror not updated from state")
		return

	# --- Chat: client -> host -> everyone, exactly once --------------------
	cnet.send_chat("tight lines")
	var chatted: bool = await _wait_for(api, func() -> bool:
		return _count_lines(net.feed, "Guest: tight lines") >= 1 and _count_lines(cnet.feed, "Guest: tight lines") >= 1)
	if not chatted:
		_fail("client chat was not relayed to host and client feed")
		return
	if _count_lines(net.feed, "Guest: tight lines") != 1 or _count_lines(cnet.feed, "Guest: tight lines") != 1:
		_fail("client chat was duplicated in a feed")
		return

	# --- Shared events: client catch, host release -------------------------
	cnet.broadcast_event({"kind": "catch", "species": "perch", "kg": 1.2})
	var ev_got: bool = await _wait_for(api, func() -> bool:
		return _count_lines(net.feed, "1.2") >= 1 and _count_lines(cnet.feed, "1.2") >= 1)
	if not ev_got or _count_lines(net.feed, "1.2") != 1 or _count_lines(cnet.feed, "1.2") != 1:
		_fail("client catch event must reach both feeds exactly once")
		return
	if _count_lines(net.feed, "Guest") < 2:
		_fail("event line should name the angler who caught the fish")
		return
	net.broadcast_event({"kind": "release", "species": "perch", "kg": 0.5})
	var ev2: bool = await _wait_for(api, func() -> bool:
		return _count_lines(net.feed, "0.5") >= 1 and _count_lines(cnet.feed, "0.5") >= 1)
	if not ev2 or _count_lines(cnet.feed, "HostA") != 1:
		_fail("host event must reach the client feed exactly once")
		return
	# The local angler's state is what the roster reports for them.
	net.set_local_state({"loc": "lighthouse", "rod": "storm", "pos": Vector3(-1.0, 0.0, -1.0), "yaw": 0.0, "phase": 2})
	cnet.set_local_state({"loc": "lighthouse", "rod": "carbon", "pos": Vector3(1.0, 0.0, -2.0), "yaw": 0.5, "phase": 2})

	# --- Client leaves: host drops the avatar and reports it ---------------
	cnet.disconnect_peer()
	var left_ok: bool = await _wait_for(api, func() -> bool:
		return net.players.size() == 1 and not net.players.has(cid) and _count_lines(net.feed, "Guest left the lake.") == 1)
	if not left_ok:
		_fail("host did not handle client disconnect cleanly (players=%d)" % net.players.size())
		return

	# --- Reconnect, then host closes: client returns to singleplayer -------
	var ended_client := [""]
	var on_client_ended := func(reason: String) -> void:
		ended_client[0] = reason
	cnet.session_ended.connect(on_client_ended)
	if not bool(cnet.join("127.0.0.1", LOOP_PORT, "Guest2")):
		_fail("rejoin failed")
		return
	var reconnected: bool = await _wait_for(api, func() -> bool:
		return cnet.mode == "client" and net.players.size() == 2)
	if not reconnected:
		_fail("client could not rejoin (c.mode=%s host_players=%d)" % [cnet.mode, net.players.size()])
		net.disconnect_peer(true)
		return
	cid = cnet.my_id()
	if str(net.players[cid].get("name", "")) != "Guest2":
		_fail("rejoined client name mismatch")
		return
	net.disconnect_peer()
	var host_closed_ok: bool = await _wait_for(api, func() -> bool:
		return cnet.mode == "offline" and ended_client[0] == "host_closed" and cnet.last_error == "host_closed")
	cnet.session_ended.disconnect(on_client_ended)
	if not host_closed_ok:
		_fail("client did not fall back to offline when host closed (mode=%s reason=%s err=%s)" % [cnet.mode, ended_client[0], cnet.last_error])
		cnet.disconnect_peer(true)
		croot.queue_free()
		return
	if cnet.players.size() != 0 or cnet.is_online():
		_fail("client roster not cleared after host closed")
		croot.queue_free()
		return
	croot.queue_free()
	await process_frame

	# =====================================================================
	# 4. Russian translations for every new LAN string
	# =====================================================================
	var prev_lang: String = Loc.lang
	Loc.set_language("ru")
	for key in [
		"NETWORK GAME (LAN)", "CONNECTION", "PLAYER NAME", "IP ADDRESS", "PORT", "Angler",
		"CREATE ROOM (HOST)", "JOIN", "DISCONNECT", "STATUS", "NOT CONNECTED", "SEND",
		"LAN CHAT & EVENTS", "OFFLINE", "CONNECTING…", "Message the lake…",
		"Your local IP: %s  ·  default port 7777  ·  For Radmin VPN use the host's Radmin IP.",
		"Host a room or join a friend over LAN or Radmin VPN. Up to %d anglers can fish the same lake.",
		"While connected, anglers in the room see each other's floats, rods and catches, and share the chat feed in the corner of the HUD. Disconnecting returns you to singleplayer.",
		"HOSTING  ·  PORT %d  ·  %d / %d ANGLERS", "CONNECTED  ·  %d / %d ANGLERS",
		"CONNECTING TO %s:%d…", "HOST  ·  PORT %d", "ONLINE  ·  %d / %d ANGLERS",
		"Could not open port %d. It may already be in use.", "Could not connect to the host. Check the IP address and port.",
		"The host closed the session. You are back in singleplayer.", "The room is full.",
		"Room created. Waiting for anglers on port %d…", "You left the network session. Singleplayer resumed.",
		"%s caught %s (%.1f kg)!", "%s released %s (%.1f kg).", "%s joined the lake.", "%s left the lake.",
		"Join a LAN room to chat with friends. Your catches are reported here.",
		"ENTER  —  open LAN chat (in a network session)     I  —  inventory",
	]:
		var tr: String = Loc.t(key)
		if tr == key or tr == "":
			Loc.set_language(prev_lang)
			_fail("missing Russian translation for: " + key)
			return
	Loc.set_language(prev_lang)

	# =====================================================================
	# 5. Leave stored connection config at defaults (no fake name/port leak)
	# =====================================================================
	net.disconnect_peer(true)
	net.player_name = net.DEFAULT_NAME
	net.last_ip = net.DEFAULT_IP
	net.last_port = net.DEFAULT_PORT
	net.last_error = ""
	net.call("_save_config")
	net.reset_feed_for_test()

	print("NETWORK CHECK OK")
	quit(0)
