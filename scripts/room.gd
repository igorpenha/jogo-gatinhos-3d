extends Node3D
## Sala da casa em 3D cartoon (estilo casinha de boneca: sem parede da frente
## nem teto, para a camera enxergar bem). Tudo construido por codigo, com
## texturas procedurais geradas em runtime (madeira, tecido, parede, cortina).
## Layout, posicoes de gameplay e colisoes sao os mesmos do prototipo.

var yarn_areas: Array[Area3D] = []
var yarn_meshes: Array[Node3D] = []
var spawns: Array[Vector3] = []
var aquarium_pos := Vector3(2.9, 0.9, -3.55)
var _time := 0.0
var _bubbles: CPUParticles3D
var _tv_mat: StandardMaterial3D
var _bulb_mat: StandardMaterial3D
var _water_top: MeshInstance3D
var _water_top_y := 0.0
var _clock_hand: Node3D
var _plant_top: Node3D
var _curtains: Array[Node3D] = []
var _fire_light: OmniLight3D
var _fire_flames: Array[Node3D] = []
var _caustics_mat: StandardMaterial3D
var _sheer: Node3D
var _tv_light: OmniLight3D
var _parrot: Node3D
var rex_node: Node3D
var parrot_node: Node3D
var flap_node: Node3D
var toy_mouse: Node3D
var toy_ball: Node3D
var arch_blocker: CollisionShape3D
var _rex_tail: Node3D
var _rex_ears: Array[Node3D] = []
var _parrot_crest: Node3D
var _parrot_tail: Node3D
var _butterflies: Array = []

const WOOD := Color(0.62, 0.42, 0.26)
const WOOD_DARK := Color(0.43, 0.28, 0.18)
const WALL := Color(0.97, 0.89, 0.76)
const WAINSCOT := Color(0.58, 0.70, 0.58)
const TEAL := Color(0.10, 0.56, 0.53)
const TEAL_LIGHT := Color(0.20, 0.66, 0.60)
const CORAL := Color(0.96, 0.43, 0.35)
const MUSTARD := Color(0.96, 0.73, 0.26)
const CREAM := Color(0.99, 0.95, 0.87)
const INK := Color(0.23, 0.19, 0.17)

var _tex: Dictionary = {}
var _mats: Dictionary = {}

# ------------------------------------------------------------------ materiais
static func mat(color: Color, roughness := 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic_specular = 0.35
	return m

func _mat(color: Color, roughness := 0.85, tex_name := "",
		uv_scale := Vector3.ONE) -> StandardMaterial3D:
	var key := "%s|%.2f|%s|%s" % [color.to_html(), roughness, tex_name, uv_scale]
	if _mats.has(key):
		return _mats[key]
	var m := mat(color, roughness)
	if tex_name != "":
		m.albedo_texture = _texture(tex_name)
		m.uv1_scale = uv_scale
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		# Mapa de relevo companheiro (wood_n, brick_n...) quando existe
		var normal_path := "res://assets/textures/" + tex_name + "_n.png"
		if ResourceLoader.exists(normal_path):
			m.normal_enabled = true
			m.normal_texture = _texture(tex_name + "_n")
			m.normal_scale = 0.7
	_mats[key] = m
	return m

func _fabric(color: Color, uv := 3.0) -> StandardMaterial3D:
	return _mat(color, 0.96, "weave", Vector3(uv, uv, 1))

func _wood(tint := Color.WHITE, uv := 1.0, roughness := 0.62) -> StandardMaterial3D:
	return _mat(tint, roughness, "wood", Vector3(uv, uv, 1))

func _emissive(color: Color, energy := 1.0, tex_name := "") -> StandardMaterial3D:
	var m := mat(color, 0.6)
	if tex_name != "":
		m.albedo_texture = _texture(tex_name)
		m.emission_texture = _texture(tex_name)
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m

# ------------------------------------------------------- texturas procedurais
func _hash2(x: int, y: int) -> float:
	var n := sin(float(x) * 127.1 + float(y) * 311.7) * 43758.5453
	return n - floorf(n)


func _noise_img(w: int, h: int, freq: float, seed_value: int) -> Image:
	# Ruido gerado em C++ (rapido) e sem emenda, para texturas que repetem.
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = freq
	noise.fractal_octaves = 4
	noise.seed = seed_value
	return noise.get_seamless_image(w, h)

func _texture(name: String) -> Texture2D:
	if _tex.has(name):
		return _tex[name]
	# Texturas geradas pelo projeto (tools/make_textures.py) tem prioridade
	var png_path := "res://assets/textures/" + name + ".png"
	if ResourceLoader.exists(png_path):
		var loaded: Texture2D = load(png_path)
		_tex[name] = loaded
		return loaded
	var img: Image
	match name:
		"wood":
			img = _tex_wood()
		"wall":
			img = _tex_wall()
		"weave":
			img = _tex_weave()
		"curtain":
			img = _tex_curtain()
		"cardboard":
			img = _tex_cardboard()
		"sisal":
			img = _tex_sisal()
		"sky":
			img = _tex_sky()
		"tv":
			img = _tex_tv()
		_:
			img = Image.create(4, 4, false, Image.FORMAT_RGB8)
			img.fill(Color.WHITE)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_tex[name] = tex
	return tex

func _tex_wood() -> Image:
	# Tabuas horizontais com veios, nos e juntas desencontradas.
	var w := 512
	var h := 512
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	var dark := Color(0.57, 0.39, 0.23)
	var light := Color(0.79, 0.57, 0.35)
	var planks := 8
	var ph := float(h) / float(planks)
	var streak_img := _noise_img(128, h, 0.02, 3)
	streak_img.resize(w, h)
	var grain_img := _noise_img(256, 256, 0.03, 5)
	grain_img.resize(w, h)
	for y in range(h):
		var plank := int(float(y) / ph)
		var py := fmod(float(y), ph)
		var plank_tone := 0.86 + _hash2(plank, 7) * 0.26
		var joint_x := _hash2(plank, 13) * float(w)
		var knot_x := _hash2(plank, 29) * float(w)
		var knot_y := ph * (0.3 + _hash2(plank, 31) * 0.4)
		for x in range(w):
			var gn := grain_img.get_pixel(x, y).r
			var grain := 0.5 + 0.5 * sin((float(y) + gn * 5.0) * 2.1 + gn * 3.0)
			var streak := streak_img.get_pixel(x, y).r
			var t := clampf(grain * 0.18 + streak * 0.82, 0.0, 1.0)
			var c := dark.lerp(light, t) * plank_tone
			var kd := Vector2(float(x) - knot_x, py - knot_y).length()
			if kd < 10.0:
				c = c.lerp(Color(0.42, 0.27, 0.15), (1.0 - kd / 10.0) * 0.38)
			if py < 2.0 or py > ph - 2.0:
				c = c.lerp(Color(0.40, 0.26, 0.15), 0.58)
			var jd := absf(fmod(float(x) - joint_x + float(w), float(w)))
			if jd < 2.0 or jd > float(w) - 2.0:
				c = c.lerp(Color(0.40, 0.26, 0.15), 0.52)
			img.set_pixel(x, y, c)
	return img

func _tex_wall() -> Image:
	# Papel de parede discreto: listras verticais suaves + pontinhos.
	var s := 256
	var img := Image.create(s, s, false, Image.FORMAT_RGB8)
	var base := Color(0.97, 0.90, 0.78)
	var noise_img := _noise_img(s, s, 0.04, 9)
	for y in range(s):
		for x in range(s):
			var stripe := 0.5 + 0.5 * sin(float(x) / float(s) * TAU * 8.0)
			var c := base.lerp(Color(0.94, 0.84, 0.68), stripe * 0.35)
			var gx := (x + (32 if (y / 32) % 2 == 0 else 0)) % 64
			var gy := y % 64
			if Vector2(gx - 32, gy - 32).length() < 3.2:
				c = c.lerp(Color(0.90, 0.72, 0.52), 0.5)
			c *= 0.985 + noise_img.get_pixel(x, y).r * 0.03
			img.set_pixel(x, y, c)
	return img

func _tex_weave() -> Image:
	# Trama de tecido em cinza claro (tintada pela cor do material).
	var s := 128
	var img := Image.create(s, s, false, Image.FORMAT_RGB8)
	for y in range(s):
		for x in range(s):
			var weave := 0.5 + 0.5 * sin(float(x) * PI * 0.5) * sin(float(y) * PI * 0.5)
			var v := 0.90 + weave * 0.08 + (_hash2(x, y) - 0.5) * 0.035
			img.set_pixel(x, y, Color(v, v, v))
	return img

func _tex_curtain() -> Image:
	var w := 256
	var h := 256
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	var noise_img := _noise_img(w, h, 0.05, 14)
	for y in range(h):
		for x in range(w):
			var stripe := int(float(x) / 32.0) % 2
			var c := Color(0.97, 0.46, 0.38) if stripe == 0 else Color(0.99, 0.62, 0.48)
			var gx := x % 64
			var gy := (y + (32 if (x / 64) % 2 == 0 else 0)) % 64
			if Vector2(gx - 32, gy - 32).length() < 5.0:
				c = c.lerp(CREAM, 0.75)
			c *= 0.96 + noise_img.get_pixel(x, y).r * 0.07
			img.set_pixel(x, y, c)
	return img

func _tex_cardboard() -> Image:
	var s := 256
	var img := Image.create(s, s, false, Image.FORMAT_RGB8)
	var noise_img := _noise_img(s, s, 0.06, 21)
	for y in range(s):
		for x in range(s):
			var c := Color(0.80, 0.64, 0.44)
			c *= 0.94 + noise_img.get_pixel(x, y).r * 0.11
			if y % 6 == 0:
				c *= 0.97
			img.set_pixel(x, y, c)
	return img

func _tex_sisal() -> Image:
	var s := 128
	var img := Image.create(s, s, false, Image.FORMAT_RGB8)
	for y in range(s):
		for x in range(s):
			var band := 0.5 + 0.5 * sin(float(y) * PI * 0.45 + sin(float(x) * 0.4) * 0.6)
			var c := Color(0.76, 0.62, 0.44).lerp(Color(0.62, 0.48, 0.33), band)
			c *= 0.95 + _hash2(x, y) * 0.09
			img.set_pixel(x, y, c)
	return img

func _tex_sky() -> Image:
	# Paisagem cartoon la fora: ceu em degrade, colinas e arvores.
	var w := 512
	var h := 256
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	for y in range(h):
		var v := float(y) / float(h)
		for x in range(w):
			var u := float(x) / float(w)
			var c := Color(0.45, 0.76, 0.97).lerp(Color(0.82, 0.93, 0.99),
					clampf(v * 1.5, 0.0, 1.0))
			var sun_d := Vector2(u - 0.78, (v - 0.22) * 1.6).length()
			c = c.lerp(Color(1.0, 0.92, 0.62), clampf(1.0 - sun_d * 3.2, 0.0, 1.0) * 0.8)
			var hill1 := 0.78 + sin(u * 9.0) * 0.035
			var hill2 := 0.88 + sin(u * 13.0 + 2.0) * 0.03
			if v > hill2:
				c = Color(0.42, 0.72, 0.38)
			elif v > hill1:
				c = Color(0.58, 0.82, 0.45)
			img.set_pixel(x, y, c)
	return img

func _tex_tv() -> Image:
	# Desenho na TV: casinha, sol e colinas.
	var w := 320
	var h := 180
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	for y in range(h):
		var v := float(y) / float(h)
		for x in range(w):
			var u := float(x) / float(w)
			var c := Color(0.38, 0.70, 0.95).lerp(Color(0.75, 0.90, 0.99), v)
			if Vector2(u - 0.82, (v - 0.24) * 1.7).length() < 0.10:
				c = Color(1.0, 0.85, 0.35)
			if v > 0.72 + sin(u * 10.0) * 0.03:
				c = Color(0.45, 0.78, 0.42)
			if u > 0.36 and u < 0.60 and v > 0.48 and v < 0.78:
				c = Color(0.99, 0.92, 0.80)
			if v > 0.34 and v < 0.50 and absf(u - 0.48) < (v - 0.34) * 1.05:
				c = CORAL
			if u > 0.45 and u < 0.51 and v > 0.60 and v < 0.78:
				c = WOOD_DARK
			if Vector2(u - 0.20, (v - 0.52) * 1.7).length() < 0.11:
				c = Color(0.30, 0.66, 0.36)
			if u > 0.19 and u < 0.21 and v > 0.60 and v < 0.80:
				c = WOOD_DARK
			img.set_pixel(x, y, c)
	return img

# ---------------------------------------------------------------- primitivas
func _collide_box(parent: Node3D, pos: Vector3, size: Vector3,
		rot := Vector3.ZERO) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	shape.shape = box_shape
	body.add_child(shape)
	body.position = pos
	body.rotation = rot
	parent.add_child(body)

func _collide_cyl(parent: Node3D, pos: Vector3, radius: float,
		height: float) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = height
	shape.shape = cyl
	body.add_child(shape)
	body.position = pos
	parent.add_child(body)

func _mesh(parent: Node3D, mesh: Mesh, material: Material, pos: Vector3,
		rot := Vector3.ZERO, scale_v := Vector3.ONE,
		shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.rotation = rot
	mi.scale = scale_v
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _box(parent: Node3D, pos: Vector3, size: Vector3, material: Material,
		collide := false, rot := Vector3.ZERO, shadow := true) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := _mesh(parent, mesh, material, pos, rot, Vector3.ONE, shadow)
	if collide:
		_collide_box(parent, pos, size, rot)
	return mi

func _sphere(parent: Node3D, pos: Vector3, radius: float, material: Material,
		scale_v := Vector3.ONE, rot := Vector3.ZERO,
		shadow := true) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 32
	mesh.rings = 20
	return _mesh(parent, mesh, material, pos, rot, scale_v, shadow)

func _pillow(parent: Node3D, pos: Vector3, size: Vector3, material: Material,
		rot := Vector3.ZERO, shadow := true) -> MeshInstance3D:
	# Almofada fofa: esfera achatada de alta segmentacao.
	return _sphere(parent, pos, 0.5, material, size, rot, shadow)

func _cyl(parent: Node3D, pos: Vector3, r_top: float, r_bottom: float,
		height: float, material: Material, collide := false,
		rot := Vector3.ZERO, shadow := true,
		scale_v := Vector3.ONE) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = r_top
	mesh.bottom_radius = r_bottom
	mesh.height = height
	mesh.radial_segments = 36
	mesh.rings = 2
	var mi := _mesh(parent, mesh, material, pos, rot, scale_v, shadow)
	if collide:
		_collide_cyl(parent, pos, maxf(r_top, r_bottom), height)
	return mi

func _capsule(parent: Node3D, pos: Vector3, radius: float, height: float,
		material: Material, rot := Vector3.ZERO,
		scale_v := Vector3.ONE) -> MeshInstance3D:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 28
	mesh.rings = 12
	return _mesh(parent, mesh, material, pos, rot, scale_v)

func _torus(parent: Node3D, pos: Vector3, inner: float, outer: float,
		material: Material, rot := Vector3.ZERO, scale_v := Vector3.ONE,
		shadow := false) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	mesh.rings = 48
	mesh.ring_segments = 16
	# TorusMesh nasce deitado (plano XZ); os chamadores assumem anel de
	# frente (plano XY). Pre-rotacao X 90 corrige todos de uma vez:
	# rot ZERO = anel em pe, rot X 90 = anel deitado (aro de vaso etc).
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.transform = Transform3D(
			Basis.from_euler(rot) * Basis.from_scale(scale_v)
			* Basis(Vector3.RIGHT, PI * 0.5), pos)
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _quad(parent: Node3D, pos: Vector3, size: Vector2, material: Material,
		rot := Vector3.ZERO) -> MeshInstance3D:
	var mesh := QuadMesh.new()
	mesh.size = size
	return _mesh(parent, mesh, material, pos, rot, Vector3.ONE, false)

func build(shadows_enabled: bool) -> void:
	_build_environment(shadows_enabled)
	_build_floor_and_walls()
	_build_window()
	_build_sofa()
	_build_table_and_tv()
	_build_bookshelf()
	_build_aquarium()
	_build_cat_tree()
	_build_decor()
	_build_v6_interior()
	_build_v6_exterior()
	_build_yarn_balls()
	spawns = [Vector3(-0.8, 0.1, 1.2), Vector3(0.1, 0.1, 1.5), Vector3(0.9, 0.1, 1.2)]

# ------------------------------------------------------------------ ambiente
func _build_environment(shadows_enabled: bool) -> void:
	var env := WorldEnvironment.new()
	var environment := Environment.new()
	# Ceu quente de fim de tarde (aparece alem das paredes da casinha).
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.14, 0.42, 0.90)
	sky_mat.sky_horizon_color = Color(1.0, 0.76, 0.50)
	sky_mat.sky_curve = 0.07
	sky_mat.sky_energy_multiplier = 1.15
	sky_mat.ground_bottom_color = Color(0.42, 0.55, 0.30)
	sky_mat.ground_curve = 0.18
	sky_mat.ground_horizon_color = Color(0.98, 0.74, 0.50)
	sky_mat.sun_angle_max = 11.0
	sky_mat.sun_curve = 0.045
	sky.sky_material = sky_mat
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.background_energy_multiplier = 1.0
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.94, 0.88, 0.80)
	environment.ambient_light_energy = 0.28
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	# Pos-processamento: AgX (filme, sem estourar), glow discreto, SSAO+SSIL
	# leves para assentar os moveis no chao, cor quente e saturada.
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	environment.tonemap_exposure = 1.03
	environment.tonemap_white = 1.0
	environment.glow_enabled = true
	environment.glow_intensity = 0.22
	environment.glow_strength = 0.65
	environment.glow_bloom = 0.015
	environment.glow_hdr_threshold = 1.15
	environment.ssao_enabled = true
	environment.ssao_radius = 0.75
	environment.ssao_intensity = 1.35
	environment.ssao_power = 1.65
	environment.ssao_detail = 0.6
	environment.ssil_enabled = true
	environment.ssil_radius = 3.2
	environment.ssil_intensity = 0.65
	environment.adjustment_enabled = true
	environment.adjustment_brightness = 1.0
	environment.adjustment_contrast = 1.13
	environment.adjustment_saturation = 1.24
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.98, 0.82, 0.62)
	environment.fog_density = 0.0011
	environment.fog_sky_affect = 0.06
	# Neblina volumetrica bem leve: so da profundidade ao quintal/feixe da
	# janela, sem lavar o interior (densidade baixa de proposito).
	environment.volumetric_fog_enabled = true
	environment.volumetric_fog_density = 0.0016
	environment.volumetric_fog_albedo = Color(1.0, 0.86, 0.66)
	environment.volumetric_fog_emission = Color(0.0, 0.0, 0.0)
	environment.volumetric_fog_length = 40.0
	environment.volumetric_fog_sky_affect = 0.25
	env.environment = environment
	add_child(env)
	# Reflexos locais (piso encerado, vidro do aquario, TV)
	var probe := ReflectionProbe.new()
	probe.position = Vector3(0, 1.8, 0)
	probe.size = Vector3(13, 4.2, 10)
	probe.intensity = 0.55
	probe.max_distance = 18.0
	add_child(probe)

	# Sol quente entrando pela janela (canto direito do fundo).
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.81, 0.57)
	sun.light_energy = 2.2
	sun.light_angular_distance = 0.7
	sun.shadow_enabled = shadows_enabled
	sun.shadow_blur = 1.3
	sun.shadow_opacity = 0.88
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 0.06
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 28.0
	sun.directional_shadow_split_1 = 0.12
	sun.directional_shadow_split_2 = 0.35
	sun.directional_shadow_split_3 = 0.65
	add_child(sun)
	sun.position = Vector3(6.5, 7.5, -10.0)
	sun.look_at(Vector3(-2.0, 0.0, 2.0), Vector3.UP)

	# Abajur de pe: luz pontual quente, sem sombra (performance).
	var lamp_light := OmniLight3D.new()
	lamp_light.position = Vector3(-5.2, 1.85, 3.4)
	lamp_light.light_color = Color(1.0, 0.78, 0.52)
	lamp_light.light_energy = 0.95
	lamp_light.omni_range = 6.0
	lamp_light.omni_attenuation = 1.15
	add_child(lamp_light)

	# Preenchimento suave do lado da camera, para os gatos nao ficarem
	# em contraluz total.
	var fill := OmniLight3D.new()
	fill.position = Vector3(0.5, 3.4, 5.2)
	fill.light_color = Color(0.88, 0.93, 1.0)
	fill.light_energy = 0.30
	fill.omni_range = 11.0
	fill.omni_attenuation = 0.9
	add_child(fill)

	# Brilho azulado do aquario.
	var aqua_light := OmniLight3D.new()
	aqua_light.position = Vector3(2.9, 1.55, -3.1)
	aqua_light.light_color = Color(0.55, 0.80, 0.98)
	aqua_light.light_energy = 0.52
	aqua_light.omni_range = 3.2
	aqua_light.omni_attenuation = 1.2
	add_child(aqua_light)

	# Pontos baratos (sem sombra) onde vendem vida: patamar/quarto e
	# lanternas do quintal (postes construidos no exterior).
	for data in [[Vector3(8.45, 3.75, 0.35), Color(1.0, 0.80, 0.54), 0.55, 5.0],
			[Vector3(7.9, 1.25, -8.25), Color(1.0, 0.76, 0.46), 0.60, 5.5],
			[Vector3(-7.9, 1.25, -8.25), Color(1.0, 0.76, 0.46), 0.50, 5.0]]:
		var point := OmniLight3D.new()
		point.position = data[0]
		point.light_color = data[1]
		point.light_energy = data[2]
		point.omni_range = data[3]
		point.omni_attenuation = 1.25
		add_child(point)

