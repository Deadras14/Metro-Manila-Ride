class_name SearchField
extends LineEdit
## Rounded search input with a leading search glyph drawn in the palette's
## muted text colour and a themed clear button.

var _icon_size := 18.0
var _icon_left := 14.0
var _icon_tex: Texture2D
var _icon_color: Color = Color("#A6B4CB")


func _ready() -> void:
	placeholder_text = "Search places, streets, landmarks"
	clear_button_enabled = true
	caret_blink = true
	custom_minimum_size.y = 46
	_icon_tex = DesignTokens.icon("search")
	if not UIManager.theme_changed.is_connected(_on_theme_changed):
		UIManager.theme_changed.connect(_on_theme_changed)
	_apply_colors()


func _on_theme_changed(_theme: Theme) -> void:
	_apply_colors()
	queue_redraw()


func _apply_colors() -> void:
	if not is_inside_tree():
		return
	var p := DesignTokens.palette(UIManager.dark())
	add_theme_color_override("font_color", p["text"])
	add_theme_color_override("font_placeholder_color", p["text_subtle"])
	add_theme_color_override("caret_color", p["accent"])
	add_theme_color_override("selection_color", p["accent_soft"])
	add_theme_color_override("clear_button_color", p["text_muted"])
	add_theme_color_override("clear_button_color_pressed", p["text"])
	_icon_color = p["text_subtle"]
	# Custom stylebox reserves room for the leading icon.
	var normal := UiThemeBuilder.rounded_box(p["input_bg"], DesignTokens.RADIUS_MD, p["border"], 1, 0, 0)
	normal.content_margin_left = 42.0
	normal.content_margin_right = 14.0
	normal.content_margin_top = 11.0
	normal.content_margin_bottom = 11.0
	var focus := normal.duplicate() as StyleBoxFlat
	focus.border_color = p["accent"]
	focus.border_width_left = 2
	focus.border_width_right = 2
	focus.border_width_top = 2
	focus.border_width_bottom = 2
	add_theme_stylebox_override("normal", normal)
	add_theme_stylebox_override("focus", focus)
	add_theme_font_override("font", DesignTokens.font("regular"))
	add_theme_font_size_override("font_size", DesignTokens.FONT_BODY)
	queue_redraw()


func _draw() -> void:
	if _icon_tex == null:
		return
	var y := (size.y - _icon_size) * 0.5
	var rect := Rect2(_icon_left, y, _icon_size, _icon_size)
	draw_texture_rect(_icon_tex, rect, false, _icon_color)
