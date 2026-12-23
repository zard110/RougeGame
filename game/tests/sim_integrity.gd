extends SceneTree

# Cross-room replay and adversarial unit fixtures are separate from campaign
# measurements. No bot input or campaign result is generated from a fixture.
const Sim := preload("res://sim/run.gd")
const Bot := preload("res://tests/bot.gd")
var failures := 0

func _check(ok:bool,label:String) -> void:
	if not ok:
		printerr(label)
		failures += 1

func _init() -> void:
	_stationary()
	_no_ghost_attacks()
	_resume()
	print("integrity failures=",failures)
	quit(1 if failures else 0)

func _stationary() -> void:
	var sim := Sim.new()
	for style in ["裂甲","牵引","回旋"]:
		sim.start(42,style)
		while sim.mode=="combat" and sim.tick<4800:
			sim.step({"attack":true})
		_check(sim.mode=="loss","stationary attack should lose to bow")
		var frozen := sim.snapshot()
		for frame in 100:
			sim.step({"attack":true,"potion":true,"dash":true})
		_check(frozen==sim.snapshot(),"loss must be terminal")
		print("stationary ",style," ",sim.mode," frames=",sim.tick)

func _no_ghost_attacks() -> void:
	var sim := Sim.new()
	sim.start(42,"裂甲")
	# Force a projected hit and melee release to be due in precisely the same
	# frame as a lethal attack. The player's action is resolved first.
	var e:Dictionary = sim.enemies.front()
	e.pos = sim.player.pos+Vector2(58,0)
	e.windup = 1
	e.target = sim.player.pos
	e.reach = 116
	sim.shots.append({"owner":e.id,"pos":sim.player.pos,"vel":Vector2.ZERO,"radius":12,"damage":7,"life":5})
	sim.step({"skill":true})
	_check(sim.stats.kills==1 and sim.stats.taken==0 and sim.shots.is_empty(),"lethal hit cancels windup and projectiles")

func _resume() -> void:
	var active := Sim.new()
	var bot := Bot.new()
	active.start(42,"裂甲")
	var restored := Sim.new()
	var resumes := 0
	var last_mode := ""
	var recorded := {}
	var route := "110101"
	while active.mode in ["combat","choice"] and active.tick<30000:
		if active.mode!=last_mode or active.tick%173==0:
			var data := active.snapshot()
			var blob := var_to_bytes(data)
			_check(restored.restore(bytes_to_var(blob)),"restore run")
			_check(active.snapshot()==restored.snapshot(),"snapshot round-trip")
			resumes += 1
			last_mode = active.mode
		var inputs := bot.input(active,route)
		active.step(inputs)
		restored.step(inputs)
		if active.tick%23==0 or active.mode!=last_mode:
			_check(active.snapshot()==restored.snapshot() and active.events==restored.events,"identical next step")
		if active.mode=="choice":
			_check(active.gates.size() in [1,2],"exits exist")
			for i in active.gates.size():
				var gate:Dictionary = active.gates[i]
				var next_id:int = active.chapter*6+1 if active.is_boss() else (active.chapter-1)*6+[0,2,4,6][active.room%4]+i
				_check(gate.title==Sim.Rooms.info(next_id).title,"exit preview matches destination")
		if active.is_boss():
			for key in active.stats.boss_moves:
				var parts := String(key).split("·")
				recorded[parts[0]+parts[1]] = true
	_check(active.mode=="win" and active.route==route and active.upgrades.size()==6,"normal traversal and awards")
	_check(recorded.size()==6,"both phases of every boss actually released attacks")
	_check(active.stats.locks>0 and active.stats.counters>0,"mechanism and final boss counter")
	var terminal := active.snapshot()
	for frame in 60:
		active.step({"attack":true,"interact":true})
	_check(active.snapshot()==terminal,"win must be terminal")
	print("replay checkpoints=",resumes," ticks=",active.tick," boss phases=",recorded.size()," locks=",active.stats.locks," counters=",active.stats.counters)