# ------------------------------------------------------------ chao e paredes
func _build_floor_and_walls() -> void:
	# Chao unico com textura de tabuas (colisor identico ao prototipo).
	var floor_mat := _mat(Color(0.98, 0.94, 0.90), 0.74, "wood", Vector3(7.0, 5.4, 1))
	floor_mat.clearcoat_enabled = true
	floor_mat.clearcoat = 0.04
	floor_mat.clearcoat_roughness = 0.32
	_box(self, Vector3(0, -0.05, 0), Vector3(12.4, 0.1, 9.4), floor_mat)
	_collide_box(self, Vector3(0, -0.05, 0), Vector3(12.4, 0.1, 9.4))
	# Borda da "casinha" (saia de madeira em volta do piso).
	_box(self, Vector3(0, -0.16, 4.72), Vector3(12.55, 0.24, 0.14),
			_wood(Color(0.72, 0.58, 0.48)), false, Vector3.ZERO, false)
	_box(self, Vector3(-6.24, -0.16, 0), Vector3(0.14, 0.24, 9.55),
			_wood(Color(0.72, 0.58, 0.48)), false, Vector3.ZERO, false)
	_box(self, Vector3(6.24, -0.16, 0), Vector3(0.14, 0.24, 9.55),
			_wood(Color(0.72, 0.58, 0.48)), false, Vector3.ZERO, false)

	var wall_mat := _mat(Color.WHITE, 0.94, "wall", Vector3(5, 1.6, 1))
	var wall_side := _mat(Color(0.96, 0.92, 0.88), 0.94, "wall", Vector3(4, 1.6, 1))
	# Parede do fundo (abertura da janela x 1.4..4.4, y 1.15..2.75)
	_box(self, Vector3(-2.3, 1.7, -4.6), Vector3(7.4, 3.4, 0.2), wall_mat, true)
	_box(self, Vector3(5.2, 1.7, -4.6), Vector3(1.6, 3.4, 0.2), wall_mat, true)
	_box(self, Vector3(2.9, 0.575, -4.6), Vector3(3.0, 1.15, 0.2), wall_mat, true)
	_box(self, Vector3(2.9, 3.075, -4.6), Vector3(3.0, 0.65, 0.2), wall_mat, true)
	# Parede esquerda com buraco da portinha dos gatos (z 2.25..2.95, y 0..0.62)
	_box(self, Vector3(-6.1, 1.7, -1.225), Vector3(0.2, 3.4, 6.95), wall_side, true)
	_box(self, Vector3(-6.1, 1.7, 3.825), Vector3(0.2, 3.4, 1.75), wall_side, true)
	_box(self, Vector3(-6.1, 2.01, 2.6), Vector3(0.2, 2.78, 0.7), wall_side, true)
	# Parede direita com abertura em arco para o hall/escada (z 1.05..2.25)
	_box(self, Vector3(6.1, 1.7, -1.825), Vector3(0.2, 3.4, 5.75), wall_side, true)
	_box(self, Vector3(6.1, 1.7, 3.475), Vector3(0.2, 3.4, 2.45), wall_side, true)
	_box(self, Vector3(6.1, 2.85, 1.65), Vector3(0.2, 1.1, 1.2), wall_side, true)
	# Parede da frente invisivel (so colisor, estilo casinha de boneca)
	_collide_box(self, Vector3(0, 1.7, 4.6), Vector3(12.4, 3.4, 0.2))
	# Teto invisivel da sala: camera nao espia por cima da parede sul.
	_collide_box(self, Vector3(0, 3.45, 0), Vector3(12.4, 0.15, 9.4))

	# Lambril (wainscoting) verde-salvia + faixa de arremate + rodape.
	var wains := _fabric(WAINSCOT, 2.0)
	var trim := _mat(CREAM, 0.7)
	_box(self, Vector3(0, 0.46, -4.485), Vector3(12.0, 0.92, 0.04), wains,
			false, Vector3.ZERO, false)
	_box(self, Vector3(-5.985, 0.46, 0), Vector3(0.04, 0.92, 9.2), wains,
			false, Vector3.ZERO, false)
	_box(self, Vector3(5.985, 0.46, -1.75), Vector3(0.04, 0.92, 5.7), wains,
			false, Vector3.ZERO, false)
	_box(self, Vector3(5.985, 0.46, 3.4), Vector3(0.04, 0.92, 2.4), wains,
			false, Vector3.ZERO, false)
	_box(self, Vector3(0, 0.95, -4.47), Vector3(12.0, 0.07, 0.07), trim,
			false, Vector3.ZERO, false)
	_box(self, Vector3(-5.97, 0.95, 0), Vector3(0.07, 0.07, 9.2), trim,
			false, Vector3.ZERO, false)
	_box(self, Vector3(5.97, 0.95, -1.75), Vector3(0.07, 0.07, 5.7), trim,
			false, Vector3.ZERO, false)
	_box(self, Vector3(5.97, 0.95, 3.4), Vector3(0.07, 0.07, 2.4), trim,
			false, Vector3.ZERO, false)
	# Painelzinhos do lambril na parede do fundo
	for i in range(7):
		var px := -5.1 + i * 1.7
		if px > 1.0 and px < 4.8:
			continue
		_box(self, Vector3(px, 0.46, -4.46), Vector3(1.35, 0.66, 0.025),
				_fabric(WAINSCOT.darkened(0.10), 2.0), false, Vector3.ZERO, false)
		_box(self, Vector3(px, 0.46, -4.44), Vector3(1.18, 0.50, 0.025),
				_fabric(WAINSCOT.lightened(0.07), 2.0), false, Vector3.ZERO, false)
	# Rodapes e sanca
	_box(self, Vector3(0, 0.09, -4.46), Vector3(12.0, 0.18, 0.06), trim,
			false, Vector3.ZERO, false)
	_box(self, Vector3(-5.96, 0.09, 0), Vector3(0.06, 0.18, 9.2), trim,
			false, Vector3.ZERO, false)
	_box(self, Vector3(5.96, 0.09, -1.75), Vector3(0.06, 0.18, 5.7), trim,
			false, Vector3.ZERO, false)
	_box(self, Vector3(5.96, 0.09, 3.4), Vector3(0.06, 0.18, 2.4), trim,
			false, Vector3.ZERO, false)
	_box(self, Vector3(0, 3.32, -4.46), Vector3(12.0, 0.16, 0.08), trim,
			false, Vector3.ZERO, false)
	_box(self, Vector3(-5.96, 3.32, 0), Vector3(0.08, 0.16, 9.2), trim,
			false, Vector3.ZERO, false)
	_box(self, Vector3(5.96, 3.32, 0), Vector3(0.08, 0.16, 9.2), trim,
			false, Vector3.ZERO, false)
	_box(self, Vector3(0, 2.98, -4.47), Vector3(12.0, 0.06, 0.05),
			_mat(TEAL, 0.7), false, Vector3.ZERO, false)

	# Tapete redondo com aneis, pontinhos e franja.
	var rug := Node3D.new()
	rug.position = Vector3(-0.4, 0, 0.2)
	add_child(rug)
	_cyl(rug, Vector3(0, 0.021, 0), 2.05, 2.05, 0.042, _fabric(CORAL.darkened(0.05), 5),
			false, Vector3.ZERO, false)
	_cyl(rug, Vector3(0, 0.030, 0), 1.78, 1.78, 0.042, _fabric(CREAM, 5),
			false, Vector3.ZERO, false)
	_cyl(rug, Vector3(0, 0.039, 0), 1.42, 1.42, 0.042, _fabric(MUSTARD.lightened(0.18), 5),
			false, Vector3.ZERO, false)
	_cyl(rug, Vector3(0, 0.048, 0), 1.08, 1.08, 0.042, _fabric(TEAL_LIGHT, 5),
			false, Vector3.ZERO, false)
	_cyl(rug, Vector3(0, 0.057, 0), 0.62, 0.62, 0.042, _fabric(CREAM, 4),
			false, Vector3.ZERO, false)
	_cyl(rug, Vector3(0, 0.066, 0), 0.46, 0.46, 0.042, _fabric(CORAL.lightened(0.15), 4),
			false, Vector3.ZERO, false)
	_sphere(rug, Vector3(0, 0.062, 0), 0.20, _fabric(CORAL, 3),
			Vector3(1, 0.22, 1), Vector3.ZERO, false)
	for i in range(18):
		var a := i * TAU / 18.0
		_sphere(rug, Vector3(cos(a) * 1.60, 0.056, sin(a) * 1.60), 0.075,
				_fabric(CORAL, 2), Vector3(1, 0.3, 1), Vector3.ZERO, false)
	for i in range(40):
		var a := i * TAU / 40.0
		_box(rug, Vector3(cos(a) * 2.10, 0.018, sin(a) * 2.10),
				Vector3(0.10, 0.016, 0.028), _fabric(CREAM.darkened(0.16), 2),
				false, Vector3(0, -a, 0), false)

# -------------------------------------------------------------------- janela
func _build_window() -> void:
	var frame := _mat(CREAM, 0.55)
	# Moldura grossa + caixilhos
	_box(self, Vector3(2.9, 2.80, -4.56), Vector3(3.28, 0.14, 0.30), frame, false)
	_box(self, Vector3(2.9, 1.12, -4.52), Vector3(3.35, 0.10, 0.46), frame, true)
	_box(self, Vector3(1.34, 1.95, -4.56), Vector3(0.14, 1.78, 0.30), frame, false)
	_box(self, Vector3(4.46, 1.95, -4.56), Vector3(0.14, 1.78, 0.30), frame, false)
	_box(self, Vector3(2.9, 1.95, -4.60), Vector3(0.08, 1.62, 0.14), frame, false)
	_box(self, Vector3(2.9, 1.95, -4.60), Vector3(3.02, 0.08, 0.14), frame, false)
	for sx in [-1.0, 1.0]:
		_box(self, Vector3(2.9 + sx * 0.76, 1.95, -4.62), Vector3(0.045, 1.62, 0.08),
				frame, false, Vector3.ZERO, false)
	# Vidro bem leve (quase invisivel, so brilho)
	var glass_mat := StandardMaterial3D.new()
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.albedo_color = Color(0.85, 0.95, 1.0, 0.10)
	glass_mat.roughness = 0.05
	glass_mat.metallic = 0.1
	glass_mat.metallic_specular = 1.0
	glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_quad(self, Vector3(2.9, 1.95, -4.64), Vector2(3.0, 1.6), glass_mat)

	# Cortinas com dobras (capsulas verticais alternadas) + varao
	var curtain_mat := _mat(Color.WHITE, 0.95, "curtain", Vector3(1.6, 1.6, 1))
	var curtain_dark := _mat(Color(0.82, 0.74, 0.74), 0.95, "curtain", Vector3(1.6, 1.6, 1))
	for side in [-1.0, 1.0]:
		var curtain := Node3D.new()
		curtain.position = Vector3(2.9 + side * 1.66, 2.92, -4.34)
		add_child(curtain)
		_curtains.append(curtain)
		for i in range(5):
			var fx := (float(i) - 2.0) * 0.105
			var fold_mat := curtain_mat if i % 2 == 0 else curtain_dark
			_capsule(curtain, Vector3(fx, -0.98, sin(float(i) * 1.6) * 0.045),
					0.085, 1.92, fold_mat, Vector3(0, 0, side * 0.035),
					Vector3(1, 1, 0.72))
		# Amarradinho dourado + babado de cima
		_torus(curtain, Vector3(0, -1.42, 0.02), 0.20, 0.27, _fabric(MUSTARD, 2),
				Vector3(deg_to_rad(90), 0, 0), Vector3(1.25, 1, 0.8))
		_pillow(curtain, Vector3(0, -0.10, 0.03), Vector3(0.62, 0.30, 0.24), curtain_mat)
	_cyl(self, Vector3(2.9, 2.98, -4.34), 0.032, 0.032, 4.0, _wood(Color(0.8, 0.7, 0.62)),
			false, Vector3(0, 0, deg_to_rad(90)))
	for side in [-1.0, 1.0]:
		_sphere(self, Vector3(2.9 + side * 2.02, 2.98, -4.34), 0.075,
				_mat(MUSTARD, 0.35), Vector3.ONE, Vector3.ZERO, false)
	# Vasinho de ervas no parapeito
	_cyl(self, Vector3(1.72, 1.26, -4.50), 0.11, 0.085, 0.18, _mat(CORAL.darkened(0.08), 0.8))
	for i in range(6):
		var a := i * TAU / 6.0
		_sphere(self, Vector3(1.72 + cos(a) * 0.07, 1.42 + (i % 2) * 0.05,
				-4.50 + sin(a) * 0.07), 0.065, _mat(Color(0.34, 0.72, 0.40), 0.95),
				Vector3(1, 1.25, 1), Vector3.ZERO, false)

# ---------------------------------------------------------------------- sofa
func _build_sofa() -> void:
	var sofa := Node3D.new()
	sofa.position = Vector3(-4.55, 0, -0.6)
	sofa.rotation.y = deg_to_rad(-90)
	add_child(sofa)
	var fabric := _fabric(TEAL, 4)
	var fabric_dark := _fabric(TEAL.darkened(0.14), 4)
	var fabric_light := _fabric(TEAL_LIGHT, 4)
	# Base (colisor original) + frente fofa
	_box(sofa, Vector3(0, 0.32, 0), Vector3(2.9, 0.5, 1.05), fabric_dark, true)
	_pillow(sofa, Vector3(0, 0.34, -0.50), Vector3(2.86, 0.52, 0.30), fabric)
	# Encosto (colisor original) + topo arredondado
	_box(sofa, Vector3(0, 0.78, 0.42), Vector3(2.9, 0.85, 0.28), fabric_dark, true)
	_capsule(sofa, Vector3(0, 1.22, 0.42), 0.17, 2.86, fabric,
			Vector3(0, 0, deg_to_rad(90)))
	# Bracos: caixa original + capsula fofa por cima e na frente
	for side in [-1.0, 1.0]:
		_box(sofa, Vector3(side * 1.32, 0.62, 0), Vector3(0.30, 0.55, 1.05),
				fabric_dark, true)
		_capsule(sofa, Vector3(side * 1.32, 0.92, 0), 0.20, 1.02, fabric,
				Vector3(deg_to_rad(90), 0, 0))
		_sphere(sofa, Vector3(side * 1.32, 0.68, -0.50), 0.19, fabric,
				Vector3(0.82, 1.05, 0.62))
	# Assentos e encostos fofos com costura (torus achatado) e botoes
	for i in range(3):
		var x := -0.88 + i * 0.88
		_box(sofa, Vector3(x, 0.60, -0.08), Vector3(0.82, 0.16, 0.78),
				fabric_light, true)
		_pillow(sofa, Vector3(x, 0.66, -0.10), Vector3(0.86, 0.26, 0.84), fabric_light)
		_box(sofa, Vector3(x, 0.85, 0.26), Vector3(0.80, 0.52, 0.18),
				fabric, true, Vector3(deg_to_rad(-10), 0, 0))
		_pillow(sofa, Vector3(x, 0.88, 0.20), Vector3(0.84, 0.58, 0.30), fabric,
				Vector3(deg_to_rad(-10), 0, 0))
		_sphere(sofa, Vector3(x, 0.90, 0.045), 0.035, fabric_dark,
				Vector3(1, 1, 0.5), Vector3.ZERO, false)
	# Almofadas decorativas com vivo e botao
	var pillow_data := [
		[Vector3(-0.80, 0.86, 0.08), CORAL, 10.0],
		[Vector3(0.80, 0.86, 0.08), MUSTARD, -10.0],
	]
	for data in pillow_data:
		var p: Vector3 = data[0]
		var c: Color = data[1]
		var tilt := deg_to_rad(float(data[2]))
		_pillow(sofa, p, Vector3(0.46, 0.46, 0.20), _fabric(c, 3),
				Vector3(deg_to_rad(-14), 0, tilt))
		_torus(sofa, p + Vector3(0, 0, -0.085), 0.20, 0.235,
				_fabric(c.darkened(0.18), 2),
				Vector3(deg_to_rad(-14), 0, tilt), Vector3(1, 1, 0.35))
		_sphere(sofa, p + Vector3(0, 0, -0.11), 0.032, _fabric(c.darkened(0.25), 2),
				Vector3(1, 1, 0.5), Vector3.ZERO, false)
	# Manta xadrez jogada no braco esquerdo
	var throw_mat := _mat(Color(1.0, 0.92, 0.88), 0.96, "curtain", Vector3(2, 2, 1))
	_pillow(sofa, Vector3(-1.32, 1.06, -0.18), Vector3(0.48, 0.16, 0.78), throw_mat)
	_box(sofa, Vector3(-1.56, 0.72, -0.18), Vector3(0.05, 0.62, 0.72), throw_mat,
			false, Vector3.ZERO, false)
	for i in range(6):
		_box(sofa, Vector3(-1.56, 0.36, -0.48 + i * 0.12), Vector3(0.03, 0.12, 0.04),
				_fabric(CREAM, 2), false, Vector3.ZERO, false)
	# Pezinhos de madeira
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_cyl(sofa, Vector3(sx * 1.28, 0.06, sz * 0.42), 0.045, 0.06, 0.14,
					_wood(Color(0.7, 0.55, 0.45)))
	# Banquinho para subir no sofa (mesma posicao/colisor)
	_box(self, Vector3(-3.55, 0.16, 0.85), Vector3(0.62, 0.32, 0.62),
			_fabric(MUSTARD, 3), true)
	_pillow(self, Vector3(-3.55, 0.37, 0.85), Vector3(0.70, 0.16, 0.70),
			_fabric(CORAL, 3))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_cyl(self, Vector3(-3.55 + sx * 0.24, 0.05, 0.85 + sz * 0.24),
					0.035, 0.045, 0.10, _wood(Color(0.7, 0.55, 0.45)))

