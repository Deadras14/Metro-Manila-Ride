class_name VehiclePanel
extends PanelContainer
## Vehicle information card: identity, live condition/fuel and key stats.

var _vehicle: VehicleData
var _name_label: Label
var _category_label: Label
var _status: AppStatusChip
var _condition_bar: ProgressBar
var _condition_label: Label
var _fuel_bar: ProgressBar
var _fuel_label: Label
var _stats_row: HBoxContainer
var _built := false


func _ready() -> void:
	if not UIManager.theme_changed.is_connected(_on_theme_changed):
		UIManager.theme_changed.connect(_on_theme_changed)
	if not _built:
		_build()
	_apply_style()
	refresh()


func setup(vehicle: VehicleData) -> void:
	_vehicle = vehicle
	if not _built:
		_build()
	refresh()


func _build() -> void:
	_built = true
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	add_child(vbox)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	vbox.add_child(header)

	var icon_tile := PanelContainer.new()
	icon_tile.custom_minimum_size = Vector2(44, 44)
	icon_tile.name = "IconTile"
	header.add_child(icon_tile)
	var icon_rect := TextureRect.new()
	icon_rect.name = "Icon"
	icon_rect.texture = DesignTokens.icon("car")
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.custom_minimum_size = Vector2(22, 22)
	icon_tile.add_child(icon_rect)

	var name_col := VBoxContainer.new()
	name_col.add_theme_constant_override("separation", 1)
	name_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(name_col)
	_name_label = Label.new()
	_name_label.add_theme_font_override("font", DesignTokens.font("semibold"))
	_name_label.add_theme_font_size_override("font_size", DesignTokens.FONT_SUBTITLE)
	name_col.add_child(_name_label)
	_category_label = Label.new()
	_category_label.add_theme_font_size_override("font_size", DesignTokens.FONT_CAPTION)
	name_col.add_child(_category_label)

	_status = AppStatusChip.new()
	header.add_child(_status)

	_stats_row = HBoxContainer.new()
	_stats_row.add_theme_constant_override("separation", 8)
	vbox.add_child(_stats_row)

	var bars := VBoxContainer.new()
	bars.add_theme_constant_override("separation", 6)
	vbox.add_child(bars)

	_condition_label = Label.new()
	_condition_label.add_theme_font_size_override("font_size", DesignTokens.FONT_CAPTION)
	bars.add_child(_condition_label)
	_condition_bar = ProgressBar.new()
	_condition_bar.show_percentage = false
	_condition_bar.custom_minimum_size.y = 8
	_condition_bar.max_value = 100.0
	bars.add_child(_condition_bar)

	_fuel_label = Label.new()
	_fuel_label.add_theme_font_size_override("font_size", DesignTokens.FONT_CAPTION)
	bars.add_child(_fuel_label)
	_fuel_bar = ProgressBar.new()
	_fuel_bar.show_percentage = false
	_fuel_bar.custom_minimum_size.y = 8
	bars.add_child(_fuel_bar)

	if not MaintenanceManager.condition_changed.is_connected(_on_condition_changed):
		MaintenanceManager.condition_changed.connect(_on_condition_changed)
	if not VehicleManager.active_vehicle_changed.is_connected(_on_active_changed):
		VehicleManager.active_vehicle_changed.connect(_on_active_changed)


func _stat_block(label_text: String, value_text: String) -> Control:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 1)
	var value := Label.new()
	value.text = value_text
	value.add_theme_font_override("font", DesignTokens.font("semibold"))
	value.add_theme_font_size_override("font_size", DesignTokens.FONT_BODY)
	box.add_child(value)
	var cap := Label.new()
	cap.text = label_text
	cap.add_theme_font_size_override("font_size", DesignTokens.FONT_CAPTION)
	box.add_child(cap)
	return box


func refresh() -> void:
	if not _built:
		return
	if _vehicle == null:
		_vehicle = VehicleManager.active_vehicle()
	if _vehicle == null:
		_name_label.text = "No vehicle"
		_category_label.text = ""
		return
	var dark := UIManager.dark()
	var p := DesignTokens.palette(dark)
	_name_label.text = _vehicle.display_name
	_category_label.text = "%s  ·  %s" % [_vehicle.category.capitalize(), _vehicle.brand_line if not _vehicle.brand_line.is_empty() else "Metro fleet"]
	_name_label.add_theme_color_override("font_color", p["text"])
	_category_label.add_theme_color_override("font_color", p["text_muted"])

	var vid := String(_vehicle.id)
	var cond := MaintenanceManager.get_condition(vid)
	_condition_bar.value = cond
	_condition_label.text = "Condition  %d%%" % int(round(cond))
	_condition_label.add_theme_color_override("font_color", p["text_muted"])
	var fuel := MaintenanceManager.get_fuel(vid)
	var capacity := maxf(_vehicle.fuel_capacity_l, 1.0)
	_fuel_bar.max_value = capacity
	_fuel_bar.value = fuel
	_fuel_label.text = "Fuel  %d / %d L" % [int(round(fuel)), int(round(capacity))]
	_fuel_label.add_theme_color_override("font_color", p["text_muted"])

	if MaintenanceManager.is_breakdown_risk(vid):
		_status.set_status("Needs repair", "error")
	elif MaintenanceManager.needs_repair(vid):
		_status.set_status("Worn", "warn")
	else:
		_status.set_status("Road ready", "ok")

	for c in _stats_row.get_children():
		c.queue_free()
	_stats_row.add_child(_stat_block("Seats", str(_vehicle.seats)))
	_stats_row.add_child(_stat_block("Trunk", "%d kg" % int(round(VehicleManager.effective_stat(vid, "trunk_capacity_kg")))))
	_stats_row.add_child(_stat_block("Top speed", "%d kph" % int(round(VehicleManager.effective_stat(vid, "top_speed_kph")))))
	var cond_fill_color: Color = p["success"]
	if cond < 30.0:
		cond_fill_color = p["danger"]
	elif cond < 60.0:
		cond_fill_color = p["warning"]
	_condition_bar.add_theme_stylebox_override("background", UiThemeBuilder.box(p["track"], 4))
	_condition_bar.add_theme_stylebox_override("fill", UiThemeBuilder.box(cond_fill_color, 4))
	_fuel_bar.add_theme_stylebox_override("background", UiThemeBuilder.box(p["track"], 4))
	_fuel_bar.add_theme_stylebox_override("fill", UiThemeBuilder.box(p["accent"], 4))


func _apply_style() -> void:
	if not is_inside_tree():
		return
	var p := DesignTokens.palette(UIManager.dark())
	var sb := UiThemeBuilder.rounded_box(p["surface_alt"], DesignTokens.RADIUS_MD, p["border"], 1, 16, 14)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	add_theme_stylebox_override("panel", sb)
	var tile := get_node_or_null("VBoxContainer/IconTile") as PanelContainer
	if tile == null:
		for c in get_children():
			if c is VBoxContainer:
				tile = c.get_node_or_null("IconTile") as PanelContainer
	if tile != null:
		tile.add_theme_stylebox_override("panel", UiThemeBuilder.rounded_box(p["accent_soft"], DesignTokens.RADIUS_SM))
		var icon_rect := tile.get_node_or_null("Icon") as TextureRect
		if icon_rect != null:
			icon_rect.modulate = p["accent_text"]


func _on_condition_changed(_vehicle_id: String, _condition: float) -> void:
	refresh()


func _on_active_changed(vehicle: VehicleData) -> void:
	_vehicle = vehicle
	refresh()


func _on_theme_changed(_theme: Theme) -> void:
	_apply_style()
	refresh()
