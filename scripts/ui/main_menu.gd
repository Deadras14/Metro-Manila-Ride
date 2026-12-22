extends Control
## Main menu shell: hero key art, career overview, Explore search with ride
## booking, garage modal and settings. The whole layout is rebuilt when the
## theme changes so custom-painted surfaces always match the palette.

const CATEGORY_TITLES := {
	"food": "Food", "shopping": "Shopping", "health": "Health", "transport": "Transport",
	"education": "Education", "finance": "Finance", "worship": "Worship", "leisure": "Leisure",
	"culture": "Culture", "lodging": "Stay", "services": "Services", "business": "Business",
	"place": "Places", "landmark": "Landmarks",
}

var _active_tab := "home"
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

# Explore state
var _search: SearchField
var _category_flow: HFlowContainer
var _category_buttons: Dictionary = {}
var _results_list: VBoxContainer
var _results_count: Label
var _pickup: Dictionary = {}
var _dropoff: Dictionary = {}
var _pickup_label: Label
var _dropoff_label: Label
var _pickup_clear: AppButton
var _dropoff_clear: AppButton
var _fare_label: Label
var _book_btn: AppButton
var _active_category := ""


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


class DistrictMapArtwork extends Control:
	## Low contrast map texture drawn from the loaded OSM road graph. The logo
	## stays dominant while the home screen quietly shows the real city layout.
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		if NavigationManager.edges.is_empty() or size.x < 1.0 or size.y < 1.0:
			return
		var center := MapManager.district_center()
		var scale := minf(size.x / 5200.0, size.y / 1500.0)
		if scale <= 0.0:
			return
		var half_x := size.x / (2.0 * scale)
		var half_z := size.y / (2.0 * scale)
		var drawn := 0
		for edge in NavigationManager.edges:
			if drawn >= 720:
				break
			var raw: Array = edge.get("pts", [])
			if raw.size() < 2:
				continue
			var line := PackedVector2Array()
			var intersects := false
			for pair in raw:
				var world := Vector2(float(pair[0]), float(pair[1]))
				if absf(world.x - center.x) <= half_x and absf(world.y - center.y) <= half_z:
					intersects = true
				var screen := Vector2(
					size.x * 0.5 + (world.x - center.x) * scale,
					size.y * 0.5 - (world.y - center.y) * scale
				)
				line.append(screen)
			if not intersects:
				continue
			var cls := str(edge.get("cls", "residential"))
			var color := Color(0.58, 0.69, 0.86, 0.19)
			var stroke := 1.0
			if cls in ["motorway", "trunk", "primary"]:
				color = Color(0.47, 0.64, 0.94, 0.35)
				stroke = 2.0
			elif cls in ["secondary", "tertiary"]:
				color = Color(0.58, 0.71, 0.92, 0.26)
				stroke = 1.35
			draw_polyline(line, color, stroke, true)
			drawn += 1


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

	if NavigationManager.district_id != GameManager.DEFAULT_DISTRICT or not NavigationManager.has_graph():
		NavigationManager.load_district(GameManager.DEFAULT_DISTRICT)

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
	_search = null
	_category_flow = null
	_category_buttons = {}
	_results_list = null
	_results_count = null
	_pickup_label = null
	_dropoff_label = null
	_pickup_clear = null
	_dropoff_clear = null
	_fare_label = null
	_book_btn = null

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
	_nav.add_item("home", "Home", "home")
	_nav.add_item("explore", "Explore", "pin")
	_nav.tab_selected.connect(_show_tab)

	_show_tab(_active_tab, false)
	_refresh_profile()
	if _active_tab == "explore":
		_refresh_trip_ui()
		_refresh_results()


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
	responsive.custom_minimum_size.y = 400
	pad.add_child(responsive)

	responsive.add_child(_build_hero())
	responsive.add_child(_build_side_column())
	return scroll


