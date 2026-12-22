class_name UiThemeBuilder
extends RefCounted
## Builds the shared Godot Theme from DesignTokens so standard controls and
## custom components stay visually consistent in light and dark modes.


static func box(color: Color, radius: int = DesignTokens.RADIUS_MD, border_color: Color = Color.TRANSPARENT,
		border_width: int = 0, margin_h: float = 0.0, margin_v: float = 0.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.border_color = border_color
	sb.border_width_left = border_width
	sb.border_width_right = border_width
	sb.border_width_top = border_width
	sb.border_width_bottom = border_width
	sb.content_margin_left = margin_h
	sb.content_margin_right = margin_h
	sb.content_margin_top = margin_v
	sb.content_margin_bottom = margin_v
	sb.anti_aliasing = true
	return sb


static func rounded_box(color: Color, radius: int, border_color: Color = Color.TRANSPARENT,
		border_width: int = 0, pad_h: float = 0.0, pad_v: float = 0.0, shadow: Color = Color.TRANSPARENT,
		shadow_size: int = 0, shadow_offset: Vector2 = Vector2.ZERO) -> StyleBoxFlat:
	var sb := box(color, radius, border_color, border_width, pad_h, pad_v)
	if shadow_size > 0:
		sb.shadow_color = shadow
		sb.shadow_size = shadow_size
		sb.shadow_offset = shadow_offset
	return sb


static func button_styles(palette: Dictionary, variant: String) -> Dictionary:
	var accent: Color = palette["accent"]
	var text: Color = palette["text"]
	var radius := DesignTokens.RADIUS_MD
	match variant:
		"menu_primary":
			return {
				"normal": rounded_box(accent, 12, Color.TRANSPARENT, 0, 18, 12, palette["shadow"], 8, Vector2(0, 3)),
				"hover": rounded_box(palette["accent_hover"], 12, Color.TRANSPARENT, 0, 18, 12, palette["shadow"], 10, Vector2(0, 4)),
				"pressed": rounded_box(palette["accent_pressed"], 12, Color.TRANSPARENT, 0, 18, 12),
				"disabled": rounded_box(palette["surface_alt"], 12, Color.TRANSPARENT, 0, 18, 12),
				"focus": rounded_box(accent, 12, palette["accent_text"], 2, 18, 12),
				"font": palette["on_accent"],
				"icon": palette["on_accent"],
			}
		"menu_secondary":
			return {
				"normal": rounded_box(palette["surface_alt"], 12, Color.TRANSPARENT, 0, 14, 10),
				"hover": rounded_box(palette["surface_raised"], 12, palette["border_strong"], 1, 14, 10),
				"pressed": rounded_box(palette["accent_soft"], 12, Color.TRANSPARENT, 0, 14, 10),
				"disabled": rounded_box(palette["surface_alt"], 12, Color.TRANSPARENT, 0, 14, 10),
				"focus": rounded_box(palette["surface_alt"], 12, palette["accent"], 2, 14, 10),
				"font": palette["text"],
				"icon": palette["accent_text"],
			}
		"primary":
			return {
				"normal": rounded_box(accent, radius, Color.TRANSPARENT, 0, 22, 12, palette["shadow"], 8, Vector2(0, 4)),
				"hover": rounded_box(palette["accent_hover"], radius, Color.TRANSPARENT, 0, 22, 12, palette["shadow"], 10, Vector2(0, 5)),
				"pressed": rounded_box(palette["accent_pressed"], radius, Color.TRANSPARENT, 0, 22, 12),
				"disabled": rounded_box(palette["surface_alt"], radius, Color.TRANSPARENT, 0, 22, 12),
				"focus": rounded_box(Color.TRANSPARENT, radius, palette["accent_hover"], 2, 22, 12),
				"font": palette["on_accent"],
				"icon": palette["on_accent"],
			}
		"secondary":
			return {
				"normal": rounded_box(palette["surface_alt"], radius, palette["border"], 1, 20, 11),
				"hover": rounded_box(palette["surface_raised"], radius, palette["border_strong"], 1, 20, 11),
				"pressed": rounded_box(palette["accent_soft"], radius, accent, 1, 20, 11),
				"disabled": rounded_box(palette["surface_alt"], radius, palette["border"], 1, 20, 11),
				"focus": rounded_box(Color.TRANSPARENT, radius, palette["accent"], 2, 20, 11),
				"font": text,
				"icon": text,
			}
		"ghost":
			return {
				"normal": rounded_box(Color.TRANSPARENT, radius, Color.TRANSPARENT, 0, 16, 10),
				"hover": rounded_box(palette["surface_alt"], radius, Color.TRANSPARENT, 0, 16, 10),
				"pressed": rounded_box(palette["accent_soft"], radius, Color.TRANSPARENT, 0, 16, 10),
				"disabled": rounded_box(Color.TRANSPARENT, radius, Color.TRANSPARENT, 0, 16, 10),
				"focus": rounded_box(Color.TRANSPARENT, radius, palette["accent"], 2, 16, 10),
				"font": palette["text_muted"],
				"icon": palette["text_muted"],
			}
		"danger":
			return {
				"normal": rounded_box(palette["danger"], radius, Color.TRANSPARENT, 0, 20, 11),
				"hover": rounded_box(palette["danger"].lightened(0.08), radius, Color.TRANSPARENT, 0, 20, 11),
				"pressed": rounded_box(palette["danger"].darkened(0.1), radius, Color.TRANSPARENT, 0, 20, 11),
				"disabled": rounded_box(palette["surface_alt"], radius, Color.TRANSPARENT, 0, 20, 11),
				"focus": rounded_box(Color.TRANSPARENT, radius, palette["danger"], 2, 20, 11),
				"font": palette["on_accent"],
				"icon": palette["on_accent"],
			}
	return button_styles(palette, "secondary")


static func build(dark: bool) -> Theme:
	var p := DesignTokens.palette(dark)
	var theme := Theme.new()
	theme.default_font = DesignTokens.font("regular")
	theme.default_font_size = DesignTokens.FONT_BODY

	# Labels
	theme.set_font("font", "Label", DesignTokens.font("regular"))
	theme.set_font_size("font_size", "Label", DesignTokens.FONT_BODY)
	theme.set_color("font_color", "Label", p["text"])
	theme.set_color("font_shadow_color", "Label", Color.TRANSPARENT)

	# Buttons (base; AppButton overrides per variant)
	theme.set_font("font", "Button", DesignTokens.font("semibold"))
	theme.set_font_size("font_size", "Button", DesignTokens.FONT_BODY)
	var base := button_styles(p, "secondary")
	theme.set_stylebox("normal", "Button", base["normal"])
	theme.set_stylebox("hover", "Button", base["hover"])
	theme.set_stylebox("pressed", "Button", base["pressed"])
	theme.set_stylebox("disabled", "Button", base["disabled"])
	theme.set_stylebox("focus", "Button", base["focus"])
	theme.set_color("font_color", "Button", p["text"])
	theme.set_color("font_hover_color", "Button", p["text"])
	theme.set_color("font_pressed_color", "Button", p["text"])
	theme.set_color("font_focus_color", "Button", p["text"])
	theme.set_color("font_disabled_color", "Button", p["text_subtle"])
	theme.set_color("icon_normal_color", "Button", p["text"])
	theme.set_color("icon_hover_color", "Button", p["text"])
	theme.set_color("icon_pressed_color", "Button", p["text"])
	theme.set_color("icon_focus_color", "Button", p["text"])
	theme.set_color("icon_disabled_color", "Button", p["text_subtle"])

	# Panel containers
	theme.set_stylebox("panel", "PanelContainer", rounded_box(p["surface"], DesignTokens.RADIUS_LG, p["border"], 1, 20, 18, p["shadow"], 12, Vector2(0, 6)))
	theme.set_stylebox("panel", "Panel", rounded_box(p["surface"], DesignTokens.RADIUS_LG, p["border"], 1))

	# Line edit
	var le_normal := rounded_box(p["input_bg"], DesignTokens.RADIUS_MD, p["border"], 1, 16, 11)
	var le_focus := rounded_box(p["input_bg"], DesignTokens.RADIUS_MD, p["accent"], 2, 16, 11)
	theme.set_stylebox("normal", "LineEdit", le_normal)
	theme.set_stylebox("focus", "LineEdit", le_focus)
	theme.set_stylebox("read_only", "LineEdit", rounded_box(p["surface_alt"], DesignTokens.RADIUS_MD, p["border"], 1, 16, 11))
	theme.set_color("font_color", "LineEdit", p["text"])
	theme.set_color("font_placeholder_color", "LineEdit", p["text_subtle"])
	theme.set_color("caret_color", "LineEdit", p["accent"])
	theme.set_color("selection_color", "LineEdit", p["accent_soft"])
	theme.set_font("font", "LineEdit", DesignTokens.font("regular"))
	theme.set_font_size("font_size", "LineEdit", DesignTokens.FONT_BODY)

	# HSlider
	var track := box(p["track"], 4, Color.TRANSPARENT, 0, 0, 4)
	var fill := box(p["accent"], 4, Color.TRANSPARENT, 0, 0, 4)
	theme.set_stylebox("slider", "HSlider", track)
	theme.set_stylebox("grabber_area", "HSlider", fill)
	theme.set_stylebox("grabber_area_highlight", "HSlider", fill)
	var grabber := load("res://assets/icons/slider_grabber.svg") as Texture2D
	if grabber != null:
		theme.set_icon("grabber", "HSlider", grabber)
		theme.set_icon("grabber_highlight", "HSlider", grabber)
		theme.set_icon("grabber_disabled", "HSlider", grabber)

	# Progress bar
	theme.set_stylebox("background", "ProgressBar", box(p["track"], 6))
	theme.set_stylebox("fill", "ProgressBar", box(p["accent"], 6))
	theme.set_color("font_color", "ProgressBar", p["text_muted"])

	# Scroll container + scrollbars
	theme.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	theme.set_stylebox("scroll", "VScrollBar", box(Color.TRANSPARENT, 6, Color.TRANSPARENT, 0, 4, 4))
	theme.set_stylebox("grabber", "VScrollBar", box(p["border_strong"], 6, Color.TRANSPARENT, 0, 4, 4))
	theme.set_stylebox("grabber_highlight", "VScrollBar", box(p["accent"], 6, Color.TRANSPARENT, 0, 4, 4))
	theme.set_stylebox("grabber_pressed", "VScrollBar", box(p["accent"], 6, Color.TRANSPARENT, 0, 4, 4))

	# Tooltip
	theme.set_stylebox("panel", "TooltipPanel", rounded_box(p["surface_raised"], DesignTokens.RADIUS_SM, p["border"], 1, 10, 6))
	theme.set_color("font_color", "TooltipLabel", p["text"])
	theme.set_font_size("font_size", "TooltipLabel", DesignTokens.FONT_SMALL)

	# Separators
	theme.set_stylebox("separator", "HSeparator", box(p["border"], 0, Color.TRANSPARENT, 0, 0, 1))
	theme.set_constant("separation", "HSeparator", 1)

	return theme
