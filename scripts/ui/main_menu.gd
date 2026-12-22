extends Control
## Main menu shell: low-poly Manila hero, passenger request board, profile,
## garage and settings. Rebuilds when the shared theme changes.

var _active_tab := "home"
var _selected_district_id := GameManager.DEFAULT_DISTRICT
var _home_page: ScrollContainer
var _explore_page: ScrollContainer
var _nav: BottomNav

# Home labels
var _name_label: Label
var _level_label: Label
var _rating_label: Label
var _wallet_value: Label
var _distance_value: Label
var _rides_value: Label
var _xp_bar: ProgressBar
var _xp_label: Label
var _start_btn: AppButton
var _status: AppStatusChip
var _district_button: AppButton

# Explore state
var _request_list: VBoxContainer
var _ride_offers: Array[Dictionary] = []


class Backdrop extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		var p := DesignTokens.palette(UIManager.dark())
		var steps := 48
		var top: Color = p["bg_top"]
		var bottom: Color = p["bg_bottom"]
		for i in range(steps):
			var t := float(i) / float(steps - 1)
			var col := top.lerp(bottom, t)
			draw_rect(Rect2(0.0, size.y * t, size.x, size.y / float(steps) + 1.5), col)
		var glow: Color = p["bg_glow"]
		for r in range(4):
			var radius := size.x * (0.34 - float(r) * 0.06)
			var alpha := 0.055 + float(r) * 0.012
			draw_circle(Vector2(size.x * 0.84, size.y * 0.06), radius, Color(glow.r, glow.g, glow.b, alpha))
			draw_circle(Vector2(size.x * 0.05, size.y * 0.98), radius * 0.8, Color(glow.r, glow.g, glow.b, alpha * 0.8))


func _ready() -> void:
	theme = UIManager.theme
	mouse_filter = Control.MOUSE_FILTER_STOP
	UIManager.theme_changed.connect(_on_theme_changed)
	SettingsManager.settings_changed.connect(_on_setting_changed)
	SaveManager.profile_saved.connect(_refresh_profile)
	SaveManager.profile_loaded.connect(_refresh_profile)
	EconomyManager.wallet_changed.connect(func(_balance: int) -> void: _refresh_profile())
	PlayerManager.profile_updated.connect(_refresh_profile)
	ProgressionManager.xp_changed.connect(func(_xp: int, _level: int) -> void: _refresh_profile())
	ProgressionManager.level_up.connect(func(_level: int, _title: String) -> void: _refresh_profile())
	VehicleManager.active_vehicle_changed.connect(func(_v: VehicleData) -> void: _refresh_profile())
	BookingManager.booking_created.connect(func(_b: BookingData) -> void: _on_booking_changed())
	BookingManager.booking_state_changed.connect(func(_b: BookingData) -> void: _on_booking_changed())
	BookingManager.booking_cancelled.connect(func(_b: BookingData) -> void: _on_booking_changed())
	BookingManager.booking_completed.connect(func(_b: BookingData, _s: Dictionary) -> void: _on_booking_changed())
	GameManager.state_changed.connect(_on_game_state_changed)

	_selected_district_id = str(SettingsManager.get_value("district", GameManager.DEFAULT_DISTRICT))
	if BookingManager.has_active_booking():
		_selected_district_id = String(BookingManager.active_booking.district)
	if not _district_is_available(_selected_district_id):
		_selected_district_id = GameManager.DEFAULT_DISTRICT
	if NavigationManager.district_id != _selected_district_id or not NavigationManager.has_graph():
		NavigationManager.load_district(_selected_district_id)

	_build_all()


func _clear_children() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()


func _build_all() -> void:
	_clear_children()
	_name_label = null
	_level_label = null
	_rating_label = null
	_wallet_value = null
	_distance_value = null
	_rides_value = null
	_xp_bar = null
	_xp_label = null
	_start_btn = null
	_status = null
	_district_button = null
	_request_list = null

	theme = UIManager.theme
	var backdrop := Backdrop.new()
	backdrop.name = "Backdrop"
	add_child(backdrop)

	var margin := MarginContainer.new()
	margin.name = "Layout"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var viewport_width := get_viewport_rect().size.x
	var window_size := get_window().size
	var portrait_window := window_size.y > window_size.x
	var outer_margin := 48 if portrait_window else (16 if viewport_width < 700.0 else 32)
	margin.add_theme_constant_override("margin_left", outer_margin)
	margin.add_theme_constant_override("margin_right", outer_margin)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 16)
	add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	margin.add_child(col)
	col.add_child(_build_topbar())

	_home_page = _build_home_page()
	col.add_child(_home_page)
	_explore_page = _build_explore_page()
	col.add_child(_explore_page)

	var nav_center := CenterContainer.new()
	col.add_child(nav_center)
	_nav = BottomNav.new()
	var nav_width := viewport_width - outer_margin * 2.0 if portrait_window else 460.0
	_nav.custom_minimum_size = Vector2(maxf(nav_width, 280.0), 60)
	nav_center.add_child(_nav)
	_nav.add_item("home", "Home", "car")
	_nav.add_item("explore", "Explore", "route")
	_nav.tab_selected.connect(_show_tab)

	_show_tab(_active_tab, false)
	_refresh_profile()
	if _active_tab == "explore":
		_refresh_ride_requests()


