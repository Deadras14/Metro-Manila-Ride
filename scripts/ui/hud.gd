extends CanvasLayer
## In-game HUD: trip card, wallet, speed/street readout, touch driving controls,
## pause overlay and ride completion summary. Runs while paused so overlays
## remain interactive.

var _root: Control
var _pause_overlay: Control
var _touch_layer: HBoxContainer

var _speed_label: Label
var _street_label: Label
var _vehicle_label: Label
var _wallet_label: Label
var _trip_status_label: Label
var _trip_detail_label: Label
var _trip_sub_label: Label
var _trip_icon: TextureRect
var _gear_label: Label
var _fuel_label: Label
var _condition_label: Label
var _lights_icon: TextureRect
var _ind_left_icon: TextureRect
var _ind_right_icon: TextureRect
var _prompt_label: Label
var _touch_aux_row: HBoxContainer
var _interact_btn: AppButton
var _steer_group: HBoxContainer
var _steer_wheel: VirtualSteeringWheel
var _status_timer := 0.0

var _ui_timer := 0.0
var _street_timer := 0.0
var _cached_street := ""


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	UIManager.theme_changed.connect(_on_theme_changed)
	GameManager.state_changed.connect(_on_state_changed)
	EconomyManager.wallet_changed.connect(_on_wallet_changed)
	BookingManager.booking_created.connect(_on_booking_changed)
	BookingManager.booking_state_changed.connect(_on_booking_changed)
	BookingManager.booking_cancelled.connect(_on_booking_changed)
	BookingManager.booking_completed.connect(_on_booking_completed)
	SettingsManager.settings_changed.connect(_on_setting_changed)
	_refresh_all()


