extends SceneTree

const Sim := preload("res://sim/run.gd")
const Bot := preload("res://tests/bot.gd")
const ACTS := ["dash","skill","dart","potion","interact"]
var bot := Bot.new()
var log_file:FileAccess
var trace:FileAccess
var wins := 0
var total := 0
var errors := 0
var previous := {}
var chapter := 3

func _legal(a:Dictionary) -> bool:
	var move:Vector2 = a.get("move",Vector2.ZERO)
	if not move.is_zero_approx():
		if not move.is_normalized():
			return false
		if absf(move.x)>0.001 and absf(move.y)>0.001 and not is_equal_approx(absf(move.x),absf(move.y)):
			return false
	if a.get("aim",Vector2.ZERO) != Vector2.ZERO:
		return false
	for act in ACTS:
		if a.get(act,false) and previous.get(act,false):
			return false
	previous = a
	return true

func _run(seed_value:int,route:String,style:String,driver:String) -> void:
	previous = {}
	var sim := Sim.new()
	sim.start(seed_value,style)
	var visited := [1]
	var rooms := []
	var start_frame := 0
	var legal := true
	var phase2 := []
	var combat_frames := 0
	while sim.mode in ["combat","choice"] and sim.room_tick<27000:
		var a:Dictionary = bot.input(sim,route,driver)
		if not _legal(a):
			legal = false
			break
		if trace:
			trace.store_line(JSON.stringify({"run":total,"tick":sim.tick,"room":sim.room,
				"position":sim.player.pos,"hp":sim.player.hp,"mode":sim.mode,"actions":a}))
		if sim.mode=="combat":
			combat_frames += 1
		var before := sim.room_id
		sim.step(a)
		if sim.room_id!=before or sim.mode in ["win","loss"]:
			rooms.append({"room_id":before,"end_hp":sim.player.hp,"frames":sim.tick-start_frame})
			start_frame = sim.tick
			if sim.room_id!=before:
				visited.append(sim.room_id)
		if sim.is_boss() and sim.room_id not in phase2:
			for e in sim.enemies:
				if e.boss and e.phase==2:
					phase2.append(sim.room_id)
					break
		if chapter<3 and sim.room==chapter*4 and sim.mode=="choice":
			rooms.append({"room_id":sim.room_id,"end_hp":sim.player.hp,"frames":sim.tick-start_frame})
			break
	var cleared := (sim.mode=="choice" and chapter<3 and sim.room==chapter*4) or sim.mode=="win"
	var record := {"seed":seed_value,"tier":driver,"driver":driver,"style":style,"route":route,
		"chosen":sim.route,"end":"chapter_clear" if cleared and chapter<3 else sim.mode,
		"time":sim.tick/60.0,"combat_time":combat_frames/60.0,"chapters":chapter,
		"frames":sim.tick,"hp":sim.player.hp,"upgrades":sim.upgrades,"room":sim.room,
		"visited":visited,"rooms":rooms,"phase2":phase2,"legal":legal}
	record.merge(sim.stats)
	log_file.store_line(JSON.stringify(record))
	log_file.flush()
	total += 1
	if not legal or (not cleared and sim.mode!="loss") or (cleared and (sim.route!=route or sim.room!=chapter*4 or phase2.size()!=chapter)):
		errors += 1
		printerr("invalid run ",JSON.stringify(record))
	elif cleared:
		wins += 1
	elif driver=="full":
		errors += 1
	print(seed_value," ",style," ",route," ",driver," ",sim.mode," R",sim.room," ",sim.tick,"f hp=",sim.player.hp," bottles=",sim.stats.flasks)

func _init() -> void:
	var opts := {}
	for arg in OS.get_cmdline_user_args():
		var pair := arg.trim_prefix("--").split("=",true,1)
		if pair.size()==2:
			opts[pair[0]] = pair[1]
	var seed_value := int(opts.get("seed",42))
	chapter = clampi(int(opts.get("chapter",3)),1,3)
	var route:String = opts.get("route","0".repeat(chapter*2))
	var style:String = opts.get("style","裂甲")
	var driver:String = opts.get("driver","full")
	if (route!="all" and (route.length()!=chapter*2 or route.replace("0","").replace("1","")!="")) or driver not in ["basic","dodge","full","all"] or style not in ["裂甲","牵引","回旋"]:
		printerr("Use --route=all or 6 binary digits and --driver=basic|dodge|full|all")
		quit(2)
		return
	var fallback := "res://../work/campaign-%s-%s-%s-%s.jsonl"%[seed_value,route,driver,OS.get_process_id()]
	var path := ProjectSettings.globalize_path(opts.get("out",fallback)).simplify_path()
	if FileAccess.file_exists(path):
		path = path.get_basename()+"-%s-%s.jsonl"%[OS.get_process_id(),Time.get_ticks_usec()]
	if DirAccess.make_dir_recursive_absolute(path.get_base_dir())==OK:
		log_file = FileAccess.open(path,FileAccess.WRITE)
	if opts.get("trace","0")=="1":
		trace = FileAccess.open(path+".frames.jsonl",FileAccess.WRITE)
	if not log_file or (not trace and opts.get("trace","0")=="1"):
		printerr("Cannot create log ",path)
		quit(2)
		return
	var routes := [route]
	if route=="all":
		routes.clear()
		for n in (1<<(chapter*2)):
			routes.append(String.num_int64(n,2).lpad(chapter*2,"0"))
	for candidate in routes:
		for strategy in (["basic","dodge","full"] if driver=="all" else [driver]):
			_run(seed_value,candidate,style,strategy)
	log_file.close()
	if trace:
		trace.close()
	print("runs=",total," wins=",wins," errors=",errors," log=",path)
	quit(1 if errors else 0)
