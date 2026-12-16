extends Node3D
## Developer preview: renders each location and a fish model lineup for visual checks.

const SHOT_DIR := "res://tests/shots/"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_DIR))
	DisplayServer.window_set_size(Vector2i(1600, 900))
	await get_tree().process_frame
	var world := LakeWorld.new()
	add_child(world)
	var cam := Camera3D.new()
	cam.fov = 65.0
	cam.near = 0.05
	cam.far = 450.0
	add_child(cam)
	cam.current = true
	var args := OS.get_cmdline_user_args()
	var only_loc := ""
	for a in args:
		if a.begins_with("--loc="):
			only_loc = a.substr(6)
	var locs: Array = [only_loc] if only_loc != "" else GameData.LOCATION_ORDER
	for loc in locs:
		world.apply_location(loc)
		cam.position = LakeWorld.CAMERA_HOME
		cam.rotation = Vector3(-0.07, 0.0, 0.0)
		for i in range(18):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.save_png(ProjectSettings.globalize_path(SHOT_DIR + "world_%s.png" % loc))
		print("saved world_%s" % loc)
		# A second angle, looking right toward the boat.
		cam.rotation = Vector3(-0.12, -0.42, 0.0)
		for i in range(8):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(SHOT_DIR + "world_%s_boat.png" % loc))
		cam.rotation = Vector3(-0.05, 0.5, 0.0)
		for i in range(8):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(SHOT_DIR + "world_%s_left.png" % loc))
	if "--no-studio" in args:
		get_tree().quit()
		return
	# ---------------- Fish studio ----------------
	world.queue_free()
	cam.queue_free()
	await get_tree().process_frame
	_build_studio()
	var ids: Array = GameData.SPECIES.keys()
	for i in range(ids.size()):
		var sid: String = ids[i]
		var fish := FishBuilder.build(sid, 1.8, 0.04)
		var col := i % 4
		var row := int(i / 4)
		fish.position = Vector3((float(col) - 1.5) * 2.35, 1.65 - float(row) * 1.35, -2.2)
		fish.scale = Vector3.ONE * 0.95
		fish.name = "StudioFish_" + sid
		add_child(fish)
	# studio camera
	var sc := Camera3D.new()
	sc.fov = 48.0
	sc.position = Vector3(0.0, 0.95, 5.4)
	add_child(sc)
	sc.look_at(Vector3(0, 0.85, -2.2), Vector3.UP)
	sc.current = true
	for i in range(15):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(SHOT_DIR + "fish_lineup.png"))
	print("saved fish_lineup")
	# Close-ups
	var closeups := [["perch", 0, 0], ["pike", 1, 0], ["carp", 2, 1], ["catfish", 3, 1], ["sturgeon", 1, 2], ["koi", 2, 2], ["leviathan", 3, 2]]
	for cu in closeups:
		var idx: int = ids.find(cu[0])
		var col2 := idx % 4
		var row2 := int(idx / 4)
		var target := Vector3((float(col2) - 1.5) * 2.35, 1.65 - float(row2) * 1.35, -2.2)
		sc.position = target + Vector3(0.6, 0.35, 2.7)
		sc.look_at(target, Vector3.UP)
		for i in range(6):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(SHOT_DIR + "fish_%s.png" % cu[0]))
		print("saved fish_%s" % cu[0])
	get_tree().quit()


func _build_studio() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("071120")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("8FA8CC")
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.1
	env.glow_enabled = true
	env.glow_intensity = 0.5
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var key := DirectionalLight3D.new()
	key.light_color = Color("FFF0D8")
	key.light_energy = 1.8
	key.rotation_degrees = Vector3(-32, -28, 0)
	add_child(key)
	var rim := DirectionalLight3D.new()
	rim.light_color = Color("6FC8FF")
	rim.light_energy = 1.1
	rim.rotation_degrees = Vector3(-18, 150, 0)
	add_child(rim)
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(30, 30)
	floor_mi.mesh = pm
	floor_mi.material_override = MeshKit.std_mat(Color("0C1A2C"), 0.1, 0.75)
	floor_mi.position = Vector3(0, -1.2, -2)
	add_child(floor_mi)