func _build() -> void:
	var p := DesignTokens.palette(UIManager.dark())
	_root = Control.new()
	_root.name = "HUDRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UIManager.theme
	add_child(_root)

	var margin := MarginContainer.new()
	margin.name = "Margin"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 16)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(margin)

	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 10)
	margin.add_child(col)

	# --- Top row -----------------------------------------------------------
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 10)
	col.add_child(top)

	var trip := PanelContainer.new()
	trip.custom_minimum_size = Vector2(360, 0)
	trip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var trip_sb := UiThemeBuilder.rounded_box(p["surface_translucent"], DesignTokens.RADIUS_MD, p["border"], 1, 14, 10, p["shadow"], 10, Vector2(0, 4))
	trip.add_theme_stylebox_override("panel", trip_sb)
	top.add_child(trip)

	var trip_h := HBoxContainer.new()
	trip_h.add_theme_constant_override("separation", 10)
	trip_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trip.add_child(trip_h)
	var tile := PanelContainer.new()
	tile.custom_minimum_size = Vector2(38, 38)
	tile.add_theme_stylebox_override("panel", UiThemeBuilder.rounded_box(p["accent_soft"], 19))
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trip_h.add_child(tile)
	var tile_pad := MarginContainer.new()
	tile_pad.add_theme_constant_override("margin_left", 9)
	tile_pad.add_theme_constant_override("margin_right", 9)
	tile_pad.add_theme_constant_override("margin_top", 9)
	tile_pad.add_theme_constant_override("margin_bottom", 9)
	tile_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(tile_pad)
	_trip_icon = TextureRect.new()
	_trip_icon.texture = DesignTokens.icon("route")
	_trip_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_trip_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_trip_icon.modulate = p["accent_text"]
	_trip_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile_pad.add_child(_trip_icon)

	var trip_text := VBoxContainer.new()
	trip_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	trip_text.add_theme_constant_override("separation", 0)
	trip_text.alignment = BoxContainer.ALIGNMENT_CENTER
	trip_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trip_h.add_child(trip_text)
	_trip_status_label = Label.new()
	_trip_status_label.add_theme_font_override("font", DesignTokens.font("semibold"))
	_trip_status_label.add_theme_font_size_override("font_size", DesignTokens.FONT_CAPTION)
	_trip_status_label.add_theme_color_override("font_color", p["accent_text"])
	trip_text.add_child(_trip_status_label)
	_trip_detail_label = Label.new()
	_trip_detail_label.add_theme_font_override("font", DesignTokens.font("semibold"))
	_trip_detail_label.add_theme_font_size_override("font_size", DesignTokens.FONT_BODY)
	_trip_detail_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	trip_text.add_child(_trip_detail_label)
	_trip_sub_label = Label.new()
	_trip_sub_label.add_theme_font_size_override("font_size", DesignTokens.FONT_CAPTION)
	_trip_sub_label.add_theme_color_override("font_color", p["text_muted"])
	_trip_sub_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	trip_text.add_child(_trip_sub_label)

	var hspacer := Control.new()
	hspacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hspacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(hspacer)

	var wallet_chip := PanelContainer.new()
	wallet_chip.custom_minimum_size.y = 40
	wallet_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wallet_chip.add_theme_stylebox_override("panel", UiThemeBuilder.rounded_box(p["surface_translucent"], 20, p["border"], 1, 14, 8, p["shadow"], 8, Vector2(0, 3)))
	top.add_child(wallet_chip)
	var wallet_h := HBoxContainer.new()
	wallet_h.add_theme_constant_override("separation", 8)
	wallet_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wallet_chip.add_child(wallet_h)
	var wallet_icon := TextureRect.new()
	wallet_icon.texture = DesignTokens.icon("wallet")
	wallet_icon.custom_minimum_size = Vector2(18, 18)
	wallet_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wallet_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	wallet_icon.modulate = p["accent_text"]
	wallet_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wallet_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wallet_h.add_child(wallet_icon)
	_wallet_label = Label.new()
	_wallet_label.add_theme_font_override("font", DesignTokens.font("semibold"))
	_wallet_label.add_theme_font_size_override("font_size", DesignTokens.FONT_SMALL)
	wallet_h.add_child(_wallet_label)

	var pause_btn := AppButton.new()
	pause_btn.variant = "secondary"
	pause_btn.size_preset = "sm"
	pause_btn.icon_name = "pause"
	pause_btn.tooltip_text = "Pause"
	pause_btn.pressed.connect(func() -> void: GameManager.toggle_pause())
	top.add_child(pause_btn)
	pause_btn.focus_mode = Control.FOCUS_NONE

	# --- Flexible middle ---------------------------------------------------
	var vspacer := Control.new()
	vspacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vspacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(vspacer)

	# --- Bottom row --------------------------------------------------------
	var bottom := HBoxContainer.new()
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_theme_constant_override("separation", 12)
	col.add_child(bottom)

	var speed_card := PanelContainer.new()
	speed_card.custom_minimum_size = Vector2(292, 0)
	speed_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speed_card.add_theme_stylebox_override("panel", UiThemeBuilder.rounded_box(p["surface_translucent"], DesignTokens.RADIUS_MD, p["border"], 1, 16, 10, p["shadow"], 10, Vector2(0, 4)))
	bottom.add_child(speed_card)
	var speed_h := HBoxContainer.new()
	speed_h.add_theme_constant_override("separation", 14)
	speed_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speed_card.add_child(speed_h)
	var speed_v := VBoxContainer.new()
	speed_v.add_theme_constant_override("separation", -4)
	speed_v.alignment = BoxContainer.ALIGNMENT_CENTER
	speed_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speed_h.add_child(speed_v)
	_speed_label = Label.new()
	_speed_label.text = "0"
	_speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_speed_label.add_theme_font_override("font", DesignTokens.font("bold"))
	_speed_label.add_theme_font_size_override("font_size", DesignTokens.FONT_DISPLAY)
	speed_v.add_child(_speed_label)
	var unit := Label.new()
	unit.text = "km/h"
	unit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	unit.add_theme_font_size_override("font_size", DesignTokens.FONT_CAPTION)
	unit.add_theme_color_override("font_color", p["text_muted"])
	speed_v.add_child(unit)
	var info_v := VBoxContainer.new()
	info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_v.alignment = BoxContainer.ALIGNMENT_CENTER
	info_v.add_theme_constant_override("separation", 1)
	info_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speed_h.add_child(info_v)
	_vehicle_label = Label.new()
	_vehicle_label.add_theme_font_override("font", DesignTokens.font("semibold"))
	_vehicle_label.add_theme_font_size_override("font_size", DesignTokens.FONT_CAPTION)
	_vehicle_label.add_theme_color_override("font_color", p["accent_text"])
	_vehicle_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	info_v.add_child(_vehicle_label)
	_street_label = Label.new()
	_street_label.text = "Manila Core"
	_street_label.add_theme_font_override("font", DesignTokens.font("semibold"))
	_street_label.add_theme_font_size_override("font_size", DesignTokens.FONT_SMALL)
	_street_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	info_v.add_child(_street_label)
	var street_cap := Label.new()
	street_cap.text = "CURRENT STREET"
	street_cap.add_theme_font_size_override("font_size", 10)
	street_cap.add_theme_color_override("font_color", p["text_subtle"])
	info_v.add_child(street_cap)

	# Gear indicator + fuel / condition placeholders (Phase 6 hooks).
	var status_row := HBoxContainer.new()
	status_row.add_theme_constant_override("separation", 12)
	status_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_v.add_child(status_row)
	_gear_label = Label.new()
	_gear_label.text = "P"
	_gear_label.add_theme_font_override("font", DesignTokens.font("bold"))
	_gear_label.add_theme_font_size_override("font_size", DesignTokens.FONT_BODY)
	_gear_label.add_theme_color_override("font_color", p["accent_text"])
	status_row.add_child(_gear_label)
	_fuel_label = Label.new()
	_fuel_label.add_theme_font_size_override("font_size", DesignTokens.FONT_CAPTION)
	_fuel_label.add_theme_color_override("font_color", p["text_muted"])
	status_row.add_child(_fuel_label)
	_condition_label = Label.new()
	_condition_label.add_theme_font_size_override("font_size", DesignTokens.FONT_CAPTION)
	_condition_label.add_theme_color_override("font_color", p["text_muted"])
	status_row.add_child(_condition_label)

	# Headlight / indicator status icons next to the speed.
	var lights_row := HBoxContainer.new()
	lights_row.add_theme_constant_override("separation", 6)
	lights_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lights_row.alignment = BoxContainer.ALIGNMENT_CENTER
	speed_v.add_child(lights_row)
	_ind_left_icon = TextureRect.new()
	_ind_left_icon.texture = DesignTokens.icon("chevron")
	_ind_left_icon.custom_minimum_size = Vector2(14, 14)
	_ind_left_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ind_left_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_ind_left_icon.flip_h = true
	lights_row.add_child(_ind_left_icon)
	_lights_icon = TextureRect.new()
	_lights_icon.texture = DesignTokens.icon("sun")
	_lights_icon.custom_minimum_size = Vector2(14, 14)
	_lights_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_lights_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	lights_row.add_child(_lights_icon)
	_ind_right_icon = TextureRect.new()
	_ind_right_icon.texture = DesignTokens.icon("chevron")
	_ind_right_icon.custom_minimum_size = Vector2(14, 14)
	_ind_right_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ind_right_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	lights_row.add_child(_ind_right_icon)

	# Interaction prompt (e.g. "E — Enter vehicle").
	_prompt_label = Label.new()
	_prompt_label.name = "InteractPrompt"
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_font_override("font", DesignTokens.font("semibold"))
	_prompt_label.add_theme_font_size_override("font_size", DesignTokens.FONT_BODY)
	_prompt_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_label.visible = false
	col.add_child(_prompt_label)
	var prompt_spacer := Control.new()
	prompt_spacer.custom_minimum_size.y = 8
	prompt_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(prompt_spacer)
	col.move_child(_prompt_label, col.get_child_count() - 3)

	var bspacer := Control.new()
	bspacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bspacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(bspacer)

	_touch_layer = HBoxContainer.new()
	_touch_layer.add_theme_constant_override("separation", 12)
	_touch_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_touch_layer.size_flags_vertical = Control.SIZE_SHRINK_END
	bottom.add_child(_touch_layer)
	_steer_group = HBoxContainer.new()
	_steer_group.add_theme_constant_override("separation", 8)
	_steer_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_touch_layer.add_child(_steer_group)
	if str(SettingsManager.get_value("steering_mode", "buttons")) == "wheel":
		_steer_wheel = VirtualSteeringWheel.new()
		_steer_wheel.name = "SteeringWheel"
		_steer_wheel.accent = p["accent"]
		_steer_wheel.steering_changed.connect(_on_wheel_steering)
		_steer_group.add_child(_steer_wheel)
	else:
		_steer_group.add_child(_make_hold_button("", "steer_left", "secondary", "steer_left", Vector2(84, 64)))
		_steer_group.add_child(_make_hold_button("", "steer_right", "secondary", "steer_right", Vector2(84, 64)))
	var pedal_group := HBoxContainer.new()
	pedal_group.add_theme_constant_override("separation", 8)
	pedal_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_touch_layer.add_child(pedal_group)
	pedal_group.add_child(_make_hold_button("Brake", "brake", "secondary", "brake", Vector2(88, 64)))
	pedal_group.add_child(_make_hold_button("Go", "accelerate", "primary", "accelerator", Vector2(92, 64)))

	# Auxiliary touch row: interact, handbrake, horn, camera, headlights, indicators.
	_touch_aux_row = HBoxContainer.new()
	_touch_aux_row.add_theme_constant_override("separation", 8)
	_touch_aux_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_touch_aux_row.size_flags_vertical = Control.SIZE_SHRINK_END
	bottom.add_child(_touch_aux_row)
	_interact_btn = AppButton.new()
	_interact_btn.variant = "primary"
	_interact_btn.size_preset = "md"
	_interact_btn.text = "Enter"
	_interact_btn.icon_name = "door"
	_interact_btn.focus_mode = Control.FOCUS_NONE
	_interact_btn.custom_minimum_size = Vector2(92, 56)
	_interact_btn.button_down.connect(func() -> void: Input.action_press("interact"))
	_interact_btn.button_up.connect(func() -> void: Input.action_release("interact"))
	_interact_btn.mouse_exited.connect(func() -> void:
		if _interact_btn != null and _interact_btn.button_pressed:
			Input.action_release("interact"))
	_interact_btn.visible = false
	_touch_aux_row.add_child(_interact_btn)
	_touch_aux_row.add_child(_make_hold_button("", "handbrake", "secondary", "handbrake", Vector2(56, 56)))
	_touch_aux_row.add_child(_make_tap_button("", "horn", "secondary", "horn", Vector2(56, 56)))
	_touch_aux_row.add_child(_make_tap_button("", "camera", "secondary", "camera", Vector2(56, 56)))
	_touch_aux_row.add_child(_make_tap_button("", "headlights", "secondary", "headlight", Vector2(56, 56)))
	_touch_aux_row.add_child(_make_tap_button("", "indicator_left", "secondary", "indicator_left", Vector2(48, 56)))
	_touch_aux_row.add_child(_make_tap_button("", "indicator_right", "secondary", "indicator_right", Vector2(48, 56)))
	_touch_aux_row.visible = false

	_build_pause_overlay()


