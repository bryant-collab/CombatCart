class_name OptionsMenu
extends Control

signal closed
signal return_to_main_menu

var _controller_status_lbl: Label = null
var _prompt_lbl: Label = null
var _btn_close: Button = null
var _btn_main_menu: Button = null
var _btn_reset: Button = null

# Maps "action_id:device_type" -> Button
var _binding_buttons: Dictionary = {}

# Active capture state
var _capturing_action: String = ""
var _capturing_device: String = ""
var _capture_ready_msec: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()

	ControlsManager.bindings_changed.connect(_refresh_all_bindings)
	ControlsManager.controller_status_changed.connect(_on_controller_status_changed)
	_refresh_all_bindings()
	_refresh_controller_status()


func _exit_tree() -> void:
	if ControlsManager.bindings_changed.is_connected(_refresh_all_bindings):
		ControlsManager.bindings_changed.disconnect(_refresh_all_bindings)
	if ControlsManager.controller_status_changed.is_connected(_on_controller_status_changed):
		ControlsManager.controller_status_changed.disconnect(_on_controller_status_changed)


func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.03, 0.02, 0.02, 0.82)
	backdrop.set_anchors_preset(PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(820, 600)
	panel.add_theme_stylebox_override("panel", WastelandUI.make_panel_style(WastelandUI.COL_ACCENT, WastelandUI.COL_PANEL))
	center.add_child(panel)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 12)
	panel.add_child(root_v)

	# Header
	var title := WastelandUI.make_label("OPTIONS & CONTROLS", 30, WastelandUI.COL_ACCENT)
	var subtitle := WastelandUI.make_label(
		"KEYBOARD & XBOX CONTROLLER REMAPPING  —  PRESS [ESC] OR XBOX [MENU] TO CLOSE",
		13, WastelandUI.COL_MUTED
	)
	root_v.add_child(title)
	root_v.add_child(subtitle)

	# Live Xbox Controller status strip
	var status_panel := PanelContainer.new()
	status_panel.add_theme_stylebox_override(
		"panel",
		WastelandUI.make_hud_panel_style(WastelandUI.COL_BORDER)
	)
	root_v.add_child(status_panel)

	_controller_status_lbl = WastelandUI.make_label("", 14, WastelandUI.COL_TEXT)
	status_panel.add_child(_controller_status_lbl)

	# Column headers
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 12)
	root_v.add_child(header_row)

	var h_act := WastelandUI.make_label("ACTION", 14, WastelandUI.COL_ACCENT)
	h_act.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h_act.size_flags_stretch_ratio = 1.25
	var h_kb := WastelandUI.make_label("KEYBOARD", 14, WastelandUI.COL_ACCENT)
	h_kb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h_kb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var h_pad := WastelandUI.make_label("XBOX CONTROLLER", 14, WastelandUI.COL_ACCENT)
	h_pad.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(h_act)
	header_row.add_child(h_kb)
	header_row.add_child(h_pad)

	# Scrollable controls table
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_v.add_child(scroll)

	var rows_v := VBoxContainer.new()
	rows_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows_v.add_theme_constant_override("separation", 6)
	scroll.add_child(rows_v)

	for entry in ControlsManager.ACTIONS:
		var action_id: String = entry["id"]
		var action_label: String = entry["label"]

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		rows_v.add_child(row)

		var lbl := WastelandUI.make_label(action_label, 15, WastelandUI.COL_TEXT)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.size_flags_stretch_ratio = 1.25
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(lbl)

		var kb_btn := WastelandUI.make_button("", WastelandUI.COL_BORDER, 38)
		kb_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		kb_btn.pressed.connect(_start_capture.bind(action_id, ControlsManager.DEVICE_KEYBOARD))
		row.add_child(kb_btn)
		_binding_buttons[_btn_key(action_id, ControlsManager.DEVICE_KEYBOARD)] = kb_btn

		var pad_btn := WastelandUI.make_button("", WastelandUI.COL_BORDER, 38)
		pad_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pad_btn.pressed.connect(_start_capture.bind(action_id, ControlsManager.DEVICE_CONTROLLER))
		row.add_child(pad_btn)
		_binding_buttons[_btn_key(action_id, ControlsManager.DEVICE_CONTROLLER)] = pad_btn

	# Capture / helper prompt line
	_prompt_lbl = WastelandUI.make_label(
		"Click any Keyboard or Xbox Controller binding to remap. Press [ESC] to cancel.",
		14, WastelandUI.COL_MUTED
	)
	root_v.add_child(_prompt_lbl)

	# Footer actions
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	root_v.add_child(footer)

	_btn_reset = WastelandUI.make_button("RESET TO DEFAULTS", WastelandUI.COL_SPECIAL, 44)
	_btn_reset.custom_minimum_size = Vector2(210, 44)
	_btn_reset.pressed.connect(_on_reset_pressed)
	footer.add_child(_btn_reset)

	_btn_main_menu = WastelandUI.make_button("MAIN MENU", WastelandUI.COL_BORDER, 44)
	_btn_main_menu.custom_minimum_size = Vector2(160, 44)
	_btn_main_menu.pressed.connect(_on_main_menu_pressed)
	footer.add_child(_btn_main_menu)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(spacer)

	_btn_close = WastelandUI.make_button("RESUME", WastelandUI.COL_ACCENT, 44)
	_btn_close.custom_minimum_size = Vector2(190, 44)
	_btn_close.pressed.connect(_on_close_pressed)
	footer.add_child(_btn_close)