# ---------------------------------------------------------------------------
# Top bar
# ---------------------------------------------------------------------------

func _build_topbar() -> Control:
	var p := DesignTokens.palette(UIManager.dark())
	var bar := HBoxContainer.new()
	bar.custom_minimum_size.y = 52
	bar.add_theme_constant_override("separation", 12)

	var logo := TextureRect.new()
	logo.texture = Branding.app_icon()
	logo.custom_minimum_size = Vector2(42, 42)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bar.add_child(logo)

	var brand := VBoxContainer.new()
	brand.add_theme_constant_override("separation", -2)
	brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(brand)
	var title := Label.new()
	title.text = "METRO MANILA RIDE"
	title.add_theme_font_override("font", DesignTokens.font("bold"))
	title.add_theme_font_size_override("font_size", 17)
	brand.add_child(title)
	var tagline := Label.new()
	tagline.text = "Your ride through Metro Manila"
	tagline.add_theme_font_size_override("font_size", DesignTokens.FONT_SMALL)
	tagline.add_theme_color_override("font_color", p["text_muted"])
	brand.add_child(tagline)

	var theme_btn := AppButton.new()
	theme_btn.variant = "secondary"
	theme_btn.size_preset = "sm"
	theme_btn.icon_name = "sun" if UIManager.dark() else "moon"
	theme_btn.tooltip_text = "Toggle light / dark theme"
	theme_btn.pressed.connect(_on_theme_toggle_pressed)
	bar.add_child(theme_btn)

	var settings_btn := AppButton.new()
	settings_btn.variant = "ghost"
	settings_btn.size_preset = "sm"
	settings_btn.text = ""
	settings_btn.icon_name = "settings"
	settings_btn.pressed.connect(_open_settings)
	bar.add_child(settings_btn)
	return bar


func _on_theme_toggle_pressed() -> void:
	SettingsManager.set_value("theme", "light" if UIManager.dark() else "dark")


# ---------------------------------------------------------------------------
# Home tab
# ---------------------------------------------------------------------------

func _build_home_page() -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO

	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_left", 2)
	pad.add_theme_constant_override("margin_right", 2)
	pad.add_theme_constant_override("margin_top", 2)
	pad.add_theme_constant_override("margin_bottom", 2)
	scroll.add_child(pad)

	var responsive := ResponsiveContainer.new()
	responsive.width_breakpoint = 900.0
	responsive.gap = 24.0
	responsive.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	responsive.size_flags_vertical = Control.SIZE_EXPAND_FILL
	responsive.custom_minimum_size.y = 500
	pad.add_child(responsive)

	responsive.add_child(_build_hero())
	responsive.add_child(_build_side_column())
	return scroll


func _build_hero() -> Control:
	var p := DesignTokens.palette(UIManager.dark())
	var hero := PanelContainer.new()
	hero.clip_contents = true
	hero.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero.size_flags_vertical = Control.SIZE_FILL
	hero.custom_minimum_size = Vector2(0, 500)
	var sb := UiThemeBuilder.rounded_box(p["surface"], DesignTokens.RADIUS_XL, p["border"], 1, 0, 0, p["shadow"], 24, Vector2(0, 12))
	hero.add_theme_stylebox_override("panel", sb)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 0)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero.add_child(root)

	# Large rendered 3D scene replaces the static logo/map art as the visual anchor.
	var stage := SubViewportContainer.new()
	stage.set_script(load("res://scripts/ui/low_poly_menu_stage.gd"))
	stage.name = "LowPolyManilaStage"
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.custom_minimum_size.y = 340
	stage.clip_contents = true
	root.add_child(stage)

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 24)
	pad.add_theme_constant_override("margin_right", 24)
	pad.add_theme_constant_override("margin_top", 18)
	pad.add_theme_constant_override("margin_bottom", 18)
	pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(pad)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(v)

	var chip_row := HBoxContainer.new()
	chip_row.add_theme_constant_override("separation", 8)
	chip_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(chip_row)
	chip_row.add_child(_make_chip("PASSENGER DRIVER", p["accent"], p["on_accent"]))
	_district_button = AppButton.new()
	_district_button.variant = "menu_secondary"
	_district_button.size_preset = "sm"
	_district_button.icon_name = "location"
	_district_button.text = _district_display_name(_selected_district_id)
	_district_button.tooltip_text = "Choose a playable district"
	_district_button.pressed.connect(_open_district_menu)
	chip_row.add_child(_district_button)

	var headline := Label.new()
	headline.text = "Your next ride starts here."
	headline.add_theme_font_override("font", DesignTokens.font("bold"))
	headline.add_theme_font_size_override("font_size", 28)
	headline.add_theme_color_override("font_color", p["text"])
	v.add_child(headline)

	var sub := Label.new()
	sub.text = "Real streets. Familiar places. A city ready to move with you."
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_size_override("font_size", DesignTokens.FONT_SMALL)
	sub.add_theme_color_override("font_color", p["text_muted"])
	v.add_child(sub)
	return hero


