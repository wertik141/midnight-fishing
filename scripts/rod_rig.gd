class_name RodRig
extends Node3D
## First-person fishing rod with articulated blank, spinning reel, bobber line and bent-rod animation.

const BASE_POS := Vector3(0.35, -0.355, -0.30)
const BASE_ROT := Vector3(0.24, 0.27, -0.06)
const SEG_COUNT := 9
const SEG_LEN := 0.2
const BEND_WEIGHTS := [0.025, 0.045, 0.075, 0.105, 0.135, 0.16, 0.17, 0.155, 0.13]
const LINE_SEGMENTS := 16

var pose: Node3D
var joints: Array = []
var tip: Node3D
var tip_glow: MeshInstance3D
var spool_pivot: Node3D
var line_root: Node3D
var line_segments: Array = []
var line_active := false
var rod_id := "bamboo"
var rod_def: Dictionary = {}
var _materials: Dictionary = {}
var _line_mat: StandardMaterial3D
var _unit_line_mesh: CylinderMesh
var _tip_rest_local := Vector3(0, 0, -SEG_LEN)
var _spool_angle := 0.0
var _unit_cyl_cache: Dictionary = {}


func setup(new_rod_id: String, world_parent: Node3D) -> void:
	rod_id = new_rod_id
	rod_def = GameData.RODS[rod_id]
	if pose and is_instance_valid(pose):
		pose.queue_free()
	for s in line_segments:
		if is_instance_valid(s):
			s.queue_free()
	line_segments.clear()
	joints.clear()
	_materials.clear()
	_build_materials()
	_build_rod()
	_build_line(world_parent)


## Per-style visual tuning: thickness of blank & grip, reel scale, glow energies, grip length.
const STYLE_LOOKS := {
	"wood": {"blank_w": 1.20, "grip_w": 1.14, "grip_len": 1.08, "reel": 1.0, "wrap_glow": 0.0, "accent_glow": 0.05, "bead": 1.3},
	"carbon": {"blank_w": 0.90, "grip_w": 0.94, "grip_len": 0.95, "reel": 0.96, "wrap_glow": 0.06, "accent_glow": 0.10, "bead": 1.4},
	"storm": {"blank_w": 1.02, "grip_w": 0.96, "grip_len": 1.0, "reel": 1.14, "wrap_glow": 0.22, "accent_glow": 0.28, "bead": 1.8},
	"phantom": {"blank_w": 0.88, "grip_w": 0.94, "grip_len": 1.0, "reel": 0.95, "wrap_glow": 0.5, "accent_glow": 0.55, "bead": 2.1},
	"ice": {"blank_w": 0.96, "grip_w": 0.92, "grip_len": 1.0, "reel": 0.94, "wrap_glow": 0.24, "accent_glow": 0.32, "bead": 1.9},
	"coral": {"blank_w": 1.08, "grip_w": 1.06, "grip_len": 1.0, "reel": 1.12, "wrap_glow": 0.16, "accent_glow": 0.20, "bead": 1.7},
	"volcano": {"blank_w": 1.06, "grip_w": 1.04, "grip_len": 1.0, "reel": 1.04, "wrap_glow": 0.55, "accent_glow": 0.6, "bead": 2.3},
	"crystal": {"blank_w": 0.98, "grip_w": 0.98, "grip_len": 1.0, "reel": 0.98, "wrap_glow": 0.42, "accent_glow": 0.48, "bead": 2.0},
	"abyss": {"blank_w": 1.04, "grip_w": 1.02, "grip_len": 1.02, "reel": 1.06, "wrap_glow": 0.5, "accent_glow": 0.45, "bead": 2.2},
}


func _style() -> String:
	return str(rod_def.get("style", "wood"))


func _look() -> Dictionary:
	return STYLE_LOOKS.get(_style(), STYLE_LOOKS["wood"])


