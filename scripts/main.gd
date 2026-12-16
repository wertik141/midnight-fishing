extends Node3D
## Midnight Fishing — game orchestrator.
## State machine for casting, waiting, striking, fighting, landing and showcasing fish.

enum Phase { MENU, IDLE, CHARGING, CASTING, WAITING, BITE, FIGHTING, LANDING, SHOWCASE }

# --- Core nodes --------------------------------------------------------------
var world: LakeWorld
var cam: Camera3D
var rod: RodRig
var audio: AudioManager
var hud: GameHUD
var fx_root: Node3D
var bobber: FishingBobber
var aim_marker: MeshInstance3D
var aim_mat: ShaderMaterial

# --- LAN multiplayer (visual side) --------------------------------------------
var remote_root: Node3D
## peer_id -> RemoteAngler for every other angler in the session.
var remote_anglers: Dictionary = {}
var last_line_end := Vector3.ZERO
var last_line_sag := 0.1

# --- Persistent state --------------------------------------------------------
var save: Dictionary = {}
var current_location := "pinewood"
var current_bait := "worm"
var current_rod := "bamboo"
var current_hour := 21.6
var phase: int = Phase.MENU

# --- Input / camera ----------------------------------------------------------
var aim_yaw := 0.0
var aim_pitch := -0.08
var lmb_was_down := false
var test_mode := false
var mouse_grace := 0.0
var overlay_open := false
var transition_busy := false
var menu_time := 0.0
var clock_sync_timer := 0.0
var settings_dirty := false
var settings_save_timer := 0.0

# --- Walking -----------------------------------------------------------------
const WALK_SPEED := 2.7
const RUN_SPEED := 4.6
const EYE_HEIGHT := 1.6
const WALK_START := Vector3(0.0, LakeWorld.DOCK_TOP, 5.0)
# Walkable rectangles on the dock, in world XZ (Rect2.x = X, Rect2.y = Z).
const DOCK_WALK_RECT := Rect2(-1.02, -1.02, 2.04, 11.12)
const DOCK_HEAD_RECT := Rect2(-2.45, -3.5, 4.9, 2.5)
const DOCK_OBSTACLES := [
	{"pos": Vector2(-0.98, 1.85), "radius": 0.3},   # bucket
	{"pos": Vector2(0.96, 1.8), "radius": 0.5},     # tackle crate
	{"pos": Vector2(-2.32, -3.38), "radius": 0.2},  # lantern post (left)
	{"pos": Vector2(2.32, -3.38), "radius": 0.2},   # lantern post (right)
]
var player_pos := WALK_START
var walk_vel := Vector3.ZERO
var walk_phase := 0.0
var walk_blend := 0.0

# --- Rod animation state -----------------------------------------------------
var rod_rx := 0.24
var rod_ry := 0.27
var rod_off := Vector3.ZERO
var rod_bend := 0.02
var rod_roll := 0.0
var rod_bend_z := 0.0
var reel_visual_speed := 0.0

# --- Casting state -----------------------------------------------------------
var cast_charge := 0.0
var cast_power := 0.0
var cast_elapsed := 0.0
var cast_duration := 0.92
var cast_start := Vector3.ZERO
var cast_target := Vector3.ZERO
var bobber_rest_phase := 0.0
var cast_lock_timer := 0.0

# --- Waiting state -----------------------------------------------------------
var wait_elapsed := 0.0
var wait_duration := 6.0
var nibble_times: Array = []
var nibble_index := 0
var nibble_active := false
var nibble_timer := 0.0
var nibble_dip := 0.0
var pending_fish: Dictionary = {}

# --- Bite state --------------------------------------------------------------
var bite_elapsed := 0.0
var bite_window := 1.5

# --- Fight state -------------------------------------------------------------
var fight: Dictionary = {}
var hooked_info: Dictionary = {}
var fight_marker_pos := Vector3.ZERO
var splash_tint := Color(0.72, 0.9, 1.0)

# --- Jump / landing state ----------------------------------------------------
var jump_actor: Node3D
var jump_anim: Dictionary = {}
var landing_fish: Node3D
var landing_elapsed := 0.0
var landing_duration := 1.02
var landing_from := Vector3.ZERO
var landing_to := Vector3.ZERO
var landing_arc := 2.4
var landing_scale := 0.8
var landing_basis := Basis.IDENTITY

# --- Catch state -------------------------------------------------------------
var pending_catch_info: Dictionary = {}
var pending_catch_meta: Dictionary = {}
var last_escape_kind := ""

# --- Rod definition ----------------------------------------------------------
var rod_def: Dictionary = {}


func _ready() -> void:
	randomize()
	save = SaveManager.load_save()
	Loc.set_language(str(save["settings"].get("language", "en")))
	current_bait = str(save["bait"])
	current_rod = str(save["rod"])
	current_location = str(save["location"])
	current_hour = float(GameData.LOCATIONS[current_location]["start_hour"])
	rod_def = GameData.RODS[current_rod]
	_ensure_valid_bait()
	_build_world_nodes()
	apply_graphics_quality(_saved_graphic_quality())
	_setup_audio_and_hud()
	_enter_menu_pose()
	NetManager.players_changed.connect(_on_net_players_changed)
	NetManager.session_started.connect(_on_net_session_started)
	NetManager.session_ended.connect(_on_net_session_ended)
	# Optional developer automation (does nothing in normal play).
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--autotest") and ResourceLoader.exists("res://tests/autotest.gd"):
			var harness = load("res://tests/autotest.gd").new()
			add_child(harness)
			harness.call("run", self, a)
			break
		elif a == "--fightsim" and ResourceLoader.exists("res://tests/fight_sim.gd"):
			var sim = load("res://tests/fight_sim.gd").new()
			add_child(sim)
			sim.call("run", self)
			break
		elif a == "--featuretest" and ResourceLoader.exists("res://tests/feature_test.gd"):
			var ftest = load("res://tests/feature_test.gd").new()
			add_child(ftest)
			ftest.call("run", self)
			break


func _exit_tree() -> void:
	if NetManager != null and NetManager.is_busy():
		NetManager.disconnect_peer(true)


func _ensure_valid_bait() -> void:
	var bd: Dictionary = GameData.BAITS.get(current_bait, {})
	if bd.is_empty() or (not bool(bd.get("infinite", false)) and int(save["baits"].get(current_bait, 0)) <= 0):
		current_bait = "worm"
		save["bait"] = "worm"


func _build_world_nodes() -> void:
	world = LakeWorld.new()
	world.name = "LakeWorld"
	world.graphic_quality = _saved_graphic_quality()
	add_child(world)
	world.apply_location(current_location)

	cam = Camera3D.new()
	cam.name = "PlayerCamera"
	cam.fov = 65.0
	cam.near = 0.045
	cam.far = 480.0
	add_child(cam)
	cam.current = true

	fx_root = Node3D.new()
	fx_root.name = "WorldFX"
	add_child(fx_root)

	remote_root = Node3D.new()
	remote_root.name = "RemoteAnglers"
	add_child(remote_root)

	aim_mat = ShaderMaterial.new()
	aim_mat.shader = preload("res://shaders/ripple.gdshader")
	aim_mat.set_shader_parameter("progress", 0.55)
	aim_mat.set_shader_parameter("thickness", 0.15)
	aim_mat.set_shader_parameter("tint", Color(0.47, 0.84, 0.95, 0.5))
	aim_marker = MeshInstance3D.new()
	aim_marker.name = "AimRing"
	var apm := PlaneMesh.new()
	apm.size = Vector2(1, 1)
	aim_marker.mesh = apm
	aim_marker.material_override = aim_mat
	aim_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	aim_marker.visible = false
	fx_root.add_child(aim_marker)

	bobber = FishingBobber.new()
	bobber.name = "Bobber"
	fx_root.add_child(bobber)
	bobber.setup(_lantern_color())
	bobber.scale = Vector3.ONE * 1.3
	bobber.visible = false

	rod = RodRig.new()
	rod.name = "RodRig"
	cam.add_child(rod)
	rod.setup(current_rod, world)
	rod.visible = false
	splash_tint = (world.palette["moon_color"] as Color).lerp(Color(0.65, 0.88, 1.0), 0.45)
	_update_aim_tint()
	_apply_lantern_visuals()


func _setup_audio_and_hud() -> void:
	audio = AudioManager.new()
	audio.name = "Audio"
	add_child(audio)
	audio.apply_settings(save["settings"])

	hud = GameHUD.new()
	hud.name = "HUD"
	add_child(hud)
	hud.setup(self)
	hud.overlay_state_changed.connect(_on_overlay_state_changed)
	hud.refresh_all(save)


func _lantern_color() -> Color:
	return world.palette.get("lantern_color", Color("FFB766"))


func _apply_lantern_visuals() -> void:
	if world != null:
		world.set_lantern_boost(GameData.upgrade_lantern_mult(save))


func _update_aim_tint() -> void:
	var accent: Color = world.palette.get("accent", Color("78D7F2"))
	if aim_mat != null:
		aim_mat.set_shader_parameter("tint", Color(accent.r, accent.g, accent.b, 0.65))


# =============================================================================
# Menu / flow
# =============================================================================

func _enter_menu_pose() -> void:
	phase = Phase.MENU
	overlay_open = false
	transition_busy = false
	_abort_line_state(false)
	if rod != null:
		rod.visible = false
	if aim_marker != null:
		aim_marker.visible = false
	if hud != null:
		if hud.catch_layer_visible:
			hud.hide_catch()
		if hud.current_overlay != "":
			hud.close_overlay()
		hud.show_menu(SaveManager.has_save())
	if audio != null:
		audio.play_music("menu")
		audio.play_ambience(current_location)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	menu_time = 0.0
	_reset_player()
	_update_menu_camera(0.0)


func start_from_menu() -> void:
	if transition_busy:
		return
	if phase != Phase.MENU:
		return
	transition_busy = true
	if hud.current_overlay != "":
		hud.close_overlay()
	await hud.fade_to(1.0, 0.3)
	hud.hide_menu()
	_abort_line_state(false)
	phase = Phase.IDLE
	_reset_player()
	aim_yaw = 0.0
	aim_pitch = -0.08
	_ensure_valid_bait()
	rod.setup(current_rod, world)
	rod.visible = true
	rod.set_line_active(false)
	_reset_rod_smoothing()
	cast_lock_timer = 0.25
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	mouse_grace = 0.5
	lmb_was_down = false
	audio.play_music("play")
	audio.play_ambience(current_location)
	hud.refresh_all(save)
	hud.set_prompt("idle")
	transition_busy = false
	await hud.fade_to(0.0, 0.5)
	save["seen_intro"] = true
	SaveManager.write_save(save)
	if int(save["stats"]["catches"]) == 0:
		hud.show_toast(Loc.t("Welcome to Lake Nocturne"), Loc.t("Hold LMB to charge a cast, release to cast, and click LMB when the float plunges."), "info", "moon", 6.5)
		hud.show_toast(Loc.t("Watch the glowing float"), Loc.t("Aim with the mouse · [WASD] walks the dock · [Q] cycles bait · [TAB] opens your journal."), "info", "sparkle", 6.0)
	else:
		hud.show_toast(Loc.t("Back on the dock"), Loc.t("The lake kept your seat warm."), "info", "moon", 3.6)


func return_to_menu() -> void:
	if transition_busy:
		return
	transition_busy = true
	if hud.catch_layer_visible:
		pending_catch_info.clear()
		pending_catch_meta.clear()
		hud.hide_catch()
	if hud.current_overlay != "":
		hud.close_overlay()
	await hud.fade_to(1.0, 0.3)
	SaveManager.write_save(save)
	phase = Phase.MENU
	_abort_line_state(false)
	transition_busy = false
	_enter_menu_pose()
	hud.show_menu(true)
	await hud.fade_to(0.0, 0.45)


