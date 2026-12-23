extends SceneTree

# Run the real control mapping and animation sampler without touching user saves.
const Main = preload("res://app/main.gd")
const Profile = preload("res://app/profile.gd")
const Replay = preload("res://tests/replay.gd")

class Isolated extends Profile:
	func open(_folder: String) -> void:
		super.open("res://../work/choice-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()])

var app
var replay := Replay.new()
var failures := {}
var phase := "clear"
var pose: Dictionary
var watched := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, reason: String) -> void:
	if not ok:
		reason = phase+" / "+reason
		failures[reason] = failures.get(reason,0) + 1

func key(code: Key, pressed: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = pressed
	app._input(e)

func hover(i: int) -> void:
	var mouse := InputEventMouseMotion.new()
	mouse.position = app.sim.gates[i%2].pos
	app._input(mouse)
	# The baseline does not bind a gamepad. Stick noise must not synthesize movement.
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_X
	stick.axis_value = -.025 if i%2==0 else .025
	app._input(stick)

func sample(a: Dictionary) -> void:
	app.step(a,false)
	var cast = app.battle.actors.painted
	cast.prepare(app.sim)
	pose = cast.poses[0]
	watched += 1

func face() -> int:
	return -1 if pose.xform.x.x<0.0 else 1

func settle() -> void:
	var p: Dictionary = app.sim.player
	var stop: Vector2 = p.pos
	var look: Vector2 = p.face
	var side := face()
	var frames := {}
	for i in 96:
		hover(i)
		sample(app.controls())
		check(stop==p.pos and look==p.face and side==face(),"hover moved or flipped the hero")
		frames[pose.region] = true
	check(frames.size()>1,"idle animation frozen")

func walk(code: Key, count: int) -> void:
	key(code,true)
	for i in count: sample(app.controls())
	key(code,false)

func manual() -> void:
	var p: Dictionary = app.sim.player
	var gate: Vector2 = app.sim.gates[0].pos
	phase = "settle"
	for i in 30: sample(app.controls())
	settle()
	phase = "approach"
	var dx: float = gate.x-p.pos.x
	var dy: float = gate.y-p.pos.y
	walk(KEY_D if dx>=0 else KEY_A,roundi(absf(dx)/5.2))
	walk(KEY_S if dy>=0 else KEY_W,roundi(absf(dy)/4.35))
	check(gate.distance_to(p.pos)<4,"missed flag")
	phase = "hover"
	settle()
	phase = "vertical"
	key(KEY_S,true)
	for i in 12:
		key(KEY_A,i%2==0)
		sample(app.controls())
		check(face()==-1,"vertical movement reversed the left-facing sprite")
	key(KEY_S,false)
	phase = "turn"
	for code in [KEY_D,KEY_A,KEY_D,KEY_A]:
		var before: float = p.pos.x
		walk(code,1)
		var wanted := 1 if code==KEY_D else -1
		check(face()==wanted and signf(p.pos.x-before)==wanted,"blocked an intentional turn")
	phase = "stop"
	settle()
	key(KEY_E,true)
	sample(app.controls())
	key(KEY_E,false)
	check(app.sim.room==2 and app.sim.route=="0" and app.sim.upgrades.size()==1,"manual reward")

func demo(wait: int) -> void:
	phase = "demo"
	replay.choice_frames = wait
	var anchor: Vector2
	var side: int
	var paused := 0
	for i in 480:
		var a := replay.actions()
		if (paused>0 or a.is_empty()) and not a.get("interact",false):
			if paused==0:
				anchor = app.sim.player.pos
				side = face()
			paused += 1
		sample(a)
		if app.sim.mode!="choice": break
		if paused>0:
			check(anchor==app.sim.player.pos and side==face(),"replay moved or flipped while waiting")
	check(paused==wait,"wrong wait duration")
	check(app.sim.room==2 and app.sim.route=="0" and app.sim.upgrades.size()==1,"replay reward")

func run() -> void:
	app = Main.new()
	app.profile = Isolated.new()
	root.add_child(app)
	app.set_physics_process(false)
	replay.app = app
	replay.ready = true
	for wait in [-1,120,59,0]:
		phase = "clear"
		app.begin("裂甲",42)
		app.advance(true)
		for i in 1200:
			sample(replay.bot.input(app.sim))
			if app.sim.mode!="combat": break
		if app.sim.mode!="choice" or app.sim.gates.size()!=2:
			printerr("CHOICE_FAILED first room")
			quit(1)
			return
		if wait<0: manual()
		else: demo(wait)
	print("CHOICE_OK " if failures.is_empty() else "CHOICE_FAILED ", watched," ticks ", failures)
	quit(0 if failures.is_empty() else 1)
