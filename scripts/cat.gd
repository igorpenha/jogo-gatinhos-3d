extends CharacterBody3D
## Gatinho 3D cartoon. Se existir o modelo Blender em
## res://assets/models/<nome>.glb (ou cfg["model"]), usa o modelo com as
## animacoes idle/walk/run/jump via AnimationPlayer (crossfade ~0.2s).
## Senao, cai para o corpo de primitivas com animacao procedural.
## Movimento suave: aceleracao/friccao exponenciais, velocidade analogica
## proporcional, rotacao proporcional a velocidade, coyote time e jump
## buffer (~0.12s), pulo de altura variavel, gravidade maior na queda,
## squash & stretch leve e inclinacao (lean) ao acelerar/virar.

signal jumped
signal landed
signal stepped

const COYOTE_TIME := 0.12
const JUMP_BUFFER_TIME := 0.12
const GRAVITY_RISE := 20.0
const GRAVITY_FALL := 31.0
const TERMINAL_VELOCITY := -14.0
const ANIM_BLEND := 0.20

var cat_name := "Gato"
var speed := 3.2
var jump_velocity := 6.0
var can_push := false
var radius := 0.20
var sneaking := false
var speed_multiplier := 1.0
var is_active := false
var controls_enabled := false
var cam_yaw := 0.0

var _visual: Node3D
var _head: Node3D
var _legs: Array[Node3D] = []
var _tail_segments: Array[Node3D] = []
var _eyes: Array[MeshInstance3D] = []
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _blob: MeshInstance3D
var _blob_mat: StandardMaterial3D
var _walk_phase := 0.0
var _time := 0.0
var _blink_timer := 2.0
var _heading := 0.0
var _ring_color := Color.WHITE
var _base_scale := 1.0

# Modelo .glb (opcional)
var _using_model := false
var _anim_player: AnimationPlayer
var _anims: Dictionary = {}  # "idle"/"walk"/"run"/"jump" -> nome real
var _anim_state := ""

# Estado do movimento suave
var _coyote_timer := 0.0
var _jump_buffer_timer := 0.0
var _jump_cut_done := true
var _squash := Vector3.ONE
var _lean_pitch := 0.0
var _lean_roll := 0.0
var _prev_planar_velocity := Vector3.ZERO
var _wish_dir := Vector3.ZERO
var _wish_magnitude := 0.0
var _step_distance := 0.0
var _waddle_phase := 0.0
var _action_kind := ""
var _action_t := 0.0
var _action_dur := 0.0

static func mat(color: Color, roughness := 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	return m

func setup(cfg: Dictionary) -> void:
	cat_name = cfg.name
	speed = cfg.speed
	jump_velocity = cfg.jump
	can_push = cfg.get("push", false)
	radius = float(cfg.get("radius", 0.20))
	_ring_color = cfg.ring
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(50.0)

	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = radius
	capsule.height = 0.62
	collision.shape = capsule
	collision.position.y = 0.33
	add_child(collision)

	_base_scale = float(cfg.get("scale", 1.0))
	_visual = Node3D.new()
	_visual.scale = Vector3.ONE * _base_scale
	add_child(_visual)
	if not _try_load_model(cfg):
		_build_body(cfg)

	# Sombra de contato suave (assenta o gato no chao): quad com gradiente
	# radial gerado em codigo, sem borda dura. y=0.02 + depth_draw desligado
	# evitam z-fight com o piso; render_priority desenha por cima de
	# decoracoes planas do chao. No ar, _animate() clareia/encolhe o blob.
	_blob = MeshInstance3D.new()
	var blob_mesh := PlaneMesh.new()
	blob_mesh.size = Vector2(0.84, 0.76)
	_blob.mesh = blob_mesh
	var blob_gradient := Gradient.new()
	blob_gradient.set_color(0, Color(1.0, 1.0, 1.0, 0.46))
	blob_gradient.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	blob_gradient.add_point(0.42, Color(1.0, 1.0, 1.0, 0.30))
	blob_gradient.add_point(0.72, Color(1.0, 1.0, 1.0, 0.10))
	blob_gradient.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	var blob_tex := GradientTexture2D.new()
	blob_tex.gradient = blob_gradient
	blob_tex.fill = GradientTexture2D.FILL_RADIAL
	blob_tex.fill_from = Vector2(0.5, 0.5)
	blob_tex.fill_to = Vector2(0.5, 0.0)
	blob_tex.width = 256
	blob_tex.height = 256
	_blob_mat = StandardMaterial3D.new()
	_blob_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_blob_mat.albedo_color = Color(0.09, 0.07, 0.06, 1.0)
	_blob_mat.albedo_texture = blob_tex
	_blob_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_blob_mat.texture_filter = \
			BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_blob_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_blob_mat.render_priority = 1
	_blob.material_override = _blob_mat
	_blob.position.y = 0.02
	_blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_blob)

	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.10
	torus.outer_radius = 0.14
	_ring.mesh = torus
	_ring_mat = mat(_ring_color, 0.25)
	_ring_mat.metallic_specular = 0.6
	_ring_mat.emission_enabled = true
	_ring_mat.emission = _ring_color
	_ring_mat.emission_energy_multiplier = 1.1
	_ring.material_override = _ring_mat
	_ring.position.y = 0.95
	_ring.visible = false
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)

