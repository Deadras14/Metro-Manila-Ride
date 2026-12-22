class_name AppCard
extends PanelContainer
## Surface card with rounded corners, hairline border and a restrained shadow.

@export var padding: int = 20
@export var corner_radius: int = DesignTokens.RADIUS_LG
@export var elevated: bool = false
@export var accent_border: bool = false


func _ready() -> void:
	if not UIManager.theme_changed.is_connected(_on_theme_changed):
		UIManager.theme_changed.connect(_on_theme_changed)
	apply_style()


func _on_theme_changed(_theme: Theme) -> void:
	apply_style()


func apply_style() -> void:
	if not is_inside_tree():
		return
	var p := DesignTokens.palette(UIManager.dark())
	var bg: Color = p["surface_raised"] if elevated else p["surface"]
	var border: Color = p["accent"] if accent_border else p["border"]
	var sb := UiThemeBuilder.rounded_box(bg, corner_radius, border, 1, float(padding), float(padding - 2),
		p["shadow"], 14 if elevated else 10, Vector2(0, 6 if elevated else 4))
	sb.content_margin_left = float(padding)
	sb.content_margin_right = float(padding)
	sb.content_margin_top = float(padding - 2)
	sb.content_margin_bottom = float(padding - 2)
	add_theme_stylebox_override("panel", sb)