func _make_hold_button(label_text: String, action: String, variant: String, icon_name: String, min_size: Vector2) -> AppButton:
	var btn := AppButton.new()
	btn.variant = variant
	btn.size_preset = "lg"
	btn.text = label_text
	btn.icon_name = icon_name
	btn.focus_mode = Control.FOCUS_NONE
	btn.button_down.connect(func() -> void: Input.action_press(action))
	btn.button_up.connect(func() -> void: Input.action_release(action))
	btn.mouse_exited.connect(func() -> void:
		if btn.button_pressed:
			Input.action_release(action))
	btn.custom_minimum_size = min_size
	return btn


func _make_tap_button(label_text: String, action: String, variant: String, icon_name: String, min_size: Vector2) -> AppButton:
	## Momentary buttons fire a single action press (for toggle-style actions
	## such as headlights, indicators, horn, camera).
	var btn := AppButton.new()
	btn.variant = variant
	btn.size_preset = "lg"
	btn.text = label_text
	btn.icon_name = icon_name
	btn.focus_mode = Control.FOCUS_NONE
	btn.pressed.connect(func() -> void: Input.action_press(action))
	btn.custom_minimum_size = min_size
	return btn


func _build_pause_overlay() -> void:
	var p := DesignTokens.palette(UIManager.dark())
	_pause_overlay = Control.new()
	_pause_overlay.name = "PauseOverlay"
	_pause_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_overlay.visible = false
	_root.add_child(_pause_overlay)

	var scrim := ColorRect.new()
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.color = p["scrim"]
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_overlay.add_child(scrim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_overlay.add_child(center)

	var card := AppCard.new()
	card.elevated = true
	card.padding = 26
	card.custom_minimum_size.x = 400
	center.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)

	var title := Label.new()
	title.text = "Paused"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", DesignTokens.font("bold"))
	title.add_theme_font_size_override("font_size", 28)
	v.add_child(title)
	var sub := Label.new()
	sub.text = "Your ride is saved automatically. Manila will wait."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_size_override("font_size", DesignTokens.FONT_SMALL)
	sub.add_theme_color_override("font_color", p["text_muted"])
	v.add_child(sub)

	var resume_btn := AppButton.new()
	resume_btn.variant = "primary"
	resume_btn.size_preset = "lg"
	resume_btn.icon_name = "play"
	resume_btn.text = "Resume driving"
	resume_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	resume_btn.pressed.connect(func() -> void: GameManager.resume_game())
	v.add_child(resume_btn)

	var settings_btn := AppButton.new()
	settings_btn.variant = "secondary"
	settings_btn.size_preset = "md"
	settings_btn.icon_name = "settings"
	settings_btn.text = "Settings"
	settings_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings_btn.pressed.connect(_open_settings_modal)
	v.add_child(settings_btn)

	var leave_btn := AppButton.new()
	leave_btn.variant = "secondary"
	leave_btn.size_preset = "md"
	leave_btn.icon_name = "back"
	leave_btn.text = "Back to main menu"
	leave_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	leave_btn.pressed.connect(_on_leave_pressed)
	v.add_child(leave_btn)


