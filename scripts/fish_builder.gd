class_name FishBuilder
extends RefCounted
## Procedurally sculpts every fish species: body, flowing fins, eyes, barbels, scutes and lures.
## Meshes are built in a normalized space: nose at x=-0.5, body/tail base at x=+0.5, fins beyond.

const FISH_SHADER := preload("res://shaders/fish.gdshader")
const FIN_SHADER := preload("res://shaders/fish_fin.gdshader")

const PROFILES := {
	"perch": [[0.0, 0.0], [0.03, 0.38], [0.1, 0.72], [0.22, 0.94], [0.36, 1.0], [0.52, 0.92], [0.7, 0.68], [0.86, 0.4], [1.0, 0.2]],
	"deep": [[0.0, 0.0], [0.025, 0.3], [0.09, 0.65], [0.2, 0.9], [0.35, 1.0], [0.52, 0.94], [0.7, 0.7], [0.86, 0.4], [1.0, 0.2]],
	"stream": [[0.0, 0.0], [0.03, 0.4], [0.1, 0.72], [0.22, 0.93], [0.4, 1.0], [0.58, 0.88], [0.76, 0.62], [0.9, 0.38], [1.0, 0.22]],
	"torpedo": [[0.0, 0.0], [0.025, 0.32], [0.09, 0.6], [0.2, 0.82], [0.38, 0.95], [0.55, 0.9], [0.74, 0.72], [0.9, 0.42], [1.0, 0.26]],
	"eel": [[0.0, 0.0], [0.02, 0.36], [0.06, 0.62], [0.14, 0.82], [0.3, 1.0], [0.5, 0.96], [0.72, 0.82], [0.9, 0.6], [1.0, 0.32]],
	"catfish": [[0.0, 0.0], [0.02, 0.5], [0.08, 0.86], [0.2, 1.0], [0.36, 0.98], [0.55, 0.86], [0.74, 0.64], [0.9, 0.36], [1.0, 0.2]],
	"sturgeon": [[0.0, 0.0], [0.025, 0.3], [0.08, 0.46], [0.2, 0.62], [0.36, 0.8], [0.52, 0.94], [0.68, 1.0], [0.82, 0.76], [0.93, 0.44], [1.0, 0.2]],
	"leviathan": [[0.0, 0.0], [0.02, 0.46], [0.08, 0.8], [0.2, 1.0], [0.36, 1.0], [0.55, 0.9], [0.74, 0.68], [0.9, 0.4], [1.0, 0.22]],
}


static func build(species_id: String, swim_speed: float = 2.4, swim_amp: float = -1.0) -> Node3D:
	var sp: Dictionary = GameData.SPECIES[species_id]
	var root := Node3D.new()
	root.name = "Fish_" + species_id
	var pivot := Node3D.new()
	pivot.name = "Pivot"
	# Centre the silhouette around the origin for pretty turntable rotation.
	pivot.position.x = -0.07
	root.add_child(pivot)

	var depth: float = float(sp["depth"])
	var width: float = float(sp["width"])
	if swim_amp < 0.0:
		swim_amp = 0.032 + depth * 0.16
		if sp["shape"] == "eel":
			swim_amp = 0.105
		elif species_id == "leviathan":
			swim_amp = 0.062
		elif sp["shape"] == "catfish":
			swim_amp = 0.05
	var body_height: float = depth * 1.18

	# --- Materials -------------------------------------------------------
	var body_mat := ShaderMaterial.new()
	body_mat.shader = FISH_SHADER
	body_mat.set_shader_parameter("base_color", sp["body"])
	body_mat.set_shader_parameter("belly_color", sp["belly_color"])
	body_mat.set_shader_parameter("accent_color", sp["accent"])
	body_mat.set_shader_parameter("emission_color", sp["emission"])
	body_mat.set_shader_parameter("emission_strength", sp["emission_strength"])
	body_mat.set_shader_parameter("pattern", int(sp["pattern"]))
	body_mat.set_shader_parameter("pattern_scale", sp["pattern_scale"])
	body_mat.set_shader_parameter("metallic", sp["metallic"])
	body_mat.set_shader_parameter("roughness", sp["roughness"])
	body_mat.set_shader_parameter("swim_speed", swim_speed)
	body_mat.set_shader_parameter("swim_amp", swim_amp)
	body_mat.set_shader_parameter("body_height", body_height)

	var fin_glow := 0.0
	if species_id == "leviathan":
		fin_glow = 1.0
	elif species_id == "koi":
		fin_glow = 0.28
	elif species_id == "walleye":
		fin_glow = 0.05
	var fin_mat := ShaderMaterial.new()
	fin_mat.shader = FIN_SHADER
	fin_mat.set_shader_parameter("fin_color", sp["fin"])
	fin_mat.set_shader_parameter("fin_glow", fin_glow)
	fin_mat.set_shader_parameter("emission_color", sp["emission"])
	fin_mat.set_shader_parameter("emission_strength", sp["emission_strength"])
	fin_mat.set_shader_parameter("swim_speed", swim_speed)
	fin_mat.set_shader_parameter("swim_amp", swim_amp)

	# --- Body ------------------------------------------------------------
	var body_mesh := _build_body(sp)
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = body_mesh
	body.material_override = body_mat
	pivot.add_child(body)

	# --- Fins, barbels, lure stalk --------------------------------------
	var fin_st := SurfaceTool.new()
	fin_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_tail_fin(fin_st, sp)
	_add_dorsal(fin_st, sp)
	_add_anal(fin_st, sp)
	_add_paired_fins(fin_st, sp)
	_add_barbels(fin_st, sp)
	if sp.has("lure") and sp["lure"]:
		_add_lure_stalk(fin_st, sp)
	var fin_mesh := fin_st.commit()
	if fin_mesh and fin_mesh.get_surface_count() > 0:
		fin_mesh.surface_set_material(0, fin_mat)
		var fins := MeshInstance3D.new()
		fins.name = "Fins"
		fins.mesh = fin_mesh
		pivot.add_child(fins)

	# --- Scutes ----------------------------------------------------------
	if sp.has("scutes") and sp["scutes"]:
		var scute_mesh := _build_scutes(sp)
		if scute_mesh:
			var smat := StandardMaterial3D.new()
			smat.albedo_color = sp["accent"]
			smat.metallic = 0.35
			smat.roughness = 0.35
			if species_id == "leviathan":
				smat.emission_enabled = true
				smat.emission = sp["emission"]
				smat.emission_energy_multiplier = 2.6
				smat.albedo_color = sp["accent"]
			else:
				smat.emission_enabled = true
				smat.emission = sp["accent"]
				smat.emission_energy_multiplier = 0.12
			var scutes := MeshInstance3D.new()
			scutes.name = "Scutes"
			scutes.mesh = scute_mesh
			scutes.material_override = smat
			pivot.add_child(scutes)

	# --- Eyes ------------------------------------------------------------
	_add_eyes(pivot, species_id, sp)

	# --- Legendary lure orb ---------------------------------------------
	if sp.has("lure") and sp["lure"]:
		var orb := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.036
		sphere.height = 0.072
		sphere.radial_segments = 16
		sphere.rings = 10
		orb.mesh = sphere
		var omat := StandardMaterial3D.new()
		omat.albedo_color = Color(0.75, 0.98, 1.0)
		omat.emission_enabled = true
		omat.emission = sp["emission"]
		omat.emission_energy_multiplier = 4.0
		omat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		orb.material_override = omat
		orb.position = _lure_orb_pos(sp)
		orb.name = "LureOrb"
		pivot.add_child(orb)

	root.set_meta("species", species_id)
	return root