func _build_materials() -> void:
	var lk := _look()
	_materials["blank"] = MeshKit.std_mat(rod_def["blank"], 0.45, 0.3)
	_materials["grip"] = MeshKit.std_mat(rod_def["grip"], 0.0, 0.88)
	_materials["wrap"] = MeshKit.std_mat(rod_def["wrap"], 0.25, 0.5, rod_def["wrap"], float(lk["wrap_glow"]))
	_materials["accent"] = MeshKit.std_mat(rod_def["accent"], 0.65, 0.28, rod_def["accent"], float(lk["accent_glow"]))
	_materials["metal_dark"] = MeshKit.std_mat(Color(0.075, 0.085, 0.105), 0.82, 0.32)
	_materials["metal_light"] = MeshKit.std_mat(Color(0.5, 0.55, 0.62), 0.85, 0.25)
	_materials["cork"] = MeshKit.std_mat(Color(0.5, 0.36, 0.22), 0.0, 0.92)


func _add_cyl(parent: Node3D, r_top: float, r_bottom: float, height: float, mat: Material, pos: Vector3, rot_x: float = -PI * 0.5, segs: int = 10) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = r_top
	mesh.bottom_radius = r_bottom
	mesh.height = height
	mesh.radial_segments = segs
	mesh.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation.x = rot_x
	parent.add_child(mi)
	return mi


