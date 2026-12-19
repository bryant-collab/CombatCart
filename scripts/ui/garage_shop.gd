class_name GarageShopScreen
extends Control

signal start_next_race

var _preview_kart: WarKart = null
var _lbl_scrap: Label = null
var _lbl_loadout: Label = null
var _lbl_snatch: Label = null
var _specials_box: VBoxContainer = null
var _staples_grid: GridContainer = null
var _item_buttons: Dictionary = {} # item_id -> Button


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = WastelandUI.COL_BG
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	margin.add_child(root)

	# Top Bar
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	root.add_child(top)
	var title := WastelandUI.make_label("SCRAPYARD GARAGE  —  PIT-STOP WELDING BAY", 28, WastelandUI.COL_ACCENT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	_lbl_scrap = WastelandUI.make_label("SCRAP: $0", 26, Color(1.0, 0.84, 0.25))
	top.add_child(_lbl_scrap)

	_lbl_snatch = WastelandUI.make_label("Click any part to weld & bolt it onto your War-Rig in real time!", 14, WastelandUI.COL_MUTED)
	root.add_child(_lbl_snatch)

	# Main Split: Left = 3D Rotating War-Cart on Hydraulic Lift | Right = Black Market Specials + Staples
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 18)
	root.add_child(split)

	# Left Column: 3D Lift Viewport + Current Hardpoints Readout
	var left_v := VBoxContainer.new()
	left_v.custom_minimum_size = Vector2(460, 0)
	left_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_v.add_theme_constant_override("separation", 12)
	split.add_child(left_v)

	var vp_panel := PanelContainer.new()
	vp_panel.custom_minimum_size = Vector2(460, 340)
	vp_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vp_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vp_panel.add_theme_stylebox_override("panel", WastelandUI.make_panel_style(WastelandUI.COL_ACCENT, Color(0.08, 0.06, 0.05)))
	left_v.add_child(vp_panel)

	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	svc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vp_panel.add_child(svc)

	var svp := SubViewport.new()
	svp.size = Vector2i(440, 330)
	svp.own_world_3d = true
	svp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	svc.add_child(svp)
	_build_3d_garage_stage(svp)

	var lo_panel := PanelContainer.new()
	lo_panel.add_theme_stylebox_override("panel", WastelandUI.make_panel_style(WastelandUI.COL_BORDER))
	left_v.add_child(lo_panel)
	_lbl_loadout = WastelandUI.make_label("", 14, WastelandUI.COL_TEXT)
	lo_panel.add_child(_lbl_loadout)

	var btn_go := WastelandUI.make_button("ROLL OUT TO NEXT RACE >>", WastelandUI.COL_ACCENT, 48)
	btn_go.disabled = not NetworkManager.is_host()
	btn_go.pressed.connect(func() -> void:
		AudioEngine.play_2d("stamp", -3.0)
		start_next_race.emit()
	)
	left_v.add_child(btn_go)

	# Right Column: Scrollable Black Market Specials + Scrapyard Staples
	var right_scroll := ScrollContainer.new()
	right_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_child(right_scroll)

	var right_v := VBoxContainer.new()
	right_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_v.add_theme_constant_override("separation", 14)
	right_scroll.add_child(right_v)

	# Black Market Contested Limited-Stock Specials
	var sp_panel := PanelContainer.new()
	sp_panel.add_theme_stylebox_override("panel", WastelandUI.make_panel_style(WastelandUI.COL_SPECIAL))
	right_v.add_child(sp_panel)
	var sp_inner := VBoxContainer.new()
	sp_inner.add_theme_constant_override("separation", 8)
	sp_panel.add_child(sp_inner)
	sp_inner.add_child(WastelandUI.make_label("BLACK MARKET — LIMITED-STOCK SPECIALS (CONTESTED!)", 17, WastelandUI.COL_SPECIAL))
	_specials_box = VBoxContainer.new()
	_specials_box.add_theme_constant_override("separation", 8)
	sp_inner.add_child(_specials_box)

	# Scrapyard Staples (Always in Stock)
	var st_panel := PanelContainer.new()
	st_panel.add_theme_stylebox_override("panel", WastelandUI.make_panel_style(WastelandUI.COL_BORDER))
	right_v.add_child(st_panel)
	var st_inner := VBoxContainer.new()
	st_inner.add_theme_constant_override("separation", 8)
	st_panel.add_child(st_inner)
	st_inner.add_child(WastelandUI.make_label("SCRAPYARD STAPLES (ALWAYS IN STOCK — CLICK EQUIPPED WEAPON TO REFILL AMMO)", 16, WastelandUI.COL_ACCENT))
	_staples_grid = GridContainer.new()
	_staples_grid.columns = 2
	_staples_grid.add_theme_constant_override("h_separation", 10)
	_staples_grid.add_theme_constant_override("v_separation", 10)
	st_inner.add_child(_staples_grid)

	GameState.state_changed.connect(_refresh_shop_ui)
	GameState.shop_stock_changed.connect(_refresh_shop_ui)
	GameState.shop_hover_changed.connect(_on_hover_changed)
	GameState.shop_snatch_event.connect(_on_snatch_event)

	_rebuild_shop_buttons()
	_refresh_shop_ui()


