extends Node

# Manages remappable Keyboard + Xbox Controller input bindings, persistence
# (user://controls.cfg), human-readable prompt formatting, and live controller detection.

signal bindings_changed
signal controller_status_changed(connected_names: Array[String])

const CONFIG_PATH := "user://controls.cfg"
const CONFIG_SECTION := "bindings"
const DEFAULT_DEADZONE := 0.2
const AXIS_CAPTURE_THRESHOLD := 0.55

const DEVICE_KEYBOARD := "keyboard"
const DEVICE_CONTROLLER := "controller"

# Ordered list of all remappable game actions.
const ACTIONS: Array[Dictionary] = [
	{"id": "accelerate", "label": "Accelerate"},
	{"id": "brake", "label": "Brake / Reverse"},
	{"id": "steer_left", "label": "Steer Left"},
	{"id": "steer_right", "label": "Steer Right"},
	{"id": "drift", "label": "Drift"},
	{"id": "nitro", "label": "Nitro Boost"},
	{"id": "fire_front", "label": "Front Weapon"},
	{"id": "fire_rear", "label": "Rear Defense / Trap"},
	{"id": "fire_roof", "label": "Roof Heavy Weapon"},
]

# Track whether the player last used a controller or keyboard (for HUD hints)
var last_used_controller: bool = false

var _config_path: String = CONFIG_PATH


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	_apply_defaults(false)
	load_bindings()
	last_used_controller = has_connected_controller()


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		last_used_controller = true
	elif event is InputEventJoypadMotion and absf(event.axis_value) >= AXIS_CAPTURE_THRESHOLD:
		last_used_controller = true
	elif event is InputEventKey and event.pressed and not event.echo:
		last_used_controller = false


func _on_joy_connection_changed(_device: int, _connected: bool) -> void:
	var names := get_connected_controller_names()
	if not names.is_empty():
		last_used_controller = true
	elif last_used_controller:
		last_used_controller = false
	controller_status_changed.emit(names)
	bindings_changed.emit()


func has_connected_controller() -> bool:
	return not Input.get_connected_joypads().is_empty()


func get_connected_controller_names() -> Array[String]:
	var out: Array[String] = []
	for dev_id in Input.get_connected_joypads():
		var nm := Input.get_joy_name(dev_id).strip_edges()
		if nm == "":
			nm = "Xbox Controller #%d" % (dev_id + 1)
		out.append(nm)
	return out


func get_default_events(action_id: String, device_type: String) -> Array[InputEvent]:
	var events: Array[InputEvent] = []
	if device_type == DEVICE_KEYBOARD:
		match action_id:
			"accelerate":
				events.append(_make_key(KEY_W))
				events.append(_make_key(KEY_UP))
			"brake":
				events.append(_make_key(KEY_S))
				events.append(_make_key(KEY_DOWN))
			"steer_left":
				events.append(_make_key(KEY_A))
				events.append(_make_key(KEY_LEFT))
			"steer_right":
				events.append(_make_key(KEY_D))
				events.append(_make_key(KEY_RIGHT))
			"drift":
				events.append(_make_key(KEY_SHIFT))
			"nitro":
				events.append(_make_key(KEY_SPACE))
			"fire_front":
				events.append(_make_key(KEY_Q))
				events.append(_make_key(KEY_J))
			"fire_rear":
				events.append(_make_key(KEY_E))
				events.append(_make_key(KEY_K))
			"fire_roof":
				events.append(_make_key(KEY_R))
				events.append(_make_key(KEY_L))
	elif device_type == DEVICE_CONTROLLER:
		match action_id:
			"accelerate":
				events.append(_make_joy_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0))
			"brake":
				events.append(_make_joy_axis(JOY_AXIS_TRIGGER_LEFT, 1.0))
			"steer_left":
				events.append(_make_joy_axis(JOY_AXIS_LEFT_X, -1.0))
				events.append(_make_joy_button(JOY_BUTTON_DPAD_LEFT))
			"steer_right":
				events.append(_make_joy_axis(JOY_AXIS_LEFT_X, 1.0))
				events.append(_make_joy_button(JOY_BUTTON_DPAD_RIGHT))
			"drift":
				events.append(_make_joy_button(JOY_BUTTON_LEFT_SHOULDER))
			"nitro":
				events.append(_make_joy_button(JOY_BUTTON_A))
			"fire_front":
				events.append(_make_joy_button(JOY_BUTTON_X))
			"fire_rear":
				events.append(_make_joy_button(JOY_BUTTON_B))
			"fire_roof":
				events.append(_make_joy_button(JOY_BUTTON_Y))
	return events


