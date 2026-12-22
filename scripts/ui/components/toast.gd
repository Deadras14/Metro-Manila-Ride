class_name Toast
extends PanelContainer
## Transient notification card shown by UIManager.show_toast().

signal dismissed

var message: String = ""
var kind: String = "info"
var _label: Label
var _accent: ColorRect
var _fade_tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(300, 0)
	_build()
	if not UIManager.theme_changed.is_connected(_on_theme_changed):
		UIManager.theme_changed.connect(_on_theme_changed)
	_apply_style()


func setup(text: String, new_kind: String = "info") -> void:
	message = text
	kind = new_kind
	if _label != null:
		_label.text = text
		_apply_style()


func _build() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	_accent = ColorRect.new()
	_accent.custom_minimum_size = Vector2(4, 0)
	_accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_accent)
	_label = Label.new()
	_label.text = message
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label.add_theme_font_override("font", DesignTokens.font("medium"))
	_label.add_theme_font_size_override("font_size", DesignTokens.FONT_SMALL)
	row.add_child(_label)


func _apply_style() -> void:
	if not is_inside_tree():
		return
	var p := DesignTokens.palette(UIManager.dark())
	var col: Color = p["accent"]
	match kind:
		"success":
			col = p["success"]
		"warning":
			col = p["warning"]
		"error":
			col = p["danger"]
	if _accent != null:
		_accent.color = col
	if _label != null:
		_label.add_theme_color_override("font_color", p["text"])
	var sb := UiThemeBuilder.rounded_box(p["surface_raised"], DesignTokens.RADIUS_MD, p["border"], 1, 14, 10, p["shadow"], 10, Vector2(0, 4))
	sb.content_margin_left = 14
	sb.content_margin_right = 16
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	add_theme_stylebox_override("panel", sb)


func _on_theme_changed(_theme: Theme) -> void:
	_apply_style()


func appear() -> void:
	modulate.a = 0.0
	scale = Vector2(0.97, 0.97)
	pivot_offset = Vector2(size.x * 0.5, minf(size.y * 0.5, 24.0))
	_fade_tween = create_tween().set_parallel(true)
	_fade_tween.tween_property(self, "modulate:a", 1.0, 0.18)
	_fade_tween.tween_property(self, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func dismiss() -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.tween_property(self, "modulate:a", 0.0, 0.18)
	_fade_tween.tween_callback(func() -> void:
		dismissed.emit()
		queue_free())
