extends "res://sim/run.gd"

const TITLES := ["移动连斩","看招闪避","收镖破甲","流派试招","饮药回春","择路取宝"]
const STAGES := [1,2,7,8,13,14]
const ACTIONS := ["attack","dash","dart","skill","potion","interact"]
const STYLES := ["裂甲","牵引","回旋"]

var lesson_index := 0
var phase := 0
var complete := false
var prompt := {}
var _hits := 0
var _evaded := false
var _showing_skill := false
var _spin_hp := 0
var _held := false
var _brake := Vector2.ZERO
var _hint := ""
var _hint_until := 0

func start_lesson(index:int) -> void:
	lesson_index = index
	phase = 0
	complete = false
	_hits = 0
	_evaded = false
	_showing_skill = false
	_held = false
	_brake = Vector2.ZERO
	_hint_until = 0
	# This seed offers two immediately visible upgrades at the fork.
	start(29,STYLES[0])
	if STAGES[index] != 1:
		_enter(STAGES[index])
	title = TITLES[index]
	mechanisms.clear()
	enemies.resize(1 if index<4 else 0)
	_wave = Rooms.info(room_id).waves.size()
	player.pos = Vector2(520,460)
	match index:
		0:
			player.pos.x = 380
			enemies[0].pos = Vector2(748,460)
		1:
			enemies[0].pos = Vector2(797,445)
			_warn(enemies[0])
		2:
			enemies[0].pos = Vector2(760,460)
		3:
			var e:Dictionary = enemies[0]
			e.pos = Vector2(728,460)
			e.hp = 320
			e.max_hp = e.hp
			e.armor = 4
			e.max_armor = e.armor
		4:
			player.pos.x = 640
			player.hp = 24
		5:
			player.pos = Vector2(734,370)
			super._finish_room()
			events.clear()
	_guide()

func step(actions:Dictionary) -> void:
	if complete:
		events.clear()
		return
	# Keep movement, aiming and the real action for this lesson. A stray
	# skill must never destroy the armour needed for a recall, for example.
	var input := actions.duplicate()
	for key in ACTIONS:
		if key != ACTIONS[lesson_index] and input.get(key,false):
			input.erase(key)
			_correct("先按提示练习这一招")
	var action:String = ACTIONS[lesson_index]
	if action != "attack" and _held:
		input.erase(action)
	_held = actions.get(action,false)
	if _showing_skill:
		input.erase("skill")
	var move:Vector2 = input.get("move",Vector2.ZERO)
	if move.is_zero_approx() or move.normalized().dot(_brake)<0.8:
		_brake = Vector2.ZERO
	else:
		input.move = Vector2.ZERO
	var previous := phase
	var hits:int = stats.hits
	var slashes:int = stats.slashes
	var recalls:int = stats.recalls
	var skills:int = stats.skills
	var spin:int = player.spin
	# _play decrements chain before it accepts a new slash. Restore the
	# sparring partner even if the next swing lands on that exact tick.
	if lesson_index == 0 and player.chain == 1:
		enemies[0].hp = enemies[0].max_hp
	super.step(input)
	match lesson_index:
		0:
			if stats.slashes != slashes:
				if stats.hits == hits:
					player.chain = 0
					_correct("挥空了，靠近后朝陪练出刀")
				else:
					_hint_until = 0
					_hits = player.combo
					if _hits == 3:
						_pass("连中三段","三刀造成 18、20、32 点伤害","已命中 3/3")
			if player.chain == 0:
				if _hits > 0:
					_correct("连招断了，按住连斩再来一次")
				_hits = 0
				enemies[0].hp = enemies[0].max_hp
		2:
			if stats.recalls != recalls:
				if stats.breaks > 0:
					_pass("收镖破甲","绳穿过陪练，击碎两层甲并眩晕")
				else:
					_correct("绳没碰到陪练，瞄准脚下再投")
			elif not dart.is_empty() and phase == 0:
				_hint_until = 0
			elif input.get("dart",false) and player.dart_cd > 0:
				_correct("等镖冷却，再按一次",player.dart_cd)
		3:
			_check_skill(stats.skills > skills,stats.hits > hits,spin == 1)
		4:
			if stats.flasks == 1:
				_pass("饮药回血","生命从 24 恢复至 66，还剩 2 瓶药")
		5:
			if not complete and input.get("interact",false):
				_correct("离旗太远，先走进任一旗圈")
	if not complete:
		_guide()
		# Stop at the first reachable position until the player releases or
		# turns the stick. This leaves the confirmation or attack to them.
		if lesson_index in [0,5] and previous == 0 and phase == 1:
			_brake = move.normalized()
			_hint_until = 0

