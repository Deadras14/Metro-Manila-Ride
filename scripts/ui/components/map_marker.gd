class_name MapMarker
extends Control
## Vector pin marker tinted by place category. Drawn at runtime so it stays
## crisp at every resolution and re-tints with the theme.

var category: String = "place"
var selected: bool = false


func _ready() -> void:
	custom_minimum_size = Vector2(26, 32)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not UIManager.theme_changed.is_connected(_on_theme_changed):
		UIManager.theme_changed.connect(_on_theme_changed)


func configure(new_category: String, is_selected: bool = false) -> void:
	category = new_category
	selected = is_selected
	queue_redraw()


func _on_theme_changed(_theme: Theme) -> void:
	queue_redraw()


func _draw() -> void:
	var dark := UIManager.dark() if is_inside_tree() else true
	var p := DesignTokens.palette(dark)
	var col := DesignTokens.category_color(category, dark)
	var cx := size.x * 0.5
	var cy := size.y * 0.36
	var r := 10.0 if not selected else 11.5
	# Soft shadow
	draw_circle(Vector2(cx, cy + 1.5), r + 1.0, Color(0, 0, 0, 0.18))
	# Pin body: circle + tapered tail
	var body := PackedVector2Array([
		Vector2(cx - r * 0.72, cy + r * 0.55),
		Vector2(cx, size.y - 2.0),
		Vector2(cx + r * 0.72, cy + r * 0.55),
	])
	draw_colored_polygon(body, col)
	draw_circle(Vector2(cx, cy), r, col)
	draw_circle(Vector2(cx, cy), r * 0.42, p["surface"])
	draw_circle(Vector2(cx, cy), r * 0.22, col)