func _open_settings_modal() -> void:
	var card := AppCard.new()
	card.elevated = true
	card.padding = 24
	var panel := SettingsPanel.new()
	card.add_child(panel)
	UIManager.open_modal(card)
	panel.close_requested.connect(func() -> void: UIManager.close_modal(false))


func _on_leave_pressed() -> void:
	if BookingManager.has_active_booking():
		UIManager.confirm_dialog(
			"Leave this ride?",
			"Returning to the main menu cancels your active booking and ends the current ride.",
			"Leave ride",
			func() -> void: GameManager.return_to_menu(),
			"Keep driving",
			true
		)
	else:
		GameManager.return_to_menu()


# ---------------------------------------------------------------------------
# Refresh & signals
# ---------------------------------------------------------------------------

func _refresh_all() -> void:
	if _wallet_label == null:
		return
	var p := DesignTokens.palette(UIManager.dark())
	_wallet_label.text = EconomyManager.format_money(EconomyManager.balance())
	var vehicle := VehicleManager.active_vehicle()
	_vehicle_label.text = vehicle.display_name if vehicle != null else "Vehicle"
	_speed_label.add_theme_color_override("font_color", p["text"])
	if _pause_overlay != null:
		_pause_overlay.visible = GameManager.state == GameManager.State.PAUSED
	_update_touch_visibility()
	_update_vehicle_status()
	_update_trip_ui(WorldManager.vehicle.pos2d() if WorldManager.vehicle != null and is_instance_valid(WorldManager.vehicle) and WorldManager.vehicle.has_method("pos2d") else Vector2.INF)


