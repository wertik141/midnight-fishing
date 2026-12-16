extends SceneTree
## Runtime smoke test: builds every rod rig, every location world, and every overlay tab.
## Run: Godot --headless --path . --script res://tests/smoke_check.gd


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	# --- Every rod builds a distinct rig without errors --------------------
	for rid in GameData.ROD_ORDER:
		main.rod.setup(rid, main.world)
		await process_frame
	# --- Every new location builds its world ------------------------------
	for lid in GameData.LOCATION_ORDER:
		main.world.apply_location(lid)
		await process_frame
	# --- Every shop tab, travel map and journal render ---------------------
	for tab in ["rods", "baits", "upgrades", "gear"]:
		main.hud.shop_tab = tab
		main.hud.open_overlay("shop")
		await process_frame
	main.hud.open_overlay("travel")
	await process_frame
	main.hud.open_overlay("journal")
	await process_frame
	main.hud.open_overlay("network")
	await process_frame
	_check_network_ui(main)
	main.hud.close_overlay()
	main.hud.open_overlay("pause")
	await process_frame
	main.hud.close_overlay()
	# --- Russian localisation rebuild -------------------------------------
	Loc.set_language("ru")
	main.hud.rebuild_for_language()
	await process_frame
	for tab in ["rods", "baits", "upgrades", "gear"]:
		main.hud.shop_tab = tab
		main.hud.open_overlay("shop")
		await process_frame
	main.hud.open_overlay("travel")
	await process_frame
	main.hud.open_overlay("journal")
	await process_frame
	main.hud.open_overlay("network")
	await process_frame
	_check_network_ui(main)
	main.hud.close_overlay()
	main.hud.open_overlay("pause")
	await process_frame
	main.hud.close_overlay()
	Loc.set_language("en")
	print("SMOKE CHECK OK")
	quit(0)


## Verifies the LAN overlay + corner chat feed exist and are localized.
func _check_network_ui(main) -> void:
	var net: Node = root.get_node("NetManager")
	var hud = main.hud
	if hud.net_status_label == null or not is_instance_valid(hud.net_status_label):
		push_error("network overlay status label missing")
		return
	if hud.net_status_label.text != Loc.t("NOT CONNECTED"):
		push_error("network status label not localized/refreshed: " + hud.net_status_label.text)
	if hud.net_host_btn == null or hud.net_host_btn.disabled or hud.net_join_btn == null or hud.net_join_btn.disabled:
		push_error("host/join buttons should be enabled while offline")
	if hud.net_leave_btn == null or not hud.net_leave_btn.disabled:
		push_error("disconnect button should be disabled while offline")
	if hud.net_port_edit == null or hud.net_port_edit.text != "7777":
		push_error("port field default mismatch")
	if hud.chat_panel == null or not is_instance_valid(hud.chat_panel):
		push_error("chat panel missing from HUD")
		return
	if not hud.chat_placeholder.visible or hud.chat_input_row.visible:
		push_error("offline chat panel should show the placeholder instead of the input row")
		return
	# One shared feed line must add exactly one label in the corner feed.
	var before: int = hud.chat_feed_box.get_child_count()
	net.add_system_line("smoke feed line")
	if hud.chat_feed_box.get_child_count() != mini(before + 1, 5):
		push_error("chat feed did not render the new line")
	net.reset_feed_for_test()
	hud._render_chat_feed()
