class_name ReceiptScreen
extends Control

signal continue_to_next

func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = WastelandUI.COL_BG
	bg.set_anchors_preset(PRESET_FULL_RECT)
	add_child(bg)

	AudioEngine.play_2d("stamp", -2.0)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 60)
	margin.add_theme_constant_override("margin_right", 60)
	margin.add_theme_constant_override("margin_top", 38)
	margin.add_theme_constant_override("margin_bottom", 38)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 18)
	margin.add_child(root)

	var track := GameState.get_current_track()
	root.add_child(WastelandUI.make_label("SCRAPYARD RECEIPT  —  RACE %d / %d (%s)" % [GameState.current_race_index + 1, GameState.cup_track_indices.size(), track["name"].to_upper()], 34, WastelandUI.COL_ACCENT))
	root.add_child(WastelandUI.make_label("DECOUPLED ECONOMY: Placement awards Cup Points only. Scrap is earned strictly from wasteland performance.", 14, WastelandUI.COL_MUTED))

	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 24)
	root.add_child(cols)

	# Left: Stamped-Metal Personal Scrap Breakdown
	var rec_panel := PanelContainer.new()
	rec_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rec_panel.add_theme_stylebox_override("panel", WastelandUI.make_panel_style(WastelandUI.COL_ACCENT))
	cols.add_child(rec_panel)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 8)
	rec_panel.add_child(rv)

	var me: Dictionary = GameState.players[GameState.local_player_id]
	var rec: Dictionary = me["receipt"]
	rv.add_child(WastelandUI.make_label("YOUR STAMPED PAYOUT — FINISHED #%d (+%d CUP PTS)" % [rec["placement"], rec["cup_points_gained"]], 20, WastelandUI.COL_ACCENT))
	rv.add_child(HSeparator.new())

	var rows := [
		["Direct Weapon Hits", rec["hits"]],
		["Armor Strips & Scrap Bursts", rec["armor_strips"]],
		["Leader & Streak Bounties", rec["bounties"]],
		["Chaos Royalties (Track Scars)", rec["royalties"]],
		["Vulture Salvage & Caches", rec["salvage"]],
		["Trailblazer Hazard Clears", rec["trailblazer"]],
		["Clean Counterplay Deflections", rec["deflections"]],
		["Wasteland Stunts (Witness Me!)", rec["stunts"]],
		["Warlord Contracts Completed", rec["contracts"]],
	]
	for r in rows:
		var line := HBoxContainer.new()
		var k_lbl := WastelandUI.make_label(r[0], 16, WastelandUI.COL_TEXT)
		k_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var v_lbl := WastelandUI.make_label("+$%d" % r[1], 16, WastelandUI.COL_ACCENT if r[1] > 0 else WastelandUI.COL_MUTED)
		line.add_child(k_lbl)
		line.add_child(v_lbl)
		rv.add_child(line)

	rv.add_child(HSeparator.new())
	rv.add_child(WastelandUI.make_label("RACE SCRAP EARNED: +$%d     |     GARAGE WALLET: $%d" % [rec["total"], me["scrap"]], 20, Color(1.0, 0.84, 0.28)))

	# Right: Cup Standings
	var stand_panel := PanelContainer.new()
	stand_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stand_panel.add_theme_stylebox_override("panel", WastelandUI.make_panel_style(WastelandUI.COL_BORDER))
	cols.add_child(stand_panel)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 10)
	stand_panel.add_child(sv)
	sv.add_child(WastelandUI.make_label("WASTELAND CUP STANDINGS", 20, WastelandUI.COL_ACCENT))
	sv.add_child(HSeparator.new())

	var standings := GameState.get_sorted_standings()
	for i in range(standings.size()):
		var p: Dictionary = standings[i]
		var pr: Dictionary = p["receipt"]
		var row_lbl := WastelandUI.make_label(
			"#%d  %s  —  %d CUP PTS (+%d)  |  SCRAP: $%d" % [i + 1, p["name"], p["cup_points"], pr["cup_points_gained"], p["scrap"]],
			16, p["color"].lightened(0.25)
		)
		sv.add_child(row_lbl)

	var btn_text := "ENTER SCRAPYARD GARAGE SHOP" if not GameState.is_cup_over() else "VIEW FINAL WARLORD PODIUM"
	var btn := WastelandUI.make_button(btn_text, WastelandUI.COL_ACCENT, 52)
	btn.pressed.connect(func() -> void:
		AudioEngine.play_2d("stamp", -4.0)
		continue_to_next.emit()
	)
	root.add_child(btn)