# --------------------------------------------------------------- mesa e TV
func _build_table_and_tv() -> void:
	# Mesinha de centro oval com prateleira e pes torneados
	var table_wood := _wood(Color(0.92, 0.82, 0.74), 1.2, 0.5)
	_cyl(self, Vector3(-1.7, 0.44, -0.6), 0.78, 0.78, 0.07, table_wood, true,
			Vector3.ZERO, true, Vector3(1.05, 1, 0.62))
	_cyl(self, Vector3(-1.7, 0.16, -0.6), 0.66, 0.66, 0.045, table_wood, false,
			Vector3.ZERO, true, Vector3(1.05, 1, 0.62))
	_collide_box(self, Vector3(-1.7, 0.42, -0.6), Vector3(1.5, 0.09, 0.85))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var lx: float = -1.7 + sx * 0.62
			var lz: float = -0.6 + sz * 0.30
			_cyl(self, Vector3(lx, 0.20, lz), 0.038, 0.05, 0.40, _wood(Color(0.72, 0.58, 0.48)))
			_sphere(self, Vector3(lx, 0.24, lz), 0.058, _wood(Color(0.72, 0.58, 0.48)),
					Vector3(1, 0.8, 1), Vector3.ZERO, false)
	# Livros empilhados + caneca com alca + vasinho com flores
	_box(self, Vector3(-2.02, 0.515, -0.55), Vector3(0.44, 0.07, 0.32),
			_fabric(CORAL, 2), false, Vector3(0, deg_to_rad(14), 0), false)
	_box(self, Vector3(-2.02, 0.515, -0.55), Vector3(0.40, 0.05, 0.28),
			_mat(CREAM, 0.9), false, Vector3(0, deg_to_rad(14), 0), false)
	_box(self, Vector3(-1.98, 0.585, -0.57), Vector3(0.36, 0.06, 0.26),
			_fabric(TEAL, 2), false, Vector3(0, deg_to_rad(-6), 0), false)
	_cyl(self, Vector3(-1.32, 0.545, -0.82), 0.085, 0.07, 0.14,
			_mat(Color(0.35, 0.65, 0.95), 0.35))
	_cyl(self, Vector3(-1.32, 0.605, -0.82), 0.072, 0.072, 0.015,
			_mat(Color(0.36, 0.22, 0.14), 0.25), false, Vector3.ZERO, false)
	_torus(self, Vector3(-1.225, 0.545, -0.82), 0.035, 0.055,
			_mat(Color(0.35, 0.65, 0.95), 0.35), Vector3(0, deg_to_rad(90), 0))
	_cyl(self, Vector3(-1.45, 0.56, -0.32), 0.055, 0.075, 0.17,
			_mat(Color(0.65, 0.50, 0.90), 0.4))
	for i in range(5):
		var a := i * TAU / 5.0
		var fp := Vector3(-1.45 + cos(a) * 0.09, 0.74 + (i % 2) * 0.05,
				-0.32 + sin(a) * 0.09)
		_cyl(self, (fp + Vector3(-1.45, 0.62, -0.32)) * 0.5, 0.008, 0.008, 0.20,
				_mat(Color(0.34, 0.66, 0.38), 0.9), false,
				Vector3(sin(a) * 0.5, 0, cos(a) * 0.5), false)
		_sphere(self, fp, 0.045, _fabric([CORAL, MUSTARD, Color(0.98, 0.62, 0.78)][i % 3], 2),
				Vector3.ONE, Vector3.ZERO, false)
		_sphere(self, fp, 0.02, _mat(CREAM, 0.8), Vector3.ONE, Vector3.ZERO, false)
	# Controle remoto
	_box(self, Vector3(-1.85, 0.50, -0.92), Vector3(0.20, 0.035, 0.07),
			_mat(INK, 0.4), false, Vector3(0, deg_to_rad(-24), 0), false)

	# Rack + TV na parede direita (posicoes/colisores originais)
	_box(self, Vector3(5.55, 0.30, -0.6), Vector3(0.75, 0.60, 2.6),
			_wood(Color(0.88, 0.78, 0.70), 1.4), true)
	_box(self, Vector3(5.55, 0.63, -0.6), Vector3(0.84, 0.07, 2.72),
			_wood(Color(0.66, 0.54, 0.46), 1.4, 0.5), false)
	for sz in [-1.0, 1.0]:
		_box(self, Vector3(5.16, 0.32, -0.6 + sz * 0.62), Vector3(0.035, 0.44, 1.08),
				_wood(Color(0.78, 0.66, 0.56), 1.0), false, Vector3.ZERO, false)
		_sphere(self, Vector3(5.13, 0.32, -0.6 + sz * 0.14), 0.035,
				_mat(MUSTARD, 0.3), Vector3.ONE, Vector3.ZERO, false)
	for sz in [-1.0, 1.0]:
		for sx in [-1.0, 1.0]:
			_cyl(self, Vector3(5.55 + sx * 0.28, 0.035, -0.6 + sz * 1.15),
					0.035, 0.045, 0.07, _wood(Color(0.6, 0.48, 0.4)))
	# Soundbar + porta-retrato + plantinha no rack
	_capsule(self, Vector3(5.48, 0.74, -0.6), 0.055, 1.15, _mat(INK, 0.45),
			Vector3(deg_to_rad(90), 0, 0))
	_box(self, Vector3(5.55, 0.86, 0.55), Vector3(0.04, 0.34, 0.28),
			_wood(Color(0.7, 0.56, 0.46)), false, Vector3(0, 0, deg_to_rad(-6)), false)
	_quad(self, Vector3(5.525, 0.86, 0.55), Vector2(0.22, 0.28),
			_mat(Color(0.72, 0.88, 0.62), 0.9), Vector3(0, deg_to_rad(-90), 0))
	_cyl(self, Vector3(5.55, 0.75, -1.72), 0.10, 0.08, 0.16, _mat(TEAL, 0.7))
	for i in range(5):
		var a := i * TAU / 5.0
		_sphere(self, Vector3(5.55 + cos(a) * 0.08, 0.92 + (i % 2) * 0.05,
				-1.72 + sin(a) * 0.08), 0.07, _mat(Color(0.34, 0.72, 0.40), 0.95),
				Vector3(1, 1.3, 1), Vector3.ZERO, false)
	# TV com moldura e tela de desenho emissiva
	_box(self, Vector3(5.72, 1.35, -0.6), Vector3(0.09, 1.25, 2.15),
			_mat(Color(0.10, 0.11, 0.14), 0.35), true)
	_tv_mat = _emissive(Color.WHITE, 0.75, "tv")
	_quad(self, Vector3(5.665, 1.35, -0.6), Vector2(2.0, 1.10), _tv_mat,
			Vector3(0, deg_to_rad(-90), 0))
	_sphere(self, Vector3(5.66, 0.76, -0.6), 0.018, _emissive(Color(0.4, 0.95, 0.5), 1.6),
			Vector3.ONE, Vector3.ZERO, false)

# ------------------------------------------------------------------- estante
func _build_bookshelf() -> void:
	var shelf := Node3D.new()
	shelf.position = Vector3(-4.9, 0, -4.05)
	add_child(shelf)
	var shelf_wood := _wood(Color(0.80, 0.68, 0.58), 1.3, 0.55)
	var shelf_dark := _wood(Color(0.62, 0.50, 0.42), 1.3, 0.6)
	_box(shelf, Vector3(0, 1.05, -0.18), Vector3(1.9, 2.1, 0.08), shelf_dark, true)
	for side in [-1.0, 1.0]:
		_box(shelf, Vector3(side * 0.92, 1.05, 0), Vector3(0.08, 2.1, 0.44),
				shelf_wood, true)
	var book_colors := [CORAL, TEAL, MUSTARD, Color(0.42, 0.62, 0.94),
			Color(0.64, 0.48, 0.90), Color(0.48, 0.80, 0.48),
			Color(0.97, 0.62, 0.78), Color(0.94, 0.88, 0.76)]
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for level in range(4):
		var y := 0.12 + level * 0.52
		_box(shelf, Vector3(0, y, 0), Vector3(1.84, 0.07, 0.44), shelf_wood, true)
		var x := -0.82
		while x < 0.70:
			var roll := rng.randf()
			if roll < 0.13 and x < 0.45:
				# Pilha deitada de 2-3 livros
				var stack_w := rng.randf_range(0.30, 0.38)
				var sy := y + 0.035
				for s in range(rng.randi_range(2, 3)):
					var sh := rng.randf_range(0.055, 0.075)
					_box(shelf, Vector3(x + stack_w * 0.5, sy + sh * 0.5, 0.02),
							Vector3(stack_w, sh, 0.30),
							_fabric(book_colors[rng.randi() % book_colors.size()], 2),
							false, Vector3(0, rng.randf_range(-0.06, 0.06), 0), false)
					sy += sh
				x += stack_w + 0.05
				continue
			var w := rng.randf_range(0.065, 0.125)
			var h := rng.randf_range(0.30, 0.43)
			if roll > 0.24:
				var lean := deg_to_rad(rng.randf_range(-4.0, 4.0)) \
						if rng.randf() < 0.18 else 0.0
				var bc: Color = book_colors[rng.randi() % book_colors.size()]
				_box(shelf, Vector3(x + w * 0.5, y + 0.035 + h * 0.5, 0.02),
						Vector3(w, h, 0.30), _fabric(bc, 2), false,
						Vector3(0, 0, lean), false)
				# Faixinhas na lombada
				if rng.randf() < 0.65:
					_box(shelf, Vector3(x + w * 0.5, y + 0.035 + h * 0.78, 0.175),
							Vector3(w * 0.92, 0.035, 0.012),
							_mat(CREAM, 0.85), false, Vector3(0, 0, lean), false)
					_box(shelf, Vector3(x + w * 0.5, y + 0.035 + h * 0.22, 0.175),
							Vector3(w * 0.92, 0.025, 0.012),
							_mat(CREAM.darkened(0.12), 0.85), false,
							Vector3(0, 0, lean), false)
			x += w + 0.014
	# Topo com cornija + vasinho e reloginho decorativos (novelo fica no topo)
	_box(shelf, Vector3(0, 2.14, 0), Vector3(1.98, 0.09, 0.52), shelf_wood, true)
	_box(shelf, Vector3(0, 2.065, 0.20), Vector3(1.90, 0.05, 0.06), shelf_dark,
			false, Vector3.ZERO, false)
	_cyl(shelf, Vector3(0.72, 2.27, 0), 0.085, 0.065, 0.17, _mat(CORAL, 0.65))
	for i in range(5):
		var a := i * TAU / 5.0
		_sphere(shelf, Vector3(0.72 + cos(a) * 0.07, 2.42 + (i % 2) * 0.04,
				sin(a) * 0.07), 0.06, _mat(Color(0.34, 0.72, 0.40), 0.95),
				Vector3(1, 1.3, 1), Vector3.ZERO, false)
	_cyl(shelf, Vector3(-0.72, 2.30, 0), 0.11, 0.11, 0.05, _mat(CREAM, 0.6),
			false, Vector3(deg_to_rad(90), 0, 0), false)
	_torus(shelf, Vector3(-0.72, 2.30, 0.03), 0.095, 0.12, _mat(MUSTARD, 0.4))
	_box(shelf, Vector3(-0.72, 2.335, 0.04), Vector3(0.018, 0.07, 0.012),
			_mat(INK, 0.6), false, Vector3.ZERO, false)
	_box(shelf, Vector3(-0.695, 2.30, 0.04), Vector3(0.055, 0.018, 0.012),
			_mat(INK, 0.6), false, Vector3.ZERO, false)

	# Degraus de caixas de papelao para alcancar o topo (mesmas posicoes)
	_cardboard_box(Vector3(-3.55, 0.25, -3.85), Vector3(0.7, 0.5, 0.7))
	_cardboard_box(Vector3(-4.15, 0.55, -3.85), Vector3(0.65, 1.1, 0.65))
	_cardboard_box(Vector3(-4.55, 0.80, -3.30), Vector3(0.6, 1.6, 0.6))
	# Caixa empurravel de madeira (so o Sirius consegue) - mesma fisica
	var crate := RigidBody3D.new()
	crate.add_to_group("pushable")
	crate.mass = 2.2
	crate.position = Vector3(-2.4, 0.31, -3.6)
	var crate_mesh := MeshInstance3D.new()
	var crate_box := BoxMesh.new()
	crate_box.size = Vector3(0.6, 0.6, 0.6)
	crate_mesh.mesh = crate_box
	crate_mesh.material_override = _wood(Color(1.05, 0.95, 0.85), 0.9, 0.7)
	crate.add_child(crate_mesh)
	# Ripas e cantoneiras da caixa
	var slat := _wood(Color(0.68, 0.54, 0.44), 0.8, 0.65)
	for sz in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			_box(crate, Vector3(0, sy * 0.26, sz * 0.305), Vector3(0.62, 0.09, 0.03),
					slat, false, Vector3.ZERO, false)
		for sx in [-1.0, 1.0]:
			_box(crate, Vector3(sx * 0.26, 0, sz * 0.305), Vector3(0.09, 0.62, 0.03),
					slat, false, Vector3.ZERO, false)
	var crate_shape := CollisionShape3D.new()
	var crate_col := BoxShape3D.new()
	crate_col.size = Vector3(0.6, 0.6, 0.6)
	crate_shape.shape = crate_col
	crate.add_child(crate_shape)
	add_child(crate)

func _cardboard_box(pos: Vector3, size: Vector3) -> void:
	var card := _mat(Color.WHITE, 0.92, "cardboard", Vector3(1.2, 1.2, 1))
	_box(self, pos, size, card, true)
	# Fita adesiva no topo e nas laterais + etiqueta
	var tape := _mat(Color(0.92, 0.84, 0.68), 0.55)
	_box(self, pos + Vector3(0, size.y * 0.5 + 0.006, 0),
			Vector3(size.x * 0.98, 0.012, 0.13), tape, false, Vector3.ZERO, false)
	_box(self, pos + Vector3(0, size.y * 0.5 + 0.006, 0),
			Vector3(0.13, 0.012, size.z * 0.98), tape, false, Vector3.ZERO, false)
	_box(self, pos + Vector3(size.x * 0.18, size.y * 0.12, size.z * 0.5 + 0.008),
			Vector3(0.26, 0.18, 0.014), _mat(CREAM, 0.9), false, Vector3.ZERO, false)
	_box(self, pos + Vector3(size.x * 0.18, size.y * 0.16, size.z * 0.5 + 0.017),
			Vector3(0.20, 0.035, 0.008), _mat(CORAL, 0.85), false, Vector3.ZERO, false)
	_box(self, pos + Vector3(size.x * 0.18, size.y * 0.05, size.z * 0.5 + 0.017),
			Vector3(0.16, 0.025, 0.008), _mat(Color(0.55, 0.52, 0.50), 0.85),
			false, Vector3.ZERO, false)
	# Aba levemente aberta
	_box(self, pos + Vector3(-size.x * 0.28, size.y * 0.5 + 0.05, 0),
			Vector3(size.x * 0.44, 0.02, size.z * 0.92), card, false,
			Vector3(0, 0, deg_to_rad(5)), false)

# ------------------------------------------------------------------- aquario
func _build_aquarium() -> void:
	var base := Vector3(2.9, 0, -3.80)
	# Movelzinho com portas, puxadores e pes (colisor original)
	_box(self, base + Vector3(0, 0.40, 0), Vector3(1.9, 0.80, 0.75),
			_wood(Color(0.72, 0.60, 0.52), 1.3, 0.55), true)
	_box(self, base + Vector3(0, 0.83, 0), Vector3(2.02, 0.07, 0.87),
			_wood(Color(0.58, 0.46, 0.38), 1.3, 0.5), false)
	for sx in [-1.0, 1.0]:
		_box(self, base + Vector3(sx * 0.46, 0.42, 0.385), Vector3(0.80, 0.64, 0.03),
				_wood(Color(0.82, 0.70, 0.60), 1.0), false, Vector3.ZERO, false)
		_box(self, base + Vector3(sx * 0.46, 0.42, 0.40), Vector3(0.64, 0.48, 0.02),
				_wood(Color(0.76, 0.64, 0.54), 1.0), false, Vector3.ZERO, false)
		_sphere(self, base + Vector3(sx * 0.10, 0.42, 0.44), 0.038,
				_mat(MUSTARD, 0.3), Vector3.ONE, Vector3.ZERO, false)
		for sz in [-1.0, 1.0]:
			_cyl(self, base + Vector3(sx * 0.82, 0.035, sz * 0.28), 0.04, 0.05, 0.07,
					_wood(Color(0.55, 0.44, 0.36)))
	# Fundo decorativo interno (degrade azul) atras da agua
	var back_mat := _emissive(Color.WHITE, 0.35, "sky")
	_quad(self, base + Vector3(0, 1.30, -0.30), Vector2(1.74, 0.80), back_mat)
	# Cascalho: base + pedrinhas coloridas
	_box(self, base + Vector3(0, 0.92, 0), Vector3(1.72, 0.10, 0.57),
			_mat(Color(0.90, 0.78, 0.56), 0.95), false)
	var pebble_colors := [Color(0.94, 0.82, 0.62), Color(0.72, 0.78, 0.84),
			Color(0.96, 0.70, 0.66), Color(0.62, 0.82, 0.76), Color(0.98, 0.90, 0.72)]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in range(90):
		var px := rng.randf_range(-0.80, 0.80)
		var pz := rng.randf_range(-0.24, 0.24)
		var pr := rng.randf_range(0.022, 0.045)
		_sphere(self, base + Vector3(px, 0.965, pz), pr,
				_mat(pebble_colors[rng.randi() % pebble_colors.size()], 0.7),
				Vector3(1, 0.62, 1), Vector3(0, rng.randf() * TAU, 0), false)
	# Castelinho rosa com torres, telhados conicos e portinha
	var castle := _mat(Color(0.95, 0.64, 0.70), 0.8)
	_box(self, base + Vector3(-0.55, 1.10, -0.02), Vector3(0.32, 0.28, 0.30),
			castle, false, Vector3.ZERO, false)
	_box(self, base + Vector3(-0.55, 1.06, 0.14), Vector3(0.13, 0.20, 0.03),
			_mat(Color(0.35, 0.24, 0.30), 0.9), false, Vector3.ZERO, false)
	_torus(self, base + Vector3(-0.55, 1.16, 0.155), 0.055, 0.075, castle)
	for tx in [-0.70, -0.40]:
		_cyl(self, base + Vector3(tx, 1.20, -0.02), 0.075, 0.085, 0.46, castle,
				false, Vector3.ZERO, false)
		_cyl(self, base + Vector3(tx, 1.50, -0.02), 0.005, 0.105, 0.16,
				_mat(CORAL, 0.75), false, Vector3.ZERO, false)
		_box(self, base + Vector3(tx, 1.30, 0.065), Vector3(0.045, 0.07, 0.02),
				_emissive(Color(1.0, 0.86, 0.45), 0.9), false, Vector3.ZERO, false)
	_cyl(self, base + Vector3(-0.55, 1.36, -0.02), 0.09, 0.10, 0.26, castle,
			false, Vector3.ZERO, false)
	_cyl(self, base + Vector3(-0.55, 1.56, -0.02), 0.005, 0.125, 0.17,
			_mat(CORAL, 0.75), false, Vector3.ZERO, false)
	# Plantinhas aquaticas onduladas com folhinhas
	for i in range(6):
		var x := 0.30 + i * 0.085
		var lean := sin(i * 1.7) * 0.22
		_capsule(self, base + Vector3(x, 1.20, 0.10), 0.020, 0.48,
				_mat(Color(0.26, 0.70, 0.40), 0.85), Vector3(lean * 0.4, 0, lean),
				Vector3(1, 1, 0.55))
		for j in range(3):
			_sphere(self, base + Vector3(x + sin(i + j * 2.0) * 0.045,
					1.08 + j * 0.15, 0.12), 0.045,
					_mat(Color(0.38, 0.80, 0.46), 0.85), Vector3(1.3, 0.55, 0.4),
					Vector3(0, 0, sin(i * 2.0 + j) * 0.7), false)
	# Pedra e conchinha
	_sphere(self, base + Vector3(0.05, 1.00, -0.12), 0.11,
			_mat(Color(0.62, 0.66, 0.72), 0.9), Vector3(1.25, 0.65, 1),
			Vector3.ZERO, false)
	_sphere(self, base + Vector3(-0.08, 0.99, 0.16), 0.06,
			_mat(Color(0.99, 0.82, 0.76), 0.6), Vector3(1.2, 0.55, 1),
			Vector3(0, 0.6, 0), false)
	# Agua translucida + superficie brilhante animada
	var water_mat := StandardMaterial3D.new()
	water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water_mat.albedo_color = Color(0.30, 0.68, 0.92, 0.34)
	water_mat.roughness = 0.12
	water_mat.metallic_specular = 0.9
	var water_mesh := BoxMesh.new()
	water_mesh.size = Vector3(1.72, 0.68, 0.57)
	_mesh(self, water_mesh, water_mat, base + Vector3(0, 1.24, 0),
			Vector3.ZERO, Vector3.ONE, false)
	var surface_mat := StandardMaterial3D.new()
	surface_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	surface_mat.albedo_color = Color(0.75, 0.92, 1.0, 0.45)
	surface_mat.roughness = 0.05
	surface_mat.metallic_specular = 1.0
	surface_mat.emission_enabled = true
	surface_mat.emission = Color(0.55, 0.80, 0.98)
	surface_mat.emission_energy_multiplier = 0.35
	_water_top = _box(self, base + Vector3(0, 1.585, 0), Vector3(1.72, 0.015, 0.57),
			surface_mat, false, Vector3.ZERO, false)
	_water_top_y = _water_top.position.y
	# Vidro transparente de verdade + esquadrias + tampa com luz
	var glass_mat := StandardMaterial3D.new()
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.albedo_color = Color(0.78, 0.93, 0.98, 0.13)
	glass_mat.roughness = 0.04
	glass_mat.metallic = 0.15
	glass_mat.metallic_specular = 1.0
	var glass_mesh := BoxMesh.new()
	glass_mesh.size = Vector3(1.8, 0.85, 0.65)
	_mesh(self, glass_mesh, glass_mat, base + Vector3(0, 1.30, 0),
			Vector3.ZERO, Vector3.ONE, false)
	_collide_box(self, base + Vector3(0, 1.30, 0), Vector3(1.8, 0.85, 0.65))
	var rim := _mat(Color(0.13, 0.36, 0.40), 0.4)
	for sy in [0.885, 1.715]:
		_box(self, base + Vector3(0, sy, 0.325), Vector3(1.84, 0.05, 0.04), rim,
				false, Vector3.ZERO, false)
		_box(self, base + Vector3(0, sy, -0.325), Vector3(1.84, 0.05, 0.04), rim,
				false, Vector3.ZERO, false)
		_box(self, base + Vector3(-0.90, sy, 0), Vector3(0.04, 0.05, 0.69), rim,
				false, Vector3.ZERO, false)
		_box(self, base + Vector3(0.90, sy, 0), Vector3(0.04, 0.05, 0.69), rim,
				false, Vector3.ZERO, false)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(self, base + Vector3(sx * 0.90, 1.30, sz * 0.325),
					Vector3(0.04, 0.85, 0.04), rim, false, Vector3.ZERO, false)
	_box(self, base + Vector3(0, 1.76, -0.10), Vector3(1.86, 0.07, 0.42),
			_mat(Color(0.16, 0.42, 0.46), 0.45), false)
	_box(self, base + Vector3(0, 1.72, 0.12), Vector3(1.55, 0.025, 0.10),
			_emissive(Color(0.80, 0.93, 1.0), 1.5), false, Vector3.ZERO, false)
	# Filtro no canto + tubinho
	_box(self, base + Vector3(0.76, 1.42, -0.20), Vector3(0.16, 0.42, 0.14),
			_mat(Color(0.20, 0.24, 0.28), 0.5), false, Vector3.ZERO, false)
	_cyl(self, base + Vector3(0.76, 1.12, -0.20), 0.025, 0.025, 0.30,
			_mat(Color(0.55, 0.72, 0.78), 0.4), false, Vector3.ZERO, false)
	# Bolhinhas subindo (com mesh esferica translucida)
	_bubbles = CPUParticles3D.new()
	_bubbles.amount = 22
	_bubbles.lifetime = 2.6
	_bubbles.position = base + Vector3(0.62, 1.02, 0.05)
	_bubbles.direction = Vector3.UP
	_bubbles.spread = 7.0
	_bubbles.gravity = Vector3.ZERO
	_bubbles.initial_velocity_min = 0.16
	_bubbles.initial_velocity_max = 0.30
	_bubbles.scale_amount_min = 0.6
	_bubbles.scale_amount_max = 1.5
	var bubble_mesh := SphereMesh.new()
	bubble_mesh.radius = 0.016
	bubble_mesh.height = 0.032
	bubble_mesh.radial_segments = 12
	bubble_mesh.rings = 8
	var bubble_mat := StandardMaterial3D.new()
	bubble_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bubble_mat.albedo_color = Color(0.88, 0.96, 1.0, 0.55)
	bubble_mat.roughness = 0.05
	bubble_mat.emission_enabled = true
	bubble_mat.emission = Color(0.70, 0.88, 1.0)
	bubble_mat.emission_energy_multiplier = 0.4
	bubble_mesh.material = bubble_mat
	_bubbles.mesh = bubble_mesh
	add_child(_bubbles)
	# Placa "Bolha?" (VAZIO: cade o peixe?)
	var label := Label3D.new()
	label.text = "Bolha?"
	label.font_size = 64
	label.modulate = Color(0.10, 0.42, 0.62)
	label.outline_size = 14
	label.outline_modulate = Color.WHITE
	label.position = base + Vector3(0, 2.02, 0.30)
	label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	label.double_sided = false
	add_child(label)
	# Banquinho ao lado para subir e olhar (mesma posicao/colisor)
	_box(self, Vector3(1.55, 0.22, -3.55), Vector3(0.55, 0.44, 0.55),
			_fabric(TEAL_LIGHT, 3), true)
	_pillow(self, Vector3(1.55, 0.47, -3.55), Vector3(0.60, 0.15, 0.60),
			_fabric(MUSTARD, 3))