func quit_game() -> void:
	SaveManager.write_save(save)
	get_tree().quit()


func reset_progress() -> void:
	if transition_busy:
		return
	transition_busy = true
	_click_overlay_if_needed()
	if hud.current_overlay != "":
		hud.close_overlay()
	await hud.fade_to(1.0, 0.3)
	SaveManager.erase_save()
	save = GameData.new_save()
	current_bait = "worm"
	current_rod = "bamboo"
	current_location = "pinewood"
	current_hour = float(GameData.LOCATIONS[current_location]["start_hour"])
	rod_def = GameData.RODS[current_rod]
	audio.apply_settings(save["settings"])
	world.apply_location(current_location)
	_after_world_rebuild()
	_enter_menu_pose()
	transition_busy = false
	hud.show_menu(false)
	await hud.fade_to(0.0, 0.45)
	hud.show_toast(Loc.t("A clean slate"), Loc.t("A fresh night, a fresh journal and 45 coins in your pocket."), "info", "moon", 5.0)


func _click_overlay_if_needed() -> void:
	pass


func travel_to(loc_id: String) -> void:
	if transition_busy or not GameData.LOCATIONS.has(loc_id):
		return
	var from_menu := phase == Phase.MENU
	if loc_id == current_location:
		if hud.current_overlay != "":
			hud.close_overlay()
		return
	transition_busy = true
	if hud.current_overlay != "":
		hud.close_overlay()
	await hud.fade_to(1.0, 0.3)
	current_location = loc_id
	save["location"] = loc_id
	save["bait"] = current_bait
	SaveManager.write_save(save)
	world.apply_location(loc_id)
	current_hour = float(GameData.LOCATIONS[loc_id]["start_hour"])
	_after_world_rebuild()
	_abort_line_state(false)
	_reset_player()
	aim_yaw = 0.0
	aim_pitch = -0.08
	phase = Phase.MENU if from_menu else Phase.IDLE
	_enter_menu_pose_or_game(from_menu)
	transition_busy = false
	await hud.fade_to(0.0, 0.55)
	var loc: Dictionary = GameData.LOCATIONS[loc_id]
	hud.show_toast(Loc.t("Welcome to %s") % Loc.t(loc["name"]), Loc.t(loc["tagline"]), "info", "map", 4.8)


func _enter_menu_pose_or_game(from_menu: bool) -> void:
	if from_menu:
		phase = Phase.MENU
		overlay_open = false
		rod.visible = false
		aim_marker.visible = false
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		hud.show_menu(true)
		hud.refresh_all(save)
		audio.play_music("menu")
		audio.play_ambience(current_location)
		menu_time = 0.0
		_update_menu_camera(0.0)
	else:
		rod.setup(current_rod, world)
		rod.visible = true
		rod.set_line_active(false)
		_reset_rod_smoothing()
		_reset_player()
		aim_yaw = 0.0
		aim_pitch = -0.08
		phase = Phase.IDLE
		overlay_open = false
		cast_lock_timer = 0.25
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
		mouse_grace = 0.5
		lmb_was_down = false
		audio.play_music("play")
		audio.play_ambience(current_location)
		hud.refresh_all(save)
		hud.set_prompt("idle")


func _after_world_rebuild() -> void:
	# The world node was cleared, so the rod's line objects must be rebuilt.
	_apply_lantern_visuals()
	splash_tint = (world.palette["moon_color"] as Color).lerp(Color(0.65, 0.88, 1.0), 0.45)
	bobber.setup(_lantern_color())
	bobber.scale = Vector3.ONE * 1.3
	_update_aim_tint()
	rod.setup(current_rod, world)
	rod.visible = false
	rod.set_line_active(false)
	_clear_jump_actor()
	_clear_landing_fish()
	bobber.visible = false
	aim_marker.visible = false


func _on_overlay_state_changed(open: bool) -> void:
	overlay_open = open
	if open:
		if hud != null:
			hud.release_chat_focus()
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		if aim_marker != null:
			aim_marker.visible = false
		if audio != null:
			audio.play("ui", -10.0, 1.0, 0.03)
	else:
		if not transition_busy and phase != Phase.MENU and phase != Phase.SHOWCASE:
			if phase == Phase.CHARGING:
				phase = Phase.IDLE
				cast_charge = 0.0
				hud.set_prompt("idle")
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
			mouse_grace = 0.35
			lmb_was_down = false


# =============================================================================
# Input
# =============================================================================

func _input(event: InputEvent) -> void:
	if test_mode:
		return
	# While a text field (LAN chat, player name, IP, port) is focused, every key
	# belongs to that field — so Cyrillic and Latin typing work on any layout and
	# gameplay hotkeys never fire while typing.
	if _text_field_focused():
		if event is InputEventKey:
			var ck := event as InputEventKey
			if ck.pressed and not ck.echo and (ck.keycode == KEY_ESCAPE or ck.physical_keycode == KEY_ESCAPE):
				var fo := get_viewport().gui_get_focus_owner()
				if fo != null:
					fo.release_focus()
		return
	if event is InputEventMouseMotion:
		if phase == Phase.MENU or overlay_open or transition_busy or phase == Phase.SHOWCASE:
			return
		if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
			return
		if phase in [Phase.IDLE, Phase.CHARGING, Phase.WAITING, Phase.BITE] and mouse_grace <= 0.0:
			var mm := event as InputEventMouseMotion
			# Ignore the huge synthetic jump some systems send when the cursor is recaptured.
			if absf(mm.relative.x) > 450.0 or absf(mm.relative.y) > 450.0:
				return
			var sens: float = lerpf(0.00085, 0.0024, float(save["settings"]["sensitivity"]))
			aim_yaw = wrapf(aim_yaw - mm.relative.x * sens, -PI, PI)
			aim_pitch = clampf(aim_pitch - mm.relative.y * sens, -0.55, 0.34)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and not overlay_open and not transition_busy and phase == Phase.IDLE:
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				# Quick switching only ever cycles through items the player actually owns.
				var step: int = -1 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1
				if mb.shift_pressed:
					_cycle_rod(step)
				else:
					_cycle_bait(step)
	elif event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo:
			# Physical keycodes keep shortcuts working on non-Latin keyboard layouts.
			var code: int = ke.physical_keycode if ke.physical_keycode != 0 else ke.keycode
			_handle_key(code)


func _text_field_focused() -> bool:
	var fo := get_viewport().gui_get_focus_owner()
	return fo != null and (fo is LineEdit or fo is TextEdit)


func enter_chat_mode() -> void:
	if phase == Phase.MENU or overlay_open or transition_busy:
		return
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func leave_chat_mode() -> void:
	if transition_busy or overlay_open or phase == Phase.MENU or phase == Phase.SHOWCASE:
		return
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	mouse_grace = 0.4
	lmb_was_down = false


func _handle_key(keycode: int) -> void:
	if transition_busy:
		return
	match keycode:
		KEY_ESCAPE:
			if phase == Phase.SHOWCASE:
				return
			if overlay_open:
				hud.close_overlay()
			elif phase != Phase.MENU:
				hud.open_overlay("pause")
		KEY_TAB:
			if phase == Phase.SHOWCASE:
				return
			if overlay_open and hud.current_overlay == "journal":
				hud.close_overlay()
			elif _shortcuts_allowed():
				hud.open_overlay("journal")
		KEY_B:
			if phase == Phase.SHOWCASE:
				return
			if overlay_open and hud.current_overlay == "shop":
				hud.close_overlay()
			elif _shortcuts_allowed():
				hud.open_overlay("shop")
		KEY_M:
			if phase == Phase.SHOWCASE:
				return
			if overlay_open and hud.current_overlay == "travel":
				hud.close_overlay()
			elif _shortcuts_allowed():
				hud.open_overlay("travel")
		KEY_I:
			if phase == Phase.SHOWCASE:
				return
			if overlay_open and hud.current_overlay == "inventory":
				hud.close_overlay()
			elif _shortcuts_allowed():
				hud.open_overlay("inventory")
		KEY_Q:
			if not overlay_open and phase == Phase.IDLE:
				_cycle_bait(1)
		KEY_R:
			if not overlay_open and phase == Phase.IDLE:
				_cycle_rod(1)
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0:
			if not overlay_open and phase == Phase.IDLE:
				# Keys 1-9 select slots 0-8, key 0 selects slot 9; the rest of the tackle box cycles with [Q].
				var idx: int = (9 if keycode == KEY_0 else keycode - KEY_1)
				if idx >= 0 and idx < GameData.BAIT_ORDER.size():
					_select_bait(GameData.BAIT_ORDER[idx])
		KEY_SPACE:
			if phase == Phase.BITE and not overlay_open:
				_strike()
		KEY_ENTER, KEY_KP_ENTER:
			if phase == Phase.SHOWCASE and hud.catch_layer_visible:
				hud._click()
				resolve_catch(true)
			elif not overlay_open and phase == Phase.IDLE and NetManager.is_online():
				hud.focus_chat()
		KEY_BACKSPACE:
			if phase == Phase.SHOWCASE and hud.catch_layer_visible:
				hud._click()
				resolve_catch(false)
		KEY_F11:
			toggle_fullscreen()


func _shortcuts_allowed() -> bool:
	if transition_busy or phase == Phase.SHOWCASE:
		return false
	# Only open management panels when no cast is mid-flight, on a bite, or during a fight.
	if phase in [Phase.CHARGING, Phase.CASTING, Phase.BITE, Phase.FIGHTING, Phase.LANDING]:
		return false
	if overlay_open and hud.current_overlay in ["journal", "shop", "travel", "settings", "pause", "inventory", "network"]:
		return true
	return not overlay_open


func toggle_fullscreen() -> void:
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(Vector2i(1600, 900))
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


func set_setting(key: String, value: float) -> void:
	if not save["settings"].has(key):
		return
	save["settings"][key] = clampf(value, 0.0, 1.0)
	audio.apply_settings(save["settings"])
	settings_dirty = true
	settings_save_timer = 0.35


func _saved_graphic_quality() -> String:
	var q := str(save.get("settings", {}).get("quality", "high"))
	return q if q in GameData.GRAPHIC_QUALITY_ORDER else "high"


## Applies the visual preset to the world and the 3D render scale (UI stays native).
func apply_graphics_quality(qid: String) -> void:
	var q := qid if qid in GameData.GRAPHIC_QUALITY_ORDER else "high"
	if world != null:
		world.set_graphic_quality(q)
	var vp := get_viewport()
	if vp != null:
		vp.scaling_3d_scale = 0.8 if q == "low" else 1.0


func set_graphics_quality(qid: String) -> void:
	if not (qid in GameData.GRAPHIC_QUALITY_ORDER):
		return
	save["settings"]["quality"] = qid
	apply_graphics_quality(qid)
	SaveManager.write_save(save)


func set_language(code: String) -> void:
	if not (code in Loc.LANGS):
		return
	if str(save["settings"].get("language", "")) == code and Loc.lang == code:
		return
	save["settings"]["language"] = code
	Loc.set_language(code)
	SaveManager.write_save(save)
	if hud != null:
		hud.rebuild_for_language()


# =============================================================================
# Walking
# =============================================================================

func _reset_player() -> void:
	player_pos = WALK_START
	walk_vel = Vector3.ZERO
	walk_phase = 0.0
	walk_blend = 0.0


func _clamp_to_rect(p: Vector3, r: Rect2) -> Vector3:
	return Vector3(clampf(p.x, r.position.x, r.end.x), p.y, clampf(p.z, r.position.y, r.end.y))


