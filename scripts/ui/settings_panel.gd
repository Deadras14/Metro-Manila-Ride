class_name SettingsPanel
extends VBoxContainer
## Settings content used inside the shared modal host. Changes apply instantly
## and persist through SettingsManager (user://settings.cfg).

signal close_requested

const THEME_OPTIONS := [["dark", "Dark", "moon"], ["light", "Light", "sun"], ["system", "System", "shield"]]
const QUALITY_OPTIONS := [["low", "Low", "box"], ["medium", "Medium", "car"], ["high", "High", "star"]]
const STEERING_OPTIONS := [["buttons", "Buttons", "steer_left"], ["wheel", "Steering wheel", "route"]]
const AUDIO_SLIDERS := [["master_volume", "Master volume"], ["music_volume", "Music"], ["sfx_volume", "Sound effects"]]
const TOGGLES := [["touch_controls", "On-screen touch controls"], ["touch_always_show", "Always show touch controls (desktop testing)"], ["camera_shake", "Camera shake"], ["show_guidance", "Route guidance overlay"]]

var _built := false
var _theme_buttons: Dictionary = {}
var _quality_buttons: Dictionary = {}
var _steering_buttons: Dictionary = {}
var _sliders: Dictionary = {}
var _slider_values: Dictionary = {}
var _toggles: Dictionary = {}
var _muted_labels: Array[Label] = []
var _section_labels: Array[Label] = []
var _value_labels: Array[Label] = []


func _ready() -> void:
	custom_minimum_size.x = 460
	if not _built:
		_build()
	if not UIManager.theme_changed.is_connected(_on_theme_changed):
		UIManager.theme_changed.connect(_on_theme_changed)
	_refresh_colors()


func _build() -> void:
	_built = true
	add_theme_constant_override("separation", 14)
	_build_header()
	_build_theme_section()
	_build_quality_section()
	_build_steering_section()
	_build_audio_section()
	_build_toggle_section()
	_build_footer()


