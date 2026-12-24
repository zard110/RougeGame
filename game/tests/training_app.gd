extends SceneTree

# Exercise actual menu navigation, key mapping and browser input. The only
# journey files written by this test are under work/flow-app.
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
var base := "res://../work/flow-app/%d-%d/"%[OS.get_process_id(),Time.get_ticks_usec()]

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

const ORDER := [0,1,4,2,3,5]

# Only use gameplay controls from here to the opening story.
func exercise(stage: int, close_early := false) -> bool:
	var index: int = ORDER[stage]
	var training = app.training
	var battle = app.battle
	var review: bool = app.reviewing
	if not check(app.state=="play" and training and app.sim==training and training.lesson_index==index,
			"stage %d, lesson %d"%[stage,index]): return false
	if index==5:
		check(training.gates.size()==1 and training.reviewing==review,"single flag with correct destination")
	match index:
		0,5:
			key(KEY_D)
			for i in 150:
				tick()
				if training.phase==1: break
			key(KEY_D,false)
			if index==5:
				tap(KEY_E)
			else:
				var attack := OS.find_keycode_from_string(app.settings.keys.attack)
				key(attack)
				for i in 100:
					tick()
					if training.complete: break
				key(attack,false)
		1:
			tick(48)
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
				if i<2: tick(90)
		4: tap(KEY_Q)
	for i in 180:
		if training.complete: break
		tick()
	if not check(training.complete,"complete "+str(stage+1)): return false
	if index==5:
		check(training.route.is_empty() and training.upgrades.is_empty(),"first route choice belongs to the campaign")
	if not review:
		check(app.profile.lesson_done(index) and app.profile.data.intro_step==stage+1,"save continuous progress")
	if close_early: return true
	var duration: int = app.feedback_duration()
	var start_time: float = battle.time
	var stats: Dictionary = training.stats.duplicate(true)
	var saved: Dictionary = app.profile.data.duplicate(true)
	var effect: String = {0:"slash",2:"recall",4:"heal"}.get(index,"")
	tick()
	if effect:
		check(training.effects.any(func(fx): return fx.kind==effect and fx.life==fx.max_life-1),
			"play final "+effect+" animation")
	key(KEY_D)
	key(KEY_SPACE)
	tick(duration-2)
	check(app.state=="play" and training.effects.is_empty() and is_equal_approx(battle.time,start_time+(duration-1)/60.0),
		"let the last action finish")
	check(training.stats==stats and app.profile.data==saved,"no extra input or saves during feedback")
	tick()
	check(app.held.is_empty() and app.pulses.is_empty(),"no held inputs across transition")
	key(KEY_D,false)
	key(KEY_SPACE,false)
	if stage<ORDER.size()-1:
		return check(app.state=="play" and app.training==training and app.battle==battle and app.intro_stage()==stage+1,
				"continue automatically in the same scene")
	return check(app.state==("title" if review else "story") and not app.training,"leave practice automatically")

func new_player() -> void:
	launch(base+"new")
	check(app.entries[app.focus]=="启程" and "重温教学" not in app.entries,"one entry for a new player")
	tap(KEY_ENTER)
	if not check(app.state=="play" and app.training,"single confirmation starts movement"): return
	tick(360)
	check(app.intro_stage()==0 and app.training.phase==0 and not app.training.complete,"idle never advances")
	for stage in ORDER.size():
		if not exercise(stage): return
	var d = app.profile.data
	check(d.lessons==63 and d.runs==0 and d.serial==1 and d.active.id==1 and d.styles==["裂甲"],
		"training starts exactly one campaign without unlocks")
	check(app.page==0 and app.sim.room==1 and app.sim.player.style=="裂甲" and app.sim.player.flasks==3
			and app.sim.upgrades.is_empty() and app.sim.stats.kills==0,"clean campaign start after flag")
	for i in 1500:
		if app.state!="story": break
		tick()
	check(app.state=="play" and app.sim.tick==0 and app.sim.dart.is_empty(),"automatic story leads to combat")
	launch(base+"new")
	check(app.entries[0]=="继续旅程","campaign resume takes priority")
	click(1)
	check(app.state=="styles","normal style selection after onboarding")