func _constrain_to_dock(p: Vector3) -> Vector3:
	var flat := Vector2(p.x, p.z)
	if not (DOCK_WALK_RECT.has_point(flat) or DOCK_HEAD_RECT.has_point(flat)):
		p = _nearest_dock_rect_point(p)
	for ob in DOCK_OBSTACLES:
		var c: Vector2 = ob["pos"]
		var rad: float = float(ob["radius"])
		var d := Vector2(p.x - c.x, p.z - c.y)
		if d.length() < rad:
			if d.length() < 0.0001:
				d = Vector2(0.0, 1.0)
			d = d.normalized() * rad
			p.x = c.x + d.x
			p.z = c.y + d.y
	# Obstacle push-out must never leave the planks.
	flat = Vector2(p.x, p.z)
	if DOCK_WALK_RECT.has_point(flat) or DOCK_HEAD_RECT.has_point(flat):
		return p
	return _nearest_dock_rect_point(p)


func _nearest_dock_rect_point(p: Vector3) -> Vector3:
	var cw := _clamp_to_rect(p, DOCK_WALK_RECT)
	var ch := _clamp_to_rect(p, DOCK_HEAD_RECT)
	var dw: float = Vector2(cw.x - p.x, cw.z - p.z).length_squared()
	var dh: float = Vector2(ch.x - p.x, ch.z - p.z).length_squared()
	return cw if dw <= dh else ch


func _update_walking(delta: float) -> void:
	var allow_walk: bool = phase == Phase.IDLE and not overlay_open and not transition_busy
	var desired := Vector3.ZERO
	if allow_walk and not test_mode:
		var fwd_in := 0.0
		var side_in := 0.0
		if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
			fwd_in += 1.0
		if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
			fwd_in -= 1.0
		if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
			side_in += 1.0
		if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
			side_in -= 1.0
		if fwd_in != 0.0 or side_in != 0.0:
			var fwd := Vector3(-sin(aim_yaw), 0.0, -cos(aim_yaw))
			var right := Vector3(cos(aim_yaw), 0.0, -sin(aim_yaw))
			var dir := fwd * fwd_in + right * side_in
			if dir.length_squared() > 1.0:
				dir = dir.normalized()
			var running: bool = Input.is_physical_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_SHIFT)
			desired = dir * (RUN_SPEED if running else WALK_SPEED)
	walk_vel = walk_vel.lerp(desired, 1.0 - exp(-delta * 12.0))
	if walk_vel.length() < 0.02:
		walk_vel = Vector3.ZERO
	if walk_vel.length() > 0.0:
		player_pos = _constrain_to_dock(player_pos + walk_vel * delta)
	var speed_ratio: float = walk_vel.length() / WALK_SPEED
	if speed_ratio > 0.05 and allow_walk:
		walk_blend = lerpf(walk_blend, clampf(speed_ratio, 0.0, 1.5), 1.0 - exp(-delta * 9.0))
		walk_phase += delta * (5.6 + 2.4 * minf(speed_ratio, 1.4))
	else:
		walk_blend = lerpf(walk_blend, 0.0, 1.0 - exp(-delta * 9.0))
		if walk_blend < 0.01:
			walk_blend = 0.0


func _facing_lake() -> bool:
	var fwd := Vector3(-sin(aim_yaw), 0.0, -cos(aim_yaw))
	var to_lake := Vector3(LakeWorld.LAKE_CENTER.x - player_pos.x, 0.0, LakeWorld.LAKE_CENTER.y - player_pos.z)
	if to_lake.length_squared() < 0.0001:
		return true
	return fwd.dot(to_lake.normalized()) > 0.12


# =============================================================================
# Bait selection
# =============================================================================

func _bait_available(bid: String) -> bool:
	var bd: Dictionary = GameData.BAITS[bid]
	return bool(bd["infinite"]) or int(save["baits"].get(bid, 0)) > 0


func _first_available_bait() -> String:
	for bid in GameData.BAIT_ORDER:
		if _bait_available(bid):
			return bid
	return ""


func _select_bait(bid: String) -> bool:
	if not GameData.BAITS.has(bid):
		return false
	if not _bait_available(bid):
		var bd0: Dictionary = GameData.BAITS[bid]
		hud.show_toast(Loc.t("Out of %s") % Loc.t(bd0["name"]), Loc.t("Pick another bait in your inventory ([I]) or restock in the Tackle Shop ([B])."), "error", "fish", 3.8)
		audio.play("fail", -6.0, 1.0, 0.02)
		return false
	if bid == current_bait:
		return true
	current_bait = bid
	save["bait"] = bid
	hud.set_quickbar(save)
	hud.show_toast(Loc.t("Switched to %s.") % Loc.t(GameData.BAITS[bid]["name"]), "", "info", "fish", 1.5)
	audio.play("ui", -2.0, 1.08, 0.04)
	SaveManager.write_save(save)
	return true


func _cycle_bait(step: int = 1) -> void:
	var order: Array = InventoryModel.owned_baits(save)
	if order.is_empty():
		return
	step = 1 if step >= 0 else -1
	var start := order.find(current_bait)
	if start < 0:
		start = 0
	var next_bid: String = order[(start + step + order.size()) % order.size()]
	if next_bid != current_bait:
		_select_bait(next_bid)


func _cycle_rod(step: int = 1) -> void:
	var order: Array = InventoryModel.owned_rods(save)
	if order.size() <= 1:
		hud.show_toast(Loc.t("You have no other rods yet. Visit the Tackle Shop ([B])."), "", "info", "rod", 2.4)
		return
	step = 1 if step >= 0 else -1
	var start := order.find(current_rod)
	if start < 0:
		start = 0
	var next_rid: String = order[(start + step + order.size()) % order.size()]
	if next_rid != current_rod:
		equip_rod(next_rid, "", true)


## Called whenever the player returns to idle after a cast: warns if the chosen bait ran out.
func _notify_if_bait_depleted() -> void:
	var bd: Dictionary = GameData.BAITS.get(current_bait, {})
	if bd.is_empty() or bool(bd.get("infinite", false)) or int(save["baits"].get(current_bait, 0)) > 0:
		return
	var spent_name: String = Loc.t(bd["name"])
	var fallback: String = _first_available_bait()
	if fallback != "":
		var fb_name: String = Loc.t(GameData.BAITS[fallback]["name"])
		current_bait = fallback
		save["bait"] = fallback
		hud.set_quickbar(save)
		hud.show_toast(Loc.t("Out of %s") % spent_name, Loc.t("The last %s is gone. Switched to %s — pick another bait in your inventory ([I]).") % [spent_name, fb_name], "error", "fish", 5.0)
	else:
		hud.show_toast(Loc.t("Out of %s") % spent_name, Loc.t("Pick another bait in your inventory ([I]) or restock in the Tackle Shop ([B])."), "error", "fish", 5.0)
	SaveManager.write_save(save)


# =============================================================================
# Casting flow
# =============================================================================

func _landing_point(power: float) -> Vector3:
	var dist: float = GameData.spawn_from_power(clampf(power, 0.0, 1.0), current_rod) * GameData.upgrade_cast_mult(save)
	var fwd := Vector3(-sin(aim_yaw), 0.0, -cos(aim_yaw))
	var target := Vector3(player_pos.x, 0.0, player_pos.z) + fwd * dist
	# Keep the float inside the lake and away from the shoreline.
	var rel := Vector2(target.x - LakeWorld.LAKE_CENTER.x, target.z - LakeWorld.LAKE_CENTER.y)
	var a := atan2(rel.y, rel.x)
	var max_r: float = world.shore_radius(a) - 2.6
	if rel.length() > max_r and rel.length() > 0.01:
		rel = rel.normalized() * max_r
		target.x = LakeWorld.LAKE_CENTER.x + rel.x
		target.z = LakeWorld.LAKE_CENTER.y + rel.y
	target.y = 0.0
	return target


func _try_begin_charge() -> void:
	if not _bait_available(current_bait):
		# Auto-fallback so the player is never stuck without a castable bait.
		var spent_name: String = Loc.t(GameData.BAITS[current_bait]["name"])
		var fallback: String = _first_available_bait()
		if fallback != "":
			var fb_name: String = Loc.t(GameData.BAITS[fallback]["name"])
			current_bait = fallback
			save["bait"] = fallback
			hud.set_quickbar(save)
			SaveManager.write_save(save)
			hud.show_toast(Loc.t("Out of %s") % spent_name, Loc.t("The last %s is gone. Switched to %s — pick another bait in your inventory ([I]).") % [spent_name, fb_name], "error", "fish", 5.0)
		else:
			hud.show_toast(Loc.t("Out of %s") % spent_name, Loc.t("Pick another bait in your inventory ([I]) or restock in the Tackle Shop ([B])."), "error", "fish", 5.0)
		return
	if not _facing_lake():
		hud.show_toast(Loc.t("Face the lake to cast"), Loc.t("Turn toward the water, then hold LMB."), "info", "fish", 2.2)
		audio.play("fail", -10.0, 1.1, 0.03)
		return
	phase = Phase.CHARGING
	cast_charge = 0.0
	cast_lock_timer = 0.0
	audio.play("ui", -8.0, 0.85, 0.03)
	hud.set_prompt("charging", {"power": 0.0})


func _begin_cast() -> void:
	cast_power = clampf(cast_charge, 0.0, 1.0)
	cast_target = _landing_point(cast_power)
	cast_start = rod.tip_world()
	cast_elapsed = 0.0
	cast_duration = 0.92
	pending_fish = GameData.roll_fish(current_bait, current_location, str(world.palette.get("weather_key", "")), current_rod, GameData.total_rarity_luck(save))
	# Consume one unit of bait.
	var bd: Dictionary = GameData.BAITS[current_bait]
	if not bool(bd["infinite"]):
		save["baits"][current_bait] = maxi(0, int(save["baits"].get(current_bait, 0)) - 1)
		hud.set_quickbar(save)
	save["stats"]["casts"] = int(save["stats"]["casts"]) + 1
	bobber_rest_phase = randf() * TAU
	aim_marker.visible = false
	phase = Phase.CASTING
	audio.play("cast", 0.0, 1.0, 0.05)
	hud.set_prompt("casting")
	# Forge the cast pose immediately so the animation snaps back cleanly.
	rod_rx = 0.68
	rod_ry = 0.27
	rod_off = Vector3(0, -0.01, 0.06)
	rod_bend = 0.04
	rod_bend_z = 0.0


func _land_cast() -> void:
	var wx: float = world.wave_height(cast_target.x, cast_target.z)
	world.spawn_splash(cast_target, 0.72, splash_tint)
	audio.play("splash", -3.0, 1.0, 0.07)
	# Set up the wait with a few teasing nibbles before the real bite.
	var base: float = randf_range(4.2, 8.4)
	if current_location == "mistcove":
		base += 0.5
	elif current_location == "emberpier":
		base -= 0.4
	else:
		base += float(GameData.LOCATIONS.get(current_location, {}).get("wait_tweak", 0.0))
	match current_bait:
		"spinner":
			base -= 0.5
		"minnow":
			base -= 0.3
		"glowbug":
			base += 0.35
		"cricket", "fly", "feather":
			base -= 0.35
		"pearl", "coral", "star":
			base += 0.3
		"void":
			base += 0.6
	# Lantern upgrades draw fish in faster.
	base *= GameData.upgrade_wait_mult(save)
	wait_duration = clampf(base, 3.0, 11.5)
	wait_elapsed = 0.0
	nibble_times.clear()
	var count := randi_range(1, 3)
	for i in range(count):
		var nt: float = randf_range(wait_duration * 0.32, wait_duration * 0.88)
		if nt < wait_duration - 0.4:
			nibble_times.append(nt)
	nibble_times.sort()
	nibble_index = 0
	nibble_active = false
	nibble_timer = 0.0
	nibble_dip = 0.0
	phase = Phase.WAITING
	cast_charge = 0.0
	cast_lock_timer = 0.0
	hud.set_prompt("waiting")


