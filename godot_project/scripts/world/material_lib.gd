class_name MaterialLib
extends RefCounted
## Shared HD-2D material & modular 3D prop builder with nearest-neighbor pixel fidelity.

static var _cache: Dictionary = {}


static func tex_mat(tex_name: String, uv_scale: Vector2 = Vector2.ONE, tint: Color = Color.WHITE,
		roughness: float = 0.90, use_normal: bool = true, normal_depth: float = 1.15) -> StandardMaterial3D:
	var key := "%s_%s_%s_%.2f_%s" % [tex_name, str(uv_scale), tint.to_html(), roughness, str(use_normal)]
	if _cache.has(key):
		return _cache[key]

	var mat := StandardMaterial3D.new()
	var tex_path := "res://assets/textures/%s.png" % tex_name
	if ResourceLoader.exists(tex_path):
		mat.albedo_texture = ResourceLoader.load(tex_path)
	mat.albedo_color = tint
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.uv1_scale = Vector3(uv_scale.x, uv_scale.y, 1.0)
	mat.roughness = roughness
	mat.metallic = 0.0
	mat.metallic_specular = 0.14

	if use_normal:
		var norm_path := "res://assets/textures/normals/%s_normal.png" % tex_name
		if ResourceLoader.exists(norm_path):
			mat.normal_enabled = true
			mat.normal_texture = ResourceLoader.load(norm_path)
			mat.normal_scale = normal_depth

	_cache[key] = mat
	return mat


static func emissive_mat(color: Color, emission_color: Color, energy: float = 3.2) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = emission_color
	mat.emission_energy_multiplier = energy
	mat.roughness = 0.3
	return mat


static func window_mat(energy: float = 1.12) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	var tex := ResourceLoader.load("res://assets/textures/tex_window_glow.png") as Texture2D
	mat.albedo_texture = tex
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.emission_enabled = true
	mat.emission_texture = tex
	mat.emission = Color(1.0, 0.74, 0.36)
	mat.emission_energy_multiplier = energy
	mat.roughness = 0.45
	return mat


static func flat_mat(color: Color, roughness: float = 0.88, metallic: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	mat.metallic_specular = 0.15 if metallic < 0.2 else 0.5
	return mat


static func add_box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material,
		rot_deg: Vector3 = Vector3.ZERO, cast_shadow: bool = true) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func add_cylinder(parent: Node3D, pos: Vector3, top_r: float, bot_r: float, h: float,
		mat: Material, radial_segs: int = 10, cast_shadow: bool = true) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_r
	mesh.bottom_radius = bot_r
	mesh.height = h
	mesh.radial_segments = radial_segs
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func add_quad(parent: Node3D, pos: Vector3, size: Vector2, mat: Material,
		upright: bool = false, rot_deg: Vector3 = Vector3.ZERO, cast_shadow: bool = false) -> MeshInstance3D:
	var mesh := QuadMesh.new()
	mesh.size = size
	mesh.material = mat
	if not upright:
		mesh.orientation = PlaneMesh.FACE_Y
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func add_collider(parent: Node3D, center: Vector3, size: Vector3, col_name: String = "SolidBody") -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = col_name
	body.position = center
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	parent.add_child(body)
	return body


static func add_omni(parent: Node3D, pos: Vector3, color: Color, energy: float,
		radius: float, shadow: bool = false) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = radius
	l.omni_attenuation = 1.45
	l.shadow_enabled = shadow
	parent.add_child(l)
	return l


static func add_pitched_roof(parent: Node3D, center: Vector3, width: float, depth: float,
		peak_h: float, roof_tex: String, trim_mat: Material) -> void:
	# Two angled roof slopes + triangular gable ends (built via PrismMesh)
	var half_d := depth * 0.5
	var slope_len := sqrt(half_d * half_d + peak_h * peak_h) + 0.35
	var angle_deg := rad_to_deg(atan2(peak_h, half_d))
	var roof_mat := tex_mat(roof_tex, Vector2(width / 2.2, slope_len / 1.8), Color.WHITE, 0.88)

	# Front slope (+Z)
	add_box(parent,
		center + Vector3(0.0, peak_h * 0.5, half_d * 0.52),
		Vector3(width + 0.65, 0.22, slope_len),
		roof_mat, Vector3(angle_deg, 0.0, 0.0))
	# Back slope (-Z)
	add_box(parent,
		center + Vector3(0.0, peak_h * 0.5, -half_d * 0.52),
		Vector3(width + 0.65, 0.22, slope_len),
		roof_mat, Vector3(-angle_deg, 0.0, 0.0))
	# Ridge beam
	add_box(parent, center + Vector3(0.0, peak_h + 0.06, 0.0), Vector3(width + 0.78, 0.22, 0.24), trim_mat)

	# Triangular gable fill prism (rotated so peak aligns along X axis)
	var prism := PrismMesh.new()
	prism.size = Vector3(depth, peak_h, width - 0.12)
	prism.material = tex_mat("tex_plaster_timber", Vector2(2.0, 1.2), Color(0.95, 0.90, 0.84))
	var mi := MeshInstance3D.new()
	mi.mesh = prism
	mi.position = center + Vector3(0.0, peak_h * 0.5 - 0.04, 0.0)
	mi.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	parent.add_child(mi)


