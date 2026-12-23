extends Node2D

const Profile = preload("res://app/profile.gd")
const Menu = preload("res://ui/menu.gd")
const Training = preload("res://sim/training.gd")
const SIM_PATH = "res://sim/run.gd"
const VIEW_PATH = "res://view/battle_view.gd"
const AUDIO_PATH = "res://audio/sound.gd"
const END_TITLE = "风回大漠"
const KEY_LABELS = ["向左","向右","向上","向下","连斩","投镖／收镖","流派技","闪避","饮药","互动"]
var profile := Profile.new()
var settings: Dictionary
var menu := Menu.new()
var sim
var training
var feedback_ticks := 0
var battle
var sound
var test
var state := ""
var origin := "title"
var return_focus := 0
var focus := 0
var entries := []
var binding := ""
var pending_style := ""
var held := {}
var pulses := {}
var mouse_aim := false
var run_id := 0
var page := -1
var lesson := 0
var lesson_start := 0.0
var lesson_return := 0.0
var bell_rung := false
var lines := []
var story_title := ""
var story_end := "play"
var archive_page := 0
var archive_focus := 0
var unlocked := []
var elapsed := 0.0
var flash := ""
var flash_time := 0.0
var aiming := Vector2.ZERO
var key_names := {}
var web
var touch_ui := false

func _ready() -> void:
	get_tree().auto_accept_quit = false
	if OS.has_feature("web"):
		web = preload("res://app/web.gd").new()
		web.attach(self)
	if OS.has_feature("editor") and not OS.get_cmdline_user_args().is_empty():
		var test_path := "res://tests/replay.gd"
		if ResourceLoader.exists(test_path):
			test = load(test_path).new()
			if not test.configure(self,OS.get_cmdline_user_args()): test = null
	profile.open(test.folder if test else "user://")
	settings = profile.data.settings
	if ResourceLoader.exists(AUDIO_PATH):
		sound = load(AUDIO_PATH).new()
		add_child(sound)
	apply_settings()
	menu.app = self
	add_child(menu)
	change("title")
	if web: web.publish()
	if test: test.start()

func apply_settings() -> void:
	key_names.clear()
	for action in settings.keys:
		key_names[OS.find_keycode_from_string(settings.keys[action])] = action
	if sound: sound.set_volumes(settings.music, settings.sfx)

func cue(id: String) -> void:
	if sound and (not test or test.audible): sound.play_sfx(id)

func music(track: String) -> void:
	if sound and (not test or not test.draining): sound.play_music(track)

func note(msg: String) -> void:
	flash = msg
	flash_time = 2.5

func _notification(what: int) -> void:
	if not is_node_ready(): return
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		shutdown()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not test:
		lose_focus()

func lose_focus() -> void:
	clear_actions()
	if state == "play": change("pause")
	elif web and state == "story" and story_end == "play": save_run()

func shutdown() -> void:
	if web:
		lose_focus()
		return
	save_run()
	get_tree().quit()

func clear_actions() -> void:
	held.clear()
	pulses.clear()
	mouse_aim = false

func save_run() -> void:
	if sim and not training and sim.mode in ["combat","choice"]:
		profile.checkpoint(sim,run_id,page if state=="story" and story_end=="play" else -1)

func begin(style: String, seed_value: int, resume := false) -> void:
	if training: change("title")
	if not ResourceLoader.exists(SIM_PATH) or not ResourceLoader.exists(VIEW_PATH):
		note("关卡资源未就绪")
		return
	sim = load(SIM_PATH).new()
	if resume:
		run_id = profile.data.active.id
		if not sim.restore(profile.data.active.snapshot):
			sim = null
			note("续玩记录版本不兼容，请重新启程")
			return
	else:
		profile.data.serial += 1
		run_id = profile.data.serial
		sim.start(test.seed_value if test else seed_value, style)
	create_battle()
	load_room(profile.data.active.get("page",-1) if resume else 0)

func create_battle() -> void:
	if battle: battle.queue_free()
	battle = load(VIEW_PATH).new()
	battle.touch_ui = touch_ui
	add_child(battle)
	move_child(battle,0)

func first_unfinished() -> int:
	for i in Training.TITLES.size():
		if not profile.lesson_done(i): return i
	return -1

func start_lesson(index: int) -> void:
	run_id = 0
	feedback_ticks = 0
	training = Training.new()
	training.start_lesson(index)
	sim = training
	create_battle()
	music("battle")
	battle.present(sim,settings)
	change("play")

