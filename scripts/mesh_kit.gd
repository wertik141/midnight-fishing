class_name MeshKit
extends RefCounted
## Small procedural modeling toolkit used by the world, props and the fishing rod.


static func std_mat(albedo: Color, metallic: float = 0.0, roughness: float = 0.65, emission: Color = Color.BLACK, emission_energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.metallic = metallic
	m.roughness = roughness
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = emission_energy
	return m


static func unshaded_mat(albedo: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


static func transparent_mat(albedo: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return m


static func box(size: Vector3, mat: Material, pos: Vector3 = Vector3.ZERO, name: String = "Box") -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.name = name
	return mi


static func cylinder(radius_top: float, radius_bottom: float, height: float, mat: Material, pos: Vector3 = Vector3.ZERO, segments: int = 12, name: String = "Cylinder") -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius_top
	mesh.bottom_radius = radius_bottom
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.name = name
	return mi


static func sphere(radius: float, mat: Material, pos: Vector3 = Vector3.ZERO, segments: int = 16, rings: int = 8, name: String = "Sphere") -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = segments
	mesh.rings = rings
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.name = name
	return mi


static func capsule(radius: float, height: float, mat: Material, pos: Vector3 = Vector3.ZERO, name: String = "Capsule") -> MeshInstance3D:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	mesh.rings = 4
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.name = name
	return mi


## Creates a surface of revolution around the Y axis. Profile points are Vector2(radius, y), ordered bottom to top.
static func lathe(profile: Array, segments: int = 16, smooth: bool = true) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := profile.size()
	for i in range(n):
		var p: Vector2 = profile[i]
		for j in range(segments + 1):
			var a := TAU * float(j) / float(segments)
			st.set_uv(Vector2(float(j) / float(segments), float(i) / float(n - 1)))
			st.add_vertex(Vector3(p.x * cos(a), p.y, p.x * sin(a)))
	for i in range(n - 1):
		for j in range(segments):
			var a_i := i * (segments + 1) + j
			var b_i := (i + 1) * (segments + 1) + j
			var c_i := i * (segments + 1) + j + 1
			var d_i := (i + 1) * (segments + 1) + j + 1
			st.add_index(a_i)
			st.add_index(c_i)
			st.add_index(b_i)
			st.add_index(b_i)
			st.add_index(c_i)
			st.add_index(d_i)
	if not smooth:
		st.generate_normals()
	else:
		st.generate_normals()
	st.generate_tangents()
	return st.commit()


## Creates a curved tube mesh along a list of points.
static func tube(points: Array, radii: Array, sides: int = 8) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := points.size()
	if n < 2:
		return st.commit()
	for i in range(n):
		var p: Vector3 = points[i]
		var tangent: Vector3
		if i == 0:
			tangent = (points[1] - points[0]).normalized()
		elif i == n - 1:
			tangent = (points[n - 1] - points[n - 2]).normalized()
		else:
			tangent = (points[i + 1] - points[i - 1]).normalized()
		var ref := Vector3.UP
		if absf(tangent.dot(ref)) > 0.9:
			ref = Vector3.RIGHT
		var b1 := tangent.cross(ref).normalized()
		var b2 := tangent.cross(b1).normalized()
		var rad: float = radii[i] if i < radii.size() else radii[radii.size() - 1]
		for j in range(sides):
			var a := TAU * float(j) / float(sides)
			st.set_uv(Vector2(float(j) / float(sides), float(i) / float(n - 1)))
			st.add_vertex(p + (b1 * cos(a) + b2 * sin(a)) * rad)
	for i in range(n - 1):
		for j in range(sides):
			var jn := (j + 1) % sides
			var a_i := i * sides + j
			var b_i := (i + 1) * sides + j
			var c_i := i * sides + jn
			var d_i := (i + 1) * sides + jn
			st.add_index(a_i)
			st.add_index(c_i)
			st.add_index(b_i)
			st.add_index(b_i)
			st.add_index(c_i)
			st.add_index(d_i)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


## Chain of thin cylinders forming a rope. Returned node is centered at the origin.
static func rope(points: Array, radius: float, mat: Material) -> Node3D:
	var root := Node3D.new()
	root.name = "Rope"
	for i in range(points.size() - 1):
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var d := b - a
		var length := d.length()
		if length < 0.001:
			continue
		var mi := cylinder(radius, radius, length, mat, Vector3.ZERO, 6, "Seg%d" % i)
		mi.transform = Transform3D(Basis(Quaternion(Vector3.UP, d / length)), (a + b) * 0.5)
		root.add_child(mi)
	return root


static func soft_circle_texture(size: int = 64) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := float(size - 1) * 0.5
	for y in range(size):
		for x in range(size):
			var d := Vector2(float(x) - c, float(y) - c).length() / c
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a * (3.0 - 2.0 * a)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)


static func soft_wisp_texture(size: int = 96) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := float(size - 1) * 0.5
	for y in range(size):
		for x in range(size):
			var dx := (float(x) - c) / c
			var dy := (float(y) - c) / c
			var d := sqrt(dx * dx * 0.65 + dy * dy * 1.6)
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a * a
			# wispy horizontal streaks
			a *= 0.7 + 0.3 * sin(dy * 18.0 + dx * 5.0)
			img.set_pixel(x, y, Color(1, 1, 1, clampf(a, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


static func make_multimesh(mesh: Mesh, material: Material, transforms: Array, name: String = "MultiMesh") -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = material
	mmi.name = name
	return mmi
