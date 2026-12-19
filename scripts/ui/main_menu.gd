class_name MainMenuScreen
extends Control

signal start_solo_cup
signal enter_lobby
signal open_options

var _name_input: LineEdit = null
var _bots_spin: SpinBox = null
var _host_port_input: LineEdit = null
var _code_input: LineEdit = null
var _ip_input: LineEdit = null
var _join_port_input: LineEdit = null
var _controls_label: Label = null
var _status_label: Label = null


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = WastelandUI.COL_BG
	bg.set_anchors_preset(PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 48)
	margin.add_theme_constant_override("margin_right", 48)
	margin.add_theme_constant_override("margin_top", 34)
	margin.add_theme_constant_override("margin_bottom", 34)
	add_child(margin)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 18)
	margin.add_child(root_v)

	# Title Header
	var title := WastelandUI.make_label("COMBATCART", 54, WastelandUI.COL_ACCENT)
	var sub := WastelandUI.make_label("MAD MAX MEETS MARIO KART  —  DECOUPLED SCRAP ECONOMY · TRACK-ALTERING WEAPONS · TRAILBLAZER HAZARDS", 15, WastelandUI.COL_MUTED)
	root_v.add_child(title)
	root_v.add_child(sub)

	# Driver Callsign bar
	var callsign_row := HBoxContainer.new()
	callsign_row.add_theme_constant_override("separation", 14)
	root_v.add_child(callsign_row)
	callsign_row.add_child(WastelandUI.make_label("WAR-RIG CALLSIGN:", 16, WastelandUI.COL_ACCENT))
	_name_input = WastelandUI.make_input("Enter callsign", GameState.local_player_name)
	_name_input.custom_minimum_size = Vector2(260, 38)
	callsign_row.add_child(_name_input)

	callsign_row.add_child(WastelandUI.make_label("AI WAR-RIGS:", 16, WastelandUI.COL_ACCENT))
	_bots_spin = SpinBox.new()
	_bots_spin.min_value = 0
	_bots_spin.max_value = 5
	_bots_spin.value = 3
	_bots_spin.custom_minimum_size = Vector2(90, 38)
	callsign_row.add_child(_bots_spin)

	var top_spacer := Control.new()
	top_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	callsign_row.add_child(top_spacer)

	var btn_options := WastelandUI.make_button("OPTIONS / CONTROLS [ESC]", WastelandUI.COL_BORDER, 38)
	btn_options.custom_minimum_size = Vector2(240, 38)
	btn_options.pressed.connect(func() -> void:
		AudioEngine.play_2d("stamp", -4.0)
		open_options.emit()
	)
	callsign_row.add_child(btn_options)

	# 3-Column Action Grid: Solo Cup | Host Lobby (UPnP + Code) | Join (Code + Direct IP)
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 20)
	root_v.add_child(cols)

	# Column 1: Solo Wasteland Cup
	var solo_panel := _make_card("SOLO WASTELAND CUP", WastelandUI.COL_ACCENT)
	cols.add_child(solo_panel)
	var solo_v: VBoxContainer = solo_panel.get_meta("vbox")
	var solo_desc := WastelandUI.make_label(
		"Jump straight into a 3-Race Wasteland Cup (Rust Canyon, Salt Flat Viaduct, Smelter Foundry) against AI War-Rigs.\n\n• Placement awards Cup Points only.\n• Earn Scrap via combat, salvage, Trailblazer clears, deflections & stunts.\n• Weld gear onto your 3D rig between races!",
		14, WastelandUI.COL_TEXT
	)
	solo_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	solo_v.add_child(solo_desc)
	var btn_solo := WastelandUI.make_button("LAUNCH SOLO CUP", WastelandUI.COL_ACCENT, 50)
	btn_solo.pressed.connect(_on_solo_pressed)
	solo_v.add_child(btn_solo)

	# Column 2: Host Multiplayer Lobby (Player-Hosted + UPnP + Lobby Code)
	var host_panel := _make_card("HOST PLAYER LOBBY", WastelandUI.COL_BORDER)
	cols.add_child(host_panel)
	var host_v: VBoxContainer = host_panel.get_meta("vbox")
	var host_desc := WastelandUI.make_label(
		"Host a cross-platform multiplayer cup directly on your machine.\nAutomatically attempts UPnP port mapping for internet Lobby Codes while simultaneously supporting Direct LAN IP.",
		14, WastelandUI.COL_TEXT
	)
	host_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	host_v.add_child(host_desc)
	host_v.add_child(WastelandUI.make_label("UDP Port:", 14, WastelandUI.COL_MUTED))
	_host_port_input = WastelandUI.make_input("28765", str(NetworkManager.DEFAULT_PORT))
	host_v.add_child(_host_port_input)
	var btn_host := WastelandUI.make_button("HOST LOBBY (UPnP + LAN)", WastelandUI.COL_BORDER, 48)
	btn_host.pressed.connect(_on_host_pressed)
	host_v.add_child(btn_host)

	# Column 3: Join Simultaneously via Lobby Code OR Direct IP
	var join_panel := _make_card("JOIN LOBBY (CODE OR DIRECT IP)", WastelandUI.COL_BORDER)
	cols.add_child(join_panel)
	var join_v: VBoxContainer = join_panel.get_meta("vbox")
	join_v.add_child(WastelandUI.make_label("Option A — Internet / Shareable Lobby Code:", 14, WastelandUI.COL_ACCENT))
	_code_input = WastelandUI.make_input("WAR-XXXXXXXX-PPPP")
	join_v.add_child(_code_input)
	var btn_join_code := WastelandUI.make_button("JOIN BY LOBBY CODE", WastelandUI.COL_BORDER, 42)
	btn_join_code.pressed.connect(_on_join_code_pressed)
	join_v.add_child(btn_join_code)

	join_v.add_child(HSeparator.new())
	join_v.add_child(WastelandUI.make_label("Option B — Direct IP (LAN / Same-Network):", 14, WastelandUI.COL_ACCENT))
	var ip_row := HBoxContainer.new()
	ip_row.add_theme_constant_override("separation", 8)
	_ip_input = WastelandUI.make_input("192.168.1.x or 127.0.0.1", "127.0.0.1")
	_ip_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_join_port_input = WastelandUI.make_input("Port", str(NetworkManager.DEFAULT_PORT))
	_join_port_input.custom_minimum_size = Vector2(90, 38)
	ip_row.add_child(_ip_input)
	ip_row.add_child(_join_port_input)
	join_v.add_child(ip_row)
	var btn_join_ip := WastelandUI.make_button("JOIN DIRECT IP", WastelandUI.COL_BORDER, 42)
	btn_join_ip.pressed.connect(_on_join_ip_pressed)
	join_v.add_child(btn_join_ip)

	# Controls footer + Status line
	_controls_label = WastelandUI.make_label("", 13, WastelandUI.COL_MUTED)
	_controls_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root_v.add_child(_controls_label)
	_refresh_controls_footer()

	_status_label = WastelandUI.make_label("", 15, WastelandUI.COL_SPECIAL)
	root_v.add_child(_status_label)

	NetworkManager.connection_succeeded.connect(_on_net_connected)
	NetworkManager.connection_failed.connect(_on_net_failed)
	ControlsManager.bindings_changed.connect(_refresh_controls_footer)


