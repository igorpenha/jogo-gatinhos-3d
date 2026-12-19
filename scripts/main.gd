extends Node
## Minerva, Sirius & Dobe — Capítulo 1 completo: "O Peixe Dourado Desaparecido".
## Abertura -> menu -> investigação na sala/cozinha/quintal/andar de cima,
## com diálogos, objetivos, marcador, save automático e final com gancho.

const CatScript := preload("res://scripts/cat.gd")
const RoomScript := preload("res://scripts/room.gd")
const ChapterScript := preload("res://scripts/chapter.gd")
const CatFaceScript := preload("res://scripts/cat_face.gd")
const SAVE_PATH := "user://progresso.cfg"

const CREAM := Color(0.99, 0.95, 0.87)
const TEAL := Color(0.16, 0.62, 0.58)
const TEAL_DARK := Color(0.10, 0.45, 0.42)
const TEAL_LIGHT := Color(0.45, 0.82, 0.76)
const CORAL := Color(0.98, 0.48, 0.40)
const CORAL_DARK := Color(0.78, 0.30, 0.25)
const GOLD := Color(0.98, 0.78, 0.28)
const GOLD_DARK := Color(0.72, 0.50, 0.12)
const BROWN := Color(0.36, 0.24, 0.16)
const INK := Color(0.20, 0.17, 0.16)

const CAT_DEFS := [
	{"name": "Minerva", "fur": Color(0.72, 0.74, 0.78), "iris": Color(0.23, 0.53, 1.0),
		"speed": 3.4, "jump": 7.4, "scale": 0.94, "width": 0.9, "radius": 0.16,
		"ring": Color(0.35, 0.65, 1.0), "desc": "rápida, pula alto, passa em frestas",
		"meow": "meow_minerva"},
	{"name": "Sirius", "fur": Color(0.16, 0.15, 0.18), "iris": Color(0.85, 0.75, 0.25),
		"speed": 2.4, "jump": 5.5, "scale": 1.08, "width": 1.22, "radius": 0.24,
		"belly": true, "push": true, "ring": Color(0.98, 0.80, 0.30),
		"desc": "forte, empurra caixas, barriga que amortece",
		"meow": "meow_sirius"},
	{"name": "Dobe", "fur": Color(0.55, 0.54, 0.56), "iris": Color(0.25, 0.78, 0.42),
		"speed": 2.9, "jump": 6.4, "scale": 1.0, "width": 1.0, "radius": 0.20,
		"stripes": true, "ring": Color(0.35, 0.90, 0.50),
		"desc": "equilibrista, miado que distrai",
		"meow": "meow_dobe"},
]

enum State { SPLASH, MENU, OPTIONS, GAME, PAUSE, DONE }
var _state: State = State.SPLASH
var _options_return: State = State.MENU

var _ui: CanvasLayer
var _splash: Control
var _menu: Control
var _options: Control
var _howto: Control
var _hud: Control
var _pause_panel: Control
var _done_panel: Control
var _done_stats: Label
var _continue_btn: Button
var _splash_timer := 0.0
var _splash_faces: Array[Control] = []
var _joy_label: Label
var _remap_buttons: Dictionary = {}
var _listening_action := ""

var _world: Node3D
var _room: Node3D
var _chapter: Node3D
var _cats: Array = []
var _active := 0
var _camera: Camera3D
var _cam_yaw := 0.0
var _cam_pitch := 0.42
var _cam_dist := 5.2
var _cam_yaw_s := 0.0
var _cam_pitch_s := 0.42
var _cam_dist_s := 5.2
var _cam_target_s := Vector3.ZERO
var _cam_collision_dist := 8.5
var _cam_snap := true
var _cam_ignore_mouse_until := 0
var _movetest := false
var _movetest_dir := ""
var _toy_vel := {}
var _toy_busy := false
var _play_count := 0

# História
var _stage := 0
var _yarn_collected := 0
var _yarn_total := 10
var _yarn_ids: Array = []
var _elapsed := 0.0
var _finished := false
var _rex_distracted := 0.0
var _rex_catch_cooldown := 0.0
var _rex_patrol_i := 0
var _rex_patrol_timer := 0.0
var _vacuum_touch_cooldown := 0.0
var _tutorial_step := 0
var _tutorial_timer := 0.0

var _objective_label: Label
var _objective_pill: PanelContainer
var _yarn_label: Label
var _prompt_label: Label
var _prompt_pill: PanelContainer
var _cat_chips: Array[PanelContainer] = []
var _cat_chip_names: Array[Label] = []
var _toast_label: Label
var _toast_pill: PanelContainer
var _splash_card: PanelContainer
var _menu_card: PanelContainer
var _howto_card: PanelContainer
var _options_card: PanelContainer
var _pause_card: PanelContainer
var _done_card: PanelContainer
var _toast_timer := 0.0
var _title_label: Label
var _title_timer := 0.0
var _dialogue_panel: PanelContainer
var _dialogue_speaker: Label
var _dialogue_text: Label
var _dialogue_queue: Array = []
var _dialogue_active := false
var _dialogue_then: Callable

var _music_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_index := 0
var _selftest := false
var _playthrough := false
var _shot_path := ""
var _shot_menu := false

func _ready() -> void:
	randomize()
	var args := OS.get_cmdline_user_args()
	_selftest = args.has("--selftest")
	_playthrough = args.has("--playthrough")
	_shot_menu = args.has("--shot-menu")
	for arg in args:
		if arg.begins_with("--shot="):
			_shot_path = arg.trim_prefix("--shot=")
		if arg.begins_with("--movetest="):
			_movetest = true
			_movetest_dir = arg.trim_prefix("--movetest=")
	_setup_audio()
	_build_ui()
	_show_splash()
	Input.joy_connection_changed.connect(_on_joy_changed)
	if _movetest:
		_run_movetest()
	elif _selftest:
		_run_selftest()
	elif _playthrough:
		_run_playthrough()
	elif args.has("--bench"):
		_run_bench()
	elif _shot_path != "":
		_run_shot()

func _setup_audio() -> void:
	_music_player = AudioStreamPlayer.new()
	_music_player.bus = "Music"
	var stream: AudioStreamOggVorbis = load("res://assets/music.ogg")
	stream.loop = true
	_music_player.stream = stream
	add_child(_music_player)
	_music_player.play()
	for i in range(8):
		var player := AudioStreamPlayer.new()
		player.bus = "SFX"
		add_child(player)
		_sfx_players.append(player)

func play_sfx(sfx_name: String, pitch := 1.0, volume_db := 0.0) -> void:
	var path := "res://assets/sfx/" + sfx_name + ".ogg"
	if not ResourceLoader.exists(path):
		return
	var player := _sfx_players[_sfx_index]
	_sfx_index = (_sfx_index + 1) % _sfx_players.size()
	player.stream = load(path)
	player.pitch_scale = pitch
	player.volume_db = volume_db
	player.play()

# ---------------------------------------------------------------- UI helpers
## Fundo desenhado do menu/splash: céu em degradê (TextureRect embaixo),
## sol, nuvens, colinas, cerca branca, flores e pegadas — tudo vetorial,
## redesenhado no tamanho real da janela (aspect expand), sem assets.
class BackdropArt:
	extends Control

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _ellipse(center: Vector2, radii: Vector2, color: Color,
			rot := 0.0) -> void:
		draw_set_transform(center, rot,
				Vector2(radii.x / 10.0, radii.y / 10.0))
		draw_circle(Vector2.ZERO, 10.0, color)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _cloud(center: Vector2, s: float, alpha: float) -> void:
		var c := Color(1.0, 1.0, 1.0, alpha)
		_ellipse(center, Vector2(58, 20) * s, c)
		_ellipse(center + Vector2(-38, 6) * s, Vector2(38, 15) * s, c)
		_ellipse(center + Vector2(40, 7) * s, Vector2(42, 16) * s, c)
		_ellipse(center + Vector2(4, -13) * s, Vector2(36, 18) * s, c)

	func _hill(base_y: float, amp: float, phase: float, color: Color) -> void:
		var pts := PackedVector2Array()
		var steps := 28
		for i in range(steps + 1):
			var t := float(i) / float(steps)
			var y := base_y - (sin(t * PI * 1.6 + phase) * 0.5 + 0.5) * amp \
					- sin(t * PI) * amp * 0.35
			pts.append(Vector2(t * size.x, y))
		pts.append(Vector2(size.x, size.y))
		pts.append(Vector2(0.0, size.y))
		draw_colored_polygon(pts, color)

	func _paw(center: Vector2, s: float, rot: float) -> void:
		var c := Color(0.42, 0.28, 0.18, 0.16)
		_ellipse(center, Vector2(13, 10) * s, c, rot)
		for off in [Vector2(-14, -9), Vector2(-5, -14),
				Vector2(5, -14), Vector2(14, -9)]:
			_ellipse(center + off.rotated(rot) * s,
					Vector2(4.6, 6.0) * s, c, rot)

	func _draw() -> void:
		if size.x < 10.0 or size.y < 10.0:
			return
		var w := size.x
		var h := size.y
		# Sol com halo quente no canto superior direito
		var sun := Vector2(w * 0.875, h * 0.155)
		var sr := minf(w, h) * 0.085
		draw_circle(sun, sr * 1.9, Color(1.0, 0.85, 0.45, 0.20))
		draw_circle(sun, sr * 1.45, Color(1.0, 0.87, 0.50, 0.28))
		draw_circle(sun, sr, Color(1.0, 0.90, 0.55, 0.95))
		draw_circle(sun - Vector2(sr * 0.25, sr * 0.25), sr * 0.55,
				Color(1.0, 0.96, 0.75, 0.80))
		_cloud(Vector2(w * 0.13, h * 0.13), 1.0, 0.55)
		_cloud(Vector2(w * 0.70, h * 0.09), 0.72, 0.42)
		_cloud(Vector2(w * 0.34, h * 0.07), 0.55, 0.35)
		# Passarinhos discretos
		var bird := Color(0.25, 0.42, 0.44, 0.55)
		for bp in [Vector2(w * 0.24, h * 0.20), Vector2(w * 0.285, h * 0.235),
				Vector2(w * 0.78, h * 0.27)]:
			draw_arc(bp + Vector2(-9, 0), 9.0, PI * 1.08, PI * 1.92, 10,
					bird, 2.4, true)
			draw_arc(bp + Vector2(9, 0), 9.0, PI * 1.08, PI * 1.92, 10,
					bird, 2.4, true)
		# Colinas em duas camadas
		_hill(h * 0.90, h * 0.075, 0.4, Color(0.58, 0.80, 0.60, 0.85))
		_hill(h * 0.965, h * 0.055, 2.4, Color(0.42, 0.72, 0.50, 0.95))
		# Cerca branca baixinha (a do quintal da casa)
		var fence_y := h * 0.925
		var rail := Color(1.0, 0.97, 0.90, 0.80)
		draw_rect(Rect2(0, fence_y + 12, w, 5), rail)
		draw_rect(Rect2(0, fence_y + 30, w, 5), rail)
		var x := 14.0
		while x < w:
			draw_colored_polygon(PackedVector2Array([
					Vector2(x, fence_y + 44), Vector2(x, fence_y + 6),
					Vector2(x + 7, fence_y - 4), Vector2(x + 14, fence_y + 6),
					Vector2(x + 14, fence_y + 44)]),
					Color(1.0, 0.98, 0.92, 0.88))
			x += 46.0
		# Flores pontilhadas na grama (posições determinísticas)
		var flower_colors := [Color(0.98, 0.48, 0.40, 0.85),
				Color(0.98, 0.78, 0.28, 0.9), Color(1.0, 1.0, 1.0, 0.85)]
		for i in range(46):
			var fx := fmod(float(i) * 173.3, w)
			var fy := h * 0.935 + fmod(float(i) * 57.7, h * 0.055)
			draw_circle(Vector2(fx, fy), 3.2, flower_colors[i % 3])
			draw_circle(Vector2(fx, fy), 1.3, Color(1.0, 0.95, 0.75, 0.9))
		# Trilha de pegadas subindo da esquerda até o cartão do menu
		for i in range(6):
			var t := float(i) / 5.0
			_paw(Vector2(lerpf(w * 0.045, w * 0.30, t),
					lerpf(h * 0.965, h * 0.80, t)
					+ (8.0 if i % 2 == 0 else -8.0)), 0.9, -0.5)

func _label(text: String, size: int, color := INK,
		align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label

## Título com contorno creme + sombra quente (cara de logo de jogo indie).
func _display_label(text: String, size: int, color: Color,
		outline := Color(1.0, 0.98, 0.92, 0.92), outline_size := 7) -> Label:
	var label := _label(text, size, color)
	label.add_theme_color_override("font_outline_color", outline)
	label.add_theme_constant_override("outline_size", outline_size)
	label.add_theme_color_override("font_shadow_color",
			Color(0.35, 0.20, 0.10, 0.38))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 3)
	label.add_theme_constant_override("shadow_outline_size", 5)
	return label