func interruptions() -> void:
	var folder := base+"partial"
	launch(folder)
	app.web = Web.new()
	app.web.app = app
	app.web.shell = Shell.new()
	app.web._command(["touch",1,0])
	click(0)
	tick()
	check(app.web.shell.hud.get("academy")=="move" and app.web.shell.hud.stage==0,"touch prompt for movement")
	app.web._command(["move",1,0])
	tick(12)
	app.web._command(["blur",1,0])
	var frozen: Dictionary = app.sim.snapshot()
	tick(96)
	check(app.state=="pause" and app.held.is_empty() and app.sim.snapshot()==frozen,"blur freezes and clears touch")
	app.web._command(["focus",1,0])
	click(0)
	tick()
	check(app.sim.player.pos==frozen.player.pos,"resuming does not replay touch movement")
	app.web._command(["pause",1,0])
	click(1)
	check(app.training.tick==0 and app.held.is_empty(),"retry current stage")
	app.web._command(["pause",1,0])
	click(5)
	check(app.entries[0]=="继续入门" and app.profile.data.serial==0,"exit first stage without starting campaign")
	launch(folder)
	if not check(app.entries[0]=="继续入门","first step persists across refresh"): return
	click(0)
	tap(KEY_ESCAPE)
	click(3)
	check(app.state=="guide","manual still available")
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
	check(app.sim.stats.slashes==0 and app.settings.keys.attack=="X","respect rebound attack")
	if not exercise(0): return
	launch(folder)
	click(0)
	check(app.training.lesson_index==1 and app.settings.keys.attack=="X","resume dodge with remapped keys")
	tap(KEY_ESCAPE)
	click(2)
	check(app.state=="story" and not app.training and app.profile.data.lessons==1 and app.profile.data.serial==1,
		"skip directly into campaign without claiming other exercises")

func old_checklist() -> void:
	var folder := base+"legacy"
	var old := Profile.new()
	old.open(folder)
	old.data.erase("intro_step")
	old.data.lessons = 1<<4
	old.commit()
	launch(folder)
	click(0)
	if not exercise(0) or not exercise(1): return
	launch(folder)
	click(0)
	if not check(app.training.lesson_index==4,"old out-of-order potion flag cannot skip the new potion step"): return
	app.web = Web.new()
	app.web.app = app
	app.web.shell = Shell.new()
	app.web._command(["touch",1,0])
	tick()
	check(app.web.shell.hud.stage==2 and app.web.shell.hud.lesson==4 and app.web.shell.hud.ready,
		"web reports sequence and legacy lesson identities")
	app.web._command(["potion",1,0])
	tick()
	check(app.web.shell.hud.complete,"touch completion shown")
	app.shutdown()
	launch(folder)
	click(0)
	check(app.training.lesson_index==2,"refresh during feedback resumes at next prompt")
	old = Profile.new()
	old.open(base+"ending")
	old.data.lessons = 31
	old.data.erase("intro_step")
	old.commit()
	launch(base+"ending")
	click(0)
	if not exercise(5,true): return
	launch(base+"ending")
	click(0)
	check(app.state=="story" and app.profile.data.serial==1,"refresh on final feedback continues into story")

func existing_player() -> void:
	var folder := base+"returning"
	var old := Profile.new()
	old.open(folder)
	old.data.erase("lessons")
	old.data.erase("intro_step")
	old.data.serial = 1
	var run := Sim.new()
	run.start(42,"裂甲")
	old.remember(run.title,run.story())
	old.checkpoint(run,1,1)
	launch(folder)
	if not check(app.entries[0]=="继续旅程" and app.entries[2]=="重温教学","load older checkpoint"): return
	var original: Dictionary = app.profile.data.duplicate(true)
	click(2)
	tap(KEY_ESCAPE)
	click(2)
	check(app.state=="title" and app.profile.data==original,"skip review without saving")
	click(2)
	for stage in ORDER.size():
		if not exercise(stage): return
	check(app.profile.data==original,"full review leaves checkpoint and profile unchanged")
	launch(folder)
	click(0)
	check(app.state=="story" and app.page==1 and app.sim.snapshot()==run.snapshot() and not app.training,
		"resume exact campaign checkpoint after review")

func run() -> void:
	new_player()
	interruptions()
	old_checklist()
	existing_player()
	if failed: printerr("TRAINING_APP_FAILED ",failed)
	else: print("TRAINING_APP_OK")
	quit(1 if failed else 0)
