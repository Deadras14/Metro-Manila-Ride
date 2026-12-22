class_name VirtualSteeringWheel
extends Control
## Draggable virtual steering wheel for touch driving. Emits steering_changed
## with a value in [-1, 1] (positive = steer right) and springs back to centre
## when released.

signal steering_changed(value: float)

const MAX_ANGLE := 2.0 # radians (~115 degrees)
const RETURN_SPEED := 4.5

var accent := Color("#3B82F6")
var value := 0.0
var _angle := 0.0
var _dragging := false
var _last_x := 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(168, 168)
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_process(true)
	gui_input.connect(_on_gui_input)


func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_dragging = event.pressed
		_last_x = event.position.x
	elif event is InputEventScreenDrag and _dragging:
		_drag_to(event.position.x)
	elif event is InputEventMouseButton:
		_dragging = event.pressed
		_last_x = event.position.x
	elif event is InputEventMouseMotion and _dragging:
		_drag_to(event.position.x)


func _drag_to(x: float) -> void:
	var r := maxf(size.x * 0.5, 1.0)
	_angle = clampf(_angle + (x - _last_x) / r * 1.9, -MAX_ANGLE, MAX_ANGLE)
	_last_x = x
	_emit()


func _process(delta: float) -> void:
	if not _dragging and absf(_angle) > 0.001:
		_angle = move_toward(_angle, 0.0, RETURN_SPEED * delta)
		_emit()
	queue_redraw()


func _emit() -> void:
	var v := clampf(_angle / MAX_ANGLE, -1.0, 1.0)
	if absf(v) < 0.02:
		v = 0.0
	if absf(v - value) > 0.01:
		value = v
		steering_changed.emit(value)


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5 - 10.0
	draw_circle(c, r, Color(0.07, 0.11, 0.19, 0.84))
	draw_arc(c, r, 0.0, TAU, 48, Color(1, 1, 1, 0.16), 2.5, true)
	draw_set_transform(c, _angle, Vector2.ONE)
	draw_arc(Vector2.ZERO, r * 0.84, 0.0, TAU, 48, Color(1, 1, 1, 0.92), 9.0, true)
	draw_arc(Vector2.ZERO, r * 0.84, 0.0, TAU, 48, accent, 3.0, true)
	draw_line(Vector2.ZERO, Vector2(-r * 0.82, 0), Color(1, 1, 1, 0.85), 8.0, true)
	draw_line(Vector2.ZERO, Vector2(r * 0.82, 0), Color(1, 1, 1, 0.85), 8.0, true)
	draw_line(Vector2.ZERO, Vector2(0, r * 0.82), Color(1, 1, 1, 0.85), 8.0, true)
	draw_circle(Vector2.ZERO, r * 0.24, accent)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
