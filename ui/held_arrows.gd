class_name HeldArrows
extends RefCounted
## held_arrows.gd (v7.2.0): an arrow key (or W A S D) held down goes on moving, in the menu and in the pages over a
## race: after AFTER s, then every EVERY s. A key that is down already when a page opens means nothing there until
## it was let go: whoever pauses with ↑ down was accelerating. (The gamepad's stick and d-pad:
## ui/menu_input.gd `hold_back`.)
##   held.wait_for_release()     a page opens, or something else has the keys
##   held.step(dt) -> String     every frame: the direction to go on in now, "" none

const AFTER := 0.36
const EVERY := 0.085
const KEYS := {"left": [KEY_LEFT, KEY_A], "right": [KEY_RIGHT, KEY_D], "up": [KEY_UP, KEY_W], "down": [KEY_DOWN, KEY_S]}

var _old := {}      # the keys down since before the page opened
var _dir := ""
var _for := 0.0


func wait_for_release() -> void:
	for d: String in KEYS:
		for k: Key in KEYS[d]:
			if Input.is_physical_key_pressed(k):
				_old[k] = true
	_dir = ""
	_for = 0.0


func step(dt: float) -> String:
	var dir := ""
	for d: String in KEYS:
		for k: Key in KEYS[d]:
			if not Input.is_physical_key_pressed(k):
				_old.erase(k)
			elif not _old.has(k):
				dir = d
	if dir != _dir:
		_dir = dir
		_for = 0.0
	elif dir != "":
		_for += minf(dt, 0.05) # (a frame that hangs is no long press)
		if _for >= AFTER:
			_for -= EVERY
			return dir
	return ""