func _build_hero() -> Control:
	var p := DesignTokens.palette(UIManager.dark())
	var cfg := Branding.config()
	var hero := PanelContainer.new()
	hero.clip_contents = true
	hero.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero.size_flags_vertical = Control.SIZE_FILL
	hero.custom_minimum_size = Vector2(0, 380)
	var sb := UiThemeBuilder.rounded_box(p["surface"], DesignTokens.RADIUS_XL, p["border"], 1, 0, 0, p["shadow"], 24, Vector2(0, 12))
	hero.add_theme_stylebox_override("panel", sb)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 0)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero.add_child(root)

	# Full original logo inside a deep-navy brand panel. KEEP_ASPECT_CENTERED
	# scales proportionally with padding — artwork is never stretched or cropped.
	var brand_panel := PanelContainer.new()
	brand_panel.name = "BrandPanel"
	brand_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brand_panel.size_flags_vertical = Control.SIZE_FILL
	brand_panel.custom_minimum_size.y = 218
	brand_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brand_panel.add_theme_stylebox_override("panel", UiThemeBuilder.box(cfg.brand_navy, 0, Color.TRANSPARENT, 0, 14, 10))
	root.add_child(brand_panel)
	var map_art := DistrictMapArtwork.new()
	map_art.name = "DistrictMapArtwork"
	brand_panel.add_child(map_art)

	var art := TextureRect.new()
	art.name = "BrandLogo"
	art.texture = Branding.logo()
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.modulate.a = 0.0
	brand_panel.add_child(art)

	# Subtle fade-in for the brand artwork.
	if is_inside_tree():
		var tween := create_tween()
		tween.tween_interval(0.06)
		tween.tween_property(art, "modulate:a", 1.0, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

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
	chip_row.add_child(_make_chip("MANILA CORE", p["surface_alt"], p["text_muted"]))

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


func _build_side_column() -> Control:
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_FILL
	side.add_theme_constant_override("separation", 12)
	side.add_child(_build_career_card())

	_start_btn = AppButton.new()
	_start_btn.variant = "primary"
	_start_btn.size_preset = "lg"
	_start_btn.icon_name = "play"
	_start_btn.text = "Start Driving"
	_start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_start_btn.pressed.connect(_on_start_pressed)
	side.add_child(_start_btn)

	var secondary_row := HBoxContainer.new()
	secondary_row.add_theme_constant_override("separation", 10)
	side.add_child(secondary_row)
	var explore_btn := AppButton.new()
	explore_btn.variant = "secondary"
	explore_btn.size_preset = "md"
	explore_btn.icon_name = "pin"
	explore_btn.text = "Explore places"
	explore_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	explore_btn.pressed.connect(func() -> void: _show_tab("explore"))
	secondary_row.add_child(explore_btn)
	var garage_btn := AppButton.new()
	garage_btn.variant = "secondary"
	garage_btn.size_preset = "md"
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
	wrap_box.custom_minimum_size.x = 940
	center.add_child(wrap_box)

	var card := AppCard.new()
	card.padding = 20
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap_box.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)

	var title := Label.new()
	title.text = "Explore Metro Manila"
	title.add_theme_font_override("font", DesignTokens.font("bold"))
	title.add_theme_font_size_override("font_size", DesignTokens.FONT_TITLE)
	v.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "Search real places from OpenStreetMap across Manila Core, choose a pickup and destination, then book a passenger ride."
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.add_theme_font_size_override("font_size", DesignTokens.FONT_SMALL)
	subtitle.add_theme_color_override("font_color", p["text_muted"])
	v.add_child(subtitle)

	_search = SearchField.new()
	_search.text_changed.connect(func(_text: String) -> void: _refresh_results())
	v.add_child(_search)

	_category_flow = HFlowContainer.new()
	_category_flow.add_theme_constant_override("h_separation", 6)
	_category_flow.add_theme_constant_override("v_separation", 6)
	v.add_child(_category_flow)
	_rebuild_category_chips()

	var trip_row := HBoxContainer.new()
	trip_row.add_theme_constant_override("separation", 10)
	v.add_child(trip_row)
	var pickup_box := _make_trip_box("PICKUP", true)
	trip_row.add_child(pickup_box["panel"])
	var arrow := Label.new()
	arrow.text = "→"
	arrow.add_theme_color_override("font_color", p["text_subtle"])
	arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	trip_row.add_child(arrow)
	var dropoff_box := _make_trip_box("DESTINATION", false)
	trip_row.add_child(dropoff_box["panel"])

	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 12)
	v.add_child(action_row)
	_fare_label = Label.new()
	_fare_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fare_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_fare_label.add_theme_font_size_override("font_size", DesignTokens.FONT_SMALL)
	_fare_label.add_theme_color_override("font_color", p["text_muted"])
	action_row.add_child(_fare_label)
	_book_btn = AppButton.new()
	_book_btn.variant = "primary"
	_book_btn.size_preset = "md"
	_book_btn.text = "Book ride"
	_book_btn.icon_name = "route"
	_book_btn.disabled = true
	_book_btn.pressed.connect(_on_book_pressed)
	action_row.add_child(_book_btn)

	v.add_child(HSeparator.new())

	var results_header := HBoxContainer.new()
	v.add_child(results_header)
	var results_title := Label.new()
	results_title.text = "Places"
	results_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	results_title.add_theme_font_override("font", DesignTokens.font("semibold"))
	results_title.add_theme_font_size_override("font_size", DesignTokens.FONT_BODY)
	results_header.add_child(results_title)
	_results_count = Label.new()
	_results_count.add_theme_font_size_override("font_size", DesignTokens.FONT_CAPTION)
	_results_count.add_theme_color_override("font_color", p["text_muted"])
	results_header.add_child(_results_count)

	var results_scroll := ScrollContainer.new()
	results_scroll.custom_minimum_size.y = 250
	results_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	results_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	results_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	v.add_child(results_scroll)
	_results_list = VBoxContainer.new()
	_results_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_results_list.add_theme_constant_override("separation", 6)
	results_scroll.add_child(_results_list)
	return scroll