func _make_chip(text: String, bg: Color, fg: Color) -> Control:
	var chip := PanelContainer.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := UiThemeBuilder.rounded_box(bg, DesignTokens.RADIUS_PILL, Color.TRANSPARENT, 0, 10, 4)
	chip.add_theme_stylebox_override("panel", sb)
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_override("font", DesignTokens.font("semibold"))
	lbl.add_theme_font_size_override("font_size", 10)
	lbl.add_theme_color_override("font_color", fg)
	chip.add_child(lbl)
	return chip


func _district_is_available(district_id: String) -> bool:
	if not MapManager.district_index.has(district_id):
		return false
	return bool(MapManager.district_index[district_id].get("available", false))


func _district_display_name(district_id: String) -> String:
	if MapManager.district_index.has(district_id):
		return str(MapManager.district_index[district_id].get("name", district_id))
	return district_id.replace("_", " ").capitalize()


func _open_district_menu() -> void:
	if BookingManager.has_active_booking():
		UIManager.show_toast("Finish your passenger ride before changing districts.", "warning")
		return
	var popup := PopupMenu.new()
	popup.theme = UIManager.theme
	var idx := 0
	for district_id in MapManager.district_index.keys():
		if not _district_is_available(str(district_id)):
			continue
		popup.add_item(_district_display_name(str(district_id)), idx)
		popup.set_item_metadata(idx, str(district_id))
		idx += 1
	if idx < 2:
		popup.queue_free()
		UIManager.show_toast("No other playable district is available yet.", "info")
		return
	popup.id_pressed.connect(func(item_id: int) -> void:
		_select_district(str(popup.get_item_metadata(item_id)))
	)
	add_child(popup)
	var rect := _district_button.get_global_rect()
	popup.position = Vector2i(int(rect.position.x), int(rect.position.y + rect.size.y))
	popup.popup()
	popup.popup_hide.connect(popup.queue_free)


func _select_district(district_id: String) -> void:
	if not _district_is_available(district_id):
		return
	_selected_district_id = district_id
	SettingsManager.set_value("district", district_id)
	NavigationManager.load_district(district_id)
	if _district_button != null and is_instance_valid(_district_button):
		_district_button.text = _district_display_name(district_id)
	if _active_tab == "explore":
		_refresh_ride_requests()
	_refresh_profile()


func _build_side_column() -> Control:
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_FILL
	side.add_theme_constant_override("separation", 10)
	side.add_child(_build_career_card())

	_start_btn = AppButton.new()
	_start_btn.variant = "menu_primary"
	_start_btn.size_preset = "menu"
	_start_btn.icon_name = ""
	_start_btn.text = "Start Driving"
	_start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_start_btn.pressed.connect(_on_start_pressed)
	side.add_child(_start_btn)

	var secondary_row := HBoxContainer.new()
	secondary_row.add_theme_constant_override("separation", 10)
	side.add_child(secondary_row)
	var explore_btn := AppButton.new()
	explore_btn.variant = "menu_secondary"
	explore_btn.size_preset = "menu"
	explore_btn.icon_name = "route"
	explore_btn.text = "Passenger rides"
	explore_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	explore_btn.pressed.connect(func() -> void: _show_tab("explore"))
	secondary_row.add_child(explore_btn)
	var garage_btn := AppButton.new()
	garage_btn.variant = "menu_secondary"
	garage_btn.size_preset = "menu"
	garage_btn.icon_name = "car"
	garage_btn.text = "Garage"
	garage_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	garage_btn.pressed.connect(_open_garage)
	secondary_row.add_child(garage_btn)

	_status = AppStatusChip.new()
	side.add_child(_status)
	return side


