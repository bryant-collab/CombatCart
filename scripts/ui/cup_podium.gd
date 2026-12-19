class_name CupPodiumScreen
extends Control

signal return_to_menu

func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = WastelandUI.COL_BG
	bg.set_anchors_preset(PRESET_FULL_RECT)
	add_child(bg)

	AudioEngine.play_2d("countdown_go", -3.0)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 72)
	margin.add_theme_constant_override("margin_right", 72)
	margin.add_theme_constant_override("margin_top", 48)
	margin.add_theme_constant_override("margin_bottom", 48)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 20)
	margin.add_child(root)

	var standings := GameState.get_sorted_standings()
	var champ: Dictionary = standings[0] if not standings.is_empty() else {"name": "WAR-RIG", "cup_points": 0}
	root.add_child(WastelandUI.make_label("WASTELAND CUP CHAMPION: %s" % champ["name"], 42, WastelandUI.COL_ACCENT))
	root.add_child(WastelandUI.make_label("FINAL CUP STANDINGS (RANKED BY CUP POINTS)", 16, WastelandUI.COL_MUTED))

	var panel := PanelContainer.new()
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", WastelandUI.make_panel_style(WastelandUI.COL_ACCENT))
	root.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)

	for i in range(standings.size()):
		var p: Dictionary = standings[i]
		v.add_child(WastelandUI.make_label(
			"#%d   %s   —   %d CUP POINTS   |   REMAINING SCRAP: $%d" % [i + 1, p["name"], p["cup_points"], p["scrap"]],
			20, p["color"].lightened(0.25)
		))

	var btn := WastelandUI.make_button("RETURN TO WASTELAND MENU", WastelandUI.COL_ACCENT, 52)
	btn.pressed.connect(func() -> void:
		NetworkManager.close_network()
		return_to_menu.emit()
	)
	root.add_child(btn)
