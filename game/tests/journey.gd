extends SceneTree

# Drive the real launch flow, including save/restore in every room.
const Profile = preload("res://app/profile.gd")
const Main = preload("res://app/main.gd")
const Bot = preload("res://tests/bot.gd")

class Isolated extends Profile:
	func open(_folder: String) -> void:
		super.open("res://../work/journey-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()])

class Seeded extends Main:
	func begin(style: String, _seed_value: int, resume := false) -> void:
		super.begin(style,42,resume)

var app
var bot := Bot.new()
var failed := false
var room_ids := []

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> bool:
	if not ok:
		printerr("JOURNEY_FAILED ",label," state=",app.state)
		quit(1)
		failed = true
	return ok

func key(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	app._input(e)
	e.pressed = false
	app._input(e)

func choose(label: String) -> bool:
	if not check(label in app.entries,"missing "+label): return false
	for i in app.entries.size():
		if app.entries[app.focus]==label: break
		key(KEY_DOWN)
	key(KEY_ENTER)
	return true

func new_style(style: String) -> bool:
	if not choose(style): return false
	if not check(app.state=="story","opening story"): return false
	key(KEY_ESCAPE)
	return check(app.state=="play" and app.sim.player.style==style and app.sim.upgrades.is_empty(),"new run "+style)

func run() -> void:
	app = Seeded.new()
	app.profile = Isolated.new()
	# Test a player who completed the 1.3 tutorial and can choose a style.
	app.profile.data.lessons = 63
	root.add_child(app)
	app.set_physics_process(false)
	print("PROFILE ",app.profile.path)
	if not choose("启程") or not choose("牵引"): return
	if not check(app.state=="styles" and app.sim==null,"lock"): return
	if not new_style("裂甲"): return
	var first_id: int = app.run_id
	for i in 120000:
		if app.state=="story":
			if app.story_end=="result":
				print("ENDING ",app.story_title)
				while app.state=="story": key(KEY_ENTER)
				break
			key(KEY_ESCAPE)
		if app.state=="result": break
		if not check(app.state=="play","unexpected interruption"): return
		if app.sim.room>room_ids.size():
			var track:String = "duel" if app.sim.is_boss() else ["road_theme","mill_theme","sky_theme"][app.sim.chapter-1]
			if not check(app.sound.current==track,"room music"): return
			room_ids.append(app.sim.room_id)
			print("ROOM ",app.sim.room," ",app.sim.title," at ",app.sim.tick," hp=",app.sim.player.hp)
			var exact = app.sim.snapshot()
			key(KEY_ESCAPE)
			if not choose("保存并返回标题") or not choose("继续旅程"): return
			if not check(app.run_id==first_id and app.state=="play" and app.sim.snapshot()==exact,"suspended run"): return
		app.step(bot.input(app.sim,"000000","full"),false)
	if not check(app.state=="result" and app.sim.mode=="win" and room_ids.size()==12,"victory"): return
	if not check(app.sound.current=="theme","victory music"): return
	var d = app.profile.data
	print("VICTORY ",JSON.stringify(app.sim.stats)," rooms=",room_ids," stories=",d.stories.size())
	if not check(d.runs==1 and d.wins==1 and d.active.is_empty() and d.styles.size()==3,"settlement"): return
	if not choose("战绩与流派") or not choose("返回"): return
	if not check(app.state=="result","back to result"): return
	if not choose("再次启程") or not new_style("牵引"): return
	if not check(app.run_id>first_id,"retry ID"): return
	for i in 9000:
		if app.state!="play": break
		app.step({},false)
	if not check(app.state=="result" and app.sim.mode=="loss" and d.runs==2 and d.wins==1,"loss"): return
	if not choose("再次启程") or not new_style("回旋"): return
	key(KEY_ESCAPE)
	if not choose("保存并返回标题") or not choose("故事回看") or not choose("风回大漠"): return
	if not check(app.state=="story" and app.story_end=="archive","review ending"): return
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	if not choose("继续旅程"): return
	if not check(app.sim.player.style=="回旋" and app.run_id==first_id+2 and d.runs==2,"resume after review"): return
	print("JOURNEY_OK")
	quit()
