class_name LobbyScreen
extends Control

signal leave_lobby
signal launch_cup_race

var _lbl_code: Label = null
var _lbl_ip: Label = null
var _lbl_upnp: Label = null
var _roster_list: VBoxContainer = null
var _btn_launch: Button = null


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = WastelandUI.COL_BG
	bg.set_anchors_preset(PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 56)
	margin.add_theme_constant_override("margin_right", 56)
	margin.add_theme_constant_override("margin_top", 38)
	margin.add_theme_constant_override("margin_bottom", 38)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 18)
	margin.add_child(root)

	root.add_child(WastelandUI.make_label("WAR-RIG MULTIPLAYER LOBBY", 38, WastelandUI.COL_ACCENT))

	# Connection Info Panel (Lobby Code + Direct LAN IP + UPnP Status)
	var info_panel := PanelContainer.new()
	info_panel.add_theme_stylebox_override("panel", WastelandUI.make_panel_style(WastelandUI.COL_ACCENT))
	root.add_child(info_panel)
	var info_v := VBoxContainer.new()
	info_v.add_theme_constant_override("separation", 8)
	info_panel.add_child(info_v)

	var code_row := HBoxContainer.new()
	code_row.add_theme_constant_override("separation", 12)
	info_v.add_child(code_row)
	_lbl_code = WastelandUI.make_label("LOBBY CODE: %s" % NetworkManager.lobby_code, 22, WastelandUI.COL_ACCENT)
	code_row.add_child(_lbl_code)
	var btn_copy := WastelandUI.make_button("COPY CODE", WastelandUI.COL_BORDER, 34)
	btn_copy.custom_minimum_size = Vector2(130, 34)
	btn_copy.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(NetworkManager.lobby_code)
		AudioEngine.play_2d("stamp", -5.0)
	)
	code_row.add_child(btn_copy)

	_lbl_ip = WastelandUI.make_label("DIRECT LAN IP: %s:%d" % [NetworkManager.lan_ip, NetworkManager.current_port], 16, WastelandUI.COL_TEXT)
	_lbl_upnp = WastelandUI.make_label("UPnP STATUS: %s" % NetworkManager.upnp_status, 14, WastelandUI.COL_MUTED)
	info_v.add_child(_lbl_ip)
	info_v.add_child(_lbl_upnp)

	# Roster Panel
	var roster_panel := PanelContainer.new()
	roster_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	roster_panel.add_theme_stylebox_override("panel", WastelandUI.make_panel_style(WastelandUI.COL_BORDER))
	root.add_child(roster_panel)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 8)
	roster_panel.add_child(rv)
	rv.add_child(WastelandUI.make_label("CONNECTED WAR-RIGS & AI CONVOY:", 18, WastelandUI.COL_ACCENT))
	_roster_list = VBoxContainer.new()
	_roster_list.add_theme_constant_override("separation", 6)
	rv.add_child(_roster_list)

	# Action Buttons
	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 16)
	root.add_child(btn_row)

	var btn_back := WastelandUI.make_button("LEAVE LOBBY", WastelandUI.COL_SPECIAL, 46)
	btn_back.custom_minimum_size = Vector2(200, 46)
	btn_back.pressed.connect(func() -> void:
		NetworkManager.close_network()
		leave_lobby.emit()
	)
	btn_row.add_child(btn_back)

	_btn_launch = WastelandUI.make_button("START WASTELAND CUP (3 RACES)", WastelandUI.COL_ACCENT, 46)
	_btn_launch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_launch.disabled = not NetworkManager.is_host()
	_btn_launch.pressed.connect(func() -> void:
		AudioEngine.play_2d("stamp", -3.0)
		launch_cup_race.emit()
	)
	btn_row.add_child(_btn_launch)

	NetworkManager.lobby_updated.connect(_refresh_roster)
	NetworkManager.upnp_status_changed.connect(_on_upnp_changed)
	_refresh_roster()


func _exit_tree() -> void:
	if NetworkManager.lobby_updated.is_connected(_refresh_roster):
		NetworkManager.lobby_updated.disconnect(_refresh_roster)
	if NetworkManager.upnp_status_changed.is_connected(_on_upnp_changed):
		NetworkManager.upnp_status_changed.disconnect(_on_upnp_changed)


func _on_upnp_changed(status_text: String, ext_ip: String, code: String) -> void:
	_lbl_code.text = "LOBBY CODE: %s" % code
	var ip_line := "DIRECT LAN IP: %s:%d" % [NetworkManager.lan_ip, NetworkManager.current_port]
	if ext_ip != "":
		ip_line += "   |   EXTERNAL IP: %s:%d" % [ext_ip, NetworkManager.current_port]
	_lbl_ip.text = ip_line
	_lbl_upnp.text = "UPnP STATUS: %s" % status_text


func _refresh_roster() -> void:
	for c in _roster_list.get_children():
		c.queue_free()
	var pids := GameState.players.keys()
	pids.sort()
	for pid in pids:
		var p: Dictionary = GameState.players[pid]
		var tag := "[AI WAR-RIG]" if p["is_bot"] else ("[HOST]" if pid == 1 else "[PLAYER]")
		var row := WastelandUI.make_label("• %s  %s  —  Starting Scrap: $%d" % [p["name"], tag, p["scrap"]], 16, p["color"].lightened(0.25))
		_roster_list.add_child(row)
