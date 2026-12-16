class_name LakeWorld
extends Node3D
## Builds and animates the whole midnight lake: sky, water, terrain, forest, dock, boat, cabin and weather.
## Everything is procedural, so the game stays tiny and quick to load.

const LAKE_CENTER := Vector2(0.0, -22.0)
const CAMERA_HOME := Vector3(0.0, 2.26, 5.0)
const DOCK_TOP := 0.66

const SKY_SHADER := preload("res://shaders/sky.gdshader")
const WATER_SHADER := preload("res://shaders/water.gdshader")
const TERRAIN_SHADER := preload("res://shaders/terrain.gdshader")
const SOFT_GLOW_SHADER := preload("res://shaders/soft_glow.gdshader")
const RIPPLE_SHADER := preload("res://shaders/ripple.gdshader")

var location_id: String = "pinewood"
var palette: Dictionary = {}
var water_mat: ShaderMaterial
var sky_mat: ShaderMaterial
var terrain_mat: ShaderMaterial
var env: Environment
var moon_light: DirectionalLight3D
var boat: Node3D
var boat_base_pos := Vector3.ZERO
var lanterns: Array = []
var lantern_boost := 1.0
var ripples: Array = []
var transients: Array = []
var world_time := 0.0
var rain_particles: CPUParticles3D
var firefly_particles: CPUParticles3D
var mist_particles: CPUParticles3D
## "low" | "medium" | "high" — visual preset applied by main.gd.
var graphic_quality := "high"
var _water_mesh: PlaneMesh
var noise := FastNoiseLite.new()
var _soft_tex: ImageTexture
var _wisp_tex: ImageTexture
var _ripple_mesh: PlaneMesh
var _rng := RandomNumberGenerator.new()
var _boat_light_offset := Vector3.ZERO
var _tree_mesh_cache: ArrayMesh
var _reed_mesh_cache: ArrayMesh


func _ready() -> void:
	noise.seed = 1337
	noise.frequency = 0.035
	noise.fractal_octaves = 4
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_soft_tex = MeshKit.soft_circle_texture(64)
	_wisp_tex = MeshKit.soft_wisp_texture(96)
	_ripple_mesh = PlaneMesh.new()
	_ripple_mesh.size = Vector2(1.0, 1.0)
	_ripple_mesh.subdivide_width = 0
	_ripple_mesh.subdivide_depth = 0


func apply_location(id: String) -> void:
	location_id = id
	palette = GameData.LOCATIONS[id]
	for c in get_children():
		remove_child(c)
		c.queue_free()
	ripples.clear()
	transients.clear()
	lanterns.clear()
	boat = null
	rain_particles = null
	firefly_particles = null
	mist_particles = null
	_water_mesh = null
	_rng.seed = hash(id) & 0x7fffffff
	_build_environment()
	_build_water()
	_build_terrain()
	_build_mountains()
	_build_forest()
	_build_dock()
	_build_boat()
	_build_cabin()
	_build_atmosphere()
	_apply_graphic_quality()


# -----------------------------------------------------------------------------
# Graphics quality presets
# -----------------------------------------------------------------------------

## Applies a low / medium / high preset to this world. Safe to call at any time.
func set_graphic_quality(quality: String) -> void:
	graphic_quality = quality if quality in GameData.GRAPHIC_QUALITY_ORDER else "high"
	_apply_graphic_quality()


func _apply_graphic_quality() -> void:
	var high := graphic_quality == "high"
	var medium := graphic_quality == "medium"
	var low := graphic_quality == "low"

	if env != null:
		# None of the expensive screen-space effects were on originally; keep them off.
		env.ssao_enabled = false
		env.ssr_enabled = false
		env.sdfgi_enabled = false
		env.volumetric_fog_enabled = false
		env.adjustment_enabled = true
		env.glow_enabled = not low
		env.fog_enabled = not low
		if high:
			env.glow_intensity = 0.85
			env.glow_strength = 1.05
			env.glow_bloom = 0.06
			env.glow_hdr_threshold = 1.05
			env.fog_density = float(palette.get("fog_density", 0.01))
			env.fog_sky_affect = float(palette.get("fog_sky_affect", 0.3))
			env.fog_light_energy = 1.15
			env.fog_aerial_perspective = 0.3
		elif medium:
			env.glow_intensity = 0.58
			env.glow_strength = 0.9
			env.glow_bloom = 0.035
			env.glow_hdr_threshold = 1.15
			env.fog_density = float(palette.get("fog_density", 0.01)) * 0.85
			env.fog_sky_affect = float(palette.get("fog_sky_affect", 0.3))
			env.fog_light_energy = 1.05
			env.fog_aerial_perspective = 0.22

	if moon_light != null and is_instance_valid(moon_light):
		moon_light.shadow_enabled = not low
		if not low:
			moon_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			moon_light.directional_shadow_max_distance = 48.0 if high else 30.0
			moon_light.directional_shadow_fade_start = 0.85 if high else 0.76
			moon_light.shadow_blur = 1.4 if high else 0.9
			moon_light.shadow_bias = 0.04
			moon_light.shadow_normal_bias = 1.2 if high else 1.6
	# Only the moon casts shadows in this world; every point light stays cheap.
	for node in find_children("*", "Light3D", true, false):
		if node is Light3D and node != moon_light:
			(node as Light3D).shadow_enabled = false

	if water_mat != null:
		water_mat.set_shader_parameter("effect_quality", 0.0 if low else 1.0)
		water_mat.set_shader_parameter("detail_normal", 0.42 if high else (0.30 if medium else 0.16))
		water_mat.set_shader_parameter("roughness", 0.1 if high else (0.13 if medium else 0.2))
		water_mat.set_shader_parameter("moon_glitter", float(palette.get("water_glitter", 1.0)) * (0.72 if low else 1.0))
	if _water_mesh != null and is_instance_valid(_water_mesh):
		var step := 96 if high else (48 if medium else 24)
		_water_mesh.subdivide_width = step
		_water_mesh.subdivide_depth = step

	_apply_particle_quality(mist_particles, 1.0 if high else (0.7 if medium else 0.0))
	_apply_particle_quality(firefly_particles, 1.0 if high else (0.75 if medium else 0.5))
	_apply_particle_quality(rain_particles, 1.0 if high else (0.65 if medium else 0.45))


func _apply_particle_quality(p: CPUParticles3D, factor: float) -> void:
	if p == null or not is_instance_valid(p):
		return
	if not p.has_meta("base_amount"):
		p.set_meta("base_amount", p.amount)
	var base := int(p.get_meta("base_amount"))
	if factor <= 0.0:
		p.emitting = false
		p.visible = false
		return
	p.visible = true
	p.amount = maxi(1, int(round(float(base) * factor)))
	p.emitting = true


# -----------------------------------------------------------------------------
# Environment
# -----------------------------------------------------------------------------

func _build_environment() -> void:
	env = Environment.new()
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = SKY_SHADER
	sky_mat.set_shader_parameter("top_color", palette["sky_top"])
	sky_mat.set_shader_parameter("horizon_color", palette["sky_horizon"])
	sky_mat.set_shader_parameter("glow_color", palette["sky_glow"])
	sky_mat.set_shader_parameter("moon_dir", palette["moon_dir"])
	sky_mat.set_shader_parameter("moon_color", palette["moon_color"])
	sky_mat.set_shader_parameter("moon_size", palette["moon_size"])
	sky_mat.set_shader_parameter("star_intensity", palette["star_intensity"])
	sky_mat.set_shader_parameter("cloud_amount", palette["cloud_amount"])
	sky_mat.set_shader_parameter("aurora_intensity", palette["aurora"])
	sky_mat.set_shader_parameter("aurora_a", palette["aurora_a"])
	sky_mat.set_shader_parameter("aurora_b", palette["aurora_b"])
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = (palette["sky_glow"] as Color).lerp(palette["moon_color"], 0.42)
	env.ambient_light_energy = palette["ambient_energy"]
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.tonemap_white = 5.5
	env.fog_enabled = true
	env.fog_light_color = palette["fog_color"]
	env.fog_light_energy = 1.15
	env.fog_density = palette["fog_density"]
	env.fog_sky_affect = palette["fog_sky_affect"]
	env.fog_aerial_perspective = 0.3
	env.glow_enabled = true
	env.glow_intensity = 0.85
	env.glow_strength = 1.05
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.05
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.05
	env.adjustment_saturation = 1.1
	env.adjustment_brightness = 1.0
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	add_child(we)

	moon_light = DirectionalLight3D.new()
	moon_light.name = "Moonlight"
	var md: Vector3 = (palette["moon_dir"] as Vector3).normalized()
	moon_light.transform = Transform3D(Basis.looking_at(-md, Vector3.UP), Vector3.ZERO)
	moon_light.light_color = palette["moon_light_color"]
	moon_light.light_energy = palette["moon_energy"]
	moon_light.light_specular = 1.0
	moon_light.shadow_enabled = true
	moon_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	moon_light.directional_shadow_max_distance = 48.0
	moon_light.directional_shadow_fade_start = 0.85
	moon_light.shadow_bias = 0.04
	moon_light.shadow_normal_bias = 1.2
	moon_light.shadow_blur = 1.4
	add_child(moon_light)

	# Gentle cool fill from behind the angler so foreground props keep readable shapes.
	var fill := DirectionalLight3D.new()
	fill.name = "SkyFill"
	fill.transform = Transform3D(Basis.looking_at(Vector3(0.25, -0.7, -0.65).normalized(), Vector3.UP), Vector3.ZERO)
	fill.light_color = (palette["sky_glow"] as Color).lerp(Color.WHITE, 0.25)
	fill.light_energy = 0.2
	fill.shadow_enabled = false
	add_child(fill)


