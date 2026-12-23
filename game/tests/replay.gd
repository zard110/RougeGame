extends RefCounted

# Only the editor loads this driver. Seek with real deterministic inputs.
const Bot = preload("res://tests/bot.gd")
var app
var bot := Bot.new()
var target := ""
var ready := false
var ef := false
var folder := ""
var out := ""
var options := {}
var room := 1
var offset := 0
var route := "000000"
var driver := "full"
var style := "裂甲"
var seed_value := 42
var frames := 1
var frame := 0
var waiting := false
var audible := false
var headless := false
var log_file: FileAccess
var last_state := ""
var benchmark := 0
var intervals := PackedInt64Array()
var last_draw := 0
var warmup := 30
var demo := false
var choice_frames := 0
var held_frames := 0
var draining := false

func configure(root, args: PackedStringArray) -> bool:
	app = root
	for arg in args:
		var pair := arg.trim_prefix("--").split("=",true,1)
		if pair.size()==2: options[pair[0]] = pair[1]
	ef = options.has("ef-case")
	target = options.get("ef-case",options.get("capture",""))
	if target == "": return false
	room = int(options.get("room",4 if target=="boss" else 1))
	offset = int(options.get("offset",0))
	route = options.get("route",route)
	driver = options.get("driver",driver)
	seed_value = int(options.get("seed",42))
	style = options.get("style",style)
	benchmark = int(options.get("benchmark",0))
	frames = maxi(int(options.get("frames",1)),1)
	demo = options.get("demo-intro","0")=="1"
	choice_frames = maxi(0,roundi(60*float(options.get("choice-sec","0"))))
	headless = DisplayServer.get_name()=="headless"
	out = ProjectSettings.globalize_path(options.get("out","res://../work/replay-"+str(OS.get_process_id()))).simplify_path()
	folder = out.path_join("test-"+str(OS.get_process_id())+"-"+str(Time.get_ticks_usec()))
	return true

func fail(msg: String) -> void:
	ready = false
	printerr("REPLAY_FAILED ",target," ",msg)
	if not ef: app.get_tree().quit(2)

func start() -> void:
	if not out.is_absolute_path() or DirAccess.make_dir_recursive_absolute(folder)!=OK:
		fail("output must be a writable absolute path")
		return
	log_file = FileAccess.open(out.path_join("replay.jsonl"),FileAccess.WRITE)
	if not log_file:
		fail("log unavailable")
		return
	log_file.store_line(JSON.stringify({"options":options,"profile":folder,"display":DisplayServer.get_name()}))
	app.settings.low_fx = options.get("low-fx","0")=="1"
	if demo and (style!="裂甲" or benchmark>0):
		fail("intro uses the first unlocked style")
		return
	match "title" if demo else target:
		"title","styles","settings","bindings","records","guide": app.change("title" if demo else target)
		"academy": app.change("academy")
		"training":
			var lesson := int(options.get("lesson",1))-1
			if lesson<0 or lesson>=app.Training.TITLES.size():
				fail("invalid lesson")
				return
			app.start_lesson(lesson)
			for i in offset: app.step({},false)
			app.battle.present(app.sim,app.settings)
			if options.get("pause","0")=="1": app.change("pause")
		"pause","archive","story","combat","hud","boss","choice","win","loss","ending","continue","confirm":
			app.begin(style,seed_value)
			if not app.sim:
				fail("cannot start")
				return
			if not seek():
				fail("unreachable at tick "+str(app.sim.tick)+" "+app.sim.mode)
				return
			if target=="hud": stress_hud()
			app.battle.present(app.sim,app.settings)
			match target:
				"pause","archive": app.change(target)
				"continue","confirm":
					app.save_run()
					app.change("title")
					if target=="confirm": app.change("confirm")
		_:
			fail("unknown target")
			return
	if benchmark > 0:
		if headless or ef or target=="hud" or "--fixed-fps" in OS.get_cmdline_args():
			fail("benchmark requires realtime rendering")
			return
		RenderingServer.frame_post_draw.connect(sample)
	ready = true
	audible = true
	app.menu.queue_redraw()
	record({})

func seek() -> bool:
	for i in 180000:
		var s = app.sim
		if app.state=="story":
			if (target=="story" and s.room==room) or (target=="ending" and s.mode=="win"):
				app.page = clampi(int(options.get("page",0)),0,app.lines.size()-1)
				return true
			app.advance(true)
		if app.state=="result": return s.mode==target
		if target in ["pause","archive","combat","continue","confirm","boss","choice","hud"] and s.room==room:
			if target=="boss" and not s.is_boss(): return false
			if target=="choice":
				if s.mode=="choice": return true
			elif s.room_tick>=offset: return s.mode=="combat"
		app.step(actions(),false)
	return false