## StyleBox cartoon: borda escura com base grossa (efeito 3D) + sombra quente.
func _flat(bg: Color, radius: int, border: Color, border_w: int,
		bottom_w: int, shadow_alpha := 0.22) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.set_corner_radius_all(radius)
	style.border_color = border
	style.border_width_left = border_w
	style.border_width_right = border_w
	style.border_width_top = border_w
	style.border_width_bottom = bottom_w
	style.shadow_color = Color(0.30, 0.18, 0.10, shadow_alpha)
	style.shadow_size = 8
	style.shadow_offset = Vector2(0, 4)
	style.anti_aliasing = true
	return style

func _scale_to(control: Control, target: float, duration := 0.14) -> void:
	if control.has_meta("scale_tween"):
		(control.get_meta("scale_tween") as Tween).kill()
	var tween := create_tween()
	tween.tween_property(control, "scale", Vector2(target, target), duration) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	control.set_meta("scale_tween", tween)

func _button(text: String, min_size := Vector2(380, 56),
		primary := false) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = min_size
	button.add_theme_font_size_override("font_size",
			27 if min_size.y >= 54.0 else 22)
	var base := CORAL if primary else TEAL
	var edge := CORAL_DARK if primary else TEAL_DARK
	var normal := _flat(base, 18, edge, 2, 6, 0.26)
	normal.content_margin_left = 22
	normal.content_margin_right = 22
	normal.content_margin_top = 9
	normal.content_margin_bottom = 12
	var hover := _flat(base.lightened(0.12), 18, GOLD_DARK, 2, 7, 0.34)
	hover.content_margin_left = 22
	hover.content_margin_right = 22
	hover.content_margin_top = 8
	hover.content_margin_bottom = 13
	hover.shadow_size = 12
	hover.shadow_offset = Vector2(0, 6)
	var pressed := _flat(base.darkened(0.10), 18, edge.darkened(0.15), 2, 2,
			0.16)
	pressed.content_margin_left = 22
	pressed.content_margin_right = 22
	pressed.content_margin_top = 13
	pressed.content_margin_bottom = 9
	pressed.shadow_size = 3
	pressed.shadow_offset = Vector2(0, 2)
	var focus := _flat(Color(0, 0, 0, 0), 18, GOLD, 3, 3, 0.0)
	focus.shadow_size = 0
	focus.shadow_offset = Vector2.ZERO
	var disabled := _flat(Color(0.82, 0.78, 0.72), 18,
			Color(0.62, 0.58, 0.52), 2, 5, 0.12)
	disabled.content_margin_left = 22
	disabled.content_margin_right = 22
	disabled.content_margin_top = 9
	disabled.content_margin_bottom = 12
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_color_override("font_focus_color", Color.WHITE)
	button.add_theme_color_override("font_disabled_color",
			Color(0.48, 0.44, 0.40))
	button.add_theme_color_override("font_shadow_color",
			Color(0.25, 0.12, 0.06, 0.40))
	button.add_theme_constant_override("shadow_offset_x", 1)
	button.add_theme_constant_override("shadow_offset_y", 2)
	# Cresce um tiquinho no hover/foco e afunda ao apertar
	button.resized.connect(func() -> void:
		button.pivot_offset = button.size * 0.5)
	button.mouse_entered.connect(func() -> void: _scale_to(button, 1.035))
	button.mouse_exited.connect(func() -> void:
		if not button.has_focus():
			_scale_to(button, 1.0))
	button.focus_entered.connect(func() -> void: _scale_to(button, 1.035))
	button.focus_exited.connect(func() -> void:
		if not button.is_hovered():
			_scale_to(button, 1.0))
	button.button_down.connect(func() -> void: _scale_to(button, 0.98, 0.07))
	button.button_up.connect(func() -> void:
		_scale_to(button, 1.035 if button.is_hovered() or button.has_focus()
				else 1.0, 0.10))
	button.pressed.connect(func() -> void: play_sfx("click"))
	return button

func _panel(accent := TEAL, pad_h := 32, pad_v := 26,
		alpha := 0.96) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := _flat(Color(CREAM.r, CREAM.g, CREAM.b, alpha), 26,
			accent.darkened(0.05), 3, 7, 0.30)
	style.shadow_size = 18
	style.shadow_offset = Vector2(0, 7)
	style.content_margin_left = pad_h
	style.content_margin_right = pad_h
	style.content_margin_top = pad_v
	style.content_margin_bottom = pad_v
	panel.add_theme_stylebox_override("panel", style)
	panel.resized.connect(func() -> void:
		panel.pivot_offset = panel.size * 0.5)
	return panel

## Cápsula arredondada do HUD (objetivo, prompt, toast, dica).
func _pill(bg: Color, accent: Color, pad_h := 24, pad_v := 9) -> PanelContainer:
	var pill := PanelContainer.new()
	var style := _flat(bg, 24, accent, 2, 5, 0.30)
	style.shadow_size = 10
	style.shadow_offset = Vector2(0, 4)
	style.content_margin_left = pad_h
	style.content_margin_right = pad_h
	style.content_margin_top = pad_v
	style.content_margin_bottom = pad_v
	pill.add_theme_stylebox_override("panel", style)
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.resized.connect(func() -> void:
		pill.pivot_offset = pill.size * 0.5)
	return pill

## Entrada suave de cartão (fade + leve zoom). Desligada em shot/testes para
## a captura nunca pegar a UI no meio da transição.
func _pop_in(card: Control) -> void:
	if card == null:
		return
	if _shot_path != "" or _selftest or _playthrough:
		card.modulate = Color.WHITE
		card.scale = Vector2.ONE
		return
	if card.has_meta("pop_tween"):
		(card.get_meta("pop_tween") as Tween).kill()
	card.modulate = Color(1, 1, 1, 0)
	card.scale = Vector2(0.955, 0.955)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(card, "modulate:a", 1.0, 0.22) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(card, "scale", Vector2.ONE, 0.30) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	card.set_meta("pop_tween", tween)

func _sky_texture() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.60, 0.86, 0.86))
	gradient.set_color(1, Color(1.0, 0.80, 0.60))
	gradient.add_point(0.45, Color(0.92, 0.93, 0.78))
	gradient.add_point(0.75, Color(1.0, 0.88, 0.68))
	var tex := GradientTexture2D.new()
	tex.gradient = gradient
	tex.width = 32
	tex.height = 512
	tex.fill = GradientTexture2D.FILL_LINEAR
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 1.0)
	return tex

func _background() -> Control:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sky := TextureRect.new()
	sky.texture = _sky_texture()
	sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky.stretch_mode = TextureRect.STRETCH_SCALE
	sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(sky)
	var art := BackdropArt.new()
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(art)
	return root

func _dim(alpha := 0.52) -> ColorRect:
	var dim := ColorRect.new()
	dim.color = Color(0.20, 0.14, 0.10, alpha)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	return dim

func _circle_icon(fill: Color, border: Color) -> ImageTexture:
	var img := Image.create(30, 30, false, Image.FORMAT_RGBA8)
	for y in range(30):
		for x in range(30):
			var d := Vector2(x - 14.5, y - 14.5).length()
			if d <= 11.0:
				img.set_pixel(x, y, fill)
			elif d <= 14.0:
				img.set_pixel(x, y, border)
	return ImageTexture.create_from_image(img)

func _style_slider(slider: HSlider) -> void:
	var track := _flat(Color(0.88, 0.82, 0.72), 7,
			Color(0.72, 0.64, 0.52), 1, 2, 0.10)
	track.content_margin_top = 6
	track.content_margin_bottom = 6
	var filled := _flat(TEAL, 7, TEAL_DARK, 1, 2, 0.12)
	filled.content_margin_top = 6
	filled.content_margin_bottom = 6
	var filled_hover := _flat(TEAL_LIGHT, 7, TEAL_DARK, 1, 2, 0.12)
	filled_hover.content_margin_top = 6
	filled_hover.content_margin_bottom = 6
	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", filled)
	slider.add_theme_stylebox_override("grabber_area_highlight", filled_hover)
	slider.add_theme_icon_override("grabber",
			_circle_icon(CORAL, Color(1.0, 0.98, 0.92)))
	slider.add_theme_icon_override("grabber_highlight",
			_circle_icon(CORAL.lightened(0.15), GOLD))

func _style_check(check: CheckBox) -> void:
	check.add_theme_font_size_override("font_size", 21)
	check.add_theme_color_override("font_color", INK)
	check.add_theme_color_override("font_hover_color", TEAL_DARK)
	check.add_theme_color_override("font_pressed_color", INK)
	check.add_theme_color_override("font_focus_color", INK)
	var hover := _flat(Color(1.0, 0.98, 0.92, 0.85), 12,
			TEAL_LIGHT, 2, 3, 0.10)
	hover.content_margin_left = 10
	hover.content_margin_right = 10
	hover.content_margin_top = 4
	hover.content_margin_bottom = 5
	check.add_theme_stylebox_override("hover", hover)
	check.add_theme_stylebox_override("pressed", hover.duplicate())
	var focus := _flat(Color(0, 0, 0, 0), 12, GOLD, 3, 3, 0.0)
	focus.shadow_size = 0
	focus.shadow_offset = Vector2.ZERO
	check.add_theme_stylebox_override("focus", focus)

func _cat_face(def: Dictionary, face_size: float) -> Control:
	var face: Control = CatFaceScript.new()
	face.custom_minimum_size = Vector2(face_size, face_size)
	face.setup(def.fur, def.iris, def.get("stripes", false), def.get("belly", false))
	return face

func _centered(child: Control) -> CenterContainer:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.add_child(child)
	return center

func _faces_row(face_size: float, collect: Array = []) -> HBoxContainer:
	var faces := HBoxContainer.new()
	faces.alignment = BoxContainer.ALIGNMENT_CENTER
	faces.add_theme_constant_override("separation", 16)
	for def in CAT_DEFS:
		# Cada carinha ganha um medalhão creme com aro na cor do gatinho
		var medal := PanelContainer.new()
		var style := _flat(Color(1.0, 0.98, 0.93, 0.94),
				int(face_size * 0.34), def.ring, 3, 6, 0.24)
		style.set_content_margin_all(7)
		medal.add_theme_stylebox_override("panel", style)
		var face := _cat_face(def, face_size)
		medal.add_child(face)
		faces.add_child(medal)
		collect.append(face)
	return faces

func _build_ui() -> void:
	_ui = CanvasLayer.new()
	add_child(_ui)
	_build_splash()
	_build_menu()
	_build_howto()
	_build_options()
	_build_hud()
	_build_pause()
	_build_done()

func _build_splash() -> void:
	_splash = Control.new()
	_splash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_splash.add_child(_background())
	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 8)
	vbox.add_child(_faces_row(150, _splash_faces))
	vbox.add_child(_display_label("Minerva, Sirius & Dobe", 66, TEAL_DARK))
	vbox.add_child(_display_label("A Grande Aventura da Casa", 36, CORAL,
			Color(1.0, 0.98, 0.92, 0.92), 5))
	vbox.add_child(_label("—  •  —", 18, GOLD_DARK))
	vbox.add_child(_label("Capítulo 1 — O Peixe Dourado Desaparecido", 25, INK))
	vbox.add_child(_label("clique ou aperte qualquer tecla", 18,
			Color(0.45, 0.40, 0.36)))
	_splash_card = _panel(TEAL, 52, 30, 0.90)
	_splash_card.add_child(vbox)
	_splash.add_child(_centered(_splash_card))
	_ui.add_child(_splash)

func _build_menu() -> void:
	_menu = Control.new()
	_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.add_child(_background())
	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 10)
	vbox.add_child(_faces_row(92))
	vbox.add_child(_display_label("Minerva, Sirius & Dobe", 52, TEAL_DARK))
	vbox.add_child(_label("O aquário amanheceu vazio... cadê o Bolha?", 22,
			Color(0.38, 0.30, 0.26)))
	_continue_btn = _button("▶  Continuar", Vector2(380, 56), true)
	_continue_btn.pressed.connect(func() -> void: start_game(true))
	vbox.add_child(_continue_btn)
	var play_btn := _button("▶  Novo jogo", Vector2(380, 56), true)
	play_btn.pressed.connect(func() -> void: start_game(false))
	vbox.add_child(play_btn)
	var howto_btn := _button("?  Como jogar")
	howto_btn.pressed.connect(func() -> void:
		_menu.visible = false
		_howto.visible = true
		_pop_in(_howto_card))
	vbox.add_child(howto_btn)
	var options_btn := _button("Opções")
	options_btn.pressed.connect(func() -> void: _show_options(State.MENU))
	vbox.add_child(options_btn)
	var quit_btn := _button("×  Sair")
	quit_btn.pressed.connect(func() -> void: get_tree().quit())
	vbox.add_child(quit_btn)
	vbox.add_child(_label("Capítulo 1 completo — sala, cozinha, quintal e andar de cima",
			16, Color(0.45, 0.40, 0.36)))
	_menu_card = _panel(TEAL, 48, 22, 0.90)
	_menu_card.add_child(vbox)
	_menu.add_child(_centered(_menu_card))
	_menu.visible = false
	_ui.add_child(_menu)