func _build_water() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(230.0, 230.0)
	plane.subdivide_width = 96
	plane.subdivide_depth = 96
	plane.center_offset = Vector3(0.0, 0.0, -18.0)
	_water_mesh = plane
	water_mat = ShaderMaterial.new()
	water_mat.shader = WATER_SHADER
	water_mat.set_shader_parameter("deep_color", palette["water_deep"])
	water_mat.set_shader_parameter("shallow_color", palette["water_shallow"])
	water_mat.set_shader_parameter("sky_color", palette["water_sky"])
	water_mat.set_shader_parameter("moon_dir", (palette["moon_dir"] as Vector3).normalized())
	water_mat.set_shader_parameter("moon_color", palette["moon_color"])
	water_mat.set_shader_parameter("moon_glitter", palette["water_glitter"])
	water_mat.set_shader_parameter("wave_height", 0.085 * float(palette["water_wave"]))
	water_mat.set_shader_parameter("wave_speed", 0.78)
	water_mat.set_shader_parameter("detail_normal", 0.42)
	water_mat.set_shader_parameter("roughness", 0.1)
	water_mat.set_shader_parameter("aurora_tint", float(palette["aurora"]) * 0.9)
	water_mat.set_shader_parameter("aurora_color", palette["aurora_a"])
	var water := MeshInstance3D.new()
	water.name = "LakeWater"
	water.mesh = plane
	water.material_override = water_mat
	water.position = Vector3(0, 0, 0)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)


# -----------------------------------------------------------------------------
# Terrain, mountains, forest
# -----------------------------------------------------------------------------

func shore_radius(angle: float) -> float:
	return 32.0 + 1.8 * sin(angle * 3.0 + 0.9) + 1.2 * sin(angle * 6.0 + 0.3) + 0.7 * sin(angle * 9.0 + 1.7)


func terrain_height(x: float, z: float) -> float:
	var dx: float = x - LAKE_CENTER.x
	var dz: float = z - LAKE_CENTER.y
	var d: float = sqrt(dx * dx + dz * dz)
	var a: float = atan2(dz, dx)
	var sr: float = shore_radius(a)
	if d <= sr - 0.5:
		return -0.75 - (sr - 0.5 - d) * 0.055
	var t: float = smoothstep(sr - 0.5, sr + 2.2, d)
	var n: float = noise.get_noise_2d(x * 1.7, z * 1.7) * 0.5 + 0.5
	var h: float = lerpf(-0.75, 0.95 + 0.6 * n, t)
	# Rolling forested hills rise after a small beach shelf.
	var hill_t: float = smoothstep(sr + 3.0, sr + 50.0, d)
	var hills: float = noise.get_noise_2d(x * 0.55 + 100.0, z * 0.55 - 60.0) * 0.5 + 0.5
	var ridges: float = noise.get_noise_2d(x * 0.22 - 40.0, z * 0.22 + 20.0) * 0.5 + 0.5
	h += hill_t * (2.0 + hills * 9.0 + ridges * 13.0)
	h += smoothstep(sr + 2.0, sr + 8.0, d) * noise.get_noise_2d(x * 3.1, z * 3.1) * 0.28
	return h


func wave_height(x: float, z: float) -> float:
	var t: float = world_time * 0.78
	var h: float = sin(x * 0.31 + t * 0.85) * 0.42 + sin(z * 0.27 - t * 0.7) * 0.38 + sin((x + z) * 0.53 + t * 1.25) * 0.2
	return h * 0.085 * float(palette.get("water_wave", 1.0))


func _build_terrain() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 116
	var nz := 112
	var x0 := -98.0
	var x1 := 98.0
	var z0 := -128.0
	var z1 := 72.0
	var dx := (x1 - x0) / float(nx)
	var dz := (z1 - z0) / float(nz)
	var heights: Array = []
	var colors: Array = []
	var tint: Color = palette.get("terrain_tint", Color.WHITE)
	for iz in range(nz + 1):
		var hrow: Array = []
		var crow: Array = []
		for ix in range(nx + 1):
			var x: float = x0 + dx * float(ix)
			var z: float = z0 + dz * float(iz)
			var h: float = terrain_height(x, z)
			hrow.append(h)
			crow.append(_terrain_color(x, z, h, tint))
		heights.append(hrow)
		colors.append(crow)
	for iz in range(nz + 1):
		for ix in range(nx + 1):
			var x: float = x0 + dx * float(ix)
			var z: float = z0 + dz * float(iz)
			var i_l: int = maxi(ix - 1, 0)
			var i_r: int = mini(ix + 1, nx)
			var i_d: int = maxi(iz - 1, 0)
			var i_u: int = mini(iz + 1, nz)
			var hl: float = heights[iz][i_l]
			var hr: float = heights[iz][i_r]
			var hd: float = heights[i_d][ix]
			var hu: float = heights[i_u][ix]
			var nrm := Vector3(hl - hr, dx * 2.0, hd - hu).normalized()
			st.set_color(colors[iz][ix])
			st.set_normal(nrm)
			st.set_uv(Vector2(float(ix) / float(nx) * 30.0, float(iz) / float(nz) * 30.0))
			st.add_vertex(Vector3(x, heights[iz][ix], z))
	for iz in range(nz):
		for ix in range(nx):
			var a_i := iz * (nx + 1) + ix
			var b_i := a_i + 1
			var c_i := a_i + (nx + 1)
			var d_i := c_i + 1
			st.add_index(a_i)
			st.add_index(c_i)
			st.add_index(b_i)
			st.add_index(b_i)
			st.add_index(c_i)
			st.add_index(d_i)
	st.generate_tangents()
	var terrain_mat_local := ShaderMaterial.new()
	terrain_mat_local.shader = TERRAIN_SHADER
	terrain_mat_local.set_shader_parameter("tint", Color.WHITE)
	terrain_mat_local.set_shader_parameter("brightness", 1.0)
	terrain_mat = terrain_mat_local
	var mi := MeshInstance3D.new()
	mi.name = "Terrain"
	mi.mesh = st.commit()
	mi.material_override = terrain_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mi)


func _terrain_color(x: float, z: float, h: float, tint: Color) -> Color:
	var n: float = noise.get_noise_2d(x * 4.0 + 9.0, z * 4.0) * 0.5 + 0.5
	var fine: float = noise.get_noise_2d(x * 11.0, z * 11.0 + 4.0) * 0.5 + 0.5
	var c: Color
	if h < 0.02:
		c = Color(0.12, 0.16, 0.17).lerp(Color(0.09, 0.1, 0.11), fine)
	elif h < 0.55:
		c = Color(0.36, 0.34, 0.3).lerp(Color(0.24, 0.25, 0.24), n)
	elif h < 2.4:
		c = Color(0.09, 0.16, 0.11).lerp(Color(0.13, 0.2, 0.1), n) * (0.85 + 0.25 * fine)
	elif h < 7.0:
		c = Color(0.08, 0.14, 0.1).lerp(Color(0.14, 0.15, 0.12), n) * (0.82 + 0.22 * fine)
	else:
		c = Color(0.2, 0.23, 0.27).lerp(Color(0.32, 0.34, 0.38), smoothstep(9.0, 16.0, h)) * (0.9 + 0.15 * fine)
	c.a = 1.0
	return Color(c.r * tint.r, c.g * tint.g, c.b * tint.b)


func _build_mountains() -> void:
	_add_mountain_ridge(-155.0, 220.0, 36.0, 24.0, 1.0, 0.35)
	_add_mountain_ridge(-190.0, 290.0, 52.0, 34.0, 2.2, 0.5)


