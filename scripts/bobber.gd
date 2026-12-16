class_name FishingBobber
extends Node3D
## Glowing night float. The player should always be able to find it on the dark water.

var halo: MeshInstance3D
var tip_material: StandardMaterial3D
var glow_color: Color = Color("FFC56B")
var _built := false


func setup(color: Color = Color("FFC56B")) -> void:
	glow_color = color
	if _built:
		apply_glow(color)
		return
	_built = true
	var cream := MeshKit.std_mat(Color(0.93, 0.9, 0.82), 0.0, 0.35)
	var red := MeshKit.std_mat(Color(0.86, 0.19, 0.11), 0.1, 0.3, Color(0.86, 0.19, 0.11), 0.25)
	var dark := MeshKit.std_mat(Color(0.09, 0.095, 0.11), 0.75, 0.3)
	var gold := MeshKit.std_mat(Color(0.82, 0.62, 0.28), 0.8, 0.25, Color(0.82, 0.62, 0.28), 0.15)

	# Lower cream half of the bulb
	var lower := MeshInstance3D.new()
	lower.mesh = MeshKit.lathe([Vector2(0.0, -0.128), Vector2(0.026, -0.112), Vector2(0.047, -0.076), Vector2(0.057, -0.03), Vector2(0.059, 0.0)], 16)
	lower.material_override = cream
	add_child(lower)
	# Upper red half
	var upper := MeshInstance3D.new()
	upper.mesh = MeshKit.lathe([Vector2(0.059, 0.0), Vector2(0.056, 0.036), Vector2(0.045, 0.076), Vector2(0.024, 0.11), Vector2(0.013, 0.135)], 16)
	upper.material_override = red
	add_child(upper)
	# Brass collar
	var collar_mesh := TorusMesh.new()
	collar_mesh.inner_radius = 0.057
	collar_mesh.outer_radius = 0.065
	collar_mesh.rings = 14
	collar_mesh.ring_segments = 6
	var collar := MeshInstance3D.new()
	collar.mesh = collar_mesh
	collar.material_override = gold
	add_child(collar)
	# Antenna
	var antenna := MeshKit.cylinder(0.0055, 0.011, 0.27, red, Vector3(0, 0.265, 0), 8, "Antenna")
	add_child(antenna)
	# Weighted stem
	add_child(MeshKit.cylinder(0.005, 0.009, 0.24, dark, Vector3(0, -0.245, 0), 8, "Stem"))
	add_child(MeshKit.sphere(0.016, dark, Vector3(0, -0.37, 0), 8, 5, "Weight"))
	add_child(MeshKit.sphere(0.022, dark, Vector3(0, -0.16, 0), 8, 5, "Keel"))

	# Glowing tip bead
	tip_material = StandardMaterial3D.new()
	tip_material.albedo_color = color.lightened(0.3)
	tip_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tip_material.emission_enabled = true
	tip_material.emission = color
	tip_material.emission_energy_multiplier = 3.2
	add_child(MeshKit.sphere(0.031, tip_material, Vector3(0, 0.405, 0), 10, 6, "TipBead"))

	# Soft additive halo so the float reads at long casting range.
	var halo_size := 0.95
	halo = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(halo_size, halo_size)
	halo.mesh = quad
	halo.position = Vector3(0, 0.405, 0)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(halo)
	apply_glow(color)


func apply_glow(color: Color) -> void:
	glow_color = color
	if tip_material:
		tip_material.albedo_color = color.lightened(0.3)
		tip_material.emission = color
	if halo:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.billboard_keep_scale = true
		mat.albedo_texture = MeshKit.soft_circle_texture(48)
		mat.albedo_color = Color(color.r, color.g, color.b, 0.58)
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		mat.disable_receive_shadows = true
		halo.material_override = mat