func reset_to_defaults(save_to_disk: bool = true) -> void:
	_apply_defaults(true)
	if save_to_disk:
		save_bindings()


func _apply_defaults(emit_signal: bool) -> void:
	for entry in ACTIONS:
		var action_id: String = entry["id"]
		if not InputMap.has_action(action_id):
			InputMap.add_action(action_id, DEFAULT_DEADZONE)
		else:
			InputMap.action_set_deadzone(action_id, DEFAULT_DEADZONE)
		InputMap.action_erase_events(action_id)
		for ev in get_default_events(action_id, DEVICE_KEYBOARD):
			InputMap.action_add_event(action_id, ev)
		for ev in get_default_events(action_id, DEVICE_CONTROLLER):
			InputMap.action_add_event(action_id, ev)
	if emit_signal:
		bindings_changed.emit()


func get_action_events(action_id: String, device_type: String) -> Array[InputEvent]:
	var out: Array[InputEvent] = []
	if not InputMap.has_action(action_id):
		return out
	for ev in InputMap.action_get_events(action_id):
		if _event_matches_device(ev, device_type):
			out.append(ev)
	return out


func set_action_binding(action_id: String, device_type: String, raw_event: InputEvent, save_to_disk: bool = true) -> bool:
	var normalized := normalize_event(raw_event, device_type)
	if normalized == null or not InputMap.has_action(action_id):
		return false

	# Keep the opposite device's events untouched
	var other_device := DEVICE_CONTROLLER if device_type == DEVICE_KEYBOARD else DEVICE_KEYBOARD
	var prev_events := get_action_events(action_id, device_type)

	# If another action already uses this exact binding on the same device, swap or remove it
	for entry in ACTIONS:
		var other_id: String = entry["id"]
		if other_id == action_id:
			continue
		var other_evts := get_action_events(other_id, device_type)
		var had_match := false
		var kept_other: Array[InputEvent] = []
		for oe in other_evts:
			if _events_equal(oe, normalized):
				had_match = true
			else:
				kept_other.append(oe)
		if had_match:
			# If removing the conflict leaves the other action empty and we had a previous binding, swap it over
			if kept_other.is_empty() and not prev_events.is_empty():
				kept_other.append(prev_events[0].duplicate())
			_replace_device_events(other_id, device_type, kept_other)

	_replace_device_events(action_id, device_type, [normalized])
	if save_to_disk:
		save_bindings()
	bindings_changed.emit()
	return true


func _replace_device_events(action_id: String, device_type: String, new_events: Array[InputEvent]) -> void:
	var other_device := DEVICE_CONTROLLER if device_type == DEVICE_KEYBOARD else DEVICE_KEYBOARD
	var preserved := get_action_events(action_id, other_device)
	InputMap.action_erase_events(action_id)
	if device_type == DEVICE_KEYBOARD:
		for ev in new_events:
			InputMap.action_add_event(action_id, ev)
		for ev in preserved:
			InputMap.action_add_event(action_id, ev)
	else:
		for ev in preserved:
			InputMap.action_add_event(action_id, ev)
		for ev in new_events:
			InputMap.action_add_event(action_id, ev)


func normalize_event(ev: InputEvent, device_type: String) -> InputEvent:
	if device_type == DEVICE_KEYBOARD and ev is InputEventKey:
		var key_ev := ev as InputEventKey
		var code := key_ev.physical_keycode if key_ev.physical_keycode != KEY_NONE else key_ev.keycode
		if code == KEY_NONE or code == KEY_ESCAPE:
			return null
		return _make_key(code)
	if device_type == DEVICE_CONTROLLER:
		if ev is InputEventJoypadButton:
			var btn := ev as InputEventJoypadButton
			if btn.button_index == JOY_BUTTON_START or btn.button_index == JOY_BUTTON_GUIDE:
				return null
			return _make_joy_button(btn.button_index)
		if ev is InputEventJoypadMotion:
			var mot := ev as InputEventJoypadMotion
			if absf(mot.axis_value) < AXIS_CAPTURE_THRESHOLD:
				return null
			var dir := 1.0 if mot.axis_value >= 0.0 else -1.0
			if mot.axis == JOY_AXIS_TRIGGER_LEFT or mot.axis == JOY_AXIS_TRIGGER_RIGHT:
				dir = 1.0
			return _make_joy_axis(mot.axis, dir)
	return null