func _add_mountain_ridge(z: float, width: float, base_h: float, amp: float, phase: float, fog_mix: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols := 72
	var top_col: Color = (palette["sky_glow"] as Color).lerp(palette["moon_color"], 0.35) * 0.6
	var bottom_col: Color = (palette["sky_horizon"] as Color) * 0.55
	var rows := 5
	var xs: Array = []
	var hs: Array = []
	for i in range(cols + 1):
		var u := float(i) / float(cols)
		var x := lerpf(-width * 0.5, width * 0.5, u)
		var peak := absf(sin(u * 9.3 + phase)) * 0.55 + absf(sin(u * 21.7 + phase * 2.1)) * 0.28 + noise.get_noise_1d(u * 900.0 + phase * 70.0) * 0.25
		var envelope := 0.45 + 0.55 * sin(clampf(u * 1.15, 0.0, 1.0) * PI)
		var h := base_h + amp * (0.25 + peak) * envelope
		xs.append(x)
		hs.append(h)
	for i in range(cols + 1):
		for r in range(rows + 1):
			var v := float(r) / float(rows)
			var y := lerpf(-4.0, hs[i], v)
			var c := bottom_col.lerp(top_col, pow(v, 1.3))
			# moonlit dusting on the highest peaks
			c = c.lerp((palette["moon_color"] as Color) * 0.55, smoothstep(0.72, 1.0, v) * smoothstep(50.0, 86.0, hs[i]) * 0.35)
			st.set_color(c)
			st.set_normal(Vector3(0, 0.2, 1).normalized())
			st.set_uv(Vector2(float(i) / cols, v))
			st.add_vertex(Vector3(xs[i], y, z + 6.0 * v))
	for i in range(cols):
		for r in range(rows):
			var a_i := i * (rows + 1) + r
			var b_i := (i + 1) * (rows + 1) + r
			var c_i := a_i + 1
			var d_i := b_i + 1
			st.add_index(a_i)
			st.add_index(c_i)
			st.add_index(b_i)
			st.add_index(b_i)
			st.add_index(c_i)
			st.add_index(d_i)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mat.metallic = 0.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var mi := MeshInstance3D.new()
	mi.name = "MountainRidge"
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _make_pine_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 7
	# Trunk
	var trunk_bottom := Color(0.16, 0.1, 0.07)
	var trunk_top := Color(0.24, 0.15, 0.09)
	for j in range(sides):
		var a0 := TAU * float(j) / float(sides)
		var a1 := TAU * float(j + 1) / float(sides)
		var b0 := Vector3(cos(a0) * 0.17, 0.0, sin(a0) * 0.17)
		var b1 := Vector3(cos(a1) * 0.17, 0.0, sin(a1) * 0.17)
		var t0 := Vector3(cos(a0) * 0.09, 2.2, sin(a0) * 0.09)
		var t1 := Vector3(cos(a1) * 0.09, 2.2, sin(a1) * 0.09)
		var n0 := Vector3(cos(a0), 0.15, sin(a0)).normalized()
		var n1 := Vector3(cos(a1), 0.15, sin(a1)).normalized()
		_add_colored_tri(st, b0, t0, b1, trunk_bottom, trunk_top, trunk_bottom, n0, n0, n1)
		_add_colored_tri(st, b1, t0, t1, trunk_bottom, trunk_top, trunk_top, n1, n0, n1)
	# Foliage tiers
	var tiers := [
		[1.0, 2.7, 2.1, Color(0.06, 0.13, 0.09), Color(0.08, 0.17, 0.11)],
		[2.0, 2.45, 1.95, Color(0.055, 0.125, 0.085), Color(0.075, 0.165, 0.105)],
		[3.0, 2.1, 1.75, Color(0.06, 0.135, 0.09), Color(0.085, 0.18, 0.115)],
		[4.0, 1.7, 1.5, Color(0.065, 0.145, 0.1), Color(0.1, 0.2, 0.135)],
		[5.0, 1.25, 1.3, Color(0.075, 0.16, 0.11), Color(0.12, 0.22, 0.15)],
	]
	for ti in range(tiers.size()):
		var tier: Array = tiers[ti]
		var base_y: float = tier[0]
		var radius: float = tier[1]
		var height: float = tier[2]
		var c_bot: Color = tier[3]
		var c_top: Color = tier[4]
		var apex := Vector3(0.0, base_y + height, 0.0)
		for j in range(sides):
			var a0 := TAU * float(j) / float(sides) + float(ti) * 0.35
			var a1 := TAU * float(j + 1) / float(sides) + float(ti) * 0.35
			var rim0 := Vector3(cos(a0) * radius, base_y, sin(a0) * radius)
			var rim1 := Vector3(cos(a1) * radius, base_y - 0.12, sin(a1) * radius)
			var n0 := Vector3(cos(a0), radius / height * 0.9, sin(a0)).normalized()
			var n1 := Vector3(cos(a1), radius / height * 0.9, sin(a1)).normalized()
			_add_colored_tri(st, rim0, apex, rim1, c_bot, c_top, c_bot, n0, n0, n1)
	return st.commit()


func _add_colored_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color, na: Vector3, nb: Vector3, nc: Vector3) -> void:
	st.set_color(ca)
	st.set_normal(na)
	st.add_vertex(a)
	st.set_color(cb)
	st.set_normal(nb)
	st.add_vertex(b)
	st.set_color(cc)
	st.set_normal(nc)
	st.add_vertex(c)


func _make_reed_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blade_col := Color(0.1, 0.19, 0.12)
	var blade_tip := Color(0.17, 0.26, 0.14)
	var brown := Color(0.26, 0.16, 0.08)
	for i in range(8):
		var ang := float(i) * 2.4
		var spread := 0.15 + 0.12 * sin(float(i) * 3.1)
		var h := 1.1 + 0.75 * absf(sin(float(i) * 1.7 + 0.4))
		var dir := Vector3(cos(ang) * spread, 1.0, sin(ang) * spread).normalized()
		var perp := Vector3(-sin(ang), 0.0, cos(ang)) * 0.035
		var base := Vector3(cos(ang) * 0.1, 0.0, sin(ang) * 0.1)
		var mid := base + dir * (h * 0.55) + Vector3(cos(ang) * 0.08, 0, sin(ang) * 0.08)
		var tip := base + dir * h + Vector3(cos(ang) * 0.26, 0, sin(ang) * 0.26)
		var n := Vector3(cos(ang), 0.3, sin(ang)).normalized()
		st.set_color(blade_col); st.set_normal(n); st.add_vertex(base - perp)
		st.set_color(blade_tip); st.set_normal(n); st.add_vertex(mid)
		st.set_color(blade_col); st.set_normal(n); st.add_vertex(base + perp)
		st.set_color(blade_col); st.set_normal(n); st.add_vertex(base + perp)
		st.set_color(blade_tip); st.set_normal(n); st.add_vertex(mid)
		st.set_color(blade_tip); st.set_normal(n); st.add_vertex(tip)
	# Cattail stalks
	for k in range(3):
		var ang := float(k) * 2.1 + 0.5
		var bx := cos(ang) * 0.16
		var bz := sin(ang) * 0.16
		var h := 1.5 + 0.35 * float(k)
		var top := Vector3(bx + cos(ang) * 0.08, h, bz + sin(ang) * 0.08)
		var base := Vector3(bx, 0.0, bz)
		for j in range(4):
			var a0 := TAU * float(j) / 4.0
			var a1 := TAU * float(j + 1) / 4.0
			var off0 := Vector3(cos(a0), 0, sin(a0)) * 0.022
			var off1 := Vector3(cos(a1), 0, sin(a1)) * 0.022
			var n := Vector3(cos(a0), 0.2, sin(a0)).normalized()
			st.set_color(blade_col); st.set_normal(n); st.add_vertex(base + off0)
			st.set_color(blade_col); st.set_normal(n); st.add_vertex(top + off0)
			st.set_color(blade_col); st.set_normal(n); st.add_vertex(base + off1)
			st.set_color(blade_col); st.set_normal(n); st.add_vertex(base + off1)
			st.set_color(blade_col); st.set_normal(n); st.add_vertex(top + off0)
			st.set_color(blade_col); st.set_normal(n); st.add_vertex(top + off1)
		# cattail head
		var head_base := top - Vector3(cos(ang) * 0.0, 0.38, 0.0)
		var head_top := top - Vector3(cos(ang) * 0.0, 0.1, 0.0)
		for j in range(5):
			var a0 := TAU * float(j) / 5.0
			var a1 := TAU * float(j + 1) / 5.0
			var r := 0.06
			var p00 := head_base + Vector3(cos(a0) * r, 0, sin(a0) * r)
			var p01 := head_base + Vector3(cos(a1) * r, 0, sin(a1) * r)
			var p10 := head_top + Vector3(cos(a0) * r * 0.85, 0, sin(a0) * r * 0.85)
			var p11 := head_top + Vector3(cos(a1) * r * 0.85, 0, sin(a1) * r * 0.85)
			var n := Vector3(cos(a0), 0.1, sin(a0)).normalized()
			st.set_color(brown); st.set_normal(n); st.add_vertex(p00)
			st.set_color(brown); st.set_normal(n); st.add_vertex(p10)
			st.set_color(brown); st.set_normal(n); st.add_vertex(p01)
			st.set_color(brown); st.set_normal(n); st.add_vertex(p01)
			st.set_color(brown); st.set_normal(n); st.add_vertex(p10)
			st.set_color(brown); st.set_normal(n); st.add_vertex(p11)
	return st.commit()


