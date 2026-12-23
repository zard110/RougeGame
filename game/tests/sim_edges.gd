extends SceneTree

const Sim := preload("res://sim/run.gd")
const Bot := preload("res://tests/bot.gd")
var failures := 0
var checks := 0

func _check(ok:bool,label:String) -> void:
	checks += 1
	if not ok:
		printerr(label)
		failures += 1

# A collision fixture, never used by the bot or a campaign run.
func _overlap(s) -> void:
	for i in 3:
		s.shots.append({"pos":s.player.pos,"vel":Vector2.ZERO,"life":1,"radius":8,"damage":9})

func _dash_requests(reduced:bool) -> void:
	var s := Sim.new()
	s.start(11231,"裂甲")
	if reduced:
		s._grant("轻身符")
	var interval := 48 if reduced else 60
	var activations := []
	for frame in range(1,601):
		var prev:int = s.stats.dashes
		s.step({"dash":true,"move":Vector2.LEFT})
		_check((s.stats.dashes>prev) == ((frame-1)%interval==0),"600 consecutive dash requests")
		if s.stats.dashes>prev:
			activations.append(frame)
	print("600 requests, cd=",interval," activations=",activations)
	s.start(11231,"裂甲")
	for frame in range(1,61):
		s.step({"dash":frame<60,"move":Vector2.LEFT})
	s.step({"dash":false})
	_check(s.stats.dashes==1 and s.player.dash_cd==0,"no buffered dash after release on last cd frame")
	s.step({"dash":true})
	_check(s.stats.dashes==2,"fresh request after cancellation")

func _init() -> void:
	_mechanism_fixture()
	_dash_requests(false)
	_dash_requests(true)
	var all := {}
	for seed_value in 100:
		var hand := {}
		for depth in 6:
			for reward in Sim.Relics.offer(seed_value,depth):
				_check(not hand.has(reward),"unique relic per offered slot")
				hand[reward] = true
				all[reward] = true
	_check(all.size()==24,"all 24 rewards obtainable")
	var s := Sim.new()
	s.start(11231,"裂甲")
	var initial := s.snapshot()
	s.step({"potion":true})
	_check(s.player.flasks==3 and s.stats.flasks==0,"full hp potion")
	_overlap(s)
	s.step({})
	_check(s.player.hp==111 and s.stats.taken==9 and s.player.iframes==38,"overlap")
	for i in 37:
		_overlap(s)
		s.step({})
	_check(s.player.hp==111 and s.player.iframes==1,"hurt protection")
	_overlap(s)
	s.step({})
	_check(s.player.hp==102,"hurt protection expiration")
	s.start(11231,"裂甲")
	_check(initial == s.snapshot(),"clean restart")
	var times := []
	for frame in range(1,601):
		var before:int = s.stats.dashes
		if frame in [1,18,19]:
			_overlap(s)
		s.step({"dash":frame%2==1,"move":Vector2.LEFT})
		if frame==18:
			_check(s.player.hp==120 and s.player.iframes==1,"dash protected")
		if frame==19:
			_check(s.player.hp==111,"dash expiration")
		if s.stats.dashes>before:
			times.append(frame)
		if frame == 41:
			var paused := s.snapshot()
			for idle_frame in 100:
				_check(s.snapshot()==paused,"simulation does not progress without step")
		_check(s.player.pos.x>=s.bounds.position.x,"bound")
	_check(times==[1,61,121,181,241,301,361,421,481,541],"dash cooldown")
	print("600f dashes ",times)
	s.start(11231,"牵引")
	s.step({"dart":true})
	var anchor:Vector2 = s.dart.pos
	for frame in 18:
		s.step({"move":Vector2.DOWN})
	_check(s.dart.pos == anchor,"anchor is fixed")
	var duplicate := Sim.new()
	_check(duplicate.restore(bytes_to_var(var_to_bytes(s.snapshot()))),"binary save")
	for game in [s,duplicate]:
		game.step({"dart":true})
	_check(duplicate.snapshot()==s.snapshot() and s.dart.is_empty(),"recall after reload")
	var bot := Bot.new()
	s.start(11231,"裂甲")
	while s.mode=="combat" and s.tick<3600:
		s.step(bot.input(s))
	_check(s.mode=="choice","choice available")
	var before_choice := s.snapshot()
	for frame in 45:
		s.step({})
	_check(s.upgrades.is_empty() and s.room==1,"no auto payout")
	_check(duplicate.restore(before_choice),"gate restore")
	_check(duplicate.gates==s.gates,"stable gate roll")
	if Sim.Rooms.ROOMS.has(2):
		for game in [s,duplicate]:
			while game.room==1 and game.tick<3600:
				game.step(bot.input(game))
			for i in 30:
				game.step({"interact":i%2==0})
			_check(game.room==2 and game.route=="0" and game.upgrades.size()==1,"repeated interaction")
		_check(duplicate.upgrades==s.upgrades,"reward after reload")
	s.start(11231,"裂甲")
	_check(s.snapshot()==initial,"restart resets upgrades and route")
	print("edge checks=",checks," failures=",failures)
	quit(1 if failures else 0)

func _mechanism_fixture() -> void:
	var s := Sim.new()
	s.start(11231,"裂甲")
	s.mechanisms = Sim.Traps.build([["lock",411,439],["saw",730,400,0,4],["wind",932,355,1,0]])
	s.step({"dart":true,"aim":Vector2.RIGHT})
	for i in 10:
		s.step({"move":Vector2.DOWN})
	_check(s.mechanisms[0].active and s.mechanisms[1].pos.y==444,"unrecalled lock and moving trap")
	s.step({"dart":true})
	_check(s.stats.locks==1 and not s.mechanisms[1].active,"recall switches saw off")
	s.step({})
	_check(s.mechanisms[1].pos.y==444,"disabled trap stays still")
	for i in 42:
		s.step({})
	s.step({"dart":true,"aim":Vector2.RIGHT})
	for i in 9:
		s.step({})
	s.step({"dart":true})
	_check(s.stats.locks==1,"lock only fires once")