func _build_career_card() -> AppCard:
	var p := DesignTokens.palette(UIManager.dark())
	var card := AppCard.new()
	card.padding = 18
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	v.add_child(header)
	var section := Label.new()
	section.text = "DRIVER PROFILE"
	section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	section.add_theme_font_override("font", DesignTokens.font("semibold"))
	section.add_theme_font_size_override("font_size", DesignTokens.FONT_CAPTION)
	section.add_theme_color_override("font_color", p["accent_text"])
	header.add_child(section)
	var garage_btn := AppButton.new()
	garage_btn.variant = "ghost"
	garage_btn.size_preset = "sm"
	garage_btn.text = "Your vehicle"
	garage_btn.icon_name = "car"
	garage_btn.pressed.connect(_open_garage)
	header.add_child(garage_btn)

	var identity := HBoxContainer.new()
	identity.add_theme_constant_override("separation", 12)
	v.add_child(identity)
	var avatar := PanelContainer.new()
	avatar.custom_minimum_size = Vector2(48, 48)
	avatar.add_theme_stylebox_override("panel", UiThemeBuilder.rounded_box(p["accent_soft"], 24))
	identity.add_child(avatar)
	var avatar_pad := MarginContainer.new()
	avatar_pad.add_theme_constant_override("margin_left", 12)
	avatar_pad.add_theme_constant_override("margin_right", 12)
	avatar_pad.add_theme_constant_override("margin_top", 12)
	avatar_pad.add_theme_constant_override("margin_bottom", 12)
	avatar.add_child(avatar_pad)
	var avatar_icon := TextureRect.new()
	avatar_icon.texture = DesignTokens.icon("user")
	avatar_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	avatar_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	avatar_icon.modulate = p["accent_text"]
	avatar_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	avatar_pad.add_child(avatar_icon)

	var who := VBoxContainer.new()
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.add_theme_constant_override("separation", 0)
	who.alignment = BoxContainer.ALIGNMENT_CENTER
	identity.add_child(who)
	_name_label = Label.new()
	_name_label.add_theme_font_override("font", DesignTokens.font("semibold"))
	_name_label.add_theme_font_size_override("font_size", 20)
	_name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	who.add_child(_name_label)
	_level_label = Label.new()
	_level_label.add_theme_font_size_override("font_size", DesignTokens.FONT_SMALL)
	_level_label.add_theme_color_override("font_color", p["text_muted"])
	_level_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	who.add_child(_level_label)

	var rating_box := VBoxContainer.new()
	rating_box.alignment = BoxContainer.ALIGNMENT_CENTER
	rating_box.add_theme_constant_override("separation", 0)
	identity.add_child(rating_box)
	var rating_row := HBoxContainer.new()
	rating_row.add_theme_constant_override("separation", 4)
	rating_row.alignment = BoxContainer.ALIGNMENT_END
	rating_box.add_child(rating_row)
	var star := TextureRect.new()
	star.texture = DesignTokens.icon("star")
	star.custom_minimum_size = Vector2(15, 15)
	star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	star.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	star.modulate = p["gold"]
	star.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rating_row.add_child(star)
	_rating_label = Label.new()
	_rating_label.add_theme_font_override("font", DesignTokens.font("semibold"))
	_rating_label.add_theme_font_size_override("font_size", DesignTokens.FONT_BODY)
	rating_row.add_child(_rating_label)
	var rating_cap := Label.new()
	rating_cap.text = "RATING"
	rating_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rating_cap.add_theme_font_size_override("font_size", 10)
	rating_cap.add_theme_color_override("font_color", p["text_subtle"])
	rating_box.add_child(rating_cap)

	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 8)
	v.add_child(stats)
	_wallet_value = _add_stat_block(stats, "Wallet", p["accent_text"])
	_distance_value = _add_stat_block(stats, "Distance", p["text"])
	_rides_value = _add_stat_block(stats, "Rides", p["text"])

	var xp_box := VBoxContainer.new()
	xp_box.add_theme_constant_override("separation", 4)
	v.add_child(xp_box)
	var xp_row := HBoxContainer.new()
	xp_box.add_child(xp_row)
	var xp_cap := Label.new()
	xp_cap.text = "LEVEL PROGRESS"
	xp_cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	xp_cap.add_theme_font_size_override("font_size", 10)
	xp_cap.add_theme_font_override("font", DesignTokens.font("semibold"))
	xp_cap.add_theme_color_override("font_color", p["text_subtle"])
	xp_row.add_child(xp_cap)
	_xp_label = Label.new()
	_xp_label.add_theme_font_size_override("font_size", DesignTokens.FONT_CAPTION)
	_xp_label.add_theme_color_override("font_color", p["text_muted"])
	xp_row.add_child(_xp_label)
	_xp_bar = ProgressBar.new()
	_xp_bar.show_percentage = false
	_xp_bar.custom_minimum_size.y = 8
	_xp_bar.max_value = 100.0
	_xp_bar.add_theme_stylebox_override("background", UiThemeBuilder.box(p["track"], 4))
	_xp_bar.add_theme_stylebox_override("fill", UiThemeBuilder.box(p["accent"], 4))
	xp_box.add_child(_xp_bar)
	return card