func _rebuild_category_chips() -> void:
	if _category_flow == null:
		return
	for c in _category_flow.get_children():
		_category_flow.remove_child(c)
		c.queue_free()
	_category_buttons.clear()
	var entries: Array = [["", "All"]]
	for cat in NavigationManager.poi_categories(GameManager.DEFAULT_DISTRICT):
		entries.append([cat, str(CATEGORY_TITLES.get(cat, cat.capitalize()))])
	for entry in entries:
		var id: String = entry[0]
		var btn := AppButton.new()
		btn.variant = "primary" if id == _active_category else "secondary"
		btn.size_preset = "sm"
		btn.text = entry[1]
		btn.pressed.connect(func() -> void: _set_category(id))
		_category_flow.add_child(btn)
		_category_buttons[id] = btn


func _set_category(id: String) -> void:
	_active_category = id
	for key in _category_buttons.keys():
		var btn: AppButton = _category_buttons[key]
		btn.variant = "primary" if key == id else "secondary"
		btn.apply_style()
	_refresh_results()


func _make_trip_box(caption: String, is_pickup: bool) -> Dictionary:
	var p := DesignTokens.palette(UIManager.dark())
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := UiThemeBuilder.rounded_box(p["surface_alt"], DesignTokens.RADIUS_MD, p["border"], 1, 12, 9)
	panel.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	panel.add_child(h)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 1)
	h.add_child(v)
	var cap := Label.new()
	cap.text = caption
	cap.add_theme_font_override("font", DesignTokens.font("semibold"))
	cap.add_theme_font_size_override("font_size", 10)
	cap.add_theme_color_override("font_color", p["accent_text"])
	v.add_child(cap)
	var value := Label.new()
	value.add_theme_font_override("font", DesignTokens.font("medium"))
	value.add_theme_font_size_override("font_size", DesignTokens.FONT_SMALL)
	value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(value)
	var clear := AppButton.new()
	clear.variant = "ghost"
	clear.size_preset = "sm"
	clear.icon_name = "close"
	clear.visible = false
	clear.tooltip_text = "Clear"
	clear.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if is_pickup:
		clear.pressed.connect(func() -> void: _clear_slot("pickup"))
	else:
		clear.pressed.connect(func() -> void: _clear_slot("dropoff"))
	h.add_child(clear)
	if is_pickup:
		_pickup_label = value
		_pickup_clear = clear
	else:
		_dropoff_label = value
		_dropoff_clear = clear
	return {"panel": panel, "value": value, "clear": clear}


