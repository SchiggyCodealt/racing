## leave.gd (v8.0): closes the game without hanging.
## ------------------------------------------------------------------
## Godot 4.7.2 can wait for ever while it closes: its worker threads must all find their queue empty at the same moment
## (WorkerThreadPool::exit_languages_threads), and a thread that looks while shaders still wait there to be compiled is
## never asked again. The realistic tracks have so many shaders that this happens. So: stop drawing (no new shaders),
## wait until the queue is empty, then quit. If that takes too long (LONGEST), the process ends itself; everything is
## saved the moment it changes, so nothing gets lost.
extends RefCounted

const LONGEST := 10.0      # s
const HIDE_AFTER := 0.25   # s: longer than this and the window goes away first


static func now(tree: SceneTree, code := 0) -> void:
	if tree.has_meta("leaving"):
		return
	tree.set_meta("leaving", true)
	RenderingServer.render_loop_enabled = false
	Engine.max_fps = 60
	var t0 := Time.get_ticks_msec()
	var hidden := false
	var empty := 0 # how often in a row the queue was found empty
	while empty < 2:
		# a task of low priority waits behind everything that is in the queue already
		var last := WorkerThreadPool.add_task(func() -> void: pass, false, "the last one in the queue")
		var frames := 0
		while not WorkerThreadPool.is_task_completed(last):
			await tree.process_frame
			frames += 1
			var s := (Time.get_ticks_msec() - t0) / 1000.0
			if s > HIDE_AFTER and not hidden and DisplayServer.get_name() != "headless":
				hidden = true
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MINIMIZED)
			if s > LONGEST:
				OS.kill(OS.get_process_id())
		WorkerThreadPool.wait_for_task_completion(last)
		empty = empty + 1 if frames <= 1 else 0
	tree.quit(code)
