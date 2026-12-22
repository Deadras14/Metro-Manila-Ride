class_name AppDialog
extends PanelContainer
## Modal dialog card with title, message and confirm/cancel actions.

signal confirmed
signal cancelled

var _title_label: Label
var _message_label: Label
var _confirm_btn: AppButton
var _cancel_btn: AppButton
var _content_host: VBoxContainer


func _ready() -> void:
	custom_minimum_size = Vector2(420, 0)
	if not UIManager.theme_changed.is_connected(_on_theme_changed):
		UIManager.theme_changed.connect(_on_theme_changed)
	_apply_style()


func setup(title: String, message: String, confirm_text: String = "Confirm",
		cancel_text: String = "Cancel", danger: bool = false, show_cancel: bool = true) -> void:
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	add_child(vbox)

	_title_label = Label.new()
	_title_label.text = title
	_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_label.add_theme_font_override("font", DesignTokens.font("bold"))
	_title_label.add_theme_font_size_override("font_size", DesignTokens.FONT_TITLE)
	vbox.add_child(_title_label)

	_message_label = Label.new()
	_message_label.text = message
	_message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message_label.add_theme_font_size_override("font_size", DesignTokens.FONT_BODY)
	vbox.add_child(_message_label)

	_content_host = VBoxContainer.new()
	_content_host.add_theme_constant_override("separation", 10)
	_content_host.visible = false
	vbox.add_child(_content_host)

	var button_row := HBoxContainer.new()
	button_row.alignment = BoxContainer.ALIGNMENT_END
	button_row.add_theme_constant_override("separation", 10)
	vbox.add_child(button_row)

	if show_cancel:
		_cancel_btn = AppButton.new()
		_cancel_btn.variant = "secondary"
		_cancel_btn.size_preset = "md"
		_cancel_btn.text = cancel_text
		_cancel_btn.pressed.connect(func() -> void: cancelled.emit())
		button_row.add_child(_cancel_btn)

	_confirm_btn = AppButton.new()
	_confirm_btn.variant = "danger" if danger else "primary"
	_confirm_btn.size_preset = "md"
	_confirm_btn.text = confirm_text
	_confirm_btn.pressed.connect(func() -> void: confirmed.emit())
	button_row.add_child(_confirm_btn)


func set_content(node: Control) -> void:
	if _content_host == null:
		return
	for c in _content_host.get_children():
		c.queue_free()
	_content_host.add_child(node)
	_content_host.visible = true


func _on_theme_changed(_theme: Theme) -> void:
	_apply_style()


func _apply_style() -> void:
	if not is_inside_tree():
		return
	var p := DesignTokens.palette(UIManager.dark())
	var sb := UiThemeBuilder.rounded_box(p["surface_raised"], DesignTokens.RADIUS_XL, p["border"], 1, 28, 24, p["shadow"], 28, Vector2(0, 12))
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 24
	sb.content_margin_bottom = 24
	add_theme_stylebox_override("panel", sb)
	if _title_label != null:
		_title_label.add_theme_color_override("font_color", p["text"])
	if _message_label != null:
		_message_label.add_theme_color_override("font_color", p["text_muted"])