func _clear_slot(slot: String) -> void:
	if slot == "pickup":
		_pickup = {}
	else:
		_dropoff = {}
	_refresh_trip_ui()
	_refresh_results()


func _slot_action_text() -> String:
	if _pickup.is_empty():
		return "Set pickup"
	if _dropoff.is_empty():
		return "Set destination"
	return "New destination"


func _choose_poi(poi: Dictionary) -> void:
	var poi_id := str(poi.get("id", ""))
	if _pickup.is_empty():
		_pickup = poi
	elif _dropoff.is_empty():
		if not _pickup.is_empty() and poi_id == str(_pickup.get("id", "")):
			UIManager.show_toast("Pickup and destination must be different places.", "warning")
			return
		_dropoff = poi
	else:
		if not _pickup.is_empty() and poi_id == str(_pickup.get("id", "")):
			UIManager.show_toast("Pickup and destination must be different places.", "warning")
			return
		_dropoff = poi
	_refresh_trip_ui()
	_refresh_results()


func _refresh_trip_ui() -> void:
	if _pickup_label == null or not is_instance_valid(_pickup_label):
		return
	var p := DesignTokens.palette(UIManager.dark())
	var pickup_name := str(_pickup.get("name", ""))
	var dropoff_name := str(_dropoff.get("name", ""))
	_pickup_label.text = pickup_name if not pickup_name.is_empty() else "Choose a place below"
	_pickup_label.add_theme_color_override("font_color", p["text"] if not pickup_name.is_empty() else p["text_subtle"])
	_dropoff_label.text = dropoff_name if not dropoff_name.is_empty() else "Choose a place below"
	_dropoff_label.add_theme_color_override("font_color", p["text"] if not dropoff_name.is_empty() else p["text_subtle"])
	_pickup_clear.visible = not pickup_name.is_empty()
	_dropoff_clear.visible = not dropoff_name.is_empty()

	var can_book := false
	if _pickup.is_empty() or _dropoff.is_empty():
		_fare_label.text = "Select a pickup and destination to see the live fare estimate."
		_fare_label.add_theme_color_override("font_color", p["text_muted"])
		_book_btn.disabled = true
	else:
		var est := BookingManager.estimate_route(_pickup, _dropoff)
		if bool(est.get("found", false)):
			var quote: Dictionary = est["quote"]
			var route: Dictionary = est["route"]
			var minutes := maxf(float(route.get("duration_s", 0.0)) / 60.0, 1.0)
			var km := float(route.get("distance_m", 0.0)) / 1000.0
			_fare_label.text = "Est. fare %s · %.1f km · about %d min" % [EconomyManager.format_money(int(quote.get("total", 0))), km, int(round(minutes))]
			_fare_label.add_theme_color_override("font_color", p["text"])
			can_book = true
		else:
			_fare_label.text = "No drivable route found between these places."
			_fare_label.add_theme_color_override("font_color", p["warning"])
	_book_btn.disabled = not can_book or GameManager.state == GameManager.State.LOADING


