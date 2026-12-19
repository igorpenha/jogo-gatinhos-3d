extends Node3D
## Capítulo 1 jogável: cozinha no hall, quintal com Rex, árvore, quarto do
## andar de cima com aspirador robô e o final do Bolha. Complementa a sala
## de room.gd sem descartar nada do cenário v6.

var yarn_areas: Array[Area3D] = []
var yarn_meshes: Array[Node3D] = []
var points: Dictionary = {}
var hide_zones: Array[Vector3] = []
var cats: Array = []

var _time := 0.0
var _marker: Node3D
var _marker_label: Label3D
var _rex: Node3D
var _rex_target := Vector3.ZERO
var _rex_speed := 0.0
var _rex_heading := 0.0
var _vacuum: Node3D
var _vacuum_active := false
var _vacuum_t := 0.0
var _vacuum_audio: AudioStreamPlayer3D
var _jar: Node3D
var _cookie: Node3D
var box_node: Node3D
var _box_flaps: Array[Node3D] = []
var _bolha: Node3D
var _fish: Node3D
var _flap_blocker: StaticBody3D
var _flap_open := false
var _room: Node3D
var _sparkles: Array[CPUParticles3D] = []

const TEAL := Color(0.10, 0.56, 0.53)
const TEAL_LIGHT := Color(0.20, 0.66, 0.60)
const CORAL := Color(0.96, 0.43, 0.35)
const MUSTARD := Color(0.96, 0.73, 0.26)
const CREAM := Color(0.99, 0.95, 0.87)
const INK := Color(0.23, 0.19, 0.17)
const WOOD := Color(0.62, 0.42, 0.26)

