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
	env.background_color = Color(0.07, 0.055, 0.045)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.42, 0.30)
	env.ambient_light_energy = 0.75
	env.fog_enabled = true
	env.fog_light_color = Color(0.14, 0.10, 0.08)
	env.fog_density = 0.022
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.14
	var we := WorldEnvironment.new()
	we.environment = env
	stage.add_child(we)

	var key_light := DirectionalLight3D.new()
	key_light.light_color = Color(1.0, 0.80, 0.52)
	key_light.light_energy = 1.85
	key_light.shadow_enabled = true
	key_light.rotation_degrees = Vector3(-44.0, 34.0, 0.0)
	stage.add_child(key_light)

	var rim := OmniLight3D.new()
	rim.light_color = Color(0.28, 0.72, 1.0)
	rim.light_energy = 2.6
	rim.omni_range = 12.0
	rim.position = Vector3(-4.2, 3.2, -3.4)
	stage.add_child(rim)

	var overhead := OmniLight3D.new()
	overhead.light_color = Color(1.0, 0.72, 0.36)
	overhead.light_energy = 2.2
	overhead.omni_range = 11.0
	overhead.position = Vector3(0.0, 5.2, 0.5)
	stage.add_child(overhead)

	var armor_mat := WastelandMaterials.get_riveted_armor_material(Color(0.36, 0.32, 0.28))
	var haz_mat := WastelandMaterials.get_hazard_stripe_material()
	var gun_mat := WastelandMaterials.get_gunmetal_material()
	var corr_mat := WastelandMaterials.get_rusted_steel_material(Color(0.36, 0.20, 0.12), true)
	var conc_mat := WastelandMaterials.get_concrete_material(Color(0.24, 0.21, 0.19))

	# Garage concrete workshop floor
	var floor_mi := MeshInstance3D.new()
	var fm := PlaneMesh.new()
	fm.size = Vector2(28.0, 28.0)
	floor_mi.mesh = fm
	floor_mi.material_override = conc_mat
	floor_mi.position = Vector3(0.0, -0.78, 0.0)
	stage.add_child(floor_mi)

	# Hydraulic Turntable Lift Platform + Hazard Rim Collar + Center Piston
	var lift := MeshInstance3D.new()
	var lm := CylinderMesh.new()
	lm.top_radius = 3.25
	lm.bottom_radius = 3.45
	lm.height = 0.36
	lm.radial_segments = 24
	lift.mesh = lm
	lift.material_override = armor_mat
	lift.position = Vector3(0, -0.22, 0)
	stage.add_child(lift)

	var collar := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 3.38
	cm.bottom_radius = 3.52
	cm.height = 0.18
	cm.radial_segments = 24
	collar.mesh = cm
	collar.material_override = haz_mat
	collar.position = Vector3(0, -0.32, 0)
	stage.add_child(collar)

	var piston := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.65
	pm.bottom_radius = 0.82
	pm.height = 0.55
	piston.mesh = pm
	piston.material_override = gun_mat
	piston.position = Vector3(0, -0.58, 0)
	stage.add_child(piston)

	# Corrugated Scrapyard Welding Bay Backdrop Walls & Steel I-Beam Columns
	var back_wall := MeshInstance3D.new()
	var bwm := BoxMesh.new()
	bwm.size = Vector3(18.0, 8.5, 0.35)
	back_wall.mesh = bwm
	back_wall.material_override = corr_mat
	back_wall.position = Vector3(-1.5, 3.2, -6.2)
	stage.add_child(back_wall)

	var side_wall := MeshInstance3D.new()
	var swm := BoxMesh.new()
	swm.size = Vector3(0.35, 8.5, 16.0)
	side_wall.mesh = swm
	side_wall.material_override = corr_mat
	side_wall.position = Vector3(-7.2, 3.2, 0.5)
	stage.add_child(side_wall)

	for px in [-5.8, -1.5, 2.8]:
		var col := MeshInstance3D.new()
		var colm := BoxMesh.new()
		colm.size = Vector3(0.45, 8.5, 0.45)
		col.mesh = colm
		col.material_override = gun_mat
		col.position = Vector3(px, 3.2, -5.9)
		stage.add_child(col)

	# Workshop oil drum props in back corner
	var drum_m := CylinderMesh.new()
	drum_m.top_radius = 0.44
	drum_m.bottom_radius = 0.44
	drum_m.height = 1.15
	for i in range(2):
		var drum := MeshInstance3D.new()
		drum.mesh = drum_m
		drum.material_override = haz_mat if i == 0 else corr_mat
		drum.position = Vector3(-4.8 + i * 0.95, -0.20, -4.4 + i * 0.35)
		stage.add_child(drum)

	var me: Dictionary = GameState.players[GameState.local_player_id]
	_preview_kart = WarKart.new()
	_preview_kart.setup(me, false, true)
	stage.add_child(_preview_kart)

	var cam := Camera3D.new()
	cam.fov = 46.0
	stage.add_child(cam)
	cam.look_at_from_position(Vector3(4.6, 2.95, 5.2), Vector3(0, 1.0, 0), Vector3.UP)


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