func _refresh_results() -> void:
	if _results_list == null or not is_instance_valid(_results_list):
		return
	for c in _results_list.get_children():
		_results_list.remove_child(c)
		c.queue_free()
	if _search == null:
		return
	var query := _search.text.strip_edges()
	var results := NavigationManager.search_pois(query, _active_category, 24, GameManager.DEFAULT_DISTRICT)
	var total := NavigationManager.poi_count(GameManager.DEFAULT_DISTRICT)
	if _results_count != null:
		if results.is_empty():
			_results_count.text = "No places match this search"
		else:
			_results_count.text = "Showing %d of %s places" % [results.size(), _format_int(total)]
	if results.is_empty():
		var p := DesignTokens.palette(UIManager.dark())
		var empty := Label.new()
		empty.text = "Try a different keyword or category."
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.add_theme_font_size_override("font_size", DesignTokens.FONT_SMALL)
		empty.add_theme_color_override("font_color", p["text_muted"])
		_results_list.add_child(empty)
		return
	for poi in results:
		_results_list.add_child(_build_result_row(poi))


func _build_result_row(poi: Dictionary) -> Control:
	var p := DesignTokens.palette(UIManager.dark())
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiThemeBuilder.rounded_box(p["surface_alt"], DesignTokens.RADIUS_MD, p["border"], 1, 12, 8))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	panel.add_child(h)

	var marker := MapMarker.new()
	marker.configure(str(poi.get("category", "place")))
	marker.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(marker)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 0)
	h.add_child(col)
	var name_lbl := Label.new()
	name_lbl.text = str(poi.get("name", "Unnamed place"))
	name_lbl.add_theme_font_override("font", DesignTokens.font("semibold"))
	name_lbl.add_theme_font_size_override("font_size", DesignTokens.FONT_BODY)
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(name_lbl)
	var category := str(poi.get("category", "place"))
	var street := str(poi.get("street", ""))
	var sub_text := str(CATEGORY_TITLES.get(category, DesignTokens.category_label(category)))
	if not street.is_empty():
		sub_text += " · " + street
	var sub_lbl := Label.new()
	sub_lbl.text = sub_text
	sub_lbl.add_theme_font_size_override("font_size", DesignTokens.FONT_CAPTION)
	sub_lbl.add_theme_color_override("font_color", p["text_muted"])
	sub_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sub_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(sub_lbl)

	var btn := AppButton.new()
	btn.variant = "secondary"
	btn.size_preset = "sm"
	btn.text = _slot_action_text()
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.pressed.connect(func() -> void: _choose_poi(poi))
	h.add_child(btn)
	return panel


func _on_book_pressed() -> void:
	if _pickup.is_empty() or _dropoff.is_empty():
		return
	if _book_btn != null:
		_book_btn.disabled = true
	GameManager.start_career(GameManager.DEFAULT_DISTRICT, {"pickup": _pickup, "dropoff": _dropoff})


func _on_start_pressed() -> void:
	if _start_btn != null:
		_start_btn.disabled = true
	GameManager.start_career(GameManager.DEFAULT_DISTRICT)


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
		_start_btn.icon_name = "route" if resume else "play"
		_start_btn._apply_icon()
		_start_btn.disabled = loading
	if _book_btn != null:
		_refresh_trip_ui()

	if _status != null:
		if BookingManager.has_active_booking():
			_status.set_status("Ride in progress — %s" % BookingManager.status_label(), "warn")
		elif MapManager.district_index.has(GameManager.DEFAULT_DISTRICT) and bool(MapManager.district_index[GameManager.DEFAULT_DISTRICT].get("available", false)):
			var meta: Dictionary = MapManager.district_index[GameManager.DEFAULT_DISTRICT]
			_status.set_status("Manila Core ready · %s places · %s buildings" % [_format_int(int(meta.get("poi_count", 0))), _format_int(int(meta.get("building_count", 0)))], "ok")
		else:
			_status.set_status("Map data unavailable", "error")


func _on_booking_changed() -> void:
	_refresh_profile()


func _on_game_state_changed(new_state: int) -> void:
	if _start_btn != null:
		_start_btn.disabled = new_state == GameManager.State.LOADING
	if _book_btn != null:
		_book_btn.disabled = new_state == GameManager.State.LOADING or _pickup.is_empty() or _dropoff.is_empty()
		if _book_btn.disabled and new_state == GameManager.State.LOADING:
			return
		_refresh_trip_ui()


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
		_refresh_trip_ui()
		_refresh_results()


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