func _exit_tree() -> void:
	if NetworkManager.connection_succeeded.is_connected(_on_net_connected):
		NetworkManager.connection_succeeded.disconnect(_on_net_connected)
	if NetworkManager.connection_failed.is_connected(_on_net_failed):
		NetworkManager.connection_failed.disconnect(_on_net_failed)
	if ControlsManager.bindings_changed.is_connected(_refresh_controls_footer):
		ControlsManager.bindings_changed.disconnect(_refresh_controls_footer)


func _refresh_controls_footer() -> void:
	if _controls_label == null:
		return
	var dev := ControlsManager.DEVICE_CONTROLLER if ControlsManager.has_connected_controller() else ControlsManager.DEVICE_KEYBOARD
	var tag := "XBOX" if dev == ControlsManager.DEVICE_CONTROLLER else "KEYBOARD"
	_controls_label.text = "CONTROLS (%s):  [%s / %s] Drive  ·  [%s / %s] Steer  ·  [%s] Drift  ·  [%s] Nitro  ·  [%s] Front  ·  [%s] Rear  ·  [%s] Roof  ·  [ESC] Options" % [
		tag,
		ControlsManager.format_action_binding("accelerate", dev),
		ControlsManager.format_action_binding("brake", dev),
		ControlsManager.format_action_binding("steer_left", dev),
		ControlsManager.format_action_binding("steer_right", dev),
		ControlsManager.format_action_binding("drift", dev),
		ControlsManager.format_action_binding("nitro", dev),
		ControlsManager.format_action_binding("fire_front", dev),
		ControlsManager.format_action_binding("fire_rear", dev),
		ControlsManager.format_action_binding("fire_roof", dev),
	]


func _make_card(title_text: String, border: Color) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pc.add_theme_stylebox_override("panel", WastelandUI.make_panel_style(border))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	pc.add_child(v)
	v.add_child(WastelandUI.make_label(title_text, 19, border))
	pc.set_meta("vbox", v)
	return pc


func _on_solo_pressed() -> void:
	AudioEngine.play_2d("stamp", -4.0)
	GameState.local_player_name = _name_input.text.strip_edges()
	GameState.reset_cup(true, int(_bots_spin.value))
	start_solo_cup.emit()


func _on_host_pressed() -> void:
	AudioEngine.play_2d("stamp", -4.0)
	var port := int(_host_port_input.text) if _host_port_input.text.is_valid_int() else NetworkManager.DEFAULT_PORT
	var err := NetworkManager.host_lobby(port, _name_input.text.strip_edges(), int(_bots_spin.value))
	if err != OK:
		_status_label.text = "Failed to host on UDP port %d (code %d)." % [port, err]
		return
	enter_lobby.emit()


func _on_join_code_pressed() -> void:
	AudioEngine.play_2d("stamp", -4.0)
	_status_label.text = "Connecting via Lobby Code..."
	NetworkManager.join_by_code(_code_input.text, _name_input.text.strip_edges())


func _on_join_ip_pressed() -> void:
	AudioEngine.play_2d("stamp", -4.0)
	var port := int(_join_port_input.text) if _join_port_input.text.is_valid_int() else NetworkManager.DEFAULT_PORT
	_status_label.text = "Connecting to %s:%d..." % [_ip_input.text, port]
	NetworkManager.join_direct_ip(_ip_input.text, port, _name_input.text.strip_edges())


func _on_net_connected() -> void:
	enter_lobby.emit()


func _on_net_failed(reason: String) -> void:
	_status_label.text = reason