func _build_forest() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210 + int(location_id.hash() % 1000)
	if _tree_mesh_cache == null:
		_tree_mesh_cache = _make_pine_mesh()
	# Trees
	var tree_transforms: Array = []
	var attempts := 0
	while tree_transforms.size() < 300 and attempts < 5000:
		attempts += 1
		var x := rng.randf_range(-86.0, 86.0)
		var z := rng.randf_range(-112.0, 58.0)
		var dx := x - LAKE_CENTER.x
		var dz := z - LAKE_CENTER.y
		var d := sqrt(dx * dx + dz * dz)
		var a := atan2(dz, dx)
		var sr := shore_radius(a)
		if d < sr + 2.2:
			continue
		if absf(x) < 4.6 and z > 5.0:
			continue
		var h := terrain_height(x, z)
		if h < 0.55:
			continue
		# Keep the view window over the lake open: fewer trees directly behind dock.
		if z > 4.0 and absf(x) < 9.0 and rng.randf() < 0.6:
			continue
		var s := rng.randf_range(0.85, 1.9)
		if d < sr + 9.0:
			s = rng.randf_range(0.75, 1.45)
		var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s * rng.randf_range(0.85, 1.15), s * rng.randf_range(0.9, 1.25), s * rng.randf_range(0.85, 1.15)))
		tree_transforms.append(Transform3D(basis, Vector3(x, h - 0.12, z)))
	# Hand-placed framing pines just outside the dock approach.
	for p in [Vector3(-7.6, 0, 8.8), Vector3(-5.8, 0, 10.6), Vector3(7.4, 0, 9.2), Vector3(9.8, 0, 11.5), Vector3(11.0, 0, 8.2), Vector3(-10.5, 0, 11.0)]:
		var hh := terrain_height(p.x, p.z)
		var ss := rng.randf_range(1.25, 1.65)
		var bb := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(ss, ss * 1.1, ss))
		tree_transforms.append(Transform3D(bb, Vector3(p.x, maxf(hh, 0.35) - 0.1, p.z)))
	var tree_mat := StandardMaterial3D.new()
	tree_mat.vertex_color_use_as_albedo = true
	tree_mat.albedo_color = palette["tree_tint"]
	tree_mat.roughness = 0.96
	tree_mat.metallic = 0.0
	tree_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	tree_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var trees := MeshKit.make_multimesh(_tree_mesh_cache, tree_mat, tree_transforms, "PineForest")
	trees.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(trees)

	# Reeds and cattails along the shoreline.
	if _reed_mesh_cache == null:
		_reed_mesh_cache = _make_reed_mesh()
	var reed_transforms: Array = []
	var r_attempts := 0
	while reed_transforms.size() < 190 and r_attempts < 3000:
		r_attempts += 1
		var a := rng.randf_range(0.0, TAU)
		var sr := shore_radius(a)
		var d := sr + rng.randf_range(-0.9, 1.15)
		var x := LAKE_CENTER.x + cos(a) * d
		var z := LAKE_CENTER.y + sin(a) * d
		if absf(x) < 3.4 and z > -1.0:
			continue
		if z < -40.0 and rng.randf() < 0.5:
			continue
		# cluster reeds: accept more often in a handful of coves
		var coves := pow(maxf(0.0, sin(a * 4.0 + 0.7)), 3.0)
		if rng.randf() > 0.22 + coves * 0.78:
			continue
		var gy := terrain_height(x, z)
		var sy := rng.randf_range(0.8, 1.6)
		var sxz := rng.randf_range(0.85, 1.45)
		var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sxz, sy, sxz))
		reed_transforms.append(Transform3D(basis, Vector3(x, clampf(gy, -0.5, 0.15), z)))
	var reed_mat := StandardMaterial3D.new()
	reed_mat.vertex_color_use_as_albedo = true
	reed_mat.albedo_color = palette["tree_tint"].lerp(Color.WHITE, 0.3)
	reed_mat.roughness = 0.9
	reed_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var reeds := MeshKit.make_multimesh(_reed_mesh_cache, reed_mat, reed_transforms, "Reeds")
	reeds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(reeds)

	# Shoreline rocks and boulders.
	var rock_mesh := SphereMesh.new()
	rock_mesh.radius = 0.5
	rock_mesh.height = 0.8
	rock_mesh.radial_segments = 7
	rock_mesh.rings = 5
	var rock_mat := StandardMaterial3D.new()
	rock_mat.albedo_color = Color(0.26, 0.28, 0.31)
	rock_mat.roughness = 0.95
	rock_mat.metallic = 0.0
	var rock_transforms: Array = []
	for i in range(54):
		var a := rng.randf_range(0.0, TAU)
		var sr := shore_radius(a)
		var d := sr + rng.randf_range(-0.6, 3.4)
		var x := LAKE_CENTER.x + cos(a) * d
		var z := LAKE_CENTER.y + sin(a) * d
		if absf(x) < 3.4 and z > 0.0:
			continue
		var gy := terrain_height(x, z)
		var s := rng.randf_range(0.35, 1.15)
		var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s * rng.randf_range(0.9, 1.7), s * rng.randf_range(0.6, 1.1), s * rng.randf_range(0.8, 1.4)))
		rock_transforms.append(Transform3D(basis, Vector3(x, maxf(gy, -0.25) + 0.08, z)))
	# Hero boulders that frame the lake.
	for p in [[-10.5, -5.2, 1.55], [-12.0, -7.0, 1.05], [12.6, -9.5, 1.45], [10.8, -8.2, 0.85], [-7.8, -14.0, 1.25], [6.5, -22.0, 1.3]]:
		rock_transforms.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(float(p[2]) * 1.3, float(p[2]) * 0.9, float(p[2]) * 1.1)), Vector3(float(p[0]), 0.1, float(p[1]))))
	var rocks := MeshKit.make_multimesh(rock_mesh, rock_mat, rock_transforms, "ShoreRocks")
	rocks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(rocks)

	# Lily pads in the shallows.
	var pad_mesh := _make_lily_pad_mesh()
	var pad_mat := StandardMaterial3D.new()
	pad_mat.albedo_color = Color(0.1, 0.22, 0.13)
	pad_mat.roughness = 0.65
	pad_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var pad_transforms: Array = []
	for center_v in [Vector2(-12.5, -6.0), Vector2(13.8, -10.5), Vector2(-17.5, -15.0), Vector2(9.0, -20.5), Vector2(-6.0, -9.0)]:
		var center: Vector2 = center_v
		for k in range(8):
			var ang := rng.randf_range(0.0, TAU)
			var rad := rng.randf_range(0.0, 1.9)
			var px := center.x + cos(ang) * rad
			var pz := center.y + sin(ang) * rad
			if Vector2(px, pz).distance_to(LAKE_CENTER) > shore_radius(atan2(pz - LAKE_CENTER.y, px)) - 1.8:
				continue
			var s := rng.randf_range(0.32, 0.72)
			pad_transforms.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, 1.0, s)), Vector3(px, 0.05 + rng.randf_range(0.0, 0.02), pz)))
	var pads := MeshKit.make_multimesh(pad_mesh, pad_mat, pad_transforms, "LilyPads")
	pads.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pads)


func _make_lily_pad_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 12
	var r := 0.5
	var notch := 0.45
	for i in range(segs):
		var a0 := lerpf(notch, TAU - notch, float(i) / float(segs))
		var a1 := lerpf(notch, TAU - notch, float(i + 1) / float(segs))
		var p0 := Vector3(cos(a0) * r, 0.0, sin(a0) * r)
		var p1 := Vector3(cos(a1) * r, 0.0, sin(a1) * r)
		var c0 := Color(0.09, 0.2, 0.12)
		var c1 := Color(0.14, 0.27, 0.15)
		st.set_color(c0); st.set_normal(Vector3.UP); st.add_vertex(Vector3.ZERO)
		st.set_color(c1); st.set_normal(Vector3.UP); st.add_vertex(p0)
		st.set_color(c1); st.set_normal(Vector3.UP); st.add_vertex(p1)
	return st.commit()


# -----------------------------------------------------------------------------
# Dock, lantern, props
# -----------------------------------------------------------------------------

func _add_dock_plank(root: Node3D, pos: Vector3, size: Vector3, mat: Material, yaw: float = 0.0) -> void:
	var b := MeshKit.box(size, mat, pos)
	b.rotation.y = yaw
	root.add_child(b)


