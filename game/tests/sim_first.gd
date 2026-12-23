extends SceneTree

const Sim := preload("res://sim/run.gd")
const Bot := preload("res://tests/bot.gd")
var failures := 0

func _check(ok:bool,label:String) -> void:
	if not ok:
		printerr(label)
		failures += 1

func _init() -> void:
	var bot := Bot.new()
	for style in ["裂甲","牵引","回旋"]:
		for driver in ["basic","dodge","full"]:
			var s := Sim.new()
			s.start(73442,style)
			var copy := Sim.new()
			var save := {}
			while s.mode=="combat" and s.tick<3600:
				if s.tick == 110:
					save = s.snapshot()
					_check(copy.restore(save),"snapshot restore")
				var act := bot.input(s,"000000",driver)
				s.step(act)
				if not save.is_empty():
					copy.step(act)
					if s.tick%60==0:
						_check(copy.snapshot()==s.snapshot(),"deterministic replay %s"%s.tick)
			print(style," ",driver," ",s.mode," ticks=",s.tick," hp=",s.player.hp," ",JSON.stringify(s.stats))
			_check(s.mode=="choice" and s.gates.size()==2 and s.stats.kills==4,"first room clear")
			_check(s.stats.skills==0 if driver!="full" else s.stats.recalls>0,"actions")
			_check(copy.snapshot()==s.snapshot(),"room end replay")
			_check(save.tick==110,"snapshot independence")
	var idle := Sim.new()
	idle.start(99,"裂甲")
	while idle.mode=="combat" and idle.tick<3600:
		idle.step({})
	_check(idle.mode=="loss","standing still must lose")
	print("first room failures=",failures)
	quit(1 if failures else 0)
