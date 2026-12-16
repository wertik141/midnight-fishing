class_name RemoteAngler
extends Node3D
## Third-person 3D avatar for another angler in a LAN session.
## Renders a stylized angler on the dock, a floating name tag, the real RodRig model
## with the rod they picked, their glowing float and their fishing line.

const EYE_POS := Vector3(0.0, 1.65, 0.0)

var peer_id := 0
var player_name := ""
var rod_id := ""
var location_id := ""
var rod: RodRig
var bobber: FishingBobber
var name_label: Label3D
var body: Node3D
var lantern_glow: OmniLight3D
var last_state: Dictionary = {}
var _reel_speed := 0.0
var _built := false


func setup(p_id: int, p_name: String, p_rod: String) -> void:
	peer_id = p_id
	player_name = p_name
	if not _built:
		_built = true
		_build_body()
		_build_bobber()
	set_player_name(p_name)
	set_rod(p_rod)


func set_player_name(p_name: String) -> void:
	player_name = p_name
	if name_label != null:
		name_label.text = p_name


func _build_body() -> void:
	UIKit.ensure_fonts()
	body = Node3D.new()
	body.name = "Body"
	add_child(body)

	var coat := MeshKit.std_mat(Color("2f5d7c"), 0.05, 0.8)
	var coat_dark := MeshKit.std_mat(Color("213f57"), 0.05, 0.85)
	var skin := MeshKit.std_mat(Color("e8b58f"), 0.0, 0.7)
	var hat := MeshKit.std_mat(Color("d9b36a"), 0.0, 0.85)
	var hat_band := MeshKit.std_mat(Color("7a4a2b"), 0.05, 0.8)
	var boots := MeshKit.std_mat(Color("2a2420"), 0.1, 0.9)
	var scarf := MeshKit.std_mat(Color("c8553d"), 0.0, 0.75)
	var pack := MeshKit.std_mat(Color("4c5d3a"), 0.0, 0.9)

	# Legs and boots
	for side in [-1.0, 1.0]:
		var leg := MeshKit.cylinder(0.075, 0.085, 0.56, coat_dark, Vector3(0.11 * side, 0.36, 0.0), 10, "Leg")
		body.add_child(leg)
		var boot := MeshKit.box(Vector3(0.16, 0.12, 0.29), boots, Vector3(0.11 * side, 0.06, -0.04), "Boot")
		body.add_child(boot)

	# Coat, hem and belt
	body.add_child(MeshKit.capsule(0.235, 0.74, coat, Vector3(0.0, 0.95, 0.0)))
	body.add_child(MeshKit.cylinder(0.27, 0.31, 0.24, coat_dark, Vector3(0.0, 0.64, 0.0), 12, "CoatHem"))
	body.add_child(MeshKit.cylinder(0.245, 0.25, 0.07, hat_band, Vector3(0.0, 0.84, 0.0), 12, "Belt"))

	# Backpack
	body.add_child(MeshKit.box(Vector3(0.36, 0.42, 0.2), pack, Vector3(0.0, 1.0, 0.25), "Pack"))
	body.add_child(MeshKit.cylinder(0.085, 0.095, 0.3, pack, Vector3(0.0, 1.28, 0.26), 10, "Bedroll"))

	# Scarf and head
	body.add_child(MeshKit.cylinder(0.155, 0.185, 0.11, scarf, Vector3(0.0, 1.3, 0.0), 12, "Scarf"))
	body.add_child(MeshKit.sphere(0.15, skin, Vector3(0.0, 1.47, 0.0), 12, 8, "Head"))
	# Beanie / hat
	body.add_child(MeshKit.cylinder(0.255, 0.27, 0.035, hat, Vector3(0.0, 1.57, 0.0), 14, "HatBrim"))
	body.add_child(MeshKit.cylinder(0.12, 0.165, 0.16, hat, Vector3(0.0, 1.65, 0.0), 12, "HatCrown"))
	body.add_child(MeshKit.cylinder(0.122, 0.168, 0.04, hat_band, Vector3(0.0, 1.59, 0.0), 12, "HatBand"))

	# Arms: left rests at the side, right reaches forward to the rod grip
	var arm_l := MeshKit.capsule(0.072, 0.52, coat, Vector3(-0.29, 0.99, -0.02), "ArmL")
	arm_l.rotation.z = -0.2
	body.add_child(arm_l)
	var arm_r := MeshKit.capsule(0.072, 0.5, coat, Vector3(0.3, 1.04, -0.12), "ArmR")
	arm_r.rotation.x = -0.95
	arm_r.rotation.z = 0.22
	body.add_child(arm_r)
	body.add_child(MeshKit.sphere(0.07, skin, Vector3(0.33, 1.04, -0.26), 8, 6, "HandR"))

	# Warm hand lantern so friends are easy to spot on the dark dock.
	var lantern_skin := MeshKit.std_mat(Color("FFE2A8"), 0.0, 0.25, Color("FFC56B"), 3.2)
	var lantern_frame := MeshKit.std_mat(Color("2B2620"), 0.25, 0.6)
	body.add_child(MeshKit.cylinder(0.012, 0.012, 0.16, lantern_frame, Vector3(-0.36, 0.78, -0.06), 6, "LanternHandle"))
	body.add_child(MeshKit.cylinder(0.07, 0.08, 0.03, lantern_frame, Vector3(-0.36, 0.71, -0.06), 10, "LanternBase"))
	body.add_child(MeshKit.sphere(0.075, lantern_skin, Vector3(-0.36, 0.64, -0.06), 10, 7, "LanternCore"))
	body.add_child(MeshKit.cylinder(0.08, 0.06, 0.025, lantern_frame, Vector3(-0.36, 0.565, -0.06), 10, "LanternCap"))

	lantern_glow = OmniLight3D.new()
	lantern_glow.name = "LanternGlow"
	lantern_glow.light_color = Color("FFC27A")
	lantern_glow.light_energy = 2.0
	lantern_glow.omni_range = 6.0
	lantern_glow.position = Vector3(-0.36, 0.68, -0.12)
	add_child(lantern_glow)

	# Cool moonlight fill from above so the silhouette reads clearly at distance.
	var rim := OmniLight3D.new()
	rim.name = "MoonRim"
	rim.light_color = Color("A9C4FF")
	rim.light_energy = 0.8
	rim.omni_range = 4.5
	rim.position = Vector3(0.0, 2.4, 0.35)
	add_child(rim)

	# Floating name tag
	name_label = Label3D.new()
	name_label.name = "NameTag"
	name_label.text = player_name
	name_label.font = UIKit.font_bold
	name_label.font_size = 44
	name_label.pixel_size = 0.0042
	name_label.outline_size = 12
	name_label.outline_modulate = Color(0.02, 0.04, 0.08, 0.95)
	name_label.modulate = UIKit.GOLD_BRIGHT
	name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_label.no_depth_test = true
	name_label.position = Vector3(0.0, 2.18, 0.0)
	add_child(name_label)