func _begin_bite() -> void:
	phase = Phase.BITE
	bite_elapsed = 0.0
	bite_window = 1.5
	nibble_active = false
	nibble_dip = 0.0
	audio.play("bite", 0.0, 1.0, 0.03)
	world.spawn_ripple(cast_target, 0.8, 1.3, Color(splash_tint.r, splash_tint.g, splash_tint.b, 0.9), 0.15)
	hud.set_prompt("bite")


func _escape_fish(kind: String) -> void:
	# kind: "missed" | "snapped" | "escaped"
	last_escape_kind = kind
	_clear_jump_actor()
	_clear_landing_fish()
	fight.clear()
	bobber.visible = false
	rod.set_line_active(false)
	phase = Phase.IDLE
	cast_lock_timer = 0.95
	cast_charge = 0.0
	aim_yaw = aim_yaw
	audio.play("fail" if kind != "snapped" else "line_snap", 0.0, 1.0, 0.02)
	if kind == "snapped":
		save["stats"]["snapped"] = int(save["stats"]["snapped"]) + 1
		hud.show_toast(Loc.t("SNAP! The line gave way"), Loc.t("Ease off when tension glows red — and let the fish run on surges."), "error", "anchor", 5.0)
	elif kind == "escaped":
		hud.show_toast(Loc.t("The hook slipped free"), Loc.t("Keep the line tight! Hold LMB to take up slack before it shakes loose."), "error", "fish", 5.0)
	else:
		hud.show_toast(Loc.t("It slipped away…"), Loc.t("Strike as soon as the float plunges: click LMB or press Space."), "error", "fish", 4.2)
	hud.set_prompt("idle")
	SaveManager.write_save(save)
	_notify_if_bait_depleted()


# =============================================================================
# Fight flow
# =============================================================================

func _strike() -> void:
	if phase != Phase.BITE:
		return
	if pending_fish.is_empty():
		return
	hooked_info = pending_fish.duplicate(true)
	var sp: Dictionary = GameData.SPECIES[hooked_info["species"]]
	var norm: float = float(hooked_info["norm"])
	var fish_power: float = float(sp["fight"]) * (0.72 + 0.55 * norm)
	var player_xz := Vector2(player_pos.x, player_pos.z)
	var cast_xz := Vector2(cast_target.x, cast_target.z)
	var base_dir := (cast_xz - player_xz)
	var start_dist: float = clampf(base_dir.length(), 8.0, 34.0)
	if base_dir.length() < 0.1:
		base_dir = Vector2(0, -1)
	base_dir = base_dir.normalized()
	var lateral := Vector2(-base_dir.y, base_dir.x)
	fight = {
		"species": hooked_info["species"],
		"power": fish_power,
		"rod_power": float(rod_def["power"]),
		"rod_reel": float(rod_def["reel"]),
		"line": maxf(0.5, float(rod_def.get("line", 1.0))),
		"surge_mult": GameData.upgrade_surge_mult(save),
		"speed": float(sp["speed"]),
		"jump_chance": float(sp["jump"]),
		"tension": 0.42,
		"stamina": 1.0,
		"dist": start_dist,
		"far_limit": start_dist + 11.0,
		"surge_active": false,
		"surge_timer": randf_range(1.3, 2.3),
		"surge_left": 0.0,
		"surge_strength": 1.0,
		"surges_done": 0,
		"elapsed": 0.0,
		"lat": 0.0,
		"lat_raw": 0.0,
		"lat_amp": 0.0,
		"over_timer": 0.0,
		"slack_timer": 0.0,
		"reeling": false,
		"snap_warning": false,
		"slack_warning": false,
		"exhausted": false,
		"jump_timer": randf_range(1.7, 3.0),
		"base_dir": base_dir,
		"lateral": lateral,
		"reel_audio": 0.0,
		"drag_audio": 0.0,
		"shakes": 0.0,
	}
	phase = Phase.FIGHTING
	bite_elapsed = 0.0
	world.spawn_splash(cast_target, 1.05, splash_tint)
	world.spawn_ripple(cast_target, 1.25, 1.6, Color(splash_tint.r, splash_tint.g, splash_tint.b, 0.8), 0.13, 0.08)
	audio.play("strike", 0.0, 1.0, 0.03)
	audio.play("splash", -6.0, 1.0, 0.05)
	hud.set_prompt("fighting")
	_update_fight_hud()


func _compute_fight_marker() -> Vector3:
	var f: Dictionary = fight
	if f.is_empty():
		return cast_target
	var d: float = float(f["dist"])
	var base_dir: Vector2 = f["base_dir"]
	var lateral: Vector2 = f["lateral"]
	var power: float = float(f["power"])
	var stamina: float = float(f["stamina"])
	var surging: bool = bool(f["surge_active"]) and stamina > 0.0
	var t: float = world.world_time
	var amp: float = clampf(d * 0.15, 0.25, 4.2) * (0.45 + 0.55 * stamina) * (0.75 + 0.3 * minf(power, 2.0))
	if surging:
		amp *= 1.5
		f["lat_raw"] = sin(t * (1.1 + 0.35 * power) + float(f["surges_done"]) * 1.9) * 0.9
	else:
		f["lat_raw"] = sin(t * (0.55 + 0.22 * power) + float(f["elapsed"]) * 0.2) * 0.85
	f["lat_amp"] = amp
	var px: float = player_pos.x + base_dir.x * d + lateral.x * float(f["lat_raw"]) * amp
	var pz: float = player_pos.z + base_dir.y * d + lateral.y * float(f["lat_raw"]) * amp
	# Keep the fish inside the lake basin.
	var rel := Vector2(px - LakeWorld.LAKE_CENTER.x, pz - LakeWorld.LAKE_CENTER.y)
	var a := atan2(rel.y, rel.x)
	var max_r: float = world.shore_radius(a) - 2.0
	if rel.length() > max_r and rel.length() > 0.01:
		rel = rel.normalized() * max_r
		px = LakeWorld.LAKE_CENTER.x + rel.x
		pz = LakeWorld.LAKE_CENTER.y + rel.y
	f["lat"] = clampf(float(f["lat_raw"]) * 0.95, -1.0, 1.0)
	return Vector3(px, 0.0, pz)


func _update_fight(delta: float, down: bool) -> void:
	if fight.is_empty():
		return
	var f: Dictionary = fight
	f["elapsed"] = float(f["elapsed"]) + delta
	var power: float = float(f["power"])
	var rod_p: float = float(f["rod_power"])
	var rod_r: float = float(f["rod_reel"])
	var stamina: float = float(f["stamina"])
	var exhausted: bool = stamina <= 0.001
	f["exhausted"] = exhausted

	# --- Surges -----------------------------------------------------------
	if exhausted:
		f["surge_active"] = false
		f["surge_left"] = 0.0
	else:
		if bool(f["surge_active"]):
			f["surge_left"] = float(f["surge_left"]) - delta
			if float(f["surge_left"]) <= 0.0:
				f["surge_active"] = false
				f["surge_left"] = 0.0
				f["surge_timer"] = randf_range(1.8, 3.1) * (0.85 + 0.16 * power) * (1.25 - 0.4 * stamina)
		else:
			f["surge_timer"] = float(f["surge_timer"]) - delta
			if float(f["surge_timer"]) <= 0.0:
				f["surge_active"] = true
				f["surge_left"] = randf_range(0.9, 1.6) * (0.82 + 0.26 * power) * (0.7 + 0.3 * stamina)
				f["surge_strength"] = randf_range(0.82, 1.15) * float(f.get("surge_mult", 1.0))
				f["surges_done"] = int(f["surges_done"]) + 1
				world.spawn_ripple(fight_marker_pos, 1.0, 1.4, Color(splash_tint.r, splash_tint.g, splash_tint.b, 0.8), 0.14)
				audio.play("reel_drag", -3.0, 0.85, 0.05)
				world.spawn_splash(fight_marker_pos, 0.55, splash_tint)
	var surging: bool = bool(f["surge_active"])
	var reeling: bool = down
	f["reeling"] = reeling

	# --- Tension ----------------------------------------------------------
	var tension: float = float(f["tension"])
	if reeling:
		if surging:
			tension += delta * (0.44 * power / rod_p + 0.16)
		else:
			var mult: float = 0.55 if exhausted else 1.0
			tension += delta * (0.21 * power / rod_p + 0.075) * mult
	else:
		tension -= delta * (0.27 if surging else 0.34) * (1.15 if exhausted else 1.0)
	tension = clampf(tension, 0.0, 1.04)
	f["tension"] = tension

	# --- Distance ---------------------------------------------------------
	var dist: float = float(f["dist"])
	if surging:
		if reeling:
			dist += delta * 0.12 * power * float(f["surge_strength"])
		else:
			dist += delta * (0.24 + 0.22 * power) * float(f["surge_strength"]) * (0.7 + 0.3 * stamina)
	else:
		if reeling:
			var gain: float = 2.45 * rod_r * (1.3 - 0.3 * power) * (0.62 + 0.38 * stamina)
			if exhausted:
				gain *= 1.4
			dist -= delta * maxf(0.3, gain)
		else:
			dist += delta * 0.035
	f["dist"] = clampf(dist, 0.5, float(f["far_limit"]))

	# --- Stamina ----------------------------------------------------------
	var drain: float = 0.014
	if reeling:
		drain += 0.055 * (0.55 if surging else 1.0)
	if tension > 0.45 and tension < 0.9:
		drain += 0.026 * (0.4 if surging else 1.0)
	if surging:
		drain += 0.005
	drain /= (0.95 + 0.12 * power)
	var new_stamina: float = clampf(stamina - delta * drain, 0.0, 1.0)
	f["stamina"] = new_stamina

	# --- Over-tension / snap ---------------------------------------------
	if tension >= 0.992:
		f["over_timer"] = float(f["over_timer"]) + delta
		if float(f["over_timer"]) >= 0.55 * float(f.get("line", 1.0)):
			_escape_fish("snapped")
			return
	else:
		f["over_timer"] = maxf(0.0, float(f["over_timer"]) - delta * 2.2)
	f["snap_warning"] = float(f["over_timer"]) > 0.12

	# --- Slack line -------------------------------------------------------
	if tension <= 0.045:
		f["slack_timer"] = float(f["slack_timer"]) + delta
		if float(f["slack_timer"]) >= 2.6:
			_escape_fish("escaped")
			return
	else:
		f["slack_timer"] = maxf(0.0, float(f["slack_timer"]) - delta * 1.8)
	f["slack_warning"] = float(f["slack_timer"]) > 0.55

	# --- Fish position ----------------------------------------------------
	fight_marker_pos = _compute_fight_marker()
	f["shakes"] = maxf(0.0, float(f["shakes"]) - delta)

	# --- Occasional jumps -------------------------------------------------
	if not exhausted and jump_actor == null and jump_anim.is_empty() and new_stamina > 0.14:
		f["jump_timer"] = float(f["jump_timer"]) - delta
		if float(f["jump_timer"]) <= 0.0:
			f["jump_timer"] = randf_range(2.2, 4.0) * (1.25 - 0.35 * stamina)
			if randf() < float(f["jump_chance"]) * (0.7 + 0.45 * stamina):
				_start_fish_jump()
				f["tension"] = clampf(float(f["tension"]) + 0.055, 0.0, 1.04)
				f["dist"] = minf(float(f["dist"]) + 0.35, float(f["far_limit"]))

	# --- Audio while reeling ----------------------------------------------
	if reeling and not surging:
		f["reel_audio"] = float(f["reel_audio"]) - delta
		if float(f["reel_audio"]) <= 0.0:
			f["reel_audio"] = 0.052
			audio.play("reel_tick", -9.0, 1.0, 0.12)
	elif surging:
		f["drag_audio"] = float(f["drag_audio"]) - delta
		if float(f["drag_audio"]) <= 0.0:
			f["drag_audio"] = 0.17 if reeling else 0.24
			audio.play("reel_drag", -9.0 if not reeling else -5.0, 0.9, 0.08)

	# --- Landed? ----------------------------------------------------------
	if float(f["dist"]) <= 3.05 and not surging:
		_begin_landing()
		return
	if float(f["dist"]) <= 2.35:
		_begin_landing()
		return

	# --- HUD --------------------------------------------------------------
	_update_fight_hud()