func load_room(index: int) -> void:
	music("boss" if sim.is_boss() else ["battle","mill","sky"][sim.chapter-1])
	battle.present(sim,settings)
	var script_lines: Array = sim.story()
	profile.remember(sim.title,script_lines)
	if index >= 0 and index < script_lines.size():
		tell(sim.title,script_lines,"play",index)
	else:
		change("play")
	save_run()

func tell(heading: String, text: Array, dest: String, index := 0) -> void:
	lesson = 0
	bell_rung = false
	story_title = heading
	lines = text
	story_end = dest
	page = index
	change("story")

func can_practice() -> bool:
	return state=="story" and page==1 and story_end=="play" and sim and sim.room==1 and profile.data.runs==0

func practice() -> void:
	if lesson==0:
		lesson_start = elapsed
		lesson = 1
		cue("cast")
	elif lesson==1:
		lesson = 2
		lesson_return = maxf(elapsed,lesson_start+0.42)
		cue("recall")

func tick_lesson() -> void:
	if not can_practice() or lesson!=2: return
	if elapsed>=lesson_return and not bell_rung:
		cue("choice")
		bell_rung = true
	if elapsed>=lesson_return+0.95: advance()

func story_duration() -> float:
	if can_practice() and lesson>0: return maxf(8.0,maxf(lesson_start+5.0,lesson_return+1.0))
	return maxf(6.0,lines[page].length()*0.22)

func advance(skip := false) -> void:
	if skip or page + 1 >= lines.size():
		page = -1
		change(story_end,archive_focus if story_end=="archive" else 0)
		if state == "play": save_run()
	else:
		page += 1
		elapsed = 0

func step(actions: Dictionary, present := true) -> void:
	# Lessons use the same controls and view, but never advance or settle a run.
	if training and training.complete:
		training.advance_feedback()
		if present: battle.present(sim,settings)
		feedback_ticks += 1
		if feedback_ticks >= 54: change("graduated")
		return
	var room_before: int = sim.room
	var old_mode: String = sim.mode
	sim.step(actions)
	if present:
		for ev in sim.events: cue(ev.type)
	if training:
		if training.complete:
			profile.finish_lesson(training.lesson_index)
			clear_actions()
		if present: battle.present(sim,settings)
	elif sim.mode in ["win","loss"]:
		music("title")
		battle.present(sim,settings)
		var ending: Array = sim.ending() if sim.mode == "win" else []
		profile.remember(END_TITLE,ending)
		unlocked = profile.settle(sim,run_id)
		if ending.is_empty(): change("result")
		else: tell(END_TITLE, ending, "result")
	elif sim.room != room_before:
		load_room(0)
	else:
		if old_mode != sim.mode: save_run()
		if present: battle.present(sim,settings)

func change(next: String, cursor := -1) -> void:
	if next in ["settings","archive","records","guide"]:
		if state in ["title","pause","result"]:
			origin = state
			return_focus = focus
			if next == "archive": archive_page = 0
	if next in ["title","academy"] or (training and next=="styles"):
		if battle:
			battle.queue_free()
			battle = null
		sim = null
		training = null
		music("title")
	if next == "pause": save_run()
	state = next
	elapsed = 0
	flash_time = 0
	clear_actions()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	binding = ""
	match state:
		"title":
			entries = ["新手教学","启程","战绩与流派","故事回看","设置"]
			if not web: entries.append("退出游戏")
			if not profile.data.active.is_empty(): entries.push_front("继续旅程")
			elif cursor<0 and (profile.data.runs>0 or first_unfinished()<0): cursor = entries.find("启程")
		"academy":
			entries = Training.TITLES + ["返回标题"]
			if cursor<0: cursor = first_unfinished()
		"graduated":
			var primary := "下一课"
			if training.lesson_index+1==Training.TITLES.size():
				primary = "启程" if profile.data.active.is_empty() else "继续旅程"
			entries = [primary,"重新练习","教学选关","返回标题"]
		"styles": entries = ["裂甲","牵引","回旋","返回"]
		"pause":
			if training: entries = ["继续练习","重新练习","教学选关","招式手册","设置","返回标题"]
			else: entries = ["继续战斗","招式手册","设置","故事回看","保存并返回标题"]
		"settings": entries = ["音乐","音效","低特效","按键设置","恢复默认","返回"]
		"bindings": entries = KEY_LABELS + ["返回"]
		"story": entries = ["继续","跳过"]
		"result": entries = ["再次启程","战绩与流派","返回标题"]
		"archive": refresh_archive()
		"confirm": entries = ["取消","重新启程"]
		"guide","records": entries = ["返回"]
		_: entries = []
	focus = clampi(cursor,0,maxi(entries.size()-1,0))
	menu.rebuild()

