extends SceneTree

const Training := preload("res://sim/training.gd")
const RIGHT := {"move":Vector2.RIGHT}
const LEFT := {"move":Vector2.LEFT}
const ATTACK := {"attack":true}
const DART := {"dart":true}
const SKILL := {"skill":true}
const CHOOSE := {"interact":true}

var s := Training.new()
var failures := 0
var checks := 0

func _check(ok:bool,label:String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("Lesson %d tick %d: %s"%[s.lesson_index+1,s.tick,label])

func _frames(n:int,actions:={}) -> void:
	for i in n:
		s.step(actions)

func _finished() -> void:
	_check(s.complete and s.events.any(func(ev):return ev.type=="clear"),"success event")
	var state := s.snapshot()
	var prompt := s.prompt.duplicate()
	_frames(90,{"move":Vector2.LEFT,"attack":true,"interact":true})
	_check(s.complete and state==s.snapshot() and prompt==s.prompt and s.events.is_empty(),"frozen result")
	var destination:Vector2 = s.player.pos+s.player.vel*s.player.dash
	var targets := s.enemies.map(func(e):return [e.pos,e.hp,e.armor,e.sequence])
	for i in 54:
		s.advance_feedback()
		if i == 0 and not state.effects.is_empty():
			_check(s.effects.size()<state.effects.size() or s.effects[0].life==state.effects[0].life-1,"visible effect advances")
	_check(s.tick==state.tick+54 and s.room_tick==state.room_tick+54 and s.effects.is_empty(),"finish effects")
	_check(s.complete and s.prompt==prompt and s.stats==state.stats and s.events.is_empty(),"no further actions during feedback")
	_check(s.upgrades==state.upgrades and s.route==state.route and s.player.hp==state.player.hp,"no additional rewards or damage")
	_check(s.player.dash==0 and s.player.pos.is_equal_approx(destination.clamp(s.bounds.position,s.bounds.end)),"finish existing dash")
	_check(targets==s.enemies.map(func(e):return [e.pos,e.hp,e.armor,e.sequence]),"no enemy turns during feedback")

func _idle() -> void:
	var rooms := []
	for i in Training.TITLES.size():
		s.start_lesson(i)
		var state := s.snapshot()
		var prompt := s.prompt.duplicate()
		s.advance_feedback()
		_check(s.snapshot()==state,"no feedback during practice")
		_check(prompt.has_all(["action","goal","effect","marker","progress"]),"prompt fields")
		_check(s.room_id not in rooms,"distinct scenery")
		rooms.append(s.room_id)
		_frames(2400)
		_check(not s.complete and s.player.hp>0 and s.phase==0,"no timeout, death or free pass")
		_check(s.mode==("choice" if i==5 else "combat"),"mode")
		s.start_lesson(i)
		_check(state==s.snapshot() and s.prompt==prompt and not s.complete,"deterministic reset")
		var wrong := {"attack":true,"dash":true,"dart":true,"skill":true,"potion":true,"interact":true}
		wrong.erase(Training.ACTIONS[i])
		_frames(180,wrong)
		_check(not s.complete and s.stats.hits==0 and s.phase==0,"wrong actions")
		_check(s.prompt.effect!=prompt.effect,"correction after wrong input")

func _combo() -> void:
	s.start_lesson(0)
	_frames(100,ATTACK)
	_check(s.stats.slashes>0 and s.stats.hits==0 and s.prompt.action=="move","air swings")
	_frames(150,RIGHT)
	_check(s.phase==1 and s.prompt.action=="attack","stop in range even with long press")
	for i in 12:
		s.step(ATTACK)
		_frames(41)
	_check(not s.complete and s.stats.kills==0 and s.enemies.size()==1,"fresh first slash exactly every 42 ticks")
	s.step(ATTACK)
	_frames(14)
	s.step({"attack":true,"aim":Vector2.LEFT})
	_check(s.player.chain==0 and s.prompt.progress.ends_with("0/3"),"miss breaks combo")
	_frames(44)
	var before:int = s.stats.damage
	_frames(30,ATTACK)
	_check(not s.complete and s.prompt.progress.ends_with("2/3"),"two actual hits")
	s.step(ATTACK)
	_check(s.stats.damage-before==70 and s.player.combo==3,"actual 18+20+32")
	_finished()

func _dodge() -> void:
	s.start_lesson(1)
	_check(s.enemies[0].windup>0,"opening telegraph")
	_frames(72)
	_check(s.player.hp==111 and s.stats.taken==9 and not s.complete,"real damage")
	s.step({"dash":true})
	_frames(59)
	_check(s.enemies[0].windup>0 and s.player.hp==120 and not s.complete,"early dash does not count")
	_frames(71)
	s.step({"dash":true})
	_check(s.player.iframes>0 and s.stats.taken==9,"protected on impact frame")
	_finished()
	s.start_lesson(1)
	_frames(132,LEFT)
	_check(not s.complete and s.stats.taken==0,"walking alone does not pass")
	s.step({"move":Vector2.LEFT,"dash":true})
	_frames(71)
	_check(not s.complete and s.stats.taken==9,"dash blocked by wall, protection expired")
	_frames(60)
	s.step({"move":Vector2.RIGHT,"dash":true})
	_frames(71)
	_check(s.player.iframes==0 and s.stats.taken==9,"escaped the attack by displacement")
	_finished()

func _dart() -> void:
	s.start_lesson(2)
	s.step({"dart":true,"aim":Vector2.LEFT})
	_frames(7)
	s.step(DART)
	_check(s.stats.recalls==1 and s.stats.breaks==0 and not s.complete,"misaligned recall")
	_frames(45)
	_frames(90,DART)
	_check(s.phase==1 and s.stats.recalls==1 and s.enemies[0].armor==2,"throw never breaks or auto-recalls")
	_frames(42,{"move":Vector2.DOWN})
	s.step(DART)
	_check(s.phase==0 and s.stats.breaks==0,"moving away can miss after a good cast")
	_frames(45)
	s.step(DART)
	s.step({})
	s.step(DART)
	_check(not s.complete and s.stats.recalls==2,"recall on cooldown ignored")
	_frames(6)
	s.step(DART)
	_check(s.stats.damage==42 and s.stats.breaks==1 and s.enemies[0].armor==0 and s.enemies[0].stun>0,"real recall hit")
	_finished()

func _skills() -> void:
	s.start_lesson(3)
	s.step({"skill":true,"aim":Vector2.LEFT})
	_frames(30)
	_check(s.phase==0 and s.stats.damage==0,"missed forward skill")
	_frames(90,SKILL)
	_check(s.phase==1 and s.stats.damage==96 and s.stats.breaks==1 and s.player.style=="牵引","hold cannot skip to next skill")
	_frames(40,RIGHT)
	s.step(SKILL)
	_check(s.phase==1 and s.prompt.action=="move" and s.stats.damage==96,"back away before pulling")
	_frames(40,LEFT)
	_frames(40,LEFT)
	s.step(SKILL)
	_frames(30)
	_check(s.phase==1 and s.stats.damage==96,"out of range pull")
	_frames(40,RIGHT)
	s.step(SKILL)
	_check(s.phase==1 and s.enemies[0].stun>0 and is_equal_approx(s.player.pos.distance_to(s.enemies[0].pos),64.0),"visible pull and stun")
	_frames(24)
	_check(s.phase==2 and s.player.style=="回旋","ready for spin")
	_frames(40,LEFT)
	s.step(SKILL)
	_frames(48)
	_check(not s.complete and s.stats.damage==149 and s.player.skill_cd==0,"missed spin can retry")
	_frames(40,RIGHT)
	s.step(SKILL)
	_frames(47)
	_check(not s.complete and s.player.spin==1,"wait for last pulse")
	s.step({})
	_check(s.stats.hits==7 and s.stats.damage==294 and s.player.spin==0,"all five spin hits")
	_finished()

func _heal() -> void:
	s.start_lesson(4)
	var hp:int = s.player.hp
	s.step({"potion":true})
	_check(s.stats.flasks==1 and s.player.flasks==2 and s.player.hp==hp+42,"actual flask and healing")
	_finished()

func _fork() -> void:
	for i in 2:
		s.start_lesson(5)
		s.step(CHOOSE)
		_check(not s.complete and s.upgrades.is_empty(),"no reward from afar")
		if i==1:
			_frames(38,{"move":Vector2.DOWN})
		_frames(120,{"move":Vector2.RIGHT,"interact":true})
		_check(s.prompt.action=="interact" and not s.complete and s.route=="","approach and wait for fresh input")
		_frames(15,LEFT)
		_check(s.prompt.action=="move","can leave and reconsider")
		_frames(80,RIGHT)
		s.step(CHOOSE)
		_check(s.route==str(i) and s.upgrades==[s.gates[i].reward] and s.mode=="choice","only selected reward, no room transition")
		_check((s.player.flasks==5 if i==0 else s.player.hp==152),"visible reward effect")
		_finished()
	s.start_lesson(0)
	_check(s.route=="" and s.upgrades.is_empty() and s.player.hp==120 and s.player.flasks==3,"no rewards leak")

func _init() -> void:
	_idle()
	_combo()
	_dodge()
	_dart()
	_skills()
	_heal()
	_fork()
	print("training checks=",checks," failures=",failures)
	quit(1 if failures else 0)
