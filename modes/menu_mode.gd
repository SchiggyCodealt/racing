extends Node
## menu_mode.gd (main.js menuMode)
## ------------------------------------------------------------------
## The menu: the interface's MainMenu (ui/main_menu.gd) over the 3D world, where the picked car drives round
## the picked track (modes/menu_drive.gd). The menu reads its own keys and pad presses (it polls the app's
## GameInput while it shows) and talks to the app through its signals (game/app.gd); picking another track
## builds it on a worker thread while the menu shows its photo, so nothing hitches. Pages that cover the
## whole world (the car page, the garage, the cups, the AI lab) stop the drive.

const MenuDrive := preload("res://modes/menu_drive.gd")

var app: GameApp
var drive: MenuDrive = null


func setup(p_app: GameApp) -> void:
	app = p_app
	name = "MenuMode"


func enter() -> void:
	# the background shows the picked track (a race or training may have left another one)
	app.show_track_async(app.tracks[app.selected_track])
	drive = MenuDrive.new()
	app.world.add_child(drive)
	drive.camera.make_current()


func exit() -> void:
	if drive != null:
		drive.queue_free()
		drive = null


func update(dt: float) -> void:
	if drive == null or app.ui.menu.covers_world:
		return
	drive.show_car(app.world.track, UiData.picked_car())
	drive.update(dt)