func open(is_startup: bool = false, allow_return_to_menu: bool = false) -> void:
	cancel_capture()
	_btn_close.text = "CONTINUE" if is_startup else "RESUME"
	_btn_main_menu.visible = allow_return_to_menu
	_refresh_all_bindings()
	_refresh_controller_status()
	visible = true
	_btn_close.call_deferred("grab_focus")


func close() -> void:
	cancel_capture()
	visible = false
	closed.emit()


func is_capturing() -> bool:
	return _capturing_action != ""


func cancel_capture() -> void:
	if _capturing_action == "":
		return
	_capturing_action = ""
	_capturing_device = ""
	_prompt_lbl.text = "Click any Keyboard or Xbox Controller binding to remap. Press [ESC] to cancel."
	_prompt_lbl.add_theme_color_override("font_color", WastelandUI.COL_MUTED)
	_refresh_all_bindings()


func _start_capture(action_id: String, device_type: String) -> void:
	AudioEngine.play_2d("stamp", -6.0)
	_capturing_action = action_id
	_capturing_device = device_type
	_capture_ready_msec = Time.get_ticks_msec() + 180
	_refresh_all_bindings()

	var action_name := _get_action_label(action_id)
	if device_type == ControlsManager.DEVICE_KEYBOARD:
		_prompt_lbl.text = "PRESS ANY KEY FOR '%s'  (ESC TO CANCEL)..." % action_name.to_upper()
	else:
		_prompt_lbl.text = "PRESS ANY XBOX BUTTON, TRIGGER, OR STICK FOR '%s'  (ESC TO CANCEL)..." % action_name.to_upper()
	_prompt_lbl.add_theme_color_override("font_color", WastelandUI.COL_ACCENT)