func _build_howto() -> void:
	_howto = Control.new()
	_howto.set_anchors_preset(Control.PRESET_FULL_RECT)
	_howto.add_child(_background())
	_howto.add_child(_dim(0.42))
	var panel := _panel(CORAL, 36, 24, 0.97)
	_howto_card = panel
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	vbox.add_child(_display_label("Como jogar", 40, TEAL_DARK,
			Color(1.0, 0.98, 0.92, 0.92), 5))
	var lines := [
		"Troque de gatinho o tempo todo: cada um tem um talento.",
		"• Minerva — rápida, pula alto, passa em frestas (mas odeia água).",
		"• Sirius — forte: empurra caixas e derruba coisas pesadas.",
		"• Dobe — equilibrista; o miado dele distrai o Rex.",
		"",
		"Siga o marcador dourado ! e o objetivo no topo da tela.",
		"Perto de algo importante, aperte Interagir (F / botão X).",
		"Miar: G / botão Y.  Andar devagarinho (furtivo): Shift / botão B.",
		"Trocar de gato: Q/E ou LB/RB.",
		"Câmera: mouse ou analógico direito; rodinha aproxima.",
		"",
		"Sem game over: se o Rex te pegar, você volta pra portinha.",
		"Esconda-se nos arbustos e ache os 10 novelos escondidos!",
		"O progresso salva sozinho a cada pista encontrada.",
	]
	for line in lines:
		var line_label := _label(line, 20, INK, HORIZONTAL_ALIGNMENT_LEFT)
		if line.begins_with("•"):
			line_label.add_theme_color_override("font_color", TEAL_DARK)
		vbox.add_child(line_label)
	var back_btn := _button("◀  Voltar", Vector2(320, 52), true)
	back_btn.pressed.connect(func() -> void:
		_howto.visible = false
		_menu.visible = true
		_pop_in(_menu_card))
	vbox.add_child(back_btn)
	panel.add_child(vbox)
	_howto.add_child(_centered(panel))
	_howto.visible = false
	_ui.add_child(_howto)

func _build_options() -> void:
	_options = Control.new()
	_options.set_anchors_preset(Control.PRESET_FULL_RECT)
	_options.add_child(_dim(0.48))
	var panel := _panel(TEAL, 30, 22, 0.97)
	_options_card = panel
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(660, 580)
	panel.add_child(scroll)
	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 10)
	scroll.add_child(vbox)
	vbox.add_child(_display_label("Opções", 40, TEAL_DARK,
			Color(1.0, 0.98, 0.92, 0.92), 5))
	vbox.add_child(_label("Volume da música", 20, INK, HORIZONTAL_ALIGNMENT_LEFT))
	var music_slider := HSlider.new()
	music_slider.min_value = 0.0
	music_slider.max_value = 1.0
	music_slider.step = 0.01
	music_slider.value = Settings.music_volume
	music_slider.custom_minimum_size = Vector2(580, 36)
	_style_slider(music_slider)
	music_slider.value_changed.connect(func(value: float) -> void:
		Settings.music_volume = value
		Settings.apply_audio()
		Settings.save_settings())
	vbox.add_child(music_slider)
	vbox.add_child(_label("Volume dos efeitos (miados, pulos...)", 20, INK,
			HORIZONTAL_ALIGNMENT_LEFT))
	var sfx_slider := HSlider.new()
	sfx_slider.min_value = 0.0
	sfx_slider.max_value = 1.0
	sfx_slider.step = 0.01
	sfx_slider.value = Settings.sfx_volume
	sfx_slider.custom_minimum_size = Vector2(580, 36)
	_style_slider(sfx_slider)
	sfx_slider.value_changed.connect(func(value: float) -> void:
		Settings.sfx_volume = value
		Settings.apply_audio()
		Settings.save_settings())
	vbox.add_child(sfx_slider)
	var fullscreen_check := CheckBox.new()
	fullscreen_check.text = "Tela cheia"
	_style_check(fullscreen_check)
	fullscreen_check.button_pressed = Settings.fullscreen
	fullscreen_check.toggled.connect(func(on: bool) -> void:
		Settings.fullscreen = on
		Settings.apply_video()
		Settings.save_settings())
	vbox.add_child(fullscreen_check)
	var shadows_check := CheckBox.new()
	shadows_check.text = "Sombras (vale ao iniciar o jogo)"
	_style_check(shadows_check)
	shadows_check.button_pressed = Settings.shadows
	shadows_check.toggled.connect(func(on: bool) -> void:
		Settings.shadows = on
		Settings.save_settings())
	vbox.add_child(shadows_check)
	var invert_check := CheckBox.new()
	invert_check.text = "Inverter câmera (mouse/analógico vertical)"
	_style_check(invert_check)
	invert_check.button_pressed = Settings.invert_camera_y
	invert_check.toggled.connect(func(on: bool) -> void:
		Settings.invert_camera_y = on
		Settings.save_settings())
	vbox.add_child(invert_check)
	vbox.add_child(_display_label("Controles — clique numa tecla para remapear",
			25, TEAL_DARK, Color(1.0, 0.98, 0.92, 0.92), 4))
	_joy_label = _label(Settings.joypad_status(), 17, Color(0.35, 0.32, 0.30))
	vbox.add_child(_joy_label)
	for action in Settings.ACTIONS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var name_label := _label(Settings.ACTION_LABELS[action], 19, INK,
				HORIZONTAL_ALIGNMENT_LEFT)
		name_label.custom_minimum_size = Vector2(270, 0)
		row.add_child(name_label)
		var key_btn := _button(Settings.key_label(action), Vector2(160, 42))
		key_btn.add_theme_font_size_override("font_size", 20)
		key_btn.pressed.connect(_begin_remap.bind(action))
		row.add_child(key_btn)
		_remap_buttons[action] = key_btn
		row.add_child(_label(Settings.JOY_LABELS[action], 16,
				Color(0.45, 0.40, 0.36), HORIZONTAL_ALIGNMENT_LEFT))
		vbox.add_child(row)
	vbox.add_child(_label("Mouse: gira a câmera — Q/E troca de gato — rodinha aproxima",
			16, Color(0.45, 0.40, 0.36)))
	vbox.add_child(_label("Joystick: analógico esquerdo move, direito gira a câmera",
			16, Color(0.45, 0.40, 0.36)))
	var reset_btn := _button("Restaurar controles padrão", Vector2(420, 50))
	reset_btn.pressed.connect(func() -> void:
		Settings.reset_keybinds()
		_refresh_remap_buttons())
	vbox.add_child(reset_btn)
	var back_btn := _button("◀  Voltar", Vector2(420, 54), true)
	back_btn.pressed.connect(_close_options)
	vbox.add_child(back_btn)
	_options.add_child(_centered(panel))
	_options.visible = false
	_ui.add_child(_options)

func _refresh_remap_buttons() -> void:
	for action in Settings.ACTIONS:
		(_remap_buttons[action] as Button).text = Settings.key_label(action)

func _begin_remap(action: String) -> void:
	_listening_action = action
	(_remap_buttons[action] as Button).text = "aperte uma tecla..."

func _shadow_label(text: String, size: int, color: Color) -> Label:
	var label := _label(text, size, color)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	return label

## Cápsula centrada numa faixa da tela (prompt/toast do HUD).
func _centered_pill(pill: PanelContainer, top: float,
		bottom: float) -> CenterContainer:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	center.offset_top = top
	center.offset_bottom = bottom
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(pill)
	return center

func _chip_style(def: Dictionary, active: bool) -> StyleBoxFlat:
	var style := _flat(
			Color(CREAM.r, CREAM.g, CREAM.b, 0.96 if active else 0.60),
			16, def.ring if active else Color(1.0, 0.98, 0.92, 0.75),
			4 if active else 2, 7 if active else 4,
			0.34 if active else 0.18)
	style.content_margin_left = 7
	style.content_margin_right = 7
	style.content_margin_top = 6
	style.content_margin_bottom = 7
	if active:
		style.shadow_size = 12
		style.shadow_offset = Vector2(0, 5)
	return style

func _build_hud() -> void:
	_hud = Control.new()
	_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Objetivo + novelos numa cápsula creme no topo
	_objective_pill = _pill(Color(CREAM.r, CREAM.g, CREAM.b, 0.90), TEAL,
			44, 8)
	var top_box := VBoxContainer.new()
	top_box.add_theme_constant_override("separation", 0)
	top_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_objective_label = _display_label("", 23, TEAL_DARK,
			Color(1.0, 0.98, 0.92, 0.85), 0)
	top_box.add_child(_objective_label)
	_yarn_label = _label("", 20, GOLD_DARK)
	top_box.add_child(_yarn_label)
	_objective_pill.add_child(top_box)
	var top_center := CenterContainer.new()
	top_center.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_center.offset_top = 10
	top_center.offset_bottom = 92
	top_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_center.add_child(_objective_pill)
	_hud.add_child(top_center)
	# Cartão de título do ato (dourado com contorno escuro)
	_title_label = _display_label("", 46, Color(1.0, 0.92, 0.66),
			Color(0.30, 0.19, 0.10, 0.92), 10)
	_title_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_title_label.offset_top = 98
	_title_label.offset_bottom = 158
	_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_title_label)
	# Prompt de interação: cápsula escura com aro dourado
	_prompt_pill = _pill(Color(0.16, 0.13, 0.11, 0.78), GOLD, 26, 10)
	_prompt_label = _label("", 25, Color(1.0, 0.95, 0.78))
	_prompt_pill.add_child(_prompt_label)
	_prompt_pill.visible = false
	_hud.add_child(_centered_pill(_prompt_pill, -212, -160))
	# Toast: cápsula teal com base coral
	_toast_pill = _pill(Color(TEAL_DARK.r, TEAL_DARK.g, TEAL_DARK.b, 0.92),
			CORAL, 26, 10)
	_toast_label = _label("", 25, Color.WHITE)
	_toast_label.add_theme_color_override("font_shadow_color",
			Color(0.10, 0.20, 0.18, 0.55))
	_toast_label.add_theme_constant_override("shadow_offset_x", 1)
	_toast_label.add_theme_constant_override("shadow_offset_y", 2)
	_toast_pill.add_child(_toast_label)
	_toast_pill.visible = false
	_hud.add_child(_centered_pill(_toast_pill, -156, -106))
	# Chips dos gatinhos (canto inferior esquerdo)
	var chips := HBoxContainer.new()
	chips.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	chips.position = Vector2(16, -128)
	chips.add_theme_constant_override("separation", 10)
	chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for def in CAT_DEFS:
		var chip := PanelContainer.new()
		chip.add_theme_stylebox_override("panel", _chip_style(def, false))
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.resized.connect(func() -> void:
			chip.pivot_offset = Vector2(chip.size.x * 0.5, chip.size.y))
		var chip_box := VBoxContainer.new()
		chip_box.alignment = BoxContainer.ALIGNMENT_CENTER
		chip_box.add_theme_constant_override("separation", 2)
		chip_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var face := _cat_face(def, 54)
		face.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip_box.add_child(face)
		var name_label := _label(def.name, 16, INK)
		name_label.custom_minimum_size = Vector2(80, 0)
		name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip_box.add_child(name_label)
		chip.add_child(chip_box)
		chips.add_child(chip)
		_cat_chips.append(chip)
		_cat_chip_names.append(name_label)
	_hud.add_child(chips)
	# Dica de controles: cápsula discreta no canto inferior direito
	var hint_pill := _pill(Color(0.16, 0.13, 0.11, 0.48),
			Color(1.0, 0.98, 0.92, 0.35), 16, 6)
	var hint := _label(
			"WASD mover · Espaço pular · Q/E trocar · F interagir · G miar · Shift furtivo · Esc pausa",
			15, Color(1, 1, 1, 0.92))
	hint_pill.add_child(hint)
	hint_pill.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	hint_pill.offset_left = -812
	hint_pill.offset_top = -46
	hint_pill.offset_right = -14
	hint_pill.offset_bottom = -10
	_hud.add_child(hint_pill)
	# Caixa de diálogo
	_dialogue_panel = _panel(CORAL, 28, 14, 0.97)
	_dialogue_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_dialogue_panel.offset_left = 170
	_dialogue_panel.offset_right = -170
	_dialogue_panel.offset_top = -222
	_dialogue_panel.offset_bottom = -104
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 3)
	_dialogue_speaker = _display_label("", 22, TEAL_DARK,
			Color(1.0, 0.98, 0.92, 0.85), 0)
	_dialogue_speaker.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	dv.add_child(_dialogue_speaker)
	_dialogue_text = _label("", 25, INK, HORIZONTAL_ALIGNMENT_LEFT)
	_dialogue_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialogue_text.add_theme_constant_override("line_spacing", 4)
	dv.add_child(_dialogue_text)
	dv.add_child(_label("F / X / clique para continuar ▸", 15,
			GOLD_DARK, HORIZONTAL_ALIGNMENT_RIGHT))
	_dialogue_panel.add_child(dv)
	_dialogue_panel.visible = false
	_hud.add_child(_dialogue_panel)
	_hud.visible = false
	_ui.add_child(_hud)

