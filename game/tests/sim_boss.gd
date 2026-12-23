extends SceneTree

# Isolated unit-test fixture for boss mechanics. Campaign logs always start in room 1.
const Sim := preload("res://sim/run.gd")
const Bot := preload("res://tests/bot.gd")

func _init() -> void:
	var failures := 0
	var bot := Bot.new()
	for id in [6,12,18]:
		if not Sim.Rooms.ROOMS.has(id):
			continue
		for strategy in ["basic","dodge","full"]:
			var s := Sim.new()
			s.start(42,"裂甲")
			s.room = 4*int(id/6)
			s._enter(id)
			var p2 := 0
			var locked := {}
			while s.mode=="combat" and s.tick<9000:
				for e in s.enemies:
					if e.phase==2 and p2==0:
						p2=s.tick
					if e.windup>0:
						var key := str(e.id)+"-"+str(e.phase)+"-"+str(e.sequence)
						if locked.has(key) and locked[key]!=[e.target,e.face]:
							failures += 1
						locked[key] = [e.target,e.face]
				s.step(bot.input(s,"000000",strategy))
			print(s.title," ",strategy," ",s.mode," ",s.tick," p2=",p2," ",JSON.stringify(s.stats))
			if s.mode=="combat" or s.stats.boss_moves.is_empty():
				failures += 1
			if strategy=="full" and (p2==0 or s.mode=="loss"):
				failures += 1
	print("boss failures=",failures)
	quit(1 if failures else 0)
