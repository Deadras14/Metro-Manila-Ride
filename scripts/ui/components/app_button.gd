class_name AppButton
extends Button
## Reusable button with Metro Manila Ride variants: primary, secondary, ghost,
## danger. Automatically re-themes when the app switches light/dark mode.

@export var variant: String = "primary"
@export var size_preset: String = "md" # sm, md, lg
@export var icon_name: String = ""


func _ready() -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_ALL
	if not UIManager.theme_changed.is_connected(_on_theme_changed):
		UIManager.theme_changed.connect(_on_theme_changed)
	_apply_icon()
	apply_style()
	pressed.connect(_on_pressed)


func configure(new_variant: String, new_text: String, new_icon: String = "", new_size: String = "md") -> void:
	variant = new_variant
	text = new_text
	icon_name = new_icon
	size_preset = new_size
	if is_inside_tree():
		_apply_icon()
		apply_style()


func _on_pressed() -> void:
	if AudioManager.has_method("play_ui"):
		AudioManager.play_ui("click")


func _on_theme_changed(_theme: Theme) -> void:
	apply_style()


func _apply_icon() -> void:
	if icon_name.is_empty():
		icon = null
		return
	var tex := DesignTokens.icon(icon_name)
	if tex != null:
		icon = tex
		expand_icon = false
		add_theme_constant_override("icon_max_width", 20)
		alignment = HORIZONTAL_ALIGNMENT_CENTER


func apply_style() -> void:
	if not is_inside_tree():
		return
	var p := DesignTokens.palette(UIManager.dark())
	var st := UiThemeBuilder.button_styles(p, variant)
	add_theme_stylebox_override("normal", st["normal"])
	add_theme_stylebox_override("hover", st["hover"])
	add_theme_stylebox_override("pressed", st["pressed"])
	add_theme_stylebox_override("disabled", st["disabled"])
	add_theme_stylebox_override("focus", st["focus"])
	var font_col: Color = st["font"]
	var icon_col: Color = st["icon"]
	add_theme_color_override("font_color", font_col)
	add_theme_color_override("font_hover_color", font_col.lightened(0.08) if UIManager.dark() else font_col)
	add_theme_color_override("font_pressed_color", font_col)
	add_theme_color_override("font_focus_color", font_col)
	add_theme_color_override("font_disabled_color", p["text_subtle"])
	add_theme_color_override("icon_normal_color", icon_col)
	add_theme_color_override("icon_hover_color", icon_col)
	add_theme_color_override("icon_pressed_color", icon_col)
	add_theme_color_override("icon_focus_color", icon_col)
	add_theme_color_override("icon_disabled_color", p["text_subtle"])
	add_theme_font_override("font", DesignTokens.font("semibold"))
	var font_size := DesignTokens.FONT_BODY
	var min_height := 48.0
	var pad_h := 22.0
	match size_preset:
		"sm":
			font_size = DesignTokens.FONT_SMALL
			min_height = 40.0
			pad_h = 14.0
		"lg":
			font_size = DesignTokens.FONT_SUBTITLE
			min_height = 56.0
			pad_h = 26.0
		"menu":
			font_size = DesignTokens.FONT_BODY
			min_height = 50.0
			pad_h = 18.0
	add_theme_font_size_override("font_size", font_size)
	add_theme_constant_override("h_separation", 10)
	add_theme_constant_override("icon_max_width", 20)
	custom_minimum_size.y = min_height
	# Adjust horizontal content margins to size.
	var normal := st["normal"].duplicate() as StyleBoxFlat
	normal.content_margin_left = pad_h
	normal.content_margin_right = pad_h
	add_theme_stylebox_override("normal", normal)
	var hover := st["hover"].duplicate() as StyleBoxFlat
	hover.content_margin_left = pad_h
	hover.content_margin_right = pad_h
	add_theme_stylebox_override("hover", hover)