func refresh_archive() -> void:
	entries = []
	for item in profile.data.stories.slice(archive_page*6,archive_page*6+6):
		entries.append(item.title)
	if archive_page > 0: entries.append("上一页")
	if (archive_page+1)*6 < profile.data.stories.size(): entries.append("下一页")
	entries.append("返回")

func back() -> void:
	match state:
		"play": change("pause")
		"pause": change("play")
		"bindings": change("settings",3)
		"records","archive","settings","guide":
			if battle: battle.present(sim,settings)
			change(origin,return_focus)
		"confirm": change("styles",Profile.STYLES.find(pending_style))
		"story": advance(true)
		"graduated": change("academy")
		"styles","result","academy": change("title")
		"title":
			if not web: select_item(entries.size()-1)

func select_item(index: int) -> void:
	if index == focus: return
	focus = index
	cue("ui_move")

func move_row(dir: int) -> void:
	if state=="academy":
		# Two rows of three lessons and a centered return button.
		if focus==6: select_item(1 if dir>0 else 4)
		else:
			var target := focus+3*dir
			select_item(target if target>=0 and target<6 else 6)
	else: select_item(posmod(focus+dir,entries.size()))

func adjust(dir: int) -> void:
	if state == "settings" and focus < 3:
		if focus == 2: settings.low_fx = not settings.low_fx
		else:
			var field := "music" if focus==0 else "sfx"
			settings[field] = clampf(snappedf(settings[field]+dir*0.05,0.05),0,1)
		apply_settings()
		profile.commit()
		cue("ui_move")
	elif state == "bindings" and focus < 10:
		select_item((focus+5)%10)
	else:
		select_item(posmod(focus+dir,entries.size()))

func accept() -> void:
	var label: String = entries[focus]
	cue("ui_accept")
	if state=="academy" and focus<Training.TITLES.size():
		start_lesson(focus)
		return
	if state == "bindings" and focus < 10:
		binding = Profile.DEFAULTS.keys()[focus]
		return
	if state == "archive" and focus < mini(6,profile.data.stories.size()-archive_page*6):
		archive_focus = focus
		var item = profile.data.stories[archive_page*6+focus]
		tell(item.title,item.lines,"archive")
		return
	match label:
		"新手教学","教学选关": change("academy")
		"下一课": start_lesson(training.lesson_index+1)
		"重新练习": start_lesson(training.lesson_index)
		"继续旅程": begin("",0,true)
		"启程","再次启程": change("styles")
		"战绩与流派": change("records")
		"设置": change("settings")
		"故事回看": change("archive")
		"上一页","下一页":
			archive_page += 1 if label=="下一页" else -1
			change("archive")
		"退出游戏": shutdown()
		"裂甲","牵引","回旋":
			if label not in profile.data.styles:
				note(menu.lock_text(focus))
				return
			pending_style = label
			if profile.data.active.is_empty(): begin(label,randi())
			else: change("confirm")
		"继续战斗","继续练习": change("play")
		"招式手册": change("guide")
		"重新启程": begin(pending_style,randi())
		"保存并返回标题":
			save_run()
			if profile.error.is_empty(): change("title")
		"返回标题": change("title")
		"音乐","音效","低特效": adjust(-1 if focus<2 and settings[label_to_key()] >= 1.0 else 1)
		"按键设置": change("bindings")
		"恢复默认":
			settings.merge({"keys":Profile.DEFAULTS.duplicate(),"music":0.65,"sfx":0.8,"low_fx":false},true)
			apply_settings()
			profile.commit()
			note("已恢复默认设置")
		"继续","跳过": advance(label=="跳过")
		"返回","取消": back()

func label_to_key() -> String:
	return "music" if focus==0 else "sfx"