func _exit_tree() -> void:
	if GameState.state_changed.is_connected(_refresh_shop_ui):
		GameState.state_changed.disconnect(_refresh_shop_ui)
	if GameState.shop_stock_changed.is_connected(_refresh_shop_ui):
		GameState.shop_stock_changed.disconnect(_refresh_shop_ui)
	if GameState.shop_hover_changed.is_connected(_on_hover_changed):
		GameState.shop_hover_changed.disconnect(_on_hover_changed)
	if GameState.shop_snatch_event.is_connected(_on_snatch_event):
		GameState.shop_snatch_event.disconnect(_on_snatch_event)


func _build_3d_garage_stage(svp: SubViewport) -> void:
	var stage := Node3D.new()
	svp.add_child(stage)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.09, 0.07, 0.06)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.42, 0.32)
	env.ambient_light_energy = 0.9
	var we := WorldEnvironment.new()
	we.environment = env
	stage.add_child(we)

	var key_light := DirectionalLight3D.new()
	key_light.light_color = Color(1.0, 0.82, 0.58)
	key_light.light_energy = 1.65
	key_light.rotation_degrees = Vector3(-42.0, 35.0, 0.0)
	stage.add_child(key_light)

	var rim := OmniLight3D.new()
	rim.light_color = Color(0.3, 0.65, 1.0)
	rim.light_energy = 2.0
	rim.position = Vector3(-4.0, 3.0, -3.5)
	stage.add_child(rim)

	# Hydraulic Garage Lift Platform
	var lift := MeshInstance3D.new()
	var lm := CylinderMesh.new()
	lm.top_radius = 3.2
	lm.bottom_radius = 3.5
	lm.height = 0.45
	lift.mesh = lm
	var lmat := StandardMaterial3D.new()
	lmat.albedo_color = Color(0.28, 0.22, 0.18)
	lmat.metallic = 0.7
	lmat.roughness = 0.55
	lift.material_override = lmat
	lift.position = Vector3(0, -0.25, 0)
	stage.add_child(lift)

	var me: Dictionary = GameState.players[GameState.local_player_id]
	_preview_kart = WarKart.new()
	_preview_kart.setup(me, false, true)
	stage.add_child(_preview_kart)

	var cam := Camera3D.new()
	cam.fov = 48.0
	stage.add_child(cam)
	cam.look_at_from_position(Vector3(4.6, 3.0, 5.2), Vector3(0, 1.0, 0), Vector3.UP)


func _process(dt: float) -> void:
	if _preview_kart != null:
		_preview_kart.step_preview(dt)


func _rebuild_shop_buttons() -> void:
	for c in _specials_box.get_children():
		c.queue_free()
	for c in _staples_grid.get_children():
		c.queue_free()
	_item_buttons.clear()

	# Limited-Stock Specials rolled for this round
	for sp_id in GameState.special_stock:
		var item := ItemCatalog.get_item(sp_id)
		var btn := _create_item_button(item, true)
		_specials_box.add_child(btn)
		_item_buttons[sp_id] = btn

	# Always-in-stock Staples
	for item in ItemCatalog.get_staples():
		var btn := _create_item_button(item, false)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_staples_grid.add_child(btn)
		_item_buttons[item["id"]] = btn