func _build_header() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	var title := Label.new()
	title.text = "Settings"
	title.add_theme_font_override("font", DesignTokens.font("bold"))
	title.add_theme_font_size_override("font_size", DesignTokens.FONT_TITLE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	var close_btn := AppButton.new()
	close_btn.variant = "ghost"
	close_btn.size_preset = "sm"
	close_btn.icon_name = "close"
	close_btn.pressed.connect(func() -> void: close_requested.emit())
	row.add_child(close_btn)


func _section_label(text: String) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_override("font", DesignTokens.font("semibold"))
	lbl.add_theme_font_size_override("font_size", DesignTokens.FONT_CAPTION)
	_section_labels.append(lbl)
	return lbl


func _hint_label(text: String) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", DesignTokens.FONT_SMALL)
	_muted_labels.append(lbl)
	return lbl


func _build_theme_section() -> void:
	add_child(_section_label("APPEARANCE"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	var current := str(SettingsManager.get_value("theme", SettingsManager.THEME_DARK))
	for option in THEME_OPTIONS:
		var id: String = option[0]
		var btn := AppButton.new()
		btn.variant = "primary" if id == current else "secondary"
		btn.size_preset = "sm"
		btn.text = option[1]
		btn.icon_name = option[2]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(func() -> void: _on_theme_pressed(id))
		row.add_child(btn)
		_theme_buttons[id] = btn


func _build_quality_section() -> void:
	add_child(_section_label("GRAPHICS QUALITY"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	var current := SettingsManager.quality()
	for option in QUALITY_OPTIONS:
		var id: String = option[0]
		var btn := AppButton.new()
		btn.variant = "primary" if id == current else "secondary"
		btn.size_preset = "sm"
		btn.text = option[1]
		btn.icon_name = option[2]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(func() -> void: _on_quality_pressed(id))
		row.add_child(btn)
		_quality_buttons[id] = btn
	add_child(_hint_label("Quality controls map streaming radius, shadows and draw distance."))


func _build_steering_section() -> void:
	add_child(_section_label("TOUCH STEERING"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	var current := str(SettingsManager.get_value("steering_mode", "buttons"))
	for option in STEERING_OPTIONS:
		var id: String = option[0]
		var btn := AppButton.new()
		btn.variant = "primary" if id == current else "secondary"
		btn.size_preset = "sm"
		btn.text = option[1]
		btn.icon_name = option[2]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(func() -> void: _on_steering_pressed(id))
		row.add_child(btn)
		_steering_buttons[id] = btn
	add_child(_hint_label("Choose between left/right steering buttons or a draggable virtual steering wheel."))


func _build_audio_section() -> void:
	add_child(_section_label("AUDIO"))
	for entry in AUDIO_SLIDERS:
		var key: String = entry[0]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		add_child(row)
		var lbl := Label.new()
		lbl.text = entry[1]
		lbl.custom_minimum_size.x = 132
		lbl.add_theme_font_size_override("font_size", DesignTokens.FONT_SMALL)
		row.add_child(lbl)
		var slider := HSlider.new()
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = 0.01
		slider.value = float(SettingsManager.get_value(key, 0.8))
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.custom_minimum_size.y = 28
		slider.value_changed.connect(func(v: float) -> void: _on_slider_changed(key, v))
		row.add_child(slider)
		var val := Label.new()
		val.text = "%d%%" % int(round(slider.value * 100.0))
		val.custom_minimum_size.x = 44
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		val.add_theme_font_override("font", DesignTokens.font("medium"))
		val.add_theme_font_size_override("font_size", DesignTokens.FONT_SMALL)
		_value_labels.append(val)
		row.add_child(val)
		_sliders[key] = slider
		_slider_values[key] = val
	add_child(_hint_label("Vehicle audio uses Phase 1 procedural placeholder clips; volume settings apply to the Music, SFX and UI buses."))


func _build_toggle_section() -> void:
	add_child(_section_label("CONTROLS & DISPLAY"))
	for entry in TOGGLES:
		var key: String = entry[0]
		var check := CheckButton.new()
		check.text = entry[1]
		check.button_pressed = bool(SettingsManager.get_value(key, true))
		check.toggled.connect(func(pressed: bool) -> void: _on_toggle_changed(key, pressed))
		add_child(check)
		_toggles[key] = check


func _build_footer() -> void:
	add_child(HSeparator.new())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	var note := _hint_label("Preferences save automatically.")
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(note)
	var done := AppButton.new()
	done.variant = "secondary"
	done.size_preset = "sm"
	done.text = "Done"
	done.icon_name = "check"
	done.pressed.connect(func() -> void: close_requested.emit())
	row.add_child(done)


func _on_theme_pressed(id: String) -> void:
	SettingsManager.set_value("theme", id)
	_refresh_selection()


func _on_quality_pressed(id: String) -> void:
	SettingsManager.set_value("quality", id)
	_refresh_selection()


func _on_steering_pressed(id: String) -> void:
	SettingsManager.set_value("steering_mode", id)
	_refresh_selection()


func _on_slider_changed(key: String, value: float) -> void:
	SettingsManager.set_value(key, value)
	if _slider_values.has(key):
		var lbl: Label = _slider_values[key]
		lbl.text = "%d%%" % int(round(value * 100.0))


func _on_toggle_changed(key: String, pressed: bool) -> void:
	SettingsManager.set_value(key, pressed)


func _refresh_selection() -> void:
	var active_theme := str(SettingsManager.get_value("theme", SettingsManager.THEME_DARK))
	for id in _theme_buttons.keys():
		var btn: AppButton = _theme_buttons[id]
		btn.variant = "primary" if id == active_theme else "secondary"
		btn.apply_style()
	var active_quality := SettingsManager.quality()
	for id in _quality_buttons.keys():
		var btn2: AppButton = _quality_buttons[id]
		btn2.variant = "primary" if id == active_quality else "secondary"
		btn2.apply_style()
	var active_steer := str(SettingsManager.get_value("steering_mode", "buttons"))
	for id in _steering_buttons.keys():
		var btn3: AppButton = _steering_buttons[id]
		btn3.variant = "primary" if id == active_steer else "secondary"
		btn3.apply_style()


func _on_theme_changed(_theme: Theme) -> void:
	_refresh_colors()
	_refresh_selection()


func _refresh_colors() -> void:
	var p := DesignTokens.palette(UIManager.dark())
	for lbl in _section_labels:
		if is_instance_valid(lbl):
			lbl.add_theme_color_override("font_color", p["accent_text"])
	for lbl in _muted_labels:
		if is_instance_valid(lbl):
			lbl.add_theme_color_override("font_color", p["text_muted"])
	for lbl in _value_labels:
		if is_instance_valid(lbl):
			lbl.add_theme_color_override("font_color", p["text"])