func _build_pause() -> void:
	_pause_panel = Control.new()
	_pause_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_panel.add_child(_dim(0.46))
	var panel := _panel(TEAL, 40, 28, 0.97)
	_pause_card = panel
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	vbox.add_child(_faces_row(64))
	vbox.add_child(_display_label("Pausa", 42, TEAL_DARK,
			Color(1.0, 0.98, 0.92, 0.92), 5))
	var resume_btn := _button("▶  Continuar", Vector2(380, 56), true)
	resume_btn.pressed.connect(_resume_game)
	vbox.add_child(resume_btn)
	var options_btn := _button("Opções")
	options_btn.pressed.connect(func() -> void: _show_options(State.PAUSE))
	vbox.add_child(options_btn)
	var menu_btn := _button("◀  Salvar e voltar ao menu")
	menu_btn.pressed.connect(func() -> void:
		_save_progress()
		_back_to_menu())
	vbox.add_child(menu_btn)
	panel.add_child(vbox)
	_pause_panel.add_child(_centered(panel))
	_pause_panel.visible = false
	_ui.add_child(_pause_panel)

func _build_done() -> void:
	_done_panel = Control.new()
	_done_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_done_panel.add_child(_dim(0.42))
	var panel := _panel(GOLD, 40, 26, 0.97)
	_done_card = panel
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 11)
	vbox.add_child(_faces_row(80))
	vbox.add_child(_display_label("Capítulo 1 concluído!", 42, TEAL_DARK,
			Color(1.0, 0.98, 0.92, 0.92), 5))
	vbox.add_child(_label("O Bolha estava em casa o tempo todo —\nnum aquário novinho. E o Loro? Só queria bolacha.",
			20, INK))
	_done_stats = _display_label("", 22, GOLD_DARK,
			Color(1.0, 0.98, 0.92, 0.85), 0)
	vbox.add_child(_done_stats)
	vbox.add_child(_label("Naquela noite, um barulho no telhado...\nUma sombra de gato desconhecido passa pela janela. Continua...",
			18, Color(0.45, 0.40, 0.36)))
	var continue_btn := _button("▶  Continuar explorando", Vector2(400, 56), true)
	continue_btn.pressed.connect(func() -> void:
		_done_panel.visible = false
		_state = State.GAME
		_set_world_frozen(false)
		_apply_active_cat()
		_capture_mouse())
	vbox.add_child(continue_btn)
	var menu_btn := _button("◀  Voltar ao menu", Vector2(400, 56))
	menu_btn.pressed.connect(_back_to_menu)
	vbox.add_child(menu_btn)
	panel.add_child(vbox)
	_done_panel.add_child(_centered(panel))
	_done_panel.visible = false
	_ui.add_child(_done_panel)

# ------------------------------------------------------------------- estados
func _show_splash() -> void:
	_state = State.SPLASH
	_splash.visible = true
	_menu.visible = false
	_splash_timer = 0.0
	_pop_in(_splash_card)

func _show_menu() -> void:
	_state = State.MENU
	_splash.visible = false
	_menu.visible = true
	_options.visible = false
	_howto.visible = false
	_hud.visible = false
	_pause_panel.visible = false
	_done_panel.visible = false
	_continue_btn.visible = FileAccess.file_exists(SAVE_PATH)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_pop_in(_menu_card)

func _show_options(return_to: State) -> void:
	_options_return = return_to
	_state = State.OPTIONS
	_refresh_remap_buttons()
	_joy_label.text = Settings.joypad_status()
	_options.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_pop_in(_options_card)

func _close_options() -> void:
	_options.visible = false
	_listening_action = ""
	if _options_return == State.PAUSE:
		_state = State.PAUSE
	else:
		_show_menu()

func _on_joy_changed(_device: int, _connected: bool) -> void:
	if _joy_label:
		_joy_label.text = Settings.joypad_status()
		if _connected:
			_toast("Controle conectado!")

func _process(delta: float) -> void:
	if _state == State.SPLASH:
		_splash_timer += delta
		for i in range(_splash_faces.size()):
			var face := _splash_faces[i]
			face.pivot_offset = face.size * 0.5
			var pulse := 1.0 + sin(_splash_timer * 3.2 + i * 1.1) * 0.045
			face.scale = Vector2(pulse, pulse)
		if _splash_timer > 3.2:
			_show_menu()
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_label.text = ""
	if _title_timer > 0.0:
		_title_timer -= delta
		if _title_timer <= 0.0:
			_title_label.text = ""
	if _prompt_pill:
		_prompt_pill.visible = _prompt_label.text != ""
	if _toast_pill:
		_toast_pill.visible = _toast_label.text != ""
	if _state == State.GAME and _camera:
		_elapsed += delta
		_update_camera(delta)
		_update_toys(delta)
		_update_prompt()
		_update_rex(delta)
		_update_vacuum_touch(delta)
		_update_tutorial(delta)
		_check_stage_triggers()

func _unhandled_input(event: InputEvent) -> void:
	if _listening_action != "":
		if event is InputEventKey and event.pressed and not event.echo:
			if event.physical_keycode != KEY_ESCAPE:
				Settings.set_keybind(_listening_action, event.physical_keycode)
			_listening_action = ""
			_refresh_remap_buttons()
			get_viewport().set_input_as_handled()
		return
	match _state:
		State.SPLASH:
			if (event is InputEventKey and event.pressed) or \
					(event is InputEventMouseButton and event.pressed) or \
					(event is InputEventJoypadButton and event.pressed):
				_show_menu()
		State.GAME:
			if _dialogue_active:
				if event.is_action_pressed("interact") or \
						event.is_action_pressed("jump") or \
						(event is InputEventMouseButton and event.pressed and
						event.button_index == MOUSE_BUTTON_LEFT):
					_advance_dialogue()
				return
			if event.is_action_pressed("pause_game"):
				_pause_game()
			elif event.is_action_pressed("switch_next"):
				_switch_cat(1)
			elif event.is_action_pressed("switch_prev"):
				_switch_cat(-1)
			elif event.is_action_pressed("interact"):
				_interact()
			elif event.is_action_pressed("meow"):
				_meow()
			elif event is InputEventMouseMotion and \
					Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				if Time.get_ticks_msec() >= _cam_ignore_mouse_until:
					var rel := Vector2(
						clampf(event.relative.x, -48.0, 48.0),
						clampf(event.relative.y, -48.0, 48.0))
					_cam_yaw -= rel.x * 0.0042
					var pitch_sign := -1.0 if Settings.invert_camera_y else 1.0
					_cam_pitch = clampf(_cam_pitch + pitch_sign * rel.y * 0.0032,
							0.05, 1.18)
			elif event is InputEventMouseButton and event.pressed:
				if event.button_index == MOUSE_BUTTON_WHEEL_UP:
					_cam_dist = clampf(_cam_dist - 0.45, 2.4, 9.0)
				elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
					_cam_dist = clampf(_cam_dist + 0.45, 2.4, 9.0)
				elif event.button_index == MOUSE_BUTTON_LEFT:
					if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
						_capture_mouse()
		State.PAUSE:
			if event.is_action_pressed("pause_game"):
				_resume_game()

# --------------------------------------------------------------------- jogo
func start_game(continue_saved: bool) -> void:
	if _world:
		_world.queue_free()
	_cats.clear()
	_yarn_collected = 0
	_yarn_ids = []
	_stage = 0
	_elapsed = 0.0
	_finished = false
	_active = 0
	_rex_distracted = 0.0
	_tutorial_step = 0
	_tutorial_timer = 0.0
	_world = Node3D.new()
	add_child(_world)
	_room = RoomScript.new()
	_world.add_child(_room)
	_room.build(Settings.shadows)
	_chapter = ChapterScript.new()
	_world.add_child(_chapter)
	_chapter.build(_room)
	var all_areas: Array = []
	all_areas.append_array(_room.yarn_areas)
	all_areas.append_array(_chapter.yarn_areas)
	_yarn_total = all_areas.size()
	for i in range(all_areas.size()):
		all_areas[i].body_entered.connect(_on_yarn_body_entered.bind(i))
	for i in range(CAT_DEFS.size()):
		var cat: CharacterBody3D = CatScript.new()
		cat.setup(CAT_DEFS[i])
		cat.position = _room.spawns[i]
		var idx := i
		cat.jumped.connect(func() -> void:
			if idx == _active:
				play_sfx("jump", randf_range(0.95, 1.1), -4.0))
		cat.landed.connect(func() -> void:
			if idx == _active:
				play_sfx("land_soft", randf_range(0.95, 1.05), -6.0))
		cat.stepped.connect(func() -> void:
			play_sfx("step_soft", randf_range(0.9, 1.12), -13.0))
		_world.add_child(cat)
		_cats.append(cat)
	_chapter.cats = _cats
	_camera = Camera3D.new()
	_camera.fov = 55.0
	_camera.far = 80.0
	_world.add_child(_camera)
	_cam_yaw = 0.0
	_cam_pitch = 0.42
	_cam_dist = 5.2
	_cam_snap = true
	_state = State.GAME
	_menu.visible = false
	_splash.visible = false
	_hud.visible = true
	if continue_saved and _load_progress():
		_apply_saved_visuals()
		_apply_active_cat()
		_update_objective()
		_title_card("Capítulo 1 — O Peixe Dourado Desaparecido")
		_toast("Progresso carregado. A investigação continua!")
	else:
		_apply_active_cat()
		_update_objective()
		_title_card("Capítulo 1 — O Peixe Dourado Desaparecido")
		_dialogue([
			["Minerva", "O humano saiu pra trabalhar... e o aquário está VAZIO!"],
			["Sirius", "O Bolha sumiu?! Se o humano descobrir, a culpa é nossa. De novo."],
			["Dobe", "Calma, gente. Vamos investigar. Primeiro: olhar o aquário de perto."],
		])
	_capture_mouse()
	play_sfx(CAT_DEFS[_active].meow)

func _capture_mouse() -> void:
	if not _selftest and not _playthrough and not _movetest and _shot_path == "":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		# Ignora o primeiro movimento apos capturar (spike de relative).
		_cam_ignore_mouse_until = Time.get_ticks_msec() + 180

func _apply_active_cat() -> void:
	for i in range(_cats.size()):
		_cats[i].set_active(i == _active)
		_cats[i].controls_enabled = _state == State.GAME and not _dialogue_active
		_cat_chips[i].add_theme_stylebox_override("panel",
				_chip_style(CAT_DEFS[i], i == _active))
		_cat_chip_names[i].add_theme_color_override("font_color",
				TEAL_DARK if i == _active else Color(0.42, 0.38, 0.35))
		_scale_to(_cat_chips[i], 1.09 if i == _active else 1.0, 0.18)

func _switch_cat(step: int) -> void:
	_active = (_active + step + _cats.size()) % _cats.size()
	_apply_active_cat()
	play_sfx(CAT_DEFS[_active].meow, randf_range(0.97, 1.05), -2.0)
	_toast(CAT_DEFS[_active].name + " — " + CAT_DEFS[_active].desc)
	# Gato longe: reposiciona atras dele no mesmo angulo (sem voar pela casa).
	_cam_snap = _cats[_active].global_position.distance_to(_cam_target_s) > 4.5

func _click_select_cat(screen_pos: Vector2) -> void:
	var from := _camera.project_ray_origin(screen_pos)
	var to := from + _camera.project_ray_normal(screen_pos) * 30.0
	var query := PhysicsRayQueryParameters3D.create(from, to)
	var hit := _camera.get_world_3d().direct_space_state.intersect_ray(query)
	if hit and hit.collider in _cats:
		var index := _cats.find(hit.collider)
		if index != _active:
			_active = index
			_apply_active_cat()
			play_sfx(CAT_DEFS[_active].meow, 1.0, -2.0)
			_toast(CAT_DEFS[_active].name + " — " + CAT_DEFS[_active].desc)

func _toast(text: String) -> void:
	_toast_label.text = text
	_toast_timer = 3.8
	if _toast_pill and _shot_path == "":
		_toast_pill.visible = true
		_toast_pill.scale = Vector2(0.94, 0.94)
		_scale_to(_toast_pill, 1.0, 0.20)

func _title_card(text: String) -> void:
	_title_label.text = text
	_title_timer = 3.6

func _set_world_frozen(frozen: bool) -> void:
	if _room:
		_room.set_process(not frozen)
	if _chapter:
		_chapter.set_process(not frozen)
	for cat in _cats:
		cat.set_physics_process(not frozen)

func _pause_game() -> void:
	_state = State.PAUSE
	_set_world_frozen(true)
	for cat in _cats:
		cat.controls_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_pause_panel.visible = true
	_pop_in(_pause_card)

func _resume_game() -> void:
	_pause_panel.visible = false
	_state = State.GAME
	_set_world_frozen(false)
	_apply_active_cat()
	_capture_mouse()

func _back_to_menu() -> void:
	if _world:
		_world.queue_free()
		_world = null
	_cats.clear()
	_dialogue_active = false
	_dialogue_panel.visible = false
	_show_menu()

