extends SceneTree

# Exercise actual menu navigation, key mapping and browser input. The only
# journey files written by this test are under work/academy-app.
const Main = preload("res://app/main.gd")
const Profile = preload("res://app/profile.gd")
const Sim = preload("res://sim/run.gd")
const Web = preload("res://app/web.gd")

class Isolated extends Profile:
	var folder: String
	func open(_folder: String) -> void:
		super.open(folder)

class Shell:
	var hud := {}
	func state(_screen, _mode, _practice, _mute, _saved, payload) -> void:
		hud = JSON.parse_string(payload) if payload else {}

var app
var failed := 0
var base := "res://../work/academy-app/%d-%d/"%[OS.get_process_id(),Time.get_ticks_usec()]

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> bool:
	if not ok:
		failed += 1
		printerr("FAIL ",label," in ",app.state)
	else: print("PASS ",label)
	return ok

func launch(folder: String) -> void:
	if app: app.free()
	app = Main.new()
	app.profile = Isolated.new()
	app.profile.folder = folder
	root.add_child(app)
	app.set_physics_process(false)

func key(code: Key, pressed := true) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = pressed
	app._input(e)

func tap(code: Key) -> void:
	key(code)
	key(code,false)

func tick(count := 1) -> void:
	for i in count: app._physics_process(1.0/60.0)

func click(index: int) -> void:
	if app.touch_ui:
		var touch := InputEventScreenTouch.new()
		touch.position = app.menu.boxes[index].get_center()
		touch.pressed = true
		app._input(touch)
		touch.pressed = false
		app._input(touch)
		return
	var e := InputEventMouseButton.new()
	e.position = app.menu.boxes[index].get_center()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	app._input(e)
	e.pressed = false
	app._input(e)

func exercise(index: int) -> bool:
	if not check(app.state=="play" and app.training==app.sim and app.training.lesson_index==index,
			"start "+str(index+1)): return false
	match index:
		0:
			key(KEY_D)
			for i in 120:
				tick()
				if app.training.phase==1: break
			key(KEY_D,false)
			tap(KEY_ESCAPE)
			click(3)
			check(app.state=="guide","open manual while practicing")
			tap(KEY_ESCAPE)
			click(4)
			click(3)
			click(4)
			tap(KEY_X)
			tap(KEY_ESCAPE)
			tap(KEY_ESCAPE)
			tap(KEY_ESCAPE)
			key(KEY_J)
			tick(36)
			key(KEY_J,false)
			check(app.sim.stats.slashes==0,"old binding has no effect")
			key(KEY_X)
			for i in 100:
				tick()
				if app.training.complete: break
			key(KEY_X,false)
		1:
			tap(KEY_SPACE)
		2:
			for i in 2:
				var e := InputEventMouseButton.new()
				e.position = app.sim.enemies[0].pos
				e.button_index = MOUSE_BUTTON_RIGHT
				e.pressed = true
				app._input(e)
				e.pressed = false
				app._input(e)
				if i==0: tick(20)
		3:
			for i in 3:
				tap(KEY_L)
				if i<2: tick(60)
		4: tap(KEY_Q)
		5:
			key(KEY_D)
			for i in 150:
				tick()
				if app.training.phase==1: break
			key(KEY_D,false)
			tap(KEY_E)
	for i in 180:
		if app.training.complete: break
		tick()
	if not check(app.training.complete and app.profile.lesson_done(index),"complete "+str(index+1)): return false
	var start_time: float = app.battle.time
	var stats: Dictionary = app.sim.stats.duplicate(true)
	var saved: Dictionary = app.profile.data.duplicate(true)
	var effect: String = {0:"slash",2:"recall",4:"heal"}.get(index,"")
	tick()
	if effect:
		check(app.sim.effects.any(func(fx): return fx.kind==effect and fx.life==fx.max_life-1),
			"play final "+effect+" animation")
	tick(52)
	check(app.state=="play" and app.sim.effects.is_empty() and is_equal_approx(app.battle.time,start_time+53.0/60),
		"finish effects before menu")
	tick()
	var result: Dictionary = app.sim.snapshot()
	tick(60)
	check(is_equal_approx(app.battle.time,start_time+54.0/60) and app.sim.snapshot()==result
			and app.sim.stats==stats and app.profile.data==saved,
		"completion menu freezes lesson and keeps campaign intact")
	return check(app.state=="graduated" and app.focus==0 and app.held.is_empty() and app.pulses.is_empty(),
		"graduated with clean input")

