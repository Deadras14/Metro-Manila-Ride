extends Node
## Top-level game flow: menu <-> world transitions, career start with a loading
## sequence, pause ownership and input map registration.

enum State { BOOT, MENU, LOADING, PLAYING, PAUSED }

signal state_changed(state: int)
signal loading_progress(progress: float, text: String)
signal ride_started

const MENU_SCENE := "res://scenes/main_menu.tscn"
const WORLD_SCENE := "res://scenes/game_world.tscn"
const DEFAULT_DISTRICT := "manila_core"
const LOAD_CHUNKS_WITH_LOADING := 22

var state: int = State.BOOT
var current_district_id: String = DEFAULT_DISTRICT
var _pending_request: Dictionary = {}
var _load_serial := 0
var _loading_in_progress := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input_map()
	call_deferred("_enter_menu_initial")


func _enter_menu_initial() -> void:
	if get_tree().current_scene == null:
		get_tree().change_scene_to_file(MENU_SCENE)
	_set_state(State.MENU)


func _set_state(new_state: int) -> void:
	if state == new_state:
		return
	state = new_state
	state_changed.emit(state)


func is_playing() -> bool:
	return state == State.PLAYING or state == State.PAUSED


func _setup_input_map() -> void:
	_add_keys("accelerate", [KEY_W, KEY_UP])
	_add_keys("brake", [KEY_S, KEY_DOWN])
	_add_keys("steer_left", [KEY_A, KEY_LEFT])
	_add_keys("steer_right", [KEY_D, KEY_RIGHT])
	_add_keys("handbrake", [KEY_SPACE])
	_add_keys("interact", [KEY_E])
	_add_keys("horn", [KEY_H])
	_add_keys("camera", [KEY_C])
	_add_keys("headlights", [KEY_L])
	_add_keys("indicator_left", [KEY_Q])
	_add_keys("indicator_right", [KEY_R])
	_add_keys("pause", [KEY_ESCAPE])
	_add_keys("gear_park", [KEY_P])
	_add_keys("gear_neutral", [KEY_N])


func _add_keys(action: StringName, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.2)
	for key in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = key
		ev.keycode = key
		if not InputMap.action_has_event(action, ev):
			InputMap.action_add_event(action, ev)


# ---------------------------------------------------------------------------
# Entering the city
# ---------------------------------------------------------------------------

func start_career(district_id: String = DEFAULT_DISTRICT, booking_request: Dictionary = {}) -> void:
	if _loading_in_progress or state == State.LOADING:
		return
	if state == State.PLAYING or state == State.PAUSED:
		return
	_pending_request = booking_request
	current_district_id = district_id
	_loading_in_progress = true
	_load_serial += 1
	var serial := _load_serial
	get_tree().paused = false
	_set_state(State.LOADING)
	_run_loading_sequence(serial)


func _district_display_name(district_id: String) -> String:
	var d: Dictionary = MapManager.district_index.get(district_id, {})
	return str(d.get("name", district_id.capitalize())).replace("_", " ")