# Completion has no input, AI, hits or new events. Finish the current
# visual effects and any dash that protected the hero on the impact frame.
func advance_feedback() -> void:
	if not complete:
		return
	events.clear()
	tick += 1
	room_tick += 1
	for fx in effects:
		fx.life -= 1
	effects = effects.filter(func(f):return f.life>0)
	for e in enemies:
		for key in ["flash","stun","recover"]:
			e[key] = maxi(0,e[key]-1)
	for key in ["flash","iframes","flask_cd","dart_cd","skill_cd","dash_cd"]:
		player[key] = maxi(0,player[key]-1)
	if player.dash > 0:
		player.dash -= 1
		player.pos = _inside(player.pos+player.vel)
	else:
		player.vel = Vector2.ZERO

# The empty medicine yard stays open. Only the fork starts in choice mode.
func _finish_room() -> void:
	pass

func _near_gate() -> int:
	for i in gates.size():
		if player.pos.distance_to(gates[i].pos) <= 88:
			return i
	return -1

func _choose() -> void:
	var i := _near_gate()
	if i < 0:
		return
	var gate:Dictionary = gates[i]
	route = str(i)
	_grant(gate.reward)
	_event("choice",gate.pos)
	phase = 1
	_pass("获得"+gate.reward,gate.title+" · "+gate.desc)

func _warn(e:Dictionary) -> void:
	_evaded = false
	player.hp = player.max_hp
	e.face = e.pos.direction_to(player.pos)
	_prepare(e,"落刀","circle",player.pos,86,72)

func _play(actions:Dictionary) -> void:
	var origin:Vector2 = player.pos
	var dashes:int = stats.dashes
	super._play(actions)
	if lesson_index != 1 or stats.dashes == dashes:
		return
	# Record the actual takeoff point, including dashes against a wall.
	var e:Dictionary = enemies[0]
	if e.windup == 0:
		_correct("闪早了，等红圈出现再按",e.cd)
	elif origin.distance_to(e.target) <= e.reach+player.radius:
		_evaded = true
		_hint_until = 0

func _think(e:Dictionary) -> void:
	if lesson_index != 1:
		e.flash = maxi(0,e.flash-1)
		e.stun = maxi(0,e.stun-1)
		return
	if e.windup == 0:
		e.cd -= 1
		if e.cd == 0:
			_warn(e)
		return
	var taken:int = stats.taken
	super._think(e)
	if e.windup == 0:
		e.cd = 60
		if _evaded and stats.taken == taken:
			_pass("成功闪避","闪避能快速移位，起步时短暂无敌")
		elif stats.taken > taken:
			_correct("被击中了，下次红圈亮起就闪避",60)
		else:
			_correct("走出了红圈，下次试试闪避",60)

func _skill(dir:Vector2) -> void:
	# Pull sets a fixed separation of 64. Make the displacement visible
	# even when the player walked right on top of the target.
	if player.style == "牵引" and player.pos.distance_to(enemies[0].pos) < 110:
		_correct("先拉开距离，才能看清牵引效果")
		return
	super._skill(dir)

func _check_skill(cast:bool,hit:bool,last_pulse:bool) -> void:
	if _showing_skill:
		if player.skill_cd == 0:
			_showing_skill = false
			phase += 1
			player.style = STYLES[phase]
		return
	if phase < 2:
		if not cast:
			return
		player.skill_cd = 24
		if not hit:
			_correct("没打中，靠近陪练后再出招")
			return
		_hint_until = 0
		_showing_skill = true
		_spin_hp = enemies[0].hp
	else:
		if cast:
			_hint_until = 0
			_hits = 0
		if hit:
			_hits += 1
		if last_pulse:
			if _hits >= 2:
				_pass("回旋命中 %d 次"%_hits,"三式试毕，实战流派技默认冷却 6 秒","已试 3/3")
			else:
				player.skill_cd = 0
				enemies[0].hp = _spin_hp
				_correct("没能连续命中，贴近陪练再回旋")