# ---------------------------------------------------------------- arranhador
func _build_cat_tree() -> void:
	var base := Vector3(-4.7, 0, 3.1)
	var plush_coral := _fabric(CORAL.lightened(0.10), 4)
	var plush_teal := _fabric(TEAL_LIGHT.lightened(0.08), 4)
	var plush_cream := _fabric(CREAM, 4)
	var sisal := _mat(Color.WHITE, 0.95, "sisal", Vector3(3, 5, 1))
	# Base e poste com sisal (colisores originais)
	_cyl(self, base + Vector3(0, 0.06, 0), 0.55, 0.58, 0.12, plush_cream, true)
	_torus(self, base + Vector3(0, 0.12, 0), 0.48, 0.56, plush_coral,
			Vector3(deg_to_rad(90), 0, 0), Vector3(1, 1, 0.55))
	_cyl(self, base + Vector3(0, 0.75, 0), 0.14, 0.14, 1.5, sisal, true)
	for i in range(7):
		_torus(self, base + Vector3(0, 0.22 + i * 0.19, 0), 0.135, 0.152,
				_mat(Color(0.66, 0.52, 0.36), 0.95), Vector3(deg_to_rad(90), 0, 0),
				Vector3(1, 1, 0.6))
	# Plataformas com borda e almofada (alturas/colisores originais)
	_cyl(self, base + Vector3(0, 0.85, 0), 0.48, 0.48, 0.10, plush_coral, true)
	_torus(self, base + Vector3(0, 0.90, 0), 0.42, 0.49, plush_cream,
			Vector3(deg_to_rad(90), 0, 0), Vector3(1, 1, 0.7))
	_cyl(self, base + Vector3(0, 1.55, 0), 0.52, 0.52, 0.10, plush_teal, true)
	_torus(self, base + Vector3(0, 1.60, 0), 0.46, 0.53, plush_teal,
			Vector3(deg_to_rad(90), 0, 0), Vector3(1, 1, 0.85))
	_pillow(self, base + Vector3(0, 1.63, 0), Vector3(0.88, 0.15, 0.88), plush_cream)
	# Patinha bordada na almofada do topo
	_sphere(self, base + Vector3(0, 1.705, 0.16), 0.075, _fabric(CORAL, 2),
			Vector3(1.15, 0.28, 0.9), Vector3.ZERO, false)
	for i in range(4):
		var a := deg_to_rad(-50.0 + i * 33.0)
		_sphere(self, base + Vector3(sin(a) * 0.13, 1.705, 0.16 - cos(a) * 0.11),
				0.038, _fabric(CORAL, 2), Vector3(1, 0.28, 1.25),
				Vector3.ZERO, false)
	# Casinha com entrada redonda na base
	_box(self, base + Vector3(0.02, 0.36, -0.62), Vector3(0.78, 0.62, 0.55),
			plush_teal, true)
	_pillow(self, base + Vector3(0.02, 0.68, -0.62), Vector3(0.84, 0.16, 0.60),
			plush_coral)
	_cyl(self, base + Vector3(0.02, 0.38, -0.335), 0.19, 0.19, 0.03,
			_mat(Color(0.16, 0.13, 0.14), 0.95), false,
			Vector3(deg_to_rad(90), 0, 0), false)
	_torus(self, base + Vector3(0.02, 0.38, -0.325), 0.17, 0.215, plush_cream)
	# Degrau intermediario (mesma posicao/colisor)
	_box(self, base + Vector3(0.85, 0.22, 0.25), Vector3(0.55, 0.44, 0.55),
			plush_cream, true)
	_pillow(self, base + Vector3(0.85, 0.47, 0.25), Vector3(0.60, 0.14, 0.60),
			plush_coral)
	# Bolinha pendurada com fio e sininho
	_cyl(self, base + Vector3(0.48, 1.28, 0), 0.008, 0.008, 0.45,
			_mat(Color(0.4, 0.35, 0.3), 0.9), false, Vector3.ZERO, false)
	_sphere(self, base + Vector3(0.48, 1.02, 0), 0.095, _fabric(CORAL, 3))
	_torus(self, base + Vector3(0.48, 1.02, 0), 0.075, 0.098, _fabric(CREAM, 2),
			Vector3(deg_to_rad(35), deg_to_rad(20), 0))
	_sphere(self, base + Vector3(0.48, 0.90, 0), 0.032, _mat(MUSTARD, 0.25),
			Vector3.ONE, Vector3.ZERO, false)
	# Peninha pendurada do outro lado
	_cyl(self, base + Vector3(-0.46, 1.34, 0.12), 0.007, 0.007, 0.34,
			_mat(Color(0.4, 0.35, 0.3), 0.9), false, Vector3.ZERO, false)
	_sphere(self, base + Vector3(-0.46, 1.08, 0.12), 0.09,
			_fabric(Color(0.42, 0.72, 0.95), 2), Vector3(0.45, 1.5, 0.18),
			Vector3(0, 0, deg_to_rad(14)), false)

# ----------------------------------------------------------------- decoracao
func _build_decor() -> void:
	# Porta fechada na parede esquerda, com batente, paineis e guirlanda
	var door_wood := _wood(Color(0.78, 0.64, 0.54), 1.0, 0.55)
	_box(self, Vector3(-5.98, 1.14, 2.6), Vector3(0.07, 2.34, 1.24), _mat(CREAM, 0.65),
			false, Vector3.ZERO, false)
	_box(self, Vector3(-5.96, 1.10, 2.6), Vector3(0.08, 2.2, 1.05), door_wood, false)
	for py in [1.58, 0.62]:
		_box(self, Vector3(-5.915, py, 2.6), Vector3(0.035, 0.78, 0.78),
				_wood(Color(0.86, 0.72, 0.60), 0.9), false, Vector3.ZERO, false)
		_box(self, Vector3(-5.90, py, 2.6), Vector3(0.03, 0.62, 0.62),
				_wood(Color(0.74, 0.60, 0.50), 0.9), false, Vector3.ZERO, false)
	_sphere(self, Vector3(-5.88, 1.05, 3.02), 0.048, _mat(MUSTARD, 0.25))
	_cyl(self, Vector3(-5.93, 1.05, 3.02), 0.028, 0.028, 0.07, _mat(MUSTARD, 0.3),
			false, Vector3(0, 0, deg_to_rad(90)), false)
	# Portinha dos gatos na base da porta (abre no Capítulo 1)
	_box(self, Vector3(-5.97, 0.66, 2.6), Vector3(0.10, 0.08, 0.78), _mat(CREAM, 0.65),
			false, Vector3.ZERO, false)
	for fz in [2.23, 2.97]:
		_box(self, Vector3(-5.97, 0.31, fz), Vector3(0.10, 0.62, 0.07), _mat(CREAM, 0.65),
				false, Vector3.ZERO, false)
	flap_node = Node3D.new()
	flap_node.position = Vector3(-6.10, 0.62, 2.6)
	add_child(flap_node)
	var flap_mat := StandardMaterial3D.new()
	flap_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flap_mat.albedo_color = Color(0.62, 0.86, 0.94, 0.55)
	flap_mat.roughness = 0.25
	_box(flap_node, Vector3(0, -0.30, 0), Vector3(0.035, 0.58, 0.62), flap_mat,
			false, Vector3.ZERO, false)
	_sphere(flap_node, Vector3(0.035, -0.30, 0), 0.09, _mat(CREAM, 0.6),
			Vector3(0.35, 1, 1), Vector3.ZERO, false)
	_torus(self, Vector3(-5.90, 1.72, 2.6), 0.17, 0.25,
			_mat(Color(0.32, 0.64, 0.38), 0.95), Vector3(0, deg_to_rad(90), 0))
	for i in range(8):
		var a := i * TAU / 8.0
		_sphere(self, Vector3(-5.87, 1.72 + sin(a) * 0.21, 2.6 + cos(a) * 0.21),
				0.032, _mat([CORAL, MUSTARD][i % 2], 0.6), Vector3.ONE,
				Vector3.ZERO, false)
	_pillow(self, Vector3(-5.88, 1.47, 2.6), Vector3(0.08, 0.12, 0.20),
			_fabric(CORAL, 2))

	# Quadros dos gatinhos na parede do fundo, com passe-partout
	var frame_data := [
		[Vector3(-2.6, 2.15, -4.47), Color(0.55, 0.80, 0.92), Color(0.16, 0.15, 0.18)],
		[Vector3(-1.45, 2.32, -4.47), Color(0.99, 0.78, 0.55), Color(0.97, 0.95, 0.92)],
	]
	for data in frame_data:
		var fp: Vector3 = data[0]
		var bg: Color = data[1]
		var fur: Color = data[2]
		_box(self, fp, Vector3(0.88, 1.08, 0.07), _wood(Color(0.62, 0.50, 0.42), 0.9),
				false, Vector3.ZERO, false)
		_box(self, fp + Vector3(0, 0, 0.038), Vector3(0.76, 0.96, 0.025),
				_mat(CREAM, 0.9), false, Vector3.ZERO, false)
		_box(self, fp + Vector3(0, 0, 0.052), Vector3(0.64, 0.84, 0.02),
				_mat(bg, 0.9), false, Vector3.ZERO, false)
		_sphere(self, fp + Vector3(0, -0.06, 0.068), 0.19, _mat(fur, 0.9),
				Vector3(1, 1.05, 0.16), Vector3.ZERO, false)
		for sx in [-1.0, 1.0]:
			_cyl(self, fp + Vector3(sx * 0.13, 0.17, 0.068), 0.005, 0.075, 0.17,
					_mat(fur, 0.9), false, Vector3(0, 0, sx * deg_to_rad(-12)),
					false, Vector3(1, 1, 0.35))
			_sphere(self, fp + Vector3(sx * 0.075, -0.02, 0.10), 0.030,
					_mat(INK, 0.5), Vector3(1, 1.35, 0.4), Vector3.ZERO, false)
		_sphere(self, fp + Vector3(0, -0.11, 0.10), 0.028,
				_mat(Color(0.98, 0.62, 0.72), 0.7), Vector3(1.25, 0.8, 0.4),
				Vector3.ZERO, false)
		_sphere(self, fp + Vector3(0.20, 0.28, 0.065), 0.07, _mat(MUSTARD, 0.8),
				Vector3(1, 1, 0.25), Vector3.ZERO, false)

	# Relogio de parede com aro, marcadores e ponteiro animado
	_cyl(self, Vector3(5.96, 2.28, 3.25), 0.36, 0.36, 0.07, _mat(CREAM, 0.6),
			false, Vector3(0, 0, deg_to_rad(90)), false)
	_torus(self, Vector3(5.915, 2.28, 3.25), 0.32, 0.375, _wood(Color(0.66, 0.52, 0.42), 0.8),
			Vector3(0, deg_to_rad(90), 0))
	for i in range(12):
		var a := i * TAU / 12.0
		_sphere(self, Vector3(5.91, 2.28 + cos(a) * 0.27, 3.25 + sin(a) * 0.27),
				0.018 if i % 3 != 0 else 0.026, _mat(TEAL, 0.7), Vector3.ONE,
				Vector3.ZERO, false)
	_box(self, Vector3(5.905, 2.36, 3.25), Vector3(0.025, 0.17, 0.035),
			_mat(INK, 0.6), false, Vector3.ZERO, false)
	_box(self, Vector3(5.905, 2.28, 3.13), Vector3(0.025, 0.035, 0.24),
			_mat(INK, 0.6), false, Vector3.ZERO, false)
	_clock_hand = Node3D.new()
	_clock_hand.position = Vector3(5.90, 2.28, 3.25)
	add_child(_clock_hand)
	_box(_clock_hand, Vector3(0, 0.11, 0), Vector3(0.018, 0.24, 0.016),
			_mat(CORAL, 0.6), false, Vector3.ZERO, false)
	_sphere(self, Vector3(5.90, 2.28, 3.25), 0.032, _mat(CORAL, 0.6),
			Vector3.ONE, Vector3.ZERO, false)

	# Abajur de pe com cupula conica emissiva e lampada acesa
	_cyl(self, Vector3(-5.2, 0.05, 3.4), 0.30, 0.34, 0.10,
			_wood(Color(0.62, 0.50, 0.42)), true)
	_cyl(self, Vector3(-5.2, 0.85, 3.4), 0.032, 0.032, 1.6, _mat(MUSTARD.darkened(0.25), 0.35))
	_sphere(self, Vector3(-5.2, 0.45, 3.4), 0.055, _mat(MUSTARD.darkened(0.2), 0.35),
			Vector3.ONE, Vector3.ZERO, false)
	var shade_mat := _emissive(Color(1.0, 0.84, 0.58), 0.85)
	shade_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cyl(self, Vector3(-5.2, 1.80, 3.4), 0.24, 0.37, 0.46, shade_mat)
	_torus(self, Vector3(-5.2, 1.575, 3.4), 0.335, 0.375, _fabric(CORAL, 2),
			Vector3(deg_to_rad(90), 0, 0), Vector3(1, 1, 0.5))
	_sphere(self, Vector3(-5.2, 1.72, 3.4), 0.085,
			_emissive(Color(1.0, 0.88, 0.62), 2.2), Vector3.ONE, Vector3.ZERO, false)

	# Planta grande no canto, com folhas variadas (balanca de leve)
	_cyl(self, Vector3(5.25, 0.28, 3.55), 0.36, 0.28, 0.56, _mat(CORAL.darkened(0.10), 0.75), true)
	_torus(self, Vector3(5.25, 0.56, 3.55), 0.31, 0.375, _mat(CORAL, 0.75),
			Vector3(deg_to_rad(90), 0, 0), Vector3(1, 1, 0.6))
	_cyl(self, Vector3(5.25, 0.545, 3.55), 0.32, 0.32, 0.04,
			_mat(Color(0.36, 0.26, 0.18), 0.95), false, Vector3.ZERO, false)
	_plant_top = Node3D.new()
	_plant_top.position = Vector3(5.25, 0.56, 3.55)
	add_child(_plant_top)
	_cyl(_plant_top, Vector3(0, 0.30, 0), 0.035, 0.055, 0.62,
			_mat(Color(0.42, 0.32, 0.22), 0.9))
	var leaf_colors := [Color(0.30, 0.68, 0.38), Color(0.38, 0.76, 0.42),
			Color(0.24, 0.60, 0.34)]
	for i in range(11):
		var a := i * TAU / 11.0
		var ring := 0.30 + (i % 3) * 0.10
		var leaf_pos := Vector3(cos(a) * ring, 0.72 + (i % 4) * 0.14, sin(a) * ring)
		_sphere(_plant_top, leaf_pos, 0.24, _mat(leaf_colors[i % 3], 0.92),
				Vector3(1.35, 0.42, 0.75),
				Vector3(sin(a) * 0.55, -a, cos(a) * 0.55))
	_sphere(_plant_top, Vector3(0, 1.12, 0), 0.27, _mat(leaf_colors[1], 0.92),
			Vector3(1.1, 0.75, 1.1))

	# Potinhos de racao e agua com aro e conteudo
	_cyl(self, Vector3(4.35, 0.07, 3.85), 0.25, 0.19, 0.14, _mat(CORAL, 0.5), true)
	_torus(self, Vector3(4.35, 0.14, 3.85), 0.21, 0.255, _mat(CORAL.lightened(0.12), 0.5),
			Vector3(deg_to_rad(90), 0, 0), Vector3(1, 1, 0.55))
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in range(16):
		var a := rng.randf() * TAU
		var r := rng.randf() * 0.14
		_sphere(self, Vector3(4.35 + cos(a) * r, 0.145, 3.85 + sin(a) * r), 0.032,
				_mat(Color(0.58, 0.40, 0.24), 0.9), Vector3(1, 0.75, 1),
				Vector3.ZERO, false)
	_cyl(self, Vector3(4.95, 0.07, 3.85), 0.25, 0.19, 0.14,
			_mat(Color(0.35, 0.65, 0.95), 0.5), true)
	_torus(self, Vector3(4.95, 0.14, 3.85), 0.21, 0.255,
			_mat(Color(0.50, 0.78, 0.98), 0.5), Vector3(deg_to_rad(90), 0, 0),
			Vector3(1, 1, 0.55))
	var bowl_water := StandardMaterial3D.new()
	bowl_water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bowl_water.albedo_color = Color(0.55, 0.84, 0.98, 0.75)
	bowl_water.roughness = 0.08
	bowl_water.metallic_specular = 1.0
	_cyl(self, Vector3(4.95, 0.132, 3.85), 0.20, 0.20, 0.025, bowl_water,
			false, Vector3.ZERO, false)

	# Caminhazinha dos gatos com borda fofa e patinha
	_cyl(self, Vector3(2.2, 0.09, 3.55), 0.62, 0.66, 0.18,
			_fabric(Color(0.62, 0.48, 0.90), 4), true)
	_torus(self, Vector3(2.2, 0.19, 3.55), 0.48, 0.63,
			_fabric(Color(0.70, 0.56, 0.96), 4), Vector3(deg_to_rad(90), 0, 0),
			Vector3(1, 1, 0.75))
	_pillow(self, Vector3(2.2, 0.16, 3.55), Vector3(0.92, 0.20, 0.92),
			_fabric(Color(0.82, 0.72, 0.99), 4))
	_sphere(self, Vector3(2.2, 0.265, 3.72), 0.085, _fabric(Color(0.62, 0.48, 0.90), 2),
			Vector3(1.15, 0.25, 0.9), Vector3.ZERO, false)
	for i in range(4):
		var a := deg_to_rad(-50.0 + i * 33.0)
		_sphere(self, Vector3(2.2 + sin(a) * 0.14, 0.265, 3.72 - cos(a) * 0.12),
				0.042, _fabric(Color(0.62, 0.48, 0.90), 2), Vector3(1, 0.25, 1.25),
				Vector3.ZERO, false)

	# Varalzinho de luzes na parede do fundo (brilho quente, sem luzes reais)
	_bulb_mat = _emissive(Color(1.0, 0.80, 0.48), 1.35)
	var wire_mat := _mat(Color(0.35, 0.30, 0.28), 0.9)
	var prev := Vector3(-5.6, 2.94, -4.40)
	for i in range(1, 29):
		var t := float(i) / 28.0
		var px := lerpf(-5.6, 1.15, t)
		var py := 2.94 - absf(sin(t * PI * 4.0)) * 0.20
		var p := Vector3(px, py, -4.40)
		var mid := (prev + p) * 0.5
		var seg_len := prev.distance_to(p)
		_cyl(self, mid, 0.006, 0.006, seg_len, wire_mat, false,
				Vector3(0, 0, atan2(p.y - prev.y, p.x - prev.x) - PI * 0.5), false)
		if i % 2 == 0:
			_cyl(self, p + Vector3(0, -0.035, 0), 0.014, 0.014, 0.05,
					_mat(INK, 0.7), false, Vector3.ZERO, false)
			_sphere(self, p + Vector3(0, -0.10, 0), 0.045, _bulb_mat,
					Vector3(1, 1.2, 1), Vector3.ZERO, false)
		prev = p