# ------------------------------------------------------------------ diálogos
func _dialogue(lines: Array, then: Callable = Callable()) -> void:
	_dialogue_queue = lines.duplicate()
	_dialogue_then = then
	_dialogue_active = true
	var was_hidden := not _dialogue_panel.visible
	_dialogue_panel.visible = true
	if was_hidden:
		_pop_in(_dialogue_panel)
	for cat in _cats:
		cat.controls_enabled = false
	_show_dialogue_line()

func _show_dialogue_line() -> void:
	if _dialogue_queue.is_empty():
		_dialogue_active = false
		_dialogue_panel.visible = false
		_apply_active_cat()
		if _dialogue_then.is_valid():
			var cb := _dialogue_then
			_dialogue_then = Callable()
			cb.call()
		return
	var line: Array = _dialogue_queue[0]
	_dialogue_speaker.text = str(line[0])
	_dialogue_text.text = str(line[1])
	var speaker_colors := {
		"Minerva": Color(0.16, 0.42, 0.85), "Sirius": GOLD_DARK,
		"Dobe": Color(0.14, 0.55, 0.28), "Loro": CORAL_DARK,
		"Rex": BROWN, "Humano": TEAL_DARK}
	_dialogue_speaker.add_theme_color_override("font_color",
			speaker_colors.get(str(line[0]), TEAL_DARK))
	match str(line[0]):
		"Minerva": play_sfx("meow_minerva", 1.0, -3.0)
		"Sirius": play_sfx("meow_sirius", 1.0, -3.0)
		"Dobe": play_sfx("meow_dobe", 1.0, -3.0)
		"Loro": play_sfx("parrot", 1.0, -2.0)
		"Rex": play_sfx("bark", 1.0, -2.0)

func _advance_dialogue() -> void:
	if _dialogue_queue.size() > 0:
		_dialogue_queue.pop_front()
	play_sfx("pop", 1.15, -8.0)
	_show_dialogue_line()

# --------------------------------------------------------------- save / load
func _save_progress() -> void:
	if _world == null:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("progresso", "stage", _stage)
	cfg.set_value("progresso", "yarn_ids", _yarn_ids)
	cfg.set_value("progresso", "elapsed", _elapsed)
	cfg.set_value("progresso", "finished", _finished)
	cfg.save(SAVE_PATH)

func _load_progress() -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return false
	_stage = int(cfg.get_value("progresso", "stage", 0))
	_yarn_ids = cfg.get_value("progresso", "yarn_ids", [])
	_elapsed = float(cfg.get_value("progresso", "elapsed", 0.0))
	_finished = bool(cfg.get_value("progresso", "finished", false))
	_yarn_collected = _yarn_ids.size()
	return true

func _apply_saved_visuals() -> void:
	if _stage >= 7:
		_chapter.set_flap_open(true)
	if _stage >= 5:
		_chapter.knock_jar()
	if _stage > 5:
		_chapter.hide_cookie()
	if _stage >= 12:
		_chapter.set_vacuum_active(_stage == 12)
	if _stage >= 14:
		_chapter.box_node.position = Vector3(8.55, 3.18, -3.30)
		_chapter.reveal_bolha()
	var all_areas: Array = []
	all_areas.append_array(_room.yarn_areas)
	all_areas.append_array(_chapter.yarn_areas)
	var all_meshes: Array = []
	all_meshes.append_array(_room.yarn_meshes)
	all_meshes.append_array(_chapter.yarn_meshes)
	for id in _yarn_ids:
		var i := int(id)
		if i >= 0 and i < all_areas.size():
			all_areas[i].monitoring = false
			all_meshes[i].visible = false
	# Gatos perto do objetivo atual
	var spot: Vector3 = _stage_marker_pos()
	for i in range(_cats.size()):
		_cats[i].place_at(spot + Vector3((i - 1) * 0.75, 0.35, 0.85), 0.0)
	_cam_snap = true

# ------------------------------------------------------------------ história
const OBJECTIVES := [
	"Objetivo: examine o aquário vazio",
	"Objetivo: siga as pegadas molhadas até a janela",
	"Objetivo: fale com o Loro, a testemunha",
	"Objetivo: Minerva — suba na prateleira da cozinha e ache o pote de bolachas",
	"Objetivo: Sirius — derrube o pote de bolachas",
	"Objetivo: Dobe — pegue a bolacha",
	"Objetivo: leve a bolacha para o Loro",
	"Objetivo: saia pela portinha e atravesse o quintal (cuidado com o Rex!)",
	"Objetivo: Dobe — mie no ponto marcado para distrair o Rex",
	"Objetivo: investigue a casinha do Rex",
	"Objetivo: suba na árvore grande e olhe a casa de cima",
	"Objetivo: volte para dentro e suba a escada",
	"Objetivo: Sirius — pare o aspirador robô",
	"Objetivo: trabalho em equipe no guarda-roupa (Dobe, depois Minerva, depois Sirius)",
	"Objetivo: volte para o sofá antes do humano chegar",
	"Capítulo 1 concluído — explore à vontade!",
]

func _stage_marker_key() -> String:
	match _stage:
		0: return "aquarium"
		1: return "scale"
		2: return "loro"
		3: return "jar_shelf"
		4: return "jar_knock"
		5: return "cookie"
		6: return "loro"
		7: return "flap"
		8: return "distract"
		9: return "doghouse"
		10: return "tree_top"
		11: return "stairs"
		12: return "vacuum"
		13: return "wardrobe_dobe"
		14: return "sofa"
		_: return ""

func _stage_marker_pos() -> Vector3:
	if _stage == 12 and _chapter:
		return _chapter.vacuum_pos() + Vector3(0, 0.25, 0)
	var key := _stage_marker_key()
	if key == "" or _chapter == null:
		return Vector3(0, 0.4, 1.2)
	return _chapter.points[key]

func _update_objective() -> void:
	_objective_label.text = "  " + OBJECTIVES[clampi(_stage, 0, OBJECTIVES.size() - 1)]
	_update_yarn_label()
	if _chapter:
		_chapter.set_marker(_stage_marker_pos(), _stage < 15)

func _update_yarn_label() -> void:
	_yarn_label.text = "Novelos de lã: %d / %d" % [_yarn_collected, _yarn_total]

func _set_stage(next: int) -> void:
	_stage = next
	_update_objective()
	_save_progress()
	play_sfx("sparkle", 1.0, -3.0)

## Interação atual: {point, radius, cat (-1 = qualquer), prompt}
func _current_interact() -> Dictionary:
	var p: Dictionary = _chapter.points
	match _stage:
		0: return {"pos": p.aquarium, "radius": 1.7, "cat": -1,
				"prompt": "Examinar o aquário"}
		1: return {"pos": p.scale, "radius": 1.5, "cat": -1,
				"prompt": "Olhar a escama dourada"}
		2: return {"pos": p.loro, "radius": 1.6, "cat": -1,
				"prompt": "Falar com o Loro"}
		3: return {"pos": p.jar_shelf, "radius": 1.9, "cat": 0,
				"prompt": "Minerva: alcançar o pote de bolachas"}
		4: return {"pos": p.jar_knock, "radius": 1.5, "cat": 1,
				"prompt": "Sirius: derrubar o pote"}
		5: return {"pos": p.cookie, "radius": 1.2, "cat": 2,
				"prompt": "Dobe: pegar a bolacha"}
		6: return {"pos": p.loro, "radius": 1.6, "cat": -1,
				"prompt": "Entregar a bolacha ao Loro"}
		9: return {"pos": p.doghouse, "radius": 1.9, "cat": -1,
				"prompt": "Investigar a casinha do Rex"}
		10: return {"pos": p.tree_top, "radius": 1.5, "cat": -1,
				"prompt": "Olhar a casa do topo da árvore"}
		12: return {"pos": _chapter.vacuum_pos(), "radius": 1.35, "cat": 1,
				"prompt": "Sirius: pular no aspirador e parar ele"}
		13:
			if not _wardrobe_step_done(0):
				return {"pos": p.wardrobe_dobe, "radius": 1.6, "cat": 2,
						"prompt": "Dobe: equilibrar pela viga até o topo"}
			elif not _wardrobe_step_done(1):
				return {"pos": p.wardrobe_minerva, "radius": 1.9, "cat": 0,
						"prompt": "Minerva: empurrar a caixa para a borda"}
			else:
				return {"pos": p.wardrobe_sirius, "radius": 1.6, "cat": 1,
						"prompt": "Sirius: preparar a barriga-amortecedor"}
		14: return {"pos": p.sofa, "radius": 1.9, "cat": -1,
				"prompt": "Ajeitar-se no sofá e fingir que dormiu"}
	return {}

var _wardrobe_done: Array = [false, false, false]
func _wardrobe_step_done(i: int) -> bool:
	return _wardrobe_done[i]

func _update_prompt() -> void:
	if _dialogue_active or _cats.is_empty():
		_prompt_label.text = ""
		return
	var inter := _current_interact()
	var cat_pos: Vector3 = _cats[_active].global_position
	if inter.is_empty() or cat_pos.distance_to(inter.pos) > float(inter.radius) + 0.55:
		var toy := _nearest_toy_interact()
		if not toy.is_empty():
			_prompt_label.text = "[%s / X] %s" % [Settings.key_label("interact"), toy.prompt]
		else:
			_prompt_label.text = ""
		return
	if cat_pos.distance_to(inter.pos) <= float(inter.radius) + 0.55:
		var key_name := Settings.key_label("interact")
		if int(inter.cat) >= 0 and int(inter.cat) != _active:
			_prompt_label.text = "Troque para %s (Q/E) — %s" % [
					CAT_DEFS[int(inter.cat)].name, inter.prompt]
		else:
			_prompt_label.text = "[%s / X] %s" % [key_name, inter.prompt]
	else:
		_prompt_label.text = ""


# ------------------------------------------------- brincar com o cenario
# Interacoes opcionais (nao mexem nos objetivos): brinquedos, arranhador,
# sofa, lareira, potes, caminha, janela, Loro e Rex.
func _toy_spots() -> Array:
	var spots := [
		{"id": "basket", "pos": Vector3(-3.62, 0.3, 3.72), "radius": 1.15,
			"prompt": "Revirar o cesto de brinquedos"},
		{"id": "tunnel", "pos": Vector3(0.45, 0.3, 3.90), "radius": 1.35,
			"prompt": "Atravessar o túnel brincando"},
		{"id": "scratcher", "pos": Vector3(-4.7, 0.4, 3.1), "radius": 1.25,
			"prompt": "Arranhar o arranhador"},
		{"id": "sofa", "pos": Vector3(-3.85, 0.4, -0.6), "radius": 1.35,
			"prompt": "Subir no sofá e se ajeitar"},
		{"id": "fireplace", "pos": Vector3(-0.15, 0.2, -2.80), "radius": 1.30,
			"prompt": "Deitar na almofada perto da lareira"},
		{"id": "bowls", "pos": Vector3(4.65, 0.2, 3.85), "radius": 1.15,
			"prompt": "Comer um pouquinho / beber água"},
		{"id": "catbed", "pos": Vector3(2.2, 0.2, 3.55), "radius": 1.20,
			"prompt": "Se enrolar na caminha"},
		{"id": "window", "pos": Vector3(2.9, 0.4, -3.55), "radius": 1.30,
			"prompt": "Olhar pela janela e espreguiçar"},
		{"id": "loro", "pos": Vector3(1.08, 0.6, -3.22), "radius": 1.35,
			"prompt": "Provocar o Loro"},
	]
	if _room and _room.toy_mouse:
		spots.append({"id": "mouse", "pos": _room.toy_mouse.global_position,
			"radius": 1.05, "prompt": "Bater no ratinho de brinquedo"})
	if _room and _room.toy_ball:
		spots.append({"id": "ball", "pos": _room.toy_ball.global_position,
			"radius": 1.05, "prompt": "Bater na bolinha e perseguir"})
	if _room and _room.rex_node:
		spots.append({"id": "rex", "pos": _room.rex_node.global_position,
			"radius": 2.2, "prompt": "Provocar o Rex (de longe!)"})
	return spots

func _nearest_toy_interact() -> Dictionary:
	if _cats.is_empty() or _toy_busy:
		return {}
	var cat_pos: Vector3 = _cats[_active].global_position
	var best: Dictionary = {}
	var best_dist := 1e9
	for spot in _toy_spots():
		var d := cat_pos.distance_to(spot.pos)
		if d <= float(spot.radius) and d < best_dist:
			best = spot
			best_dist = d
	return best

func _bat_toy(node: Node3D, power: float) -> void:
	var cat_pos: Vector3 = _cats[_active].global_position
	var dir := node.global_position - cat_pos
	dir.y = 0.0
	if dir.length() < 0.05:
		dir = Vector3(0, 0, -1)
	dir = dir.normalized()
	# Leve desvio aleatorio: cada batida sai diferente, como gato de verdade.
	dir = dir.rotated(Vector3.UP, randf_range(-0.35, 0.35))
	_toy_vel[node] = Vector3(dir.x * power, 2.2, dir.z * power)