func _add_box(parent: Node3D, size: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshKit.box(size, mat, pos)
	parent.add_child(mi)
	return mi


func _build_rod() -> void:
	pose = Node3D.new()
	pose.name = "RodPose"
	pose.position = BASE_POS
	pose.rotation = BASE_ROT
	add_child(pose)
	var m_blank: Material = _materials["blank"]
	var m_grip: Material = _materials["grip"]
	var m_wrap: Material = _materials["wrap"]
	var m_accent: Material = _materials["accent"]
	var m_dark: Material = _materials["metal_dark"]
	var m_light: Material = _materials["metal_light"]
	var m_cork: Material = _materials["cork"]

	var style := _style()
	var lk := _look()
	var bw: float = lk["blank_w"]
	var gw: float = lk["grip_w"]
	var gl: float = lk["grip_len"]
	var rs: float = lk["reel"]

	# Butt cap and cork handle — silhouette changes with each style.
	_add_cyl(pose, 0.031 * gw, 0.034 * gw, 0.055, m_dark, Vector3(0, 0, 0.235), -PI * 0.5, 12)
	_add_cyl(pose, 0.027 * gw, 0.031 * gw, 0.38 * gl, m_grip, Vector3(0, 0, 0.045), -PI * 0.5, 14)
	_add_cyl(pose, 0.034 * gw, 0.034 * gw, 0.018, m_accent, Vector3(0, 0, -0.148), -PI * 0.5, 12)
	# Style-specific grip furniture
	match style:
		"wood":
			# Turned cork rings along the handle and a brass butt plate
			for k in range(4):
				_add_cyl(pose, 0.0305 * gw, 0.0305 * gw, 0.012, m_cork, Vector3(0, 0, 0.19 - float(k) * 0.075), -PI * 0.5, 14)
			_add_cyl(pose, 0.036 * gw, 0.036 * gw, 0.012, m_accent, Vector3(0, 0, 0.266), -PI * 0.5, 12)
		"carbon":
			# Slim racing grip with two metal bands
			_add_cyl(pose, 0.03 * gw, 0.03 * gw, 0.01, m_light, Vector3(0, 0, 0.19), -PI * 0.5, 12)
			_add_cyl(pose, 0.03 * gw, 0.03 * gw, 0.01, m_light, Vector3(0, 0, -0.085), -PI * 0.5, 12)
		"storm":
			# Wide casting reel seat with lightning-orange side plates
			_add_box(pose, Vector3(0.05, 0.05, 0.07), m_dark, Vector3(0, -0.01, -0.225))
			_add_box(pose, Vector3(0.054, 0.012, 0.05), m_accent, Vector3(0, -0.03, -0.225))
		"phantom":
			# Floating rings and a glowing pommel crystal
			_add_cyl(pose, 0.034, 0.034, 0.012, m_wrap, Vector3(0, 0, 0.2), -PI * 0.5, 12)
			_add_cyl(pose, 0.033, 0.033, 0.01, m_wrap, Vector3(0, 0, 0.11), -PI * 0.5, 12)
			_add_cyl(pose, 0.032, 0.032, 0.01, m_wrap, Vector3(0, 0, -0.02), -PI * 0.5, 12)
			var pommel := MeshKit.sphere(0.03, m_accent, Vector3(0, 0, 0.27), 10, 6, "Pommel")
			pose.add_child(pommel)
		"ice":
			# Faceted crystal pommel and frosted rings
			_add_cyl(pose, 0.02, 0.036, 0.07, m_accent, Vector3(0, 0, 0.275), -PI * 0.5, 6)
			_add_cyl(pose, 0.031 * gw, 0.031 * gw, 0.014, m_wrap, Vector3(0, 0, 0.16), -PI * 0.5, 8)
			_add_cyl(pose, 0.03 * gw, 0.03 * gw, 0.014, m_wrap, Vector3(0, 0, 0.03), -PI * 0.5, 8)
		"coral":
			# Coral ring bracelets around the grip and a flared butt
			for k in range(3):
				var ring := TorusMesh.new()
				ring.inner_radius = 0.03 * gw
				ring.outer_radius = 0.045 * gw
				ring.rings = 12
				ring.ring_segments = 6
				var rmi := MeshInstance3D.new()
				rmi.mesh = ring
				rmi.material_override = m_wrap if k != 1 else m_accent
				rmi.position = Vector3(0, 0, 0.15 - float(k) * 0.12)
				pose.add_child(rmi)
			_add_cyl(pose, 0.04 * gw, 0.036 * gw, 0.03, m_accent, Vector3(0, 0, 0.275), -PI * 0.5, 10)
		"volcano":
			# Glowing magma seams along the butt and foregrip
			for k in range(3):
				_add_cyl(pose, 0.032 * gw, 0.032 * gw, 0.008, m_wrap, Vector3(0, 0, 0.17 - float(k) * 0.09), -PI * 0.5, 12)
			_add_cyl(pose, 0.03 * gw, 0.03 * gw, 0.01, m_accent, Vector3(0, 0, 0.265), -PI * 0.5, 10)
		"crystal":
			# Prismatic rings spaced along the handle, sparkling pommel
			for k in range(4):
				_add_cyl(pose, 0.032 * gw, 0.032 * gw, 0.008, m_wrap if k % 2 == 0 else m_accent, Vector3(0, 0, 0.18 - float(k) * 0.075), -PI * 0.5, 6)
			_add_cyl(pose, 0.026, 0.042, 0.085, m_accent, Vector3(0, 0, 0.285), -PI * 0.5, 6)
		"abyss":
			# Ribbed deep-sea grip with bioluminescent nodes
			for k in range(4):
				_add_cyl(pose, 0.033 * gw, 0.033 * gw, 0.012, m_dark, Vector3(0, 0, 0.175 - float(k) * 0.075), -PI * 0.5, 12)
				var node := MeshKit.sphere(0.009, m_accent, Vector3(0.03 * gw, 0, 0.175 - float(k) * 0.075), 8, 4, "Node")
				pose.add_child(node)
			_add_cyl(pose, 0.028, 0.02, 0.06, m_dark, Vector3(0, 0, 0.285), -PI * 0.5, 10)
	# Reel seat
	_add_cyl(pose, 0.028, 0.03, 0.17, m_dark, Vector3(0, 0, -0.235), -PI * 0.5, 12)
	# Foregrip
	_add_cyl(pose, 0.023 * gw, 0.027 * gw, 0.12, m_grip, Vector3(0, 0, -0.36), -PI * 0.5, 12)
	# Accent winding check
	_add_cyl(pose, 0.022 * bw, 0.025 * bw, 0.032, m_wrap, Vector3(0, 0, -0.425), -PI * 0.5, 12)

	# Reel ---------------------------------------------------------------
	var reel := Node3D.new()
	reel.name = "Reel"
	reel.position = Vector3(0, -0.078, -0.225)
	reel.scale = Vector3(rs, rs, rs)
	pose.add_child(reel)
	_add_box(reel, Vector3(0.026, 0.06, 0.115), m_dark, Vector3(0, 0.032, 0))
	_add_cyl(reel, 0.036, 0.036, 0.11, m_dark, Vector3(0, 0, 0), 0.0, 14).rotation.z = PI * 0.5
	# left drag knob
	var drag := _add_cyl(reel, 0.018, 0.02, 0.03, m_accent, Vector3(-0.07, 0, 0), 0.0, 10)
	drag.rotation.z = PI * 0.5
	spool_pivot = Node3D.new()
	spool_pivot.name = "SpoolPivot"
	reel.add_child(spool_pivot)
	# spool
	var spool := _add_cyl(spool_pivot, 0.043, 0.043, 0.07, m_accent, Vector3(0.0, 0, 0), 0.0, 16)
	spool.rotation.z = PI * 0.5
	var lip_l := _add_cyl(spool_pivot, 0.047, 0.047, 0.012, m_dark, Vector3(-0.039, 0, 0), 0.0, 16)
	lip_l.rotation.z = PI * 0.5
	var lip_r := _add_cyl(spool_pivot, 0.047, 0.047, 0.012, m_dark, Vector3(0.039, 0, 0), 0.0, 16)
	lip_r.rotation.z = PI * 0.5
	# line wound on spool (soft cyan ring)
	var spool_line := _add_cyl(spool_pivot, 0.0455, 0.0455, 0.05, _materials["wrap"], Vector3(0.0, 0, 0), 0.0, 16)
	spool_line.rotation.z = PI * 0.5
	# handle on the right side
	var crank := Node3D.new()
	crank.name = "CrankPivot"
	crank.position = Vector3(0.078, 0, 0.0)
	spool_pivot.add_child(crank)
	_add_box(crank, Vector3(0.016, 0.105, 0.026), m_light, Vector3(0.012, 0.05, 0))
	var knob := _add_cyl(crank, 0.016, 0.016, 0.06, m_cork, Vector3(0.048, 0.102, 0), 0.0, 10)
	knob.rotation.z = PI * 0.5

	# Rod blank chain -----------------------------------------------------
	var parent_node: Node3D = pose
	var radii: Array = []
	for i in range(SEG_COUNT + 1):
		var u := float(i) / float(SEG_COUNT)
		radii.append(lerpf(0.0115 * bw, 0.0027 * bw, pow(u, 0.82)))
	for i in range(SEG_COUNT):
		var joint := Node3D.new()
		joint.name = "Joint%d" % i
		if i == 0:
			joint.position = Vector3(0, 0, -0.445)
		else:
			joint.position = Vector3(0, 0, -SEG_LEN)
		parent_node.add_child(joint)
		joints.append(joint)
		# blank segment
		var r0: float = radii[i]
		var r1: float = radii[i + 1]
		var seg := _add_cyl(joint, r1, r0, SEG_LEN, m_blank, Vector3(0, 0, -SEG_LEN * 0.5), -PI * 0.5, 8)
		# decorative wraps at the base of a few segments (frequency depends on style)
		var wrap_here := false
		match style:
			"volcano", "abyss", "crystal", "phantom":
				wrap_here = i <= 6
			"ice", "coral", "storm":
				wrap_here = i == 0 or i == 2 or i == 4 or i == 6 or i == 8
			_:
				wrap_here = i == 0 or i == 3 or i == 6
		if wrap_here:
			var wr := _add_cyl(joint, r0 + 0.0015, r0 + 0.0018, 0.035 if style != "volcano" else 0.05, m_wrap, Vector3(0, 0, -0.022), -PI * 0.5, 8)
			wr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if style == "coral" and i % 2 == 1:
			# small coral nubs sticking out of the blank
			for k in range(3):
				var ang := TAU * float(k) / 3.0 + float(i) * 0.7
				var nub := MeshKit.sphere(r1 * 1.6, m_accent, Vector3(cos(ang) * (r1 + 0.004), sin(ang) * (r1 + 0.004), -SEG_LEN * 0.55), 6, 4, "Nub")
				nub.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				joint.add_child(nub)
		if style == "abyss" and i % 2 == 0:
			var node2 := MeshKit.sphere(0.006, m_accent, Vector3(0, r1 + 0.004, -SEG_LEN * 0.7), 6, 4, "GlowNode")
			joint.add_child(node2)
		# line guides (eyelets)
		if i % 2 == 0 or i == SEG_COUNT - 1:
			var torus := TorusMesh.new()
			var inner_r: float = maxf(r1 + 0.007, 0.011)
			torus.inner_radius = inner_r
			torus.outer_radius = inner_r + 0.004
			torus.rings = 10
			torus.ring_segments = 5
			var eye := MeshInstance3D.new()
			eye.mesh = torus
			eye.material_override = m_dark
			eye.position = Vector3(0, r1 + 0.012, -SEG_LEN + 0.022)
			eye.rotation.x = PI * 0.5
			eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			joint.add_child(eye)
		parent_node = joint
	# Tip marker and glowing bead
	tip = Node3D.new()
	tip.name = "Tip"
	tip.position = Vector3(0, 0, -SEG_LEN - 0.012)
	joints[SEG_COUNT - 1].add_child(tip)
	var bead_mat := StandardMaterial3D.new()
	bead_mat.albedo_color = Color(1, 0.86, 0.5)
	bead_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bead_mat.emission_enabled = true
	bead_mat.emission = rod_def["accent"]
	bead_mat.emission_energy_multiplier = float(lk["bead"])
	tip_glow = MeshKit.sphere(0.0085 * (1.0 + maxf(0.0, float(lk["bead"]) - 1.3) * 0.22), bead_mat, Vector3.ZERO, 8, 4, "TipBead")
	tip.add_child(tip_glow)


func _build_line(world_parent: Node3D) -> void:
	line_root = Node3D.new()
	line_root.name = "FishingLine"
	world_parent.add_child(line_root)
	_line_mat = StandardMaterial3D.new()
	_line_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_line_mat.albedo_color = Color(0.78, 0.9, 1.0)
	_unit_line_mesh = CylinderMesh.new()
	_unit_line_mesh.top_radius = 1.0
	_unit_line_mesh.bottom_radius = 1.0
	_unit_line_mesh.height = 1.0
	_unit_line_mesh.radial_segments = 5
	_unit_line_mesh.rings = 1
	for i in range(LINE_SEGMENTS):
		var mi := MeshInstance3D.new()
		mi.mesh = _unit_line_mesh
		mi.material_override = _line_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		line_root.add_child(mi)
		line_segments.append(mi)


func set_line_active(active: bool) -> void:
	line_active = active
	if not active:
		for s in line_segments:
			if is_instance_valid(s):
				s.visible = false


## Poses the rod. All angles in radians. bend > 0 bends the tip downward toward the fish.
func set_pose(rot_x: float, rot_y: float, offset: Vector3, bend: float, roll: float = 0.0, bend_z: float = 0.0) -> void:
	if pose == null:
		return
	pose.position = BASE_POS + offset
	pose.rotation = Vector3(rot_x, rot_y, roll)
	var n := joints.size()
	for i in range(n):
		var w: float = BEND_WEIGHTS[i]
		var j: Node3D = joints[i]
		j.rotation.x = -bend * w
		j.rotation.z = bend_z * w


func spin_reel(delta: float, speed: float) -> void:
	if spool_pivot == null:
		return
	_spool_angle += delta * speed
	spool_pivot.rotation.x = _spool_angle


func tip_world() -> Vector3:
	return tip.global_position


func update_line(end_point: Vector3, sag: float = 0.05) -> void:
	if not line_active or line_segments.is_empty():
		return
	var start: Vector3 = tip.global_position
	var mid := (start + end_point) * 0.5
	var ctrl := mid - Vector3(0.0, sag, 0.0)
	ctrl.x += sin(Time.get_ticks_msec() * 0.0013) * minf(sag, 0.25) * 0.15
	# Small wind/slack sideways drift near the middle.
	var prev := start
	var radius := 0.0055
	for i in range(LINE_SEGMENTS):
		var t1 := float(i + 1) / float(LINE_SEGMENTS)
		var inv := 1.0 - t1
		var cur := start * (inv * inv) + ctrl * (2.0 * inv * t1) + end_point * (t1 * t1)
		var d := cur - prev
		var length := d.length()
		var mi: MeshInstance3D = line_segments[i]
		if length > 0.0005:
			mi.visible = true
			var q := Quaternion(Vector3.UP, d / length)
			var b := Basis(q) * Basis.from_scale(Vector3(radius, length, radius))
			mi.global_transform = Transform3D(b, (prev + cur) * 0.5)
		else:
			mi.visible = false
		prev = cur