func _update_fight_hud() -> void:
	if fight.is_empty():
		return
	var f: Dictionary = fight
	var tension: float = float(f["tension"])
	hud.update_fight({
		"tension": tension,
		"stamina": float(f["stamina"]),
		"distance": float(f["dist"]),
		"surge": bool(f["surge_active"]) and not bool(f["exhausted"]),
		"exhausted": bool(f["exhausted"]),
		"snap_warning": bool(f["snap_warning"]),
		"slack_warning": bool(f["slack_warning"]),
	})


func _start_fish_jump() -> void:
	var sp: Dictionary = GameData.SPECIES[hooked_info["species"]]
	jump_actor = FishBuilder.build(hooked_info["species"], 9.5, 0.075)
	var fish_scale: float = clampf((float(hooked_info["cm"]) / 100.0) / 1.32, 0.72, 2.2)
	jump_actor.scale = Vector3.ONE * fish_scale
	fx_root.add_child(jump_actor)
	var lateral: Vector2 = fight["lateral"]
	var base_dir: Vector2 = fight["base_dir"]
	var side: float = -signf(float(fight["lat_raw"])) if absf(float(fight["lat_raw"])) > 0.05 else (1.0 if randf() > 0.5 else -1.0)
	var end_x: float = fight_marker_pos.x + lateral.x * side * randf_range(1.0, 1.9) + base_dir.x * randf_range(-0.3, 0.5)
	var end_z: float = fight_marker_pos.z + lateral.y * side * randf_range(1.0, 1.9) + base_dir.y * randf_range(-0.3, 0.5)
	jump_anim = {
		"elapsed": 0.0,
		"duration": 0.9,
		"start": Vector3(fight_marker_pos.x, 0.05, fight_marker_pos.z),
		"end": Vector3(end_x, 0.05, end_z),
		"peak": (1.15 + 0.55 * fish_scale) * randf_range(0.85, 1.15),
		"last_pos": Vector3.ZERO,
	}
	world.spawn_splash(fight_marker_pos, 1.15, splash_tint)
	audio.play("jump", -1.0, 1.0, 0.04)


func _update_jump_actor(delta: float) -> void:
	if jump_anim.is_empty() or jump_actor == null or not is_instance_valid(jump_actor):
		return
	jump_anim["elapsed"] = float(jump_anim["elapsed"]) + delta
	var u: float = clampf(float(jump_anim["elapsed"]) / float(jump_anim["duration"]), 0.0, 1.0)
	var a: Vector3 = jump_anim["start"]
	var b: Vector3 = jump_anim["end"]
	var pos: Vector3 = a.lerp(b, u)
	pos.y += sin(u * PI) * float(jump_anim["peak"])
	var prev: Vector3 = jump_anim["last_pos"] if u > 0.02 else a
	var vel: Vector3 = pos - prev
	if u <= 0.02:
		vel = (b - a) + Vector3(0, PI * float(jump_anim["peak"]), 0)
	jump_anim["last_pos"] = pos
	# Orient the fish along its arc with a lively roll.
	var dir: Vector3 = vel.normalized()
	if dir.length() < 0.1:
		dir = Vector3(0, 1, 0)
	var up_ref := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.95 else Vector3(0, 0, 1)
	var z_axis: Vector3 = (-dir).cross(up_ref).normalized()
	var y_axis: Vector3 = z_axis.cross(-dir).normalized()
	var b3 := Basis(-dir, y_axis, z_axis).rotated(-dir, sin(u * PI * 2.0) * 0.5)
	jump_actor.global_transform = Transform3D(b3.scaled(jump_actor.scale), pos)
	if u >= 1.0:
		var end_pos: Vector3 = jump_anim["end"]
		end_pos.y = world.wave_height(end_pos.x, end_pos.z) + 0.03
		world.spawn_splash(end_pos, 1.25, splash_tint)
		audio.play("splash", -3.0, 1.0, 0.05)
		_clear_jump_actor()


func _clear_jump_actor() -> void:
	jump_anim.clear()
	if jump_actor != null and is_instance_valid(jump_actor):
		jump_actor.queue_free()
	jump_actor = null


func _begin_landing() -> void:
	fight.clear()
	phase = Phase.LANDING
	landing_elapsed = 0.0
	hud.set_prompt("landing")
	var sp: Dictionary = GameData.SPECIES[hooked_info["species"]]
	_clear_jump_actor()
	_clear_landing_fish()
	landing_fish = FishBuilder.build(hooked_info["species"], 10.0, 0.07)
	landing_scale = clampf((float(hooked_info["cm"]) / 100.0) / 1.32, 0.85, 2.2)
	landing_fish.scale = Vector3.ONE * landing_scale
	fx_root.add_child(landing_fish)
	var wx: float = world.wave_height(fight_marker_pos.x, fight_marker_pos.z)
	landing_from = Vector3(fight_marker_pos.x, wx + 0.18, fight_marker_pos.z)
	landing_to = cam.global_position + cam.global_basis * Vector3(-0.10, -0.62, -2.65)
	landing_arc = 2.1 + 0.55 * clampf(landing_scale, 0.5, 2.0)
	landing_basis = Basis.IDENTITY
	world.spawn_splash(fight_marker_pos, 1.35, splash_tint)
	audio.play("jump", 0.0, 0.95, 0.03)
	audio.play("splash_big", -4.0, 1.0, 0.03)


func _update_landing(delta: float) -> void:
	if landing_fish == null or not is_instance_valid(landing_fish):
		return
	landing_elapsed += delta
	var u: float = clampf(landing_elapsed / landing_duration, 0.0, 1.0)
	var e: float = u * u * (3.0 - 2.0 * u)
	var pos: Vector3 = landing_from.lerp(landing_to, e)
	pos.y += sin(e * PI) * landing_arc
	var t2: float = minf(1.0, e + 0.04)
	var pos2: Vector3 = landing_from.lerp(landing_to, t2)
	pos2.y += sin(t2 * PI) * landing_arc
	var vel: Vector3 = pos2 - pos
	if vel.length() < 0.001:
		vel = landing_to - landing_from
	vel = vel.normalized()
	var up_ref := Vector3.UP if absf(vel.dot(Vector3.UP)) < 0.95 else Vector3(0, 0, 1)
	var z_axis: Vector3 = (-vel).cross(up_ref).normalized()
	var y_axis: Vector3 = z_axis.cross(-vel).normalized()
	var b3 := Basis(-vel, y_axis, z_axis).rotated(-vel, sin(e * PI * 2.0) * 0.55)
	landing_basis = b3
	landing_fish.global_transform = Transform3D(b3.scaled(Vector3.ONE * landing_scale), pos)
	if u >= 1.0:
		_clear_landing_fish()
		_finish_catch()


func _clear_landing_fish() -> void:
	if landing_fish != null and is_instance_valid(landing_fish):
		landing_fish.queue_free()
	landing_fish = null


func _finish_catch() -> void:
	if hooked_info.is_empty():
		_escape_fish("missed")
		return
	phase = Phase.SHOWCASE
	var sid: String = hooked_info["species"]
	var prev_entry: Dictionary = save["journal"].get(sid, {})
	var prev_best: float = float(prev_entry.get("best_kg", 0.0))
	pending_catch_info = hooked_info.duplicate(true)
	pending_catch_meta = {
		"is_new": not save["journal"].has(sid),
		"is_record": prev_best <= 0.0 or float(hooked_info["kg"]) > prev_best,
		"prev_best": prev_best,
	}
	bobber.visible = false
	rod.set_line_active(false)
	rod.visible = false
	aim_marker.visible = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	hud.set_prompt("idle")
	hud.show_catch(pending_catch_info, pending_catch_meta)
	audio.play("catch", 0.0, 1.0, 0.0)


func resolve_catch(keep: bool) -> void:
	if phase != Phase.SHOWCASE or pending_catch_info.is_empty():
		return
	var info: Dictionary = pending_catch_info
	var meta: Dictionary = pending_catch_meta
	var sid: String = info["species"]
	var sp: Dictionary = GameData.SPECIES[sid]
	var rarity: Dictionary = GameData.RARITIES[sp["rarity"]]
	var kg: float = float(info["kg"])
	var cm: float = float(info["cm"])
	var base_coins: int = int(info["coins"])
	var base_xp: int = int(info["xp"])
	# Kept fish go into the keepnet and are sold later from the inventory; releasing pays out at once.
	var coins: int = 0 if keep else int(round(base_coins * 1.25))
	var xp_gain: int = base_xp if keep else int(round(base_xp * 1.25))
	var start_level: int = int(GameData.level_info(int(save["xp"]))["level"])

	# --- Apply catch to save ------------------------------------------------
	if keep:
		InventoryModel.add_to_keepnet(save, {"species": sid, "kg": kg, "cm": cm, "coins": base_coins})
	else:
		save["coins"] = int(save["coins"]) + coins
	save["xp"] = int(save["xp"]) + xp_gain
	var entry: Dictionary = save["journal"].get(sid, {"count": 0, "best_kg": 0.0, "best_cm": 0.0})
	entry["count"] = int(entry.get("count", 0)) + 1
	entry["best_kg"] = maxf(float(entry.get("best_kg", 0.0)), kg)
	entry["best_cm"] = maxf(float(entry.get("best_cm", 0.0)), cm)
	save["journal"][sid] = entry
	var stats: Dictionary = save["stats"]
	stats["catches"] = int(stats["catches"]) + 1
	stats["kept" if keep else "released"] = int(stats["kept" if keep else "released"]) + 1
	stats["total_kg"] = float(stats["total_kg"]) + kg
	if kg > float(stats["biggest_kg"]):
		stats["biggest_kg"] = kg
		stats["biggest_fish"] = sid
	# Tell the lake (and every angler in a LAN session) about the catch.
	NetManager.broadcast_event({"kind": "catch" if keep else "release", "species": sid, "kg": kg})

	# --- Manage cast state --------------------------------------------------
	var completed_quests: Array = _advance_quests(info)
	var end_level: int = int(GameData.level_info(int(save["xp"]))["level"])
	pending_catch_info = {}
	pending_catch_meta = {}
	hooked_info = {}
	pending_fish = {}
	fight.clear()
	_clear_jump_actor()
	_clear_landing_fish()

	hud.hide_catch()
	phase = Phase.IDLE
	cast_lock_timer = 0.3
	cast_charge = 0.0
	aim_marker.visible = false
	rod.setup(current_rod, world)
	rod.visible = true
	rod.set_line_active(false)
	_reset_rod_smoothing()
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	mouse_grace = 0.45
	lmb_was_down = false
	hud.set_prompt("idle")
	hud.refresh_all(save)
	SaveManager.write_save(save)
	_notify_if_bait_depleted()

	# --- Celebratory feedback ------------------------------------------------
	if keep:
		audio.play("coin", -1.0, 1.0, 0.03)
		hud.show_toast(Loc.t("Kept in the keepnet  ·  +%d XP") % xp_gain, Loc.t("%s is waiting in your keepnet. Sell fish from your inventory ([I]).") % Loc.t(sp["name"]), "reward", "fish", 4.2)
	else:
		audio.play("coin", -3.0, 1.1, 0.03)
		hud.show_toast(Loc.t("Released  ·  +%d coins  ·  +%d XP") % [coins, xp_gain], Loc.t("Conservation bonus applied (+25%)."), "success", "fish", 4.0)
	if bool(meta.get("is_new", false)):
		var is_leg := str(sp["rarity"]) in ["legendary", "mythic"]
		hud.show_toast(Loc.t("New species: %s") % Loc.t(sp["name"]), Loc.t(sp["hint"]), "legend" if is_leg else "reward", "book", 5.5)
		if is_leg:
			audio.play("quest", -2.0, 0.9, 0.0)
	elif bool(meta.get("is_record", false)):
		hud.show_toast(Loc.t("New personal record!"), Loc.t("%s  ·  %.0f cm") % [GameData.fish_size_label(kg), cm], "record", "trophy", 4.4)
	for cq in completed_quests:
		var q: Dictionary = cq
		hud.show_toast(Loc.t("Order complete: %s") % Loc.t(q["title"]), Loc.t("+%d coins  ·  +%d XP") % [int(q["reward"]), int(q["xp"])], "reward", "book", 5.2)
	if not completed_quests.is_empty():
		audio.play("quest", -2.0, 1.0, 0.0)
	if end_level > start_level:
		var li: Dictionary = GameData.level_info(int(save["xp"]))
		hud.show_toast(Loc.t("Level %d — %s") % [end_level, Loc.t(li["title"])], Loc.t("Your reputation on Lake Nocturne grows."), "legend", "moon", 5.5)
		audio.play("levelup", -2.0, 1.0, 0.0)
	if save["journal"].size() == GameData.SPECIES.size():
		hud.show_toast(Loc.t("Fishing Journal complete!"), Loc.t("Every legend of Lake Nocturne has met your line. Master angler!"), "legend", "trophy", 6.0)


