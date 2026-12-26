extends "res://modes/play_mode.gd"
## watch_mode.gd (playMode.js with driver 'ai')
## ------------------------------------------------------------------
## Watch the AI: the AI drives a full race on the selected track in its network's car
## (opts.ai_car, in that car's colours), with its sensor rays drawn in the 3D view and its
## network drawn live in the HUD's Watch panel. It scores nothing; (v6.15) it uses nitro when its
## network says so, refilling its tank from clean gates as in training, and the HUD shows the tank. If it
## makes no progress for STUCK_TIME seconds (nose against a wall: walls don't bounce cars
## back), it is put back at its last checkpoint, standing, like a player pressing Enter, and
## the HUD says so. The results compare its time with your best with that car, and lead to a duel with it.
## setup(app, {track, net, ai_car, return_to, level, cap}) as play_mode.gd (the driver is always "ai";
## level / cap: watch an AI opponent level, sim/opponents.gd).

var rays: SensorRays = null
var _net_view := {}


func setup(p_app: GameApp, opts: Dictionary) -> void:
	var o := opts.duplicate()
	o.driver = "ai"
	o.ghost = false
	super(p_app, o)
	name = "WatchMode"


func _kind_text() -> String:
	return "Watching %s" % ai_name()


## Watching is over: race this AI yourself (with a car of your own, on an open track), or watch it again.
func result_buttons(s: Dictionary) -> Array:
	if return_to == Callable(app, "train"):
		return super(s)
	var again := {"id": "retry", "text": "Watch again", "codes": ["KeyR", "PadBack"]}
	var out: Array = [again]
	if UiData.owns_car(String(car_def.id)) and UiData.track_open(app.selected_track):
		out.push_front({"id": "race", "text": "Race it", "codes": ["KeyN", "PadX"]})
	out[0].also = out[0].codes
	out[0].codes = ["Enter", "PadA"]
	out.append({"id": "menu", "text": "Menu", "codes": ["Escape", "PadB"], "also": ["PadStart"]})
	return out


func _on_action(id: String) -> void:
	if id == "race":
		app.play("human", true)
	else:
		super(id)


func _enter_view() -> void:
	ai = AiLink.driver(net, cap, track, car.spec) # (an AI opponent level drives with its speed cap)
	rays = SensorRays.new()
	app.world.add_child(rays)
	app.ui.hud.show_watch(true, "What the AI thinks")


func _exit_view() -> void:
	if rays != null and is_instance_valid(rays):
		rays.queue_free()
	app.ui.hud.show_watch(false)


func _drive(_dt: float) -> Car.Controls:
	return ai.call("drive", track, car, race)


## Put the AI back at its last checkpoint when it is stuck (standing, like a respawn).
func _watchdog() -> void:
	if is_stuck(watch, car, race):
		respawn(true)
		ai_note = 2.5


func _render_view(view: CarEffects.Pose) -> void:
	rays.visible = phase != "countdown"
	rays.update(view, ai.get("rays"), AiLink.sensor_range())
	if _net_view.is_empty():
		var sizes: Array = []
		for n: int in net.get("sizes"):
			sizes.append(n)
		_net_view = {"sizes": sizes, "weights": net.get("weights"), "acts": net.get("acts")}
	app.ui.hud.watch_net(_net_view)
