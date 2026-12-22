extends Node
## Global UI services: theme ownership (dark/light), transient toasts, loading
## overlay and modal dialogs. The layer persists across scene changes.

signal theme_changed(theme: Theme)
signal modal_changed(open: bool)

const LAYER_INDEX := 60
const MAX_TOASTS := 4

var theme: Theme
var _dark := true
var _layer: CanvasLayer
var _ui_root: Control
var _toast_box: VBoxContainer
var _modal_host: Control
var _modal_scrim: ColorRect
var _modal_content: Control
var _modal_dialog: AppDialog
var _modal_cancel_callback: Callable
var _loading: LoadingScreen
var _toasts: Array = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_dark = SettingsManager.is_dark()
	theme = UiThemeBuilder.build(_dark)

	_layer = CanvasLayer.new()
	_layer.name = "UIRootLayer"
	_layer.layer = LAYER_INDEX
	add_child(_layer)

	_ui_root = Control.new()
	_ui_root.name = "UIRoot"
	_ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.theme = theme
	_layer.add_child(_ui_root)

	_toast_box = VBoxContainer.new()
	_toast_box.name = "ToastBox"
	_toast_box.anchor_left = 1.0
	_toast_box.anchor_right = 1.0
	_toast_box.anchor_top = 0.0
	_toast_box.anchor_bottom = 0.0
	_toast_box.offset_left = -420.0
	_toast_box.offset_right = -16.0
	_toast_box.offset_top = 16.0
	_toast_box.offset_bottom = 16.0
	_toast_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_toast_box.grow_vertical = Control.GROW_DIRECTION_END
	_toast_box.add_theme_constant_override("separation", 8)
	_toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.add_child(_toast_box)

	_modal_host = Control.new()
	_modal_host.name = "ModalHost"
	_modal_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_host.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal_host.visible = false
	_ui_root.add_child(_modal_host)

	_modal_scrim = ColorRect.new()
	_modal_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal_host.add_child(_modal_scrim)

	var center := CenterContainer.new()
	center.name = "ModalCenter"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_modal_host.add_child(center)

	SettingsManager.theme_changed.connect(_on_theme_setting_changed)
	_apply_palette()
	theme_changed.emit(theme)


func _apply_palette() -> void:
	var p := DesignTokens.palette(_dark)
	if _modal_scrim != null:
		_modal_scrim.color = p["scrim"]
	if _ui_root != null:
		_ui_root.theme = theme


func dark() -> bool:
	return _dark


func colors() -> Dictionary:
	return DesignTokens.palette(_dark)


func refresh_theme() -> void:
	_dark = SettingsManager.is_dark()
	theme = UiThemeBuilder.build(_dark)
	_apply_palette()
	theme_changed.emit(theme)


func _on_theme_setting_changed(_dark_flag: bool) -> void:
	refresh_theme()


# ---------------------------------------------------------------------------
# Toasts
# ---------------------------------------------------------------------------

func show_toast(message: String, kind: String = "info", duration: float = 3.2) -> void:
	if message.strip_edges().is_empty():
		return
	while _toasts.size() >= MAX_TOASTS:
		var oldest = _toasts.pop_front()
		if oldest != null and is_instance_valid(oldest):
			oldest.queue_free()
	var toast := Toast.new()
	toast.setup(message, kind)
	_toast_box.add_child(toast)
	_toasts.append(toast)
	toast.dismissed.connect(func() -> void: _toasts.erase(toast))
	toast.appear()
	var timer := get_tree().create_timer(duration, true, false, true)
	timer.timeout.connect(func() -> void:
		if is_instance_valid(toast):
			toast.dismiss())


# ---------------------------------------------------------------------------
# Loading overlay
# ---------------------------------------------------------------------------

func show_loading(title: String, subtitle: String = "") -> void:
	if _loading != null and is_instance_valid(_loading):
		_loading.queue_free()
	_loading = LoadingScreen.new()
	_ui_root.add_child(_loading)
	# Keep loading behind toasts/modals.
	_ui_root.move_child(_loading, 0)
	_loading.show_loading(title, subtitle)


func set_loading_status(text: String, progress: float = -1.0) -> void:
	if _loading != null and is_instance_valid(_loading):
		_loading.set_status(text, progress)


func hide_loading() -> void:
	if _loading != null and is_instance_valid(_loading):
		_loading.hide_loading()
	_loading = null


func is_loading() -> bool:
	return _loading != null and is_instance_valid(_loading)


# ---------------------------------------------------------------------------
# Modals
# ---------------------------------------------------------------------------

func open_modal(content: Control, dialog: AppDialog = null, on_cancel: Callable = Callable()) -> void:
	if _modal_content != null and is_instance_valid(_modal_content):
		_modal_content.queue_free()
	_modal_dialog = dialog
	_modal_cancel_callback = on_cancel
	_modal_content = content
	var center := _modal_host.get_node_or_null("ModalCenter") as CenterContainer
	if center != null:
		center.add_child(content)
	_modal_host.visible = true
	_modal_host.move_to_front()
	modal_changed.emit(true)


func close_modal(emit_cancel: bool = false) -> void:
	if _modal_content != null and is_instance_valid(_modal_content):
		_modal_content.queue_free()
	_modal_content = null
	_modal_dialog = null
	var cb := _modal_cancel_callback
	_modal_cancel_callback = Callable()
	if emit_cancel and cb.is_valid():
		cb.call()
	if _modal_host != null:
		_modal_host.visible = false
	modal_changed.emit(false)


func is_modal_open() -> bool:
	return _modal_host != null and _modal_host.visible


func confirm_dialog(title: String, message: String, confirm_text: String, on_confirm: Callable,
		cancel_text: String = "Cancel", danger: bool = false) -> void:
	var dialog := AppDialog.new()
	dialog.setup(title, message, confirm_text, cancel_text, danger, true)
	UIManager.open_modal(dialog, dialog, func() -> void: pass)
	dialog.confirmed.connect(func() -> void:
		close_modal(false)
		if on_confirm.is_valid():
			on_confirm.call()
	)
	dialog.cancelled.connect(func() -> void: close_modal(false))


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and is_modal_open() and _loading == null:
		var had_dialog := _modal_dialog != null
		close_modal(had_dialog)
		get_viewport().set_input_as_handled()