func rebind(code: Key) -> void:
	if code == KEY_ESCAPE:
		binding = ""
		return
	var name_key := OS.get_keycode_string(code)
	if code in [KEY_ENTER,KEY_KP_ENTER,KEY_TAB,KEY_F11,KEY_SHIFT,KEY_CTRL,KEY_ALT,KEY_META] or name_key.is_empty() or name_key.length()>9 or OS.find_keycode_from_string(name_key)!=code:
		note("此按键不可用，请换一个")
		return
	if key_names.has(code): settings.keys[key_names[code]] = settings.keys[binding]
	settings.keys[binding] = name_key
	binding = ""
	apply_settings()
	profile.commit()
	note("已保存按键")
	cue("ui_accept")

func _input(event: InputEvent) -> void:
	if test or state.is_empty(): return
	if web and event is InputEventScreenTouch:
		if event.pressed and not event.canceled and state != "play": click_menu(event.position)
		return
	if event is InputEventKey:
		if event.echo: return
		var code: Key = event.keycode
		if not event.pressed:
			held.erase(key_names.get(code,""))
			return
		if web and (event.ctrl_pressed or event.meta_pressed or event.alt_pressed or code==KEY_F11): return
		if binding != "": rebind(code)
		elif code == KEY_F11:
			var win := get_window()
			win.mode = Window.MODE_WINDOWED if win.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
		elif code == KEY_ESCAPE: back()
		elif can_practice() and key_names.get(code,"")=="dart": practice()
		elif state == "play":
			if key_names.has(code):
				var action: String = key_names[code]
				if action in ["attack","dart","skill"]: mouse_aim = false
				held[action] = true
				pulses[action] = true
		elif code in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E]: accept()
		elif code in [KEY_UP,KEY_W]: move_row(-1)
		elif code in [KEY_DOWN,KEY_S]: move_row(1)
		elif code==KEY_TAB: select_item((focus+1)%entries.size())
		elif code in [KEY_LEFT,KEY_A]: adjust(-1)
		elif code in [KEY_RIGHT,KEY_D]: adjust(1)
	elif event is InputEventMouseMotion or event is InputEventMouseButton:
		var click: bool = event is InputEventMouseButton and event.pressed
		if state == "play":
			var keyboard_attack := held.has("attack") or pulses.has("attack") or pulses.has("dart") or pulses.has("skill")
			if click or (event is InputEventMouseMotion and not keyboard_attack and not held.has("touch_attack")):
				mouse_aim = true
			aiming = event.position
			if event is InputEventMouseButton:
				if event.button_index == MOUSE_BUTTON_LEFT:
					if click:
						held.mouse = true
						pulses.attack = true
					else: held.erase("mouse")
				if event.button_index == MOUSE_BUTTON_RIGHT and click: pulses.dart = true
			return
		if click and event.button_index == MOUSE_BUTTON_RIGHT:
			if can_practice(): practice()
			elif binding != "": binding = ""
			else: back()
			return
		if click and event.button_index == MOUSE_BUTTON_LEFT:
			click_menu(event.position)
		elif event is InputEventMouseMotion and binding == "":
			var target: int = menu.hit(event.position)
			if target != -1: select_item(target)

func click_menu(pos: Vector2) -> void:
	if binding != "":
		if web: binding = ""
		return
	if web and can_practice() and Rect2(334,69,674,237).has_point(pos):
		practice()
		return
	var target: int = menu.hit(pos)
	if target == -1: return
	select_item(target)
	if state=="settings" and focus<2 and pos.x >= 573:
		settings[label_to_key()] = clampf(snappedf((pos.x-600)/280,0.05),0,1)
		apply_settings()
		profile.commit()
		cue("ui_move")
	else: accept()

func controls() -> Dictionary:
	var actions := pulses.duplicate()
	pulses.clear()
	actions.move = Vector2(int(held.has("right"))-int(held.has("left")),int(held.has("down"))-int(held.has("up"))).normalized()
	if held.has("stick") and actions.move.is_zero_approx(): actions.move = held.stick
	actions.aim = (aiming-sim.player.pos).normalized() if mouse_aim else Vector2.ZERO
	actions.attack = held.has("attack") or held.get("mouse",false) or held.get("touch_attack",false) or actions.has("attack")
	return actions

func _physics_process(dt: float) -> void:
	if web and not web.active: return
	elapsed += dt
	flash_time -= dt
	tick_lesson()
	if test:
		test.advance()
	elif state == "play":
		step(controls())
	elif state == "story" and story_end != "archive" and elapsed > story_duration():
		advance()
	if web: web.publish()
	menu.queue_redraw()

func ef_preview(case_id: String) -> bool:
	return OS.has_feature("editor") and test != null and test.ef and test.target == case_id and test.ready
