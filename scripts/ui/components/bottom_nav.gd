class_name BottomNav
extends PanelContainer
## Pill-style bottom navigation bar used by the main menu shell.

signal tab_selected(id: String)

var _items: Array[Dictionary] = []
var _buttons: Dictionary = {}
var _row: HBoxContainer
var _active_id: String = ""


func _ready() -> void:
	custom_minimum_size.y = 68
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 6)
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(_row)
	for item in _items:
		_create_button(item)
	if not UIManager.theme_changed.is_connected(_on_theme_changed):
		UIManager.theme_changed.connect(_on_theme_changed)
	_apply_panel_style()
	_refresh_styles()


func add_item(id: String, label: String, icon_name: String) -> void:
	_items.append({"id": id, "label": label, "icon": icon_name})
	if _row != null:
		_create_button(_items[_items.size() - 1])


func _create_button(item: Dictionary) -> void:
	var btn := AppButton.new()
	btn.variant = "ghost"
	btn.size_preset = "md"
	btn.icon_name = str(item["icon"])
	btn.text = str(item["label"])
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.toggle_mode = true
	btn.toggled.connect(func(pressed: bool) -> void:
		if pressed:
			set_active(str(item["id"]))
			tab_selected.emit(str(item["id"])))
	_row.add_child(btn)
	_buttons[str(item["id"])] = btn


func set_active(id: String) -> void:
	_active_id = id
	for key in _buttons.keys():
		var btn: AppButton = _buttons[key]
		btn.set_pressed_no_signal(key == id)
	_refresh_styles()


func active_id() -> String:
	return _active_id


func _refresh_styles() -> void:
	var p := DesignTokens.palette(UIManager.dark())
	for key in _buttons.keys():
		var btn: AppButton = _buttons[key]
		var active: bool = key == _active_id
		if active:
			btn.add_theme_color_override("font_color", p["accent_text"])
			btn.add_theme_color_override("font_hover_color", p["accent_text"])
			btn.add_theme_color_override("font_pressed_color", p["accent_text"])
			btn.add_theme_color_override("font_focus_color", p["accent_text"])
			btn.add_theme_color_override("icon_normal_color", p["accent_text"])
			btn.add_theme_color_override("icon_hover_color", p["accent_text"])
			btn.add_theme_color_override("icon_pressed_color", p["accent_text"])
			var sb := UiThemeBuilder.rounded_box(p["accent_soft"], DesignTokens.RADIUS_MD)
			btn.add_theme_stylebox_override("normal", sb)
			btn.add_theme_stylebox_override("hover", UiThemeBuilder.rounded_box(p["accent_soft"].lightened(0.045), DesignTokens.RADIUS_MD))
			btn.add_theme_stylebox_override("pressed", sb)
			btn.add_theme_stylebox_override("focus", UiThemeBuilder.rounded_box(p["accent_soft"], DesignTokens.RADIUS_MD, p["accent"], 1))
		else:
			btn.add_theme_color_override("font_color", p["text_muted"])
			btn.add_theme_color_override("font_hover_color", p["text"])
			btn.add_theme_color_override("font_pressed_color", p["text"])
			btn.add_theme_color_override("font_focus_color", p["text"])
			btn.add_theme_color_override("icon_normal_color", p["text_muted"])
			btn.add_theme_color_override("icon_hover_color", p["accent_text"])
			btn.add_theme_color_override("icon_pressed_color", p["text"])
			btn.add_theme_stylebox_override("normal", UiThemeBuilder.rounded_box(Color.TRANSPARENT, 12))
			btn.add_theme_stylebox_override("hover", UiThemeBuilder.rounded_box(p["surface_alt"], 12))
			btn.add_theme_stylebox_override("pressed", UiThemeBuilder.rounded_box(p["accent_soft"], 12))
			btn.add_theme_stylebox_override("focus", UiThemeBuilder.rounded_box(Color.TRANSPARENT, 12, p["accent"], 1))


func _apply_panel_style() -> void:
	var p := DesignTokens.palette(UIManager.dark())
	var sb := UiThemeBuilder.rounded_box(p["surface"], DesignTokens.RADIUS_PILL, p["border"], 1, 10, 8, p["shadow"], 18, Vector2(0, 8))
	add_theme_stylebox_override("panel", sb)


func _on_theme_changed(_theme: Theme) -> void:
	_apply_panel_style()
	_refresh_styles()
