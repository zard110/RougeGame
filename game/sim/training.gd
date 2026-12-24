extends "res://sim/run.gd"

# Keep the original bit positions in the profile. Only the journey order changes.
const ORDER := [0,1,4,2,3,5]
const TITLES := ["移动连斩","看招闪避","收镖破甲","流派试招","饮药回春","接镖出发"]
const STAGES := [1,1,8,8,1,1]
const ACTIONS := ["attack","dash","dart","skill","potion","interact"]
const STYLES := ["裂甲","牵引","回旋"]
const FEEDBACK_TICKS := 84
const STYLE_TICKS := 72
const WARNING_TICKS := 96
const WOUNDED_HP := 78

var lesson_index := 0
var phase := 0
var complete := false
var reviewing := false
var prompt := {}
var learned:Array[String] = []
var _hits := 0
var _evaded := false
var _showing_skill := false
var _spin_hp := 0
var _held := false
var _brake := Vector2.ZERO
var _hint := ""
var _hint_until := 0

func start_lesson(index:int) -> void:
	_start(index,false)

func advance_segment() -> bool:
	var next := ORDER.find(lesson_index)+1
	if not complete or next>=ORDER.size():
		return false
	_start(ORDER[next],true)
	return true

func _start(index:int,continuing:bool) -> void:
	var previous := player
	var same_place:bool = continuing and room_id==STAGES[index]
	var scene_time := room_tick
	var bandit:Dictionary = enemies[0] if continuing and index==1 else {}
	lesson_index = index
	phase = 0
	complete = false
	_hits = 0
	_evaded = false
	_showing_skill = false
	_held = false
	_brake = Vector2.ZERO
	_hint_until = 0
	learned = ["move"]
	for id in ORDER:
		if id == index:
			break
		learned.append(ACTIONS[id])
	start(29,STYLES[0])
	if STAGES[index] != 1:
		_enter(STAGES[index])
	title = TITLES[index]
	mechanisms.clear()
	if index == 3:
		# The elite guard from the alley's final wave steps in next.
		_wave = Rooms.info(room_id).waves.size()-1
		enemies.clear()
		_spawn_wave()
	enemies.resize(1 if index<4 else 0)
	_wave = Rooms.info(room_id).waves.size()
	player.pos = Vector2(520,460)
	if continuing:
		player.hp = previous.hp
		player.flasks = previous.flasks
	elif index in [0,1,4]:
		player.hp = WOUNDED_HP
	else:
		player.flasks -= 1
	if same_place:
		player.pos = previous.pos
		player.face = previous.face
		room_tick = scene_time
	match index:
		0:
			player.pos.x = 380
			enemies[0].pos = Vector2(748,460)
		1:
			if same_place:
				enemies[0] = bandit
			else:
				player.pos.x = 614
				enemies[0].pos = Vector2(771,460)
				enemies[0].hp = 8
			player.face = player.pos.direction_to(enemies[0].pos)
			_warn(enemies[0])
		2,3:
			enemies[0].pos = Vector2(760,460)
		4:
			if not same_place:
				player.pos.x = 454
		5:
			player.pos = Vector2(734,460)
			mode = "choice"
			gates.append({"pos":Vector2(1000,460),"title":"断铃驿"})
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
	if action == "interact" and phase == 0:
		# Entering the circle reveals the command. An earlier press cannot
		# confirm in the same tick as the first step into range.
		input.erase(action)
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
	var hp:int = player.hp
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
					_correct("挥空了，靠近后朝沙匪出刀")
				else:
					_hint_until = 0
					_hits = player.combo
					if _hits == 3:
						_pass("三刀连中","最后一刀击退沙匪。留神，他要还击了","已命中 3/3")
			if player.chain == 0:
				if _hits > 0:
					_correct("连招断了，按住连斩再来一次")
				_hits = 0
				enemies[0].hp = enemies[0].max_hp
		2:
			if stats.recalls != recalls:
				if stats.breaks > 0:
					_pass("收镖击碎两层甲","铜轮兵被震晕，铁卫却扛着重盾来了")
				else:
					_correct("红绳落空，瞄准铜轮兵脚下再投")
			elif not dart.is_empty() and phase == 0:
				_hint_until = 0
			elif input.get("dart",false) and player.dart_cd > 0:
				_correct("等镖冷却，再按一次",player.dart_cd)
		3:
			_check_skill(stats.skills > skills,stats.hits > hits,spin == 1)
		4:
			if stats.flasks == 1:
				_pass("饮药恢复 %d 点生命"%(player.hp-hp),"还剩 %d 瓶药，穿过机坊去接镖"%player.flasks)
		5:
			if not complete and actions.get("interact",false) and not _at_flag():
				_correct("离旗太远，先走进镖旗下的圆圈")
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

# Keep the yard open for healing. Only the departure flag uses choice mode.
func _finish_room() -> void:
	pass

func _at_flag() -> bool:
	return player.pos.distance_to(gates[0].pos) <= 88

func _choose() -> void:
	if not _at_flag():
		return
	_event("choice",gates[0].pos)
	phase = 1
	if reviewing:
		_pass("已完成重温","即将返回标题")
	else:
		_pass("接镖启程","前往断铃驿，开始第一趟护镖")

func _warn(e:Dictionary) -> void:
	_evaded = false
	e.face = e.pos.direction_to(player.pos)
	_prepare(e,"落刀","circle",player.pos,86,WARNING_TICKS)

func _hurt(power:int) -> void:
	# Keep the hit reaction even if a reader pauses for many attack cycles.
	super._hurt(mini(power,maxi(0,player.hp-60)))