func _correct(message:String,duration:=90) -> void:
	_hint = message
	_hint_until = tick+duration

func _pass(goal:String,effect:String,progress:="") -> void:
	complete = true
	_event("clear",player.pos)
	_show(ACTIONS[lesson_index],goal,effect,Vector2.ZERO,progress)

func _show(action:String,goal:String,effect:String,marker:=Vector2.ZERO,progress:="") -> void:
	prompt = {"action":action,"goal":goal,"effect":effect if complete or tick>=_hint_until else _hint,
		"marker":marker,"progress":progress}

func _guide() -> void:
	var target:Vector2 = enemies[0].pos if not enemies.is_empty() else Vector2.ZERO
	var distance:float = player.pos.distance_to(target)
	var next_to := target+target.direction_to(player.pos)*106
	match lesson_index:
		0:
			phase = 1 if distance<=136 else 0
			if phase == 0:
				_show("move","靠近陪练","走到标记处，进入连斩范围",next_to)
			else:
				_show("attack","按住连斩，打满三段","前两刀快，第三刀伤害最高",Vector2.ZERO,"已命中 %d/3"%_hits)
		1:
			if enemies[0].windup == 0:
				_show("dash","等下一次预警","红圈出现后，从圈内闪出去")
			elif _evaded:
				_show("dash","避开落刀","留在红圈外，别走回去")
			elif player.pos.distance_to(enemies[0].target) > enemies[0].reach+player.radius:
				_show("dash","等下一次预警","下一轮从红圈里起步，闪出圈外")
			else:
				_show("dash","闪出红圈","朝移动方向突进，起步时短暂无敌")
		2:
			phase = 0 if dart.is_empty() else 1
			if phase == 0:
				if distance > 378:
					_show("move","靠近陪练","距离太远，镖够不到陪练",next_to)
				else:
					_show("dart","朝陪练投镖","自动瞄准，手动时对准陪练脚下",target)
			elif _line_dist(target,player.pos,dart.pos) <= 36+enemies[0].radius:
				_show("dart","再按收镖，沿绳破甲","红绳已穿过陪练，收回能削两层甲",target)
			else:
				_show("dart","收回偏镖，重新瞄准","移动让绳穿过陪练，也能破甲",target)
		3:
			var goals := ["裂甲 · 击碎重甲","牵引 · 拉近陪练","回旋 · 连续命中"]
			var effects_text := ["重击前方敌人，削去四层甲","拉近周围敌兵，打断并眩晕","贴近陪练，持续攻击周围敌人"]
			var progress := "已试 %d/3"%phase
			if _showing_skill:
				var result := "击碎四层甲，陪练眩晕" if phase==0 else "已将陪练拉到身边并眩晕"
				_show("skill",player.style+"命中",result,Vector2.ZERO,"已试 %d/3"%(phase+1))
			elif player.spin > 0:
				_show("move","留在陪练身边","回旋会随你移动，最多命中五次",next_to if distance>=208 else Vector2.ZERO,"已命中 %d/5"%_hits)
			elif (distance >= 208 if phase==2 else distance > [260,350][phase]):
				_show("move","靠近陪练","进入"+player.style+"范围后再出招",next_to,progress)
			elif phase == 1 and distance<110:
				var away:Vector2 = target.direction_to(player.pos) if distance>0 else Vector2.LEFT
				_show("move","后退一步","拉开距离，再把陪练拉回来",target+away*166,progress)
			else:
				_show("skill",goals[phase],effects_text[phase],target,progress)
		4:
			_show("potion","饮药恢复生命","消耗一瓶药，恢复 42 点生命")
		5:
			var i := _near_gate()
			phase = 0 if i<0 else 1
			if phase == 0:
				_show("move","走近任一面旗","看左侧的风险与奖励，两条路选一条")
			else:
				_show("interact","确认前往"+gates[i].title,gates[i].reward+" · "+gates[i].desc)
