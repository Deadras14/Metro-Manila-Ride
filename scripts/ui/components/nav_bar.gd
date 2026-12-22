class_name NavBar
extends HBoxContainer
## Top navigation bar with optional back button, title and trailing widget.

signal back_pressed

var _back_btn: AppButton
var _title_label: Label
var _right_slot: HBoxContainer


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	alignment = BoxContainer.ALIGNMENT_BEGIN
	custom_minimum_size.y = 52


func setup(title: String, show_back: bool = true, right_control: Control = null) -> void:
	_back_btn = AppButton.new()
	_back_btn.configure("ghost", "", "back", "sm")
	_back_btn.visible = show_back
	_back_btn.pressed.connect(func() -> void: back_pressed.emit())
	add_child(_back_btn)

	_title_label = Label.new()
	_title_label.text = title
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.add_theme_font_override("font", DesignTokens.font("semibold"))
	_title_label.add_theme_font_size_override("font_size", DesignTokens.FONT_SUBTITLE)
	add_child(_title_label)

	_right_slot = HBoxContainer.new()
	_right_slot.add_theme_constant_override("separation", 8)
	add_child(_right_slot)
	if right_control != null:
		_right_slot.add_child(right_control)
	if not UIManager.theme_changed.is_connected(_on_theme_changed):
		UIManager.theme_changed.connect(_on_theme_changed)
	_apply_style()


func set_title(title: String) -> void:
	_title_label.text = title


func add_right_control(control: Control) -> void:
	_right_slot.add_child(control)


func _on_theme_changed(_theme: Theme) -> void:
	_apply_style()


func _apply_style() -> void:
	if not is_inside_tree() or _title_label == null:
		return
	var p := DesignTokens.palette(UIManager.dark())
	_title_label.add_theme_color_override("font_color", p["text"])