# -------------------------------------------------------------------- novelos
func _make_yarn(pos: Vector3, color: Color) -> void:
	var holder := Node3D.new()
	holder.position = pos
	add_child(holder)
	_sphere(holder, Vector3.ZERO, 0.17, _fabric(color, 4))
	var wrap_mat := _fabric(color.darkened(0.20), 3)
	var wrap_light := _fabric(color.lightened(0.14), 3)
	for i in range(7):
		_torus(holder, Vector3.ZERO, 0.142, 0.176,
				wrap_mat if i % 2 == 0 else wrap_light,
				Vector3(i * 0.65, i * 1.05, i * 0.42))
	# Brilho de "item coletavel": anel dourado girando junto
	_torus(holder, Vector3(0, -0.20, 0), 0.17, 0.205,
			_emissive(Color(1.0, 0.82, 0.38), 1.1), Vector3(deg_to_rad(90), 0, 0),
			Vector3(1, 1, 0.45))
	# Fiozinho solto com pontinha
	_cyl(holder, Vector3(0.22, -0.10, 0.10), 0.015, 0.015, 0.34, _fabric(color, 2),
			false, Vector3(deg_to_rad(70), 0, deg_to_rad(-35)), false)
	_sphere(holder, Vector3(0.33, -0.20, 0.20), 0.028, _fabric(color.darkened(0.1), 2),
			Vector3.ONE, Vector3.ZERO, false)
	var area := Area3D.new()
	area.position = pos
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.42
	shape.shape = sphere
	area.add_child(shape)
	add_child(area)
	yarn_areas.append(area)
	yarn_meshes.append(holder)

func _build_yarn_balls() -> void:
	_make_yarn(Vector3(-4.9, 2.36, -4.05), Color(0.98, 0.45, 0.55))   # topo da estante
	_make_yarn(Vector3(-4.7, 1.86, 3.1), Color(0.40, 0.75, 0.95))    # topo do arranhador
	_make_yarn(Vector3(4.05, 1.36, -4.30), Color(0.98, 0.80, 0.30))  # parapeito da janela

func _process(delta: float) -> void:
	_time += delta
	for i in range(yarn_meshes.size()):
		var holder := yarn_meshes[i]
		if is_instance_valid(holder) and holder.visible:
			holder.rotation.y += delta * 1.8
			holder.position.y += sin(_time * 2.6 + i * 2.1) * delta * 0.10
	if _water_top:
		_water_top.position.y = _water_top_y + sin(_time * 1.8) * 0.006
	if _tv_mat:
		_tv_mat.emission_energy_multiplier = 0.75 + sin(_time * 7.0) * 0.03
	if _bulb_mat:
		_bulb_mat.emission_energy_multiplier = 1.35 + sin(_time * 2.4) * 0.25
	if _clock_hand:
		_clock_hand.rotation.x -= delta * TAU / 60.0
	if _plant_top:
		_plant_top.rotation.z = sin(_time * 0.9) * 0.018
		_plant_top.rotation.x = cos(_time * 0.7) * 0.014
	for i in range(_curtains.size()):
		_curtains[i].rotation.x = sin(_time * 1.1 + i * 1.7) * 0.022
		_curtains[i].rotation.z = cos(_time * 0.8 + i * 2.3) * 0.010
	if _sheer:
		_sheer.rotation.x = sin(_time * 0.9) * 0.018
	if _fire_light:
		_fire_light.light_energy = 1.05 + sin(_time * 11.0) * 0.10 \
				+ sin(_time * 23.7) * 0.06
	for i in range(_fire_flames.size()):
		var flame := _fire_flames[i]
		flame.scale.y = 1.0 + sin(_time * 9.0 + i * 1.9) * 0.16
		flame.scale.x = 1.0 + cos(_time * 7.3 + i * 2.4) * 0.10
		flame.rotation.z = sin(_time * 5.1 + i * 1.3) * 0.06
	if _caustics_mat:
		_caustics_mat.uv1_offset = Vector3(sin(_time * 0.35) * 0.08,
				cos(_time * 0.27) * 0.08, 0)
	if _tv_light:
		_tv_light.light_energy = 0.38 + sin(_time * 6.3) * 0.045
	if _parrot:
		_parrot.rotation.z = sin(_time * 1.6) * 0.035
		_parrot.position.y = 1.54 + absf(sin(_time * 3.2)) * 0.012
	# Rex: rabo abanando + orelhas balancando (filhos do rex_node, escala 0.40)
	if _rex_tail:
		_rex_tail.rotation.y = sin(_time * 7.0) * 0.55
	for i in range(_rex_ears.size()):
		_rex_ears[i].rotation.z = (0.22 if i == 0 else -0.22) \
				+ sin(_time * 3.1 + i * 1.4) * 0.07
	# Loro: crista e cauda com balanco proprio (cabeca ja bobina no corpo)
	if _parrot_crest:
		_parrot_crest.rotation.z = sin(_time * 2.3) * 0.10
		_parrot_crest.rotation.x = sin(_time * 3.2) * 0.06
	if _parrot_tail:
		_parrot_tail.rotation.x = sin(_time * 1.9) * 0.08
	# Borboletas do quintal: trajetoria em lissajous + asas batendo
	for b in _butterflies:
		var t: float = _time * b["speed"] + b["phase"]
		var center: Vector3 = b["center"]
		var pos := center + Vector3(sin(t) * b["radius"],
				sin(t * 2.7) * 0.22 + sin(_time * 5.0 + b["phase"]) * 0.05,
				cos(t * 0.83) * b["radius"] * 0.72)
		var node: Node3D = b["node"]
		var delta_pos := pos - node.position
		node.position = pos
		if delta_pos.length_squared() > 0.000001:
			node.rotation.y = atan2(delta_pos.x, delta_pos.z)
		var flap := sin(_time * 16.0 + b["phase"] * 3.0) * 0.95
		(b["wing_l"] as Node3D).rotation.z = flap
		(b["wing_r"] as Node3D).rotation.z = -flap

# ===================================================================== v6 ===
# Cenario nivel profissional: assets CC0 (Kenney/KayKit) recoloridos na
# paleta, lareira, hall com escada, jardim de verdade la fora e detalhes
# que vendem vida (poeira na luz, pegadas molhadas, Loro no poleiro...).

func _cc0(parent: Node3D, path: String, pos: Vector3,
		rot_deg := Vector3.ZERO, scale_v := 1.0,
		tint := Color.WHITE, shadow := true) -> Node3D:
	var scene: PackedScene = load("res://assets/cc0/" + path)
	var inst: Node3D = scene.instantiate()
	inst.position = pos
	inst.rotation = Vector3(deg_to_rad(rot_deg.x), deg_to_rad(rot_deg.y),
			deg_to_rad(rot_deg.z))
	inst.scale = Vector3.ONE * scale_v
	parent.add_child(inst)
	var stack: Array[Node] = [inst]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for child in node.get_children():
			stack.append(child)
		if node is MeshInstance3D:
			var mi := node as MeshInstance3D
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON \
					if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if tint != Color.WHITE:
				for surf in range(mi.mesh.get_surface_count()):
					var src := mi.get_surface_override_material(surf)
					if src == null:
						src = mi.mesh.surface_get_material(surf)
					if src is StandardMaterial3D:
						var dup := (src as StandardMaterial3D).duplicate() \
								as StandardMaterial3D
						dup.albedo_color = dup.albedo_color * tint
						dup.roughness = 0.88
						mi.set_surface_override_material(surf, dup)
	return inst


func _cc0_multimesh(path: String, transforms: Array, tint := Color.WHITE,
		override_mat: Material = null) -> void:
	# Muitas copias baratas (cerca, grama, flores) num unico draw call.
	var scene: PackedScene = load("res://assets/cc0/" + path)
	var probe: Node = scene.instantiate()
	var mesh: Mesh = null
	var stack: Array[Node] = [probe]
	while not stack.is_empty() and mesh == null:
		var node: Node = stack.pop_back()
		for child in node.get_children():
			stack.append(child)
		if node is MeshInstance3D:
			mesh = (node as MeshInstance3D).mesh
	probe.queue_free()
	if mesh == null:
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if override_mat:
		mmi.material_override = override_mat
	elif tint != Color.WHITE:
		var src := mesh.surface_get_material(0)
		if src is StandardMaterial3D:
			var dup := (src as StandardMaterial3D).duplicate() as StandardMaterial3D
			dup.albedo_color = dup.albedo_color * tint
			dup.roughness = 0.9
			mmi.material_override = dup
	add_child(mmi)


func _sign(parent: Node3D, text: String, pos: Vector3, rot_y := 0.0,
		color := Color(0.35, 0.24, 0.16)) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 64
	label.pixel_size = 0.0016
	label.modulate = color
	label.outline_size = 10
	label.outline_modulate = Color(1, 0.97, 0.9)
	label.position = pos
	label.rotation.y = deg_to_rad(rot_y)
	label.double_sided = false
	parent.add_child(label)


func _dust(pos: Vector3, extents: Vector3, amount := 90) -> void:
	# Poeirinha dourada flutuando no feixe de sol da janela.
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = 7.0
	p.position = pos
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = extents
	pm.direction = Vector3(-0.35, -0.25, 0.6)
	pm.spread = 32.0
	pm.gravity = Vector3.ZERO
	pm.initial_velocity_min = 0.02
	pm.initial_velocity_max = 0.07
	pm.scale_min = 0.5
	pm.scale_max = 1.4
	pm.color = Color(1.0, 0.88, 0.62, 0.5)
	p.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.02, 0.02)
	var qm := StandardMaterial3D.new()
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.albedo_color = Color(1.0, 0.9, 0.66, 0.55)
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	qm.no_depth_test = false
	quad.material = qm
	p.draw_pass_1 = quad
	add_child(p)


func _build_v6_interior() -> void:
	_v6_beams_and_pendant()
	_v6_fireplace()
	_v6_furniture_cc0()
	_v6_hallway()
	_v6_window_dressing()
	_v6_life_details()


func _v6_beams_and_pendant() -> void:
	# Vigas de madeira no teto (casinha de boneca) + lustre sobre a mesinha.
	var beam_wood := _wood(Color(0.62, 0.48, 0.40), 2.2, 0.6)
	for bz in [-3.55, -0.6]:
		_box(self, Vector3(0, 3.48, bz), Vector3(12.25, 0.16, 0.22), beam_wood)
		for sx in [-1.0, 1.0]:
			_box(self, Vector3(sx * 5.90, 3.26, bz), Vector3(0.24, 0.30, 0.30),
					beam_wood, false, Vector3.ZERO, false)
	# Lustre coral com lampadas quentes
	var px := -1.7
	var pz := -0.6
	_cyl(self, Vector3(px, 3.05, pz), 0.016, 0.016, 0.66, _mat(INK, 0.5),
			false, Vector3.ZERO, false)
	var shade := _emissive(Color(0.97, 0.50, 0.40), 0.55)
	shade.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cyl(self, Vector3(px, 2.62, pz), 0.16, 0.34, 0.30, shade)
	_torus(self, Vector3(px, 2.475, pz), 0.30, 0.345, _fabric(CREAM, 2),
			Vector3(deg_to_rad(90), 0, 0), Vector3(1, 1, 0.5))
	_sphere(self, Vector3(px, 2.52, pz), 0.085,
			_emissive(Color(1.0, 0.86, 0.58), 2.6), Vector3.ONE, Vector3.ZERO, false)
	var pendant_light := OmniLight3D.new()
	pendant_light.position = Vector3(px, 2.35, pz)
	pendant_light.light_color = Color(1.0, 0.80, 0.55)
	pendant_light.light_energy = 0.75
	pendant_light.omni_range = 6.5
	pendant_light.omni_attenuation = 1.1
	add_child(pendant_light)
	# Moldura de parede (picture rail) + paineis nas laterais
	var trim := _mat(CREAM, 0.7)
	_box(self, Vector3(-5.97, 2.72, 0), Vector3(0.06, 0.07, 9.2), trim,
			false, Vector3.ZERO, false)
	_box(self, Vector3(5.97, 2.72, -1.75), Vector3(0.06, 0.07, 5.7), trim,
			false, Vector3.ZERO, false)
	_box(self, Vector3(5.97, 2.72, 3.4), Vector3(0.06, 0.07, 2.4), trim,
			false, Vector3.ZERO, false)
	for i in range(4):
		var pz2 := -3.4 + i * 2.25
		_box(self, Vector3(-5.975, 1.85, pz2), Vector3(0.035, 1.15, 1.7),
				_mat(Color(0.96, 0.90, 0.82), 0.92, "wall", Vector3(1.4, 1.0, 1)),
				false, Vector3.ZERO, false)


func _v6_fireplace() -> void:
	# Lareira de tijolinhos na parede do fundo, com fogo vivo e foto em cima.
	var fx := 0.15
	var fz := -4.30
	var brick := _mat(Color.WHITE, 0.92, "brick", Vector3(1.6, 1.4, 1))
	_box(self, Vector3(fx, 0.78, fz), Vector3(1.78, 1.56, 0.46), brick, true)
	# Boca da lareira (interior escuro + arco)
	_box(self, Vector3(fx, 0.52, fz + 0.02), Vector3(0.92, 0.92, 0.30),
			_mat(Color(0.13, 0.09, 0.08), 0.98), false, Vector3.ZERO, false)
	_torus(self, Vector3(fx, 0.98, fz + 0.245), 0.40, 0.50, brick,
			Vector3.ZERO, Vector3(1, 0.72, 0.5))
	var pillar_mat := _mat(Color(0.78, 0.42, 0.32), 0.92)
	_box(self, Vector3(fx - 0.53, 0.30, fz + 0.245), Vector3(0.14, 0.78, 0.05),
			pillar_mat, false, Vector3.ZERO, false)
	_box(self, Vector3(fx + 0.53, 0.30, fz + 0.245), Vector3(0.14, 0.78, 0.05),
			pillar_mat, false, Vector3.ZERO, false)
	# Lareira de pedra no chao + gradezinha
	_box(self, Vector3(fx, 0.035, fz + 0.55), Vector3(2.0, 0.07, 0.85),
			_mat(Color.WHITE, 0.55, "stone", Vector3(2, 1, 1)), true)
	for i in range(5):
		_cyl(self, Vector3(fx - 0.36 + i * 0.18, 0.30, fz + 0.34), 0.014, 0.014,
				0.52, _mat(Color(0.18, 0.16, 0.17), 0.45), false, Vector3.ZERO, false)
	_cyl(self, Vector3(fx, 0.55, fz + 0.34), 0.016, 0.016, 0.92,
			_mat(Color(0.18, 0.16, 0.17), 0.45), false,
			Vector3(0, 0, deg_to_rad(90)), false)
	# Toras + brasas + chamas animadas
	var log_mat := _wood(Color(0.55, 0.40, 0.32), 0.8, 0.9)
	for data in [[-0.16, 0.20, 18.0], [0.14, 0.20, -14.0], [0.0, 0.32, 6.0]]:
		_cyl(self, Vector3(fx + data[0] * 0.4, data[1] - 0.05, fz + 0.24), 0.075, 0.085, 0.62,
				log_mat, false, Vector3(0, deg_to_rad(data[2]), deg_to_rad(90)),
				false)
	_sphere(self, Vector3(fx, 0.16, fz + 0.32), 0.30,
			_emissive(Color(0.98, 0.42, 0.12), 1.6), Vector3(1.25, 0.35, 0.8),
			Vector3.ZERO, false)
	var flame_data := [
		[0.0, 0.44, 0.26, Color(1.0, 0.48, 0.10)],
		[-0.17, 0.36, 0.19, Color(1.0, 0.60, 0.14)],
		[0.17, 0.38, 0.20, Color(1.0, 0.55, 0.12)],
		[0.0, 0.32, 0.15, Color(1.0, 0.82, 0.34)],
	]
	for data in flame_data:
		var flame := Node3D.new()
		flame.position = Vector3(fx + data[0], 0.22, fz + 0.34)
		add_child(flame)
		_fire_flames.append(flame)
		var cone := CylinderMesh.new()
		cone.top_radius = 0.012
		cone.bottom_radius = data[2] * 0.5
		cone.height = data[1]
		cone.radial_segments = 18
		var fm: StandardMaterial3D = _emissive(data[3], 1.6)
		fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fm.albedo_color.a = 0.60
		_mesh(flame, cone, fm, Vector3(0, data[1] * 0.5, 0),
				Vector3.ZERO, Vector3(1, 1, 0.72), false)
	_fire_light = OmniLight3D.new()
	_fire_light.position = Vector3(fx, 0.75, fz + 0.85)
	_fire_light.light_color = Color(1.0, 0.62, 0.34)
	_fire_light.light_energy = 1.05
	_fire_light.omni_range = 5.5
	_fire_light.omni_attenuation = 1.25
	add_child(_fire_light)
	# Faisquinhas subindo
	var sparks := GPUParticles3D.new()
	sparks.amount = 26
	sparks.lifetime = 1.6
	sparks.position = Vector3(fx, 0.45, fz + 0.36)
	var spm := ParticleProcessMaterial.new()
	spm.direction = Vector3.UP
	spm.spread = 16.0
	spm.gravity = Vector3(0, 0.35, 0)
	spm.initial_velocity_min = 0.35
	spm.initial_velocity_max = 0.7
	spm.scale_min = 0.4
	spm.scale_max = 1.0
	sparks.process_material = spm
	var sq := QuadMesh.new()
	sq.size = Vector2(0.022, 0.022)
	var sqm := StandardMaterial3D.new()
	sqm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sqm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sqm.albedo_color = Color(1.0, 0.72, 0.30, 0.9)
	sqm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sq.material = sqm
	sparks.draw_pass_1 = sq
	add_child(sparks)
	# Manto de madeira + decoracao (radio, plantinha, velas)
	_box(self, Vector3(fx, 1.60, fz + 0.02), Vector3(2.02, 0.09, 0.62),
			_wood(Color(0.72, 0.56, 0.46), 1.4, 0.5), true)
	for sx in [-1.0, 1.0]:
		_box(self, Vector3(fx + sx * 0.82, 1.48, fz + 0.10), Vector3(0.14, 0.18, 0.34),
				_wood(Color(0.62, 0.48, 0.40), 0.8), false, Vector3.ZERO, false)
	_cc0(self, "kenney-furniture/radio.glb", Vector3(fx - 0.78, 1.645, fz + 0.02),
			Vector3(0, 12, 0), 1.05)
	_cc0(self, "kenney-furniture/plantSmall2.glb", Vector3(fx + 0.78, 1.645, fz),
			Vector3.ZERO, 1.7, Color(1.15, 0.98, 0.55))
	for sx in [-1.0, 1.0]:
		_cyl(self, Vector3(fx + sx * 0.42, 1.72, fz + 0.12), 0.035, 0.042, 0.16,
				_mat(CREAM, 0.6), false, Vector3.ZERO, false)
		_sphere(self, Vector3(fx + sx * 0.42, 1.84, fz + 0.12), 0.028,
				_emissive(Color(1.0, 0.80, 0.42), 2.4), Vector3(1, 1.6, 1),
				Vector3.ZERO, false)
	# Foto dos tres gatinhos sobre a lareira (avatares oficiais)
	_box(self, Vector3(fx, 2.32, -4.46), Vector3(1.86, 1.02, 0.07),
			_wood(Color(0.58, 0.44, 0.36), 0.9), false, Vector3.ZERO, false)
	_box(self, Vector3(fx, 2.32, -4.42), Vector3(1.74, 0.90, 0.03),
			_mat(CREAM, 0.9), false, Vector3.ZERO, false)
	var photo_mat := StandardMaterial3D.new()
	photo_mat.albedo_texture = _texture("gatos-foto")
	photo_mat.roughness = 0.65
	_quad(self, Vector3(fx, 2.32, -4.40), Vector2(1.66, 0.83), photo_mat)
	# Cesto de lenha ao lado
	_cyl(self, Vector3(fx - 1.28, 0.24, fz + 0.30), 0.34, 0.28, 0.48,
			_mat(Color.WHITE, 0.95, "sisal", Vector3(4, 2, 1)), true)
	for i in range(4):
		_cyl(self, Vector3(fx - 1.28 + sin(i * 1.9) * 0.13, 0.58,
				fz + 0.30 + cos(i * 1.9) * 0.13), 0.055, 0.06, 0.52, log_mat,
				false, Vector3(deg_to_rad(24), 0, deg_to_rad(i * 40.0)), false)
	# Ferramentas da lareira
	_cyl(self, Vector3(fx + 1.18, 0.42, fz + 0.28), 0.018, 0.018, 0.84,
			_mat(Color(0.22, 0.20, 0.21), 0.4), false, Vector3.ZERO, false)
	_sphere(self, Vector3(fx + 1.18, 0.88, fz + 0.28), 0.045, _mat(MUSTARD, 0.3),
			Vector3.ONE, Vector3.ZERO, false)
	_box(self, Vector3(fx + 1.30, 0.36, fz + 0.28), Vector3(0.035, 0.72, 0.10),
			_mat(Color(0.22, 0.20, 0.21), 0.4), false,
			Vector3(0, 0, deg_to_rad(-9)), false)


