extends SceneTree

const Profile = preload("res://app/profile.gd")
const Main = preload("res://app/main.gd")
const Sim = preload("res://sim/run.gd")
const Bot = preload("res://tests/bot.gd")

class Isolated extends Profile:
	func open(_folder: String) -> void:
		super.open("res://../work/test-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()])

var app
var count := 0
var errors := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, item: String) -> void:
	count += 1
	if ok: print("PASS ",item)
	else:
		errors += 1
		printerr("FAIL ",item)

func key(code: Key, press := true) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = press
	app._input(e)

func choose(label: String) -> void:
	var i: int = app.entries.find(label)
	if i<0:
		check(false,"Missing "+label+" in "+app.state)
		return
	app.select_item(i)
	key(KEY_ENTER)

func menus() -> void:
	var origin: String = app.state
	choose("设置")
	key(KEY_LEFT)
	var before: bool = app.settings.low_fx
	choose("低特效")
	check(before!=app.settings.low_fx, origin+" low effects")
	choose("按键设置")
	choose("连斩")
	key(KEY_X)
	check(app.settings.keys.attack=="X",origin+" rebind")
	key(KEY_ENTER)
	key(KEY_K)
	check(app.settings.keys.dart=="X" and app.settings.keys.attack=="K",origin+" swap")
	key(KEY_ESCAPE)
	check(app.state=="settings",origin+" leave bindings")
	choose("恢复默认")
	key(KEY_ESCAPE)
	check(app.state==origin and app.settings.keys.attack=="J",origin+" return")
	for i in 9: app.profile.remember(str(i),["甲","乙"])
	choose("故事回看")
	choose("下一页")
	check(app.archive_page==1,origin+" page 2")
	app.select_item(1)
	key(KEY_ENTER)
	key(KEY_ENTER)
	check(app.state=="story" and app.page==1,origin+" story")
	key(KEY_ESCAPE)
	check(app.state=="archive" and app.focus==1 and app.archive_page==1,origin+" restore cursor")
	choose("上一页")
	key(KEY_ESCAPE)
	check(app.state==origin,origin+" archive return")

func journal() -> void:
	var p := Isolated.new()
	p.open("")
	var s := Sim.new()
	s.start(62,"裂甲")
	p.data.serial = 1
	p.checkpoint(s,1,0)
	s.step({})
	p.checkpoint(s,1,-1)
	var fresh := Profile.new()
	fresh.open(p.path.get_base_dir())
	check(fresh.revision==2 and fresh.data.active.snapshot.tick==1,"newest saved generation")
	var file := FileAccess.open(p.path+".0",FileAccess.WRITE)
	file.store_string("FFX1")
	file.close()
	var old := Profile.new()
	old.open(p.path.get_base_dir())
	check(old.revision==1 and old.data.active.snapshot.tick==0,"older generation if latest interrupted")
	for i in 3:
		p.data.serial = i+1
		s.mode = "loss"
		p.settle(s,i+1)
		p.settle(s,i+1)
		check(p.data.runs==i+1 and p.data.active.is_empty(),"settle once "+str(i+1))
	check("回旋" in p.data.styles and "牵引" not in p.data.styles,"three results unlock")
	p.data.serial = 4
	s.mode = "win"
	s.room = 12
	p.settle(s,4)
	fresh = Profile.new()
	fresh.open(p.path.get_base_dir())
	fresh.settle(s,4)
	check(fresh.data.wins==1 and fresh.data.runs==4 and fresh.data.styles.size()==3,"victory saved once")

func live() -> void:
	app.profile.data.active = {"snapshot":{},"id":1,"room":1,"style":"裂甲","title":"断铃驿"}
	app.change("title")
	choose("继续旅程")
	check(app.sim==null and app.state=="title" and app.flash_time>0,"invalid resume rejected")
	choose("启程")
	choose("裂甲")
	check(app.state=="confirm","protect existing save")
	choose("重新启程")
	if app.state!="story":
		check(false,"first story")
		return
	app.elapsed=90
	app._physics_process(1.0/60.0)
	check(app.page==1,"automatic story progress")
	var untouched = app.sim.snapshot()
	app.binding = "dart"
	app.rebind(KEY_X)
	key(KEY_K)
	check(app.lesson==0,"practice ignores old binding")
	key(KEY_X)
	check(app.lesson==1 and app.sim.snapshot()==untouched,"practice cast")
	app.elapsed = .5
	key(KEY_X)
	app.elapsed = 1.51
	app.tick_lesson()
	check(app.state=="play" and app.sim.snapshot()==untouched and app.controls().get("dart",false)==false,"practice opens combat without casting")
	app.binding = "dart"
	app.rebind(KEY_K)
	app.tell(app.sim.title,app.sim.story(),"play")
	key(KEY_ESCAPE)
	check(app.state=="play","skip story")
	key(KEY_J)
	var e := InputEventMouseMotion.new()
	e.position = Vector2(700,384)
	app._input(e)
	var actions: Dictionary = app.controls()
	check(actions.attack and actions.aim==Vector2.ZERO,"keyboard aim when cursor moves")
	key(KEY_J,false)
	app.step(actions)
	key(KEY_ESCAPE)
	var frozen = app.sim.snapshot()
	menus()
	check(app.sim.snapshot()==frozen,"pause protects combat")
	choose("保存并返回标题")
	choose("继续旅程")
	check(app.sim.snapshot()==frozen and app.state=="play","resume combat")
	var bot := Bot.new()
	for i in 5000:
		if app.state!="play" or app.sim.mode!="combat": break
		app.step(bot.input(app.sim),false)
	check(app.sim.mode=="choice","bot reaches route choice")
	var choice = app.sim.snapshot()
	app._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(app.state=="pause","focus loss pauses")
	choose("保存并返回标题")
	choose("继续旅程")
	check(app.sim.snapshot()==choice and app.sim.mode=="choice","resume route choice")

func run() -> void:
	app = Main.new()
	app.profile = Isolated.new()
	root.add_child(app)
	app.set_physics_process(false)
	print("PROFILE ",app.profile.path)
	journal()
	menus()
	live()
	if errors>0: printerr("APP_FAILED ",errors)
	else: print("APP_OK ",count)
	quit(1 if errors else 0)