func _update_toys(delta: float) -> void:
	if not _room:
		return
	for node in [_room.toy_mouse, _room.toy_ball]:
		if node == null or not _toy_vel.has(node):
			continue
		var vel: Vector3 = _toy_vel[node]
		if vel.length() < 0.05 and node.global_position.y <= 0.15:
			_toy_vel.erase(node)
			continue
		vel.y -= 9.8 * delta
		var pos: Vector3 = node.global_position + vel * delta
		var floor_y := 0.07 if node == _room.toy_mouse else 0.14
		if pos.y < floor_y:
			pos.y = floor_y
			vel.y = absf(vel.y) * 0.45 if absf(vel.y) > 1.2 else 0.0
		# Quica nas paredes da sala (sem atravessar parede!).
		if pos.x < -5.65 or pos.x > 5.65:
			pos.x = clampf(pos.x, -5.65, 5.65)
			vel.x = -vel.x * 0.65
		if pos.z < -4.15 or pos.z > 4.15:
			pos.z = clampf(pos.z, -4.15, 4.15)
			vel.z = -vel.z * 0.65
		var planar := Vector3(vel.x, 0, vel.z)
		planar = planar.move_toward(Vector3.ZERO, 2.6 * delta)
		vel.x = planar.x
		vel.z = planar.z
		node.global_position = pos
		_toy_vel[node] = vel
		if planar.length() > 0.2:
			if node == _room.toy_ball:
				node.rotate(Vector3(planar.z, 0, -planar.x).normalized(),
						planar.length() * delta / 0.14)
			else:
				node.rotation.y = atan2(-planar.x, -planar.z) + PI / 2.0

func _toy_hop_to(target: Vector3, seconds := 0.55) -> void:
	_toy_busy = true
	var cat: CharacterBody3D = _cats[_active]
	cat.controls_enabled = false
	cat.velocity = Vector3.ZERO
	var from := cat.global_position
	var tween := create_tween()
	tween.tween_method(func(t: float) -> void:
		var pos := from.lerp(target, t)
		pos.y += sin(t * PI) * 0.45
		cat.global_position = pos, 0.0, 1.0, seconds)
	tween.tween_callback(func() -> void:
		cat.global_position = target
		cat.velocity = Vector3.ZERO
		cat.controls_enabled = _state == State.GAME and not _dialogue_active
		_toy_busy = false)

func _try_toy_interact() -> bool:
	var spot := _nearest_toy_interact()
	if spot.is_empty():
		return false
	var cat: CharacterBody3D = _cats[_active]
	var name: String = CAT_DEFS[_active].name
	cat.face_towards(spot.pos)
	_play_count += 1
	match spot.id:
		"mouse":
			cat.play_action("paw", 0.9)
			play_sfx("pop", randf_range(1.1, 1.3), -3.0)
			_bat_toy(_room.toy_mouse, 3.4 if _active == 0 else 2.8)
			_toast("%s deu uma patada no ratinho! Persegue ele!" % name)
		"ball":
			cat.play_action("paw", 0.9)
			play_sfx("pop", randf_range(0.9, 1.1), -3.0)
			_bat_toy(_room.toy_ball, 4.2 if _active == 0 else 3.4)
			_toast("%s bateu na bolinha! Vai atrás!" % name)
		"basket":
			cat.play_action("paw", 1.2)
			play_sfx("sneeze", 1.0, -4.0)
			if _room.toy_ball:
				_room.toy_ball.global_position = Vector3(-3.62, 0.55, 3.72)
				_bat_toy(_room.toy_ball, 3.0)
			_toast("%s revirou o cesto e achou a bolinha!" % name)
		"tunnel":
			play_sfx(CAT_DEFS[_active].meow, 1.05, -2.0)
			var axis := Vector3(cos(deg_to_rad(-12.0)), 0, -sin(deg_to_rad(-12.0)))
			var center := Vector3(0.45, 0.05, 3.90)
			var side := signf((cat.global_position - center).dot(axis))
			if side == 0.0:
				side = 1.0
			cat.face_towards(center - axis * side)
			_toy_hop_to(center - axis * side * 1.15 + Vector3(0, 0.05, 0), 0.85)
			_toast("%s atravessou o túnel voando!" % name)
		"scratcher":
			cat.play_action("scratch", 1.6)
			play_sfx("purr", 1.2, -5.0)
			_toast("%s afiou as unhas no arranhador. Satisfatório." % name)
		"sofa":
			if cat.global_position.y > 0.55:
				_toy_hop_to(Vector3(-3.55, 0.05, -0.6))
				_toast("%s desceu do sofá." % name)
			else:
				_toy_hop_to(Vector3(-4.42, 0.82, -0.6))
				play_sfx("purr", 1.0, -4.0)
				_toast("%s subiu no sofá e se ajeitou nas almofadas." % name)
		"fireplace":
			cat.play_action("loaf", 2.2)
			play_sfx("purr", 0.95, -3.0)
			_toast("%s virou um pãozinho quentinho perto da lareira." % name)
		"bowls":
			cat.play_action("paw", 1.4)
			play_sfx("splash", 1.3, -6.0)
			_toast("Sirius comeu o dobro." if _active == 1 else
					"%s comeu um pouquinho e bebeu água." % name)
		"catbed":
			cat.play_action("roll", 1.6)
			play_sfx("purr", 1.05, -4.0)
			_toast("%s se enrolou na caminha e rolou de felicidade." % name)
		"window":
			cat.play_action("stretch", 1.8)
			play_sfx(CAT_DEFS[_active].meow, 0.92, -3.0)
			_toast("%s espreguiçou olhando os passarinhos lá fora." % name)
		"loro":
			cat.play_action("hop", 1.0)
			play_sfx("parrot", randf_range(0.95, 1.1), -2.0)
			_toast("Loro: \"GATO! GATO! ...só brincando.\"" )
		"rex":
			cat.play_action("hop", 0.9)
			play_sfx("bark", 1.0, -2.0)
			_toast("Rex latiu, abanou o rabo e voltou a patrulhar.")
	return true

func _interact() -> void:
	if _toy_busy:
		return
	var inter := _current_interact()
	var cat_pos: Vector3 = _cats[_active].global_position
	if inter.is_empty() or cat_pos.distance_to(inter.pos) > float(inter.radius) + 0.55:
		if not _try_toy_interact():
			_meow()
		return
	if int(inter.cat) >= 0 and int(inter.cat) != _active:
		_toast("Isso é trabalho para %s! Troque com Q/E." %
				CAT_DEFS[int(inter.cat)].name)
		play_sfx(CAT_DEFS[_active].meow, 1.0, -3.0)
		return
	_cats[_active].face_towards(inter.pos)
	match _stage:
		0:
			play_sfx("splash", 1.0, -3.0)
			_dialogue([
				["Dobe", "Água, castelinho, plantinhas... mas nada de Bolha."],
				["Minerva", "Olhem: pegadas molhadas! Alguém saiu daqui pingando."],
				["Sirius", "Seguir pegadas dá fome. Mas vamos lá."],
			], func() -> void: _set_stage(1))
		1:
			play_sfx("sparkle")
			_dialogue([
				["Minerva", "Uma escama dourada no parapeito! O Bolha passou por aqui."],
				["Dobe", "Mas a janela está fechada... Quem viu tudo foi o Loro."],
				["Sirius", "O Loro fofoqueiro. Ele sempre sabe de tudo."],
			], func() -> void: _set_stage(2))
		2:
			_dialogue([
				["Loro", "GATO NA SALA! GATO NA SALA! ...Oi."],
				["Minerva", "Loro, você viu quem pegou o Bolha?"],
				["Loro", "Vi tudo! TUDO! Mas memória de papagaio só funciona com bolacha."],
				["Sirius", "Sabia. Cozinha, então. O pote fica na prateleira alta."],
			], func() -> void:
				_title_card("A cozinha")
				_set_stage(3))
		3:
			play_sfx("pop")
			_dialogue([
				["Minerva", "Achei o pote! Mas a tampa está apertada demais pra mim."],
				["Sirius", "Deixa comigo. Barriga e gravidade resolvem."],
			], func() -> void: _set_stage(4))
		4:
			_chapter.knock_jar()
			play_sfx("box_fall")
			play_sfx("cookie", 1.0, -2.0)
			_dialogue([
				["Sirius", "Pronto! Caiu macio. Nem quebrou. Quase."],
				["Dobe", "Eu levo a bolacha pro Loro, sou o mais cuidadoso."],
			], func() -> void: _set_stage(5))
		5:
			_chapter.hide_cookie()
			play_sfx("pop")
			_toast("Dobe pegou a bolacha! Leve até o Loro.")
			_set_stage(6)
		6:
			play_sfx("cookie")
			_dialogue([
				["Loro", "Croc croc... Agora lembrei! Foi o REX! Rex pegou o peixe!"],
				["Minerva", "O Rex? No quintal? Hmm... vamos conferir."],
				["Dobe", "Portinha liberada! Eu distraio o Rex com meu miado se precisar."],
				["Sirius", "E eu ando devagarinho atrás dos arbustos. Shift, Sirius, Shift."],
			], func() -> void:
				_chapter.set_flap_open(true)
				play_sfx("door")
				_title_card("O quintal perigoso")
				_set_stage(7))
		9:
			play_sfx("sparkle")
			_dialogue([
				["Minerva", "Tigela, osso gigante... e NENHUM peixe."],
				["Dobe", "Mas tem uma coleira novinha aqui. E pegadas de BOTAS humanas!"],
				["Sirius", "Então não foi o Rex. Alguém entrou no quintal..."],
				["Minerva", "Da árvore a gente vê a casa inteira. Sobe, equipe!"],
			], func() -> void: _set_stage(10))
		10:
			play_sfx("sparkle")
			_dialogue([
				["Dobe", "Uau... dá pra ver tudo daqui!"],
				["Minerva", "Espera. A janela do andar de cima está ABERTA."],
				["Sirius", "Ninguém abriu aquela janela. Que eu lembre."],
				["Minerva", "Então o mistério está lá em cima. Escada, já!"],
			], func() -> void:
				_title_card("O andar de cima")
				_set_stage(11))
		12:
			_chapter.set_vacuum_active(false)
			play_sfx("box_fall", 1.2, -3.0)
			_dialogue([
				["Sirius", "Cavalguei o monstro! Ele agora dorme no canto."],
				["Dobe", "Ouviram? Um barulho de água... vindo do guarda-roupa!"],
				["Minerva", "Tem uma caixa nova lá no topo. Trabalho em equipe!"],
			], func() -> void: _set_stage(13))
		13:
			_wardrobe_interact()
		14:
			_ending()

func _wardrobe_interact() -> void:
	if not _wardrobe_done[0]:
		_wardrobe_done[0] = true
		play_sfx("meow_dobe")
		_dialogue([
			["Dobe", "Equilíbrio é comigo! Cheguei no topo. A caixa tem furos..."],
			["Dobe", "Minerva, passa pela fresta e empurra ela pra borda!"],
		], func() -> void:
			_chapter.set_marker(_chapter.points.wardrobe_minerva, true)
			_save_progress())
	elif not _wardrobe_done[1]:
		_wardrobe_done[1] = true
		play_sfx("pop")
		var box: Node3D = _chapter.box_node
		var tween := create_tween()
		tween.tween_property(box, "position:z", -3.72, 0.8)
		tween.tween_property(box, "rotation:x", deg_to_rad(9), 0.35)
		_dialogue([
			["Minerva", "Empurrando... ela está na borda! Sirius, prepara a barriga!"],
		], func() -> void:
			_chapter.set_marker(_chapter.points.wardrobe_sirius, true)
			_save_progress())
	else:
		_wardrobe_done[2] = true
		var box: Node3D = _chapter.box_node
		var tween := create_tween()
		tween.tween_property(box, "position", Vector3(8.55, 3.62, -3.30), 0.55) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.tween_callback(func() -> void:
			play_sfx("box_fall")
			play_sfx("splash", 1.0, -2.0))
		tween.tween_property(box, "position:y", 3.18, 0.28) \
				.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		tween.tween_callback(func() -> void:
			_chapter.reveal_bolha()
			play_sfx("fanfare")
			play_sfx("splash", 1.15, -3.0))
		_dialogue([
			["Sirius", "Uff! Barriga-amortecedor funciona."],
			["Minerva", "É um aquário NOVINHO... e o Bolha nadando feliz!"],
			["Dobe", "Tem um cartão: 'Surpresa! Casa nova pro Bolha. Volto às 18h. — Papai'"],
			["Sirius", "O humano trocou o aquário de manhã. Ninguém roubou nada!"],
			["Minerva", "E o Loro mentiu só pra ganhar bolacha. De novo."],
			["Dobe", "Rápido, pro sofá! Fingir que dormimos o dia todo."],
		], func() -> void: _set_stage(14))

func _ending() -> void:
	play_sfx("purr", 1.0, -2.0)
	_dialogue([
		["Minerva", "Todo mundo de olho fechado... cara de quem não aprontou nada."],
		["Sirius", "Tem uma escama dourada na minha testa, né?"],
		["Dobe", "Shhh. Ele chegou."],
		["Humano", "Vocês aprontaram, né? ...Vem cá, seus três."],
	], func() -> void:
		_finished = true
		_set_stage(15)
		play_sfx("fanfare")
		var mins := int(_elapsed) / 60
		var secs := int(_elapsed) % 60
		_done_stats.text = "Novelos encontrados: %d/%d · Tempo de aventura: %d:%02d" % [
				_yarn_collected, _yarn_total, mins, secs]
		_state = State.DONE
		_set_world_frozen(true)
		for cat in _cats:
			cat.controls_enabled = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_done_panel.visible = true
		_pop_in(_done_card))

