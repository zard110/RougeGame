extends SceneTree

# Independent sensitivity test. Only sample the existing controller every N
# frames, release one-shot keys after the sample, hold J and direction in between.
const Sim := preload("res://sim/run.gd")
const Bot := preload("res://tests/bot.gd")
var bot := Bot.new()
var log_file:FileAccess

func _attempt(seed_value:int,route:String,interval:int) -> Dictionary:
	var s := Sim.new()
	s.start(seed_value,"裂甲")
	var held := {}
	var rooms := []
	var taken := 0
	var locked := 0
	while s.mode in ["combat","choice"] and s.room_tick<12000:
		var input:Dictionary
		if s.tick%interval==0:
			input = bot.input(s,route,"full")
			held = {"move":input.get("move",Vector2.ZERO),"attack":true}
			input.attack = true
		else:
			input = held
		var previous := s.room_id
		s.step(input)
		if previous!=s.room_id or s.mode in ["win","loss"]:
			rooms.append({"id":previous,"taken":s.stats.taken-taken,"hp":s.player.hp})
			taken = s.stats.taken
		if s.mode=="choice" and s.tick%interval==0:
			locked += 1
	var record := {"seed":seed_value,"tier":"sample_"+str(interval),"driver":"full","interval":interval,
		"route":route,"chosen":s.route,"end":s.mode,"time":s.tick/60.0,"room":s.room,
		"hp":s.player.hp,"upgrades":s.upgrades,"rooms":rooms,"gate_samples":locked}
	record.merge(s.stats)
	log_file.store_line(JSON.stringify(record))
	log_file.flush()
	return record

func _init() -> void:
	var seed_value := 42
	var count := 8
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			seed_value = int(arg.trim_prefix("--seed="))
		if arg=="--route=all":
			count = 64
	var path := ProjectSettings.globalize_path("res://../work/cadence-%s-%s-%s.jsonl"%[seed_value,OS.get_process_id(),Time.get_ticks_usec()]).simplify_path()
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	log_file = FileAccess.open(path,FileAccess.WRITE)
	if not log_file:
		quit(2)
		return
	print("cadence log=",path)
	var invalid := false
	for interval in [6,8,10]:
		var wins := 0
		var damage := 0
		var flasks := 0
		var losses := {}
		for idx in count:
			var route := String.num_int64(idx if count==64 else idx*9,2).lpad(6,"0")
			var r := _attempt(seed_value,route,interval)
			if r.end=="win":
				wins += 1
			elif r.end=="loss":
				losses[r.room] = losses.get(r.room,0)+1
			else:
				invalid = true
				printerr("stall ",route)
			damage += r.taken
			flasks += r.flasks
		print("seed=",seed_value," interval=",interval," wins=",wins,"/",count," mean taken=",float(damage)/count," mean flasks=",float(flasks)/count," losses by room=",losses)
	log_file.close()
	quit(2 if invalid else 0)