func _build_dock() -> void:
	var root := Node3D.new()
	root.name = "Dock"
	add_child(root)
	var wood: Color = palette["wood_tint"]
	var mat_wood := MeshKit.std_mat(wood, 0.0, 0.82)
	var mat_wood_light := MeshKit.std_mat(wood.lightened(0.09), 0.0, 0.78)
	var mat_wood_dark := MeshKit.std_mat(wood.darkened(0.38), 0.0, 0.86)
	var mat_beam := MeshKit.std_mat(wood.darkened(0.52), 0.0, 0.9)
	var mat_metal := MeshKit.std_mat(Color(0.12, 0.13, 0.15), 0.75, 0.38)
	var mat_rope := MeshKit.std_mat(Color(0.56, 0.45, 0.3), 0.0, 0.95)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4411

	# Walkway planks
	var z := 10.35
	while z > -0.78:
		var y := 0.66 - 0.045 + rng.randf_range(-0.008, 0.008)
		var m: Material = mat_wood if rng.randf() > 0.34 else mat_wood_light
		if rng.randf() < 0.12:
			m = mat_wood_dark
		_add_dock_plank(root, Vector3(rng.randf_range(-0.025, 0.025), y, z), Vector3(2.45, 0.09, 0.405), m, rng.randf_range(-0.012, 0.012))
		z -= 0.44
	# T-head planks (wider platform)
	z = -1.08
	while z > -3.72:
		var y := 0.66 - 0.045 + rng.randf_range(-0.008, 0.008)
		var m: Material = mat_wood if rng.randf() > 0.4 else mat_wood_light
		_add_dock_plank(root, Vector3(rng.randf_range(-0.02, 0.02), y, z), Vector3(5.35, 0.09, 0.42), m, rng.randf_range(-0.008, 0.008))
		z -= 0.45

	# Support beams
	root.add_child(MeshKit.box(Vector3(0.16, 0.22, 11.4), mat_beam, Vector3(-0.88, 0.49, 4.8), "BeamL"))
	root.add_child(MeshKit.box(Vector3(0.16, 0.22, 11.4), mat_beam, Vector3(0.88, 0.49, 4.8), "BeamR"))
	root.add_child(MeshKit.box(Vector3(5.25, 0.22, 0.17), mat_beam, Vector3(0, 0.49, -1.3), "CrossBeamA"))
	root.add_child(MeshKit.box(Vector3(5.25, 0.22, 0.17), mat_beam, Vector3(0, 0.49, -3.3), "CrossBeamB"))

	# Piles
	for pz in [-3.42, -1.25, 0.9, 3.1, 5.3, 7.5, 9.7]:
		for sx in [-1.04, 1.04]:
			root.add_child(MeshKit.cylinder(0.1, 0.12, 2.0, mat_beam, Vector3(sx, -0.14, pz), 10, "Pile"))
			# rope wrap near the top of some piles
			if rng.randf() < 0.6:
				var wrap := MeshKit.cylinder(0.122, 0.128, 0.13, mat_rope, Vector3(sx, 0.74, pz), 10, "RopeWrap")
				root.add_child(wrap)
	for sx in [-2.48, 2.48]:
		for pz in [-3.42, -1.25]:
			root.add_child(MeshKit.cylinder(0.1, 0.13, 2.0, mat_beam, Vector3(sx, -0.14, pz), 10, "CornerPile"))
			root.add_child(MeshKit.cylinder(0.128, 0.134, 0.14, mat_rope, Vector3(sx, 0.74, pz), 10, "CornerWrap"))

	# Two old lantern posts on the T-head.
	_add_lantern_post(root, Vector3(-2.32, 0, -3.38), 1.0, 1.0, mat_beam, mat_metal)
	_add_lantern_post(root, Vector3(2.32, 0, -3.38), -1.0, 0.94, mat_beam, mat_metal)

	# Life ring on the left post.
	var ring_mat := MeshKit.std_mat(Color(0.82, 0.25, 0.14), 0.0, 0.6, Color(0.82, 0.25, 0.14), 0.12)
	var torus := TorusMesh.new()
	torus.inner_radius = 0.19
	torus.outer_radius = 0.3
	torus.rings = 20
	torus.ring_segments = 10
	var ring := MeshInstance3D.new()
	ring.mesh = torus
	ring.material_override = ring_mat
	ring.position = Vector3(-2.32, 1.86, -3.24)
	ring.rotation.x = PI * 0.5
	root.add_child(ring)
	var band_mat := MeshKit.std_mat(Color(0.92, 0.9, 0.84), 0.0, 0.65)
	for k in range(4):
		var a := PI * 0.25 + float(k) * PI * 0.5
		var band := MeshKit.box(Vector3(0.09, 0.115, 0.09), band_mat, Vector3(-2.32 + cos(a) * 0.245, 1.86 + sin(a) * 0.245, -3.235), "RingBand")
		band.rotation.z = a + PI * 0.5
		root.add_child(band)
	root.add_child(MeshKit.rope([Vector3(-2.32, 2.14, -3.29), Vector3(-2.32, 2.3, -3.3), Vector3(-2.32, 2.42, -3.34)], 0.022, mat_rope))

	# A wooden bucket on the left, a tackle crate and thermos on the right.
	var bucket := Node3D.new()
	bucket.name = "Bucket"
	bucket.position = Vector3(-0.98, 0.66, 1.85)
	var bucket_wood := MeshKit.std_mat(wood.darkened(0.18), 0.0, 0.85)
	var bucket_profile := [Vector2(0.13, 0.0), Vector2(0.165, 0.04), Vector2(0.19, 0.34), Vector2(0.195, 0.36), Vector2(0.17, 0.36), Vector2(0.145, 0.03)]
	var bucket_mesh := MeshKit.lathe(bucket_profile, 16)
	var bucket_mi := MeshInstance3D.new()
	bucket_mi.mesh = bucket_mesh
	bucket_mi.material_override = bucket_wood
	bucket.add_child(bucket_mi)
	# Metal hoops as proper rings so the bucket stays open at the top.
	for hoop in [[0.181, 0.206, 0.352, "BucketHoopTop"], [0.168, 0.192, 0.085, "BucketHoopLow"]]:
		var hoop_mesh := TorusMesh.new()
		hoop_mesh.inner_radius = float(hoop[0])
		hoop_mesh.outer_radius = float(hoop[1])
		hoop_mesh.rings = 20
		hoop_mesh.ring_segments = 6
		var hoop_mi := MeshInstance3D.new()
		hoop_mi.mesh = hoop_mesh
		hoop_mi.material_override = mat_metal
		hoop_mi.position = Vector3(0, float(hoop[2]), 0)
		hoop_mi.name = str(hoop[3])
		bucket.add_child(hoop_mi)
	var water_disc := MeshKit.cylinder(0.15, 0.15, 0.01, MeshKit.std_mat(Color(0.04, 0.1, 0.13), 0.15, 0.18), Vector3(0, 0.26, 0), 14, "BucketWater")
	bucket.add_child(water_disc)
	root.add_child(bucket)

	var crate := Node3D.new()
	crate.name = "TackleCrate"
	crate.position = Vector3(0.96, 0.66, 1.8)
	crate.rotation.y = 0.25
	crate.add_child(MeshKit.box(Vector3(0.56, 0.34, 0.4), mat_wood_dark, Vector3(0, 0.17, 0), "Box"))
	crate.add_child(MeshKit.box(Vector3(0.6, 0.06, 0.44), mat_wood_light, Vector3(0, 0.36, 0), "Lid"))
	for sx in [-0.24, 0.24]:
		crate.add_child(MeshKit.box(Vector3(0.05, 0.36, 0.44), mat_metal, Vector3(sx, 0.19, 0), "Strap"))
	crate.add_child(MeshKit.box(Vector3(0.34, 0.035, 0.05), mat_metal, Vector3(0, 0.41, 0), "Handle"))
	var thermos_mat := MeshKit.std_mat(Color(0.13, 0.3, 0.23), 0.35, 0.35)
	var thermos_pos := Vector3(-0.12, 0.39, 0.02)
	crate.add_child(MeshKit.cylinder(0.058, 0.062, 0.25, thermos_mat, thermos_pos + Vector3(0, 0.125, 0), 12, "Thermos"))
	crate.add_child(MeshKit.cylinder(0.064, 0.064, 0.055, mat_metal, thermos_pos + Vector3(0, 0.265, 0), 12, "ThermosCup"))
	root.add_child(crate)

	# A coil of spare rope.
	var coil: Array = []
	for k in range(22):
		var a := float(k) / 21.0 * TAU * 2.2
		coil.append(Vector3(-0.6 + cos(a) * (0.15 + 0.035 * sin(a * 1.3)), 0.685 + 0.012 * float(k) / 21.0, 4.15 + sin(a) * 0.13))
	root.add_child(MeshKit.rope(coil, 0.018, mat_rope))

	# A little handwritten-style sign plate on a post (visual flavour, no text).
	var sign := Node3D.new()
	sign.position = Vector3(-1.05, 0.66, 6.8)
	root.add_child(sign)


func _add_lantern_post(root: Node3D, base: Vector3, arm_dir: float, l_scale: float, mat_beam: Material, mat_metal: Material) -> void:
	# Vertical post
	var post := MeshKit.cylinder(0.065, 0.088, 3.5, mat_beam, base + Vector3(0, 1.05, 0), 10, "LanternPost")
	root.add_child(post)
	# angled brace + arm
	var arm_y := 2.64
	var arm_tip_x := base.x + arm_dir * 0.42
	root.add_child(MeshKit.box(Vector3(0.5, 0.055, 0.065), mat_metal, Vector3(base.x + arm_dir * 0.2, arm_y, base.z), "LanternArm"))
	var brace := MeshKit.cylinder(0.03, 0.03, 0.55, mat_metal, Vector3(base.x + arm_dir * 0.16, arm_y - 0.25, base.z), 8, "Brace")
	brace.rotation.z = arm_dir * 0.75
	root.add_child(brace)
	root.add_child(MeshKit.cylinder(0.07, 0.07, 0.04, mat_metal, base + Vector3(0, 2.8, 0), 10, "PostCap"))
	# Short chain
	root.add_child(MeshKit.cylinder(0.012, 0.012, 0.24, mat_metal, Vector3(arm_tip_x, arm_y - 0.12, base.z), 6, "LanternChain"))

	var lantern := _make_lantern(palette["lantern_color"], l_scale)
	lantern.position = Vector3(arm_tip_x, arm_y - 0.2 - 0.21 * l_scale, base.z)
	lantern.name = "Lantern"
	root.add_child(lantern)
	# Warm pool reflection on the water.
	var col: Color = palette["lantern_color"]
	_add_reflection(base.x + arm_dir * 0.98, base.z - 0.08, col, 0.6 if arm_dir > 0.0 else 0.4, 0.52, 9.0)
	lanterns.append({"node": lantern, "phase": rng_phase(base.x), "energy": float(palette["lantern_energy"]) * l_scale})


func rng_phase(seed_val: float) -> float:
	return fposmod(seed_val * 12.9898, TAU)


func _make_lantern(color: Color, l_scale: float) -> Node3D:
	var lantern := Node3D.new()
	lantern.scale = Vector3.ONE * l_scale
	var mat_iron := MeshKit.std_mat(Color(0.09, 0.095, 0.11), 0.8, 0.36)
	var mat_brass := MeshKit.std_mat(Color(0.45, 0.33, 0.16), 0.75, 0.32)
	# cap
	var cap_profile := [Vector2(0.185, 0.13), Vector2(0.19, 0.145), Vector2(0.16, 0.175), Vector2(0.09, 0.205), Vector2(0.045, 0.235), Vector2(0.05, 0.255), Vector2(0.0, 0.27)]
	var cap := MeshInstance3D.new()
	cap.mesh = MeshKit.lathe(cap_profile, 12)
	cap.material_override = mat_iron
	lantern.add_child(cap)
	# base
	var base_profile := [Vector2(0.0, -0.25), Vector2(0.12, -0.245), Vector2(0.185, -0.22), Vector2(0.195, -0.19), Vector2(0.16, -0.175), Vector2(0.125, -0.17)]
	var base_mi := MeshInstance3D.new()
	base_mi.mesh = MeshKit.lathe(base_profile, 12)
	base_mi.material_override = mat_brass
	lantern.add_child(base_mi)
	# glass
	var glass_profile := [Vector2(0.105, -0.17), Vector2(0.14, -0.11), Vector2(0.158, -0.02), Vector2(0.155, 0.06), Vector2(0.13, 0.12), Vector2(0.1, 0.145)]
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = color * 0.55
	glass_mat.roughness = 0.15
	glass_mat.metallic = 0.0
	glass_mat.emission_enabled = true
	glass_mat.emission = color
	glass_mat.emission_energy_multiplier = 1.85
	var glass := MeshInstance3D.new()
	glass.mesh = MeshKit.lathe(glass_profile, 14)
	glass.material_override = glass_mat
	lantern.add_child(glass)
	# iron frame ribs
	for k in range(4):
		var a := PI * 0.25 + float(k) * PI * 0.5
		var rib := MeshKit.box(Vector3(0.022, 0.34, 0.022), mat_iron, Vector3(cos(a) * 0.15, -0.015, sin(a) * 0.15), "Rib")
		lantern.add_child(rib)
	# glowing core
	var core_mat := StandardMaterial3D.new()
	core_mat.albedo_color = color.lerp(Color.WHITE, 0.55)
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.emission_enabled = true
	core_mat.emission = color.lerp(Color.WHITE, 0.4)
	core_mat.emission_energy_multiplier = 3.0
	lantern.add_child(MeshKit.sphere(0.064, core_mat, Vector3(0, -0.01, 0), 10, 6, "Flame"))
	# top ring
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.045
	ring_mesh.outer_radius = 0.075
	ring_mesh.rings = 12
	ring_mesh.ring_segments = 6
	var ring := MeshInstance3D.new()
	ring.mesh = ring_mesh
	ring.material_override = mat_iron
	ring.position = Vector3(0, 0.3, 0)
	ring.rotation.x = PI * 0.5
	lantern.add_child(ring)
	# Light
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = float(palette["lantern_energy"])
	light.omni_range = float(palette["lantern_range"])
	light.omni_attenuation = 1.35
	light.light_specular = 0.5
	light.shadow_enabled = false
	light.position = Vector3(0, 0.0, 0)
	lantern.add_child(light)
	# soft halo quads
	_add_halo(lantern, Vector2(1.2, 1.2), color, 0.3)
	_add_halo(lantern, Vector2(3.4, 3.4), color, 0.085)
	return lantern