func _add_stat_block(parent: Control, caption: String, value_color: Color) -> Label:
	var p := DesignTokens.palette(UIManager.dark())
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 0)
	parent.add_child(box)
	var value := Label.new()
	value.text = "—"
	value.add_theme_font_override("font", DesignTokens.font("semibold"))
	value.add_theme_font_size_override("font_size", DesignTokens.FONT_SUBTITLE)
	value.add_theme_color_override("font_color", value_color)
	value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	box.add_child(value)
	var cap := Label.new()
	cap.text = caption
	cap.add_theme_font_size_override("font_size", DesignTokens.FONT_CAPTION)
	cap.add_theme_color_override("font_color", p["text_subtle"])
	box.add_child(cap)
	return value


# ---------------------------------------------------------------------------
# Explore tab
# ---------------------------------------------------------------------------

func _build_explore_page() -> ScrollContainer:
	var p := DesignTokens.palette(UIManager.dark())
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	var wrap_box := VBoxContainer.new()
	wrap_box.custom_minimum_size.x = minf(940.0, get_viewport_rect().size.x - 96.0)
	center.add_child(wrap_box)

	var card := AppCard.new()
	card.padding = 22
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap_box.add_child(card)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 14)
	card.add_child(content)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	content.add_child(header)
	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 3)
	header.add_child(title_box)
	var title := Label.new()
	title.text = "Passenger requests"
	title.add_theme_font_override("font", DesignTokens.font("bold"))
	title.add_theme_font_size_override("font_size", DesignTokens.FONT_TITLE)
	title_box.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "Accept a ride, pick up your passenger, then take them to their destination."
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.add_theme_font_size_override("font_size", DesignTokens.FONT_SMALL)
	subtitle.add_theme_color_override("font_color", p["text_muted"])
	title_box.add_child(subtitle)

	var refresh := AppButton.new()
	refresh.variant = "menu_secondary"
	refresh.size_preset = "menu"
	refresh.text = "Refresh"
	refresh.icon_name = "route"
	refresh.tooltip_text = "Find new passenger requests"
	refresh.pressed.connect(_refresh_ride_requests)
	header.add_child(refresh)

	var area := HBoxContainer.new()
	area.add_theme_constant_override("separation", 8)
	content.add_child(area)
	var area_icon := TextureRect.new()
	area_icon.texture = DesignTokens.icon("location")
	area_icon.custom_minimum_size = Vector2(16, 16)
	area_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	area_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	area_icon.modulate = p["accent_text"]
	area_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	area.add_child(area_icon)
	var area_label := Label.new()
	area_label.text = "%s  ·  PASSENGER DRIVER" % _district_display_name(_selected_district_id).to_upper()
	area_label.add_theme_font_override("font", DesignTokens.font("semibold"))
	area_label.add_theme_font_size_override("font_size", DesignTokens.FONT_CAPTION)
	area_label.add_theme_color_override("font_color", p["accent_text"])
	area.add_child(area_label)
	content.add_child(HSeparator.new())

	_request_list = VBoxContainer.new()
	_request_list.add_theme_constant_override("separation", 10)
	content.add_child(_request_list)
	var loading_label := Label.new()
	loading_label.text = "Passenger requests will appear when you open this screen."
	loading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	loading_label.add_theme_font_size_override("font_size", DesignTokens.FONT_SMALL)
	loading_label.add_theme_color_override("font_color", p["text_muted"])
	_request_list.add_child(loading_label)
	return scroll


func _refresh_ride_requests() -> void:
	if _request_list == null or not is_instance_valid(_request_list):
		return
	for child in _request_list.get_children():
		_request_list.remove_child(child)
		child.queue_free()
	if BookingManager.has_active_booking():
		_request_list.add_child(_build_active_ride_card())
		return
	_ride_offers = _generate_ride_offers()
	if _ride_offers.is_empty():
		var empty := Label.new()
		empty.text = "No drivable passenger requests are available right now. Refresh to check again."
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.add_theme_font_size_override("font_size", DesignTokens.FONT_SMALL)
		empty.add_theme_color_override("font_color", DesignTokens.palette(UIManager.dark())["text_muted"])
		_request_list.add_child(empty)
		return
	for offer in _ride_offers:
		_request_list.add_child(_build_ride_offer_card(offer))


