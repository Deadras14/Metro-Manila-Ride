class_name ResponsiveContainer
extends Container
## Lays children out side by side on wide screens and stacks them vertically on
## narrow / portrait screens. Used by the main menu shell.

@export var width_breakpoint: float = 900.0
@export var gap: float = 24.0
@export var equal_columns: bool = true


func _ready() -> void:
	resized.connect(_queue_sort)
	get_window().size_changed.connect(_queue_sort)


func _queue_sort() -> void:
	queue_sort()


func is_row() -> bool:
	# The canvas can retain the desktop design width while Godot stretches it
	# over a tall phone window. Respect the real window orientation so the home
	# screen stacks its panels in portrait instead of shrinking a desktop row.
	var window := get_window()
	if window != null and window.size.y > window.size.x:
		return false
	return size.x >= width_breakpoint


func _get_minimum_size() -> Vector2:
	var kids := _visible_children()
	if kids.is_empty():
		return Vector2.ZERO
	if is_row():
		var w := gap * float(kids.size() - 1)
		var h := 0.0
		for c in kids:
			var m := c.get_combined_minimum_size()
			w += m.x
			h = maxf(h, m.y)
		return Vector2(w, h)
	var w2 := 0.0
	var h2 := gap * float(kids.size() - 1)
	for c in kids:
		var m := c.get_combined_minimum_size()
		w2 = maxf(w2, m.x)
		h2 += m.y
	return Vector2(w2, h2)


func _visible_children() -> Array[Control]:
	var out: Array[Control] = []
	for c in get_children():
		if c is Control and (c as Control).visible:
			out.append(c)
	return out


func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN:
		_sort_children()


func _sort_children() -> void:
	var kids := _visible_children()
	if kids.is_empty():
		return
	if is_row():
		var n := kids.size()
		var total_gap := gap * float(n - 1)
		var available := maxf(size.x - total_gap, 0.0)
		var widths: Array[float] = []
		var fixed := 0.0
		var expand_count := 0
		for c in kids:
			var min_w := c.get_combined_minimum_size().x
			if equal_columns and c.size_flags_horizontal & Control.SIZE_EXPAND:
				widths.append(min_w)
				expand_count += 1
			else:
				widths.append(min_w)
				fixed += min_w
		if expand_count > 0:
			var share := maxf((available - fixed) / float(expand_count), 0.0)
			for i in range(n):
				if kids[i].size_flags_horizontal & Control.SIZE_EXPAND:
					widths[i] = maxf(widths[i], share)
		var total := 0.0
		for w in widths:
			total += w
		total += total_gap
		var x := 0.0
		if total < size.x and not equal_columns:
			x = (size.x - total) * 0.5
		for i in range(n):
			var c := kids[i]
			var h := size.y if (c.size_flags_vertical & Control.SIZE_EXPAND) else minf(size.y, c.get_combined_minimum_size().y)
			var y := 0.0
			if not (c.size_flags_vertical & Control.SIZE_EXPAND):
				y = (size.y - h) * 0.5
			fit_child_in_rect(c, Rect2(Vector2(x, y), Vector2(widths[i], h)))
			x += widths[i] + gap
	else:
		var n2 := kids.size()
		var total_gap2 := gap * float(n2 - 1)
		var min_total := total_gap2
		var mins: Array[float] = []
		for c in kids:
			var mh := c.get_combined_minimum_size().y
			mins.append(mh)
			min_total += mh
		var extra := maxf(size.y - min_total, 0.0)
		var expand_count2 := 0
		for c in kids:
			if c.size_flags_vertical & Control.SIZE_EXPAND:
				expand_count2 += 1
		var y2 := 0.0
		for i in range(n2):
			var c2 := kids[i]
			var h2 := mins[i]
			if expand_count2 > 0 and (c2.size_flags_vertical & Control.SIZE_EXPAND):
				h2 += extra / float(expand_count2)
			fit_child_in_rect(c2, Rect2(Vector2(0, y2), Vector2(size.x, h2)))
			y2 += h2 + gap