# -----------------------------------------------------------------------------
# Profile helpers
# -----------------------------------------------------------------------------

static func _f_at(sp: Dictionary, t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	var pts: Array = PROFILES[sp["shape"]]
	for i in range(pts.size() - 1):
		var a: Array = pts[i]
		var b: Array = pts[i + 1]
		if t >= float(a[0]) and t <= float(b[0]):
			var u := inverse_lerp(float(a[0]), float(b[0]), t)
			return lerpf(float(a[1]), float(b[1]), u)
	return float(pts[pts.size() - 1][1])


static func _ry_at(sp: Dictionary, t: float) -> float:
	var depth: float = float(sp["depth"])
	var hf: float = float(sp["head_flat"])
	var ry: float = depth * _f_at(sp, t)
	if hf > 0.0:
		var h := smoothstep(0.05, 0.32, t)
		ry *= lerpf(1.0 - hf * 0.38, 1.0, h)
	return ry


static func _rz_at(sp: Dictionary, t: float) -> float:
	var width: float = float(sp["width"])
	var hf: float = float(sp["head_flat"])
	var rz: float = width * _f_at(sp, t)
	if hf > 0.0:
		var h := smoothstep(0.05, 0.3, t)
		rz *= lerpf(1.0 + hf * 0.35, 1.0, h)
	return rz


static func _top_y(sp: Dictionary, t: float) -> float:
	return _ry_at(sp, t) * 0.97


static func _bottom_y(sp: Dictionary, t: float) -> float:
	var belly: float = float(sp["belly"])
	return -_ry_at(sp, t) * (1.0 + 0.22 * belly * _f_at(sp, t))


static func _build_body(sp: Dictionary) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 30
	var segs := 22
	var belly: float = float(sp["belly"])
	var hf: float = float(sp["head_flat"])
	var verts: Array = []
	for i in range(rings + 1):
		var t: float = float(i) / float(rings)
		t = lerpf(0.004, 0.996, t)
		var x: float = -0.5 + t
		var ry: float = _ry_at(sp, t)
		var rz: float = _rz_at(sp, t)
		var ring: Array = []
		for j in range(segs):
			var a: float = TAU * float(j) / float(segs)
			var sy: float = sin(a)
			var sz: float = cos(a)
			var yy: float = ry * sy
			if sy < 0.0:
				yy *= 1.0 + 0.25 * belly * _f_at(sp, t)
			else:
				yy *= 1.0 - 0.06 * belly * _f_at(sp, t)
			# Slightly flatten the crown on broad-headed fish.
			if hf > 0.0 and sy > 0.0:
				yy *= lerpf(1.0 - hf * 0.18, 1.0, smoothstep(0.05, 0.32, t))
			var zz: float = rz * sz
			# subtle dorsal hump for carp/leviathan
			var cy := 0.0
			if sp["shape"] == "deep" or sp["shape"] == "leviathan":
				cy = ry * 0.06 * smoothstep(0.1, 0.35, t) * (1.0 - smoothstep(0.5, 0.9, t))
			var v := Vector3(x, yy + cy, zz)
			ring.append(v)
			st.set_uv(Vector2(t, float(j) / float(segs)))
			st.add_vertex(v)
		verts.append(ring)
	for i in range(rings):
		for j in range(segs):
			var jn: int = (j + 1) % segs
			var a_i: int = i * segs + j
			var b_i: int = (i + 1) * segs + j
			var c_i: int = i * segs + jn
			var d_i: int = (i + 1) * segs + jn
			# clockwise winding for outward normals
			st.add_index(a_i)
			st.add_index(c_i)
			st.add_index(b_i)
			st.add_index(b_i)
			st.add_index(c_i)
			st.add_index(d_i)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


# -----------------------------------------------------------------------------
# Fin helpers
# -----------------------------------------------------------------------------

static func _fan(st: SurfaceTool, origin: Vector3, tips: Array, colors: Array, origin_color: float = 0.82) -> void:
	# Adds a triangle fan from origin to the tip chain. Double-sided material hides winding.
	var base: int = _next_index(st)
	for k in range(tips.size()):
		_tri_vertex(st, origin, Color(origin_color, origin_color, origin_color))
	for k in range(tips.size()):
		var c: float = colors[k] if k < colors.size() else 0.8
		_tri_vertex(st, tips[k], Color(c, c, c))
	for k in range(tips.size() - 1):
		st.add_index(base)
		st.add_index(base + 1 + k)
		st.add_index(base + 1 + k + 1)


static func _tri_vertex(st: SurfaceTool, p: Vector3, c: Color) -> void:
	st.set_color(c)
	st.set_uv(Vector2(0.5, 0.5))
	st.set_normal(Vector3(0, 0, 1))
	st.add_vertex(p)


static func _next_index(st: SurfaceTool) -> int:
	# SurfaceTool does not expose vertex count, so we track it ourselves via metadata.
	var n: int = int(st.get_meta("vcount", 0))
	return n


static func _tri_vertex_counted(st: SurfaceTool, p: Vector3, c: Color) -> void:
	_tri_vertex(st, p, c)
	st.set_meta("vcount", int(st.get_meta("vcount", 0)) + 1)


static func _fan_c(st: SurfaceTool, origin: Vector3, tips: Array, colors: Array, origin_color: float = 0.82) -> void:
	var base: int = int(st.get_meta("vcount", 0))
	_tri_vertex_counted(st, origin, Color(origin_color, origin_color, origin_color))
	for k in range(tips.size()):
		var c: float = colors[k] if k < colors.size() else 0.8
		_tri_vertex_counted(st, tips[k], Color(c, c, c))
	for k in range(tips.size() - 1):
		st.add_index(base)
		st.add_index(base + 1 + k)
		st.add_index(base + 1 + k + 1)


static func _quad_strip(st: SurfaceTool, bases: Array, tips: Array, colors: Array) -> void:
	for i in range(bases.size() - 1):
		var base_i: int = int(st.get_meta("vcount", 0))
		var cb: float = 0.82
		var ct: float = colors[i] if i < colors.size() else 0.8
		var cn: float = colors[i + 1] if i + 1 < colors.size() else 0.75
		_tri_vertex_counted(st, bases[i], Color(cb, cb, cb))
		_tri_vertex_counted(st, tips[i], Color(ct, ct, ct))
		_tri_vertex_counted(st, bases[i + 1], Color(cb, cb, cb))
		_tri_vertex_counted(st, tips[i + 1], Color(cn, cn, cn))
		st.add_index(base_i)
		st.add_index(base_i + 1)
		st.add_index(base_i + 2)
		st.add_index(base_i + 2)
		st.add_index(base_i + 1)
		st.add_index(base_i + 3)


static func _add_tail_fin(st: SurfaceTool, sp: Dictionary) -> void:
	var depth: float = float(sp["depth"])
	var tail: String = sp["tail"]
	var ts: float = float(sp["tail_size"])
	var x0: float = 0.475
	var ry_end: float = _ry_at(sp, 0.97)
	var H: float = depth * (ts / 0.2) * 1.02
	var L: float = 0.12 + ts * 0.62
	if sp["shape"] == "eel":
		H = depth * 1.45
		L = 0.14
	var root := Vector3(x0, 0.0, 0.0)
	var tips: Array = []
	var cols: Array = []
	var top := Vector3(x0, ry_end * 0.9, 0.0)
	var bot := Vector3(x0, -ry_end * 0.9, 0.0)
	if tail == "fork":
		tips = [top, Vector3(x0 + L * 0.42, H * 0.62, 0), Vector3(x0 + L * 0.92, H * 0.92, 0), Vector3(x0 + L, H, 0),
			Vector3(x0 + L * 0.82, H * 0.58, 0), Vector3(x0 + L * 0.60, H * 0.16, 0), Vector3(x0 + L * 0.56, 0, 0),
			Vector3(x0 + L * 0.60, -H * 0.16, 0), Vector3(x0 + L * 0.82, -H * 0.58, 0), Vector3(x0 + L, -H, 0),
			Vector3(x0 + L * 0.92, -H * 0.92, 0), Vector3(x0 + L * 0.42, -H * 0.62, 0), bot]
		cols = [0.75, 0.9, 0.72, 1.0, 0.68, 0.78, 1.0, 0.74, 0.68, 1.0, 0.72, 0.9, 0.75]
	elif tail == "lunate" or tail == "flow":
		var spread := 1.0 if tail == "lunate" else 0.9
		var notch := 0.33 if tail == "lunate" else 0.5
		tips = [top, Vector3(x0 + L * 0.38, H * 0.55 * spread, 0.01), Vector3(x0 + L * 0.78, H * 0.96 * spread, 0.02),
			Vector3(x0 + L * 1.02, H * 1.14 * spread, 0.0), Vector3(x0 + L * 0.92, H * 0.8 * spread, -0.015),
			Vector3(x0 + L * (notch + 0.16), H * 0.28, 0.02), Vector3(x0 + L * notch, 0.0, 0.015),
			Vector3(x0 + L * (notch + 0.16), -H * 0.28, -0.02), Vector3(x0 + L * 0.92, -H * 0.8 * spread, 0.015),
			Vector3(x0 + L * 1.02, -H * 1.14 * spread, 0.0), Vector3(x0 + L * 0.78, -H * 0.96 * spread, -0.02),
			Vector3(x0 + L * 0.38, -H * 0.55 * spread, -0.01), bot]
		cols = [0.72, 0.9, 0.7, 1.0, 0.62, 0.8, 0.9, 0.8, 0.62, 1.0, 0.7, 0.9, 0.72]
	elif tail == "shark":
		tips = [top, Vector3(x0 + L * 0.35, H * 0.62, 0.0), Vector3(x0 + L * 0.72, H * 1.1, 0.0),
			Vector3(x0 + L * 1.1, H * 1.62, 0.0), Vector3(x0 + L * 0.86, H * 0.95, 0.0),
			Vector3(x0 + L * 0.5, H * 0.28, 0.0), Vector3(x0 + L * 0.46, 0.0, 0.0),
			Vector3(x0 + L * 0.42, -H * 0.3, 0.0), Vector3(x0 + L * 0.32, -H * 0.58, 0.0), bot]
		cols = [0.75, 0.9, 0.72, 1.0, 0.68, 0.8, 1.0, 0.85, 0.9, 0.75]
	elif tail == "eel":
		tips = [top, Vector3(x0 + L * 0.4, H * 0.7, 0), Vector3(x0 + L * 0.86, H * 0.62, 0), Vector3(x0 + L, 0, 0),
			Vector3(x0 + L * 0.86, -H * 0.62, 0), Vector3(x0 + L * 0.4, -H * 0.7, 0), bot]
		cols = [0.75, 0.92, 1.0, 0.9, 1.0, 0.92, 0.75]
	else:
		# rounded fan
		var n := 11
		tips.append(top)
		cols.append(0.75)
		for k in range(n):
			var ang := deg_to_rad(lerpf(72.0, -72.0, float(k) / float(n - 1)))
			var rad := L * (0.92 + 0.1 * cos(ang * 1.4))
			tips.append(Vector3(x0 + cos(ang) * rad, sin(ang) * H * 1.05, 0.0))
			cols.append(1.0 if k % 2 == 0 else 0.66)
		tips.append(bot)
		cols.append(0.75)
	_fan_c(st, root, tips, cols, 0.84)


static func _add_dorsal(st: SurfaceTool, sp: Dictionary) -> void:
	var depth: float = float(sp["depth"])
	var dtype: String = sp["dorsal"]
	var shape: String = sp["shape"]
	if dtype == "eel":
		var bases: Array = []
		var tips: Array = []
		var cols: Array = []
		var n := 18
		for i in range(n):
			var u := float(i) / float(n - 1)
			var x := lerpf(-0.16, 0.5, u)
			var t := x + 0.5
			var by := _top_y(sp, t)
			var h := depth * (0.25 + 0.55 * sin(PI * clampf(u * 1.06 + 0.02, 0.0, 1.0)))
			if u > 0.86:
				h = lerpf(h, 0.012, inverse_lerp(0.86, 1.0, u))
			bases.append(Vector3(x, by - 0.004, 0.0))
			tips.append(Vector3(x, by + h, 0.0))
			cols.append(1.0 if i % 2 == 0 else 0.68)
		_quad_strip(st, bases, tips, cols)
		return
	if dtype == "blade":
		var x0 := -0.2
		var x1 := 0.4
		var n := 8
		var root := Vector3(x0, _top_y(sp, x0 + 0.5) - 0.01, 0.0)
		var tips: Array = []
		var cols: Array = []
		for k in range(n):
			var u0 := float(k) / float(n - 1)
			var px := lerpf(x0, x1, u0)
			var t0 := px + 0.5
			var hh := depth * (1.35 - 0.55 * u0)
			var base_y: float = _top_y(sp, t0)
			if k == 0:
				tips.append(Vector3(px + 0.015, base_y + 0.01, 0.0))
				cols.append(0.6)
			else:
				tips.append(Vector3(px + 0.03, base_y + hh, 0.0))
				cols.append(1.0)
				if k < n - 1:
					var vx := px + (x1 - x0) / float(n - 1) * 0.42
					var vt := clampf(vx + 0.5, 0.0, 1.0)
					tips.append(Vector3(vx, _top_y(sp, vt) + hh * 0.42, 0.0))
					cols.append(0.58)
		# reverse so the blade sweeps back from the root
		_fan_c(st, root, tips, cols, 0.9)
		# extra tall front spines
		for k in range(3):
			var sx := -0.16 + float(k) * 0.05
			var sy := _top_y(sp, sx + 0.5)
			var h := depth * (1.55 - float(k) * 0.18)
			_fan_c(st, Vector3(sx, sy - 0.008, 0.0), [Vector3(sx + 0.012, sy + 0.01, 0.0), Vector3(sx + 0.055, sy + h * 0.55, 0.0), Vector3(sx + 0.03, sy + h, 0.0), Vector3(sx - 0.015, sy + h * 0.35, 0.0)], [0.8, 0.9, 1.0, 0.75], 0.9)
		return
	if dtype == "spiny":
		# spiny front dorsal
		var x0 := -0.16
		var x1 := 0.05
		var n := 6
		var root := Vector3(x0, _top_y(sp, x0 + 0.5) - 0.012, 0.0)
		var tips: Array = []
		var cols: Array = []
		tips.append(Vector3(x0 - 0.01, _top_y(sp, x0 + 0.5) + 0.005, 0.0))
		cols.append(0.65)
		for k in range(n):
			var u := float(k) / float(n - 1)
			var px := lerpf(x0, x1, u)
			var hh := depth * (0.98 + 0.28 * sin(u * PI * 0.9 + 0.2))
			tips.append(Vector3(px + 0.012, _top_y(sp, px + 0.5) + hh * 0.55, 0.0))
			cols.append(0.72)
			tips.append(Vector3(px + 0.022, _top_y(sp, px + 0.5) + hh, 0.0))
			cols.append(1.0)
		tips.append(Vector3(x1 + 0.025, _top_y(sp, x1 + 0.5) + 0.005, 0.0))
		cols.append(0.65)
		_fan_c(st, root, tips, cols, 0.86)
		# soft rear dorsal
		var rx0 := 0.1
		var rx1 := 0.26
		var rroot := Vector3(rx0, _top_y(sp, rx0 + 0.5) - 0.01, 0.0)
		var rtips: Array = [Vector3(rx0, _top_y(sp, rx0 + 0.5) + 0.004, 0.0)]
		var rcols: Array = [0.68]
		for k in range(5):
			var u := float(k) / 4.0
			var px := lerpf(rx0 + 0.01, rx1, u)
			var hh := depth * (0.55 + 0.35 * sin(u * PI))
			rtips.append(Vector3(px, _top_y(sp, px + 0.5) + hh, 0.0))
			rcols.append(1.0 if k % 2 == 0 else 0.7)
		rtips.append(Vector3(rx1 + 0.01, _top_y(sp, rx1 + 0.5) + 0.004, 0.0))
		rcols.append(0.68)
		_fan_c(st, rroot, rtips, rcols, 0.84)
		return

	# Soft / sail / rear dorsal
	var x0 := -0.17
	var x1 := 0.26
	var hbase := depth * 1.02
	if dtype == "rear":
		x0 = 0.24
		x1 = 0.41
		hbase = depth * 1.3
	elif dtype == "sail":
		x0 = -0.17
		x1 = 0.23
		hbase = depth * 1.1
		if shape == "deep" and sp.has("tail") and sp["tail"] == "flow":
			x1 = 0.29
			hbase = depth * 1.42
	elif shape == "sturgeon":
		x0 = 0.27
		x1 = 0.4
		hbase = depth * 0.85
	var root := Vector3(x0, _top_y(sp, x0 + 0.5) - 0.012, 0.0)
	var tips: Array = [Vector3(x0 - 0.008, _top_y(sp, x0 + 0.5) + 0.006, 0.0)]
	var cols: Array = [0.68]
	var n := 7
	for k in range(n):
		var u := float(k) / float(n - 1)
		var px := lerpf(x0 + 0.005, x1, u)
		var profile := sin(clampf(u * 0.86 + 0.1, 0.0, 1.0) * PI)
		var hh := hbase * (0.25 + 0.75 * profile)
		if dtype == "rear":
			hh = hbase * (0.4 + 0.6 * sin(u * PI))
		tips.append(Vector3(px + 0.015, _top_y(sp, px + 0.5) + hh, 0.0))
		cols.append(1.0 if k % 2 == 0 else 0.66)
	tips.append(Vector3(x1 + 0.012, _top_y(sp, x1 + 0.5) + 0.006, 0.0))
	cols.append(0.68)
	_fan_c(st, root, tips, cols, 0.84)
	# Trout's little adipose fin.
	if shape == "stream":
		var ax := 0.345
		var ay: float = _top_y(sp, ax + 0.5)
		_fan_c(st, Vector3(ax, ay - 0.006, 0.0), [Vector3(ax + 0.01, ay + 0.003, 0.0), Vector3(ax + 0.03, ay + depth * 0.42, 0.0), Vector3(ax + 0.055, ay + 0.002, 0.0)], [0.7, 1.0, 0.7], 0.84)


static func _add_anal(st: SurfaceTool, sp: Dictionary) -> void:
	var depth: float = float(sp["depth"])
	var shape: String = sp["shape"]
	if sp["dorsal"] == "eel":
		var bases: Array = []
		var tips: Array = []
		var cols: Array = []
		var n := 16
		for i in range(n):
			var u := float(i) / float(n - 1)
			var x := lerpf(0.06, 0.5, u)
			var t := x + 0.5
			var by := _bottom_y(sp, t)
			var h := depth * (0.22 + 0.5 * sin(PI * clampf(u * 1.04 + 0.03, 0.0, 1.0)))
			bases.append(Vector3(x, by + 0.004, 0.0))
			tips.append(Vector3(x, by - h, 0.0))
			cols.append(1.0 if i % 2 == 0 else 0.68)
		_quad_strip(st, bases, tips, cols)
		return
	var x0 := 0.14
	var x1 := 0.3
	var hbase := depth * 0.72
	if shape == "deep" or shape == "stream":
		x0 = 0.16
		x1 = 0.3
		hbase = depth * 0.78
	if sp["dorsal"] == "rear":
		x0 = 0.26
		x1 = 0.4
		hbase = depth * 1.05
	if shape == "leviathan":
		x0 = 0.06
		x1 = 0.4
		hbase = depth * 0.95
	if shape == "sturgeon":
		x0 = 0.28
		x1 = 0.4
		hbase = depth * 0.6
	var root := Vector3(x0, _bottom_y(sp, x0 + 0.5) + 0.012, 0.0)
	var tips: Array = [Vector3(x0 - 0.005, _bottom_y(sp, x0 + 0.5) - 0.004, 0.0)]
	var cols: Array = [0.68]
	var n := 6
	for k in range(n):
		var u := float(k) / float(n - 1)
		var px := lerpf(x0 + 0.005, x1, u)
		var profile := sin(clampf(u * 0.84 + 0.1, 0.0, 1.0) * PI)
		var hh := hbase * (0.28 + 0.72 * profile)
		if shape == "leviathan":
			hh = hbase * (0.35 + 0.65 * (1.0 - u * 0.5)) * (0.72 + 0.28 * sin(u * PI * 3.0))
		tips.append(Vector3(px + 0.012, _bottom_y(sp, px + 0.5) - hh, 0.0))
		cols.append(1.0 if k % 2 == 0 else 0.67)
	tips.append(Vector3(x1 + 0.01, _bottom_y(sp, x1 + 0.5) - 0.004, 0.0))
	cols.append(0.68)
	_fan_c(st, root, tips, cols, 0.84)


static func _add_paired_fins(st: SurfaceTool, sp: Dictionary) -> void:
	var depth: float = float(sp["depth"])
	var shape: String = sp["shape"]
	var fs: float = float(sp["fin_size"])
	var belly: float = float(sp["belly"])
	var px := -0.24
	var pt := px + 0.5
	var py := -_ry_at(sp, pt) * 0.18
	var pz := _rz_at(sp, pt) * 0.82
	for side in [-1.0, 1.0]:
		# Pectoral fin - sweeps back, down and outward.
		var base := Vector3(px, py, side * pz)
		var u := Vector3(1.0, -0.25, side * 0.48).normalized()
		var v := Vector3(-0.15, -1.0, side * 0.35).normalized()
		var L := (0.055 + depth * 0.5) * fs * 1.15
		var tips: Array = [base + Vector3(0, 0, 0)]
		var cols: Array = [0.66]
		var n := 6
		for k in range(n):
			var a := deg_to_rad(lerpf(-32.0, 62.0, float(k) / float(n - 1)))
			var r := L * (0.72 + 0.3 * sin(float(k) / float(n - 1) * PI * 0.9 + 0.25))
			var p := base + u * (cos(a) * r) + v * (sin(a) * r * 0.62)
			if shape == "leviathan" or sp["tail"] == "flow":
				# flowing ribbon tips trail further back
				p += u * (L * 0.25 * sin(float(k) * 1.7 + 0.7))
			tips.append(p)
			cols.append(1.0 if k % 2 == 0 else 0.68)
		# origin is the front root, tips fan from it
		_fan_c(st, base + u * 0.012, tips.slice(1), cols.slice(1), 0.82)

	# Pelvic fins
	var vx := -0.07
	var vt := vx + 0.5
	var vy := _bottom_y(sp, vt) * 0.94
	var vz := _rz_at(sp, vt) * 0.55
	for side in [-1.0, 1.0]:
		var base := Vector3(vx, vy, side * vz)
		var u := Vector3(0.95, -0.35, side * 0.4).normalized()
		var v := Vector3(-0.1, -1.0, side * 0.5).normalized()
		var L := (0.038 + depth * 0.34) * fs * 1.1
		var tips: Array = []
		var cols: Array = []
		var n := 4
		for k in range(n):
			var a := deg_to_rad(lerpf(5.0, 72.0, float(k) / float(n - 1)))
			var p := base + u * (cos(a) * L) + v * (sin(a) * L * 0.6)
			tips.append(p)
			cols.append(1.0 if k % 2 == 0 else 0.68)
		_fan_c(st, base, tips, cols, 0.82)


# -----------------------------------------------------------------------------
# Barbels & lure stalk (tubes)
# -----------------------------------------------------------------------------

static func _add_tube(st: SurfaceTool, pts: Array, r0: float, r1: float, sides: int = 5, bright: float = 0.9) -> void:
	var n := pts.size()
	if n < 2:
		return
	var rings: Array = []
	for i in range(n):
		var p: Vector3 = pts[i]
		var tangent: Vector3
		if i == 0:
			tangent = (pts[1] - pts[0]).normalized()
		elif i == n - 1:
			tangent = (pts[n - 1] - pts[n - 2]).normalized()
		else:
			tangent = (pts[i + 1] - pts[i - 1]).normalized()
		var ref := Vector3.UP
		if absf(tangent.dot(ref)) > 0.9:
			ref = Vector3.RIGHT
		var b1 := tangent.cross(ref).normalized()
		var b2 := tangent.cross(b1).normalized()
		var rad := lerpf(r0, r1, float(i) / float(n - 1))
		var ring: Array = []
		for j in range(sides):
			var a := TAU * float(j) / float(sides)
			ring.append(p + (b1 * cos(a) + b2 * sin(a)) * rad)
		rings.append(ring)
	for i in range(n - 1):
		for j in range(sides):
			var jn := (j + 1) % sides
			var base_i := int(st.get_meta("vcount", 0))
			var c0 := bright * (0.82 + 0.18 * sin(float(j) * 2.0))
			for p in [rings[i][j], rings[i][jn], rings[i + 1][j], rings[i + 1][jn]]:
				_tri_vertex_counted(st, p, Color(c0, c0, c0))
			st.add_index(base_i)
			st.add_index(base_i + 1)
			st.add_index(base_i + 2)
			st.add_index(base_i + 2)
			st.add_index(base_i + 1)
			st.add_index(base_i + 3)


static func _add_barbels(st: SurfaceTool, sp: Dictionary) -> void:
	var shape: String = sp["shape"]
	var depth: float = float(sp["depth"])
	var width: float = float(sp["width"])
	var count: int = int(sp.get("barbels", 0))
	if count <= 0:
		return
	var r := 0.0045 + depth * 0.012
	if shape == "catfish":
		for side in [-1.0, 1.0]:
			# Long maxillary whiskers
			_add_tube(st, [Vector3(-0.43, -0.012, side * width * 0.66), Vector3(-0.5, -0.008, side * width * 0.95),
				Vector3(-0.57, -0.028, side * width * 1.18), Vector3(-0.62, -0.068, side * width * 1.32),
				Vector3(-0.65, -0.115, side * width * 1.38)], r * 1.15, r * 0.25, 5, 0.92)
			# Medium chin whiskers
			_add_tube(st, [Vector3(-0.4, -0.055, side * width * 0.34), Vector3(-0.45, -0.088, side * width * 0.42),
				Vector3(-0.5, -0.132, side * width * 0.48), Vector3(-0.52, -0.175, side * width * 0.52)], r, r * 0.25, 5, 0.86)
			# Short nasal whiskers
			_add_tube(st, [Vector3(-0.465, -0.04, side * width * 0.2), Vector3(-0.505, -0.064, side * width * 0.24),
				Vector3(-0.535, -0.098, side * width * 0.28)], r * 0.8, r * 0.25, 5, 0.86)
	elif shape == "sturgeon":
		for side in [-1.0, 1.0]:
			for k in range(2):
				var zz: float = side * width * (0.22 + float(k) * 0.26)
				_add_tube(st, [Vector3(-0.41 + float(k) * 0.02, -_ry_at(sp, 0.1) * 0.62, zz),
					Vector3(-0.43 + float(k) * 0.02, -_ry_at(sp, 0.1) * 0.9 - 0.02, zz + side * 0.01),
					Vector3(-0.445 + float(k) * 0.02, -_ry_at(sp, 0.1) * 0.9 - 0.055, zz + side * 0.018)], r * 0.85, r * 0.25, 5, 0.88)
	elif shape == "leviathan":
		for side in [-1.0, 1.0]:
			# Long luminous tendrils trailing from the jaw.
			_add_tube(st, [Vector3(-0.42, -0.045, side * width * 0.62), Vector3(-0.5, -0.085, side * width * 0.86),
				Vector3(-0.52, -0.14, side * width * 1.06), Vector3(-0.46, -0.19, side * width * 1.18),
				Vector3(-0.36, -0.205, side * width * 1.2)], r * 1.5, r * 0.3, 6, 1.0)
			_add_tube(st, [Vector3(-0.385, -0.07, side * width * 0.36), Vector3(-0.415, -0.122, side * width * 0.45),
				Vector3(-0.46, -0.175, side * width * 0.5), Vector3(-0.52, -0.198, side * width * 0.52)], r * 1.1, r * 0.3, 6, 0.94)
			_add_tube(st, [Vector3(-0.462, -0.055, side * width * 0.2), Vector3(-0.488, -0.078, side * width * 0.24),
				Vector3(-0.505, -0.108, side * width * 0.28)], r * 0.85, r * 0.3, 5, 0.9)
	else:
		# Carp / koi: two small barbels at the corners of the mouth.
		for side in [-1.0, 1.0]:
			_add_tube(st, [Vector3(-0.45, -0.035, side * width * 0.3), Vector3(-0.485, -0.055, side * width * 0.4),
				Vector3(-0.505, -0.09, side * width * 0.45)], r * 0.9, r * 0.3, 5, 0.88)


static func _lure_orb_pos(sp: Dictionary) -> Vector3:
	var depth: float = float(sp["depth"])
	return Vector3(-0.635, depth * 2.05, 0.0)


static func _add_lure_stalk(st: SurfaceTool, sp: Dictionary) -> void:
	var depth: float = float(sp["depth"])
	var base := Vector3(-0.3, _top_y(sp, 0.2) - 0.006, 0.0)
	var orb := _lure_orb_pos(sp)
	var mid1 := Vector3(-0.38, orb.y * 0.85, 0.015)
	var mid2 := Vector3(-0.51, orb.y * 0.86, 0.03)
	var pts: Array = [base, Vector3(-0.33, depth * 1.35, 0.0), Vector3(-0.39, depth * 1.85, 0.01),
		Vector3(-0.48, orb.y * 1.02, 0.02), Vector3(-0.56, orb.y * 1.02, 0.01), orb + Vector3(0.02, -0.005, 0.0)]
	_add_tube(st, pts, depth * 0.085, depth * 0.04, 5, 1.0)


# -----------------------------------------------------------------------------
# Scutes / eyes
# -----------------------------------------------------------------------------

static func _add_pyramid(st: SurfaceTool, center: Vector3, half_x: float, half_z: float, height: float, dir: Vector3) -> void:
	# Simple 4-sided pyramid pointing along dir (UP or outward).
	var up := dir.normalized()
	var ref := Vector3.RIGHT if absf(up.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var bx := up.cross(ref).normalized() * half_x
	var bz := up.cross(bx).normalized() * half_z
	var apex := center + up * height
	var corners := [center + bx + bz, center - bx + bz, center - bx - bz, center + bx - bz]
	var base_i := int(st.get_meta("vcount", 0))
	for c in corners:
		_tri_vertex_counted(st, c, Color(0.8, 0.8, 0.8))
	_tri_vertex_counted(st, apex, Color(1.0, 1.0, 1.0))
	for k in range(4):
		st.add_index(base_i + k)
		st.add_index(base_i + (k + 1) % 4)
		st.add_index(base_i + 4)


static func _build_scutes(sp: Dictionary) -> ArrayMesh:
	var shape: String = sp["shape"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_meta("vcount", 0)
	var width: float = float(sp["width"])
	var depth: float = float(sp["depth"])
	# Dorsal ridge plates.
	var n := 10
	for i in range(n):
		if shape == "leviathan" and i < 5:
			continue  # the blade spines cover the front
		var u := float(i) / float(n - 1)
		var x := lerpf(-0.2, 0.36, u)
		var t := x + 0.5
		var ty := _top_y(sp, t)
		var s := 1.0 - 0.35 * u
		_add_pyramid(st, Vector3(x, ty - 0.01, 0.0), 0.03 * s, 0.022 * s, 0.036 * s, Vector3.UP)
	# Lateral rows.
	for side in [-1.0, 1.0]:
		for i in range(9):
			var u := float(i) / 8.0
			var x := lerpf(-0.17, 0.37, u)
			var t := x + 0.5
			var rz := _rz_at(sp, t)
			var ry := _ry_at(sp, t)
			var c := Vector3(x, -ry * 0.08, side * (rz * 0.9))
			_add_pyramid(st, c, 0.028, 0.024, 0.03 * (1.0 - 0.3 * u), Vector3(0, 0.1, side))
	st.generate_normals()
	return st.commit()


static func _add_eyes(pivot: Node3D, species_id: String, sp: Dictionary) -> void:
	var depth: float = float(sp["depth"])
	var t_eye := 0.165
	var eye_mult := 1.0
	match species_id:
		"pike": t_eye = 0.15
		"eel": t_eye = 0.075; eye_mult = 0.72
		"catfish": t_eye = 0.115; eye_mult = 0.68
		"sturgeon": t_eye = 0.13; eye_mult = 0.78
		"leviathan": t_eye = 0.125; eye_mult = 0.86
		"walleye": eye_mult = 1.32
		"perch": eye_mult = 1.1
		"koi": eye_mult = 0.84
		"tench": eye_mult = 0.95
	var ex := -0.5 + t_eye
	var ey: float = _ry_at(sp, t_eye) * 0.3
	var ez: float = _rz_at(sp, t_eye) * 0.84
	var er: float = depth * 0.17 * eye_mult
	var iris_mat := StandardMaterial3D.new()
	iris_mat.albedo_color = sp["eye"]
	iris_mat.metallic = 0.45
	iris_mat.roughness = 0.18
	iris_mat.emission_enabled = true
	iris_mat.emission = sp["eye"]
	var glow_energy := 0.12
	if species_id == "walleye":
		glow_energy = 0.95
	elif species_id == "leviathan":
		glow_energy = 1.8
	elif species_id == "pike" or species_id == "perch":
		glow_energy = 0.25
	iris_mat.emission_energy_multiplier = glow_energy
	var pupil_mat := StandardMaterial3D.new()
	pupil_mat.albedo_color = Color(0.015, 0.015, 0.02)
	pupil_mat.roughness = 0.08
	pupil_mat.metallic = 0.1
	var glint_mat := StandardMaterial3D.new()
	glint_mat.albedo_color = Color(1, 1, 1)
	glint_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glint_mat.emission_enabled = true
	glint_mat.emission = Color(1, 0.98, 0.9)
	glint_mat.emission_energy_multiplier = 0.6

	var iris_mesh := SphereMesh.new()
	iris_mesh.radius = er
	iris_mesh.height = er * 2.0
	iris_mesh.radial_segments = 14
	iris_mesh.rings = 8
	var pupil_mesh := SphereMesh.new()
	pupil_mesh.radius = er * 0.56
	pupil_mesh.height = er * 1.12
	pupil_mesh.radial_segments = 12
	pupil_mesh.rings = 6
	var glint_mesh := SphereMesh.new()
	glint_mesh.radius = er * 0.16
	glint_mesh.height = er * 0.32
	glint_mesh.radial_segments = 8
	glint_mesh.rings = 4
	for side in [-1.0, 1.0]:
		var iris := MeshInstance3D.new()
		iris.mesh = iris_mesh
		iris.material_override = iris_mat
		iris.position = Vector3(ex, ey, side * ez)
		iris.scale = Vector3(1.0, 1.0, 0.72)
		iris.name = "EyeIris" + ("L" if side < 0 else "R")
		pivot.add_child(iris)

		var pupil := MeshInstance3D.new()
		pupil.mesh = pupil_mesh
		pupil.material_override = pupil_mat
		pupil.position = Vector3(ex - er * 0.04, ey + er * 0.02, side * (ez + er * 0.52))
		pupil.scale = Vector3(0.95, 1.06, 0.55)
		pupil.name = "EyePupil" + ("L" if side < 0 else "R")
		pivot.add_child(pupil)

		var glint := MeshInstance3D.new()
		glint.mesh = glint_mesh
		glint.material_override = glint_mat
		glint.position = Vector3(ex - er * 0.28, ey + er * 0.34, side * (ez + er * 0.72))
		glint.name = "EyeGlint" + ("L" if side < 0 else "R")
		pivot.add_child(glint)