func _update_trip_ui(pos: Vector2 = Vector2.INF) -> void:
	if _trip_status_label == null or not is_instance_valid(_trip_status_label):
		return
	var p := DesignTokens.palette(UIManager.dark())
	var b := BookingManager.active_booking
	if b == null:
		_trip_status_label.text = "FREE ROAM"
		_trip_status_label.add_theme_color_override("font_color", p["accent_text"])
		_trip_detail_label.text = "Manila Core"
		_trip_sub_label.text = "Check passenger requests in the main menu when you’re ready for a fare."
		_trip_icon.modulate = p["accent_text"]
		return
	_trip_status_label.text = BookingManager.status_label().to_upper()
	_trip_status_label.add_theme_color_override("font_color", p["accent_text"])
	_trip_detail_label.text = BookingManager.target_location_name()
	var distance_text := ""
	if pos != Vector2.INF:
		var d := pos.distance_to(BookingManager.target_point())
		distance_text = ("%.1f km" % (d / 1000.0)) if d >= 1000.0 else ("%d m" % int(round(d)))
	var sub_text := "%s · Fare %s" % [BookingManager.passenger_display_name(), EconomyManager.format_money(b.fare_total)]
	if not distance_text.is_empty():
		sub_text += " · ~%s away" % distance_text
	_trip_sub_label.text = sub_text
	_trip_icon.modulate = p["success"] if BookingManager.guidance_target() == "dropoff" else p["accent_text"]