func _add_halo(parent: Node3D, size: Vector2, color: Color, alpha: float) -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.albedo_texture = _soft_tex
	mat.albedo_color = Color(color.r, color.g, color.b, alpha)
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.disable_receive_shadows = true
	mat.no_depth_test = false
	var quad := QuadMesh.new()
	quad.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _add_reflection(x: float, z: float, color: Color, strength: float, width: float, length: float) -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(width, length)
	var mat := ShaderMaterial.new()
	mat.shader = SOFT_GLOW_SHADER
	mat.set_shader_parameter("tint", Color(color.r, color.g, color.b, 1.0))
	mat.set_shader_parameter("strength", strength)
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.material_override = mat
	var dir := Vector2(CAMERA_HOME.x - x, CAMERA_HOME.z - z)
	dir = dir.normalized()
	mi.position = Vector3(x + dir.x * length * 0.44, 0.052, z + dir.y * length * 0.44)
	mi.rotation.y = atan2(dir.x, dir.y)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.name = "LightReflection"
	add_child(mi)


# -----------------------------------------------------------------------------
# Rowboat
# -----------------------------------------------------------------------------

func _build_boat() -> void:
	boat = Node3D.new()
	boat.name = "Rowboat"
	boat_base_pos = Vector3(3.72, 0.05, -2.05)
	boat.position = boat_base_pos
	boat.rotation.y = 0.09
	add_child(boat)
	var wood: Color = palette["wood_tint"]
	var hull_mat := StandardMaterial3D.new()
	hull_mat.vertex_color_use_as_albedo = true
	hull_mat.albedo_color = wood.lerp(Color(0.44, 0.25, 0.15), 0.32)
	hull_mat.roughness = 0.74
	hull_mat.metallic = 0.0
	hull_mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	hull_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Hull (outer + inner liner)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stations := 14
	var cross := 11
	var outer_grid: Array = []
	var inner_grid: Array = []
	for si in range(stations + 1):
		var u := float(si) / float(stations)
		var z := lerpf(-1.5, 1.55, u)
		var w := _boat_half_width(u)
		var top_y := 0.43 + 0.13 * u * u
		var bottom_y := -0.21 + 0.23 * smoothstep(0.68, 1.0, u) + 0.06 * (1.0 - smoothstep(0.0, 0.25, u))
		var row_o: Array = []
		var row_i: Array = []
		for ci in range(cross):
			var v := float(ci) / float(cross - 1) * 2.0 - 1.0
			var side_factor := absf(v)
			var x := v * w
			var y := bottom_y + (top_y - bottom_y) * pow(side_factor, 2.15)
			var outward := Vector3(signf(v) * (0.25 + 0.75 * absf(v)), -0.7 + 0.7 * pow(side_factor, 1.4), 0.0).normalized()
			var shade := lerpf(0.34, 0.9, pow(side_factor, 1.7))
			row_o.append({"p": Vector3(x, y, z), "n": outward, "c": Color(shade, shade, shade)})
			# inner liner: slightly narrower, warmer and brighter
			var ix := x * 0.87
			var iy := y + 0.03 + 0.02 * side_factor
			var ishade := lerpf(0.62, 0.92, pow(side_factor, 1.4))
			row_i.append({"p": Vector3(ix, iy, z), "n": -outward, "c": Color(ishade, ishade * 0.94, ishade * 0.84)})
		outer_grid.append(row_o)
		inner_grid.append(row_i)
	for si in range(stations):
		for ci in range(cross - 1):
			var a: Dictionary = outer_grid[si][ci]
			var b: Dictionary = outer_grid[si + 1][ci]
			var c: Dictionary = outer_grid[si][ci + 1]
			var d: Dictionary = outer_grid[si + 1][ci + 1]
			_emit_hull_tri(st, a, c, b)
			_emit_hull_tri(st, b, c, d)
	for si in range(stations):
		for ci in range(cross - 1):
			var a2: Dictionary = inner_grid[si][ci]
			var b2: Dictionary = inner_grid[si + 1][ci]
			var c2: Dictionary = inner_grid[si][ci + 1]
			var d2: Dictionary = inner_grid[si + 1][ci + 1]
			_emit_hull_tri(st, a2, c2, b2)
			_emit_hull_tri(st, b2, c2, d2)
	# Transom (stern)
	var stern: Array = outer_grid[0]
	for ci in range(cross - 1):
		_emit_hull_tri(st, stern[ci], stern[ci + 1], inner_grid[0][ci])
	st.generate_tangents()
	var hull_mi := MeshInstance3D.new()
	hull_mi.name = "Hull"
	hull_mi.mesh = st.commit()
	hull_mi.material_override = hull_mat
	boat.add_child(hull_mi)

	# Keel strip for a strong silhouette on the water.
	var keel_pts: Array = []
	var keel_radii: Array = []
	for si in range(stations + 1):
		var u := float(si) / float(stations)
		var z := lerpf(-1.5, 1.55, u)
		var bottom_y := -0.21 + 0.23 * smoothstep(0.68, 1.0, u) + 0.06 * (1.0 - smoothstep(0.0, 0.25, u))
		keel_pts.append(Vector3(0, bottom_y - 0.01, z))
		keel_radii.append(0.045)
	var keel := MeshInstance3D.new()
	keel.mesh = MeshKit.tube(keel_pts, keel_radii, 7)
	keel.material_override = MeshKit.std_mat(wood.darkened(0.35), 0.0, 0.8)
	boat.add_child(keel)

	# Gunwale rails
	var wood_dark := MeshKit.std_mat(wood.darkened(0.2), 0.0, 0.8)
	var wood_light := MeshKit.std_mat(wood.lightened(0.1), 0.0, 0.75)
	for side in [-1.0, 1.0]:
		var pts: Array = []
		var radii: Array = []
		for si in range(stations + 1):
			var u := float(si) / float(stations)
			var z := lerpf(-1.5, 1.55, u)
			pts.append(Vector3(side * (_boat_half_width(u) + 0.012), 0.43 + 0.13 * u * u + 0.02, z))
			radii.append(0.038)
		var rail_mi := MeshInstance3D.new()
		rail_mi.mesh = MeshKit.tube(pts, radii, 7)
		rail_mi.material_override = wood_light
		boat.add_child(rail_mi)

	# Floor boards
	for k in range(4):
		boat.add_child(MeshKit.box(Vector3(0.16, 0.03, 2.3), wood_dark, Vector3(-0.27 + float(k) * 0.18, -0.08, -0.02), "FloorBoard"))
	# Thwarts (benches)
	for bz in [-0.72, 0.34]:
		boat.add_child(MeshKit.box(Vector3(1.0, 0.055, 0.24), wood_light, Vector3(0, 0.25, bz), "Bench"))
	# Bow seat
	boat.add_child(MeshKit.box(Vector3(0.52, 0.05, 0.3), wood_light, Vector3(0, 0.36, 1.05), "BowDeck"))
	# A rolled canvas tarp in the stern (adds a contrasting blue-grey note).
	var tarp := MeshKit.cylinder(0.11, 0.11, 0.86, MeshKit.std_mat(Color(0.22, 0.31, 0.38), 0.0, 0.95), Vector3(0, 0.37, -1.1), 12, "TarpRoll")
	tarp.rotation.z = PI * 0.5
	boat.add_child(tarp)
	for tx in [-0.28, 0.28]:
		var strap := MeshKit.cylinder(0.118, 0.118, 0.035, MeshKit.std_mat(Color(0.32, 0.24, 0.16), 0.0, 0.9), Vector3(tx, 0.37, -1.1), 12, "TarpStrap")
		strap.rotation.z = PI * 0.5
		boat.add_child(strap)

	# Oars lying across the thwarts
	var oar_mat := MeshKit.std_mat(wood.lightened(0.16), 0.0, 0.72)
	for k in range(2):
		var oar := Node3D.new()
		oar.name = "Oar"
		oar.position = Vector3(-0.2 + float(k) * 0.4, 0.31, -0.15)
		oar.rotation.y = 0.05 - float(k) * 0.09
		oar.rotation.z = 0.05 - float(k) * 0.08
		var shaft := MeshKit.cylinder(0.022, 0.026, 2.2, oar_mat, Vector3(0, 0, 0), 8, "Shaft")
		shaft.rotation.x = PI * 0.5
		oar.add_child(shaft)
		var blade := MeshKit.box(Vector3(0.14, 0.025, 0.56), oar_mat, Vector3(0, 0, 1.25), "Blade")
		oar.add_child(blade)
		boat.add_child(oar)

	# Small bow lantern on a pole (a warm focal point on the right side of the lake view).
	var pole := MeshKit.cylinder(0.028, 0.036, 1.08, wood_dark, Vector3(0.0, 0.98, 1.26), 7, "BoatLampPole")
	boat.add_child(pole)
	var pole_cap := MeshKit.sphere(0.045, wood_light, Vector3(0.0, 1.54, 1.26), 8, 4, "PoleFinial")
	boat.add_child(pole_cap)
	var bl := _make_lantern(palette["lantern_color"], 0.5)
	bl.position = Vector3(0.0, 1.82, 1.26)
	bl.name = "BoatLantern"
	boat.add_child(bl)
	boat.set_meta("lantern_local", Vector3(0.0, 1.82, 1.26))
	_boat_light_offset = Vector3(0.0, 1.82, 1.26)
	lanterns.append({"node": bl, "phase": 1.7, "energy": float(palette["lantern_energy"]) * 0.5})
	# Reflection for the boat lantern.
	var wpos := boat.position + Vector3(-0.11, 0.0, 1.26)
	_add_reflection(wpos.x, wpos.z, palette["lantern_color"], 0.4, 0.36, 5.6)
	# Mooring rope to the right dock post
	var bow_world := boat.position + Vector3(0.0, 0.62, 1.5)
	var rope_pts: Array = []
	for k in range(9):
		var u := float(k) / 8.0
		var p := bow_world.lerp(Vector3(2.36, 0.98, -3.25), u)
		p.y -= sin(u * PI) * 0.32
		p.x += sin(u * PI) * 0.18
		rope_pts.append(p)
	var moor := MeshKit.rope(rope_pts, 0.018, MeshKit.std_mat(Color(0.52, 0.42, 0.28), 0.0, 0.95))
	moor.name = "MooringRope"
	add_child(moor)