func _input(event: InputEvent) -> void:
	if not visible or not is_capturing():
		return

	# Allow ESC to cancel immediately even before arm delay
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			var code := k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
			if code == KEY_ESCAPE:
				cancel_capture()
				get_viewport().set_input_as_handled()
				return

	if Time.get_ticks_msec() < _capture_ready_msec:
		if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
			get_viewport().set_input_as_handled()
		return

	if _capturing_device == ControlsManager.DEVICE_KEYBOARD:
		if event is InputEventKey:
			var k := event as InputEventKey
			if k.pressed and not k.echo:
				if ControlsManager.set_action_binding(_capturing_action, ControlsManager.DEVICE_KEYBOARD, k):
					AudioEngine.play_2d("stamp", -4.0)
					var lbl := _get_action_label(_capturing_action)
					var bound := ControlsManager.format_action_binding(_capturing_action, ControlsManager.DEVICE_KEYBOARD)
					_capturing_action = ""
					_capturing_device = ""
					_prompt_lbl.text = "Bound '%s' (Keyboard) to [%s]." % [lbl, bound]
					_prompt_lbl.add_theme_color_override("font_color", Color(0.45, 0.92, 0.48))
					_refresh_all_bindings()
				get_viewport().set_input_as_handled()
	elif _capturing_device == ControlsManager.DEVICE_CONTROLLER:
		if event is InputEventJoypadButton:
			var btn := event as InputEventJoypadButton
			if btn.pressed:
				if btn.button_index == JOY_BUTTON_START or btn.button_index == JOY_BUTTON_GUIDE:
					cancel_capture()
				elif ControlsManager.set_action_binding(_capturing_action, ControlsManager.DEVICE_CONTROLLER, btn):
					AudioEngine.play_2d("stamp", -4.0)
					var lbl := _get_action_label(_capturing_action)
					var bound := ControlsManager.format_action_binding(_capturing_action, ControlsManager.DEVICE_CONTROLLER)
					_capturing_action = ""
					_capturing_device = ""
					_prompt_lbl.text = "Bound '%s' (Xbox Controller) to [%s]." % [lbl, bound]
					_prompt_lbl.add_theme_color_override("font_color", Color(0.45, 0.92, 0.48))
					_refresh_all_bindings()
				get_viewport().set_input_as_handled()
		elif event is InputEventJoypadMotion:
			var mot := event as InputEventJoypadMotion
			if absf(mot.axis_value) >= ControlsManager.AXIS_CAPTURE_THRESHOLD:
				if ControlsManager.set_action_binding(_capturing_action, ControlsManager.DEVICE_CONTROLLER, mot):
					AudioEngine.play_2d("stamp", -4.0)
					var lbl := _get_action_label(_capturing_action)
					var bound := ControlsManager.format_action_binding(_capturing_action, ControlsManager.DEVICE_CONTROLLER)
					_capturing_action = ""
					_capturing_device = ""
					_prompt_lbl.text = "Bound '%s' (Xbox Controller) to [%s]." % [lbl, bound]
					_prompt_lbl.add_theme_color_override("font_color", Color(0.45, 0.92, 0.48))
					_refresh_all_bindings()
				get_viewport().set_input_as_handled()


func _refresh_all_bindings() -> void:
	for entry in ControlsManager.ACTIONS:
		var action_id: String = entry["id"]
		for dev in [ControlsManager.DEVICE_KEYBOARD, ControlsManager.DEVICE_CONTROLLER]:
			var key := _btn_key(action_id, dev)
			if not _binding_buttons.has(key):
				continue
			var btn: Button = _binding_buttons[key]
			if _capturing_action == action_id and _capturing_device == dev:
				btn.text = "[ PRESS INPUT... ]"
				btn.add_theme_stylebox_override("normal", WastelandUI.make_panel_style(WastelandUI.COL_ACCENT, Color(0.38, 0.22, 0.10)))
			else:
				btn.text = ControlsManager.format_action_binding(action_id, dev)
				btn.add_theme_stylebox_override("normal", WastelandUI.make_panel_style(WastelandUI.COL_BORDER, Color(0.20, 0.14, 0.11)))


func _on_controller_status_changed(_names: Array[String]) -> void:
	_refresh_controller_status()


func _refresh_controller_status() -> void:
	var names := ControlsManager.get_connected_controller_names()
	if names.is_empty():
		_controller_status_lbl.text = "XBOX CONTROLLER: NOT DETECTED  —  Connect an Xbox controller anytime to drive & navigate."
		_controller_status_lbl.add_theme_color_override("font_color", WastelandUI.COL_MUTED)
	else:
		_controller_status_lbl.text = "XBOX CONTROLLER CONNECTED: %s" % ", ".join(names)
		_controller_status_lbl.add_theme_color_override("font_color", Color(0.45, 0.92, 0.48))


func _on_reset_pressed() -> void:
	AudioEngine.play_2d("stamp", -4.0)
	cancel_capture()
	ControlsManager.reset_to_defaults()
	_prompt_lbl.text = "All Keyboard and Xbox Controller controls reset to defaults."
	_prompt_lbl.add_theme_color_override("font_color", WastelandUI.COL_ACCENT)


func _on_close_pressed() -> void:
	AudioEngine.play_2d("stamp", -4.0)
	close()


func _on_main_menu_pressed() -> void:
	AudioEngine.play_2d("stamp", -4.0)
	cancel_capture()
	visible = false
	return_to_main_menu.emit()


func _btn_key(action_id: String, device_type: String) -> String:
	return "%s:%s" % [action_id, device_type]


func _get_action_label(action_id: String) -> String:
	for entry in ControlsManager.ACTIONS:
		if entry["id"] == action_id:
			return entry["label"]
	return action_id
