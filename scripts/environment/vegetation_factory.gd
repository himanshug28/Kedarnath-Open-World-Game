extends RefCounted
## Builds procedural low-poly vegetation and rock meshes for MultiMesh
## scattering. Every mesh carries vertex colours (albedo) and COLOR.a as a
## wind-sway weight, so a single material can draw a whole MultiMesh.
## No external art assets are required.

const FOLIAGE_SHADER = preload("res://shaders/foliage.gdshader")
const ROCK_SHADER = preload("res://shaders/rock_moss.gdshader")


# --- Public builders ------------------------------------------------------------

static func make_pine_mesh(detail: bool) -> ArrayMesh:
	var st := _begin()
	var trunk := Color(0.23, 0.15, 0.09, 0.0)
	var trunk_top := Color(0.3, 0.2, 0.12, 0.0)
	_add_cylinder(st, Vector3.ZERO, 0.2, 0.13, 1.9, 5, trunk, trunk_top)
	var dark := Color(0.055, 0.13, 0.05, 1.0)
	var light := Color(0.11, 0.22, 0.09, 1.0)
	var segments := 7 if detail else 5
	_add_cone(st, Vector3(0, 1.1, 0), 1.55, 2.7, segments, dark, light)
	_add_cone(st, Vector3(0, 2.5, 0), 1.15, 2.3, segments, dark, light)
	_add_cone(st, Vector3(0, 3.8, 0), 0.78, 1.9, segments, dark, light)
	return st.commit()


static func make_deodar_mesh(detail: bool) -> ArrayMesh:
	var st := _begin()
	_add_cylinder(st, Vector3.ZERO, 0.24, 0.14, 2.4, 5, Color(0.26, 0.17, 0.1, 0.0), Color(0.32, 0.22, 0.13, 0.0))
	var dark := Color(0.06, 0.15, 0.07, 1.0)
	var light := Color(0.12, 0.26, 0.11, 1.0)
	var segments := 6 if detail else 4
	_add_cone(st, Vector3(0, 1.6, 0), 1.7, 2.2, segments, dark, light)
	_add_cone(st, Vector3(0, 3.0, 0), 1.35, 2.1, segments, dark, light)
	_add_cone(st, Vector3(0, 4.3, 0), 0.95, 2.0, segments, dark, light)
	_add_cone(st, Vector3(0, 5.4, 0), 0.58, 1.7, segments, dark, light)
	return st.commit()


static func make_shrub_mesh() -> ArrayMesh:
	var st := _begin()
	_add_blob(st, Vector3.ZERO, 0.7, Color(0.06, 0.18, 0.05, 1.0), Color(0.18, 0.36, 0.10, 1.0), 5, 2, 0.35, 1.0)
	_add_blob(st, Vector3(0.35, 0, 0.15), 0.5, Color(0.07, 0.2, 0.05, 1.0), Color(0.2, 0.4, 0.11, 1.0), 5, 2, 0.4, 2.0)
	_add_blob(st, Vector3(-0.3, 0, -0.12), 0.45, Color(0.05, 0.16, 0.04, 1.0), Color(0.15, 0.33, 0.08, 1.0), 5, 2, 0.4, 3.0)
	return st.commit()


static func make_grass_mesh() -> ArrayMesh:
	var st := _begin()
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var base_color := Color(0.13, 0.32, 0.06, 1.0)
	var tip_color := Color(0.42, 0.62, 0.18, 1.0)
	for i in 5:
		var angle := rng.randf() * TAU
		var offset := Vector2(cos(angle), sin(angle)) * rng.randf_range(0.0, 0.12)
		var height := rng.randf_range(0.22, 0.45)
		var width := rng.randf_range(0.028, 0.05)
		var lean := Vector2(rng.randf_range(-0.1, 0.1), rng.randf_range(-0.1, 0.1))
		_add_blade(st, Vector3(offset.x, 0, offset.y), width, height, lean, base_color, tip_color)
	return st.commit()


static func make_flower_mesh() -> ArrayMesh:
	var st := _begin()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var palette := [
		Color(0.95, 0.76, 0.25), Color(0.9, 0.42, 0.45),
		Color(0.86, 0.86, 0.95), Color(0.66, 0.46, 0.86),
	]
	var stem := Color(0.14, 0.3, 0.08)
	for i in 3:
		var base := Vector3(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.12, 0.12))
		var h := rng.randf_range(0.18, 0.34)
		var col: Color = palette[rng.randi() % palette.size()]
		_add_blade(st, base, 0.012, h, Vector2(rng.randf_range(-0.05, 0.05), 0), stem, stem)
		var top := base + Vector3(0, h, 0)
		var s := 0.045
		_add_quad(st, top + Vector3(-s, 0, 0), top + Vector3(s, 0, 0), top + Vector3(s, s * 1.2, 0), top + Vector3(-s, s * 1.2, 0), Vector3(0, 0.3, 1), col)
		_add_quad(st, top + Vector3(0, 0, -s), top + Vector3(0, 0, s), top + Vector3(0, s * 1.2, s), top + Vector3(0, s * 1.2, -s), Vector3(1, 0.3, 0), col)
	return st.commit()


static func make_rock_mesh() -> ArrayMesh:
	var st := _begin()
	_add_blob(st, Vector3.ZERO, 1.0, Color(0.22, 0.21, 0.2, 0.0), Color(0.4, 0.39, 0.36, 0.0), 7, 4, 0.5, 7.0, Vector3(1.0, 0.75, 1.0))
	return st.commit()