func _run_loading_sequence(serial: int) -> void:
	var district_name := _district_display_name(current_district_id)
	UIManager.show_loading("Preparing your ride", "Loading %s from OpenStreetMap data…" % district_name)
	_report(0.04, "Opening district data")
	await _frame()

	if serial != _load_serial:
		return
	if not WorldManager.prepare_world(current_district_id):
		_loading_in_progress = false
		UIManager.hide_loading()
		_set_state(State.MENU)
		UIManager.show_toast("Map data for '%s' is not available yet." % district_name, "error", 4.5)
		return

	_report(0.12, "Building street network")
	await _frame()
	if serial != _load_serial:
		return

	# Build the neighbourhood around the spawn point before entering the world
	# so the reveal shows a finished street instead of empty ground.
	var total_pending := maxi(MapManager.pending_count(), 1)
	var built := 0
	var guard := 0
	while MapManager.pending_count() > 0 and built < LOAD_CHUNKS_WITH_LOADING and guard < 120:
		MapManager.pump_streaming(2, 6.0)
		built += 2
		guard += 1
		var ratio := 1.0 - float(guard) / float(LOAD_CHUNKS_WITH_LOADING)
		_report(0.12 + 0.62 * ratio, "Raising %s…" % district_name)
		await _frame()
		if serial != _load_serial:
			return
	_report(0.80, "Waking the city")
	await _frame()
	if serial != _load_serial:
		return

	var err := get_tree().change_scene_to_file(WORLD_SCENE)
	if err != OK:
		_loading_in_progress = false
		UIManager.hide_loading()
		WorldManager.clear_world()
		_set_state(State.MENU)
		UIManager.show_toast("Could not open the world scene.", "error", 4.0)
		return
	# Wait for the new scene to enter the tree and build its nodes.
	await _frame()
	await _frame()
	if serial != _load_serial:
		return

	if not _pending_request.is_empty():
		var pickup: Dictionary = _pending_request.get("pickup", {})
		var dropoff: Dictionary = _pending_request.get("dropoff", {})
		var passenger_id := StringName(str(_pending_request.get("passenger_id", "")))
		_pending_request = {}
		var booking := BookingManager.request_ride(pickup, dropoff, passenger_id)
		if booking != null:
			BookingManager.accept_booking(WorldManager.spawn_position2d())
		else:
			UIManager.show_toast("Could not dispatch that ride. Driving in free roam.", "warning", 4.0)
	elif BookingManager.has_active_booking():
		BookingManager.refresh_guidance(WorldManager.spawn_position2d())

	_report(1.0, "Ready to drive")
	await _frame()
	UIManager.hide_loading()
	_loading_in_progress = false
	_set_state(State.PLAYING)
	ride_started.emit()


func _report(progress: float, text: String) -> void:
	UIManager.set_loading_status(text, progress)
	loading_progress.emit(progress, text)


func _frame() -> void:
	await get_tree().process_frame


# ---------------------------------------------------------------------------
# Pause / scene flow
# ---------------------------------------------------------------------------

func pause_game() -> void:
	if state != State.PLAYING:
		return
	_release_drive_actions()
	get_tree().paused = true
	_set_state(State.PAUSED)


func _release_drive_actions() -> void:
	for action in ["accelerate", "brake", "steer_left", "steer_right", "handbrake"]:
		if Input.is_action_pressed(action):
			Input.action_release(action)


func resume_game() -> void:
	if state != State.PAUSED:
		return
	get_tree().paused = false
	_set_state(State.PLAYING)


func toggle_pause() -> void:
	if state == State.PLAYING:
		pause_game()
	elif state == State.PAUSED:
		if UIManager.is_modal_open():
			return
		resume_game()


func _unhandled_input(event: InputEvent) -> void:
	if not is_playing():
		return
	if event.is_action_pressed("pause"):
		if UIManager.is_modal_open():
			return
		toggle_pause()
		get_viewport().set_input_as_handled()


func return_to_menu() -> void:
	_load_serial += 1
	_loading_in_progress = false
	get_tree().paused = false
	UIManager.close_modal(false)
	_save_current_world_checkpoint()
	if WorldManager.vehicle != null and is_instance_valid(WorldManager.vehicle) and WorldManager.vehicle.has_method("flush_wear"):
		WorldManager.vehicle.flush_wear()
	if BookingManager.has_active_booking():
		BookingManager.cancel_booking()
	WorldManager.clear_world()
	_release_drive_actions()
	SaveManager.save_profile()
	_set_state(State.MENU)
	if get_tree().current_scene == null or get_tree().current_scene.scene_file_path != MENU_SCENE:
		get_tree().change_scene_to_file(MENU_SCENE)


func quit_to_desktop() -> void:
	_save_current_world_checkpoint()
	SaveManager.save_profile()
	get_tree().quit()


func _save_current_world_checkpoint() -> void:
	var scene := get_tree().current_scene
	if scene != null and scene.has_method("save_checkpoint"):
		scene.call("save_checkpoint")