func _boat_half_width(u: float) -> float:
	# u: 0 stern .. 1 bow
	var w := 0.56
	if u < 0.2:
		w = lerpf(0.4, 0.56, smoothstep(0.0, 0.2, u))
	elif u > 0.62:
		w = lerpf(0.56, 0.025, pow(smoothstep(0.62, 1.0, u), 1.25))
	return w


func _emit_hull_tri(st: SurfaceTool, a: Dictionary, b: Dictionary, c: Dictionary) -> void:
	for v in [a, b, c]:
		st.set_color(v["c"])
		st.set_normal(v["n"])
		st.set_uv(Vector2(0.5, 0.5))
		st.add_vertex(v["p"])


# -----------------------------------------------------------------------------
# Cabin on the western bank
# -----------------------------------------------------------------------------

func _build_cabin() -> void:
	var pos := Vector3(-18.5, 0.0, 12.5)
	pos.y = terrain_height(pos.x, pos.z) - 0.1
	var cabin := Node3D.new()
	cabin.name = "OldCabin"
	cabin.position = pos
	cabin.rotation.y = 0.55
	add_child(cabin)
	var wood_dark := MeshKit.std_mat(Color(0.2, 0.14, 0.1), 0.0, 0.9)
	var wood_warm := MeshKit.std_mat(Color(0.31, 0.22, 0.15), 0.0, 0.86)
	var stone := MeshKit.std_mat(Color(0.26, 0.27, 0.29), 0.0, 0.95)
	var roof_mat := MeshKit.std_mat(Color(0.12, 0.13, 0.16), 0.0, 0.86)
	cabin.add_child(MeshKit.box(Vector3(5.8, 0.7, 4.6), stone, Vector3(0, 0.3, 0), "Foundation"))
	cabin.add_child(MeshKit.box(Vector3(5.1, 2.7, 3.9), wood_dark, Vector3(0, 2.0, 0), "Walls"))
	# log stripes
	for k in range(5):
		cabin.add_child(MeshKit.box(Vector3(5.16, 0.09, 3.96), wood_warm, Vector3(0, 0.9 + float(k) * 0.58, 0), "LogBand"))
	# roof panels
	for side in [-1.0, 1.0]:
		var roof := MeshKit.box(Vector3(3.7, 0.16, 5.1), roof_mat, Vector3(side * 1.45, 4.0, 0), "RoofPanel")
		roof.rotation.z = -side * 0.52
		cabin.add_child(roof)
	# gable walls (triangular approximated by stacked boxes)
	for k in range(4):
		cabin.add_child(MeshKit.box(Vector3((4 - k) * 0.55, 0.34, 0.16), wood_dark, Vector3(0, 3.5 + float(k) * 0.33, 1.95), "GableFront"))
	# chimney
	cabin.add_child(MeshKit.box(Vector3(0.5, 2.0, 0.5), stone, Vector3(-1.45, 4.7, 0.3), "Chimney"))
	cabin.add_child(MeshKit.box(Vector3(0.62, 0.12, 0.62), stone, Vector3(-1.45, 5.74, 0.3), "ChimneyCap"))
	# Window (faces the lake and the player)
	var win_mat := StandardMaterial3D.new()
	win_mat.albedo_color = Color(1.0, 0.72, 0.38)
	win_mat.emission_enabled = true
	win_mat.emission = Color(1.0, 0.62, 0.28)
	win_mat.emission_energy_multiplier = 2.8
	win_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cabin.add_child(MeshKit.box(Vector3(1.05, 0.95, 0.08), win_mat, Vector3(0.85, 2.15, 1.97), "WindowGlow"))
	cabin.add_child(MeshKit.box(Vector3(0.07, 1.08, 0.1), wood_dark, Vector3(0.85, 2.15, 2.0), "WindowBarV"))
	cabin.add_child(MeshKit.box(Vector3(1.18, 0.07, 0.1), wood_dark, Vector3(0.85, 2.15, 2.0), "WindowBarH"))
	cabin.add_child(MeshKit.box(Vector3(1.24, 0.1, 0.16), wood_warm, Vector3(0.85, 2.67, 1.99), "WindowLintel"))
	cabin.add_child(MeshKit.box(Vector3(1.3, 0.14, 0.26), wood_warm, Vector3(0.85, 1.62, 2.03), "WindowSill"))
	# Door
	cabin.add_child(MeshKit.box(Vector3(0.92, 1.95, 0.09), MeshKit.std_mat(Color(0.14, 0.1, 0.075), 0.0, 0.8), Vector3(-1.25, 1.7, 1.97), "Door"))
	cabin.add_child(MeshKit.sphere(0.055, MeshKit.std_mat(Color(0.65, 0.5, 0.2), 0.8, 0.3), Vector3(-0.9, 1.7, 2.04), 8, 4, "DoorKnob"))
	# Porch step
	cabin.add_child(MeshKit.box(Vector3(1.5, 0.18, 0.6), wood_warm, Vector3(-1.25, 0.78, 2.25), "Step"))
	# Warm window light
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.62, 0.3)
	l.light_energy = 2.0
	l.omni_range = 8.5
	l.omni_attenuation = 1.4
	l.position = Vector3(0.85, 2.15, 2.7)
	l.shadow_enabled = false
	cabin.add_child(l)
	# Soft halo on the window
	_add_halo(parent_halo_dummy(cabin, Vector3(0.85, 2.15, 2.25)), Vector2(2.4, 2.4), Color(1.0, 0.62, 0.3), 0.22)
	# Chimney smoke
	var smoke := CPUParticles3D.new()
	smoke.name = "ChimneySmoke"
	smoke.amount = 10
	smoke.lifetime = 5.0
	smoke.preprocess = 3.0
	smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	smoke.emission_sphere_radius = 0.12
	smoke.position = Vector3(-1.45, 5.9, 0.3)
	smoke.direction = Vector3(0.4, 1.0, 0.15)
	smoke.spread = 18.0
	smoke.gravity = Vector3(0.22, 0.08, 0.05)
	smoke.initial_velocity_min = 0.35
	smoke.initial_velocity_max = 0.6
	smoke.scale_amount_min = 0.5
	smoke.scale_amount_max = 1.1
	var smoke_mat := StandardMaterial3D.new()
	smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke_mat.vertex_color_use_as_albedo = true
	smoke_mat.albedo_texture = _wisp_tex
	smoke_mat.albedo_color = Color(0.55, 0.6, 0.72, 0.2)
	smoke_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	smoke_mat.billboard_keep_scale = true
	smoke_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	smoke_mat.disable_receive_shadows = true
	var qm := QuadMesh.new()
	qm.size = Vector2(1.0, 1.0)
	smoke.mesh = qm
	smoke.material_override = smoke_mat
	smoke.color_ramp = _fade_ramp()
	cabin.add_child(smoke)


