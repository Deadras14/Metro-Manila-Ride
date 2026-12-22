class_name LoadingScreen
extends Control
## Full-screen premium loading overlay with brand mark, animated indicator and
## determinate progress bar. Used while preparing the map and navigation data.

signal dismissed

var _status_label: Label
var _title_label: Label
var _subtitle_label: Label
var _percent_label: Label
var _progress: ProgressBar
var _spinner
var _card: Control


class Spinner extends Control:
	var color: Color = Color("#3B82F6")
	var _angle: float = 0.0

	func _ready() -> void:
		custom_minimum_size = Vector2(44, 44)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_process(true)

	func _process(delta: float) -> void:
		_angle = fmod(_angle + delta * 4.2, TAU)
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var radius := minf(size.x, size.y) * 0.5 - 4.0
		draw_arc(c, radius, 0.0, TAU, 40, Color(color.r, color.g, color.b, 0.18), 4.0, true)
		draw_arc(c, radius, _angle, _angle + PI * 0.62, 24, color, 4.0, true)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()
	if not UIManager.theme_changed.is_connected(_on_theme_changed):
		UIManager.theme_changed.connect(_on_theme_changed)
	_apply_style()


func _build() -> void:
	var bg := ColorRect.new()
	bg.name = "Background"
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(430, 0)
	center.add_child(card)
	_card = card

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(vbox)

	# Complete original logo, proportional contain fit (never stretched/cropped).
	var logo_full := TextureRect.new()
	logo_full.name = "BrandLogo"
	logo_full.texture = Branding.logo()
	logo_full.custom_minimum_size = Vector2(230, 153)
	logo_full.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo_full.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo_full.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	logo_full.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(logo_full)

	var brand_row := HBoxContainer.new()
	brand_row.alignment = BoxContainer.ALIGNMENT_CENTER
	brand_row.add_theme_constant_override("separation", 12)
	vbox.add_child(brand_row)

	var logo := TextureRect.new()
	logo.texture = Branding.app_icon_small()
	logo.custom_minimum_size = Vector2(32, 32)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	brand_row.add_child(logo)

	var brand := Label.new()
	brand.text = Branding.game_title()
	brand.add_theme_font_override("font", DesignTokens.font("bold"))
	brand.add_theme_font_size_override("font_size", 19)
	brand_row.add_child(brand)

	_title_label = Label.new()
	_title_label.text = "Loading"
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_override("font", DesignTokens.font("semibold"))
	_title_label.add_theme_font_size_override("font_size", DesignTokens.FONT_TITLE)
	vbox.add_child(_title_label)

	_subtitle_label = Label.new()
	_subtitle_label.text = ""
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle_label.add_theme_font_size_override("font_size", DesignTokens.FONT_SMALL)
	vbox.add_child(_subtitle_label)

	var spinner_row := CenterContainer.new()
	vbox.add_child(spinner_row)
	var spinner := Spinner.new()
	spinner.name = "Spinner"
	spinner_row.add_child(spinner)
	_spinner = spinner

	_progress = ProgressBar.new()
	_progress.show_percentage = false
	_progress.custom_minimum_size = Vector2(0, 10)
	_progress.min_value = 0.0
	_progress.max_value = 100.0
	_progress.value = 0.0
	_progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_child(_progress)

	_status_label = Label.new()
	_status_label.text = "Preparing map data"
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.add_theme_font_size_override("font_size", DesignTokens.FONT_SMALL)
	vbox.add_child(_status_label)

	_percent_label = Label.new()
	_percent_label.text = "0%"
	_percent_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_percent_label.add_theme_font_override("font", DesignTokens.font("semibold"))
	_percent_label.add_theme_font_size_override("font_size", DesignTokens.FONT_CAPTION)
	vbox.add_child(_percent_label)


func show_loading(title: String, subtitle: String = "") -> void:
	_title_label.text = title
	_subtitle_label.text = subtitle
	_subtitle_label.visible = not subtitle.is_empty()
	set_status("Preparing map data", 0.0)
	modulate.a = 0.0
	visible = true
	var t := create_tween()
	t.tween_property(self, "modulate:a", 1.0, 0.25)
	_spinner.visible = true


func set_status(text: String, progress: float = -1.0) -> void:
	if _status_label == null:
		return
	_status_label.text = text
	if progress < 0.0:
		_progress.visible = false
		_percent_label.visible = false
		_spinner.visible = true
	else:
		_spinner.visible = false
		_progress.visible = true
		_percent_label.visible = true
		_progress.value = clampf(progress * 100.0, 0.0, 100.0)
		_percent_label.text = "%d%%" % int(round(progress * 100.0))


func hide_loading() -> void:
	if not visible:
		queue_free()
		return
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.25)
	t.tween_callback(func() -> void:
		dismissed.emit()
		queue_free())


func _on_theme_changed(_theme: Theme) -> void:
	_apply_style()


func _apply_style() -> void:
	if not is_inside_tree():
		return
	var p := DesignTokens.palette(UIManager.dark())
	var bg := get_node_or_null("Background") as ColorRect
	if bg != null:
		bg.color = p["bg_top"]
	if _card != null:
		var sb := UiThemeBuilder.rounded_box(p["surface"], DesignTokens.RADIUS_XL, p["border"], 1, 34, 30, p["shadow"], 24, Vector2(0, 10))
		sb.content_margin_left = 34
		sb.content_margin_right = 34
		sb.content_margin_top = 30
		sb.content_margin_bottom = 30
		_card.add_theme_stylebox_override("panel", sb)
	if _title_label != null:
		_title_label.add_theme_color_override("font_color", p["text"])
		_subtitle_label.add_theme_color_override("font_color", p["text_muted"])
		_status_label.add_theme_color_override("font_color", p["text_muted"])
		_percent_label.add_theme_color_override("font_color", p["accent_text"])
		var bar_bg := UiThemeBuilder.box(p["track"], 5)
		var bar_fill := UiThemeBuilder.box(p["accent"], 5)
		_progress.add_theme_stylebox_override("background", bar_bg)
		_progress.add_theme_stylebox_override("fill", bar_fill)
	if _spinner != null:
		_spinner.color = p["accent"]
		_spinner.queue_redraw()
