extends SceneTree
## Scene-level LAN integration check:
## the real main scene hosts a loopback room while a second NetManager (on its
## own SceneMultiplayer) joins. Verifies that the host leaves the menu, spawns
## a RemoteAngler for the guest, mirrors its synced state (position, visibility,
## rod), shows the guest's catch in the HUD feed, removes the avatar when the
## guest leaves and returns gracefully when the host disconnects.
## Run: godot --headless --path . --script res://tests/net_scene_check.gd

const PORT := 7791
var _api: SceneMultiplayer = null
var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _fail(msg: String) -> void:
	if _failed:
		return
	_failed = true
	print("NET SCENE CHECK FAIL: " + msg)


## Pumps the custom client API and waits in real time (headless frames spin fast).
func _pump(cond: Callable, timeout_sec: float = 5.0) -> bool:
	var t0 := Time.get_ticks_msec()
	var limit := int(timeout_sec * 1000.0)
	while Time.get_ticks_msec() - t0 < limit:
		if _api != null:
			_api.poll()
		if cond.call():
			return true
		await create_timer(0.02).timeout
	if _api != null:
		_api.poll()
	return cond.call()


func _guest_state(phase: int, loc: String, pos: Vector3, rod_id: String) -> Dictionary:
	return {
		"loc": loc, "rod": rod_id, "pos": pos, "yaw": 0.0, "phase": phase,
		"rx": 0.24, "ry": 0.27, "off": Vector3(0.0, -0.2, -0.4), "bend": 0.05,
		"roll": 0.0, "bend_z": 0.0, "reel": 0.0,
		"bobber_on": true, "bobber": pos + Vector3(0.0, 0.05, -6.0),
		"line_on": true, "line_end": pos + Vector3(0.0, 0.2, -6.0), "line_sag": 0.08,
	}


func _feed_has(hud, needle: String) -> bool:
	if hud.chat_feed_box == null or not is_instance_valid(hud.chat_feed_box):
		return false
	for ch in hud.chat_feed_box.get_children():
		if ch is Label and (ch as Label).text.contains(needle):
			return true
	return false