## Tenta instanciar o .glb do gato. Caminho: cfg["model"] se vier, senao
## res://assets/models/<nome em minusculas>.glb. Retorna false (fallback de
## primitivas) se o arquivo nao existir ou nao carregar.
func _try_load_model(cfg: Dictionary) -> bool:
	var path := str(cfg.get("model",
			"res://assets/models/" + cat_name.to_lower() + ".glb"))
	if not ResourceLoader.exists(path):
		return false
	var packed := load(path) as PackedScene
	if packed == null:
		push_warning("cat.gd: nao consegui carregar " + path + ", usando primitivas")
		return false
	var model := packed.instantiate() as Node3D
	if model == null:
		return false
	_visual.add_child(model)
	_using_model = true
	_polish_model_materials(model)
	_anim_player = _find_animation_player(model)
	if _anim_player:
		_map_animations()
		_play_anim("idle", 0.0)
	else:
		push_warning("cat.gd: " + path + " sem AnimationPlayer")
	return true

## Visual v7: suaviza os materiais do modelo TRELLIS sem regenerar nada.
## Duplica cada StandardMaterial3D (textura de albedo compartilhada, nao
## copiada) e ajusta a copia: filtro anisotropico contra o granulado,
## difuso Lambert-wrap (terminador macio, cara de cartoon), rim de
## micro-pelagem pegando a cor quente da luz da cena, SSS leve e
## clearcoat bem discreto para o brilho "premium" (olhos/focinho).
## SSS/clearcoat so existem no Forward+/Mobile; no Compatibility sao
## ignorados sem erro. Materiais que nao sao StandardMaterial3D (ex.:
## shader proprio) e superficies sem material ficam intocados.
func _polish_model_materials(root: Node) -> void:
	var cache := {}
	_polish_node(root, cache)

func _polish_node(node: Node, cache: Dictionary) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.material_override is StandardMaterial3D:
			mi.material_override = _tuned_material(
					mi.material_override as StandardMaterial3D, cache)
		elif mi.mesh != null:
			for i in range(mi.mesh.get_surface_count()):
				var src := mi.get_surface_override_material(i)
				if src == null:
					src = mi.mesh.surface_get_material(i)
				if src is StandardMaterial3D:
					mi.set_surface_override_material(i,
							_tuned_material(src as StandardMaterial3D, cache))
	for child in node.get_children():
		_polish_node(child, cache)