func _create_item_button(item: Dictionary, is_special: bool) -> Button:
	var btn := WastelandUI.make_button("", WastelandUI.COL_SPECIAL if is_special else WastelandUI.COL_BORDER, 74)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.clip_text = false
	btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	btn.add_theme_font_size_override("font_size", 13)
	var item_id: String = item["id"]
	btn.pressed.connect(_on_buy_clicked.bind(item_id))
	btn.mouse_entered.connect(func() -> void: NetworkManager.send_shop_hover(item_id))
	return btn


func _on_buy_clicked(item_id: String) -> void:
	var check := GameState.can_buy_item(GameState.local_player_id, item_id)
	if not check["ok"]:
		AudioEngine.play_2d("dry_clatter", -5.0)
		return
	NetworkManager.request_buy_item(item_id)
	AudioEngine.play_2d("weld_spark", -3.0, randf_range(0.92, 1.08))
	if _preview_kart != null:
		var me: Dictionary = GameState.players[GameState.local_player_id]
		_preview_kart.loadout = me["loadout"].duplicate(true)
		_preview_kart.rebuild_rig_visuals()
		_preview_kart.trigger_weld_flash()


func _on_hover_changed(_peer_id: int, _item_id: String) -> void:
	_refresh_shop_ui()


func _on_snatch_event(player_name: String, item_name: String) -> void:
	_lbl_snatch.text = "BLACK MARKET SNATCH: %s welded %s onto their rig!" % [player_name, item_name.to_upper()]


func _refresh_shop_ui() -> void:
	if not GameState.players.has(GameState.local_player_id):
		return
	var me: Dictionary = GameState.players[GameState.local_player_id]
	var lo: Dictionary = me["loadout"]
	_lbl_scrap.text = "SCRAP WALLET: $%d" % me["scrap"]

	_lbl_loadout.text = (
		"MOUNTED HARDPOINTS:\n" +
		"• FRONT: %s (%d)\n" +
		"• REAR:  %s (%d)\n" +
		"• ROOF:  %s (%d)\n" +
		"• ARMOR PLATES: %d/3   |   NITRO: %d/4   |   OFF-ROAD TIRES: %s"
	) % [
		_item_name(lo["front"]), lo["front_ammo"],
		_item_name(lo["rear"]), lo["rear_ammo"],
		_item_name(lo["roof"]), lo["roof_ammo"],
		lo["armor"], lo["nitro"], "YES" if lo["knobby_tires"] else "NO"
	]

	for item_id in _item_buttons:
		var btn: Button = _item_buttons[item_id]
		var item := ItemCatalog.get_item(item_id)
		var check := GameState.can_buy_item(GameState.local_player_id, item_id)
		var slot_tag: String = item["slot"].to_upper()
		var stock_str := ""
		if item["category"] == "special":
			stock_str = " [STOCK: %d]" % GameState.special_stock.get(item_id, 0)

		# Show multiplayer hover badges!
		var hover_names: Array[String] = []
		for pid in GameState.shop_hovers:
			if pid != GameState.local_player_id and GameState.shop_hovers[pid] == item_id and GameState.players.has(pid):
				hover_names.append(GameState.players[pid]["name"])
		var hover_str := ("  <VIEWING: %s>" % ", ".join(hover_names)) if not hover_names.is_empty() else ""

		var action_str := ""
		if check["ok"]:
			action_str = ("REFILL AMMO $%d" % check["cost"]) if check["is_refill"] else ("WELD $%d" % check["cost"])
		else:
			action_str = check["reason"]

		btn.text = "[%s] %s%s — %s%s\n%s" % [slot_tag, item["name"], stock_str, action_str, hover_str, item["description"]]
		btn.disabled = not check["ok"]


func _item_name(item_id: String) -> String:
	if item_id == "":
		return "EMPTY"
	return ItemCatalog.get_item(item_id).get("name", item_id)