func _run() -> void:
	var net: Node = root.get_node("NetManager")
	if net.is_busy():
		net.disconnect_peer(true)

	# --- Boot the real game in the menu -------------------------------------
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	if main.phase != main.Phase.MENU:
		_fail("game should boot into the menu")
		await _cleanup(main, null, null)
		return

	# --- Host from the main scene -------------------------------------------
	net.reset_feed_for_test()
	if not bool(net.host(PORT, "HostA")):
		_fail("host() failed on port %d (err=%s)" % [PORT, net.last_error])
		await _cleanup(main, null, null)
		return
	var started: bool = await _pump(func() -> bool:
		return main.phase != main.Phase.MENU and not main.transition_busy)
	if not started:
		_fail("host did not leave the menu after starting a LAN room (phase=%d busy=%s)" % [main.phase, str(main.transition_busy)])
		await _cleanup(main, null, null)
		return
	if not net.is_online() or net.player_count() != 1:
		_fail("host session state wrong after entering the lake")
		await _cleanup(main, null, null)
		return
	if not main.hud.chat_input_row.visible:
		_fail("chat input row should be visible while hosting")
		await _cleanup(main, null, null)
		return
	var host_loc: String = main.current_location

	# --- Guest joins on a custom MultiplayerAPI ------------------------------
	var api := SceneMultiplayer.new()
	_api = api
	var croot := Node.new()
	croot.name = "NetClientRoot"
	set_multiplayer(api, ^"/root/NetClientRoot")
	root.add_child(croot)
	var cnet: Node = load("res://scripts/net_manager.gd").new()
	cnet.name = "NetManager"
	croot.add_child(cnet)
	if not bool(cnet.join("127.0.0.1", PORT, "Guest")):
		_fail("guest join() failed (err=%s)" % cnet.last_error)
		await _cleanup(main, cnet, croot)
		return
	var joined: bool = await _pump(func() -> bool:
		return cnet.mode == "client" and net.players.size() == 2 and main.remote_anglers.size() == 1)
	if not joined:
		_fail("guest did not appear as a remote avatar (c.mode=%s players=%d avatars=%d)" % [cnet.mode, net.players.size(), main.remote_anglers.size()])
		await _cleanup(main, cnet, croot)
		return
	var cid: int = cnet.my_id()
	var av = main.remote_anglers.get(cid, null)
	if av == null or not is_instance_valid(av) or not (av is RemoteAngler):
		_fail("remote avatar node missing")
		await _cleanup(main, cnet, croot)
		return
	if av.name_label == null or av.name_label.text != "Guest":
		_fail("remote avatar name tag wrong")
		await _cleanup(main, cnet, croot)
		return
	if av.rod == null or av.bobber == null:
		_fail("remote avatar rod/bobber not built")
		await _cleanup(main, cnet, croot)
		return

	# --- Synced state: visible in host's location, position and rod ---------
	var guest_pos := Vector3(6.5, 0.66, -21.0)
	cnet.set_local_state(_guest_state(4, host_loc, guest_pos, "carbon"))
	var shown: bool = await _pump(func() -> bool:
		var a = main.remote_anglers.get(cid, null)
		return a != null and is_instance_valid(a) and a.visible and a.position.distance_to(guest_pos) < 0.01 and a.rod_id == "carbon" and a.bobber.visible)
	if not shown:
		var a = main.remote_anglers.get(cid, null)
		_fail("remote avatar did not apply synced state (vis=%s rod=%s bobber=%s)" % [str(a.visible) if a != null and is_instance_valid(a) else "n/a", a.rod_id if a != null and is_instance_valid(a) else "n/a", str(a.bobber.visible) if a != null and is_instance_valid(a) else "n/a"])
		await _cleanup(main, cnet, croot)
		return
	if not av.rod.line_active:
		_fail("remote rod line should be active while the guest is fishing")
		await _cleanup(main, cnet, croot)
		return

	# Guest moves to another location: avatar hides, no line left behind.
	cnet.set_local_state(_guest_state(4, "dock" if host_loc != "dock" else "lighthouse", guest_pos, "carbon"))
	var hidden_ok: bool = await _pump(func() -> bool:
		var a = main.remote_anglers.get(cid, null)
		return a != null and is_instance_valid(a) and not a.visible and not a.rod.line_active)
	if not hidden_ok:
		_fail("remote avatar should hide when the guest is on another location")
		await _cleanup(main, cnet, croot)
		return

	# Guest idle (phase 0) also hides the avatar and switches the rod model.
	cnet.set_local_state(_guest_state(0, host_loc, guest_pos, "storm"))
	var swapped: bool = await _pump(func() -> bool:
		var a = main.remote_anglers.get(cid, null)
		return a != null and is_instance_valid(a) and a.rod_id == "storm" and not a.visible)
	if not swapped:
		_fail("remote avatar should follow rod changes and hide in the menu phase")
		await _cleanup(main, cnet, croot)
		return

	# --- Guest catch reaches the host's corner feed ------------------------
	cnet.broadcast_event({"kind": "catch", "species": "perch", "kg": 2.4})
	var fed: bool = await _pump(func() -> bool:
		return _feed_has(main.hud, "2.4") and _feed_has(main.hud, "Guest"))
	if not fed:
		_fail("guest catch event did not show up in the host HUD feed")
		await _cleanup(main, cnet, croot)
		return

	# --- Guest chat in the HUD feed -----------------------------------------
	cnet.send_chat("nice one")
	var chatted: bool = await _pump(func() -> bool:
		return _feed_has(main.hud, "Guest: nice one"))
	if not chatted:
		_fail("guest chat line did not show up in the host HUD feed")
		await _cleanup(main, cnet, croot)
		return

	# --- Guest leaves: avatar removed, host keeps playing -------------------
	cnet.disconnect_peer()
	var removed: bool = await _pump(func() -> bool:
		return net.players.size() == 1 and main.remote_anglers.is_empty())
	if not removed:
		_fail("remote avatar was not removed after the guest left (avatars=%d)" % main.remote_anglers.size())
		await _cleanup(main, cnet, croot)
		return
	if main.phase == main.Phase.MENU or not net.is_online():
		_fail("host should stay in the lake after the guest leaves")
		await _cleanup(main, cnet, croot)
		return

	# --- Host disconnects: back to singleplayer, no remote leftovers --------
	net.disconnect_peer()
	await process_frame
	await create_timer(0.1).timeout
	if net.mode != "offline" or main.remote_anglers.size() != 0:
		_fail("host did not return to offline singleplayer cleanly")
		await _cleanup(main, cnet, croot)
		return
	if main.phase == main.Phase.MENU:
		_fail("host should remain in the lake in singleplayer after disconnecting")
		await _cleanup(main, cnet, croot)
		return
	if main.hud.chat_input_row.visible or not main.hud.chat_placeholder.visible:
		_fail("chat panel should fall back to the offline placeholder after disconnecting")
		await _cleanup(main, cnet, croot)
		return

	await _cleanup(main, cnet, croot)
	if _failed:
		quit(1)
		return
	print("NET SCENE CHECK OK")
	quit(0)


func _cleanup(main, cnet, croot) -> void:
	var net: Node = root.get_node("NetManager")
	if cnet != null and is_instance_valid(cnet):
		if cnet.is_busy():
			cnet.disconnect_peer(true)
	if net.is_busy():
		net.disconnect_peer(true)
	if croot != null and is_instance_valid(croot):
		croot.queue_free()
	_api = null
	if main != null and is_instance_valid(main):
		main.queue_free()
	await process_frame
	await process_frame
	net.reset_feed_for_test()
	net.set_local_state({})
	net.player_name = net.DEFAULT_NAME
	net.last_ip = net.DEFAULT_IP
	net.last_port = net.DEFAULT_PORT
	net.last_error = ""
	net.call("_save_config")