func _generate_ride_offers() -> Array[Dictionary]:
	var offers: Array[Dictionary] = []
	var pois := NavigationManager.search_pois("", "", 2400, _selected_district_id)
	if pois.size() < 2:
		return offers
	var center := _district_center(_selected_district_id)
	var driver_start := _dispatch_start_point(center)
	var nearby: Array = pois.duplicate()
	nearby.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return _ride_poi_point(a).distance_squared_to(center) < _ride_poi_point(b).distance_squared_to(center))
	var pickup_pool := nearby.slice(0, mini(80, nearby.size()))
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var passengers := BookingManager.passengers()
	var attempts := 0
	while offers.size() < 4 and attempts < 72:
		attempts += 1
		var pickup: Dictionary = pickup_pool[rng.randi_range(0, pickup_pool.size() - 1)]
		var dropoff: Dictionary = pois[rng.randi_range(0, pois.size() - 1)]
		if str(pickup.get("id", "")) == str(dropoff.get("id", "")):
			continue
		var pickup_route := NavigationManager.find_route(driver_start, _ride_poi_point(pickup))
		if not bool(pickup_route.get("found", false)):
			continue
		var estimate := BookingManager.estimate_route(pickup, dropoff)
		if not bool(estimate.get("found", false)):
			continue
		var route: Dictionary = estimate["route"]
		var distance_m := float(route.get("distance_m", 0.0))
		if distance_m < 800.0 or distance_m > 18000.0:
			continue
		var passenger: PassengerData = passengers[offers.size() % passengers.size()] if not passengers.is_empty() else null
		offers.append({"pickup": pickup, "dropoff": dropoff, "estimate": estimate, "pickup_distance_m": float(pickup_route.get("distance_m", 0.0)), "passenger": passenger})
	return offers


func _ride_poi_point(poi: Dictionary) -> Vector2:
	return Vector2(float(poi.get("x", 0.0)), float(poi.get("z", 0.0)))


func _district_center(district_id: String) -> Vector2:
	var district: Dictionary = MapManager.district_index.get(district_id, {})
	var center: Dictionary = district.get("center", {})
	return Vector2(float(center.get("x", 0.0)), float(center.get("z", 0.0)))


func _dispatch_start_point(fallback: Vector2) -> Vector2:
	var nearest := NavigationManager.nearest_node(fallback, 2500.0)
	if nearest >= 0 and nearest < NavigationManager.nodes.size():
		return NavigationManager.nodes[nearest]
	return fallback


func _build_ride_offer_card(offer: Dictionary) -> Control:
	var p := DesignTokens.palette(UIManager.dark())
	var card := AppCard.new()
	card.padding = 16
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	card.add_child(body)

	var pickup: Dictionary = offer["pickup"]
	var dropoff: Dictionary = offer["dropoff"]
	var estimate: Dictionary = offer["estimate"]
	var route: Dictionary = estimate["route"]
	var quote: Dictionary = estimate["quote"]
	var passenger: PassengerData = offer.get("passenger")
	var passenger_name := passenger.display_name if passenger != null else "Manila commuter"
	var fare_multiplier := passenger.fare_multiplier if passenger != null else 1.0
	var estimated_fare := maxi(int(round(float(quote.get("total", 0)) * fare_multiplier)), int(BookingManager.fare_profile.minimum_fare))

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	body.add_child(top)
	var avatar := PanelContainer.new()
	avatar.custom_minimum_size = Vector2(42, 42)
	avatar.add_theme_stylebox_override("panel", UiThemeBuilder.rounded_box(p["accent_soft"], 21))
	top.add_child(avatar)
	var avatar_name := Label.new()
	avatar_name.text = passenger_name.substr(0, 1).to_upper()
	avatar_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	avatar_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	avatar_name.add_theme_font_override("font", DesignTokens.font("bold"))
	avatar_name.add_theme_font_size_override("font_size", DesignTokens.FONT_SUBTITLE)
	avatar_name.add_theme_color_override("font_color", p["accent_text"])
	avatar.add_child(avatar_name)
	var identity := VBoxContainer.new()
	identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	identity.add_theme_constant_override("separation", 1)
	top.add_child(identity)
	var name_label := Label.new()
	name_label.text = passenger_name
	name_label.add_theme_font_override("font", DesignTokens.font("semibold"))
	name_label.add_theme_font_size_override("font_size", DesignTokens.FONT_BODY)
	identity.add_child(name_label)
	var type_label := Label.new()
	type_label.text = "Passenger request  ·  %s" % (passenger.archetype.capitalize() if passenger != null else "Economy")
	type_label.add_theme_font_size_override("font_size", DesignTokens.FONT_CAPTION)
	type_label.add_theme_color_override("font_color", p["text_muted"])
	identity.add_child(type_label)
	var fare := Label.new()
	fare.text = EconomyManager.format_money(estimated_fare)
	fare.add_theme_font_override("font", DesignTokens.font("bold"))
	fare.add_theme_font_size_override("font_size", DesignTokens.FONT_SUBTITLE)
	fare.add_theme_color_override("font_color", p["accent_text"])
	fare.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(fare)

	var route_card := PanelContainer.new()
	route_card.add_theme_stylebox_override("panel", UiThemeBuilder.rounded_box(p["surface_alt"], DesignTokens.RADIUS_MD, Color.TRANSPARENT, 0, 12, 10))
	body.add_child(route_card)
	var route_box := VBoxContainer.new()
	route_box.add_theme_constant_override("separation", 7)
	route_card.add_child(route_box)
	route_box.add_child(_build_route_location("PICK UP", str(pickup.get("name", "Passenger pickup")), "location", p))
	var connector := HSeparator.new()
	connector.add_theme_stylebox_override("separator", UiThemeBuilder.box(p["border"], 0))
	route_box.add_child(connector)
	route_box.add_child(_build_route_location("DROP OFF", str(dropoff.get("name", "Destination")), "pin", p))

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	body.add_child(footer)
	var details := Label.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.text = "Pickup %.1f km away  ·  trip %.1f km  ·  %d min" % [float(offer.get("pickup_distance_m", 0.0)) / 1000.0, float(route.get("distance_m", 0.0)) / 1000.0, int(round(float(route.get("duration_s", 0.0)) / 60.0))]
	details.add_theme_font_size_override("font_size", DesignTokens.FONT_SMALL)
	details.add_theme_color_override("font_color", p["text_muted"])
	details.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	footer.add_child(details)
	var accept := AppButton.new()
	accept.variant = "menu_primary"
	accept.size_preset = "menu"
	accept.text = "Accept ride"
	accept.icon_name = "check"
	accept.pressed.connect(func() -> void: _accept_ride_offer(offer))
	footer.add_child(accept)
	return card