func _update_touch_visibility() -> void:
	if _touch_layer == null or not is_instance_valid(_touch_layer):
		return
	var touch_device := DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") or OS.has_feature("web")
	var always_show: bool = bool(SettingsManager.get_value("touch_always_show", false))
	var show_touch: bool = SettingsManager.touch_controls_enabled() and (touch_device or always_show)
	_touch_layer.visible = show_touch
	if _touch_aux_row != null and is_instance_valid(_touch_aux_row):
		_touch_aux_row.visible = show_touch


func _process(delta: float) -> void:
	if _root == null or not is_instance_valid(_root):
		return
	if get_tree().paused:
		return
	if GameManager.state != GameManager.State.PLAYING:
		return
	var car = WorldManager.vehicle
	if car == null or not is_instance_valid(car) or not car.has_method("speed_kph"):
		return
	var pos: Vector2 = car.pos2d()
	_speed_label.text = str(int(round(absf(car.speed_kph()))))
	_street_timer -= delta
	if _street_timer <= 0.0:
		_street_timer = 0.3
		var street := NavigationManager.road_name_at(pos)
		_cached_street = street if not street.is_empty() else "Manila Core"
		_street_label.text = _cached_street
	BookingManager.update_driver_position(pos)
	_ui_timer -= delta
	if _ui_timer <= 0.0:
		_ui_timer = 0.15
		_update_trip_ui(pos)
	# Vehicle status readouts (gear, fuel, condition, lights, indicators, prompt).
	_status_timer -= delta
	if _status_timer <= 0.0:
		_status_timer = 0.12
		_update_vehicle_status()


func _update_vehicle_status() -> void:
	var car = WorldManager.vehicle
	if car == null or not is_instance_valid(car):
		return
	var p := DesignTokens.palette(UIManager.dark())
	if _gear_label != null and is_instance_valid(_gear_label) and car.has_method("gear_label"):
		_gear_label.text = str(car.call("gear_label"))
	if _fuel_label != null and is_instance_valid(_fuel_label):
		var vid := VehicleManager.active_vehicle_id()
		var fuel := MaintenanceManager.get_fuel(vid)
		var cap := 45.0
		var vdata := VehicleManager.active_vehicle()
		if vdata != null:
			cap = maxf(vdata.fuel_capacity_l, 1.0)
		_fuel_label.text = "Fuel %.0f%%" % clampf(fuel / cap * 100.0, 0.0, 100.0)
		_fuel_label.add_theme_color_override("font_color", p["warning"] if fuel / cap < 0.2 else p["text_muted"])
	if _condition_label != null and is_instance_valid(_condition_label):
		var vid := VehicleManager.active_vehicle_id()
		var cond := MaintenanceManager.get_condition(vid)
		var engine := MaintenanceManager.component_health(vid, "engine_health")
		var tires := MaintenanceManager.component_health(vid, "tire_health")
		_condition_label.text = "Cond %.0f%% · Eng %.0f%% · Tyres %.0f%%" % [cond, engine, tires]
		_condition_label.add_theme_color_override("font_color", p["danger"] if cond < 30.0 else (p["warning"] if cond < 60.0 else p["text_muted"]))
	if _lights_icon != null and is_instance_valid(_lights_icon):
		var on: bool = bool(car.get("headlights_on")) if "headlights_on" in car else false
		_lights_icon.modulate = p["warning"] if on else p["text_subtle"]
	if _ind_left_icon != null and is_instance_valid(_ind_left_icon) and _ind_right_icon != null and is_instance_valid(_ind_right_icon):
		var ind_on := false
		if car.has_method("indicator_blink_on"):
			ind_on = bool(car.call("indicator_blink_on"))
		var left: bool = bool(car.get("indicator_left")) if "indicator_left" in car else false
		var right: bool = bool(car.get("indicator_right")) if "indicator_right" in car else false
		_ind_left_icon.modulate = p["success"] if (left and ind_on) else p["text_subtle"]
		_ind_right_icon.modulate = p["success"] if (right and ind_on) else p["text_subtle"]
	# Interaction prompt + touch Enter/Exit button, driven by the player state.
	var pnode: Node = _find_player()
	var in_car: bool = pnode != null and pnode.has_method("is_in_vehicle") and bool(pnode.call("is_in_vehicle"))
	var can_enter: bool = pnode != null and pnode.has_method("near_vehicle") and bool(pnode.call("near_vehicle"))
	var touch_on: bool = _touch_layer != null and _touch_layer.visible
	if _prompt_label != null and is_instance_valid(_prompt_label):
		if in_car:
			_prompt_label.visible = false
		elif can_enter and not touch_on:
			_prompt_label.visible = true
			_prompt_label.text = "Press E to enter the vehicle"
			_prompt_label.add_theme_color_override("font_color", p["accent_text"])
		else:
			_prompt_label.visible = false
	if _interact_btn != null and is_instance_valid(_interact_btn):
		_interact_btn.visible = in_car or can_enter
		_interact_btn.text = "Exit" if in_car else "Enter"