func _tuned_material(src: StandardMaterial3D,
		cache: Dictionary) -> StandardMaterial3D:
	var key := src.get_instance_id()
	if cache.has(key):
		return cache[key] as StandardMaterial3D
	var m := src.duplicate() as StandardMaterial3D
	cache[key] = m

	# Tom por gato: multiplicador sobre o albedo (pode passar de 1.0 de
	# proposito, e assim que o Sirius preto levanta sem virar cinza).
	var tint := Color(1.0, 1.0, 1.0)
	var rim_amount := 0.42
	var sss_strength := 0.24
	match cat_name:
		"Sirius":
			tint = Color(1.18, 1.16, 1.22)
			rim_amount = 0.55  # silhueta do pelo preto se separa do fundo
			sss_strength = 0.16
		"Minerva":
			tint = Color(0.98, 1.0, 1.08)  # branco prateado/azulado
			rim_amount = 0.38
			sss_strength = 0.28
		"Dobe":
			tint = Color(1.04, 1.01, 0.97)  # neutro quente
	var c := m.albedo_color
	m.albedo_color = Color(c.r * tint.r, c.g * tint.g, c.b * tint.b, c.a)

	m.texture_filter = \
			BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	m.metallic = minf(m.metallic, 0.05)  # pelo nao e metal
	m.metallic_specular = 0.18  # brilho especular macio, sem plastico
	m.roughness = clampf(m.roughness * 0.95, 0.78, 0.92)
	if m.normal_enabled:
		# Normal map do TRELLIS carrega o granulado: amortece.
		m.normal_scale = minf(m.normal_scale, 0.65)
	# Rim: rim_tint e float 0..1 (0 = cor da luz, 1 = albedo). Valor
	# baixo deixa a luz quente da cena pintar a borda do pelo.
	m.rim_enabled = true
	m.rim = rim_amount
	m.rim_tint = 0.25
	m.subsurf_scatter_enabled = true
	m.subsurf_scatter_strength = sss_strength
	m.subsurf_scatter_skin_mode = false
	m.clearcoat_enabled = true
	m.clearcoat = 0.04
	m.clearcoat_roughness = 0.65
	return m

func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found:
			return found
	return null

## Casa os nomes reais das animacoes (aceita prefixos tipo "Armature|walk")
## com idle/walk/run/jump e marca loop nas ciclicas.
func _map_animations() -> void:
	var available := _anim_player.get_animation_list()
	for key in ["idle", "walk", "run", "jump"]:
		var best := ""
		for anim_name in available:
			var lower := anim_name.to_lower()
			if lower == key or lower.ends_with("|" + key) or lower.ends_with("/" + key):
				best = anim_name
				break
			if best == "" and lower.contains(key):
				best = anim_name
		if best != "":
			_anims[key] = best
			var anim := _anim_player.get_animation(best)
			if anim:
				anim.loop_mode = Animation.LOOP_NONE if key == "jump" \
						else Animation.LOOP_LINEAR

func _play_anim(key: String, blend := ANIM_BLEND) -> void:
	if _anim_player == null or not _anims.has(key):
		return
	if _anim_state == key and _anim_player.is_playing():
		return
	_anim_state = key
	_anim_player.play(_anims[key], blend)