func _meow() -> void:
	play_sfx(CAT_DEFS[_active].meow, randf_range(0.97, 1.06), -2.0)
	var cat_pos: Vector3 = _cats[_active].global_position
	# Dobe distrai o Rex no quintal
	if _active == 2 and _stage >= 7 and _stage <= 10:
		if _stage == 8 and cat_pos.distance_to(_chapter.points.distract) < 1.9:
			_rex_distracted = 9.0
			_chapter.set_rex_target(Vector3(-9.3, -0.2, -2.2), 3.4)
			play_sfx("bark", 1.0, -3.0)
			_dialogue([
				["Dobe", "MIAU! Aqui, Rex! Olha eu aqui!"],
				["Rex", "AU AU! Gato! Gato!"],
				["Minerva", "Ele mordeu a isca! Corre pra casinha!"],
			], func() -> void: _set_stage(9))
			return
		if _in_garden(cat_pos):
			_rex_distracted = 6.0
			_chapter.set_rex_target(cat_pos, 3.2)
			play_sfx("bark", 1.0, -4.0)
			_toast("O Rex ouviu o miado do Dobe e vem pra cá!")
			return
	_toast(CAT_DEFS[_active].name + ": miau!")

func _in_garden(pos: Vector3) -> bool:
	return pos.x < -6.3 or pos.z < -4.8

func _is_hidden(pos: Vector3) -> bool:
	for zone in _chapter.hide_zones:
		if Vector2(pos.x - zone.x, pos.z - zone.z).length() < 1.15:
			return true
	return false

func _update_rex(delta: float) -> void:
	if _chapter == null or _cats.is_empty():
		return
	_rex_catch_cooldown = maxf(_rex_catch_cooldown - delta, 0.0)
	if _stage < 7 or _stage > 10:
		_chapter.set_rex_target(Vector3(5.90, -0.2, -5.80), 1.6)
		return
	if _rex_distracted > 0.0:
		_rex_distracted -= delta
		return
	var cat_pos: Vector3 = _cats[_active].global_position
	var rex_pos: Vector3 = _chapter.rex_pos()
	if _in_garden(cat_pos) and not _is_hidden(cat_pos) and \
			not _cats[_active].sneaking and \
			rex_pos.distance_to(cat_pos) < 6.8:
		_chapter.set_rex_target(cat_pos, 3.15)
		if rex_pos.distance_to(cat_pos) < 0.85 and _rex_catch_cooldown <= 0.0:
			_rex_catch_cooldown = 3.0
			play_sfx("bark")
			play_sfx(CAT_DEFS[_active].meow, 1.25)
			_cats[_active].place_at(Vector3(-6.95, 0.15, 2.6), -PI * 0.5)
			_cam_snap = true
			_toast("O Rex te pegou! De volta pra portinha — sem game over.")
			_chapter.set_rex_target(Vector3(5.90, -0.2, -5.80), 2.6)
	else:
		_rex_patrol_timer -= delta
		if _rex_patrol_timer <= 0.0:
			_rex_patrol_timer = 4.5
			var patrol := [Vector3(5.90, -0.2, -5.80), Vector3(2.5, -0.2, -6.6),
					Vector3(7.8, -0.2, -7.6), Vector3(0.5, -0.2, -7.8)]
			_rex_patrol_i = (_rex_patrol_i + 1) % patrol.size()
			_chapter.set_rex_target(patrol[_rex_patrol_i], 1.5)

func _update_vacuum_touch(delta: float) -> void:
	_vacuum_touch_cooldown = maxf(_vacuum_touch_cooldown - delta, 0.0)
	if _stage != 12 or _cats.is_empty():
		return
	var cat: CharacterBody3D = _cats[_active]
	if cat.global_position.distance_to(_chapter.vacuum_pos()) < 0.62 and \
			_vacuum_touch_cooldown <= 0.0:
		_vacuum_touch_cooldown = 1.6
		var away: Vector3 = cat.global_position - _chapter.vacuum_pos()
		away.y = 0.0
		cat.velocity += away.normalized() * 2.6 + Vector3(0, 1.6, 0)
		play_sfx("pop", 0.8)
		_toast("O aspirador te empurrou! Só o Sirius para ele (F).")

func _check_stage_triggers() -> void:
	if _cats.is_empty() or _dialogue_active:
		return
	var cat_pos: Vector3 = _cats[_active].global_position
	if _stage == 7 and _in_garden(cat_pos):
		_set_stage(8)
		_toast("Quintal! Arbustos escondem, Shift anda devagarinho.")
	elif _stage == 11 and cat_pos.y > 2.55 and cat_pos.x > 6.0:
		_chapter.set_vacuum_active(true)
		_dialogue([
			["Sirius", "O aspirador robô acordou! Ele patrulha o quarto!"],
			["Minerva", "Sirius, você é o único pesado o bastante. Pula nele!"],
		], func() -> void: _set_stage(12))
	if _stage == 12:
		_chapter.set_marker(_stage_marker_pos(), true)

func _update_tutorial(delta: float) -> void:
	if _stage > 1 or _dialogue_active:
		return
	_tutorial_timer += delta
	if _tutorial_step == 0 and _tutorial_timer > 1.2:
		_tutorial_step = 1
		_toast("Mova com WASD/analógico · pule com Espaço/A · câmera no mouse")
	elif _tutorial_step == 1 and _tutorial_timer > 7.0:
		_tutorial_step = 2
		_toast("Troque de gatinho com Q/E (LB/RB) — cada um tem um talento")

func _on_yarn_body_entered(body: Node3D, index: int) -> void:
	if _state != State.GAME or not (body in _cats):
		return
	if _yarn_ids.has(index):
		return
	var all_areas: Array = []
	all_areas.append_array(_room.yarn_areas)
	all_areas.append_array(_chapter.yarn_areas)
	var all_meshes: Array = []
	all_meshes.append_array(_room.yarn_meshes)
	all_meshes.append_array(_chapter.yarn_meshes)
	all_areas[index].set_deferred("monitoring", false)
	all_meshes[index].visible = false
	_yarn_ids.append(index)
	_yarn_collected += 1
	_update_yarn_label()
	play_sfx("collect")
	if _yarn_collected >= _yarn_total:
		play_sfx("fanfare", 1.0, -2.0)
		_toast("Todos os 10 novelos encontrados! Coleção completa!")
	else:
		_toast("Novelo encontrado! %d de %d." % [_yarn_collected, _yarn_total])
	_save_progress()