func _find_player() -> Node:
	var parent := get_parent()
	if parent != null:
		var p := parent.get_node_or_null("Player")
		if p != null:
			return p
	if get_tree().current_scene != null:
		return get_tree().current_scene.get_node_or_null("Player")
	return null


func _on_wheel_steering(value: float) -> void:
	# Map the analog wheel value (-1..1) onto the digital steering actions with
	# strength so the vehicle physics stays identical for touch and keyboard.
	if absf(value) < 0.05:
		Input.action_release("steer_left")
		Input.action_release("steer_right")
	elif value > 0.0:
		Input.action_release("steer_left")
		Input.action_press("steer_right", clampf(value, 0.0, 1.0))
	else:
		Input.action_release("steer_right")
		Input.action_press("steer_left", clampf(-value, 0.0, 1.0))


func _on_state_changed(new_state: int) -> void:
	if _pause_overlay != null and is_instance_valid(_pause_overlay):
		_pause_overlay.visible = new_state == GameManager.State.PAUSED
	if new_state == GameManager.State.PLAYING:
		_wallet_label.text = EconomyManager.format_money(EconomyManager.balance())
		_update_trip_ui()


func _on_wallet_changed(balance: int) -> void:
	if _wallet_label != null and is_instance_valid(_wallet_label):
		_wallet_label.text = EconomyManager.format_money(balance)


func _on_booking_changed(_booking: BookingData) -> void:
	_update_trip_ui()


func _on_setting_changed(key: String, _value: Variant) -> void:
	if key == "touch_controls" or key == "touch_always_show":
		_update_touch_visibility()
	elif key == "steering_mode":
		_on_theme_changed(UIManager.theme)


func _on_theme_changed(_theme: Theme) -> void:
	if not is_inside_tree():
		return
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_root = null
	_pause_overlay = null
	_touch_layer = null
	_build()
	_refresh_all()


func _on_booking_completed(booking: BookingData, summary: Dictionary) -> void:
	# Hold the simulation behind the summary card; HUD and modal host process
	# while paused because they run in ALWAYS mode.
	get_tree().paused = true
	_show_completion_modal(booking, summary)