func new_player() -> void:
	launch(base+"new")
	check(app.entries[app.focus]=="新手教学","first launch suggests tutorials")
	tap(KEY_DOWN)
	tap(KEY_ENTER)
	check(app.state=="styles","skip directly to campaign")
	tap(KEY_ESCAPE)
	tap(KEY_ENTER)
	if not check(app.state=="academy" and app.entries.size()==7,"six selectable lessons"): return
	tap(KEY_RIGHT)
	tap(KEY_DOWN)
	check(app.focus==4,"navigate three-column menu")
	tap(KEY_UP)
	tap(KEY_LEFT)
	tap(KEY_ENTER)
	for i in 6:
		if not exercise(i): return
		if i==0:
			tap(KEY_ESCAPE)
			check(app.state=="academy" and app.focus==1,"select first unfinished lesson")
		tap(KEY_ENTER)
	check(app.state=="styles" and not app.training and not app.sim and not app.battle,"finish into styles")
	var d = app.profile.data
	check(d.runs==0 and d.active.is_empty() and d.styles==["裂甲"] and d.stories.is_empty() and d.serial==0,
		"practice does not unlock styles, record stories or start a run")
	launch(base+"new")
	check(app.profile.data.lessons==63 and app.settings.keys.attack=="X" and app.entries[app.focus]=="启程",
		"all lessons and keyboard settings persist")

func campaign_data() -> Dictionary:
	var data: Dictionary = app.profile.data.duplicate(true)
	data.erase("revision")
	data.erase("lessons")
	return data

func existing_player() -> void:
	var folder := base+"returning"
	var old := Profile.new()
	old.open(folder)
	old.data.erase("lessons")
	old.data.serial = 1
	var run := Sim.new()
	run.start(42,"裂甲")
	old.remember(run.title,run.story())
	old.checkpoint(run,1,1)
	launch(folder)
	if not check(app.entries[app.focus]=="继续旅程" and app.profile.data.lessons==0,"load older checkpoint"): return
	var original := campaign_data()
	app.web = Web.new()
	app.web.app = app
	app.web.shell = Shell.new()
	app.web._command(["touch",1,0])
	click(1)
	click(4)
	tick()
	check(app.web.shell.hud.get("academy")=="potion","web prompts for potion")
	app.web._command(["move",1,0])
	app.web._command(["attack",1,0])
	app.web._command(["blur",1,0])
	check(app.state=="pause" and app.held.is_empty() and app.profile.revision==1,"blur clears touch without saving")
	app.web._command(["focus",1,0])
	click(1)
	check(app.training.tick==0 and app.held.is_empty(),"restart resets practice")
	app.web._command(["pause",1,0])
	click(5)
	check(app.state=="title" and not app.sim and not app.training and campaign_data()==original,
		"exit unfinished practice without writing campaign")
	click(1)
	click(4)
	app.web._command(["potion",1,0])
	tick()
	check(app.web.shell.hud.get("complete",false) and app.profile.lesson_done(4),"touch completion saved before menu")
	app.shutdown()
	launch(folder)
	if not check(campaign_data()==original and app.profile.lesson_done(4),"refresh preserves entire run"): return
	click(1)
	check(app.focus==0 and app.first_unfinished()==0,"later lesson never locks earlier lessons")
	click(4)
	var revision: int = app.profile.revision
	if not exercise(4): return
	check(app.profile.revision==revision,"no duplicate save on repeat")
	click(1)
	tap(KEY_ESCAPE)
	click(2)
	check(app.state=="academy" and not app.training,"leave via pause and select lesson")
	click(5)
	if not exercise(5): return
	check(app.entries[app.focus]=="继续旅程" and campaign_data()==original,"graduation protects existing save")
	tap(KEY_ENTER)
	check(app.state=="story" and app.page==1 and app.sim.snapshot()==run.snapshot() and not app.training,
		"resume exact campaign checkpoint after practice")

func run() -> void:
	new_player()
	existing_player()
	if failed: printerr("TRAINING_APP_FAILED ",failed)
	else: print("TRAINING_APP_OK")
	quit(1 if failed else 0)