func _play(actions:Dictionary) -> void:
	var origin:Vector2 = player.pos
	var dashes:int = stats.dashes
	var move:Vector2 = actions.get("move",Vector2.ZERO)
	if lesson_index==1 and actions.get("dash",false) and player.dash_cd<=1 and move.is_zero_approx():
		var away:Vector2 = enemies[0].pos.direction_to(origin)
		if origin.distance_to(_inside(origin+away*160))<=enemies[0].reach+player.radius:
			away = origin.direction_to(bounds.get_center())
		actions.move = away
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
	super._think(e)
	if e.windup == 0:
		e.cd = 60
		var hit := events.any(func(ev):return ev.type=="hurt")
		if _evaded and not hit:
			_pass("避开了这一刀","沙匪退了，趁现在治好旧伤")
		elif _evaded:
			_correct("换个方向闪避，落刀前别回到圈里",60)
		elif hit:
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
		player.skill_cd = STYLE_TICKS if hit else 24
		if not hit:
			_correct("没打中，靠近铁卫后再出招")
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
				var next := "回驿站收招吧" if reviewing else "去驿站接镖吧"
				_pass("回旋命中 %d 次"%_hits,"流派技默认冷却 6 秒。"+next,"已试 3/3")
			else:
				player.skill_cd = 0
				enemies[0].hp = _spin_hp
				_correct("没能连续命中，贴近铁卫再回旋")

func _correct(message:String,duration:=90) -> void:
	_hint = message
	_hint_until = tick+duration

func _pass(goal:String,effect:String,progress:="") -> void:
	complete = true
	_event("clear",player.pos)
	_show(ACTIONS[lesson_index],goal,effect,Vector2.ZERO,progress)

func _show(action:String,goal:String,effect:String,marker:=Vector2.ZERO,progress:="") -> void:
	if action not in learned:
		learned.append(action)
	var ready := not complete and not _showing_skill
	match action:
		"dash":
			var e:Dictionary = enemies[0]
			ready = ready and not _evaded and e.windup>0 and player.dash_cd<=1 and player.pos.distance_to(e.target)<=e.reach+player.radius
		"dart": ready = ready and player.dart_cd<=1
		"skill": ready = ready and player.skill_cd<=1
	prompt = {"action":action,"ready":ready,"goal":goal,"effect":effect if complete or _showing_skill or tick>=_hint_until else _hint,
		"marker":marker,"progress":progress}

func _guide() -> void:
	var target:Vector2 = enemies[0].pos if not enemies.is_empty() else Vector2.ZERO
	var distance:float = player.pos.distance_to(target)
	var next_to := target+target.direction_to(player.pos)*106
	match lesson_index:
		0:
			phase = 1 if distance<=136 else 0
			if phase == 0:
				_show("move","走近拦路的沙匪","旧伤未愈，走进金圈准备出刀",next_to)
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
				_show("dash","沙匪举刀，闪出红圈","朝移动方向突进，起步时短暂无敌")
		2:
			phase = 0 if dart.is_empty() else 1
			if phase == 0:
				if distance > 378:
					_show("move","靠近铜轮兵","距离太远，镖飞不到敌人身后",next_to)
				else:
					_show("dart","朝铜轮兵投镖","镖会飞到敌后，红绳连着你和镖",target)
			elif _line_dist(target,player.pos,dart.pos) <= 36+enemies[0].radius:
				_show("dart","再按收镖，沿绳破甲","红绳穿过铜轮兵，收回能削两层甲",target)
			else:
				_show("dart","收回偏镖，重新瞄准","也可先移动，让红绳穿过铜轮兵",target)
		3:
			var goals := ["裂甲 · 击碎重甲","牵引 · 拉近铁卫","回旋 · 连续命中"]
			var effects_text := ["重击前方铁卫，削去四层甲","拉近周围敌兵，打断并眩晕","贴近铁卫，持续攻击周围敌人"]
			var progress := "已试 %d/3"%phase
			var radius:int = enemies[0].radius
			var too_far:bool = distance>=188+radius if phase==2 else distance>[240,330][phase]+radius
			if _showing_skill:
				var result := "四层甲全碎了，接着试试牵引" if phase==0 else "铁卫已被拉到身边，正适合用回旋"
				_show("skill",player.style+"命中",result,Vector2.ZERO,"已试 %d/3"%(phase+1))
			elif player.spin > 0:
				_show("move","留在铁卫身边","回旋会随你移动，最多命中五次",next_to if too_far else Vector2.ZERO,"已命中 %d/5"%_hits)
			elif too_far:
				_show("move","靠近铁卫","进入"+player.style+"范围后再出招",next_to,progress)
			elif phase == 1 and distance<110:
				var away:Vector2 = target.direction_to(player.pos) if distance>0 else Vector2.LEFT
				_show("move","后退一步","拉开距离，再把铁卫拉回来",target+away*166,progress)
			else:
				_show("skill",goals[phase],effects_text[phase],target,progress)
		4:
			_show("potion","饮药疗伤","消耗一瓶药，恢复 42 点生命")
		5:
			phase = 1 if _at_flag() else 0
			if phase == 0:
				_show("move","走到镖旗旁","走进旗圈，准备结束重温" if reviewing else "走进旗圈，准备接下第一趟镖")
			elif reviewing:
				_show("interact","确认结束重温","与镖旗互动，返回标题")
			else:
				_show("interact","确认接镖","与镖旗互动，启程前往断铃驿")