static func foliage_material(sway_strength: float, sway_speed := 1.2) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = FOLIAGE_SHADER
	material.set_shader_parameter("sway_strength", sway_strength)
	material.set_shader_parameter("sway_speed", sway_speed)
	return material


static func rock_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = ROCK_SHADER
	return material


# --- Mesh helpers ---------------------------------------------------------------

static func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func _vertex(st: SurfaceTool, v: Vector3, n: Vector3, c: Color) -> void:
	st.set_normal(n)
	st.set_color(c)
	st.add_vertex(v)


static func _add_cone(st: SurfaceTool, base: Vector3, radius: float, height: float, segments: int, bottom: Color, top: Color) -> void:
	var apex := base + Vector3(0, height, 0)
	for i in segments:
		var a0 := TAU * float(i) / segments
		var a1 := TAU * float(i + 1) / segments
		var p0 := base + Vector3(cos(a0) * radius, 0, sin(a0) * radius)
		var p1 := base + Vector3(cos(a1) * radius, 0, sin(a1) * radius)
		var mid := (a0 + a1) * 0.5
		var n := Vector3(cos(mid), radius / maxf(height, 0.001), sin(mid)).normalized()
		_vertex(st, p0, n, bottom)
		_vertex(st, apex, n, top)
		_vertex(st, p1, n, bottom)


static func _add_cylinder(st: SurfaceTool, base: Vector3, radius_bottom: float, radius_top: float, height: float, segments: int, bottom: Color, top: Color) -> void:
	for i in segments:
		var a0 := TAU * float(i) / segments
		var a1 := TAU * float(i + 1) / segments
		var b0 := base + Vector3(cos(a0) * radius_bottom, 0, sin(a0) * radius_bottom)
		var b1 := base + Vector3(cos(a1) * radius_bottom, 0, sin(a1) * radius_bottom)
		var t0 := base + Vector3(cos(a0) * radius_top, height, sin(a0) * radius_top)
		var t1 := base + Vector3(cos(a1) * radius_top, height, sin(a1) * radius_top)
		var n0 := Vector3(cos(a0), 0, sin(a0))
		var n1 := Vector3(cos(a1), 0, sin(a1))
		_vertex(st, b0, n0, bottom)
		_vertex(st, t0, n0, top)
		_vertex(st, b1, n1, bottom)
		_vertex(st, b1, n1, bottom)
		_vertex(st, t0, n0, top)
		_vertex(st, t1, n1, top)


static func _add_blob(st: SurfaceTool, center: Vector3, radius: float, color_low: Color, color_high: Color, segments: int, rings: int, noise_amount: float, seed_offset: float, squash := Vector3.ONE) -> void:
	for r in range(rings):
		var phi0 := PI * float(r) / rings - PI * 0.5
		var phi1 := PI * float(r + 1) / rings - PI * 0.5
		for s in range(segments):
			var th0 := TAU * float(s) / segments
			var th1 := TAU * float(s + 1) / segments
			var p00 := _blob_point(center, radius, phi0, th0, squash, noise_amount, seed_offset)
			var p01 := _blob_point(center, radius, phi0, th1, squash, noise_amount, seed_offset)
			var p10 := _blob_point(center, radius, phi1, th0, squash, noise_amount, seed_offset)
			var p11 := _blob_point(center, radius, phi1, th1, squash, noise_amount, seed_offset)
			var c0 := color_low.lerp(color_high, clampf(sin(phi0) * 0.5 + 0.5, 0.0, 1.0))
			var c1 := color_low.lerp(color_high, clampf(sin(phi1) * 0.5 + 0.5, 0.0, 1.0))
			_vertex(st, p00, (p00 - center).normalized(), c0)
			_vertex(st, p10, (p10 - center).normalized(), c1)
			_vertex(st, p01, (p01 - center).normalized(), c0)
			_vertex(st, p01, (p01 - center).normalized(), c0)
			_vertex(st, p10, (p10 - center).normalized(), c1)
			_vertex(st, p11, (p11 - center).normalized(), c1)


static func _blob_point(center: Vector3, radius: float, phi: float, theta: float, squash: Vector3, noise_amount: float, seed_offset: float) -> Vector3:
	var dir := Vector3(cos(phi) * cos(theta), sin(phi), cos(phi) * sin(theta))
	var h := sin(theta * 12.9898 + phi * 78.233 + seed_offset) * 43758.5453
	h = h - floor(h)
	var r := radius * (1.0 + (h - 0.5) * noise_amount)
	return center + dir * r * squash


static func _add_blade(st: SurfaceTool, base: Vector3, width: float, height: float, lean: Vector2, color_base: Color, color_tip: Color) -> void:
	var right := Vector3(width * 0.5, 0, 0)
	var mid := base + Vector3(lean.x * 0.3, height * 0.55, lean.y * 0.3)
	var tip := base + Vector3(lean.x, height, lean.y)
	var mid_color := color_base.lerp(color_tip, 0.5)
	var n := Vector3(0, 1, 0)
	_vertex(st, base - right, n, color_base)
	_vertex(st, mid, n, mid_color)
	_vertex(st, base + right, n, color_base)
	_vertex(st, base + right, n, color_base)
	_vertex(st, mid, n, mid_color)
	_vertex(st, tip, n, color_tip)


static func _add_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, color: Color) -> void:
	_vertex(st, a, n, color)
	_vertex(st, b, n, color)
	_vertex(st, c, n, color)
	_vertex(st, a, n, color)
	_vertex(st, c, n, color)
	_vertex(st, d, n, color)