func _build_bobber() -> void:
	bobber = FishingBobber.new()
	bobber.name = "Bobber"
	add_child(bobber)
	bobber.top_level = true
	bobber.setup(Color("FFC56B"))
	bobber.scale = Vector3.ONE * 1.3
	bobber.visible = false


func set_rod(new_rod: String) -> void:
	var target := new_rod
	if target == "" or not GameData.RODS.has(target):
		target = "bamboo"
	if rod != null and rod_id == target:
		return
	rod_id = target
	if rod == null:
		rod = RodRig.new()
		rod.name = "Rod"
		add_child(rod)
		rod.position = Vector3(-0.06, 1.4, 0.12)
		rod.rotation = Vector3(0.0, -0.1, 0.0)
		rod.scale = Vector3.ONE * 1.18
	elif rod.line_root != null and is_instance_valid(rod.line_root):
		rod.line_root.queue_free()
		rod.line_root = null
	rod.setup(rod_id, self)
	rod.visible = true
	rod.set_line_active(false)


## Applies the latest synced state of this angler.
func apply_state(st: Dictionary, delta: float, my_location: String) -> void:
	last_state = st
	if st.is_empty():
		visible = false
		if bobber != null:
			bobber.visible = false
		if rod != null:
			rod.set_line_active(false)
		return
	var state_rod := str(st.get("rod", rod_id))
	if state_rod != "":
		set_rod(state_rod)
	var loc := str(st.get("loc", location_id))
	location_id = loc
	var ph := int(st.get("phase", 0))
	var show: bool = loc == my_location and ph != 0
	visible = show
	if not show:
		if bobber != null:
			bobber.visible = false
		if rod != null:
			rod.set_line_active(false)
		return
	var p = st.get("pos", Vector3.ZERO)
	if p is Vector3:
		position = p
	rotation.y = float(st.get("yaw", 0.0))
	if rod != null:
		rod.visible = true
		var off = st.get("off", Vector3.ZERO)
		rod.set_pose(
			float(st.get("rx", 0.24)),
			float(st.get("ry", 0.27)),
			off if off is Vector3 else Vector3.ZERO,
			float(st.get("bend", 0.02)),
			float(st.get("roll", 0.0)),
			float(st.get("bend_z", 0.0))
		)
		_reel_speed = float(st.get("reel", 0.0))
		rod.spin_reel(delta, _reel_speed)
		var line_on: bool = bool(st.get("line_on", false))
		if line_on:
			var le = st.get("line_end", Vector3.ZERO)
			rod.set_line_active(true)
			rod.update_line(le if le is Vector3 else Vector3.ZERO, float(st.get("line_sag", 0.05)))
		else:
			rod.set_line_active(false)
	var bon: bool = bool(st.get("bobber_on", false))
	bobber.visible = bon
	if bon:
		var bp = st.get("bobber", Vector3.ZERO)
		if bp is Vector3:
			bobber.global_position = bp


func bobber_world_position() -> Vector3:
	if bobber != null and bobber.visible:
		return bobber.global_position
	return Vector3.ZERO


func rod_tip_world() -> Vector3:
	if rod != null:
		return rod.tip_world()
	return Vector3.ZERO