func actions() -> Dictionary:
	if app.training: return {}
	if target=="loss" and app.sim.room>=room: return {}
	if driver=="idle": return {}
	var result := bot.input(app.sim,route,driver)
	# The bot requests E on even ticks. Once stopped, stay put on odd ticks too.
	if ready and choice_frames>0 and (held_frames>0 or result.get("interact",false)):
		if held_frames < choice_frames:
			held_frames += 1
			return {}
		held_frames = 0
		return {"interact":true}
	return result

func record(a: Dictionary) -> void:
	var d := {"frame":frame,"state":app.state,"actions":a}
	if app.state=="story": d.page = app.page
	if app.training:
		d.merge({"lesson":app.training.lesson_index+1,"phase":app.training.phase,"complete":app.training.complete})
	if app.sim:
		var s = app.sim
		d.merge({"mode":s.mode,"room":s.room,"tick":s.tick,"room_tick":s.room_tick,"hp":s.player.hp,
			"route":s.route,"stats":s.stats,"upgrades":s.upgrades,"seed":s.seed_value})
	var key: String = app.state+str(d.get("room",""))+d.get("mode","")
	if key!=last_state:
		print("REPLAY_STATE ",JSON.stringify(d))
		last_state = key
	log_file.store_line(JSON.stringify(d))

func advance() -> void:
	if not ready or waiting or ef: return
	if benchmark>0:
		if app.state=="play": app.step(actions())
		elif app.state=="story": app.advance(true)
		elif app.state=="result": fail("run ended before sampling completed")
		return
	# Movie Maker advances its mixer only when a frame is encoded.
	if options.get("movie-only","0")=="1" and frame==maxi(0,frames-4) and app.sound:
		draining = true
		audible = false
		app.sound.stop_all()
	if frame>0 and target!="hud":
		var a := {}
		if demo and frame in [90,180]:
			if frame==90: app.select_item(app.entries.find("启程"))
			app.accept()
			a = {"menu_confirm":true}
		elif app.state=="play":
			a = actions()
			app.step(a)
		elif app.can_practice() and options.get("lesson","0")=="1":
			if (app.lesson==0 and app.elapsed>=0.42) or (app.lesson==1 and app.elapsed>=1.53):
				app.practice()
				a = {"practice":app.settings.keys.dart}
		elif app.state=="story" and app.elapsed>=float(options.get("story-sec","2.5")):
			app.advance()
		record(a)
	if not headless and options.get("movie-only","0")!="1":
		waiting = true
		await RenderingServer.frame_post_draw
		var image: Image = app.get_viewport().get_texture().get_image()
		if not image or image.is_empty() or image.save_png(out.path_join("frame%05d.png"%frame))!=OK:
			fail("failed to save frame")
			return
		waiting = false
	frame += 1
	if frame>=frames:
		log_file.close()
		print("REPLAY_OK target=",target," frames=",frame," out=",out)
		ready = false
		app.get_tree().quit()

func stress_hud() -> void:
	# Artificial fixture. Never use this to establish combat or route completion.
	var s = app.sim
	s.player.merge({"hp":12,"flasks":int(options.get("flasks",1)),"max_flasks":5,
		"dash_cd":60,"skill_cd":360,"dart_cd":45,"flask_cd":40,"pos":Vector2(640,621)},true)
	for i in mini(s.enemies.size(),2):
		var e = s.enemies[i]
		e.pos = Vector2(539,550) if i==0 else Vector2(927,430)
		e.target = Vector2(606,589) if i==0 else Vector2(601,614)
		e.shape = "circle" if i==0 else "line"
		e.windup = 13
		e.windup_max = 40
		e.reach = 92 if i==0 else 33
		e.move = "横扫" if i==0 else "突刺"
	print("HUD_FIXTURE_ONLY ",JSON.stringify(s.player))

func sample() -> void:
	if not ready: return
	var now := Time.get_ticks_usec()
	if warmup>0: warmup -= 1
	else: intervals.append(now-last_draw)
	last_draw = now
	if intervals.size()<benchmark: return
	intervals.sort()
	var total := 0
	for elapsed in intervals: total += elapsed
	var report := {"frames":intervals.size(),"fps":1000000.0*intervals.size()/total,
		"p95_ms":intervals[floori(intervals.size()*.95)]*.001,
		"p99_ms":intervals[floori(intervals.size()*.99)]*.001,"max_ms":intervals[-1]*.001,
		"size":str(app.get_window().size),"gpu":RenderingServer.get_video_adapter_name(),
		"vsync":DisplayServer.window_get_vsync_mode(),"low_fx":app.settings.low_fx,
		"warmup_frames":30,"room_at_finish":app.sim.room if app.sim else 0}
	print("BENCHMARK_OK ",JSON.stringify(report))
	log_file.store_line(JSON.stringify(report))
	log_file.close()
	ready = false
	app.get_tree().quit()