func format_action_binding(action_id: String, device_type: String) -> String:
	var evts := get_action_events(action_id, device_type)
	if evts.is_empty():
		return "UNBOUND"
	var parts: Array[String] = []
	for ev in evts:
		var lbl := format_event(ev)
		if lbl != "" and not parts.has(lbl):
			parts.append(lbl)
	return " / ".join(parts) if not parts.is_empty() else "UNBOUND"


func format_hud_prompt(action_id: String) -> String:
	var dev := DEVICE_CONTROLLER if (last_used_controller and has_connected_controller()) else DEVICE_KEYBOARD
	return format_action_binding(action_id, dev)


func format_event(ev: InputEvent) -> String:
	if ev is InputEventKey:
		var k := ev as InputEventKey
		var code := k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
		match code:
			KEY_UP: return "Up"
			KEY_DOWN: return "Down"
			KEY_LEFT: return "Left"
			KEY_RIGHT: return "Right"
			KEY_SPACE: return "Space"
			KEY_SHIFT: return "Shift"
			KEY_CTRL: return "Ctrl"
			KEY_ALT: return "Alt"
			KEY_TAB: return "Tab"
			KEY_ENTER, KEY_KP_ENTER: return "Enter"
			_:
				return OS.get_keycode_string(code)
	if ev is InputEventJoypadButton:
		return _xbox_button_name((ev as InputEventJoypadButton).button_index)
	if ev is InputEventJoypadMotion:
		var m := ev as InputEventJoypadMotion
		return _xbox_axis_name(m.axis, m.axis_value)
	return ""


func _xbox_button_name(btn: int) -> String:
	match btn:
		JOY_BUTTON_A: return "A"
		JOY_BUTTON_B: return "B"
		JOY_BUTTON_X: return "X"
		JOY_BUTTON_Y: return "Y"
		JOY_BUTTON_BACK: return "View"
		JOY_BUTTON_GUIDE: return "Xbox"
		JOY_BUTTON_START: return "Menu"
		JOY_BUTTON_LEFT_STICK: return "LS Click"
		JOY_BUTTON_RIGHT_STICK: return "RS Click"
		JOY_BUTTON_LEFT_SHOULDER: return "LB"
		JOY_BUTTON_RIGHT_SHOULDER: return "RB"
		JOY_BUTTON_DPAD_UP: return "D-Pad Up"
		JOY_BUTTON_DPAD_DOWN: return "D-Pad Down"
		JOY_BUTTON_DPAD_LEFT: return "D-Pad Left"
		JOY_BUTTON_DPAD_RIGHT: return "D-Pad Right"
		JOY_BUTTON_MISC1: return "Share"
		_: return "Pad %d" % btn


func _xbox_axis_name(axis: int, value: float) -> String:
	match axis:
		JOY_AXIS_LEFT_X:
			return "LS Left" if value < 0.0 else "LS Right"
		JOY_AXIS_LEFT_Y:
			return "LS Up" if value < 0.0 else "LS Down"
		JOY_AXIS_RIGHT_X:
			return "RS Left" if value < 0.0 else "RS Right"
		JOY_AXIS_RIGHT_Y:
			return "RS Up" if value < 0.0 else "RS Down"
		JOY_AXIS_TRIGGER_LEFT:
			return "LT"
		JOY_AXIS_TRIGGER_RIGHT:
			return "RT"
		_:
			return "Axis %d %s" % [axis, "-" if value < 0.0 else "+"]


func save_bindings(path: String = "") -> int:
	var target_path := path if path != "" else _config_path
	var cfg := ConfigFile.new()
	for entry in ACTIONS:
		var action_id: String = entry["id"]
		cfg.set_value(CONFIG_SECTION, action_id + "_" + DEVICE_KEYBOARD, _serialize_events(get_action_events(action_id, DEVICE_KEYBOARD)))
		cfg.set_value(CONFIG_SECTION, action_id + "_" + DEVICE_CONTROLLER, _serialize_events(get_action_events(action_id, DEVICE_CONTROLLER)))
	return cfg.save(target_path)