static func add_lantern_post(parent: Node3D, foot: Vector3, height: float = 2.75,
		light_energy: float = 2.1, light_range: float = 7.2, add_col: bool = true) -> OmniLight3D:
	var iron := flat_mat(Color(0.16, 0.15, 0.18), 0.52, 0.65)
	var stone := tex_mat("tex_stone_wall", Vector2(0.8, 0.8), Color(0.92, 0.88, 0.82))
	var glass := emissive_mat(Color(1.0, 0.86, 0.50), Color(1.0, 0.68, 0.22), 2.65)

	add_box(parent, foot + Vector3(0.0, 0.22, 0.0), Vector3(0.42, 0.44, 0.42), stone)
	add_cylinder(parent, foot + Vector3(0.0, height * 0.5 + 0.15, 0.0), 0.055, 0.08, height, iron, 8)
	add_box(parent, foot + Vector3(0.0, height + 0.22, 0.0), Vector3(0.36, 0.08, 0.36), iron)
	add_box(parent, foot + Vector3(0.0, height + 0.42, 0.0), Vector3(0.24, 0.34, 0.24), glass, Vector3.ZERO, false)
	add_box(parent, foot + Vector3(0.0, height + 0.62, 0.0), Vector3(0.40, 0.10, 0.40), iron)
	add_box(parent, foot + Vector3(0.0, height + 0.72, 0.0), Vector3(0.16, 0.12, 0.16), iron)

	if add_col:
		add_collider(parent, foot + Vector3(0.0, 1.0, 0.0), Vector3(0.48, 2.0, 0.48), "LanternCol")

	return add_omni(parent, foot + Vector3(0.0, height + 0.38, 0.0), Color(1.0, 0.72, 0.34), light_energy, light_range)


static func add_pixel_tree(parent: Node3D, foot: Vector3, scale_mul: float = 1.0,
		autumn: bool = false, add_col: bool = true) -> void:
	var bark := tex_mat("tex_dark_timber", Vector2(1.0, 2.2), Color(0.86, 0.76, 0.68))
	var trunk_h := 2.3 * scale_mul
	add_cylinder(parent, foot + Vector3(0.0, trunk_h * 0.5, 0.0), 0.16 * scale_mul, 0.28 * scale_mul, trunk_h, bark, 8)

	var leaf_tex := ResourceLoader.load(
		"res://assets/textures/%s.png" % ("tex_foliage_autumn" if autumn else "tex_foliage_green")
	) as Texture2D

	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.albedo_texture = leaf_tex
	leaf_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	leaf_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	leaf_mat.alpha_scissor_threshold = 0.45
	leaf_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	leaf_mat.roughness = 0.94
	leaf_mat.metallic_specular = 0.05

	# Layered crossed alpha-cutout pixel foliage cards for lush HD-2D tree volume
	var offsets := [
		Vector3(0.0, trunk_h + 0.55 * scale_mul, 0.0),
		Vector3(-0.62 * scale_mul, trunk_h + 0.15 * scale_mul, 0.25 * scale_mul),
		Vector3(0.65 * scale_mul, trunk_h + 0.20 * scale_mul, -0.18 * scale_mul),
		Vector3(0.05 * scale_mul, trunk_h + 1.08 * scale_mul, -0.10 * scale_mul),
		Vector3(-0.35 * scale_mul, trunk_h + 0.62 * scale_mul, -0.45 * scale_mul),
		Vector3(0.42 * scale_mul, trunk_h + 0.52 * scale_mul, 0.42 * scale_mul),
	]
	for i in offsets.size():
		var sz := (2.05 if i == 0 else 1.55) * scale_mul
		for rot_y in [0.0, 58.0, -58.0]:
			add_quad(parent, foot + offsets[i], Vector2(sz, sz), leaf_mat, true,
				Vector3(-10.0, rot_y + i * 17.0, 0.0), true)

	if add_col:
		add_collider(parent, foot + Vector3(0.0, 1.0, 0.0), Vector3(0.75 * scale_mul, 2.2, 0.75 * scale_mul), "TreeCol")


static func add_bush(parent: Node3D, foot: Vector3, scale_mul: float = 1.0, autumn: bool = false) -> void:
	var leaf_tex := ResourceLoader.load(
		"res://assets/textures/%s.png" % ("tex_foliage_autumn" if autumn else "tex_foliage_green")
	) as Texture2D
	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.albedo_texture = leaf_tex
	leaf_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	leaf_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	leaf_mat.alpha_scissor_threshold = 0.45
	leaf_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	leaf_mat.roughness = 0.94

	for rot_y in [0.0, 60.0, -60.0]:
		add_quad(parent, foot + Vector3(0.0, 0.48 * scale_mul, 0.0),
			Vector2(1.25 * scale_mul, 1.05 * scale_mul), leaf_mat, true, Vector3(-8.0, rot_y, 0.0), true)


static func add_barrel(parent: Node3D, foot: Vector3) -> void:
	var oak := tex_mat("tex_wood_planks", Vector2(1.0, 1.0), Color(0.82, 0.68, 0.56))
	var iron := flat_mat(Color(0.18, 0.17, 0.20), 0.5, 0.6)
	add_cylinder(parent, foot + Vector3(0.0, 0.44, 0.0), 0.28, 0.30, 0.88, oak, 10)
	add_cylinder(parent, foot + Vector3(0.0, 0.22, 0.0), 0.31, 0.31, 0.07, iron, 10)
	add_cylinder(parent, foot + Vector3(0.0, 0.68, 0.0), 0.305, 0.305, 0.07, iron, 10)
