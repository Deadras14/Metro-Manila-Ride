class_name AppStatusChip
extends HBoxContainer
## Small status chip: coloured dot + text. Used for live system state
## (map streaming, saved profile, vehicle condition).
## Note: named AppStatusChip because StatusIndicator collides with a
## native Godot 4.8 class.

var _dot: Label
var _label: Label
var _kind := "info"
var _text := ""


func _ready() -> void:
	add_theme_constant_override("separation", 6)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dot = Label.new()
	_dot.text = "●"
	_dot.add_theme_font_size_override("font_size", 10)
	_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(_dot)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", DesignTokens.FONT_SMALL)
	_label.add_theme_font_override("font", DesignTokens.font("medium"))
	add_child(_label)
	if not UIManager.theme_changed.is_connected(_on_theme_changed):
		UIManager.theme_changed.connect(_on_theme_changed)
	_refresh()


func set_status(text: String, kind: String = "info") -> void:
	_text = text
	_kind = kind
	if is_inside_tree():
		_refresh()


func _refresh() -> void:
	if _dot == null:
		return
	var p := DesignTokens.palette(UIManager.dark())
	var col: Color = p["accent_text"]
	match _kind:
		"ok":
			col = p["success"]
		"warn":
			col = p["warning"]
		"error":
			col = p["danger"]
		"muted":
			col = p["text_subtle"]
	_dot.add_theme_color_override("font_color", col)
	_label.text = _text
	_label.add_theme_color_override("font_color", p["text_muted"])


func _on_theme_changed(_theme: Theme) -> void:
	_refresh()