func _v6_furniture_cc0() -> void:
	# Poltrona mostarda KayKit no canto de leitura (perto do relogio)
	_cc0(self, "kaykit-furniture/armchair_pillows.gltf", Vector3(3.55, 0, 2.95),
			Vector3(0, 148, 0), 0.62)
	_collide_box(self, Vector3(3.55, 0.45, 2.95), Vector3(1.15, 0.9, 1.0),
			Vector3(0, deg_to_rad(148), 0))
	_cc0(self, "kenney-furniture/lampRoundFloor.glb", Vector3(4.55, 0, 2.15),
			Vector3.ZERO, 1.9)
	# Poltrona rosa Kenney virada para a lareira + mesinha lateral
	_cc0(self, "kenney-furniture/loungeChair.glb", Vector3(-3.05, 0, -2.95),
			Vector3(0, 52, 0), 2.05)
	_collide_box(self, Vector3(-3.05, 0.45, -2.95), Vector3(0.95, 0.9, 0.85),
			Vector3(0, deg_to_rad(52), 0))
	_cc0(self, "kenney-furniture/sideTable.glb", Vector3(-4.72, 0, -2.62),
			Vector3(0, 90, 0), 1.9)
	_collide_cyl(self, Vector3(-4.72, 0.4, -2.62), 0.42, 0.8)
	_cc0(self, "kenney-furniture/plantSmall1.glb", Vector3(-4.72, 0.73, -2.62),
			Vector3.ZERO, 1.5, Color(1.15, 0.98, 0.55))
	# Ursinho de pelucia sentado no sofa
	_cc0(self, "kenney-furniture/bear.glb", Vector3(-4.62, 0.80, -1.62),
			Vector3(0, 96, 0), 1.12)
	# Prateleira decorada KayKit na parede esquerda, sobre o sofa
	_cc0(self, "kaykit-furniture/shelf_B_large_decorated.gltf",
			Vector3(-5.78, 2.02, -0.6), Vector3(0, 90, 0), 0.88)
	# Quadro KayKit na parede direita com a foto dos gatinhos
	_cc0(self, "kaykit-furniture/pictureframe_large_A.gltf",
			Vector3(5.90, 2.05, -2.85), Vector3(0, -90, 0), 0.92)
	var photo_mat := StandardMaterial3D.new()
	photo_mat.albedo_texture = _texture("gatos-foto")
	photo_mat.roughness = 0.65
	_quad(self, Vector3(5.74, 2.05, -2.85), Vector2(0.92, 0.46), photo_mat,
			Vector3(0, deg_to_rad(-90), 0))
	# Cacto KayKit no canto da TV + planta Kenney perto da janela
	_cc0(self, "kaykit-furniture/cactus_medium_A.gltf", Vector3(5.35, 0, -3.75),
			Vector3(0, 20, 0), 0.72)
	_collide_cyl(self, Vector3(5.35, 0.4, -3.75), 0.42, 0.8)
	_cc0(self, "kenney-furniture/pottedPlant.glb", Vector3(0.95, 0, -3.95),
			Vector3.ZERO, 1.75, Color(1.15, 0.98, 0.55))
	# Livros KayKit + bolo na mesinha de centro
	_cc0(self, "kaykit-furniture/book_set.gltf", Vector3(-2.08, 0.60, -0.30),
			Vector3(0, 24, 0), 0.42)
	_cyl(self, Vector3(-1.22, 0.52, -0.34), 0.20, 0.14, 0.09,
			_mat(CREAM, 0.4), false, Vector3.ZERO, false)
	_cc0(self, "kenney-food/cake.glb", Vector3(-1.22, 0.565, -0.34),
			Vector3(0, 15, 0), 0.52)
	_cc0(self, "kenney-food/apple.glb", Vector3(-1.02, 0.48, -0.78),
			Vector3.ZERO, 0.55)
	# Tapete listrado KayKit na entrada do hall
	# Luz azulada da TV piscando de leve
	_tv_light = OmniLight3D.new()
	_tv_light.position = Vector3(4.9, 1.35, -0.6)
	_tv_light.light_color = Color(0.62, 0.78, 1.0)
	_tv_light.light_energy = 0.38
	_tv_light.omni_range = 4.2
	_tv_light.omni_attenuation = 1.2
	add_child(_tv_light)


func _v6_hallway() -> void:
	# Hall alem do arco: escada Kenney subindo, geladeira da cozinha ao fundo.
	var hall := Node3D.new()
	add_child(hall)
	var hall_floor := _mat(Color(0.96, 0.90, 0.84), 0.5, "wood", Vector3(2.2, 2.2, 1))
	_box(hall, Vector3(7.65, -0.05, 1.65), Vector3(3.1, 0.1, 3.6), hall_floor, true)
	var hall_wall := _mat(Color(0.98, 0.92, 0.86), 0.94, "wall", Vector3(2.4, 1.6, 1))
	_box(hall, Vector3(9.25, 2.6, 1.65), Vector3(0.2, 5.2, 3.8), hall_wall, true)
	# Parede norte com passagem do patamar para o quarto (x 7.9..9.2, y 2.6..4.05)
	_box(hall, Vector3(6.95, 1.9, -0.25), Vector3(1.9, 3.8, 0.2), hall_wall, true)
	_box(hall, Vector3(8.55, 1.3, -0.25), Vector3(1.3, 2.6, 0.2), hall_wall, true)
	_box(hall, Vector3(8.55, 4.35, -0.25), Vector3(1.3, 0.6, 0.2), hall_wall, true)
	_box(hall, Vector3(7.65, 1.9, 3.55), Vector3(3.4, 3.8, 0.2), hall_wall, true)
	# Arco de passagem com moldura de madeira
	var arch_wood := _wood(Color(0.66, 0.50, 0.42), 1.0, 0.55)
	for sz in [-1.0, 1.0]:
		_box(self, Vector3(6.02, 1.15, 1.65 + sz * 0.64), Vector3(0.14, 2.3, 0.14),
				arch_wood, false, Vector3.ZERO, false)
	_box(self, Vector3(6.02, 2.34, 1.65), Vector3(0.14, 0.16, 1.42), arch_wood,
			false, Vector3.ZERO, false)
	# Arco aberto: hall/cozinha jogavel no Capitulo 1.
	# Escada subindo para o fundo + corrimao com balaustres
	# Asset: corrida local +X (3.55m), largura -Z (1.54m). RotY +90 sobe
	# para o fundo (-Z) encostada na parede leste do hall.
	_cc0(hall, "kenney-furniture/stairsOpen.glb", Vector3(9.05, 0, 3.45),
			Vector3(0, 90, 0), 1.95, Color(1.02, 0.96, 0.90))
	var rail_wood := _wood(Color(0.60, 0.44, 0.36), 0.9, 0.5)
	for i in range(7):
		var t := float(i) / 6.0
		_cyl(hall, Vector3(7.38, 0.55 + t * 2.15, 3.35 - t * 2.9), 0.030, 0.036,
				0.95, rail_wood, false, Vector3.ZERO, false)
	_cyl(hall, Vector3(7.38, 2.20, 1.90), 0.045, 0.045, 3.90, rail_wood, false,
			Vector3(deg_to_rad(-36), 0, 0), false)
	_sphere(hall, Vector3(7.38, 1.02, 3.42), 0.085, rail_wood)
	_cyl(hall, Vector3(7.38, 0.48, 3.42), 0.055, 0.07, 0.96, rail_wood)
	# Patamar + porta do segundo andar com luz quente vazando
	_box(hall, Vector3(8.28, 2.62, 0.10), Vector3(1.7, 0.14, 0.85),
			_wood(Color(0.78, 0.64, 0.54), 1.2), true)
	# Rampa invisivel sobre os degraus (subida suave e confiavel)
	_collide_box(hall, Vector3(8.28, 1.18, 1.85), Vector3(1.55, 0.12, 3.95),
			Vector3(deg_to_rad(-36.5), 0, 0))
	# Corrimao com colisor (nao cai da escada) + vao livre no patamar
	_collide_box(hall, Vector3(7.38, 1.75, 2.15), Vector3(0.10, 2.6, 2.6),
			Vector3(deg_to_rad(-36.5), 0, 0))
	_box(hall, Vector3(8.55, 4.02, -0.10), Vector3(1.15, 0.12, 0.10),
			arch_wood, false, Vector3.ZERO, false)
	# Cozinha ao fundo do hall: geladeira menta + caixote de cenouras
	_cc0(hall, "kaykit-restaurant/fridge_A_decorated.gltf",
			Vector3(6.85, 0, 2.85), Vector3(0, -90, 0), 0.58)
	_cc0(hall, "kaykit-restaurant/crate_carrots.gltf",
			Vector3(8.35, 0, 2.75), Vector3(0, 18, 0), 0.34)
	_collide_box(hall, Vector3(6.85, 0.85, 2.85), Vector3(0.85, 1.7, 0.85))
	_collide_box(hall, Vector3(8.35, 0.25, 2.75), Vector3(0.55, 0.5, 0.55))
	var hall_rug := _cc0(hall, "kaykit-furniture/rug_rectangle_stripes_A.gltf",
			Vector3(7.05, 0.012, 1.65), Vector3(0, 90, 0), 0.62, Color.WHITE, false)
	hall_rug.scale.y = 0.30
	# Arandela do hall + quadro pequeno
	_sphere(hall, Vector3(9.10, 2.55, 1.65), 0.11,
			_emissive(Color(1.0, 0.84, 0.56), 1.9), Vector3(0.7, 1.2, 1),
			Vector3.ZERO, false)
	var hall_light := OmniLight3D.new()
	hall_light.position = Vector3(7.8, 2.6, 1.65)
	hall_light.light_color = Color(1.0, 0.82, 0.58)
	hall_light.light_energy = 0.95
	hall_light.omni_range = 6.0
	hall_light.omni_attenuation = 1.05
	hall.add_child(hall_light)
	_box(hall, Vector3(9.12, 1.85, 0.55), Vector3(0.06, 0.85, 0.68),
			_wood(Color(0.58, 0.44, 0.36), 0.8), false, Vector3.ZERO, false)
	var photo_mat := StandardMaterial3D.new()
	photo_mat.albedo_texture = _texture("gatos-foto")
	photo_mat.roughness = 0.65
	_quad(hall, Vector3(9.08, 1.85, 0.55), Vector2(0.62, 0.31), photo_mat,
			Vector3(0, deg_to_rad(-90), 0))


func _v6_window_dressing() -> void:
	# Cortina de voil translucida + feixe de sol com poeira dourada.
	_sheer = Node3D.new()
	_sheer.position = Vector3(2.9, 2.88, -4.42)
	add_child(_sheer)
	var sheer_mat := StandardMaterial3D.new()
	sheer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sheer_mat.albedo_color = Color(1.0, 0.96, 0.90, 0.15)
	sheer_mat.albedo_texture = _texture("weave")
	sheer_mat.uv1_scale = Vector3(10, 6, 1)
	sheer_mat.roughness = 0.95
	sheer_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in range(5):
		var seg := _quad(_sheer, Vector3(-1.16 + i * 0.58, -0.82,
				sin(i * 1.8) * 0.05), Vector2(0.62, 1.66), sheer_mat,
				Vector3(0, sin(i * 1.8) * 0.16, 0))
		seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Feixe volumetrico fake: dois planos aditivos ao longo do sol
	var shaft_mat := StandardMaterial3D.new()
	shaft_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shaft_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shaft_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	shaft_mat.albedo_color = Color(1.0, 0.82, 0.52, 0.021)
	shaft_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	shaft_mat.no_depth_test = false
	var shaft := Node3D.new()
	shaft.position = Vector3(2.35, 1.55, -3.15)
	shaft.rotation = Vector3(deg_to_rad(38), deg_to_rad(-14), 0)
	add_child(shaft)
	_quad(shaft, Vector3.ZERO, Vector2(2.7, 3.6), shaft_mat)
	_quad(shaft, Vector3.ZERO, Vector2(2.7, 3.6), shaft_mat,
			Vector3(0, deg_to_rad(90), 0))
	_dust(Vector3(2.2, 1.45, -3.2), Vector3(1.25, 0.85, 1.15), 110)
	# Mancha de sol quente no piso (reforca a leitura da luz)
	var patch_mat := StandardMaterial3D.new()
	patch_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	patch_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	patch_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	patch_mat.albedo_color = Color(1.0, 0.80, 0.50, 0.045)
	var patch := _quad(self, Vector3(1.55, 0.012, -2.45), Vector2(2.9, 2.3),
			patch_mat, Vector3(deg_to_rad(-90), 0, deg_to_rad(16)))
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _v6_life_details() -> void:
	# Loro no poleiro perto da janela (a testemunha do Capitulo 1!)
	var perch := Node3D.new()
	perch.position = Vector3(1.08, 0, -3.22)
	add_child(perch)
	_cyl(perch, Vector3(0, 0.05, 0), 0.30, 0.34, 0.10, _wood(Color(0.62, 0.48, 0.40)))
	_cyl(perch, Vector3(0, 0.78, 0), 0.035, 0.045, 1.46,
			_wood(Color(0.66, 0.52, 0.44)))
	_cyl(perch, Vector3(0, 1.52, 0), 0.032, 0.032, 0.85,
			_wood(Color(0.72, 0.58, 0.48)), false, Vector3(0, 0, deg_to_rad(90)))
	for sx in [-1.0, 1.0]:
		_sphere(perch, Vector3(sx * 0.44, 1.52, 0), 0.055, _mat(MUSTARD, 0.35),
				Vector3.ONE, Vector3.ZERO, false)
	_box(perch, Vector3(0.16, 1.34, 0.05), Vector3(0.34, 0.035, 0.05),
			_wood(Color(0.66, 0.52, 0.44)), false, Vector3.ZERO, false)
	_cyl(perch, Vector3(0.30, 1.40, 0.10), 0.09, 0.06, 0.09, _mat(CORAL, 0.5),
			false, Vector3.ZERO, false)
	_collide_cyl(perch, Vector3(0, 0.75, 0), 0.30, 1.5)
	_parrot = _cc0(perch, "kenney-pets/animal-parrot.glb", Vector3(-0.05, 1.54, 0),
			Vector3(0, 24, 0), 0.26)
	_box(perch, Vector3(0, 0.20, 0.36), Vector3(0.44, 0.20, 0.035),
			_wood(Color(0.92, 0.80, 0.66), 0.8), false, Vector3.ZERO, false)
	_sign(perch, "Loro", Vector3(0, 0.20, 0.40))
	parrot_node = _parrot
	_detail_parrot()
	# Pegadas molhadas do aquario ate a porta (pista do Bolha!)
	var paw_tex := _texture("paw")
	var trail := [
		Vector3(2.75, 0, -3.05), Vector3(2.30, 0, -2.70), Vector3(1.85, 0, -2.95),
		Vector3(1.40, 0, -2.55), Vector3(0.95, 0, -2.80), Vector3(0.50, 0, -2.35),
		Vector3(0.05, 0, -2.55), Vector3(-0.45, 0, -2.10), Vector3(-0.95, 0, -2.30),
		Vector3(-1.45, 0, -1.85), Vector3(-2.00, 0, -1.55), Vector3(-2.60, 0, -1.05),
		Vector3(-3.20, 0, -0.45), Vector3(-3.80, 0, 0.25), Vector3(-4.35, 0, 1.05),
		Vector3(-4.85, 0, 1.85), Vector3(-5.30, 0, 2.45),
	]
	for i in range(trail.size()):
		var fade := 1.0 - float(i) / float(trail.size()) * 0.75
		var pm := StandardMaterial3D.new()
		pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pm.albedo_texture = paw_tex
		pm.albedo_color = Color(0.42, 0.60, 0.72, 0.55 * fade)
		pm.render_priority = 2
		pm.roughness = 0.15
		pm.metallic_specular = 0.9
		var side := 0.09 if i % 2 == 0 else -0.09
		var p: Vector3 = trail[i]
		var nxt: Vector3 = trail[mini(i + 1, trail.size() - 1)]
		var yaw := atan2(nxt.x - p.x, nxt.z - p.z)
		_quad(self, Vector3(p.x + side, 0.014, p.z), Vector2(0.23, 0.23), pm,
				Vector3(deg_to_rad(-90), 0, -yaw))
	# Espinha de peixe como pista ao pe do aquario
	_cc0(self, "kenney-food/fish-bones.glb", Vector3(3.55, 0.02, -3.28),
			Vector3(0, 42, 0), 0.42)
	# Causticas animadas no cascalho do aquario
	_caustics_mat = StandardMaterial3D.new()
	_caustics_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_caustics_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_caustics_mat.albedo_texture = _texture("caustics")
	_caustics_mat.uv1_scale = Vector3(2.2, 1.2, 1)
	_caustics_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_quad(self, Vector3(2.9, 0.985, -3.80), Vector2(1.66, 0.52), _caustics_mat,
			Vector3(deg_to_rad(-90), 0, 0))
	# Cesto de brinquedos dos gatos
	var basket := Node3D.new()
	basket.position = Vector3(-3.62, 0, 3.72)
	add_child(basket)
	_cyl(basket, Vector3(0, 0.22, 0), 0.40, 0.32, 0.44,
			_mat(Color.WHITE, 0.95, "sisal", Vector3(5, 2, 1)), true)
	_torus(basket, Vector3(0, 0.44, 0), 0.34, 0.41,
			_mat(Color(0.72, 0.56, 0.40), 0.9), Vector3(deg_to_rad(90), 0, 0),
			Vector3(1, 1, 0.6))
	var toy_colors := [CORAL, TEAL_LIGHT, MUSTARD, Color(0.62, 0.48, 0.90)]
	for i in range(5):
		var a := i * TAU / 5.0
		_sphere(basket, Vector3(cos(a) * 0.18, 0.47 + (i % 2) * 0.07,
				sin(a) * 0.18), 0.115, _fabric(toy_colors[i % 4], 3))
	# Ratinho de brinquedo + varinha com pena no chao
	var mouse := Node3D.new()
	mouse.position = Vector3(-2.85, 0.07, 3.30)
	mouse.rotation.y = deg_to_rad(-35)
	add_child(mouse)
	toy_mouse = mouse
	_sphere(mouse, Vector3.ZERO, 0.11, _fabric(Color(0.62, 0.60, 0.64), 3),
			Vector3(1.35, 0.8, 0.9))
	for sx in [-1.0, 1.0]:
		_sphere(mouse, Vector3(0.10, 0.085, sx * 0.065), 0.045,
				_fabric(Color(0.98, 0.72, 0.80), 2), Vector3(1, 1, 0.45),
				Vector3.ZERO, false)
		_sphere(mouse, Vector3(0.145, 0.03, sx * 0.04), 0.018, _mat(INK, 0.4),
				Vector3.ONE, Vector3.ZERO, false)
	_sphere(mouse, Vector3(0.16, 0.0, 0), 0.025, _mat(Color(0.98, 0.62, 0.72), 0.6),
			Vector3.ONE, Vector3.ZERO, false)
	_cyl(mouse, Vector3(-0.24, 0.01, 0.05), 0.012, 0.006, 0.30,
			_fabric(Color(0.98, 0.72, 0.80), 2), false,
			Vector3(0, 0, deg_to_rad(96)), false)
	# Bolinha de brincar (movel: da pra bater e perseguir)
	var ball := Node3D.new()
	ball.position = Vector3(-2.05, 0.14, 3.65)
	add_child(ball)
	toy_ball = ball
	_sphere(ball, Vector3.ZERO, 0.14, _fabric(CORAL, 3))
	_torus(ball, Vector3.ZERO, 0.105, 0.145, _fabric(CREAM, 2),
			Vector3(deg_to_rad(90), 0, 0))
	_torus(ball, Vector3.ZERO, 0.105, 0.145, _fabric(TEAL_LIGHT, 2),
			Vector3(0, deg_to_rad(90), 0))
	# Tunel de brincar coral
	var tunnel := Node3D.new()
	tunnel.position = Vector3(0.45, 0, 3.90)
	tunnel.rotation.y = deg_to_rad(-12)
	add_child(tunnel)
	var tunnel_mat := _fabric(CORAL.lightened(0.08), 4)
	tunnel_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Cilindro aberto nas pontas (tunel de verdade, da pra atravessar)
	var tube := CylinderMesh.new()
	tube.top_radius = 0.36
	tube.bottom_radius = 0.36
	tube.height = 1.25
	tube.radial_segments = 36
	tube.cap_top = false
	tube.cap_bottom = false
	_mesh(tunnel, tube, tunnel_mat, Vector3(0, 0.34, 0),
			Vector3(0, 0, deg_to_rad(90)))
	for sz in [-1.0, 1.0]:
		_collide_box(tunnel, Vector3(0, 0.34, sz * 0.35),
				Vector3(1.25, 0.68, 0.08))
	for sx in [-1.0, 1.0]:
		_torus(tunnel, Vector3(sx * 0.62, 0.34, 0), 0.30, 0.375,
				_fabric(CREAM, 3), Vector3(0, deg_to_rad(90), 0))
	# Almofadas de chao perto da lareira
	_pillow(self, Vector3(-0.85, 0.045, -2.85), Vector3(0.72, 0.26, 0.72),
			_fabric(MUSTARD, 3), Vector3(0, deg_to_rad(14), 0))
	_pillow(self, Vector3(0.55, 0.045, -2.72), Vector3(0.72, 0.26, 0.72),
			_fabric(TEAL_LIGHT, 3), Vector3(0, deg_to_rad(-10), 0))
	# Vaporzinho da caneca na mesinha
	var steam := GPUParticles3D.new()
	steam.amount = 14
	steam.lifetime = 2.2
	steam.position = Vector3(-1.32, 0.66, -0.82)
	var stm := ParticleProcessMaterial.new()
	stm.direction = Vector3.UP
	stm.spread = 14.0
	stm.gravity = Vector3(0, 0.12, 0)
	stm.initial_velocity_min = 0.10
	stm.initial_velocity_max = 0.20
	stm.scale_min = 0.5
	stm.scale_max = 1.3
	steam.process_material = stm
	var stq := QuadMesh.new()
	stq.size = Vector2(0.07, 0.07)
	var stqm := StandardMaterial3D.new()
	stqm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	stqm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	stqm.albedo_color = Color(1, 1, 1, 0.20)
	stqm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	stq.material = stqm
	steam.draw_pass_1 = stq
	add_child(steam)