func _advance_quests(info: Dictionary) -> Array:
	var completed: Array = []
	var active: Array = GameData.get_active_quests(save)
	for qv in active:
		var q: Dictionary = qv
		var inc: int = GameData.quest_progress_for(q, info)
		if inc <= 0:
			continue
		var qid: String = q["id"]
		var goal: int = int(q["goal"])
		var prog: int = int(save["quests"].get(qid, 0)) + inc
		if prog >= goal:
			save["quests"].erase(qid)
			if not (qid in save["quests_done"]):
				save["quests_done"].append(qid)
			save["coins"] = int(save["coins"]) + int(q["reward"])
			save["xp"] = int(save["xp"]) + int(q["xp"])
			completed.append(q)
		else:
			save["quests"][qid] = prog
	return completed


# =============================================================================
# Shop operations
# =============================================================================

func _abort_line_state(reset_prompt: bool = true) -> void:
	fight.clear()
	hooked_info = {}
	pending_fish = {}
	pending_catch_info = {}
	pending_catch_meta = {}
	nibble_active = false
	nibble_dip = 0.0
	cast_charge = 0.0
	cast_elapsed = 0.0
	_clear_jump_actor()
	_clear_landing_fish()
	if bobber != null:
		bobber.visible = false
	if rod != null:
		rod.set_line_active(false)
	if aim_marker != null:
		aim_marker.visible = false
	if phase in [Phase.CHARGING, Phase.CASTING, Phase.WAITING, Phase.BITE, Phase.FIGHTING, Phase.LANDING]:
		phase = Phase.IDLE
	if reset_prompt and hud != null and phase == Phase.IDLE:
		hud.set_prompt("idle")


func buy_rod(rid: String) -> void:
	if not GameData.RODS.has(rid):
		return
	var rdef: Dictionary = GameData.RODS[rid]
	var price: int = int(rdef["price"])
	if rid in save["rods"]:
		equip_rod(rid)
		return
	if int(save["coins"]) < price:
		hud.show_toast(Loc.t("Not enough coins"), Loc.t("You need %d more coins for the %s.") % [price - int(save["coins"]), Loc.t(rdef["name"])], "error", "coin", 3.6)
		audio.play("fail", -5.0, 1.0, 0.02)
		return
	save["coins"] = int(save["coins"]) - price
	save["rods"].append(rid)
	save["rod"] = rid
	current_rod = rid
	rod_def = rdef
	_equip_rod_internal(rid)
	SaveManager.write_save(save)
	audio.play("coin", -1.0, 1.0, 0.02)
	hud.show_toast(Loc.t("New rod: %s") % Loc.t(rdef["name"]), Loc.t(rdef["desc"]), "reward", "rod", 4.6)
	hud.refresh_all(save)
	hud.open_overlay("shop")


func equip_rod(rid: String, reopen: String = "shop", quiet: bool = false) -> void:
	if not (rid in save["rods"]):
		return
	save["rod"] = rid
	current_rod = rid
	rod_def = GameData.RODS[rid]
	_equip_rod_internal(rid)
	SaveManager.write_save(save)
	audio.play("ui", -2.0, 1.0, 0.03)
	if quiet:
		hud.show_toast(Loc.t("Switched to %s.") % Loc.t(rod_def["name"]), "", "info", "rod", 1.6)
	else:
		hud.show_toast(Loc.t("Equipped %s") % Loc.t(rod_def["name"]), Loc.t("Power %.2f  ·  Reel %.2f  ·  Cast %.2f  ·  Line %.2f  ·  Luck %.2f") % [float(rod_def["power"]), float(rod_def["reel"]), float(rod_def["cast"]), float(rod_def.get("line", 1.0)), float(rod_def.get("luck", 1.0))], "info", "rod", 3.2)
	hud.refresh_all(save)
	if reopen != "":
		hud.open_overlay(reopen)


func _equip_rod_internal(rid: String) -> void:
	_abort_line_state(true)
	rod_def = GameData.RODS[rid]
	rod.setup(rid, world)
	rod.visible = phase != Phase.MENU and phase != Phase.SHOWCASE
	rod.set_line_active(false)
	_reset_rod_smoothing()
	hud.refresh_all(save)


func buy_bait(bid: String, qty: int) -> void:
	if not GameData.BAITS.has(bid):
		return
	var bd: Dictionary = GameData.BAITS[bid]
	if bool(bd["infinite"]) or qty <= 0:
		return
	var cost: int = int(bd["price"]) * qty
	if int(save["coins"]) < cost:
		hud.show_toast(Loc.t("Not enough coins"), Loc.t("You need %d more coins for %d × %s.") % [cost - int(save["coins"]), qty, Loc.t(bd["name"])], "error", "coin", 3.4)
		audio.play("fail", -5.0, 1.0, 0.02)
		return
	save["coins"] = int(save["coins"]) - cost
	save["baits"][bid] = int(save["baits"].get(bid, 0)) + qty
	SaveManager.write_save(save)
	audio.play("coin", -2.0, 1.0, 0.03)
	hud.refresh_all(save)
	hud.open_overlay("shop")


func buy_upgrade(uid: String) -> void:
	if not GameData.UPGRADES.has(uid):
		return
	var def: Dictionary = GameData.UPGRADES[uid]
	var lvl: int = GameData.upgrade_level(save, uid)
	var cost: int = GameData.upgrade_cost(uid, lvl)
	if cost < 0:
		return
	if int(save["coins"]) < cost:
		hud.show_toast(Loc.t("Not enough coins"), Loc.t("You need %d more coins for the %s upgrade.") % [cost - int(save["coins"]), Loc.t(def["name"])], "error", "coin", 3.6)
		audio.play("fail", -5.0, 1.0, 0.02)
		return
	save["coins"] = int(save["coins"]) - cost
	save["upgrades"][uid] = lvl + 1
	_apply_lantern_visuals()
	SaveManager.write_save(save)
	audio.play("coin", -1.0, 1.0, 0.02)
	audio.play("quest", -6.0, 1.1, 0.03)
	hud.show_toast(Loc.t("Upgrade complete: %s") % Loc.t(def["name"]), Loc.t(str(def["effect"])), "reward", str(def["icon"]), 4.2)
	hud.refresh_all(save)
	hud.open_overlay("inventory" if hud.current_overlay == "inventory" else "shop")


# =============================================================================
# Toggleable gear & keepnet (inventory)
# =============================================================================

func buy_gear(uid: String) -> void:
	if not ContentGear.GEAR.has(uid):
		return
	var def: Dictionary = ContentGear.GEAR[uid]
	if typeof(save.get("gear", null)) != TYPE_DICTIONARY:
		save["gear"] = {"owned": [], "active": {}}
	var gear: Dictionary = save["gear"]
	if not (gear.get("owned", null) is Array):
		gear["owned"] = []
	if not (gear.get("active", null) is Dictionary):
		gear["active"] = {}
	if uid in gear["owned"]:
		return
	var price: int = int(def["price"])
	if int(save["coins"]) < price:
		hud.show_toast(Loc.t("Not enough coins"), Loc.t("You need %d more coins for the %s.") % [price - int(save["coins"]), Loc.t(def["name"])], "error", "coin", 3.6)
		audio.play("fail", -5.0, 1.0, 0.02)
		return
	save["coins"] = int(save["coins"]) - price
	gear["owned"].append(uid)
	gear["active"][str(def["slot"])] = uid
	_apply_lantern_visuals()
	SaveManager.write_save(save)
	audio.play("coin", -1.0, 1.0, 0.02)
	audio.play("quest", -6.0, 1.1, 0.03)
	hud.show_toast(Loc.t("New gear: %s") % Loc.t(def["name"]), Loc.t(str(def["effect"])), "reward", str(def["icon"]), 4.2)
	hud.refresh_all(save)
	hud.open_overlay("inventory" if hud.current_overlay == "inventory" else "shop")


func toggle_gear(uid: String) -> void:
	if not ContentGear.GEAR.has(uid):
		return
	var gear = save.get("gear", null)
	if typeof(gear) != TYPE_DICTIONARY or not (gear.get("owned", []) is Array) or not (uid in gear["owned"]):
		return
	var def: Dictionary = ContentGear.GEAR[uid]
	var slot: String = str(def["slot"])
	if not (gear.get("active", null) is Dictionary):
		gear["active"] = {}
	var active_slot: String = str(gear["active"].get(slot, ""))
	if active_slot == uid:
		gear["active"][slot] = ""
		hud.show_toast(Loc.t("Gear disabled: %s") % Loc.t(def["name"]), Loc.t("Slot cleared. Its bonuses are no longer active."), "info", str(def["icon"]), 3.2)
	else:
		gear["active"][slot] = uid
		hud.show_toast(Loc.t("Gear equipped: %s") % Loc.t(def["name"]), Loc.t(str(def["effect"])), "info", str(def["icon"]), 3.2)
	_apply_lantern_visuals()
	SaveManager.write_save(save)
	audio.play("ui", -2.0, 1.0, 0.03)
	hud.refresh_all(save)
	if hud.current_overlay == "inventory":
		hud.open_overlay("inventory")


func sell_keepnet(index: int = -1) -> int:
	var before: int = InventoryModel.keepnet(save).size()
	var gained: int = InventoryModel.sell_keepnet(save, index)
	if gained <= 0:
		return 0
	var sold: int = 1 if index >= 0 else before
	SaveManager.write_save(save)
	audio.play("coin", -1.0, 1.0, 0.02)
	hud.show_toast(Loc.t("Sold %d fish for %d coins.") % [sold, gained], "", "reward", "coin", 3.6)
	hud.refresh_all(save)
	if hud.current_overlay == "inventory":
		hud.open_overlay("inventory")
	elif hud.current_overlay == "shop":
		hud.open_overlay("shop")
	return gained


