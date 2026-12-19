extends Node

var _current_view: Node = null
var _current_screen: String = ""
var _options_layer: CanvasLayer = null
var _options_menu: OptionsMenu = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	NetworkManager.race_started_remote.connect(_open_race)
	NetworkManager.shop_started_remote.connect(_open_garage)
	_setup_options_overlay()
	_open_menu()
	_open_options(true)


func _setup_options_overlay() -> void:
	_options_layer = CanvasLayer.new()
	_options_layer.layer = 100
	_options_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_options_layer)

	_options_menu = OptionsMenu.new()
	_options_menu.visible = false
	_options_menu.closed.connect(_on_options_closed)
	_options_menu.return_to_main_menu.connect(_on_options_return_to_menu)
	_options_layer.add_child(_options_menu)


func _input(event: InputEvent) -> void:
	var is_escape := false
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			var code := k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
			if code == KEY_ESCAPE:
				is_escape = true
	elif event is InputEventJoypadButton:
		var btn := event as InputEventJoypadButton
		if btn.pressed and btn.button_index == JOY_BUTTON_START:
			is_escape = true

	if not is_escape:
		return

	if _options_menu == null:
		return

	if _options_menu.visible:
		if _options_menu.is_capturing():
			_options_menu.cancel_capture()
		else:
			_options_menu.close()
	else:
		_open_options(false)
	get_viewport().set_input_as_handled()


func _open_options(is_startup: bool) -> void:
	if _options_menu == null:
		return
	if _current_screen == "race" and not NetworkManager.is_network_active():
		get_tree().paused = true
	var allow_return := (_current_screen != "menu")
	_options_menu.open(is_startup, allow_return)


func _on_options_closed() -> void:
	get_tree().paused = false


func _on_options_return_to_menu() -> void:
	get_tree().paused = false
	if NetworkManager.is_network_active():
		NetworkManager.close_network()
	_open_menu()


func _swap_view(node: Node, screen_name: String) -> void:
	get_tree().paused = false
	_current_screen = screen_name
	if _current_view != null and is_instance_valid(_current_view):
		_current_view.queue_free()
	if node is Control:
		var layer := CanvasLayer.new()
		layer.add_child(node)
		node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_current_view = layer
		add_child(layer)
	else:
		_current_view = node
		add_child(_current_view)


func _open_menu() -> void:
	var menu := MainMenuScreen.new()
	menu.start_solo_cup.connect(func() -> void:
		NetworkManager.request_start_race()
	)
	menu.enter_lobby.connect(_open_lobby)
	menu.open_options.connect(func() -> void:
		_open_options(false)
	)
	_swap_view(menu, "menu")


func _open_lobby() -> void:
	var lobby := LobbyScreen.new()
	lobby.leave_lobby.connect(_open_menu)
	lobby.launch_cup_race.connect(func() -> void:
		NetworkManager.request_start_race()
	)
	_swap_view(lobby, "lobby")


func _open_race() -> void:
	var race := RaceManager.new()
	race.race_finished.connect(_open_receipt)
	_swap_view(race, "race")


func _open_receipt() -> void:
	var receipt := ReceiptScreen.new()
	receipt.continue_to_next.connect(func() -> void:
		if GameState.is_cup_over():
			_open_podium()
		else:
			GameState.current_race_index += 1
			NetworkManager.request_open_shop()
	)
	_swap_view(receipt, "receipt")


func _open_garage() -> void:
	var shop := GarageShopScreen.new()
	shop.start_next_race.connect(func() -> void:
		NetworkManager.request_start_race()
	)
	_swap_view(shop, "garage")


func _open_podium() -> void:
	var podium := CupPodiumScreen.new()
	podium.return_to_menu.connect(_open_menu)
	_swap_view(podium, "podium")