func _build_v6_exterior() -> void:
	# Jardim de verdade la fora: gramado, cerca branca, arvores, casinha do
	# Rex, casas vizinhas e fachada com telhado/chamine fumegando.
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	# Gramado em volta da casa (diorama)
	var lawn := _mat(Color(0.86, 0.98, 0.62), 0.96, "grass", Vector3(11, 9, 1))
	_box(self, Vector3(0, -0.34, -0.5), Vector3(36, 0.28, 27), lawn,
			false, Vector3.ZERO, false)
	_collide_box(self, Vector3(0, -0.34, -0.5), Vector3(36, 0.28, 27))
	# Cerca com colisor (quintal jogavel, ninguem foge da aventura)
	_collide_box(self, Vector3(0, 0.35, -9.0), Vector3(20.6, 1.3, 0.18))
	_collide_box(self, Vector3(0, 0.35, 7.2), Vector3(20.6, 1.3, 0.18))
	_collide_box(self, Vector3(-10.2, 0.35, -0.9), Vector3(0.18, 1.3, 16.4))
	_collide_box(self, Vector3(10.2, 0.35, -0.9), Vector3(0.18, 1.3, 16.4))
	# Degrau da portinha para o gramado (lado de fora)
	_box(self, Vector3(-6.55, -0.10, 2.6), Vector3(0.55, 0.20, 0.95),
			_mat(Color.WHITE, 0.8, "stone", Vector3(1, 1, 1)), true)
	_box(self, Vector3(0, -0.52, -0.5), Vector3(36.6, 0.12, 27.6),
			_mat(Color(0.45, 0.34, 0.24), 0.98), false, Vector3.ZERO, false)
	# Fundacao de pedra da casa
	_box(self, Vector3(0, -0.24, 0), Vector3(12.75, 0.30, 9.75),
			_mat(Color.WHITE, 0.8, "stone", Vector3(6, 1, 1)), false,
			Vector3.ZERO, false)
	# Fachada: siding verde-salvia atras e nas laterais + cantoneiras
	var siding := _mat(Color.WHITE, 0.9, "siding", Vector3(7, 2.2, 1))
	_box(self, Vector3(-2.35, 1.7, -4.78), Vector3(7.75, 3.45, 0.14), siding,
			false, Vector3.ZERO, false)
	_box(self, Vector3(5.35, 1.7, -4.78), Vector3(1.75, 3.45, 0.14), siding,
			false, Vector3.ZERO, false)
	_box(self, Vector3(2.9, 0.55, -4.78), Vector3(3.15, 1.2, 0.14), siding,
			false, Vector3.ZERO, false)
	_box(self, Vector3(2.9, 3.12, -4.78), Vector3(3.15, 0.62, 0.14), siding,
			false, Vector3.ZERO, false)
	_box(self, Vector3(-6.28, 1.7, -1.225), Vector3(0.14, 3.45, 6.95), siding,
			false, Vector3.ZERO, false)
	_box(self, Vector3(-6.28, 1.7, 3.825), Vector3(0.14, 3.45, 1.75), siding,
			false, Vector3.ZERO, false)
	_box(self, Vector3(-6.28, 2.03, 2.6), Vector3(0.14, 2.82, 0.7), siding,
			false, Vector3.ZERO, false)
	_box(self, Vector3(6.28, 1.7, -1.85), Vector3(0.14, 3.45, 5.9), siding,
			false, Vector3.ZERO, false)
	_box(self, Vector3(6.28, 1.7, 3.5), Vector3(0.14, 3.45, 2.5), siding,
			false, Vector3.ZERO, false)
	# Anexo do hall por fora (siding + telhadinho)
	_box(self, Vector3(9.42, 1.9, 1.65), Vector3(0.14, 3.85, 3.95), siding,
			false, Vector3.ZERO, false)
	_box(self, Vector3(7.85, 1.9, -0.42), Vector3(3.3, 3.85, 0.14), siding,
			false, Vector3.ZERO, false)
	_box(self, Vector3(7.85, 1.9, 3.72), Vector3(3.3, 3.85, 0.14), siding,
			false, Vector3.ZERO, false)
	var trim := _mat(CREAM, 0.7)
	for cx in [-6.28, 6.28]:
		_box(self, Vector3(cx, 1.7, -4.78), Vector3(0.20, 3.5, 0.20), trim,
				false, Vector3.ZERO, false)
	# Telhado inclinado sobre a parte de tras + beiral + forro com vigas
	var roof_mat := _mat(Color.WHITE, 0.9, "shingle", Vector3(8, 3, 1))
	var roof := _box(self, Vector3(0, 4.06, -3.72), Vector3(13.1, 0.15, 3.95),
			roof_mat, false, Vector3(deg_to_rad(-15.5), 0, 0))
	roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_box(self, Vector3(0, 3.94, -3.72), Vector3(12.5, 0.06, 3.75),
			_mat(CREAM, 0.92), false, Vector3(deg_to_rad(-15.5), 0, 0), false)
	# Fechamento dos vaos entre parede/telhado (sem triangulo de ceu)
	_box(self, Vector3(0, 3.62, -4.66), Vector3(12.45, 0.55, 0.16), siding,
			false, Vector3.ZERO, false)
	for sx in [-1.0, 1.0]:
		_box(self, Vector3(sx * 6.22, 3.92, -3.72), Vector3(0.16, 0.62, 3.95),
				siding, false, Vector3(deg_to_rad(-15.5), 0, 0), false)
	_box(self, Vector3(0, 4.62, -2.02), Vector3(13.15, 0.20, 0.30),
			_wood(Color(0.58, 0.42, 0.36), 2.0, 0.7), false, Vector3.ZERO, false)
	_box(self, Vector3(7.85, 4.02, 1.65), Vector3(3.7, 0.14, 4.4), roof_mat,
			false, Vector3(0, 0, deg_to_rad(-7)))
	# Chamine de tijolos com fumacinha
	var brick := _mat(Color.WHITE, 0.92, "brick", Vector3(1.2, 2.4, 1))
	_box(self, Vector3(0.15, 4.55, -4.55), Vector3(0.72, 1.9, 0.72), brick)
	_box(self, Vector3(0.15, 5.54, -4.55), Vector3(0.92, 0.14, 0.92),
			_mat(Color.WHITE, 0.7, "stone", Vector3(1, 1, 1)), false)
	var smoke := GPUParticles3D.new()
	smoke.amount = 22
	smoke.lifetime = 4.5
	smoke.position = Vector3(0.15, 5.70, -4.55)
	var smm := ParticleProcessMaterial.new()
	smm.direction = Vector3(0.35, 1, 0.1)
	smm.spread = 12.0
	smm.gravity = Vector3(0, 0.22, 0)
	smm.initial_velocity_min = 0.35
	smm.initial_velocity_max = 0.6
	smm.scale_min = 1.2
	smm.scale_max = 3.2
	smoke.process_material = smm
	var smq := QuadMesh.new()
	smq.size = Vector2(0.34, 0.34)
	var smqm := StandardMaterial3D.new()
	smqm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smqm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smqm.albedo_color = Color(1, 1, 1, 0.30)
	smqm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	smq.material = smqm
	smoke.draw_pass_1 = smq
	add_child(smoke)
	# Janela por fora: venezianas teal, floreira e toldinho listrado
	for sx in [-1.0, 1.0]:
		var shutter := Node3D.new()
		shutter.position = Vector3(2.9 + sx * 1.95, 1.95, -4.90)
		add_child(shutter)
		_box(shutter, Vector3.ZERO, Vector3(0.62, 1.78, 0.06), _mat(TEAL, 0.75),
				false, Vector3.ZERO, false)
		for i in range(7):
			_box(shutter, Vector3(0, -0.72 + i * 0.24, -0.045),
					Vector3(0.52, 0.09, 0.03), _mat(TEAL.darkened(0.16), 0.8),
					false, Vector3(deg_to_rad(28), 0, 0), false)
	_box(self, Vector3(2.9, 1.02, -5.02), Vector3(2.9, 0.30, 0.42),
			_wood(Color(0.66, 0.50, 0.42), 1.4, 0.7), false)
	var awning_mat := _mat(Color.WHITE, 0.92, "curtain", Vector3(3.2, 1.0, 1))
	awning_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_box(self, Vector3(2.9, 3.02, -5.22), Vector3(3.7, 0.09, 1.05), awning_mat,
			false, Vector3(deg_to_rad(24), 0, 0))
	for sx in [-1.0, 1.0]:
		_cyl(self, Vector3(2.9 + sx * 1.65, 2.78, -5.05), 0.025, 0.025, 0.85,
				_wood(Color(0.55, 0.42, 0.34)), false,
				Vector3(deg_to_rad(52), 0, 0), false)

	# ---- Cerca branca de ripas (picket) em volta do quintal, com portao
	var fence_mat := _mat(Color(0.99, 0.97, 0.92), 0.75)
	var picket := BoxMesh.new()
	picket.size = Vector3(0.105, 1.02, 0.035)
	var tip := CylinderMesh.new()
	tip.top_radius = 0.001
	tip.bottom_radius = 0.075
	tip.height = 0.14
	tip.radial_segments = 4
	var picket_xforms: Array = []
	var tip_xforms: Array = []
	var rail_runs: Array = []
	# [inicio, fim] de cada trecho reto da cerca
	var runs := [
		[Vector3(-10.2, 0, -9.0), Vector3(10.2, 0, -9.0)],
		[Vector3(-10.2, 0, 7.2), Vector3(-1.15, 0, 7.2)],
		[Vector3(1.15, 0, 7.2), Vector3(10.2, 0, 7.2)],
		[Vector3(-10.2, 0, -9.0), Vector3(-10.2, 0, 7.2)],
		[Vector3(10.2, 0, -9.0), Vector3(10.2, 0, 7.2)],
	]
	for run in runs:
		var a: Vector3 = run[0]
		var b: Vector3 = run[1]
		var length := a.distance_to(b)
		var dir := (b - a) / length
		var yaw := atan2(dir.x, dir.z) - PI * 0.5
		var count := int(length / 0.24)
		for i in range(count + 1):
			var pos := a + dir * (float(i) * 0.24)
			picket_xforms.append(Transform3D(Basis(Vector3.UP, yaw),
					Vector3(pos.x, 0.31, pos.z)))
			tip_xforms.append(Transform3D(
					Basis(Vector3.UP, yaw + PI * 0.25),
					Vector3(pos.x, 0.89, pos.z)))
		rail_runs.append([a, b, yaw, length])
	for pair in [[picket, picket_xforms], [tip, tip_xforms]]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = pair[0]
		mm.instance_count = pair[1].size()
		for i in range(pair[1].size()):
			mm.set_instance_transform(i, pair[1][i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.material_override = fence_mat
		add_child(mmi)
	for run in rail_runs:
		var mid: Vector3 = (run[0] + run[1]) * 0.5
		for ry in [-0.02, 0.52]:
			_box(self, Vector3(mid.x, ry, mid.z),
					Vector3(run[3], 0.09, 0.04), fence_mat, false,
					Vector3(0, -run[2], 0), false)
	_cc0(self, "kenney-nature/fence_gate.glb", Vector3(0, -0.20, 7.2),
			Vector3.ZERO, 2.6, Color(1.05, 0.98, 0.90))
	# Caminho de pedras do portao ate a casa + trilha no quintal
	for i in range(6):
		_cc0(self, "kenney-suburban/path-stones-long.glb",
				Vector3(sin(i * 1.3) * 0.14, -0.17, 6.55 - i * 0.52),
				Vector3(0, sin(i * 2.1) * 9.0, 0), 3.6, Color.WHITE, false)
	for i in range(5):
		_cyl(self, Vector3(1.4 + i * 1.05, -0.175, -5.85 - sin(i * 1.1) * 0.3),
				0.42, 0.46, 0.06, _mat(Color.WHITE, 0.8, "stone", Vector3(1, 1, 1)),
				false, Vector3.ZERO, false)

	# ---- Arvores, arbustos, flores e touceiras. O colormap Kenney puxa
	# para ciano/menta; o tint corta o azul e esquenta o verde (anti-ciano).
	var leaf_tint := Color(1.20, 1.02, 0.42)
	_cc0(self, "kenney-nature/tree_oak.glb", Vector3(-7.6, -0.20, -7.2),
			Vector3(0, 24, 0), 3.4, leaf_tint)
	_cc0(self, "kenney-nature/tree_default.glb", Vector3(8.7, -0.20, -6.0),
			Vector3(0, -18, 0), 2.7, leaf_tint)
	_cc0(self, "kenney-nature/tree_pineRoundA.glb", Vector3(-8.8, -0.20, -1.5),
			Vector3.ZERO, 2.9, leaf_tint)
	_cc0(self, "kenney-nature/tree_oak.glb", Vector3(-8.4, -0.20, 4.6),
			Vector3(0, 70, 0), 2.8, leaf_tint)
	_cc0(self, "kenney-nature/tree_default.glb", Vector3(8.9, -0.20, 5.2),
			Vector3(0, 40, 0), 2.3, leaf_tint)
	for tree_pos in [Vector3(-7.6, 0, -7.2), Vector3(8.7, 0, -6.0),
			Vector3(-8.8, 0, -1.5), Vector3(-8.4, 0, 4.6), Vector3(8.9, 0, 5.2)]:
		_collide_cyl(self, tree_pos + Vector3(0, 0.8, 0), 0.34, 2.0)
	var bush_xforms: Array = []
	for bx in [-5.4, -3.6, -1.8, 0.2, 5.6, 7.2]:
		bush_xforms.append(Transform3D(
				Basis(Vector3.UP, rng.randf() * TAU).scaled(
						Vector3.ONE * rng.randf_range(1.25, 1.7)),
				Vector3(bx, -0.20, -5.55)))
	for i in range(10):
		bush_xforms.append(Transform3D(
				Basis(Vector3.UP, rng.randf() * TAU).scaled(
						Vector3.ONE * rng.randf_range(1.1, 1.7)),
				Vector3(rng.randf_range(-9.4, 9.4), -0.20,
						rng.randf_range(-8.4, -6.4))))
	var bush_tints := [Color(1.42, 1.05, 0.30), Color(1.22, 1.10, 0.36),
			Color(1.55, 0.98, 0.26)]
	for bt in range(3):
		var subset: Array = []
		for bi in range(bush_xforms.size()):
			if bi % 3 == bt:
				subset.append(bush_xforms[bi])
		_cc0_multimesh("kenney-nature/plant_bushDetailed.glb", subset,
				bush_tints[bt])
	# Canteiros de flores sob a janela e ao longo da cerca
	var flower_paths := ["kenney-nature/flower_redA.glb",
			"kenney-nature/flower_purpleA.glb", "kenney-nature/flower_yellowA.glb"]
	for f in range(3):
		var xforms: Array = []
		for i in range(26):
			var in_bed := i < 16
			xforms.append(Transform3D(
					Basis(Vector3.UP, rng.randf() * TAU).scaled(
							Vector3.ONE * rng.randf_range(1.05, 1.55)),
					Vector3(rng.randf_range(1.1, 4.8) if in_bed
							else rng.randf_range(-9.2, 9.2), -0.20,
							rng.randf_range(-5.75, -5.15) if in_bed
							else rng.randf_range(-8.6, -8.1))))
		_cc0_multimesh(flower_paths[f], xforms, Color(1.30, 1.0, 0.42))
	var grass_xforms: Array = []
	for i in range(90):
		var gx := rng.randf_range(-10.0, 10.0)
		var gz := rng.randf_range(-8.8, 6.9)
		if absf(gx) < 6.7 and gz > -5.3 and gz < 5.1:
			continue
		grass_xforms.append(Transform3D(
				Basis(Vector3.UP, rng.randf() * TAU).scaled(
						Vector3.ONE * rng.randf_range(0.95, 1.6)),
				Vector3(gx, -0.20, gz)))
	_cc0_multimesh("kenney-nature/grass_large.glb", grass_xforms, Color(1.45, 1.08, 0.34))
	# Floreiras, toco, pedras e cogumelos
	_cc0(self, "kenney-suburban/planter.glb", Vector3(1.85, 1.10, -5.02),
			Vector3.ZERO, 2.2, leaf_tint)
	_cc0(self, "kenney-suburban/planter.glb", Vector3(3.95, 1.10, -5.02),
			Vector3.ZERO, 2.2, leaf_tint)
	_cc0(self, "kenney-nature/stump_roundDetailed.glb", Vector3(-6.9, -0.20, -6.1),
			Vector3(0, 30, 0), 2.1, Color(1.0, 0.95, 0.88))
	_cc0(self, "kenney-nature/rock_largeA.glb", Vector3(-8.9, -0.20, -5.6),
			Vector3(0, 50, 0), 1.7)
	_cc0(self, "kenney-nature/rock_largeA.glb", Vector3(9.3, -0.20, -3.4),
			Vector3(0, -25, 0), 1.35)
	_cc0(self, "kenney-nature/mushroom_red.glb", Vector3(-7.15, -0.20, -5.75),
			Vector3.ZERO, 1.6)
	_cc0(self, "kenney-nature/mushroom_red.glb", Vector3(-6.65, -0.20, -6.45),
			Vector3(0, 60, 0), 1.15)

	# ---- Casinha do Rex com o proprio Rex de guarda
	var dog := Node3D.new()
	dog.position = Vector3(5.75, -0.20, -7.05)
	dog.rotation.y = deg_to_rad(-14)
	add_child(dog)
	_box(dog, Vector3(0, 0.42, 0), Vector3(1.25, 0.84, 1.15),
			_wood(Color(0.84, 0.68, 0.54), 1.2, 0.75), false)
	for sx in [-1.0, 1.0]:
		_box(dog, Vector3(sx * 0.34, 1.02, 0), Vector3(0.82, 0.09, 1.38),
				_mat(Color.WHITE, 0.9, "shingle", Vector3(1.6, 1.6, 1)), false,
				Vector3(0, 0, sx * deg_to_rad(-34)))
	_box(dog, Vector3(0, 0.40, 0.585), Vector3(0.56, 0.62, 0.04),
			_mat(Color(0.16, 0.11, 0.10), 0.98), false, Vector3.ZERO, false)
	_torus(dog, Vector3(0, 0.62, 0.60), 0.24, 0.32,
			_wood(Color(0.70, 0.54, 0.44), 0.8), Vector3.ZERO, Vector3(1, 1, 0.5))
	_box(dog, Vector3(0, 0.94, 0.60), Vector3(0.62, 0.20, 0.05),
			_wood(Color(0.92, 0.80, 0.66), 0.8), false, Vector3.ZERO, false)
	_sign(dog, "REX", Vector3(0, 0.94, 0.64))
	_collide_box(dog, Vector3(0, 0.55, 0), Vector3(1.35, 1.25, 1.25))
	rex_node = _cc0(dog, "kenney-pets/animal-dog.glb", Vector3(0.15, 0, 1.15),
			Vector3(0, 14, 0), 0.40)
	_detail_rex()
	_cyl(dog, Vector3(-0.55, 0.07, 1.05), 0.20, 0.15, 0.14, _mat(CORAL, 0.5),
			false, Vector3.ZERO, false)
	# Ossinho no gramado
	var bone := Node3D.new()
	bone.position = Vector3(-0.75, 0.05, 1.35)
	bone.rotation.y = deg_to_rad(38)
	dog.add_child(bone)
	_cyl(bone, Vector3.ZERO, 0.035, 0.035, 0.34, _mat(CREAM, 0.7), false,
			Vector3(0, 0, deg_to_rad(90)), false)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_sphere(bone, Vector3(sx * 0.18, 0, sz * 0.05), 0.055, _mat(CREAM, 0.7),
					Vector3.ONE, Vector3.ZERO, false)

	# ---- Casas vizinhas ao fundo + nuvens fofas + passarinhos
	_cc0(self, "kenney-suburban/building-type-a.glb", Vector3(-13.5, -0.20, -13.0),
			Vector3(0, 16, 0), 7.0, Color(1.22, 0.94, 0.62), false)
	_cc0(self, "kenney-suburban/building-type-b.glb", Vector3(13.8, -0.20, -14.0),
			Vector3(0, -14, 0), 7.0, Color(1.18, 0.94, 0.70), false)
	_cc0(self, "kenney-suburban/building-type-a.glb", Vector3(1.5, -0.20, -17.5),
			Vector3(0, 4, 0), 8.0, Color(1.22, 0.92, 0.60), false)
	var cloud_mat := _emissive(Color(1, 1, 1), 0.5)
	for cloud in [Vector3(-9, 8.6, -15), Vector3(6.5, 9.6, -16),
			Vector3(12, 7.8, -11), Vector3(-13, 7.4, -9)]:
		_sphere(self, cloud, 1.15, cloud_mat, Vector3(1.7, 0.62, 0.8),
				Vector3.ZERO, false)
		_sphere(self, cloud + Vector3(1.25, 0.28, 0), 0.9, cloud_mat,
				Vector3(1.45, 0.7, 0.8), Vector3.ZERO, false)
		_sphere(self, cloud + Vector3(-1.3, 0.16, 0), 0.8, cloud_mat,
				Vector3(1.35, 0.62, 0.8), Vector3.ZERO, false)
	for i in range(5):
		var bp := Vector3(-6.0 + i * 2.6, 6.4 + sin(i * 1.7) * 0.5, -12.5)
		for sx in [-1.0, 1.0]:
			_box(self, bp + Vector3(sx * 0.16, 0.05, 0), Vector3(0.34, 0.035, 0.09),
					_mat(Color(0.30, 0.34, 0.42), 0.9), false,
					Vector3(0, 0, sx * deg_to_rad(24)), false)
	_build_yard_life()


# ------------------------------------------------- v7: Rex/Loro detalhados
# Detalhes procedurais sobre os Cube Pets Kenney, em coordenadas LOCAIS do
# modelo (frente +Z, corpo ~1.25 de largura); a escala do no (Rex 0.40,
# Loro 0.26) encolhe tudo junto. Sem colisores: so visual.

func _detail_rex() -> void:
	if rex_node == null:
		return
	var fur := _mat(Color(0.62, 0.40, 0.22), 0.92)
	var fur_dark := _mat(Color(0.45, 0.28, 0.16), 0.92)
	var cream := _mat(Color(0.99, 0.93, 0.82), 0.9)
	# Orelhas caidas com interior rosa (nos guardados p/ balanco)
	for sx in [-1.0, 1.0]:
		var ear := Node3D.new()
		ear.position = Vector3(sx * 0.52, 1.52, 0.05)
		ear.rotation.z = -sx * 0.22
		rex_node.add_child(ear)
		_rex_ears.append(ear)
		_capsule(ear, Vector3(sx * 0.10, -0.30, 0), 0.17, 0.72, fur_dark,
				Vector3(0, 0, sx * 0.18), Vector3(1, 1, 0.55))
		_capsule(ear, Vector3(sx * 0.10, -0.32, 0.10), 0.11, 0.52,
				_mat(Color(0.98, 0.72, 0.74), 0.9),
				Vector3(0, 0, sx * 0.18), Vector3(1, 1, 0.4))
	# Focinho creme, nariz brilhante, linguinha e olhos com brilho
	_sphere(rex_node, Vector3(0, 0.98, 0.66), 0.34, cream,
			Vector3(1.05, 0.78, 0.85))
	_sphere(rex_node, Vector3(0, 1.12, 0.92), 0.13, _mat(Color(0.16, 0.12, 0.13), 0.3),
			Vector3(1.15, 0.8, 0.8))
	_sphere(rex_node, Vector3(-0.05, 1.18, 1.02), 0.035,
			_emissive(Color.WHITE, 0.7), Vector3.ONE, Vector3.ZERO, false)
	_box(rex_node, Vector3(0.10, 0.74, 0.84), Vector3(0.20, 0.30, 0.07),
			_mat(Color(0.98, 0.55, 0.62), 0.55), false,
			Vector3(deg_to_rad(14), 0, deg_to_rad(-6)), false)
	for sx in [-1.0, 1.0]:
		_sphere(rex_node, Vector3(sx * 0.30, 1.34, 0.62), 0.115,
				_mat(Color.WHITE, 0.35), Vector3(1, 1.15, 0.55))
		_sphere(rex_node, Vector3(sx * 0.30, 1.33, 0.70), 0.062,
				_mat(Color(0.14, 0.10, 0.10), 0.25), Vector3(1, 1.2, 0.6))
		_sphere(rex_node, Vector3(sx * 0.28, 1.38, 0.75), 0.022,
				_emissive(Color.WHITE, 0.9), Vector3.ONE, Vector3.ZERO, false)
		# Sobrancelha expressiva
		_box(rex_node, Vector3(sx * 0.30, 1.52, 0.64), Vector3(0.24, 0.055, 0.05),
				fur_dark, false, Vector3(0, 0, sx * deg_to_rad(-12)), false)
	# Mancha no flanco + peito creme
	_sphere(rex_node, Vector3(0.62, 0.78, -0.18), 0.34, fur_dark,
			Vector3(0.28, 1, 1.15))
	_sphere(rex_node, Vector3(0, 0.52, 0.58), 0.36, cream,
			Vector3(0.95, 1.05, 0.45))
	# Coleira vermelha com medalha dourada e cravinhos
	var collar := _mat(Color(0.86, 0.16, 0.18), 0.5)
	_torus(rex_node, Vector3(0, 0.66, 0.02), 0.60, 0.72, collar,
			Vector3(deg_to_rad(90), 0, 0), Vector3(1, 1, 0.62))
	for i in range(8):
		var a := i * TAU / 8.0
		_sphere(rex_node, Vector3(cos(a) * 0.66, 0.66, 0.02 + sin(a) * 0.66),
				0.045, _mat(MUSTARD, 0.3), Vector3.ONE, Vector3.ZERO, false)
	_cyl(rex_node, Vector3(0, 0.50, 0.70), 0.13, 0.13, 0.045,
			_mat(Color(0.98, 0.78, 0.30), 0.28), false,
			Vector3(deg_to_rad(90), 0, 0), false)
	_sphere(rex_node, Vector3(0, 0.50, 0.74), 0.055, _mat(CORAL, 0.4),
			Vector3(1, 1, 0.5), Vector3.ZERO, false)
	# Patinhas creme com dedinhos
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_sphere(rex_node, Vector3(sx * 0.25, 0.07, sz * 0.25 + 0.10), 0.20,
					cream, Vector3(1, 0.55, 1.25))
	# Rabo abanando (no guardado p/ animacao) com ponta creme
	_rex_tail = Node3D.new()
	_rex_tail.position = Vector3(0, 0.82, -0.60)
	rex_node.add_child(_rex_tail)
	_capsule(_rex_tail, Vector3(0, 0.28, -0.30), 0.13, 0.85, fur,
			Vector3(deg_to_rad(52), 0, 0))
	_sphere(_rex_tail, Vector3(0, 0.56, -0.56), 0.16, cream)


func _detail_parrot() -> void:
	if parrot_node == null:
		return
	# Crista de tres penas coloridas (no guardado p/ balanco)
	_parrot_crest = Node3D.new()
	_parrot_crest.position = Vector3(0, 1.42, -0.02)
	parrot_node.add_child(_parrot_crest)
	var crest_colors := [Color(0.96, 0.30, 0.32), Color(0.98, 0.72, 0.20),
			Color(0.20, 0.62, 0.92)]
	for i in range(3):
		_capsule(_parrot_crest, Vector3((i - 1) * 0.17, 0.30, -0.04 * absf(i - 1)),
				0.060, 0.46 - absf(i - 1) * 0.10,
				_mat(crest_colors[i], 0.85),
				Vector3(deg_to_rad(-14), 0, (i - 1) * deg_to_rad(-24)),
				Vector3(1, 1, 0.5))
	# Bico maior e curvado (cone + gancho), bochechas e olhos vivos
	_cyl(parrot_node, Vector3(0, 1.16, 0.74), 0.035, 0.20, 0.52,
			_mat(Color(0.98, 0.58, 0.18), 0.45), false,
			Vector3(deg_to_rad(104), 0, 0), false, Vector3(1.15, 1, 1))
	_cyl(parrot_node, Vector3(0, 0.94, 0.66), 0.10, 0.035, 0.30,
			_mat(Color(0.94, 0.46, 0.14), 0.5), false,
			Vector3(deg_to_rad(168), 0, 0), false)
	for sx in [-1.0, 1.0]:
		_sphere(parrot_node, Vector3(sx * 0.34, 1.30, 0.58), 0.082,
				_mat(Color.WHITE, 0.35), Vector3(1, 1.1, 0.55))
		_sphere(parrot_node, Vector3(sx * 0.34, 1.29, 0.66), 0.060,
				_mat(Color(0.12, 0.10, 0.12), 0.25), Vector3(1, 1.15, 0.6))
		_sphere(parrot_node, Vector3(sx * 0.32, 1.34, 0.71), 0.022,
				_emissive(Color.WHITE, 0.9), Vector3.ONE, Vector3.ZERO, false)
		_sphere(parrot_node, Vector3(sx * 0.48, 1.06, 0.52), 0.085,
				_mat(Color(0.99, 0.62, 0.58), 0.9), Vector3(0.7, 1, 0.5),
				Vector3.ZERO, false)
	# Peito amarelo e faixa teal nas asas
	_sphere(parrot_node, Vector3(0, 0.72, 0.54), 0.38,
			_mat(Color(0.99, 0.82, 0.32), 0.9), Vector3(0.95, 1.15, 0.5))
	for sx in [-1.0, 1.0]:
		_capsule(parrot_node, Vector3(sx * 0.66, 0.62, 0.02), 0.13, 0.72,
				_mat(Color(0.10, 0.62, 0.72), 0.85),
				Vector3(deg_to_rad(18), 0, sx * deg_to_rad(10)),
				Vector3(0.55, 1, 1))
	# Penas longas da cauda (no guardado p/ balanco)
	_parrot_tail = Node3D.new()
	_parrot_tail.position = Vector3(0, 0.55, -0.55)
	parrot_node.add_child(_parrot_tail)
	var tail_colors := [Color(0.16, 0.55, 0.95), Color(0.12, 0.72, 0.62),
			Color(0.98, 0.72, 0.20)]
	for i in range(3):
		_capsule(_parrot_tail, Vector3((i - 1) * 0.18, -0.34, -0.42),
				0.085, 1.05 - absf(i - 1) * 0.18,
				_mat(tail_colors[i], 0.85),
				Vector3(deg_to_rad(58), 0, (i - 1) * deg_to_rad(-13)),
				Vector3(1, 1, 0.45))


# ------------------------------------------------------ v7: vida no quintal
func _build_yard_life() -> void:
	# Postes-lanterna nos cantos do fundo (luzes criadas no ambiente)
	for lx in [-7.9, 7.9]:
		_cyl(self, Vector3(lx, 0.45, -8.25), 0.035, 0.05, 1.3,
				_wood(Color(0.52, 0.40, 0.32), 0.8, 0.7), false,
				Vector3.ZERO, false)
		_sphere(self, Vector3(lx, 1.22, -8.25), 0.13,
				_emissive(Color(1.0, 0.80, 0.50), 2.2),
				Vector3.ONE, Vector3.ZERO, false)
		_cyl(self, Vector3(lx, 1.40, -8.25), 0.02, 0.20, 0.16,
				_mat(TEAL.darkened(0.15), 0.6), false, Vector3.ZERO, false)
	# Borboletas sobre os canteiros (asas = quads em pivos, batem no _process)
	var wing_data := [
		[Vector3(2.9, 0.85, -5.45), Color(0.98, 0.55, 0.20), 1.5],
		[Vector3(-3.4, 1.0, -6.9), Color(0.62, 0.45, 0.98), 1.9],
		[Vector3(6.6, 0.9, -6.4), Color(0.30, 0.70, 0.98), 1.3],
		[Vector3(-6.8, 1.15, -5.9), Color(0.99, 0.62, 0.78), 2.2],
		[Vector3(0.4, 1.05, -7.6), Color(0.99, 0.85, 0.30), 1.7],
	]
	for i in range(wing_data.size()):
		var center: Vector3 = wing_data[i][0]
		var color: Color = wing_data[i][1]
		var node := Node3D.new()
		node.position = center
		add_child(node)
		_capsule(node, Vector3.ZERO, 0.022, 0.16, _mat(INK, 0.7),
				Vector3(deg_to_rad(90), 0, 0))
		var wing_mat := _emissive(color, 0.35)
		wing_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var wings: Array[Node3D] = []
		for sx in [-1.0, 1.0]:
			var pivot := Node3D.new()
			node.add_child(pivot)
			wings.append(pivot)
			_quad(pivot, Vector3(sx * 0.115, 0, -0.01), Vector2(0.21, 0.16),
					wing_mat, Vector3(deg_to_rad(-90), 0, 0))
			_quad(pivot, Vector3(sx * 0.085, 0, -0.11), Vector2(0.15, 0.11),
					wing_mat, Vector3(deg_to_rad(-90), 0, 0))
		_butterflies.append({
			"node": node, "wing_l": wings[0], "wing_r": wings[1],
			"center": center, "phase": i * 1.93,
			"radius": wing_data[i][2], "speed": 0.32 + i * 0.045,
		})
	# Polen/vagalumes dourados flutuando sobre o gramado do fundo
	var pollen := GPUParticles3D.new()
	pollen.amount = 80
	pollen.lifetime = 9.0
	pollen.position = Vector3(0, 0.85, -6.9)
	var ppm := ParticleProcessMaterial.new()
	ppm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	ppm.emission_box_extents = Vector3(8.5, 0.9, 1.9)
	ppm.direction = Vector3(0.5, 0.12, 0.1)
	ppm.spread = 40.0
	ppm.gravity = Vector3.ZERO
	ppm.initial_velocity_min = 0.04
	ppm.initial_velocity_max = 0.14
	ppm.scale_min = 0.6
	ppm.scale_max = 1.6
	ppm.color = Color(1.0, 0.86, 0.50, 0.75)
	pollen.process_material = ppm
	var pq := QuadMesh.new()
	pq.size = Vector2(0.035, 0.035)
	var pqm := StandardMaterial3D.new()
	pqm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pqm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pqm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pqm.albedo_color = Color(1.0, 0.88, 0.55, 0.65)
	pqm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	pq.material = pqm
	pollen.draw_pass_1 = pq
	add_child(pollen)
	# Folhinhas caindo das arvores dos cantos, levadas pelo vento
	for tree_pos in [Vector3(-7.6, 3.1, -7.2), Vector3(8.7, 2.8, -6.0)]:
		var leaves := GPUParticles3D.new()
		leaves.amount = 36
		leaves.lifetime = 6.0
		leaves.position = tree_pos
		var lpm := ParticleProcessMaterial.new()
		lpm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		lpm.emission_sphere_radius = 1.1
		lpm.direction = Vector3(0.45, -1.0, 0.15)
		lpm.spread = 26.0
		lpm.gravity = Vector3(0.06, -0.16, 0)
		lpm.initial_velocity_min = 0.10
		lpm.initial_velocity_max = 0.28
		lpm.angular_velocity_min = -160.0
		lpm.angular_velocity_max = 160.0
		lpm.scale_min = 0.7
		lpm.scale_max = 1.3
		lpm.color = Color(0.45, 0.78, 0.34, 0.95)
		leaves.process_material = lpm
		var lq := QuadMesh.new()
		lq.size = Vector2(0.10, 0.07)
		var lqm := StandardMaterial3D.new()
		lqm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lqm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		lqm.albedo_color = Color(0.50, 0.82, 0.36, 0.95)
		lqm.cull_mode = BaseMaterial3D.CULL_DISABLED
		lqm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		lq.material = lqm
		leaves.draw_pass_1 = lq
		add_child(leaves)