func parent_halo_dummy(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n


# -----------------------------------------------------------------------------
# Weather: mist, rain, fireflies
# -----------------------------------------------------------------------------

func _fade_ramp() -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.18, 0.72, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	return g


func _build_atmosphere() -> void:
	var tint: Color = palette["fog_color"]
	# Mist wisps
	var mist_count: int = int(palette["mist"])
	if mist_count > 0:
		mist_particles = CPUParticles3D.new()
		mist_particles.name = "Mist"
		mist_particles.amount = mist_count
		mist_particles.lifetime = 26.0
		mist_particles.preprocess = 14.0
		mist_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		mist_particles.emission_box_extents = Vector3(26, 0.7, 15)
		mist_particles.position = Vector3(0, 1.0, -10.0)
		mist_particles.direction = Vector3(1, 0, 0.15)
		mist_particles.spread = 40.0
		mist_particles.gravity = Vector3(0.06, 0.0, 0.0)
		mist_particles.initial_velocity_min = 0.06
		mist_particles.initial_velocity_max = 0.28
		mist_particles.scale_amount_min = 7.0
		mist_particles.scale_amount_max = 16.0
		mist_particles.color = Color(1, 1, 1, 1)
		mist_particles.color_ramp = _fade_ramp()
		var mm := StandardMaterial3D.new()
		mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mm.vertex_color_use_as_albedo = true
		mm.albedo_texture = _wisp_tex
		var mist_alpha: float = 0.085 + float(palette["aurora"]) * 0.05
		if palette["weather_key"] == "rain":
			mist_alpha = 0.06
		mm.albedo_color = Color(tint.r * 1.8 + 0.2, tint.g * 1.8 + 0.22, tint.b * 1.8 + 0.26, mist_alpha)
		mm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mm.billboard_keep_scale = true
		mm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		mm.disable_receive_shadows = true
		var mq := QuadMesh.new()
		mq.size = Vector2(1, 1)
		mist_particles.mesh = mq
		mist_particles.material_override = mm
		mist_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mist_particles)

	# Fireflies
	var firefly_count: int = int(palette["fireflies"])
	if firefly_count > 0:
		firefly_particles = CPUParticles3D.new()
		firefly_particles.name = "Fireflies"
		firefly_particles.amount = firefly_count
		firefly_particles.lifetime = 11.0
		firefly_particles.preprocess = 6.0
		firefly_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		firefly_particles.emission_box_extents = Vector3(14, 1.6, 7)
		firefly_particles.position = Vector3(0, 1.55, -3.5)
		firefly_particles.direction = Vector3(1, 0.2, 0)
		firefly_particles.spread = 180.0
		firefly_particles.gravity = Vector3(0.02, 0.015, 0.0)
		firefly_particles.initial_velocity_min = 0.1
		firefly_particles.initial_velocity_max = 0.45
		firefly_particles.scale_amount_min = 0.06
		firefly_particles.scale_amount_max = 0.14
		firefly_particles.color_ramp = _fade_ramp()
		var fm := StandardMaterial3D.new()
		fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		fm.vertex_color_use_as_albedo = true
		fm.albedo_texture = _soft_tex
		fm.albedo_color = Color(0.88, 1.0, 0.5, 0.95)
		fm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		fm.billboard_keep_scale = true
		fm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		fm.disable_receive_shadows = true
		var fq := QuadMesh.new()
		fq.size = Vector2(1, 1)
		firefly_particles.mesh = fq
		firefly_particles.material_override = fm
		firefly_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(firefly_particles)

	# Rain
	var rain_amt: float = float(palette["rain"])
	if rain_amt > 0.01:
		rain_particles = CPUParticles3D.new()
		rain_particles.name = "Rain"
		rain_particles.amount = int(460 * rain_amt)
		rain_particles.lifetime = 0.85
		rain_particles.preprocess = 0.6
		rain_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		rain_particles.emission_box_extents = Vector3(17, 0.5, 17)
		rain_particles.position = Vector3(0, 10.5, -1.5)
		rain_particles.direction = Vector3(0.12, -1, 0.04)
		rain_particles.spread = 3.0
		rain_particles.gravity = Vector3(0, -3.0, 0)
		rain_particles.initial_velocity_min = 15.0
		rain_particles.initial_velocity_max = 21.0
		rain_particles.scale_amount_min = 0.75
		rain_particles.scale_amount_max = 1.25
		rain_particles.particle_flag_align_y = true
		var rm := StandardMaterial3D.new()
		rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rm.albedo_color = Color(0.7, 0.8, 0.95, 0.32)
		rm.disable_receive_shadows = true
		var rmesh := BoxMesh.new()
		rmesh.size = Vector3(0.012, 0.5, 0.012)
		rain_particles.mesh = rmesh
		rain_particles.material_override = rm
		rain_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(rain_particles)


# -----------------------------------------------------------------------------
# Runtime FX & animation
# -----------------------------------------------------------------------------

func spawn_ripple(pos: Vector3, max_radius: float = 1.0, life: float = 1.8, tint: Color = Color(0.62, 0.84, 1.0, 0.9), thickness: float = 0.13, delay: float = 0.0) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = RIPPLE_SHADER
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("thickness", thickness)
	mat.set_shader_parameter("progress", 0.0)
	var mi := MeshInstance3D.new()
	mi.mesh = _ripple_mesh
	mi.material_override = mat
	mi.position = Vector3(pos.x, wave_height(pos.x, pos.z) + 0.035, pos.z)
	mi.scale = Vector3(0.05, 1.0, 0.05)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	ripples.append({"node": mi, "mat": mat, "age": -delay, "life": life, "max_r": max_radius})


func spawn_splash(pos: Vector3, intensity: float = 1.0, tint: Color = Color(0.72, 0.9, 1.0)) -> void:
	# Multiple rings for a convincing impact.
	spawn_ripple(pos, 0.85 * intensity, 1.5, Color(tint.r, tint.g, tint.b, 0.9), 0.14, 0.0)
	spawn_ripple(pos, 1.35 * intensity, 2.0, Color(tint.r, tint.g, tint.b, 0.7), 0.11, 0.1)
	spawn_ripple(pos, 1.8 * intensity, 2.4, Color(tint.r, tint.g, tint.b, 0.45), 0.09, 0.24)
	# Droplet burst.
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = int(14 + 10 * intensity)
	p.lifetime = 0.8
	p.randomness = 0.4
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.08 * intensity
	p.position = pos + Vector3(0, 0.05, 0)
	p.direction = Vector3.UP
	p.spread = 38.0
	p.gravity = Vector3(0, -10.5, 0)
	p.initial_velocity_min = 1.8
	p.initial_velocity_max = 4.4 * minf(intensity, 1.6)
	p.scale_amount_min = 2.2
	p.scale_amount_max = 5.0
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pm.vertex_color_use_as_albedo = true
	pm.albedo_texture = _soft_tex
	pm.albedo_color = Color(tint.r, tint.g, tint.b, 0.8)
	pm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	pm.billboard_keep_scale = true
	pm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	pm.disable_receive_shadows = true
	var qm := QuadMesh.new()
	qm.size = Vector2(0.045, 0.045)
	p.mesh = qm
	p.material_override = pm
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emitting = true
	add_child(p)
	transients.append({"node": p, "ttl": 1.5})


## Scales every dock lantern's brightness and reach (Storm Lantern upgrade).
func set_lantern_boost(mult: float) -> void:
	lantern_boost = clampf(mult, 0.5, 3.0)
	for l in lanterns:
		var node: Node3D = l["node"]
		if not is_instance_valid(node):
			continue
		for c in node.get_children():
			if c is OmniLight3D:
				c.omni_range = float(palette.get("lantern_range", 10.0)) * (0.9 + 0.6 * (lantern_boost - 1.0))


func _process(delta: float) -> void:
	world_time += delta
	# Boat bobbing
	if boat and is_instance_valid(boat):
		var t := world_time
		boat.position.y = boat_base_pos.y + sin(t * 0.85) * 0.035 + sin(t * 1.47 + 0.6) * 0.014
		boat.rotation.z = sin(t * 0.72 + 0.4) * 0.028
		boat.rotation.x = sin(t * 0.55 + 1.1) * 0.018
	# Lantern flicker
	for l in lanterns:
		var node: Node3D = l["node"]
		if not is_instance_valid(node):
			continue
		var light: OmniLight3D = null
		for c in node.get_children():
			if c is OmniLight3D:
				light = c
				break
		if light:
			var base_e: float = float(l["energy"])
			var ph: float = float(l["phase"])
			light.light_energy = base_e * lantern_boost * (0.94 + 0.06 * sin(world_time * 7.3 + ph) * sin(world_time * 3.1 + ph * 2.0))
	# Ripples
	var i := ripples.size() - 1
	while i >= 0:
		var r: Dictionary = ripples[i]
		r["age"] = float(r["age"]) + delta
		var age: float = r["age"]
		var life: float = r["life"]
		if age > life:
			var n: Node3D = r["node"]
			n.queue_free()
			ripples.remove_at(i)
		elif age >= 0.0:
			var pr: float = clampf(age / life, 0.0, 1.0)
			var ease_out: float = 1.0 - pow(1.0 - pr, 2.0)
			var d: float = lerpf(0.12, float(r["max_r"]) * 2.0, ease_out)
			var n2: MeshInstance3D = r["node"]
			n2.scale = Vector3(d, 1.0, d)
			n2.position.y = wave_height(n2.position.x, n2.position.z) + 0.035
			var mat: ShaderMaterial = r["mat"]
			mat.set_shader_parameter("progress", pr)
		i -= 1
	# Transient particles
	var j := transients.size() - 1
	while j >= 0:
		var tr: Dictionary = transients[j]
		tr["ttl"] = float(tr["ttl"]) - delta
		if float(tr["ttl"]) <= 0.0:
			var tn: Node = tr["node"]
			if is_instance_valid(tn):
				tn.queue_free()
			transients.remove_at(j)
		j -= 1