func load_bindings(path: String = "") -> bool:
	var target_path := path if path != "" else _config_path
	var cfg := ConfigFile.new()
	if cfg.load(target_path) != OK:
		return false
	for entry in ACTIONS:
		var action_id: String = entry["id"]
		var kb_key := action_id + "_" + DEVICE_KEYBOARD
		var pad_key := action_id + "_" + DEVICE_CONTROLLER
		if cfg.has_section_key(CONFIG_SECTION, kb_key):
			var kb_evts := _deserialize_events(cfg.get_value(CONFIG_SECTION, kb_key, []), DEVICE_KEYBOARD)
			if not kb_evts.is_empty():
				_replace_device_events(action_id, DEVICE_KEYBOARD, kb_evts)
		if cfg.has_section_key(CONFIG_SECTION, pad_key):
			var pad_evts := _deserialize_events(cfg.get_value(CONFIG_SECTION, pad_key, []), DEVICE_CONTROLLER)
			if not pad_evts.is_empty():
				_replace_device_events(action_id, DEVICE_CONTROLLER, pad_evts)
	bindings_changed.emit()
	return true


func _serialize_events(evts: Array[InputEvent]) -> Array:
	var arr: Array = []
	for ev in evts:
		if ev is InputEventKey:
			var k := ev as InputEventKey
			var code := k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
			arr.append({"type": "key", "code": int(code)})
		elif ev is InputEventJoypadButton:
			arr.append({"type": "joy_btn", "button": int((ev as InputEventJoypadButton).button_index)})
		elif ev is InputEventJoypadMotion:
			var m := ev as InputEventJoypadMotion
			arr.append({"type": "joy_axis", "axis": int(m.axis), "dir": -1.0 if m.axis_value < 0.0 else 1.0})
	return arr


func _deserialize_events(raw_list: Variant, device_type: String) -> Array[InputEvent]:
	var out: Array[InputEvent] = []
	if not (raw_list is Array):
		return out
	for item in raw_list:
		if not (item is Dictionary):
			continue
		var t: String = str(item.get("type", ""))
		if device_type == DEVICE_KEYBOARD and t == "key":
			var code := int(item.get("code", KEY_NONE))
			if code != KEY_NONE:
				out.append(_make_key(code))
		elif device_type == DEVICE_CONTROLLER and t == "joy_btn":
			out.append(_make_joy_button(int(item.get("button", 0))))
		elif device_type == DEVICE_CONTROLLER and t == "joy_axis":
			out.append(_make_joy_axis(int(item.get("axis", 0)), float(item.get("dir", 1.0))))
	return out


func _event_matches_device(ev: InputEvent, device_type: String) -> bool:
	if device_type == DEVICE_KEYBOARD:
		return ev is InputEventKey
	if device_type == DEVICE_CONTROLLER:
		return ev is InputEventJoypadButton or ev is InputEventJoypadMotion
	return false


func _events_equal(a: InputEvent, b: InputEvent) -> bool:
	if a is InputEventKey and b is InputEventKey:
		var ka := (a as InputEventKey).physical_keycode if (a as InputEventKey).physical_keycode != KEY_NONE else (a as InputEventKey).keycode
		var kb := (b as InputEventKey).physical_keycode if (b as InputEventKey).physical_keycode != KEY_NONE else (b as InputEventKey).keycode
		return ka == kb
	if a is InputEventJoypadButton and b is InputEventJoypadButton:
		return (a as InputEventJoypadButton).button_index == (b as InputEventJoypadButton).button_index
	if a is InputEventJoypadMotion and b is InputEventJoypadMotion:
		var ma := a as InputEventJoypadMotion
		var mb := b as InputEventJoypadMotion
		return ma.axis == mb.axis and ((ma.axis_value < 0.0) == (mb.axis_value < 0.0))
	return false


func _make_key(phys_code: int) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.device = -1
	ev.physical_keycode = phys_code as Key
	return ev


func _make_joy_button(btn_idx: int) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.device = -1
	ev.button_index = btn_idx as JoyButton
	return ev


func _make_joy_axis(axis_idx: int, dir: float) -> InputEventJoypadMotion:
	var ev := InputEventJoypadMotion.new()
	ev.device = -1
	ev.axis = axis_idx as JoyAxis
	ev.axis_value = -1.0 if dir < 0.0 else 1.0
	return ev