func _sphere(parent: Node3D, pos: Vector3, radius: float, material: Material,
		scale_v := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 24
	mesh.rings = 16
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.scale = scale_v
	parent.add_child(mi)
	return mi

func _box(parent: Node3D, pos: Vector3, size: Vector3, material: Material,
		rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func _cylinder(parent: Node3D, pos: Vector3, radius: float, height: float,
		material: Material, rot := Vector3.ZERO, top_radius := -1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius if top_radius < 0.0 else top_radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 16
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func _build_body(cfg: Dictionary) -> void:
	var fur: Color = cfg.fur
	var fur_mat := mat(fur)
	var dark_mat := mat(fur.darkened(0.30))
	var light_mat := mat(fur.lightened(0.18))
	var pink_mat := mat(Color(0.98, 0.62, 0.72), 0.6)
	var width := float(cfg.get("width", 1.0))

	# Corpo (eixo do gato: frente = -Z)
	_sphere(_visual, Vector3(0, 0.38, 0.02), 0.26, fur_mat,
			Vector3(0.92 * width, 0.88, 1.35))
	# Barriga/peito mais claro
	_sphere(_visual, Vector3(0, 0.30, -0.10), 0.22, light_mat,
			Vector3(0.80 * width, 0.75, 1.15))
	if cfg.get("belly", false):
		_sphere(_visual, Vector3(0, 0.28, 0.10), 0.25, fur_mat,
				Vector3(1.05, 0.92, 1.10))
	# Listrás de tigrado nas costas
	if cfg.get("stripes", false):
		for i in range(4):
			var z := -0.18 + i * 0.15
			_box(_visual, Vector3(0, 0.585 - absf(i - 1.5) * 0.02, z),
					Vector3(0.34 * width, 0.035, 0.055), dark_mat,
					Vector3(deg_to_rad(-8.0 + i * 5.0), 0, 0))

	# Cabeca
	_head = Node3D.new()
	_head.position = Vector3(0, 0.55, -0.36)
	_visual.add_child(_head)
	_sphere(_head, Vector3.ZERO, 0.21, fur_mat, Vector3(width, 0.92, 0.95))
	# Focinho
	_sphere(_head, Vector3(0, -0.07, -0.15), 0.11, light_mat, Vector3(1.15, 0.75, 0.9))
	_sphere(_head, Vector3(0, -0.03, -0.245), 0.028, pink_mat, Vector3(1.3, 0.8, 0.7))
	# Orelhas (cones)
	for side in [-1.0, 1.0]:
		var ear := _cylinder(_head, Vector3(side * 0.13, 0.20, 0.02), 0.085, 0.20,
				fur_mat, Vector3(deg_to_rad(-8.0), 0, side * deg_to_rad(-14.0)), 0.008)
		ear.scale.z = 0.55
		var inner := _cylinder(_head, Vector3(side * 0.125, 0.185, -0.025), 0.05, 0.13,
				pink_mat, Vector3(deg_to_rad(-8.0), 0, side * deg_to_rad(-14.0)), 0.005)
		inner.scale.z = 0.4
	# Olhos grandes de desenho
	var iris_mat := mat(cfg.iris, 0.25)
	var pupil_mat := mat(Color(0.07, 0.07, 0.09), 0.2)
	var white_mat := mat(Color.WHITE, 0.25)
	for side in [-1.0, 1.0]:
		var eye_pos := Vector3(side * 0.095, 0.045, -0.165)
		var eye := _sphere(_head, eye_pos, 0.052, white_mat, Vector3(1, 1.15, 0.65))
		_eyes.append(eye)
		_sphere(_head, eye_pos + Vector3(0, 0, -0.028), 0.038, iris_mat, Vector3(1, 1.15, 0.5))
		_sphere(_head, eye_pos + Vector3(0, 0, -0.045), 0.019, pupil_mat, Vector3(0.75, 1.2, 0.5))
		var sparkle := _sphere(_head, eye_pos + Vector3(side * 0.014, 0.02, -0.052),
				0.010, white_mat)
		sparkle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Bigodes
	var whisker_mat := mat(Color(0.55, 0.50, 0.47), 0.5)
	for side in [-1.0, 1.0]:
		for j in range(3):
			_cylinder(_head, Vector3(side * 0.20, -0.05 + j * 0.025, -0.20), 0.0022, 0.24,
					whisker_mat, Vector3(0, side * deg_to_rad(18.0),
					side * deg_to_rad(96.0 + (j - 1) * 9.0)))

	# Pernas com pivo no quadril/ombro
	var leg_positions := [
		Vector3(-0.14 * width, 0.30, -0.24), Vector3(0.14 * width, 0.30, -0.24),
		Vector3(-0.15 * width, 0.30, 0.26), Vector3(0.15 * width, 0.30, 0.26),
	]
	for pos in leg_positions:
		var pivot := Node3D.new()
		pivot.position = pos
		_visual.add_child(pivot)
		_cylinder(pivot, Vector3(0, -0.13, 0), 0.052, 0.27, fur_mat)
		_sphere(pivot, Vector3(0, -0.27, -0.025), 0.058, light_mat, Vector3(1, 0.62, 1.35))
		_legs.append(pivot)

	# Rabo em segmentos curvando para cima
	var tail_parent: Node3D = _visual
	var tail_pos := Vector3(0, 0.46, 0.34)
	for i in range(4):
		var pivot := Node3D.new()
		pivot.position = tail_pos
		tail_parent.add_child(pivot)
		var seg_mat := dark_mat if (cfg.get("stripes", false) and i % 2 == 1) else fur_mat
		_cylinder(pivot, Vector3(0, 0.07, 0.045), 0.040 - i * 0.005, 0.17, seg_mat,
				Vector3(deg_to_rad(38.0), 0, 0))
		_tail_segments.append(pivot)
		tail_parent = pivot
		tail_pos = Vector3(0, 0.115, 0.095)

## Animacao de brincadeira/interacao (paw/scratch/roll/loaf/stretch/hop).
func play_action(kind: String, duration := 1.2) -> void:
	_action_kind = kind
	_action_t = 0.0
	_action_dur = duration

func _apply_action(delta: float) -> void:
	if _action_kind == "":
		return
	_action_t += delta
	var t := clampf(_action_t / _action_dur, 0.0, 1.0)
	var wave := sin(t * PI)
	match _action_kind:
		"paw":
			_visual.rotation.x += sin(t * TAU * 3.0) * 0.16 * wave
			_visual.position.y += absf(sin(t * TAU * 3.0)) * 0.05 * wave
		"scratch":
			_visual.rotation.x += -0.22 * wave + sin(t * TAU * 6.0) * 0.07 * wave
			_visual.position.y += 0.06 * wave
		"roll":
			_visual.rotation.z += sin(t * TAU) * 0.85 * wave
			_visual.position.y += sin(t * PI) * 0.05
		"loaf":
			_visual.scale.y *= 1.0 - 0.30 * wave
			_visual.scale.x *= 1.0 + 0.14 * wave
			_visual.scale.z *= 1.0 + 0.14 * wave
		"stretch":
			_visual.rotation.x += 0.30 * wave
			_visual.scale.z *= 1.0 + 0.18 * wave
			_visual.scale.y *= 1.0 - 0.12 * wave
		"hop":
			_visual.position.y += sin(t * PI) * 0.22
			_visual.rotation.y += sin(t * PI) * 0.5
	if t >= 1.0:
		_action_kind = ""

func set_active(value: bool) -> void:
	is_active = value
	if not value:
		_jump_buffer_timer = 0.0
		_wish_dir = Vector3.ZERO
		_wish_magnitude = 0.0
	if _ring:
		_ring.visible = value

## Peso de suavizacao exponencial independente de framerate:
## valor += (alvo - valor) * _exp_weight(rate, delta).
static func _exp_weight(rate: float, delta: float) -> float:
	return 1.0 - exp(-rate * delta)

func _physics_process(delta: float) -> void:
	_time += delta
	var grounded := is_on_floor()

	# --- entrada (analogica proporcional: magnitude do vetor importa) ---
	_wish_dir = Vector3.ZERO
	_wish_magnitude = 0.0
	sneaking = is_active and controls_enabled and Input.is_action_pressed("sneak")
	if is_active and controls_enabled:
		var input_vec := Input.get_vector("move_left", "move_right",
				"move_forward", "move_back")
		var magnitude := minf(input_vec.length(), 1.0)
		if magnitude > 0.01:
			# Curva leve: controle fino no comeco do analogico, cheio no fim.
			_wish_magnitude = pow(magnitude, 1.15)
			var basis_yaw := Basis(Vector3.UP, cam_yaw)
			_wish_dir = (basis_yaw * Vector3(input_vec.x, 0, input_vec.y)).normalized()
		if Input.is_action_just_pressed("jump"):
			_jump_buffer_timer = JUMP_BUFFER_TIME
		# Pulo de altura variavel: soltar o botao corta a subida.
		if Input.is_action_just_released("jump") and not _jump_cut_done \
				and velocity.y > jump_velocity * 0.35:
			velocity.y *= 0.45
			_jump_cut_done = true

	# --- coyote time + jump buffer ---
	if grounded:
		_coyote_timer = COYOTE_TIME
	else:
		_coyote_timer = maxf(_coyote_timer - delta, 0.0)
	_jump_buffer_timer = maxf(_jump_buffer_timer - delta, 0.0)
	if _jump_buffer_timer > 0.0 and (grounded or _coyote_timer > 0.0):
		velocity.y = jump_velocity
		_jump_buffer_timer = 0.0
		_coyote_timer = 0.0
		_jump_cut_done = false
		grounded = false
		_squash = Vector3(0.88, 1.16, 0.88)  # estica ao pular
		jumped.emit()

	# --- gravidade: sobe mais leve, cai mais pesado, leve flutuada no topo ---
	if not grounded:
		var gravity := GRAVITY_RISE if velocity.y > 0.0 else GRAVITY_FALL
		if absf(velocity.y) < 1.2:
			gravity *= 0.8
		velocity.y = maxf(velocity.y - gravity * delta, TERMINAL_VELOCITY)
	elif velocity.y < 0.0:
		velocity.y = -0.5

	# --- aceleracao/friccao exponenciais no plano ---
	var target := _wish_dir * speed * speed_multiplier * (0.42 if sneaking else 1.0) * _wish_magnitude
	var planar := Vector3(velocity.x, 0, velocity.z)
	var rate: float
	if grounded:
		if _wish_magnitude > 0.01:
			# Virar contra a velocidade responde mais rapido que acelerar reto.
			var opposing := planar.length() > 0.5 and \
					planar.normalized().dot(_wish_dir) < -0.2
			rate = 10.0 if opposing else 6.5
		else:
			rate = 9.0  # friccao: para suave, sem deslizar demais
	else:
		rate = 1.8  # controle no ar sem matar o embalo
	planar = planar.lerp(target, _exp_weight(rate, delta))
	velocity.x = planar.x
	velocity.z = planar.z

	var fall_speed := velocity.y
	var was_grounded := grounded
	move_and_slide()
	# Pouso: achata proporcional a queda (squash), recupera via mola abaixo.
	if not was_grounded and is_on_floor() and fall_speed < -2.0:
		landed.emit()
		var amount := clampf((-fall_speed - 2.0) / 9.0, 0.0, 1.0) * 0.22
		_squash = Vector3(1.0 + amount * 0.7, 1.0 - amount, 1.0 + amount * 0.7)
	_push_crates(delta)
	if is_on_floor() and is_active:
		_step_distance += Vector3(velocity.x, 0, velocity.z).length() * delta
		if _step_distance > (0.85 if sneaking else 0.62):
			_step_distance = 0.0
			stepped.emit()
	_animate(delta)

func _push_crates(delta: float) -> void:
	if not can_push or not is_active:
		return
	var planar := Vector3(velocity.x, 0, velocity.z)
	for i in range(get_slide_collision_count()):
		var collision := get_slide_collision(i)
		var collider := collision.get_collider()
		if collider is RigidBody3D and collider.is_in_group("pushable"):
			var push_dir := -collision.get_normal()
			push_dir.y = 0.0
			if push_dir.length() > 0.1:
				push_dir = push_dir.normalized()
				# So empurra andando contra a caixa; forca ~ a original,
				# mas independente de framerate e proporcional ao embalo.
				var into := planar.dot(push_dir)
				if into > 0.3:
					collider.apply_central_impulse(
							push_dir * 0.55 * clampf(into / 2.7, 0.35, 1.0)
							* delta * 60.0)

func _animate(delta: float) -> void:
	var planar := Vector3(velocity.x, 0, velocity.z)
	var planar_speed := planar.length()
	var speed_ratio := clampf(planar_speed / speed, 0.0, 1.0)
	var grounded := is_on_floor()

	# --- rotacao suave, mais agil quanto mais rapido anda ---
	# Corpo alinhado a velocidade REAL (nao ao input): sem deslizar de lado.
	var target_heading := _heading
	if planar_speed > 0.35:
		target_heading = atan2(-planar.x, -planar.z)
	elif _wish_magnitude > 0.05:
		target_heading = atan2(-_wish_dir.x, -_wish_dir.z)
	var turn_lambda := 4.0 + 5.0 * speed_ratio
	_heading = lerp_angle(_heading, target_heading,
			_exp_weight(turn_lambda, delta))
	_visual.rotation.y = _heading

	# --- lean: inclina para dentro da curva e com a aceleracao ---
	var heading_error := angle_difference(_heading, target_heading)
	var target_roll := clampf(heading_error * 0.30, -0.13, 0.13) \
			* clampf(speed_ratio + 0.25, 0.0, 1.0) if grounded else 0.0
	_lean_roll = lerpf(_lean_roll, target_roll, _exp_weight(8.0, delta))
	var forward := Vector3(-sin(_heading), 0, -cos(_heading))
	var accel_along := 0.0
	if delta > 0.0:
		accel_along = (planar - _prev_planar_velocity).dot(forward) / delta
	_prev_planar_velocity = planar
	var target_pitch: float
	if grounded:
		# Acelerar inclina para frente, frear inclina para tras; leve
		# inclinacao constante em velocidade.
		target_pitch = clampf(-accel_along * 0.006, -0.08, 0.07) \
				- speed_ratio * 0.03
	else:
		target_pitch = clampf(velocity.y * 0.018, -0.24, 0.20)
	_lean_pitch = lerpf(_lean_pitch, target_pitch, _exp_weight(7.0, delta))
	_visual.rotation.x = _lean_pitch
	_visual.rotation.z = _lean_roll

	# --- squash & stretch com recuperacao em mola ---
	var squash_target := Vector3(1.06, 0.82, 1.06) if sneaking else Vector3.ONE
	_squash = _squash.lerp(squash_target, _exp_weight(10.0, delta))
	_visual.scale = Vector3(_base_scale * _squash.x, _base_scale * _squash.y,
			_base_scale * _squash.z)

	if _using_model:
		_animate_model(planar_speed, grounded)
	else:
		_animate_procedural(delta, planar_speed, grounded)

	_apply_action(delta)

	# Sombra de contato: cheia no chao, clara e menor no ar (o blob
	# acompanha o gato, entao sem isso ele viraria um disco flutuante).
	if _blob != null and _blob_mat != null:
		var blob_color := _blob_mat.albedo_color
		blob_color.a = lerpf(blob_color.a, 1.0 if grounded else 0.45,
				_exp_weight(8.0, delta))
		_blob_mat.albedo_color = blob_color
		var blob_scale := lerpf(_blob.scale.x, 1.0 if grounded else 0.86,
				_exp_weight(8.0, delta))
		_blob.scale = Vector3(blob_scale, 1.0, blob_scale)

	# Anel do gato ativo: flutua, gira, balanca e pulsa a emissao/escala.
	if _ring != null and _ring.visible:
		var pulse := 0.5 + 0.5 * sin(_time * 4.0)
		_ring.position.y = 0.95 + sin(_time * 3.0) * 0.045
		_ring.rotation.y += delta * 1.6
		_ring.rotation.x = sin(_time * 2.2) * 0.16
		var ring_scale := 1.0 + pulse * 0.10
		_ring.scale = Vector3(ring_scale, 1.0, ring_scale)
		if _ring_mat != null:
			_ring_mat.emission_energy_multiplier = 0.9 + pulse * 0.7

## Estados do modelo .glb com crossfade e velocidade da animacao
## proporcional a velocidade real (passada nao desliza).
func _animate_model(planar_speed: float, grounded: bool) -> void:
	# Waddle sincronizado com a distancia percorrida: passo e deslocamento
	# andam juntos, sem deslizar sentado.
	var ratio := clampf(planar_speed / speed, 0.0, 1.0)
	if grounded and planar_speed > 0.15:
		_waddle_phase += planar_speed * get_physics_process_delta_time() * 3.4
		_visual.position.y = absf(sin(_waddle_phase)) * 0.035 * ratio
		_visual.rotation.z += sin(_waddle_phase) * 0.055 * ratio
	else:
		_visual.position.y = lerpf(_visual.position.y, 0.0, 0.2)
	if _anim_player == null:
		return
	var state: String
	if not grounded:
		state = "jump" if _anims.has("jump") else "run"
	elif planar_speed < 0.15:
		state = "idle"
	elif _anim_state == "run" and planar_speed > speed * 0.48:
		state = "run"  # histerese: nao fica alternando walk/run
	elif planar_speed > speed * 0.62:
		state = "run"
	else:
		state = "walk"
	_play_anim(state, 0.08 if state == "jump" else ANIM_BLEND)
	match state:
		"walk":
			_anim_player.speed_scale = clampf(
					planar_speed / (speed * 0.45), 0.7, 1.6)
		"run":
			_anim_player.speed_scale = clampf(
					planar_speed / (speed * 0.8), 0.8, 1.4)
		_:
			_anim_player.speed_scale = 1.0

func _animate_procedural(delta: float, planar_speed: float,
		grounded: bool) -> void:
	var moving := planar_speed > 0.3 and grounded
	if moving:
		_walk_phase += delta * planar_speed * 4.2
	for i in range(_legs.size()):
		var leg := _legs[i]
		if not grounded:
			leg.rotation.x = lerpf(leg.rotation.x, -0.55 if i < 2 else 0.45,
					_exp_weight(8.0, delta))
		elif moving:
			var phase_offset := 0.0 if (i == 0 or i == 3) else PI
			leg.rotation.x = sin(_walk_phase + phase_offset) * 0.65
		else:
			leg.rotation.x = lerpf(leg.rotation.x, 0.0, _exp_weight(8.0, delta))

	# Respiracao e balanco do corpo
	var bob := sin(_walk_phase * 2.0) * 0.018 if moving else sin(_time * 2.2) * 0.006
	_visual.position.y = bob
	if _head:
		_head.rotation.z = sin(_time * 1.3) * 0.045
		_head.rotation.y = sin(_time * 0.7) * 0.10 if not moving else 0.0

	# Rabo
	for i in range(_tail_segments.size()):
		_tail_segments[i].rotation.z = sin(_time * 2.6 - i * 0.7) * (0.16 + i * 0.05)
		_tail_segments[i].rotation.x = sin(_time * 1.8 - i * 0.5) * 0.06

	# Piscar
	_blink_timer -= delta
	var eye_scale := 1.0
	if _blink_timer < 0.0:
		_blink_timer = randf_range(1.8, 4.2)
	elif _blink_timer < 0.13:
		eye_scale = 0.12
	for eye in _eyes:
		eye.scale.y = lerpf(eye.scale.y, 1.15 * eye_scale, _exp_weight(30.0, delta))


## Posiciona o gato (cutscene/teleporte) sem velocidade residual.
func place_at(pos: Vector3, heading := 0.0) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	_heading = heading
	_visual.rotation.y = heading

func face_towards(point: Vector3) -> void:
	var d := point - global_position
	if Vector3(d.x, 0, d.z).length() > 0.05:
		_heading = atan2(-d.x, -d.z)
		_visual.rotation.y = _heading