func _build_route_location(caption: String, place_name: String, icon_name: String, palette: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 9)
	var icon := TextureRect.new()
	icon.texture = DesignTokens.icon(icon_name)
	icon.custom_minimum_size = Vector2(16, 16)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.modulate = palette["accent_text"]
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var labels := VBoxContainer.new()
	labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	labels.add_theme_constant_override("separation", 0)
	row.add_child(labels)
	var cap := Label.new()
	cap.text = caption
	cap.add_theme_font_size_override("font_size", 10)
	cap.add_theme_font_override("font", DesignTokens.font("semibold"))
	cap.add_theme_color_override("font_color", palette["text_subtle"])
	labels.add_child(cap)
	var place := Label.new()
	place.text = place_name
	place.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	place.add_theme_font_override("font", DesignTokens.font("medium"))
	place.add_theme_font_size_override("font_size", DesignTokens.FONT_SMALL)
	labels.add_child(place)
	return row


func _build_active_ride_card() -> Control:
	var p := DesignTokens.palette(UIManager.dark())
	var booking := BookingManager.active_booking
	var card := AppCard.new()
	card.padding = 18
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	card.add_child(body)
	var title := Label.new()
	title.text = "Passenger ride in progress"
	title.add_theme_font_override("font", DesignTokens.font("bold"))
	title.add_theme_font_size_override("font_size", DesignTokens.FONT_SUBTITLE)
	body.add_child(title)
	var passenger := Label.new()
	passenger.text = "%s  ·  %s" % [BookingManager.passenger_display_name(), BookingManager.status_label()]
	passenger.add_theme_font_size_override("font_size", DesignTokens.FONT_SMALL)
	passenger.add_theme_color_override("font_color", p["text_muted"])
	body.add_child(passenger)
	body.add_child(_build_route_location("PICK UP", NavigationManager.get_poi_by_id(booking.pickup_location_id).get("name", "Pickup"), "location", p))
	body.add_child(_build_route_location("DROP OFF", NavigationManager.get_poi_by_id(booking.dropoff_location_id).get("name", "Destination"), "pin", p))
	var resume := AppButton.new()
	resume.variant = "menu_primary"
	resume.size_preset = "menu"
	resume.text = "Continue driving"
	resume.icon_name = "car"
	resume.pressed.connect(_resume_active_ride)
	body.add_child(resume)
	return card


func _accept_ride_offer(offer: Dictionary) -> void:
	if BookingManager.has_active_booking():
		UIManager.show_toast("Finish your current passenger ride first.", "warning")
		return
	var pickup: Dictionary = offer.get("pickup", {})
	var dropoff: Dictionary = offer.get("dropoff", {})
	var passenger: PassengerData = offer.get("passenger")
	if pickup.is_empty() or dropoff.is_empty():
		return
	var request := {"pickup": pickup, "dropoff": dropoff}
	if passenger != null:
		request["passenger_id"] = String(passenger.id)
	GameManager.start_career(_selected_district_id, request)


func _resume_active_ride() -> void:
	var district_id := _selected_district_id
	if BookingManager.has_active_booking():
		district_id = String(BookingManager.active_booking.district)
	GameManager.start_career(district_id)


func _on_start_pressed() -> void:
	if _start_btn != null:
		_start_btn.disabled = true
	GameManager.start_career(_selected_district_id)


