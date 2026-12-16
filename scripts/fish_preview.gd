class_name FishPreview
extends SubViewportContainer
## A tiny transparent 3D studio that renders a living, gently rotating fish inside the UI.

var viewport: SubViewport
var stage: Node3D
var holder: Node3D
var fish_node: Node3D
var particles: CPUParticles3D
var _time := 0.0
var _built := false
var current_species := ""


func _ready() -> void:
	_build()


func _build() -> void:
	if _built:
		return
	_built = true
	stretch = true
	stretch_shrink = 1
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	viewport = SubViewport.new()
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.handle_input_locally = false
	viewport.gui_disable_input = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	add_child(viewport)

	stage = Node3D.new()
	stage.name = "PreviewStage"
	viewport.add_child(stage)

	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.52, 0.66, 0.9)
	env.ambient_light_energy = 0.48
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.tonemap_white = 4.5
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_strength = 1.0
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.15
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	var we := WorldEnvironment.new()
	we.environment = env
	stage.add_child(we)

	var cam := Camera3D.new()
	cam.fov = 32.0
	cam.near = 0.05
	cam.far = 25.0
	var cam_pos := Vector3(0.28, 0.1, 2.55)
	var cam_dir := (Vector3(0.0, -0.02, 0.0) - cam_pos).normalized()
	cam.transform = Transform3D(Basis.looking_at(cam_dir, Vector3.UP), cam_pos)
	stage.add_child(cam)
	cam.current = true

	var key := DirectionalLight3D.new()
	key.light_color = Color(1.0, 0.93, 0.82)
	key.light_energy = 1.25
	key.rotation_degrees = Vector3(-34, -36, 0)
	stage.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.light_color = Color(0.42, 0.76, 1.0)
	rim.light_energy = 1.15
	rim.rotation_degrees = Vector3(-16, 148, 0)
	stage.add_child(rim)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color(0.65, 0.78, 1.0)
	fill.light_energy = 0.26
	fill.rotation_degrees = Vector3(8, 40, 0)
	stage.add_child(fill)

	holder = Node3D.new()
	holder.name = "Turntable"
	stage.add_child(holder)


func show_fish(species_id: String) -> void:
	_build()
	current_species = species_id
	if fish_node and is_instance_valid(fish_node):
		fish_node.queue_free()
		fish_node = null
	if particles and is_instance_valid(particles):
		particles.queue_free()
		particles = null
	if species_id == "" or not GameData.SPECIES.has(species_id):
		return
	var sp: Dictionary = GameData.SPECIES[species_id]
	var speed := 1.75
	if species_id == "eel":
		speed = 2.2
	fish_node = FishBuilder.build(species_id, speed, 0.03 + float(sp["depth"]) * 0.08)
	if sp["shape"] == "eel":
		_set_swim(0.07)
	# Measure the actual mesh span so every species fills the studio nicely.
	var min_x := 99.0
	var max_x := -99.0
	for child in fish_node.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		if mi.mesh == null:
			continue
		var box := mi.mesh.get_aabb()
		# Transform to fish-model space (walk up until parent is fish_node).
		var xf := Transform3D.IDENTITY
		var n: Node = mi
		while n != fish_node and n != null:
			if n is Node3D:
				xf = (n as Node3D).transform * xf
			n = n.get_parent()
		var b2 := xf * box
		min_x = minf(min_x, b2.position.x)
		max_x = maxf(max_x, b2.end.x)
	var span := maxf(0.2, max_x - min_x)
	var target_len := 1.32
	if species_id == "leviathan":
		target_len = 1.52
	elif species_id == "eel" or species_id == "pike" or species_id == "sturgeon":
		target_len = 1.42
	var scale_factor := target_len / span
	fish_node.scale = Vector3.ONE * scale_factor
	# Center the silhouette in the holder.
	var center_x := (min_x + max_x) * 0.5
	fish_node.position.x = -center_x * scale_factor
	holder.add_child(fish_node)

	# Sparkling dust for epic and legendary fish.
	var rank := GameData.rarity_rank(sp["rarity"])
	if rank >= 4:
		particles = CPUParticles3D.new()
		particles.amount = 26 if rank >= 5 else 16
		particles.lifetime = 4.0
		particles.preprocess = 2.0
		particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		particles.emission_box_extents = Vector3(1.1, 0.5, 0.35)
		particles.position = Vector3(0, 0.05, 0)
		particles.direction = Vector3(0.2, 1, 0)
		particles.spread = 60.0
		particles.gravity = Vector3(0, 0.05, 0)
		particles.initial_velocity_min = 0.03
		particles.initial_velocity_max = 0.14
		particles.scale_amount_min = 0.025
		particles.scale_amount_max = 0.07
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.2, 0.75, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
		particles.color_ramp = g
		var pm := StandardMaterial3D.new()
		pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		pm.vertex_color_use_as_albedo = true
		pm.albedo_texture = MeshKit.soft_circle_texture(32)
		var ac: Color = sp["accent"]
		pm.albedo_color = Color(ac.r, ac.g, ac.b, 0.85).lerp(Color(1.0, 0.9, 0.65, 0.85), 0.4)
		pm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		pm.billboard_keep_scale = true
		pm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		pm.disable_receive_shadows = true
		var qm := QuadMesh.new()
		qm.size = Vector2(1, 1)
		particles.mesh = qm
		particles.material_override = pm
		holder.add_child(particles)


func _set_swim(amp: float) -> void:
	# Helper kept for future tuning; default amplitudes already suit most fish.
	pass


func clear_fish() -> void:
	show_fish("")


func _process(delta: float) -> void:
	if not _built:
		return
	_time += delta
	if holder:
		holder.rotation.y = -0.34 + sin(_time * 0.3) * 0.5
		holder.position.y = sin(_time * 0.85) * 0.025
	if fish_node and is_instance_valid(fish_node):
		fish_node.rotation.x = sin(_time * 0.55) * 0.035