# -------------------------------------------------------------------- câmera
func _update_camera(delta: float) -> void:
	var look_x := _look_axis(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X))
	var look_y := _look_axis(Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	_cam_yaw -= look_x * delta * 2.6
	var pitch_sign := -1.0 if Settings.invert_camera_y else 1.0
	_cam_pitch = clampf(_cam_pitch + pitch_sign * look_y * delta * 1.9, 0.05, 1.18)
	var cat_pos: Vector3 = _cats[_active].global_position
	# Alvo com leve antecipacao na direcao do movimento: gato fica no centro.
	var vel: Vector3 = _cats[_active].velocity
	var target := cat_pos + Vector3(vel.x, 0, vel.z) * 0.10 + Vector3(0, 0.55, 0)
	if _cam_snap or _cam_target_s.distance_to(target) > 4.5:
		_cam_yaw_s = _cam_yaw
		_cam_pitch_s = _cam_pitch
		_cam_dist_s = _cam_dist
		_cam_target_s = target
		_cam_collision_dist = _cam_dist
		_cam_snap = false
	_cam_yaw_s = lerp_angle(_cam_yaw_s, _cam_yaw, 1.0 - exp(-16.0 * delta))
	_cam_pitch_s = lerpf(_cam_pitch_s, _cam_pitch, 1.0 - exp(-16.0 * delta))
	_cam_dist_s = lerpf(_cam_dist_s, _cam_dist, 1.0 - exp(-9.0 * delta))
	_cam_target_s = _cam_target_s.lerp(target, 1.0 - exp(-10.0 * delta))
	var dir := Vector3(
		sin(_cam_yaw_s) * cos(_cam_pitch_s),
		sin(_cam_pitch_s),
		cos(_cam_yaw_s) * cos(_cam_pitch_s))
	# Colisao da camera: leque de raios (centro + laterais + cima/baixo)
	# para nao atravessar parede/moveis nem espiar por cima da parede.
	var allowed := _cam_dist_s
	var right := Vector3(cos(_cam_yaw_s), 0, -sin(_cam_yaw_s))
	var offsets := [Vector3.ZERO, right * 0.30, -right * 0.30,
			Vector3(0, 0.30, 0), Vector3(0, -0.22, 0)]
	var exclude: Array[RID] = []
	for cat in _cats:
		exclude.append(cat.get_rid())
	var space := _camera.get_world_3d().direct_space_state
	for offset in offsets:
		var from: Vector3 = _cam_target_s + offset
		var query := PhysicsRayQueryParameters3D.create(
				from, from + dir * _cam_dist_s)
		query.exclude = exclude
		var hit := space.intersect_ray(query)
		if hit:
			allowed = minf(allowed,
					maxf(from.distance_to(hit.position) - 0.30, 0.55))
	if allowed < _cam_collision_dist:
		_cam_collision_dist = allowed
	else:
		_cam_collision_dist = lerpf(_cam_collision_dist, allowed,
				1.0 - exp(-6.0 * delta))
	var effective_dist := minf(_cam_dist_s, _cam_collision_dist)
	var desired := _cam_target_s + dir * effective_dist
	desired.x = clampf(desired.x, -10.6, 10.6)
	desired.y = clampf(desired.y, 0.35, 8.2)
	desired.z = clampf(desired.z, -9.6, 7.6)
	_camera.global_position = desired
	if desired.distance_to(_cam_target_s) > 0.05:
		_camera.look_at(_cam_target_s + Vector3(0, 0.08, 0), Vector3.UP)
	for cat in _cats:
		cat.cam_yaw = _cam_yaw_s

func _look_axis(value: float) -> float:
	var magnitude := absf(value)
	if magnitude < 0.18:
		return 0.0
	return signf(value) * pow((magnitude - 0.18) / 0.82, 1.3)

# ------------------------------------------------------------- testes / bench

# Teste de movimento REAL: dirige o gato com inputs sinteticos (WASD
# relativo a camera, girar camera, trocar de gato, pular), grava
# screenshots em sequencia e valida direcoes por assert.
func _movetest_shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	image.save_png(_movetest_dir + "/movimento-corrigido-" + name + ".png")

func _hold(action: String, seconds: float) -> void:
	Input.action_press(action)
	var frames := int(seconds * 60.0)
	for i in range(frames):
		await get_tree().physics_frame
	Input.action_release(action)

func _run_movetest() -> void:
	await get_tree().create_timer(0.4).timeout
	start_game(false)
	await _drain_dialogue()
	for i in range(30):
		await get_tree().physics_frame
	var cat: CharacterBody3D = _cats[_active]
	# Camera atras do gato olhando para -Z (norte da sala).
	_cam_yaw = 0.0
	_cam_pitch = 0.42
	_cam_dist = 5.2
	_cam_snap = true
	for i in range(20):
		await get_tree().process_frame
	await _movetest_shot("01-parado")
	# W: tem que andar para longe da camera (-Z), sem derivar de lado.
	var start: Vector3 = cat.global_position
	await _hold("move_forward", 1.2)
	var delta_pos: Vector3 = cat.global_position - start
	print("MOVETEST W delta=", delta_pos, " cam=", _camera.global_position)
	assert(delta_pos.z < -1.2, "W nao andou para -Z: " + str(delta_pos))
	assert(absf(delta_pos.x) < 0.6, "W derivou de lado: " + str(delta_pos))
	await _movetest_shot("02-frente")
	for i in range(40):
		await get_tree().physics_frame
	var stopped: Vector3 = cat.global_position
	for i in range(30):
		await get_tree().physics_frame
	assert(cat.global_position.distance_to(stopped) < 0.05,
			"gato nao parou (deslizando)")
	# D: direita da tela (+X com camera olhando -Z).
	start = cat.global_position
	await _hold("move_right", 1.0)
	delta_pos = cat.global_position - start
	print("MOVETEST D delta=", delta_pos)
	assert(delta_pos.x > 0.9, "D nao andou para +X: " + str(delta_pos))
	await _movetest_shot("03-direita")
	for i in range(40):
		await get_tree().physics_frame
	# Girar a camera 90 graus (como mouse) e apertar W: agora vai para -X.
	_cam_yaw = PI / 2.0
	for i in range(40):
		await get_tree().process_frame
	await _movetest_shot("04-camera-girada")
	start = cat.global_position
	await _hold("move_forward", 1.0)
	delta_pos = cat.global_position - start
	print("MOVETEST W-apos-giro delta=", delta_pos, " cam=", _camera.global_position)
	assert(delta_pos.x < -0.9, "W apos giro nao foi para -X: " + str(delta_pos))
	await _movetest_shot("05-frente-apos-giro")
	for i in range(40):
		await get_tree().physics_frame
	# Pulo: sobe e pousa no mesmo lugar.
	start = cat.global_position
	Input.action_press("jump")
	for i in range(16):
		await get_tree().physics_frame
	Input.action_release("jump")
	var max_y := start.y
	for i in range(70):
		await get_tree().physics_frame
		max_y = maxf(max_y, cat.global_position.y)
	print("MOVETEST pulo altura=", max_y - start.y)
	assert(max_y - start.y > 0.45, "pulo baixo demais")
	assert(cat.is_on_floor(), "nao pousou")
	await _movetest_shot("06-pos-pulo")
	# Troca de gato: camera reposiciona atras do novo gato, sem voar longe.
	_switch_cat(1)
	for i in range(50):
		await get_tree().process_frame
	var cam_gap := _camera.global_position.distance_to(
			_cats[_active].global_position)
	print("MOVETEST troca cam_gap=", cam_gap, " cam=", _camera.global_position)
	assert(cam_gap < 5.6, "camera longe apos troca: " + str(cam_gap))
	await _movetest_shot("07-troca-gato")
	# Camera no limite de pitch/distancia dentro da sala: nao sai da casa.
	_cam_pitch = 1.18
	_cam_dist = 9.0
	_cam_yaw = 0.0
	for i in range(60):
		await get_tree().process_frame
	print("MOVETEST cam-limite pos=", _camera.global_position)
	assert(_camera.global_position.z < 4.7,
			"camera saiu pela parede sul: " + str(_camera.global_position))
	assert(_camera.global_position.y < 3.5,
			"camera passou do teto: " + str(_camera.global_position))
	await _movetest_shot("08-camera-limite")

	# Parede: correr contra a parede sul nao atravessa.
	_teleport_active_to(Vector3(0, 0.1, 2.6), 2)
	_cam_yaw = PI
	_cam_snap = true
	for i in range(20):
		await get_tree().process_frame
	await _hold("move_forward", 1.6)
	print("MOVETEST parede pos=", _cats[_active].global_position)
	assert(_cats[_active].global_position.z < 4.45,
			"gato atravessou a parede sul: " + str(_cats[_active].global_position))
	await _movetest_shot("09-parede")
	for i in range(30):
		await get_tree().physics_frame
	# Interacoes: ratinho voa, bolinha rola, tunel atravessa, sofa sobe.
	_teleport_active_to(_room.toy_mouse.global_position + Vector3(0, 0.1, -0.75), 2)
	for i in range(15):
		await get_tree().physics_frame
	var mouse_start: Vector3 = _room.toy_mouse.global_position
	assert(_try_toy_interact(), "interacao ratinho falhou")
	for i in range(45):
		await get_tree().process_frame
	print("MOVETEST ratinho moveu=",
			_room.toy_mouse.global_position.distance_to(mouse_start))
	assert(_room.toy_mouse.global_position.distance_to(mouse_start) > 0.5,
			"ratinho nao se mexeu")
	await _movetest_shot("10-ratinho")
	_teleport_active_to(Vector3(1.25, 0.1, 3.90), 2)
	for i in range(15):
		await get_tree().physics_frame
	assert(_try_toy_interact(), "interacao tunel falhou")
	for i in range(140):
		await get_tree().process_frame
	print("MOVETEST tunel pos=", _cats[_active].global_position)
	assert(_cats[_active].global_position.x < -0.2, "nao atravessou o tunel")
	await _movetest_shot("11-tunel")
	_teleport_active_to(Vector3(-3.55, 0.1, -0.6), 2)
	for i in range(15):
		await get_tree().physics_frame
	assert(_try_toy_interact(), "interacao sofa falhou")
	for i in range(50):
		await get_tree().process_frame
	print("MOVETEST sofa pos=", _cats[_active].global_position)
	assert(_cats[_active].global_position.y > 0.6, "nao subiu no sofa")
	await _movetest_shot("12-sofa")
	_teleport_active_to(Vector3(-4.05, 0.1, 2.45), 2)
	for i in range(15):
		await get_tree().physics_frame
	assert(_try_toy_interact(), "interacao arranhador falhou")
	for i in range(25):
		await get_tree().process_frame
	await _movetest_shot("13-arranhador")
	print("MOVETEST interacoes=", _play_count)
	print("MOVETEST OK")
	get_tree().quit()

func _drain_dialogue() -> void:
	var guard := 0
	while _dialogue_active and guard < 40:
		_advance_dialogue()
		guard += 1
		await get_tree().process_frame

func _run_selftest() -> void:
	await get_tree().create_timer(0.3).timeout
	start_game(false)
	await _drain_dialogue()
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert(_cats.size() == 3, "3 gatos")
	assert(_yarn_total == 10, "10 novelos: " + str(_yarn_total))
	_switch_cat(1)
	assert(_active == 1, "troca de gato")
	_switch_cat(-1)
	# Coleta um novelo teleportando
	_cats[_active].place_at(_chapter.yarn_areas[0].global_position, 0.0)
	for i in range(12):
		await get_tree().physics_frame
	assert(_yarn_collected == 1, "coleta de novelo: " + str(_yarn_collected))
	_pause_game()
	_resume_game()
	_show_options(State.MENU)
	_close_options()
	_save_progress()
	assert(FileAccess.file_exists(SAVE_PATH), "save existe")
	print("SELFTEST OK - gatos=3 troca=ok novelo=", _yarn_collected,
			" total=", _yarn_total, " música=", _music_player.playing)
	get_tree().quit()

func _teleport_active_to(pos: Vector3, cat_index := -1) -> void:
	if cat_index >= 0:
		_active = cat_index
		_apply_active_cat()
	_cats[_active].place_at(pos + Vector3(0, 0.25, 0), 0.0)
	_cam_snap = true

func _run_playthrough() -> void:
	# Playthrough automatizado do capítulo inteiro, do menu ao final.
	await get_tree().create_timer(0.3).timeout
	start_game(false)
	await _drain_dialogue()
	var p: Dictionary = _chapter.points
	var steps := [
		[0, p.aquarium], [0, p.scale], [0, p.loro],
		[0, p.jar_shelf], [1, p.jar_knock], [2, p.cookie], [2, p.loro],
	]
	for step in steps:
		_teleport_active_to(step[1], int(step[0]))
		await get_tree().physics_frame
		_interact()
		await _drain_dialogue()
	assert(_stage == 7, "ato 1 completo, stage=" + str(_stage))
	# Quintal: sai pela portinha, distrai o Rex, casinha, árvore
	_teleport_active_to(Vector3(-7.6, 0.1, 2.6), 2)
	await get_tree().physics_frame
	await get_tree().process_frame
	assert(_stage == 8, "entrou no quintal, stage=" + str(_stage))
	_teleport_active_to(p.distract, 2)
	await get_tree().physics_frame
	_meow()
	await _drain_dialogue()
	assert(_stage == 9, "Rex distraido, stage=" + str(_stage))
	_teleport_active_to(p.doghouse, 0)
	await get_tree().physics_frame
	_interact()
	await _drain_dialogue()
	assert(_stage == 10, "casinha investigada, stage=" + str(_stage))
	_teleport_active_to(p.tree_top, 2)
	await get_tree().physics_frame
	_interact()
	await _drain_dialogue()
	assert(_stage == 11, "arvore, stage=" + str(_stage))
	# Andar de cima: escada -> aspirador -> guarda-roupa -> sofa
	_teleport_active_to(Vector3(8.3, 2.95, -0.6), 1)
	for i in range(6):
		await get_tree().process_frame
	await _drain_dialogue()
	assert(_stage == 12, "aspirador ativo, stage=" + str(_stage))
	_teleport_active_to(_chapter.vacuum_pos() + Vector3(0, 0.2, 0.7), 1)
	await get_tree().physics_frame
	_interact()
	await _drain_dialogue()
	assert(_stage == 13, "aspirador parado, stage=" + str(_stage))
	_teleport_active_to(p.wardrobe_dobe, 2)
	await get_tree().physics_frame
	_interact()
	await _drain_dialogue()
	_teleport_active_to(p.wardrobe_minerva, 0)
	await get_tree().physics_frame
	_interact()
	await _drain_dialogue()
	_teleport_active_to(p.wardrobe_sirius, 1)
	await get_tree().physics_frame
	_interact()
	await _drain_dialogue()
	assert(_stage == 14, "Bolha encontrado, stage=" + str(_stage))
	await get_tree().create_timer(1.6).timeout
	_teleport_active_to(p.sofa, 0)
	await get_tree().physics_frame
	_interact()
	await _drain_dialogue()
	assert(_stage == 15 and _finished, "final, stage=" + str(_stage))
	print("PLAYTHROUGH OK - capitulo completo, stage=", _stage,
			" novelos=", _yarn_collected, "/", _yarn_total)
	get_tree().quit()

func _run_bench() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await get_tree().create_timer(0.4).timeout
	start_game(false)
	await _drain_dialogue()
	_cam_dist = 6.4
	_cam_pitch = 0.38
	await get_tree().create_timer(1.5).timeout
	var frames := 0
	var frame_times: Array[float] = []
	var start := Time.get_ticks_usec()
	var last := start
	while Time.get_ticks_usec() - start < 6000000:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		frame_times.append(float(now - last) / 1000.0)
		last = now
		frames += 1
		_cam_yaw += 0.0035
	var elapsed := float(Time.get_ticks_usec() - start) / 1000000.0
	frame_times.sort()
	var p99 := frame_times[int(frame_times.size() * 0.99)]
	print("BENCH fps=", snappedf(frames / elapsed, 0.1),
			" frame_ms=", snappedf(elapsed * 1000.0 / frames, 2),
			" p99_ms=", snappedf(p99, 2), " frames=", frames,
			" draw_calls=", Performance.get_monitor(
					Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			" prims=", Performance.get_monitor(
					Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	get_tree().quit()

func _run_shot() -> void:
	await get_tree().create_timer(0.4).timeout
	var args := OS.get_cmdline_user_args()
	if _shot_menu:
		_show_menu()
	elif args.has("--shot-options"):
		_show_menu()
		_show_options(State.MENU)
	elif args.has("--shot-howto"):
		_show_menu()
		_menu.visible = false
		_howto.visible = true
	else:
		start_game(false)
		await _drain_dialogue()
		if args.has("--shot-clean"):
			_hud.visible = false
		var angle := "wide"
		for arg in args:
			if arg.begins_with("--shot-angle="):
				angle = arg.trim_prefix("--shot-angle=")
			if arg.begins_with("--shot-stage="):
				_stage = int(arg.trim_prefix("--shot-stage="))
				_apply_saved_visuals()
				_update_objective()
		var presets := {
			"wide": [Vector3(2.35, 2.95, 7.45), Vector3(-0.8, 0.65, -1.4)],
			"janela": [Vector3(-0.6, 1.9, 1.6), Vector3(3.1, 1.35, -4.2)],
			"sofa": [Vector3(0.8, 2.0, 2.6), Vector3(-4.4, 0.8, -0.9)],
			"aquario": [Vector3(1.2, 1.7, -0.9), Vector3(3.0, 1.25, -3.9)],
			"lareira": [Vector3(1.6, 1.8, 0.6), Vector3(-0.6, 1.0, -4.3)],
			"escada": [Vector3(1.5, 1.95, 4.1), Vector3(6.1, 1.2, 1.35)],
			"exterior": [Vector3(7.5, 4.6, -11.5), Vector3(0.5, 1.0, -3.5)],
			"close": [Vector3(1.7, 1.15, 3.3), Vector3(0.1, 0.55, 1.35)],
			"cozinha": [Vector3(4.90, 2.30, 3.40), Vector3(7.00, 1.00, 0.00)],
			"quintal": [Vector3(-4.5, 3.4, -11.8), Vector3(-1.0, 0.4, -5.5)],
			"rex": [Vector3(2.6, 2.3, -10.2), Vector3(5.8, 0.4, -6.4)],
			"arvore": [Vector3(-1.7, 3.3, -11.4), Vector3(1.8, 1.35, -7.6)],
			"quarto": [Vector3(6.20, 4.70, 0.20), Vector3(7.80, 3.60, -2.80)],
			"final": [Vector3(7.2, 4.6, -0.6), Vector3(8.55, 3.7, -3.6)],
			"portinha": [Vector3(-3.1, 1.65, 0.7), Vector3(-5.9, 0.55, 2.6)],
		}
		if args.has("--shot-close"):
			angle = "close"
		var preset: Array = presets.get(angle, presets["wide"])
		await get_tree().create_timer(1.2).timeout
		_state = State.PAUSE
		_camera.global_position = preset[0]
		_camera.look_at(preset[1], Vector3.UP)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
	_title_label.text = ""
	_toast_label.text = ""
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	image.save_png(_shot_path)
	print("SHOT OK ", _shot_path, " ", image.get_size())
	get_tree().quit()