# ---------------------------------------------------------------------------
# Data refresh
# ---------------------------------------------------------------------------

func _format_int(value: int) -> String:
	var digits := str(value)
	var out := ""
	while digits.length() > 3:
		out = "," + digits.substr(digits.length() - 3) + out
		digits = digits.substr(0, digits.length() - 3)
	return digits + out


func _refresh_profile() -> void:
	if not is_instance_valid(_name_label):
		return
	var summary := PlayerManager.summary()
	_name_label.text = str(summary["name"])
	_level_label.text = "Level %d · %s" % [int(summary["level"]), str(summary["title"])]
	_rating_label.text = "%.1f" % float(summary["rating"])
	_wallet_value.text = str(summary["balance_text"])
	_distance_value.text = "%.1f km" % (PlayerManager.total_distance_m() / 1000.0)
	_rides_value.text = str(int(summary["completed_rides"]))
	_xp_label.text = "%d / %d XP" % [int(summary["xp_into"]), int(summary["xp_next"])]
	_xp_bar.value = ProgressionManager.progress_ratio() * 100.0

	var loading := GameManager.state == GameManager.State.LOADING
	if _start_btn != null:
		var resume := BookingManager.has_active_booking()
		_start_btn.text = "Resume Ride" if resume else "Start Driving"
		_start_btn.disabled = loading

	if _status != null:
		if BookingManager.has_active_booking():
			_status.set_status("Ride in progress — %s" % BookingManager.status_label(), "warn")
		elif _district_is_available(_selected_district_id):
			var meta: Dictionary = MapManager.district_index[_selected_district_id]
			_status.set_status("%s ready · %s places · %s buildings" % [_district_display_name(_selected_district_id), _format_int(int(meta.get("poi_count", 0))), _format_int(int(meta.get("building_count", 0)))], "ok")
		else:
			_status.set_status("Map data unavailable", "error")


func _on_booking_changed() -> void:
	_refresh_profile()
	if _active_tab == "explore":
		_refresh_ride_requests()


func _on_game_state_changed(new_state: int) -> void:
	if _start_btn != null:
		_start_btn.disabled = new_state == GameManager.State.LOADING


func _on_setting_changed(_key: String, _value: Variant) -> void:
	pass


func _on_theme_changed(_new_theme: Theme) -> void:
	if not is_inside_tree():
		return
	_build_all()


# ---------------------------------------------------------------------------
# Tabs & modals
# ---------------------------------------------------------------------------

func _show_tab(id: String, rebuild_lists: bool = true) -> void:
	_active_tab = id
	if _home_page != null:
		_home_page.visible = id == "home"
	if _explore_page != null:
		_explore_page.visible = id == "explore"
	if _nav != null:
		_nav.set_active(id)
	if id == "explore" and rebuild_lists:
		_refresh_ride_requests()


func _open_settings() -> void:
	var card := AppCard.new()
	card.elevated = true
	card.padding = 24
	var panel := SettingsPanel.new()
	card.add_child(panel)
	UIManager.open_modal(card)
	panel.close_requested.connect(func() -> void: UIManager.close_modal(false))


func _open_garage() -> void:
	var p := DesignTokens.palette(UIManager.dark())
	var card := AppCard.new()
	card.elevated = true
	card.padding = 22
	card.custom_minimum_size.x = 470
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)

	var header := HBoxContainer.new()
	v.add_child(header)
	var title := Label.new()
	title.text = "Your vehicle"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_override("font", DesignTokens.font("bold"))
	title.add_theme_font_size_override("font_size", DesignTokens.FONT_TITLE)
	header.add_child(title)
	var close_btn := AppButton.new()
	close_btn.variant = "ghost"
	close_btn.size_preset = "sm"
	close_btn.icon_name = "close"
	close_btn.pressed.connect(func() -> void: UIManager.close_modal(false))
	header.add_child(close_btn)

	var panel := VehiclePanel.new()
	panel.setup(VehicleManager.active_vehicle())
	v.add_child(panel)

	var owned := VehicleManager.owned_ids()
	if owned.size() > 1:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		v.add_child(row)
		for vid in owned:
			var data := VehicleManager.get_vehicle(vid)
			if data == null:
				continue
			var btn := AppButton.new()
			btn.variant = "secondary"
			btn.size_preset = "sm"
			btn.text = data.display_name
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn.pressed.connect(func() -> void: VehicleManager.set_active_vehicle(vid))
			row.add_child(btn)

	var hint := Label.new()
	hint.text = "Wear, fuel and upgrades are shared across every career. Visit repairs and the dealership from the Garage in a later phase."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", DesignTokens.FONT_SMALL)
	hint.add_theme_color_override("font_color", p["text_muted"])
	v.add_child(hint)
	UIManager.open_modal(card)