func _show_completion_modal(_booking: BookingData, summary: Dictionary) -> void:
	var p := DesignTokens.palette(UIManager.dark())
	var card := AppCard.new()
	card.elevated = true
	card.padding = 26
	card.custom_minimum_size.x = 440
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	v.add_child(header)
	var tile := PanelContainer.new()
	tile.custom_minimum_size = Vector2(46, 46)
	tile.add_theme_stylebox_override("panel", UiThemeBuilder.rounded_box(p["accent_soft"], 23))
	header.add_child(tile)
	var tile_pad := MarginContainer.new()
	tile_pad.add_theme_constant_override("margin_left", 12)
	tile_pad.add_theme_constant_override("margin_right", 12)
	tile_pad.add_theme_constant_override("margin_top", 12)
	tile_pad.add_theme_constant_override("margin_bottom", 12)
	tile.add_child(tile_pad)
	var check := TextureRect.new()
	check.texture = DesignTokens.icon("check")
	check.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	check.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	check.modulate = p["success"]
	tile_pad.add_child(check)
	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 0)
	title_col.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_child(title_col)
	var title := Label.new()
	title.text = "Ride complete"
	title.add_theme_font_override("font", DesignTokens.font("bold"))
	title.add_theme_font_size_override("font_size", DesignTokens.FONT_TITLE)
	title_col.add_child(title)
	var route_line := Label.new()
	route_line.text = "%s → %s" % [str(summary.get("pickup_name", "Pickup")), str(summary.get("dropoff_name", "Destination"))]
	route_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	route_line.add_theme_font_size_override("font_size", DesignTokens.FONT_SMALL)
	route_line.add_theme_color_override("font_color", p["text_muted"])
	title_col.add_child(route_line)

	var fare_panel := PanelContainer.new()
	fare_panel.add_theme_stylebox_override("panel", UiThemeBuilder.rounded_box(p["surface_alt"], DesignTokens.RADIUS_MD, p["border"], 1, 16, 12))
	v.add_child(fare_panel)
	var fare_row := HBoxContainer.new()
	fare_panel.add_child(fare_row)
	var fare_cap := Label.new()
	fare_cap.text = "Fare earned"
	fare_cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fare_cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fare_cap.add_theme_font_size_override("font_size", DesignTokens.FONT_SMALL)
	fare_cap.add_theme_color_override("font_color", p["text_muted"])
	fare_row.add_child(fare_cap)
	var fare_value := Label.new()
	fare_value.text = EconomyManager.format_money(int(summary.get("fare_total", 0)))
	fare_value.add_theme_font_override("font", DesignTokens.font("bold"))
	fare_value.add_theme_font_size_override("font_size", 26)
	fare_value.add_theme_color_override("font_color", p["accent_text"])
	fare_row.add_child(fare_value)

	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 8)
	v.add_child(stats)
	stats.add_child(_completion_stat("Distance", "%.1f km" % (float(summary.get("distance_m", 0.0)) / 1000.0), p))
	stats.add_child(_completion_stat("Rating", "%.1f ★" % float(summary.get("rating", 5)), p))
	stats.add_child(_completion_stat("Passenger", str(summary.get("passenger", "Commuter")), p))

	var xp_row := HBoxContainer.new()
	xp_row.add_theme_constant_override("separation", 6)
	v.add_child(xp_row)
	var xp_badge := PanelContainer.new()
	xp_badge.add_theme_stylebox_override("panel", UiThemeBuilder.rounded_box(p["accent_soft"], DesignTokens.RADIUS_PILL, Color.TRANSPARENT, 0, 10, 4))
	xp_row.add_child(xp_badge)
	var xp_lbl := Label.new()
	xp_lbl.text = "+%d XP" % int(summary.get("xp_gained", 0))
	xp_lbl.add_theme_font_override("font", DesignTokens.font("semibold"))
	xp_lbl.add_theme_font_size_override("font_size", DesignTokens.FONT_SMALL)
	xp_lbl.add_theme_color_override("font_color", p["accent_text"])
	xp_badge.add_child(xp_lbl)
	var level_lbl := Label.new()
	level_lbl.text = "Level %d · %s" % [ProgressionManager.level(), ProgressionManager.title()]
	level_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	level_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	level_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	level_lbl.add_theme_font_size_override("font_size", DesignTokens.FONT_SMALL)
	level_lbl.add_theme_color_override("font_color", p["text_muted"])
	xp_row.add_child(level_lbl)

	var continue_btn := AppButton.new()
	continue_btn.variant = "primary"
	continue_btn.size_preset = "lg"
	continue_btn.icon_name = "car"
	continue_btn.text = "Continue driving"
	continue_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	continue_btn.pressed.connect(_on_completion_continue)
	v.add_child(continue_btn)

	var menu_btn := AppButton.new()
	menu_btn.variant = "secondary"
	menu_btn.size_preset = "md"
	menu_btn.icon_name = "home"
	menu_btn.text = "Back to main menu"
	menu_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_btn.pressed.connect(_on_completion_menu)
	v.add_child(menu_btn)

	UIManager.open_modal(card)


func _completion_stat(caption: String, value_text: String, p: Dictionary) -> Control:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 0)
	var value := Label.new()
	value.text = value_text
	value.add_theme_font_override("font", DesignTokens.font("semibold"))
	value.add_theme_font_size_override("font_size", DesignTokens.FONT_BODY)
	value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	box.add_child(value)
	var cap := Label.new()
	cap.text = caption
	cap.add_theme_font_size_override("font_size", DesignTokens.FONT_CAPTION)
	cap.add_theme_color_override("font_color", p["text_muted"])
	box.add_child(cap)
	return box


func _on_completion_continue() -> void:
	get_tree().paused = false
	UIManager.close_modal(false)


func _on_completion_menu() -> void:
	get_tree().paused = false
	UIManager.close_modal(false)
	GameManager.return_to_menu()
