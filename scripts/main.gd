extends Node

var _current_view: Node = null


func _ready() -> void:
	NetworkManager.race_started_remote.connect(_open_race)
	NetworkManager.shop_started_remote.connect(_open_garage)
	_open_menu()


func _swap_view(node: Node) -> void:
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
	_swap_view(menu)


func _open_lobby() -> void:
	var lobby := LobbyScreen.new()
	lobby.leave_lobby.connect(_open_menu)
	lobby.launch_cup_race.connect(func() -> void:
		NetworkManager.request_start_race()
	)
	_swap_view(lobby)


func _open_race() -> void:
	var race := RaceManager.new()
	race.race_finished.connect(_open_receipt)
	_swap_view(race)


func _open_receipt() -> void:
	var receipt := ReceiptScreen.new()
	receipt.continue_to_next.connect(func() -> void:
		if GameState.is_cup_over():
			_open_podium()
		else:
			GameState.current_race_index += 1
			NetworkManager.request_open_shop()
	)
	_swap_view(receipt)


func _open_garage() -> void:
	var shop := GarageShopScreen.new()
	shop.start_next_race.connect(func() -> void:
		NetworkManager.request_start_race()
	)
	_swap_view(shop)


func _open_podium() -> void:
	var podium := CupPodiumScreen.new()
	podium.return_to_menu.connect(_open_menu)
	_swap_view(podium)
