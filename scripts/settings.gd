extends Node
## Configuracoes persistentes: volumes, tela, qualidade e remapeamento de teclas.
## Tambem cria os buses de audio Music/SFX e as acoes de input (teclado + joystick Xbox).

const SAVE_PATH := "user://settings.cfg"

var music_volume := 0.8
var sfx_volume := 0.8
var fullscreen := false
var shadows := true
var invert_camera_y := false

const ACTIONS := [
	"move_forward", "move_back", "move_left", "move_right",
	"jump", "switch_next", "switch_prev", "interact", "meow", "sneak", "pause_game",
]
const ACTION_LABELS := {
	"move_forward": "Mover para frente",
	"move_back": "Mover para trás",
	"move_left": "Mover para esquerda",
	"move_right": "Mover para direita",
	"jump": "Pular",
	"switch_next": "Trocar de gato (próximo)",
	"switch_prev": "Trocar de gato (anterior)",
	"interact": "Interagir",
	"meow": "Miar",
	"sneak": "Andar devagarinho",
	"pause_game": "Pausa",
}
const DEFAULT_KEYS := {
	"move_forward": KEY_W,
	"move_back": KEY_S,
	"move_left": KEY_A,
	"move_right": KEY_D,
	"jump": KEY_SPACE,
	"switch_next": KEY_E,
	"switch_prev": KEY_Q,
	"interact": KEY_F,
	"meow": KEY_G,
	"sneak": KEY_SHIFT,
	"pause_game": KEY_ESCAPE,
}
# Botoes do controle Xbox (mapeamento padrão do Godot/SDL)
const JOY_BUTTONS := {
	"jump": JOY_BUTTON_A,
	"switch_next": JOY_BUTTON_RIGHT_SHOULDER,
	"switch_prev": JOY_BUTTON_LEFT_SHOULDER,
	"interact": JOY_BUTTON_X,
	"meow": JOY_BUTTON_Y,
	"sneak": JOY_BUTTON_B,
	"pause_game": JOY_BUTTON_START,
}
const JOY_LABELS := {
	"move_forward": "Analógico esquerdo",
	"move_back": "Analógico esquerdo",
	"move_left": "Analógico esquerdo",
	"move_right": "Analógico esquerdo",
	"jump": "Botão A",
	"switch_next": "RB",
	"switch_prev": "LB",
	"interact": "Botão X",
	"meow": "Botão Y",
	"sneak": "Botão B (segurar)",
	"pause_game": "Start",
}

var keybinds: Dictionary = {}

func _ready() -> void:
	_ensure_buses()
	keybinds = DEFAULT_KEYS.duplicate()
	load_settings()
	apply_input()
	apply_audio()
	apply_video()

func _ensure_buses() -> void:
	for bus_name in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.get_bus_count() - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")

func apply_audio() -> void:
	_set_bus_volume("Music", music_volume)
	_set_bus_volume("SFX", sfx_volume)

func _set_bus_volume(bus_name: String, value: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx >= 0:
		AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(value, 0.0001)))
		AudioServer.set_bus_mute(idx, value <= 0.001)

func apply_video() -> void:
	if fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)

func apply_input() -> void:
	for action in ACTIONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		InputMap.action_erase_events(action)
		# Teclado (remapeavel)
		var key_event := InputEventKey.new()
		key_event.physical_keycode = int(keybinds.get(action, DEFAULT_KEYS[action]))
		InputMap.action_add_event(action, key_event)
		# Setas como alternativa fixa de movimento
		var arrow: int = {"move_forward": KEY_UP, "move_back": KEY_DOWN,
				"move_left": KEY_LEFT, "move_right": KEY_RIGHT}.get(action, 0)
		if arrow != 0:
			var arrow_event := InputEventKey.new()
			arrow_event.physical_keycode = arrow
			InputMap.action_add_event(action, arrow_event)
		# Joystick: botoes
		if JOY_BUTTONS.has(action):
			var btn := InputEventJoypadButton.new()
			btn.button_index = JOY_BUTTONS[action]
			InputMap.action_add_event(action, btn)
		# Joystick: analógico esquerdo para mover
		var axis_map := {
			"move_left": [JOY_AXIS_LEFT_X, -1.0], "move_right": [JOY_AXIS_LEFT_X, 1.0],
			"move_forward": [JOY_AXIS_LEFT_Y, -1.0], "move_back": [JOY_AXIS_LEFT_Y, 1.0],
		}
		if axis_map.has(action):
			var motion := InputEventJoypadMotion.new()
			motion.axis = axis_map[action][0]
			motion.axis_value = axis_map[action][1]
			InputMap.action_add_event(action, motion)
		InputMap.action_set_deadzone(action, 0.2)

func set_keybind(action: String, physical_keycode: int) -> void:
	keybinds[action] = physical_keycode
	apply_input()
	save_settings()

func reset_keybinds() -> void:
	keybinds = DEFAULT_KEYS.duplicate()
	apply_input()
	save_settings()

func key_label(action: String) -> String:
	var code := int(keybinds.get(action, DEFAULT_KEYS[action]))
	if DisplayServer.get_name() == "headless":
		return OS.get_keycode_string(code)
	return OS.get_keycode_string(DisplayServer.keyboard_get_keycode_from_physical(code))

func joypad_status() -> String:
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return "Nenhum controle conectado (conecte o Xbox e ele aparece aqui)"
	var names: Array[String] = []
	for pad in pads:
		names.append(Input.get_joy_name(pad))
	return "Controle conectado: " + ", ".join(names)

func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "music_volume", music_volume)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("video", "fullscreen", fullscreen)
	cfg.set_value("video", "shadows", shadows)
	cfg.set_value("video", "invert_camera_y", invert_camera_y)
	for action in ACTIONS:
		cfg.set_value("keys", action, int(keybinds.get(action, DEFAULT_KEYS[action])))
	cfg.save(SAVE_PATH)

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	music_volume = float(cfg.get_value("audio", "music_volume", music_volume))
	sfx_volume = float(cfg.get_value("audio", "sfx_volume", sfx_volume))
	fullscreen = bool(cfg.get_value("video", "fullscreen", fullscreen))
	shadows = bool(cfg.get_value("video", "shadows", shadows))
	invert_camera_y = bool(cfg.get_value("video", "invert_camera_y", invert_camera_y))
	for action in ACTIONS:
		keybinds[action] = int(cfg.get_value("keys", action, DEFAULT_KEYS[action]))