func get_time_string() -> String:
	return GameData.format_time(current_hour)


# =============================================================================
# Main loop
# =============================================================================

func _process(delta: float) -> void:
	mouse_grace = maxf(0.0, mouse_grace - delta)
	NetManager.set_local_state(_collect_net_state())
	if transition_busy:
		# Keep rendering smoothly while fades run.
		if phase == Phase.MENU:
			_update_menu_camera(delta)
		return
	if settings_dirty:
		settings_save_timer -= delta
		if settings_save_timer <= 0.0:
			settings_dirty = false
			SaveManager.write_save(save)
	if phase == Phase.MENU:
		_update_menu_camera(delta)
		return

	_update_walking(delta)
	_update_gameplay_camera(delta)
	var can_sim: bool = not overlay_open
	# Advance the game clock while actively fishing (even with menus open, the night drifts on).
	if can_sim:
		current_hour = fposmod(current_hour + delta * 0.02, 24.0)
		clock_sync_timer += delta
		if clock_sync_timer >= 0.5:
			clock_sync_timer = 0.0
			hud.refresh_player_info(save)

	if can_sim:
		cast_lock_timer = maxf(0.0, cast_lock_timer - delta)
		var down: bool = (not test_mode) and mouse_grace <= 0.0 and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED
		var pressed_edge: bool = down and not lmb_was_down
		var released_edge: bool = (not down) and lmb_was_down
		lmb_was_down = down
		match phase:
			Phase.IDLE:
				if pressed_edge and cast_lock_timer <= 0.0:
					_try_begin_charge()
			Phase.CHARGING:
				cast_charge = clampf(cast_charge + delta / 1.15, 0.0, 1.0)
				hud.update_charge(cast_charge)
				if not test_mode and (released_edge or not down):
					if cast_charge < 0.07:
						# tiny tap cancels the cast
						phase = Phase.IDLE
						cast_charge = 0.0
						hud.set_prompt("idle")
					else:
						_begin_cast()
			Phase.CASTING:
				cast_elapsed += delta
				if cast_elapsed >= cast_duration:
					_land_cast()
			Phase.WAITING:
				_update_waiting(delta)
			Phase.BITE:
				bite_elapsed += delta
				if pressed_edge:
					_strike()
				elif bite_elapsed >= bite_window:
					var missed_pos := cast_target
					world.spawn_ripple(missed_pos, 0.7, 1.2, splash_tint, 0.15)
					_escape_fish("missed")
			Phase.FIGHTING:
				_update_fight(delta, down)
			Phase.LANDING:
				_update_landing(delta)
			Phase.SHOWCASE:
				pass
	else:
		lmb_was_down = false

	_update_jump_actor(delta)
	_update_rod_pose(delta)
	_update_world_visuals(delta)
	_update_remote_anglers(delta)


func _update_menu_camera(delta: float) -> void:
	menu_time += delta
	var x: float = 4.05 + sin(menu_time * 0.07) * 0.38
	var y: float = 2.82 + sin(menu_time * 0.11) * 0.055
	var z: float = 7.55 + cos(menu_time * 0.06) * 0.22
	var pos := Vector3(x, y, z)
	var target := Vector3(-1.2 + sin(menu_time * 0.05) * 0.45, 1.25 + sin(menu_time * 0.09) * 0.08, -10.0)
	cam.look_at_from_position(pos, target, Vector3.UP)


func _update_gameplay_camera(delta: float) -> void:
	var t: float = world.world_time
	var pos: Vector3 = Vector3(player_pos.x, player_pos.y + EYE_HEIGHT, player_pos.z)
	var rot := Vector3(aim_pitch, aim_yaw, 0.0)
	# Head bob while walking.
	if walk_blend > 0.001:
		var right := Vector3(cos(aim_yaw), 0.0, -sin(aim_yaw))
		pos += right * (sin(walk_phase) * 0.022 * walk_blend)
		pos.y += (0.5 - 0.5 * cos(walk_phase * 2.0)) * 0.05 * walk_blend - 0.012 * walk_blend
		rot.z += sin(walk_phase) * 0.006 * walk_blend
		rot.x += cos(walk_phase * 2.0) * 0.003 * walk_blend
	# Gentle breathing sway while calm.
	if phase in [Phase.IDLE, Phase.CHARGING, Phase.WAITING]:
		pos += Vector3(sin(t * 0.42) * 0.005, sin(t * 0.85) * 0.007, 0.0)
		rot.x += sin(t * 0.6) * 0.0025
		rot.y += sin(t * 0.37) * 0.002
	elif phase == Phase.BITE:
		var k: float = clampf(bite_elapsed / 0.15, 0.0, 1.0)
		rot.x -= 0.012 * k
	elif phase == Phase.FIGHTING and not fight.is_empty():
		var tension: float = float(fight["tension"])
		var surging: bool = bool(fight["surge_active"])
		var amp: float = 0.0015 + 0.005 * clampf(tension, 0.0, 1.0) + (0.006 if surging else 0.0)
		pos += Vector3(randf_range(-amp, amp), randf_range(-amp, amp), 0.0)
		rot.z += randf_range(-amp, amp) * 0.7
		rot.x -= 0.015 * clampf(tension, 0.0, 1.0)
		rot.y -= 0.035 * float(fight["lat"])
	elif phase == Phase.LANDING:
		rot.x += sin(clampf(landing_elapsed / landing_duration, 0.0, 1.0) * PI) * 0.022
	cam.position = pos
	cam.rotation = rot


func _update_waiting(delta: float) -> void:
	wait_elapsed += delta
	if nibble_active:
		nibble_timer -= delta
		var u: float = 1.0 - clampf(nibble_timer / 0.3, 0.0, 1.0)
		nibble_dip = sin(u * PI) * 0.75
		if nibble_timer <= 0.0:
			nibble_active = false
			nibble_dip = 0.0
	else:
		nibble_dip = 0.0
		if nibble_index < nibble_times.size() and wait_elapsed >= float(nibble_times[nibble_index]):
			nibble_index += 1
			nibble_active = true
			nibble_timer = 0.3
			world.spawn_ripple(cast_target, 0.38, 0.9, Color(splash_tint.r, splash_tint.g, splash_tint.b, 0.7), 0.16)
			audio.play("ripple", -10.0, 1.0, 0.1)
	if wait_elapsed >= wait_duration:
		_begin_bite()


func _reset_rod_smoothing() -> void:
	rod_rx = 0.24
	rod_ry = 0.27
	rod_off = Vector3.ZERO
	rod_bend = 0.02
	rod_roll = 0.0
	rod_bend_z = 0.0
	reel_visual_speed = 0.0


func _update_rod_pose(delta: float) -> void:
	if rod == null:
		return
	if phase == Phase.SHOWCASE or phase == Phase.MENU:
		rod.visible = false
		return
	rod.visible = true
	var t: float = world.world_time
	# --- Landing: update fish and line first (rod pose below) ---
	var target_rx: float = 0.24
	var target_ry: float = 0.27
	var target_off := Vector3.ZERO
	var target_bend: float = 0.02 + sin(t * 1.4) * 0.005
	var target_roll: float = sin(t * 0.6) * 0.012
	var target_bend_z: float = 0.0
	var reel_speed: float = 0.0
	var direct := false
	var direct_rx := 0.24
	var direct_ry := 0.27
	var direct_off := Vector3.ZERO
	var direct_bend := 0.02
	match phase:
		Phase.IDLE:
			target_rx += sin(t * 1.15) * 0.011
			target_ry += sin(t * 0.7) * 0.008
			target_off = Vector3(0, sin(t * 0.9) * 0.004, 0)
		Phase.CHARGING:
			target_rx += 0.42 * cast_charge + sin(t * 1.4) * 0.008
			target_ry += 0.05 * cast_charge
			target_off = Vector3(-0.015 * cast_charge, -0.012 * cast_charge, 0.07 * cast_charge)
			target_bend = 0.02 + 0.06 * cast_charge
			target_roll -= 0.08 * cast_charge
		Phase.CASTING:
			direct = true
			var u: float = clampf(cast_elapsed / cast_duration, 0.0, 1.0)
			var swing: float = smoothstep(0.0, 0.5, u)
			var settle: float = smoothstep(0.52, 1.0, u)
			direct_rx = lerpf(0.72, -0.08, swing)
			direct_rx = lerpf(direct_rx, 0.24, settle)
			direct_ry = 0.27 + 0.11 * sin(clampf(u / 0.65, 0.0, 1.0) * PI)
			direct_off = Vector3(0, -0.02 * swing * (1.0 - settle), lerpf(0.07, -0.075, swing) * (1.0 - settle))
			if u < 0.5:
				direct_bend = 0.04 - 0.24 * sin(u / 0.5 * PI)
			else:
				direct_bend = 0.04 + 0.17 * sin((u - 0.5) / 0.5 * PI)
			direct_bend = lerpf(direct_bend, 0.02, settle * 0.6)
			reel_speed = 4.0
		Phase.WAITING:
			target_rx += sin(t * 0.95) * 0.012
			target_ry += sin(t * 0.62) * 0.006
			target_bend = 0.02 + nibble_dip * 0.075
			target_roll += sin(t * 0.5) * 0.006
		Phase.BITE:
			target_rx += 0.11 + 0.03 * sin(t * 21.0)
			target_ry -= 0.03
			target_off = Vector3(0, -0.018 - 0.008 * sin(t * 24.0), 0.0)
			target_bend = 0.17 + 0.045 * sin(t * 19.0)
			target_roll += 0.02 * sin(t * 17.0)
		Phase.FIGHTING:
			if not fight.is_empty():
				var tension: float = float(fight["tension"])
				var surging: bool = bool(fight["surge_active"]) and not bool(fight["exhausted"])
				var lat: float = float(fight["lat"])
				target_rx = 0.43 + 0.2 * tension + (0.055 if surging else 0.0) + 0.012 * sin(t * 7.0)
				target_ry = 0.27 - 0.07 * lat
				target_off = Vector3(-0.032 * lat, -0.03, 0.0)
				target_bend = 0.16 + 0.55 * tension + (0.18 if surging else 0.0) + 0.025 * sin(t * 11.0)
				target_roll = -0.1 * lat
				target_bend_z = 0.23 * lat
				if bool(fight["reeling"]):
					reel_speed = 13.5 * float(fight["rod_reel"]) * (0.35 if surging else 1.0)
				elif surging and not bool(fight["exhausted"]):
					reel_speed = -5.5
		Phase.LANDING:
			var lu: float = clampf(landing_elapsed / landing_duration, 0.0, 1.0)
			target_rx = 0.48 + 0.1 * sin(lu * PI)
			target_ry = 0.24
			target_bend = 0.1 - 0.06 * lu
			target_roll = 0.08 * (1.0 - lu)
			reel_speed = 19.0
		_:
			pass
	reel_visual_speed = reel_speed
	if direct:
		rod.set_pose(direct_rx, direct_ry, direct_off, direct_bend, 0.0, 0.0)
		rod_rx = direct_rx
		rod_ry = direct_ry
		rod_off = direct_off
		rod_bend = direct_bend
		rod_roll = 0.0
		rod_bend_z = 0.0
	else:
		var k: float = 1.0 - exp(-delta * 8.5)
		rod_rx = lerpf(rod_rx, target_rx, k)
		rod_ry = lerpf(rod_ry, target_ry, k)
		rod_off = rod_off.lerp(target_off, k)
		rod_bend = lerpf(rod_bend, target_bend, k)
		rod_roll = lerpf(rod_roll, target_roll, k)
		rod_bend_z = lerpf(rod_bend_z, target_bend_z, k)
		rod.set_pose(rod_rx, rod_ry, rod_off, rod_bend, rod_roll, rod_bend_z)
	rod.spin_reel(delta, reel_speed)


