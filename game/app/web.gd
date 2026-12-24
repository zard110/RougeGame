extends RefCounted

# Retain the JavaScript callback for the lifetime of the game. Only the web
# shell handles DOM events. Canvas coordinates and menus stay in Godot.
var app
var shell
var callback
var muted := false
var active := true
var last_state := []
var hud_tick := -1

func attach(game) -> void:
	app = game
	shell = JavaScriptBridge.get_interface("fufeng")
	if not shell: return
	app.profile.browser = shell
	callback = JavaScriptBridge.create_callback(_command)
	shell.bind(callback)

func _command(args: Array) -> void:
	var action: String = args[0]
	var x: float = args[1] if args.size()>1 else 0.0
	var pressed := x != 0
	match action:
		"touch":
			app.touch_ui = pressed
			if app.battle:
				app.battle.touch_ui = pressed
				app.battle.queue_redraw()
			app.clear_actions()
		"blur":
			active = false
			app.lose_focus()
		"focus": active = true
		"reset": app.clear_actions()
		"mute":
			if pressed:
				muted = not muted
				AudioServer.set_bus_mute(0,muted)
		"pause":
			if pressed and app.state == "play": app.change("pause")
		"move":
			if app.state != "play" or not active or (app.training and app.training.complete): return
			var stick := Vector2(x,args[2]).limit_length()
			app.held.stick = stick if stick.length() > 0.1 else Vector2.ZERO
		"attack","dart","skill","dash","potion","interact":
			if app.state != "play" or not active or (app.training and app.training.complete): return
			if action == "attack":
				if pressed: app.held.touch_attack = true
				else: app.held.erase("touch_attack")
			if not pressed: return
			app.mouse_aim = false
			app.pulses[action] = true

func publish() -> void:
	if not shell: return
	var mode: String = app.sim.mode if app.sim else ""
	var state := [app.state,mode,muted,app.profile.persistent,app.touch_ui]
	var hud := ""
	var lesson = app.training if app.state == "play" else null
	if lesson:
		state.append_array([lesson.lesson_index,lesson.phase,lesson.complete,lesson.prompt.goal,
			lesson.prompt.effect,lesson.prompt.ready,lesson.prompt.action])
	if lesson or (app.touch_ui and app.state == "play" and mode == "combat"):
		var tick: int = app.sim.tick
		if state == last_state and tick >= hud_tick and tick < hud_tick+6: return
		hud_tick = tick
		var p: Dictionary = app.sim.player
		var values := {
			"dart":ceilf(p.dart_cd/6.0)*.1, "skill":ceilf(p.skill_cd/6.0)*.1,
			"dash":ceilf(p.dash_cd/6.0)*.1, "potion":ceilf(p.flask_cd/6.0)*.1,
			"flasks":p.flasks, "thrown":not app.sim.dart.is_empty()
		}
		if lesson:
			values.merge({"academy":"" if lesson.complete else lesson.prompt.action,
				"lesson":lesson.lesson_index,"phase":lesson.phase,"complete":lesson.complete,
				"stage":app.intro_stage(),"reviewing":app.reviewing,"ready":lesson.prompt.ready,
				"learned":lesson.learned,
				"goal":lesson.prompt.goal,"effect":lesson.prompt.effect})
		hud = JSON.stringify(values)
	elif state == last_state:
		return
	last_state = state
	shell.state(app.state,mode,false,muted,app.profile.persistent,hud)