static func _m(color: Color, roughness := 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic_specular = 0.35
	return m

func _box(parent: Node3D, pos: Vector3, size: Vector3, material: Material,
		collide := false, rot := Vector3.ZERO, shadow := true) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.rotation = rot
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	if collide:
		_collide(parent, pos, size, rot)
	return mi

func _collide(parent: Node3D, pos: Vector3, size: Vector3,
		rot := Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	shape.shape = box_shape
	body.add_child(shape)
	body.position = pos
	body.rotation = rot
	parent.add_child(body)
	return body

func _sphere(parent: Node3D, pos: Vector3, radius: float, material: Material,
		scale_v := Vector3.ONE, shadow := true) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 28
	mesh.rings = 18
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.scale = scale_v
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _cyl(parent: Node3D, pos: Vector3, r_top: float, r_bottom: float,
		height: float, material: Material, collide := false,
		rot := Vector3.ZERO, shadow := true) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = r_top
	mesh.bottom_radius = r_bottom
	mesh.height = height
	mesh.radial_segments = 32
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.rotation = rot
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	if collide:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = maxf(r_top, r_bottom)
		cyl.height = height
		shape.shape = cyl
		body.add_child(shape)
		body.position = pos
		parent.add_child(body)
	return mi

func _torus(parent: Node3D, pos: Vector3, inner: float, outer: float,
		material: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	mesh.rings = 40
	mesh.ring_segments = 14
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.transform = Transform3D(Basis.from_euler(rot) *
			Basis(Vector3.RIGHT, PI * 0.5), pos)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _cc0(path: String, pos: Vector3, rot_deg := Vector3.ZERO,
		scale_v := 1.0, parent: Node3D = null, tint := Color.WHITE) -> Node3D:
	var full := "res://assets/cc0/" + path
	if not ResourceLoader.exists(full):
		return null
	var scene: PackedScene = load(full)
	var inst: Node3D = scene.instantiate()
	inst.position = pos
	inst.rotation = Vector3(deg_to_rad(rot_deg.x), deg_to_rad(rot_deg.y),
			deg_to_rad(rot_deg.z))
	inst.scale = Vector3.ONE * scale_v
	(parent if parent else self).add_child(inst)
	if tint != Color.WHITE:
		var stack: Array[Node] = [inst]
		while not stack.is_empty():
			var node: Node = stack.pop_back()
			for child in node.get_children():
				stack.append(child)
			if node is MeshInstance3D:
				var mi := node as MeshInstance3D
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

func _sign(parent: Node3D, text: String, pos: Vector3, size := 72,
		color := INK) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font_size = size
	label.modulate = color
	label.outline_size = 10
	label.outline_modulate = Color.WHITE
	label.position = pos
	label.double_sided = false
	parent.add_child(label)
	return label

func _sparkle(pos: Vector3, color := Color(1.0, 0.85, 0.40)) -> void:
	var p := CPUParticles3D.new()
	p.amount = 16
	p.lifetime = 1.6
	p.position = pos
	p.direction = Vector3.UP
	p.spread = 35.0
	p.gravity = Vector3(0, 0.25, 0)
	p.initial_velocity_min = 0.15
	p.initial_velocity_max = 0.4
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var mesh := SphereMesh.new()
	mesh.radius = 0.022
	mesh.height = 0.044
	mesh.radial_segments = 10
	mesh.rings = 6
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 1.6
	mesh.material = mat
	p.mesh = mesh
	add_child(p)
	_sparkles.append(p)

func build(room: Node3D) -> void:
	_room = room
	# Rex detalhado do room vira o ator da patrulha (visual v7)
	_build_points()
	_build_kitchen()
	_build_garden_gameplay()
	_build_upstairs()
	_build_actors()
	_build_marker()
	_build_extra_yarn()
	# Bloqueio da portinha até o Loro contar a história
	_flap_blocker = _collide(self, Vector3(-6.10, 0.31, 2.6),
			Vector3(0.24, 0.62, 0.70))

func _build_points() -> void:
	points = {
		"aquarium": Vector3(2.9, 0.4, -2.85),
		"scale": Vector3(4.05, 0.6, -3.85),
		"loro": Vector3(1.08, 0.4, -2.55),
		"jar_shelf": Vector3(6.90, 1.05, 0.45),
		"jar_knock": Vector3(6.90, 0.3, 0.75),
		"cookie": Vector3(6.90, 0.3, 0.95),
		"flap": Vector3(-5.55, 0.3, 2.6),
		"distract": Vector3(-8.9, 0.1, -2.2),
		"doghouse": Vector3(5.55, 0.1, -5.55),
		"tree_top": Vector3(-7.05, 2.55, -6.75),
		"stairs": Vector3(7.05, 0.3, 2.9),
		"vacuum": Vector3(7.7, 3.1, -1.15),
		"wardrobe_dobe": Vector3(7.55, 3.1, -3.55),
		"wardrobe_minerva": Vector3(8.05, 4.95, -3.80),
		"wardrobe_sirius": Vector3(8.55, 3.1, -3.35),
		"sofa": Vector3(-3.6, 0.4, 0.6),
	}

# ------------------------------------------------------------------- cozinha
func _build_kitchen() -> void:
	var k := Node3D.new()
	add_child(k)
	# Bancada na parede norte do hall (x 6.3..7.5)
	_box(k, Vector3(6.90, 0.44, 0.08), Vector3(1.25, 0.88, 0.58), _m(TEAL, 0.7), true)
	_box(k, Vector3(6.90, 0.91, 0.08), Vector3(1.35, 0.07, 0.66), _m(CREAM, 0.45), true)
	for dx in [-0.32, 0.32]:
		_box(k, Vector3(6.90 + dx, 0.46, 0.385), Vector3(0.52, 0.70, 0.03),
				_m(TEAL_LIGHT, 0.7), false, Vector3.ZERO, false)
		_sphere(k, Vector3(6.90 + dx * 0.35, 0.46, 0.42), 0.032, _m(MUSTARD, 0.3),
				Vector3.ONE, false)
	# Pia + torneira
	_box(k, Vector3(6.62, 0.945, 0.08), Vector3(0.46, 0.03, 0.38),
			_m(Color(0.72, 0.80, 0.86), 0.25), false, Vector3.ZERO, false)
	_cyl(k, Vector3(6.62, 1.10, -0.10), 0.025, 0.025, 0.32, _m(MUSTARD.darkened(0.2), 0.3))
	_cyl(k, Vector3(6.62, 1.25, 0.02), 0.022, 0.022, 0.28, _m(MUSTARD.darkened(0.2), 0.3),
			false, Vector3(deg_to_rad(90), 0, 0), false)
	# Fogãozinho com panela
	_box(k, Vector3(7.22, 0.95, 0.08), Vector3(0.42, 0.03, 0.42),
			_m(Color(0.22, 0.22, 0.26), 0.4), false, Vector3.ZERO, false)
	_cyl(k, Vector3(7.22, 1.05, 0.08), 0.15, 0.13, 0.17, _m(CORAL, 0.45))
	_cyl(k, Vector3(7.22, 1.15, 0.08), 0.155, 0.155, 0.03, _m(CREAM, 0.5),
			false, Vector3.ZERO, false)
	# Prateleiras com potes (a Minerva sobe por aqui)
	for shelf_y in [1.52, 1.98]:
		_box(k, Vector3(6.90, shelf_y, -0.02), Vector3(1.30, 0.06, 0.42),
				_m(WOOD.lightened(0.25), 0.6), true)
	for data in [[6.48, 1.68, CORAL], [7.32, 1.68, MUSTARD], [6.48, 2.14, TEAL_LIGHT]]:
		_cyl(k, Vector3(data[0], data[1], -0.02), 0.09, 0.10, 0.26, _m(data[2], 0.5))
		_cyl(k, Vector3(data[0], data[1] + 0.15, -0.02), 0.105, 0.105, 0.05,
				_m(CREAM, 0.5), false, Vector3.ZERO, false)
	# Pote de bolachas (ator do puzzle)
	_jar = Node3D.new()
	_jar.position = Vector3(6.95, 2.01, -0.02)
	k.add_child(_jar)
	var jar_glass := StandardMaterial3D.new()
	jar_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	jar_glass.albedo_color = Color(0.80, 0.92, 0.97, 0.35)
	jar_glass.roughness = 0.08
	_cyl(_jar, Vector3(0, 0.19, 0), 0.17, 0.19, 0.38, jar_glass)
	for i in range(5):
		_cyl(_jar, Vector3(sin(i * 2.4) * 0.07, 0.08 + i * 0.065, cos(i * 2.4) * 0.07),
				0.105, 0.105, 0.045, _m(Color(0.85, 0.62, 0.36), 0.85),
				false, Vector3(sin(i) * 0.2, 0, cos(i) * 0.2), false)
	_cyl(_jar, Vector3(0, 0.41, 0), 0.19, 0.19, 0.06, _m(CORAL, 0.5))
	_sphere(_jar, Vector3(0, 0.47, 0), 0.045, _m(MUSTARD, 0.35), Vector3.ONE, false)
	# Bolacha que cai (escondida até o Sirius derrubar o pote)
	_cookie = Node3D.new()
	_cookie.position = Vector3(6.90, 0.06, 0.85)
	_cookie.visible = false
	k.add_child(_cookie)
	_cyl(_cookie, Vector3.ZERO, 0.14, 0.14, 0.05, _m(Color(0.87, 0.64, 0.38), 0.85))
	for i in range(6):
		_sphere(_cookie, Vector3(sin(i * 2.1) * 0.08, 0.032, cos(i * 2.1) * 0.08),
				0.022, _m(Color(0.36, 0.22, 0.14), 0.8), Vector3(1, 0.5, 1), false)
	# Mesinha com cadeiras + fruteira
	_cyl(k, Vector3(6.95, 0.74, 1.55), 0.52, 0.52, 0.06, _m(CREAM, 0.55), true)
	_cyl(k, Vector3(6.95, 0.37, 1.55), 0.06, 0.09, 0.74, _m(WOOD, 0.6), true)
	for chair_pos in [Vector3(6.45, 0, 2.15), Vector3(7.45, 0, 1.05)]:
		_box(k, chair_pos + Vector3(0, 0.46, 0), Vector3(0.44, 0.07, 0.44),
				_m(MUSTARD, 0.7), true)
		_box(k, chair_pos + Vector3(0, 0.78, 0.20), Vector3(0.44, 0.62, 0.06),
				_m(MUSTARD.darkened(0.08), 0.7), false)
		for lx in [-0.18, 0.18]:
			for lz in [-0.18, 0.18]:
				_cyl(k, chair_pos + Vector3(lx, 0.23, lz), 0.028, 0.028, 0.46,
						_m(WOOD, 0.65), false, Vector3.ZERO, false)
	_cyl(k, Vector3(6.95, 0.82, 1.55), 0.20, 0.13, 0.11, _m(TEAL, 0.5),
			false, Vector3.ZERO, false)
	for i in range(4):
		_sphere(k, Vector3(6.95 + sin(i * 1.9) * 0.09, 0.92, 1.55 + cos(i * 1.9) * 0.09),
				0.065, _m([CORAL, MUSTARD, Color(0.55, 0.82, 0.42), CORAL][i], 0.55),
				Vector3.ONE, false)
	# Janelinha da cozinha com vista pro jardim + plantinha
	_box(k, Vector3(6.90, 2.55, -0.14), Vector3(1.05, 0.85, 0.06), _m(CREAM, 0.6),
			false, Vector3.ZERO, false)
	var view_mat := StandardMaterial3D.new()
	view_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	view_mat.albedo_color = Color(0.62, 0.84, 0.97)
	_box(k, Vector3(6.90, 2.55, -0.105), Vector3(0.92, 0.72, 0.03), view_mat,
			false, Vector3.ZERO, false)
	_sphere(k, Vector3(7.18, 2.74, -0.08), 0.11, _m(Color(1.0, 0.86, 0.42), 0.9),
			Vector3(1, 1, 0.3), false)
	_box(k, Vector3(6.90, 2.28, -0.08), Vector3(0.92, 0.20, 0.03),
			_m(Color(0.48, 0.78, 0.42), 0.95), false, Vector3.ZERO, false)
	_box(k, Vector3(6.90, 2.55, -0.08), Vector3(0.05, 0.72, 0.035), _m(CREAM, 0.6),
			false, Vector3.ZERO, false)
	# Luminária pendente da cozinha
	_cyl(k, Vector3(7.0, 3.35, 1.4), 0.015, 0.015, 0.9, _m(INK, 0.7),
			false, Vector3.ZERO, false)
	_cyl(k, Vector3(7.0, 2.82, 1.4), 0.10, 0.30, 0.30, _m(CORAL, 0.55),
			false, Vector3.ZERO, false)
	var kitchen_light := OmniLight3D.new()
	kitchen_light.position = Vector3(7.0, 2.65, 1.4)
	kitchen_light.light_color = Color(1.0, 0.84, 0.60)
	kitchen_light.light_energy = 0.8
	kitchen_light.omni_range = 5.5
	k.add_child(kitchen_light)
	_cc0("kenney-furniture/toaster.glb", Vector3(7.38, 0.95, -0.08),
			Vector3(0, -18, 0), 1.8, k)
	_cc0("kaykit-restaurant/dishrack_plates.gltf", Vector3(6.42, 0.95, 0.22),
			Vector3(0, 12, 0), 0.35, k)
	_cc0("kenney-food/mug.glb", Vector3(7.12, 0.95, 0.30), Vector3.ZERO, 0.35, k)
	_cc0("kenney-food/loaf.glb", Vector3(6.78, 0.95, 0.32), Vector3(0, 24, 0), 0.4, k)
	_sign(k, "cozinha", Vector3(6.90, 3.25, -0.08), 56, TEAL)

# -------------------------------------------------------------------- quintal
func _build_garden_gameplay() -> void:
	# Arbustos-esconderijo (furtividade contra o Rex)
	hide_zones = [Vector3(-7.9, 0, 0.4), Vector3(-4.2, 0, -6.1),
			Vector3(1.8, 0, -6.3), Vector3(-8.7, 0, -4.6)]
	for pos in hide_zones:
		_cc0("kenney-nature/plant_bushDetailed.glb", pos + Vector3(0, -0.20, 0),
				Vector3(0, pos.x * 37.0, 0), 1.9, null, Color(1.18, 0.98, 0.52))
		_cc0("kenney-nature/flower_redA.glb", pos + Vector3(0.55, -0.20, 0.4),
				Vector3.ZERO, 1.4, null, Color(1.15, 0.98, 0.58))
	# Escama dourada no parapeito da janela (pista)
	var scale_node := Node3D.new()
	scale_node.position = Vector3(4.05, 1.20, -4.32)
	add_child(scale_node)
	_sphere(scale_node, Vector3.ZERO, 0.09, _m(Color(1.0, 0.78, 0.28), 0.3),
			Vector3(1, 1.25, 0.28), false)
	_sparkle(Vector3(4.05, 1.35, -4.30))
	# Pistas na casinha: coleira nova + pegadas de botas
	var collar := _torus(self, Vector3(4.95, -0.08, -5.95), 0.16, 0.21,
			_m(Color(0.85, 0.22, 0.28), 0.5), Vector3(deg_to_rad(90), 0, 0))
	collar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sphere(self, Vector3(4.95, -0.05, -5.74), 0.045, _m(MUSTARD, 0.3), Vector3.ONE, false)
	for i in range(5):
		var bp := Vector3(4.55 - i * 0.85, -0.175, -5.65 - sin(i * 1.2) * 0.35)
		_box(self, bp, Vector3(0.16, 0.02, 0.34), _m(Color(0.38, 0.28, 0.20), 0.98),
				false, Vector3(0, deg_to_rad(78 + sin(i) * 10), 0), false)
	_sparkle(Vector3(4.95, 0.15, -5.95), Color(1.0, 0.55, 0.45))
	# Caixote ao lado da casinha (subir no telhadinho / novelo)
	_box(self, Vector3(4.72, 0.05, -7.05), Vector3(0.55, 0.55, 0.55),
			_m(WOOD.lightened(0.35), 0.75), true)
	# Plataformas espiral na árvore grande (mirante)
	var trunk := Vector3(-7.6, 0, -7.2)
	var plank_mat := _m(WOOD.lightened(0.30), 0.7)
	var steps := [
		[Vector3(-6.95, 0.28, -6.75), 0.0], [Vector3(-7.05, 0.82, -7.75), 40.0],
		[Vector3(-8.15, 1.36, -7.70), 80.0], [Vector3(-8.20, 1.90, -6.70), 120.0],
		[Vector3(-7.35, 2.42, -6.55), 160.0],
	]
	for data in steps:
		_box(self, data[0], Vector3(0.72, 0.09, 0.58), plank_mat, true,
				Vector3(0, deg_to_rad(data[1]), 0))
		_cyl(self, data[0] + Vector3(0, -0.28, 0), 0.035, 0.035, 0.5,
				_m(WOOD.darkened(0.15), 0.8), false, Vector3.ZERO, false)
	# Galho-mirante com maçãs e ninho
	_cyl(self, Vector3(-6.85, 2.62, -6.85), 0.09, 0.13, 1.7,
			_m(WOOD.darkened(0.1), 0.85), true, Vector3(0, 0, deg_to_rad(84)))
	_box(self, Vector3(-7.05, 2.72, -6.75), Vector3(0.95, 0.09, 0.80), plank_mat, true)
	for i in range(6):
		_sphere(self, Vector3(-7.6 + sin(i * 2.3) * 0.95, 2.95 + (i % 3) * 0.35,
				-7.2 + cos(i * 2.3) * 0.95), 0.085, _m(CORAL, 0.5), Vector3.ONE, false)
	_cyl(self, Vector3(-6.55, 2.82, -7.35), 0.20, 0.14, 0.14,
			_m(Color(0.62, 0.48, 0.32), 0.95), false, Vector3.ZERO, false)
	for i in range(3):
		_sphere(self, Vector3(-6.62 + i * 0.08, 2.92, -7.35 + (i % 2) * 0.06),
				0.05, _m(Color(0.72, 0.86, 0.97), 0.5), Vector3(1, 1.25, 1), false)
	# Poça d'água (a Minerva detesta) + mangueira enrolada
	var puddle_mat := StandardMaterial3D.new()
	puddle_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puddle_mat.albedo_color = Color(0.45, 0.72, 0.95, 0.72)
	puddle_mat.roughness = 0.05
	puddle_mat.metallic_specular = 1.0
	_cyl(self, Vector3(-3.2, -0.185, -6.9), 0.85, 0.85, 0.025, puddle_mat,
			false, Vector3.ZERO, false)
	_torus(self, Vector3(-6.75, 0.55, -4.95), 0.30, 0.40, _m(TEAL, 0.7),
			Vector3(0, deg_to_rad(90), 0))

# ------------------------------------------------------------- andar de cima
func _build_upstairs() -> void:
	var up := Node3D.new()
	add_child(up)
	var floor_y := 2.92
	# Ala leste de dois andares: térreo fechado (lavanderia) por fora
	var siding := _m(Color(0.78, 0.86, 0.76), 0.92)
	_box(up, Vector3(9.32, 1.35, -2.38), Vector3(0.16, 3.15, 4.55), siding, true)
	_box(up, Vector3(7.72, 1.35, -4.62), Vector3(3.35, 3.15, 0.16), siding, true)
	_box(up, Vector3(6.12, 1.35, -2.38), Vector3(0.16, 3.15, 4.55), siding, true)
	# Janela da lavanderia + porta externa falsa (lado do jardim)
	_box(up, Vector3(7.0, 1.55, -4.72), Vector3(0.85, 0.95, 0.06), _m(CREAM, 0.6),
			false, Vector3.ZERO, false)
	_box(up, Vector3(7.0, 1.55, -4.76), Vector3(0.70, 0.80, 0.04),
			_m(Color(0.62, 0.84, 0.97), 0.2), false, Vector3.ZERO, false)
	_box(up, Vector3(8.55, 0.85, -4.72), Vector3(0.85, 2.05, 0.07),
			_m(WOOD.lightened(0.2), 0.65), false, Vector3.ZERO, false)
	_sphere(up, Vector3(8.22, 0.90, -4.78), 0.045, _m(MUSTARD, 0.3), Vector3.ONE, false)
	# Piso do quarto (topo em floor_y) + borda de madeira
	_box(up, Vector3(7.72, floor_y - 0.07, -2.30), Vector3(3.35, 0.14, 4.65),
			_m(Color(0.90, 0.76, 0.60), 0.6), true)
	_box(up, Vector3(7.72, floor_y - 0.16, -0.02), Vector3(3.45, 0.10, 0.14),
			_m(WOOD, 0.6), false, Vector3.ZERO, false)
	# Rampa curtinha do patamar (2.69) para o piso do quarto (2.92)
	_collide(up, Vector3(8.55, 2.76, 0.02), Vector3(1.25, 0.10, 0.85),
			Vector3(deg_to_rad(-16), 0, 0))
	# Paredes do quarto: norte/leste/oeste, sul aberta (casinha de boneca)
	var wall := _m(Color(0.97, 0.90, 0.82), 0.94)
	_box(up, Vector3(7.72, floor_y + 1.05, -4.62), Vector3(3.35, 2.1, 0.16), wall, true)
	_box(up, Vector3(9.32, floor_y + 1.05, -2.38), Vector3(0.16, 2.1, 4.55), wall, true)
	# Oeste com janela aberta (a que ninguém lembra de ter aberto!)
	_box(up, Vector3(6.12, floor_y + 1.05, -3.85), Vector3(0.16, 2.1, 1.55), wall, true)
	_box(up, Vector3(6.12, floor_y + 1.05, -0.95), Vector3(0.16, 2.1, 1.65), wall, true)
	_box(up, Vector3(6.12, floor_y + 0.35, -2.40), Vector3(0.16, 0.7, 1.35), wall, true)
	_box(up, Vector3(6.12, floor_y + 1.92, -2.40), Vector3(0.16, 0.36, 1.35), wall, true)
	_box(up, Vector3(6.02, floor_y + 1.18, -3.02), Vector3(0.05, 1.05, 0.55),
			_m(CREAM, 0.6), false, Vector3(0, deg_to_rad(-38), 0), false)
	# Guarda-corpo do lado aberto (sul), com vão na porta da escada
	for rail_x in [6.55, 7.15, 7.75]:
		_cyl(up, Vector3(rail_x, floor_y + 0.38, -0.08), 0.032, 0.032, 0.76,
				_m(WOOD.lightened(0.2), 0.6), true)
	_cyl(up, Vector3(7.15, floor_y + 0.78, -0.08), 0.045, 0.045, 1.85,
			_m(WOOD.lightened(0.2), 0.6), true, Vector3(0, 0, deg_to_rad(90)))
	# Telhado parcial sobre a parte norte do quarto
	_box(up, Vector3(7.72, floor_y + 2.42, -3.95), Vector3(3.75, 0.13, 2.1),
			_m(Color(0.72, 0.42, 0.36), 0.9), false, Vector3(deg_to_rad(-17), 0, 0))
	# Cama do humano (oeste)
	var bed := Node3D.new()
	bed.position = Vector3(6.85, floor_y, -3.75)
	up.add_child(bed)
	_box(bed, Vector3(0, 0.28, 0), Vector3(1.25, 0.42, 1.75), _m(WOOD.lightened(0.15), 0.65), true)
	_box(bed, Vector3(0, 0.56, 0), Vector3(1.18, 0.18, 1.68), _m(CREAM, 0.95), true)
	_box(bed, Vector3(0, 0.63, 0.28), Vector3(1.22, 0.12, 1.15), _m(TEAL_LIGHT, 0.95), true)
	_box(bed, Vector3(0, 0.68, -0.62), Vector3(0.78, 0.16, 0.42), _m(Color.WHITE, 0.95),
			false, Vector3(deg_to_rad(-8), 0, 0), false)
	_box(bed, Vector3(0, 0.85, -0.92), Vector3(1.25, 1.05, 0.10), _m(WOOD, 0.65), true)
	# Tapete, mesinha, abajur
	_cyl(up, Vector3(7.85, floor_y + 0.025, -2.35), 0.95, 0.95, 0.05,
			_m(CORAL.lightened(0.18), 0.96), false, Vector3.ZERO, false)
	_cyl(up, Vector3(7.85, floor_y + 0.04, -2.35), 0.68, 0.68, 0.05,
			_m(CREAM, 0.96), false, Vector3.ZERO, false)
	_box(up, Vector3(6.55, floor_y + 0.32, -2.55), Vector3(0.55, 0.64, 0.45),
			_m(WOOD.lightened(0.25), 0.65), true)
	_cyl(up, Vector3(6.55, floor_y + 0.82, -2.55), 0.09, 0.16, 0.30,
			_m(MUSTARD.lightened(0.25), 0.8), false, Vector3.ZERO, false)
	var bed_light := OmniLight3D.new()
	bed_light.position = Vector3(7.8, floor_y + 1.9, -2.4)
	bed_light.light_color = Color(1.0, 0.86, 0.64)
	bed_light.light_energy = 0.85
	bed_light.omni_range = 6.0
	up.add_child(bed_light)
	_cc0("kaykit-furniture/lamp_table.gltf", Vector3(6.55, floor_y + 0.64, -2.55),
			Vector3.ZERO, 0.45, up)
	_cc0("kaykit-furniture/book_set.gltf", Vector3(6.72, floor_y + 0.64, -2.38),
			Vector3(0, 20, 0), 0.8, up)
	_cc0("kenney-furniture/pillowBlue.glb", Vector3(7.15, floor_y + 0.72, -3.15),
			Vector3(0, -14, 0), 1.8, up)
	# Guarda-roupa (norte-leste) com a caixa misteriosa no topo
	var ward := Node3D.new()
	ward.position = Vector3(8.55, floor_y, -4.18)
	up.add_child(ward)
	_box(ward, Vector3(0, 0.95, 0), Vector3(1.35, 1.90, 0.62),
			_m(WOOD.lightened(0.10), 0.6), true)
	for dx in [-0.34, 0.34]:
		_box(ward, Vector3(dx, 0.95, 0.325), Vector3(0.60, 1.72, 0.03),
				_m(WOOD.lightened(0.24), 0.6), false, Vector3.ZERO, false)
		_sphere(ward, Vector3(dx * 0.28, 0.95, 0.37), 0.035, _m(MUSTARD, 0.3),
				Vector3.ONE, false)
	_box(ward, Vector3(0, 1.94, 0), Vector3(1.45, 0.09, 0.70),
			_m(WOOD.darkened(0.05), 0.6), true)
	# Plataformas de subida: banquinho + prateleira (Minerva) e viga (Dobe)
	_box(up, Vector3(7.62, floor_y + 0.30, -3.95), Vector3(0.55, 0.60, 0.55),
			_m(TEAL, 0.75), true)
	_box(up, Vector3(7.72, floor_y + 1.05, -4.05), Vector3(0.60, 0.08, 0.50),
			_m(WOOD.lightened(0.3), 0.65), true)
	_box(up, Vector3(7.90, floor_y + 1.58, -4.10), Vector3(0.55, 0.08, 0.45),
			_m(WOOD.lightened(0.3), 0.65), true)
	_cyl(up, Vector3(7.55, floor_y + 1.86, -3.55), 0.045, 0.045, 1.55,
			_m(WOOD.darkened(0.05), 0.6), true, Vector3(deg_to_rad(90), 0, deg_to_rad(18)))
	# Almofadão do Sirius embaixo do guarda-roupa
	_cyl(up, Vector3(8.55, floor_y + 0.13, -3.30), 0.55, 0.60, 0.26,
			_m(Color(0.62, 0.48, 0.90), 0.96), true)
	# Caixa misteriosa com furos (ator do final)
	box_node = Node3D.new()
	box_node.position = Vector3(8.55, floor_y + 2.24, -4.18)
	up.add_child(box_node)
	var card := _m(Color(0.82, 0.66, 0.46), 0.92)
	_box(box_node, Vector3(0, -0.24, 0), Vector3(0.92, 0.06, 0.68), card, false)
	for sx in [-1.0, 1.0]:
		_box(box_node, Vector3(sx * 0.44, 0, 0), Vector3(0.05, 0.52, 0.68), card, false)
	for sz in [-1.0, 1.0]:
		_box(box_node, Vector3(0, 0, sz * 0.325), Vector3(0.92, 0.52, 0.05), card, false)
	for i in range(4):
		_cyl(box_node, Vector3(-0.30 + i * 0.20, 0.08, 0.355), 0.035, 0.035, 0.02,
				_m(INK, 0.95), false, Vector3(deg_to_rad(90), 0, 0), false)
	for sx in [-1.0, 1.0]:
		var flap := Node3D.new()
		flap.position = Vector3(sx * 0.44, 0.27, 0)
		box_node.add_child(flap)
		_box(flap, Vector3(-sx * 0.22, 0.015, 0), Vector3(0.44, 0.03, 0.66), card, false)
		_box_flaps.append(flap)
	_sign(box_node, "?", Vector3(0, 0.02, 0.40), 110, CORAL)
	# Aquário novo do Bolha (escondido dentro da caixa até o final)
	_bolha = Node3D.new()
	_bolha.position = Vector3(8.55, floor_y + 0.02, -3.30)
	_bolha.visible = false
	up.add_child(_bolha)
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.78, 0.93, 0.98, 0.16)
	glass.roughness = 0.05
	_box(_bolha, Vector3(0, 0.34, 0), Vector3(1.05, 0.68, 0.62), glass, false,
			Vector3.ZERO, false)
	var water := StandardMaterial3D.new()
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.albedo_color = Color(0.32, 0.70, 0.94, 0.40)
	water.roughness = 0.1
	_box(_bolha, Vector3(0, 0.30, 0), Vector3(0.98, 0.56, 0.55), water, false,
			Vector3.ZERO, false)
	_box(_bolha, Vector3(0, 0.04, 0), Vector3(0.98, 0.08, 0.55),
			_m(Color(0.92, 0.80, 0.58), 0.95), false, Vector3.ZERO, false)
	_box(_bolha, Vector3(0, 0.70, 0), Vector3(1.10, 0.05, 0.67), _m(TEAL, 0.45),
			false, Vector3.ZERO, false)
	_fish = Node3D.new()
	_fish.position = Vector3(0, 0.36, 0)
	_bolha.add_child(_fish)
	var fish_model := _cc0("kenney-pets/animal-fish.glb", Vector3(0, -0.10, 0),
			Vector3(0, 90, 0), 0.15, _fish)
	if fish_model == null:
		_sphere(_fish, Vector3.ZERO, 0.13, _m(Color(1.0, 0.62, 0.22), 0.55),
				Vector3(1.35, 0.95, 0.62), false)
	_sign(_bolha, "Bolha!", Vector3(0, 0.95, 0.36), 84, Color(0.10, 0.42, 0.62))
	_sparkle(Vector3(8.55, floor_y + 2.75, -4.0), Color(0.65, 0.85, 1.0))

# --------------------------------------------------------------------- atores
func _build_actors() -> void:
	# Rex (ator próprio, patrulha/persegue com gentileza)
	_rex = Node3D.new()
	_rex.position = Vector3(5.90, -0.20, -5.80)
	add_child(_rex)
	var dog: Node3D = null
	if _room != null and _room.rex_node != null:
		dog = _room.rex_node
		dog.get_parent().remove_child(dog)
		_rex.add_child(dog)
		dog.position = Vector3.ZERO
		dog.rotation = Vector3.ZERO
		dog.scale = Vector3.ONE * 0.42
		dog.visible = true
	else:
		dog = _cc0("kenney-pets/animal-dog.glb", Vector3.ZERO, Vector3.ZERO,
				0.42, _rex)
		if dog == null:
			_sphere(_rex, Vector3(0, 0.35, 0), 0.32, _m(Color(0.72, 0.52, 0.36), 0.9),
					Vector3(1, 0.85, 1.3))
		_torus(_rex, Vector3(0, 0.52, -0.30), 0.15, 0.20, _m(Color(0.85, 0.22, 0.28), 0.5),
				Vector3(deg_to_rad(72), 0, 0))
	_rex_target = _rex.position
	# Aspirador robô do andar de cima
	_vacuum = Node3D.new()
	_vacuum.position = Vector3(7.7, 2.92, -1.15)
	add_child(_vacuum)
	_cyl(_vacuum, Vector3(0, 0.11, 0), 0.30, 0.33, 0.22, _m(TEAL, 0.4), false)
	_cyl(_vacuum, Vector3(0, 0.24, 0), 0.20, 0.24, 0.05, _m(CREAM, 0.45),
			false, Vector3.ZERO, false)
	_sphere(_vacuum, Vector3(0, 0.28, 0), 0.055, _m(CORAL, 0.4), Vector3.ONE, false)
	_sphere(_vacuum, Vector3(0, 0.16, -0.30), 0.045,
			_m(Color(0.45, 0.95, 0.85), 0.3), Vector3.ONE, false)
	for sx in [-1.0, 1.0]:
		_cyl(_vacuum, Vector3(sx * 0.20, 0.05, 0.18), 0.075, 0.075, 0.05, _m(INK, 0.7),
				false, Vector3(0, 0, deg_to_rad(90)), false)
	_sign(_vacuum, "vrum!", Vector3(0, 0.52, 0), 54, TEAL)
	_vacuum_audio = AudioStreamPlayer3D.new()
	_vacuum_audio.bus = "SFX"
	_vacuum_audio.unit_size = 2.2
	_vacuum_audio.max_distance = 14.0
	if ResourceLoader.exists("res://assets/sfx/vacuum.ogg"):
		var stream: AudioStreamOggVorbis = load("res://assets/sfx/vacuum.ogg")
		stream.loop = true
		_vacuum_audio.stream = stream
	_vacuum.add_child(_vacuum_audio)

func _build_marker() -> void:
	_marker = Node3D.new()
	add_child(_marker)
	_torus(_marker, Vector3(0, 0.06, 0), 0.30, 0.38,
			_m(Color(1.0, 0.82, 0.35), 0.35), Vector3(deg_to_rad(90), 0, 0))
	var beam_mat := StandardMaterial3D.new()
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	beam_mat.albedo_color = Color(1.0, 0.85, 0.45, 0.10)
	beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cyl(_marker, Vector3(0, 0.85, 0), 0.16, 0.30, 1.7, beam_mat,
			false, Vector3.ZERO, false)
	_marker_label = Label3D.new()
	_marker_label.text = "!"
	_marker_label.font_size = 180
	_marker_label.modulate = Color(1.0, 0.72, 0.20)
	_marker_label.outline_size = 18
	_marker_label.outline_modulate = Color.WHITE
	_marker_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_marker_label.position = Vector3(0, 1.35, 0)
	_marker.add_child(_marker_label)
	_marker.visible = false

func _build_extra_yarn() -> void:
	var spots := [
		[Vector3(6.45, 2.32, -0.02), Color(0.62, 0.48, 0.90)],
		[Vector3(7.68, 3.05, 0.18), Color(0.40, 0.85, 0.62)],
		[Vector3(-6.90, 0.42, -6.10), Color(0.98, 0.62, 0.30)],
		[Vector3(-7.05, 3.12, -6.75), Color(0.98, 0.45, 0.55)],
		[Vector3(5.75, 1.62, -7.05), Color(0.40, 0.75, 0.95)],
		[Vector3(6.85, 3.92, -3.45), Color(0.98, 0.80, 0.30)],
		[Vector3(7.95, 5.22, -4.18), Color(0.55, 0.90, 0.75)],
	]
	for data in spots:
		var pos: Vector3 = data[0]
		var color: Color = data[1]
		var holder := Node3D.new()
		holder.position = pos
		add_child(holder)
		_sphere(holder, Vector3.ZERO, 0.17, _m(color, 0.95))
		for i in range(6):
			_torus(holder, Vector3.ZERO, 0.142, 0.176, _m(color.darkened(0.2), 0.95),
					Vector3(i * 0.65, i * 1.05, i * 0.42))
		_torus(holder, Vector3(0, -0.20, 0), 0.17, 0.205,
				_m(Color(1.0, 0.82, 0.38), 0.35), Vector3(deg_to_rad(90), 0, 0))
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

# ------------------------------------------------------------------ interface
func set_marker(pos: Vector3, visible_marker := true) -> void:
	_marker.position = pos
	_marker.visible = visible_marker

func set_flap_open(open: bool) -> void:
	_flap_open = open
	if _flap_blocker:
		_flap_blocker.queue_free()
		_flap_blocker = null

func rex_pos() -> Vector3:
	return _rex.global_position

func set_rex_target(pos: Vector3, speed: float) -> void:
	_rex_target = pos
	_rex_speed = speed

func vacuum_pos() -> Vector3:
	return _vacuum.global_position

func set_vacuum_active(active: bool) -> void:
	_vacuum_active = active
	if active and _vacuum_audio.stream and not _vacuum_audio.playing:
		_vacuum_audio.play()
	elif not active:
		_vacuum_audio.stop()

func knock_jar() -> void:
	var tween := create_tween()
	tween.tween_property(_jar, "rotation:z", deg_to_rad(96), 0.45) \
			.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_jar, "position",
			Vector3(6.95, 0.98, 0.42), 0.45)
	tween.tween_callback(func() -> void: _cookie.visible = true)

func hide_cookie() -> void:
	_cookie.visible = false

func reveal_bolha() -> void:
	for i in range(_box_flaps.size()):
		var flap := _box_flaps[i]
		var target := deg_to_rad(118) * (1.0 if i == 0 else -1.0)
		create_tween().tween_property(flap, "rotation:z", target, 0.6) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_bolha.visible = true
	_bolha.scale = Vector3.ONE * 0.6
	create_tween().tween_property(_bolha, "scale", Vector3.ONE, 0.7) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_sparkle(Vector3(8.55, 3.85, -3.30), Color(0.65, 0.90, 1.0))

func _process(delta: float) -> void:
	_time += delta
	for i in range(yarn_meshes.size()):
		var holder := yarn_meshes[i]
		if is_instance_valid(holder) and holder.visible:
			holder.rotation.y += delta * 1.8
	if _marker.visible:
		_marker_label.position.y = 1.35 + sin(_time * 3.4) * 0.10
		_marker.rotation.y += delta * 1.4
	# Rex anda até o alvo com pulinhos alegres
	if _rex:
		var to := _rex_target - _rex.position
		to.y = 0.0
		var dist := to.length()
		if dist > 0.08 and _rex_speed > 0.0:
			var step := minf(dist, _rex_speed * delta)
			_rex.position += to.normalized() * step
			var target_heading := atan2(to.x, to.z)
			_rex_heading = lerp_angle(_rex_heading, target_heading,
					1.0 - exp(-7.0 * delta))
			_rex.rotation.y = _rex_heading
			_rex.position.y = -0.20 + absf(sin(_time * 9.0)) * 0.055
		else:
			_rex.position.y = -0.20 + sin(_time * 2.2) * 0.012
			_rex.rotation.z = sin(_time * 3.1) * 0.02
	# Aspirador patrulha o quarto
	if _vacuum and _vacuum_active:
		_vacuum_t += delta * 0.42
		var x := 7.75 + sin(_vacuum_t) * 1.05
		var z := -1.30 + cos(_vacuum_t * 0.63) * 0.55
		var prev := _vacuum.position
		_vacuum.position = Vector3(x, 2.92, z)
		var move := _vacuum.position - prev
		if move.length() > 0.0005:
			_vacuum.rotation.y = lerp_angle(_vacuum.rotation.y,
					atan2(-move.x, -move.z), 1.0 - exp(-6.0 * delta))
	# Bolha nadando em círculos
	if _fish and _bolha.visible:
		var a := _time * 1.5
		_fish.position = Vector3(sin(a) * 0.28, 0.36 + sin(_time * 2.6) * 0.05,
				cos(a) * 0.14)
		_fish.rotation.y = -a
	# Portinha balança quando um gato passa perto
	if _room and _room.flap_node:
		var near := false
		for cat in cats:
			if is_instance_valid(cat) and \
					cat.global_position.distance_to(Vector3(-6.1, 0.3, 2.6)) < 0.85:
				near = true
		var target := deg_to_rad(52) if (near and _flap_open) else 0.0
		_room.flap_node.rotation.z = lerpf(_room.flap_node.rotation.z, target,
				1.0 - exp(-8.0 * delta))