func _update_world_visuals(delta: float) -> void:
	var t: float = world.world_time
	# --- Aim marker ---------------------------------------------------------
	var aim_phase: bool = phase == Phase.IDLE or phase == Phase.CHARGING
	var show_aim: bool = aim_phase and not overlay_open and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED and cast_lock_timer <= 0.0
	if show_aim and (phase == Phase.CHARGING or phase == Phase.IDLE):
		var ap: Vector3
		if phase == Phase.CHARGING:
			ap = _landing_point(cast_charge)
		else:
			ap = _landing_point(0.45)
		var wave_y: float = world.wave_height(ap.x, ap.z)
		aim_marker.visible = true
		aim_marker.position = Vector3(ap.x, wave_y + 0.07, ap.z)
		var sc: float = (0.75 + cast_charge * 0.6) if phase == Phase.CHARGING else 0.9
		aim_marker.scale = Vector3(sc, 1.0, sc)
		aim_mat.set_shader_parameter("progress", 0.52 + 0.1 * sin(t * 2.6))
		var ac: Color = world.palette.get("accent", Color("78D7F2"))
		aim_mat.set_shader_parameter("tint", Color(ac.r, ac.g, ac.b, 0.62 if phase == Phase.CHARGING else 0.26))
	else:
		aim_marker.visible = false

	# --- Rod line + bobber --------------------------------------------------
	var line_end := Vector3.ZERO
	var line_sag := 0.1
	var line_needed := true
	match phase:
		Phase.IDLE:
			line_needed = false
		Phase.CHARGING:
			line_needed = false
		Phase.CASTING:
			bobber.visible = true
			var u: float = clampf((cast_elapsed - 0.1) / maxf(0.05, cast_duration - 0.17), 0.0, 1.0)
			var target_wy: float = world.wave_height(cast_target.x, cast_target.z) + 0.055
			var e: float = u * u * (3.0 - 2.0 * u) * 0.35 + u * 0.65
			var pos: Vector3 = cast_start.lerp(Vector3(cast_target.x, target_wy, cast_target.z), e)
			pos.y += sin(u * PI) * (1.9 + 1.7 * cast_power)
			bobber.position = pos
			bobber.rotation = Vector3(u * 9.5, 0.0, sin(u * 22.0) * 0.35)
			line_end = bobber.position + Vector3(0, 0.03, 0)
			line_sag = 0.08 + 0.22 * (1.0 - u)
		Phase.WAITING:
			bobber.visible = true
			var wy: float = world.wave_height(cast_target.x, cast_target.z)
			var bob_off: float = sin(t * 1.05 + bobber_rest_phase) * 0.017 + sin(t * 2.2 + bobber_rest_phase * 1.7) * 0.006
			var drift_x: float = sin(t * 0.33 + bobber_rest_phase) * 0.03
			var drift_z: float = cos(t * 0.27 + bobber_rest_phase) * 0.025
			var dip: float = nibble_dip * 0.07 + (0.025 if nibble_active else 0.0) * absf(sin(t * 26.0))
			bobber.position = Vector3(cast_target.x + drift_x, wy + 0.055 + bob_off - dip, cast_target.z + drift_z)
			bobber.rotation = Vector3(sin(t * 1.6 + bobber_rest_phase) * 0.08 + nibble_dip * 0.15, 0.0, sin(t * 1.25 + bobber_rest_phase * 0.7) * 0.11)
			line_end = bobber.position + Vector3(0.0, 0.03, 0.0)
			line_sag = 0.3 + 0.08 * sin(t * 0.8)
		Phase.BITE:
			bobber.visible = true
			var wy2: float = world.wave_height(cast_target.x, cast_target.z)
			var k2: float = smoothstep(0.0, 0.16, bite_elapsed)
			var wig_x: float = sin(t * 17.0) * 0.055 * k2
			var wig_z: float = cos(t * 13.0) * 0.042 * k2
			var dip2: float = 0.145 * k2 + (0.02 + 0.018 * sin(t * 23.0)) * k2
			bobber.position = Vector3(cast_target.x + wig_x, wy2 + 0.055 - dip2, cast_target.z + wig_z)
			bobber.rotation = Vector3(0.62 * k2 + 0.16 * sin(t * 19.0) * k2, 0.0, 0.28 * sin(t * 21.0) * k2)
			line_end = bobber.position + Vector3(0.0, 0.08, 0.0)
			line_sag = 0.015
		Phase.FIGHTING:
			bobber.visible = true
			if not fight.is_empty():
				fight_marker_pos = _compute_fight_marker()
				var wy3: float = world.wave_height(fight_marker_pos.x, fight_marker_pos.z)
				var surging2: bool = bool(fight["surge_active"])
				var jitter: float = sin(t * 9.0) * 0.035 + (sin(t * 21.0) * 0.025 if surging2 else 0.0)
				bobber.position = Vector3(fight_marker_pos.x, wy3 - 0.025 + jitter, fight_marker_pos.z)
				bobber.rotation = Vector3(0.8 + 0.15 * sin(t * 7.0), 0.0, 0.3 * sin(t * 6.0))
				line_end = bobber.position + Vector3(0.0, 0.15, 0.0)
				var tension2: float = float(fight["tension"])
				line_sag = 0.02 + (1.0 - clampf(tension2, 0.0, 1.0)) * 0.18
		Phase.LANDING:
			line_needed = landing_fish != null and is_instance_valid(landing_fish)
			if line_needed:
				line_end = landing_fish.global_position + Vector3(0.0, 0.18, 0.0)
				line_sag = 0.04
			bobber.visible = false
		_:
			line_needed = false
			bobber.visible = false
	if phase == Phase.IDLE or phase == Phase.CHARGING:
		bobber.visible = false
	if line_needed:
		last_line_end = line_end
		last_line_sag = line_sag
		rod.set_line_active(true)
		rod.update_line(line_end, line_sag)
	else:
		rod.set_line_active(false)


# =============================================================================
# LAN multiplayer glue (NetManager autoload drives the session)
# =============================================================================

func _collect_net_state() -> Dictionary:
	return {
		"loc": current_location,
		"rod": current_rod,
		"pos": player_pos,
		"yaw": aim_yaw,
		"phase": phase,
		"rx": rod_rx,
		"ry": rod_ry,
		"off": rod_off,
		"bend": rod_bend,
		"roll": rod_roll,
		"bend_z": rod_bend_z,
		"reel": reel_visual_speed,
		"bobber_on": bobber != null and bobber.visible,
		"bobber": bobber.position if bobber != null else Vector3.ZERO,
		"line_on": rod != null and rod.line_active,
		"line_end": last_line_end,
		"line_sag": last_line_sag,
	}


func _on_net_players_changed() -> void:
	_sync_remote_anglers()


func _on_net_session_started() -> void:
	if phase == Phase.MENU:
		if hud.current_overlay != "":
			hud.close_overlay()
		await start_from_menu()
	if not NetManager.is_online():
		return
	var host_loc: String = NetManager.host_location()
	if host_loc != "" and host_loc != current_location:
		await travel_to(host_loc)
	if NetManager.is_online():
		_place_online_spawn()
		NetManager.push_state_now()


## Gives every connected angler their own spot on the dock instead of spawning
## everyone on the exact same tile (which used to put friends inside the camera).
func _place_online_spawn() -> void:
	if not NetManager.is_online():
		return
	# Only nudge players who are still standing at the default spawn point.
	if Vector2(player_pos.x - WALK_START.x, player_pos.z - WALK_START.z).length() > 0.45:
		return
	var ids: Array = NetManager.players.keys()
	ids.sort()
	var idx: int = maxi(0, ids.find(NetManager.my_id()))
	var slots: Array = [
		Vector3(-0.55, 0.0, 0.0),
		Vector3(0.55, 0.0, -0.7),
		Vector3(-0.55, 0.0, -1.5),
		Vector3(0.55, 0.0, -2.3),
		Vector3(-0.38, 0.0, 0.85),
		Vector3(0.38, 0.0, 0.85),
	]
	var off: Vector3 = slots[idx % slots.size()]
	player_pos = _constrain_to_dock(WALK_START + off)


func _on_net_session_ended(reason: String) -> void:
	_clear_remote_anglers()
	if hud == null:
		return
	if reason == "left":
		hud.show_toast(Loc.t("You left the network session. Singleplayer resumed."), "", "info", "moon", 3.8)
	elif reason == "host_closed":
		hud.show_toast(Loc.t("The host closed the session. You are back in singleplayer."), "", "info", "moon", 4.4)
	if hud.current_overlay == "network":
		hud.open_overlay("network")


func _clear_remote_anglers() -> void:
	for pid in remote_anglers.keys():
		var av = remote_anglers[pid]
		if av != null and is_instance_valid(av):
			av.queue_free()
	remote_anglers.clear()


func _sync_remote_anglers() -> void:
	if remote_root == null:
		return
	var my: int = NetManager.my_id()
	for pid in remote_anglers.keys():
		if not NetManager.players.has(pid) or pid == my:
			var old = remote_anglers[pid]
			if old != null and is_instance_valid(old):
				old.queue_free()
			remote_anglers.erase(pid)
	for pid in NetManager.players.keys():
		if pid == my:
			continue
		var pinfo: Dictionary = NetManager.players[pid]
		var pname := str(pinfo.get("name", "Angler"))
		var st_raw = pinfo.get("state", {})
		var st: Dictionary = st_raw if st_raw is Dictionary else {}
		var prod := str(st.get("rod", pinfo.get("rod", "bamboo")))
		if prod == "" or not GameData.RODS.has(prod):
			prod = "bamboo"
		var av: RemoteAngler = remote_anglers.get(pid, null)
		if av == null or not is_instance_valid(av):
			av = RemoteAngler.new()
			av.name = "RemoteAngler_%d" % int(pid)
			remote_root.add_child(av)
			av.setup(int(pid), pname, prod)
			remote_anglers[pid] = av
		else:
			if av.player_name != pname:
				av.set_player_name(pname)
			av.set_rod(prod)


func _update_remote_anglers(delta: float) -> void:
	if remote_anglers.is_empty():
		return
	for pid in remote_anglers.keys():
		var av = remote_anglers.get(pid, null)
		if av == null or not is_instance_valid(av):
			continue
		var pinfo: Dictionary = NetManager.players.get(pid, {})
		if pinfo.is_empty():
			av.visible = false
			continue
		var st_raw = pinfo.get("state", {})
		av.apply_state(st_raw if st_raw is Dictionary else {}, delta, current_location)
		if av.visible:
			_keep_remote_avatar_out_of_camera(av, int(pid))


## If a friend is synced right on top of the local angler (same spawn tile or
## walking together), stand them beside/ahead on the planks so they stay visible
## instead of being hidden inside the first-person camera.
func _keep_remote_avatar_out_of_camera(av: Node3D, pid: int) -> void:
	var dx: float = av.position.x - player_pos.x
	var dz: float = av.position.z - player_pos.z
	if Vector2(dx, dz).length() >= 1.15:
		return
	var side: float = 1.0 if (pid % 2 == 0) else -1.0
	if absf(player_pos.x) > 0.3:
		side = -signf(player_pos.x)
	# Step the friend about 2.4 m ahead and slightly to the side: close enough to
	# read their name tag and lantern, far enough not to fill the first-person view.
	var target := Vector3(player_pos.x + side * 0.6, av.position.y, player_pos.z - 2.35)
	av.position = _constrain_to_dock(target)
	if Vector2(av.position.x - player_pos.x, av.position.z - player_pos.z).length() < 1.0:
		target = Vector3(player_pos.x - side * 0.6, av.position.y, player_pos.z - 2.1)
		av.position = _constrain_to_dock(target)
