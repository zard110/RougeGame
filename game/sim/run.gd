extends RefCounted

const Rooms := preload("res://sim/rooms.gd")
const Relics := preload("res://sim/relics.gd")
const Boss := preload("res://sim/boss.gd")
const Traps := preload("res://sim/traps.gd")
const SAVE_VERSION := 1
const ELITE_NAMES := {"blade":"赤巾头领","bow":"飞羽校尉","guard":"镇关铁卫"}
const SAVE_KEYS := [
	"mode","room","chapter","chapter_title","room_id","title","seed_value","route",
	"upgrades","stats","tick","room_tick","player","enemies","shots","effects","gates",
	"dart","mechanisms","_next_id","_wave","_wave_wait"
]
const FOES := {
	# display name, health, armour, stride per tick, damage
	"blade":["弯刀沙匪",78,0,2.25,9],
	"bow":["沙弓手",64,0,1.6,8],
	"guard":["铁盾卒",136,2,1.85,13],
	"camel":["铁甲驮将",1240,7,2.55,18],
	"puppet":["绞线剪傀",124,0,2.85,11],
	"wheel":["铜轮兵",164,2,2.1,13],
	"kite":["纸鸢",103,0,2.55,11],
	"twins":["双生剪傀",940,4,3.1,15],
	"bird":["吞风巨鸢",2450,7,3.3,19],
}
const bounds := Rect2(64,225,1152,415)
var mode := "combat"
var room := 1
var chapter := 1
var room_id := 1
var chapter_title := ""
var title := ""
var seed_value := 0
var route := ""
var upgrades := []
var stats := {}
var tick := 0
var room_tick := 0
var player := {}
var enemies := []
var shots := []
var effects := []
var gates := []
var events := []
var dart := {}
var mechanisms := []
var _next_id := 0
var _wave := 0
var _wave_wait := 0
var _rng := RandomNumberGenerator.new()

func start(new_seed:int, style:String) -> void:
	seed_value = new_seed
	_rng.seed = new_seed
	room = 1
	route = ""
	upgrades.clear()
	tick = 0
	_next_id = 0
	stats = {"hits":0,"kills":0,"flasks":0,"damage":0,"boss_moves":{},"locks":0,"cuts":0,"counters":0,
		"slashes":0,"casts":0,"recalls":0,"skills":0,"dashes":0,"breaks":0,"taken":0,"rear":0}
	player = {
		"style":style,"hp":120,"max_hp":120,"flasks":3,"max_flasks":3,"radius":17,
		"attack_cd":0,"combo":1,"chain":0,"dash_cd":0,"dart_cd":0,"skill_cd":0,
		"dash":0,"iframes":0,"flash":0,"flask_cd":0,"spin":0,
		"pos":Vector2.ZERO,"vel":Vector2.ZERO,"face":Vector2.RIGHT
	}
	events.clear()
	_enter(1)

func is_boss() -> bool:
	return room % 4 == 0

func story() -> Array[String]:
	var lines:Array[String] = []
	lines.assign(Rooms.info(room_id).get("story",[]))
	return lines

func ending() -> Array[String]:
	var lines:Array[String] = []
	lines.assign(Rooms.ENDING)
	return lines

func snapshot() -> Dictionary:
	var data := {"version":SAVE_VERSION,"rng":_rng.state}
	for key in SAVE_KEYS:
		data[key] = get(key)
	return data.duplicate(true)

func restore(data:Dictionary) -> bool:
	if data.get("version") != SAVE_VERSION or not data.has_all(SAVE_KEYS) or not data.has("rng"):
		return false
	if not Rooms.ROOMS.has(data.room_id) or data.mode not in ["combat","choice","win","loss"]:
		return false
	for key in SAVE_KEYS:
		if typeof(data[key]) != typeof(get(key)):
			return false
	var copy := data.duplicate(true)
	for key in SAVE_KEYS:
		set(key,copy[key])
	_rng.seed = seed_value
	_rng.state = copy.rng
	events.clear()
	return true

func _enter(id:int) -> void:
	room_id = id
	chapter = 1 + floori((id-1)/6.0)
	chapter_title = Rooms.CHAPTERS[chapter-1]
	var info := Rooms.info(id)
	title = info.get("title","")
	mode = "combat"
	room_tick = 0
	_wave = 0
	_wave_wait = 0
	enemies.clear()
	shots.clear()
	effects.clear()
	dart.clear()
	gates.clear()
	mechanisms = Traps.build(info.get("traps",[]))
	player.pos = Vector2(232,437)
	player.face = Vector2.RIGHT
	player.vel = Vector2.ZERO
	for key in ["attack_cd","dash","dash_cd","dart_cd","skill_cd","chain","iframes","flash","flask_cd","spin"]:
		player[key] = 0
	_spawn_wave()

func _spawn_wave() -> void:
	var waves:Array = Rooms.info(room_id).get("waves",[])
	if _wave >= waves.size():
		return
	for slot in waves[_wave]:
		var kind:String = slot[0]
		var spec:Array = FOES[kind]
		var boss := kind in ["camel","twins","bird"]
		var elite:bool = slot.size()>3 and slot[3]
		var hp:int = spec[1]*2+48 if elite else spec[1]
		var armor:int = spec[2]+2 if elite else spec[2]
		_next_id += 1
		var pos := Vector2(slot[1],slot[2])
		enemies.append({
			"id":_next_id,"kind":kind,"name":ELITE_NAMES[kind] if elite else spec[0],"elite":elite,"boss":boss,"phase":1,
			"pos":pos,"vel":Vector2.ZERO,"face":Vector2.LEFT,"hp":hp,"max_hp":hp,
			"armor":armor,"max_armor":armor,"speed":spec[3],"damage":spec[4]+(4 if elite else 0),
			"radius":42 if boss else (28 if elite else 20),"flash":0,"stun":0,"windup":0,"windup_max":0,"spread":0.0,
			"move":"","target":pos,"reach":0,"shape":"circle","cd":_rng.randi_range(38,60),
			"recover":0,"sequence":0
		})
	_wave += 1

func _finish_room() -> void:
	shots.clear()
	dart.clear()
	mechanisms.clear()
	player.dash = 0
	player.spin = 0
	player.vel = Vector2.ZERO
	if room == 12:
		mode = "win"
		_event("win",player.pos)
		return
	mode = "choice"
	var exits:Array = Rooms.info(room_id).get("gates",[])
	var rewards:Array = Relics.offer(seed_value,route.length()) if exits.size()==2 else []
	for i in exits.size():
		var gate:Array = exits[i]
		var reward := "补给" if is_boss() else "歇脚"
		var desc := "恢复 36 点生命，补 1 瓶药" if is_boss() else "恢复 24 点生命"
		var pos := Vector2(1000,430)
		if exits.size()==2:
			reward = rewards[i]
			desc = Relics.TEXT[reward]
			pos.y = 326+208*i
		gates.append({"pos":pos,"title":gate[0],"reward":reward,"risk":gate[1],"desc":desc})
	_event("clear",player.pos)

func _choose() -> void:
	for i in gates.size():
		var gate:Dictionary = gates[i]
		if player.pos.distance_to(gate.pos) > 88:
			continue
		var id:int = 6*(chapter-1) + [0,2,4,6][room%4] + i
		if room%4 == 0:
			id += 7
		if not Rooms.ROOMS.has(id):
			return
		if gates.size() == 2:
			route += str(i)
			_grant(gate.reward)
		elif is_boss():
			player.flasks = mini(player.flasks+1,player.max_flasks)
			_heal(36)
		else:
			_heal(24)
		_event("choice",gate.pos)
		room += 1
		_enter(id)
		return

func _grant(reward:String) -> void:
	upgrades.append(reward)
	match reward:
		"水囊":
			player.max_hp += 32
			_heal(32)
		"镖局令":
			player.max_flasks += 2
			player.flasks = player.max_flasks

func step(actions:Dictionary) -> void:
	events.clear()
	if mode != "combat" and mode != "choice":
		return
	tick += 1
	room_tick += 1
	for fx in effects:
		fx.life -= 1
	effects = effects.filter(func(f):return f.life>0)
	_play(actions)
	if mode == "choice":
		if actions.get("interact",false):
			_choose()
		return
	Traps.step(self)
	for e in enemies:
		if e.hp > 0:
			_think(e)
	_update_shots()
	enemies = enemies.filter(func(e):return e.hp>0)
	if player.hp <= 0:
		mode = "loss"
		_event("loss",player.pos)
	elif enemies.is_empty():
		if _wave >= Rooms.info(room_id).get("waves",[]).size():
			_finish_room()
		elif _wave_wait == 0:
			_wave_wait = 64
		else:
			_wave_wait -= 1
			if _wave_wait == 0:
				_spawn_wave()

func _inside(p:Vector2) -> Vector2:
	return p.clamp(bounds.position,bounds.end)

func _aim(raw:Vector2) -> Vector2:
	if raw.length_squared() > 0.01:
		return raw.normalized()
	var best := INF
	var dir:Vector2 = player.face
	for e in enemies:
		var d:Vector2 = e.pos-player.pos
		if e.hp > 0 and d.length_squared() < best and not d.is_zero_approx():
			dir = d.normalized()
			best = d.length_squared()
	return dir

func _play(a:Dictionary) -> void:
	for key in ["attack_cd","dash_cd","skill_cd","dart_cd","chain","iframes","flash","flask_cd"]:
		player[key] = maxi(0,player[key]-1)
	var movement:Vector2 = a.get("move",Vector2.ZERO).limit_length(1.0)
	if a.get("dash",false) and player.dash_cd == 0:
		player.dash = 10
		player.dash_cd = 48 if "轻身符" in upgrades else 60
		player.iframes = maxi(player.iframes,24 if "踏雪靴" in upgrades else 18)
		player.vel = (player.face if movement.is_zero_approx() else movement.normalized())*16
		stats.dashes += 1
		_fx("dash",player.pos,_inside(player.pos+player.vel*10),26,10)
	if player.dash > 0:
		player.dash -= 1
	else:
		player.vel = movement*Vector2(5.2,4.35)
	if not player.vel.is_zero_approx():
		player.face = player.vel.normalized()
	player.pos = _inside(player.pos+player.vel)
	if a.get("potion",false) and player.flask_cd == 0 and player.flasks > 0 and player.hp < player.max_hp:
		player.flasks -= 1
		player.flask_cd = 40
		stats.flasks += 1
		_heal(66 if "金疮散" in upgrades else 42)
	if mode != "combat":
		return
	var dir := _aim(a.get("aim",Vector2.ZERO))
	if a.get("dart",false) and player.dart_cd == 0:
		player.face = dir
		_throw_or_recall(dir)
	if a.get("skill",false) and player.skill_cd == 0:
		_skill(dir)
	if player.spin > 0:
		player.spin -= 1
		if player.spin % 12 == 0:
			_fx("skill",player.pos,player.pos,188,11)
			for e in enemies:
				if player.pos.distance_to(e.pos) < 188+e.radius:
					_strike(e,_skill_power(29),1)
	if a.get("attack",false) and player.attack_cd == 0:
		_slash(dir)

func _heal(amount:int) -> void:
	if player.hp < player.max_hp:
		player.hp = mini(player.max_hp,player.hp+amount)
		_fx("heal",player.pos,player.pos,45,26)

func _slash(dir:Vector2) -> void:
	player.combo = player.combo%3+1 if player.chain>0 else 1
	player.chain = 42
	player.face = dir
	player.attack_cd = [14,16,22][player.combo-1]
	if "流星砂" in upgrades:
		player.attack_cd -= 3
	var reach := 138 if player.combo == 3 else 116
	if "长柄刀" in upgrades:
		reach += 42
	var power:int = [18,20,32][player.combo-1]
	if "磨刃石" in upgrades:
		power += 4
	if "压阵刀" in upgrades and player.combo == 3:
		power += 22
	var shred := 1 if "碎甲钉" in upgrades and player.combo == 3 else 0
	stats.slashes += 1
	_fx("slash",player.pos,player.pos+dir*reach,reach,10)
	for e in enemies:
		var delta:Vector2 = e.pos-player.pos
		if delta.length() <= reach+e.radius and (delta.length() <= 40 or delta.normalized().dot(dir)>-0.12):
			_strike(e,power,shred)
			if player.combo == 3 and e.armor == 0 and not e.boss and e.windup == 0:
				e.pos = _inside(e.pos+dir*23)

func _throw_or_recall(dir:Vector2) -> void:
	if dart.is_empty():
		stats.casts += 1
		dart = {"pos":_inside(player.pos + dir*378)}
		player.dart_cd = 8
		_fx("cast",player.pos,dart.pos,12,9)
		if "燕尾镖" in upgrades:
			for e in enemies:
				if _line_dist(e.pos,player.pos,dart.pos) <= 12+e.radius:
					_strike(e,16,0)
	else:
		stats.recalls += 1
		var radius := 72 if "引沙铃" in upgrades else 36
		_fx("recall",dart.pos,player.pos,radius,14)
		Traps.recall(self,radius)
		for e in enemies:
			if _line_dist(e.pos,player.pos,dart.pos) <= radius+e.radius:
				if e.kind=="bird" and e.windup>0 and e.move in ["吞风","回卷"]:
					e.stun = 43
					e.windup = 0
					stats.counters += 1
					_strike(e,68,2)
				_strike(e,60 if "穿甲锥" in upgrades else 42,4 if "鹰爪钩" in upgrades else 2)
		player.dart_cd = 30 if "回风结" in upgrades else 45
		if "追星纹" in upgrades:
			player.skill_cd = maxi(0,player.skill_cd-24)
		dart = {}

func _line_dist(p:Vector2,from:Vector2,to:Vector2) -> float:
	if from.is_equal_approx(to):
		return p.distance_to(from)
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p,from,to))

func _skill_power(power:int) -> int:
	return roundi(power*1.5) if "赤心印" in upgrades else power

func _skill(dir:Vector2) -> void:
	player.face = dir
	player.skill_cd = 270 if "换气诀" in upgrades else 360
	stats.skills += 1
	match player.style:
		"牵引":
			_fx("skill",player.pos,player.pos,330,19)
			for e in enemies:
				if player.pos.distance_to(e.pos) <= 330+e.radius:
					_strike(e,_skill_power(53),2)
					if not e.boss:
						e.pos = _inside(player.pos+player.pos.direction_to(e.pos)*64)
						e.stun = 28
						e.windup = 0
		"回旋":
			player.spin = 49
		_:
			_fx("skill",player.pos,player.pos+dir*240,240,17)
			for e in enemies:
				var d:Vector2 = e.pos-player.pos
				if d.length() <= 240+e.radius and d.dot(dir)>=-32:
					_strike(e,_skill_power(96),4)

func _strike(e:Dictionary,power:int,shred:int) -> void:
	if e.hp <= 0:
		return
	if "断玉佩" in upgrades and e.hp*10<=e.max_hp*3:
		power = roundi(power*1.5)
	var behind:bool = e.kind=="camel" and (player.pos-e.pos).dot(e.face)<-12
	if behind:
		stats.rear += 1
		power = roundi(power*1.3)
	if e.armor > 0:
		e.armor = maxi(0,e.armor-shred)
		if e.armor == 0:
			stats.breaks += 1
			if "破阵旗" in upgrades:
				power += 38
			if "续命线" in upgrades:
				_heal(7)
			e.stun = 56
			e.windup = 0
			_fx("break",e.pos,e.pos,64,21)
		elif not behind:
			power = maxi(1,power/3)
	e.flash = 6
	stats.damage += mini(e.hp,power)
	stats.hits += 1
	e.hp = maxi(0,e.hp-power)
	if e.boss:
		Boss.phase(self,e)
	_fx("hit",e.pos,e.pos,24,8)
	if e.hp <= 0:
		stats.kills += 1
		shots = shots.filter(func(s):return s.get("owner",0)!=e.id)
		if "饮月碗" in upgrades:
			_heal(4)
		_fx("death",e.pos,e.pos,48,20)

func _hurt(power:int) -> void:
	if player.iframes > 0 or player.hp <= 0:
		return
	if "驼绒袄" in upgrades:
		power = maxi(1,power-3)
	player.iframes = 56 if "铜护腕" in upgrades else 38
	player.flash = 10
	stats.taken += mini(power,player.hp)
	player.hp = maxi(0,player.hp-power)
	_event("hurt",player.pos)

func _think(e:Dictionary) -> void:
	e.vel = Vector2.ZERO
	e.flash = maxi(0,e.flash-1)
	e.cd = maxi(0,e.cd-1)
	if e.stun > 0:
		e.stun -= 1
		return
	if e.windup > 0:
		e.windup -= 1
		if e.windup == 0:
			_release(e)
		return
	if e.recover > 0:
		e.recover -= 1
		return
	var delta:Vector2 = player.pos-e.pos
	var dist := delta.length()
	if dist > 0:
		e.face = delta.normalized()
	if e.boss:
		Boss.think(self,e,dist)
	elif e.kind=="puppet":
		if dist>145:
			_walk(e,(e.face+e.face.orthogonal()*(0.54 if e.id%2 else -0.54)).normalized())
		elif e.cd==0:
			_prepare(e,"割线","circle",e.pos+e.face*85,105,37)
	elif e.kind=="wheel":
		if dist>432:
			_walk(e,e.face)
		elif e.cd==0:
			_prepare(e,"飞轮","line",_inside(e.pos+e.face*(dist+115)),47,39)
	elif e.kind=="kite":
		if dist>550:
			_walk(e,e.face)
		elif e.cd==0:
			e.spread = PI*0.18
			_prepare(e,"落羽","fan",e.pos+e.face*624,624,39)
		elif dist<230:
			_walk(e,-e.face)
	elif e.kind == "bow":
		if dist < 720 and e.cd == 0:
			if e.elite:
				e.spread = PI*0.21
				_prepare(e,"飞羽","fan",e.pos+e.face*792,792,49)
			else:
				_prepare(e,"流矢","line",player.pos,10,52)
		elif dist > 550:
			_walk(e,e.face)
	elif e.kind=="guard" and e.elite and dist<360 and e.cd==0:
		_prepare(e,"突阵","line",_inside(e.pos+e.face*(dist+48)),63,43)
	elif dist <= 98:
		if e.cd == 0:
			if e.kind == "guard":
				_prepare(e,"盾撞","line",_inside(e.pos+e.face*145),52,52)
			elif e.elite:
				_prepare(e,"断流","circle",e.pos+e.face*52,122,36)
			else:
				_prepare(e,"弯刀","circle",e.pos+e.face*60,86,40)
	else:
		_walk(e,e.face)

func _walk(e:Dictionary,dir:Vector2) -> void:
	var push := Vector2.ZERO
	for other in enemies:
		if other.id != e.id and other.hp > 0:
			var sep:Vector2 = e.pos-other.pos
			if sep.length() < other.radius+e.radius+14:
				push += sep.normalized()*1.4
	e.vel = (dir+push).limit_length(1.0)*e.speed
	e.pos = _inside(e.pos+e.vel)

func _prepare(e:Dictionary,label:String,shape:String,target:Vector2,reach:int,duration:int) -> void:
	e.move = label
	e.shape = shape
	e.target = target
	e.reach = reach
	e.windup = duration
	e.windup_max = duration
	e.sequence += 1

func _release(e:Dictionary) -> void:
	if e.boss:
		Boss.release(self,e)
		return
	e.recover = 26
	e.cd = _rng.randi_range(55,75)
	if e.shape=="fan":
		_fan(e,3 if e.kind=="kite" else 5)
		return
	if e.kind == "bow":
		e.cd += 38
		shots.append({"owner":e.id,"pos":e.pos,"vel":e.face*7,"radius":10,"damage":e.damage,"life":210})
		_event("shoot",e.pos)
		return
	_impact(e)
	if e.move=="突阵":
		_prepare(e,"碎地","circle",e.pos,143,33)
	elif e.move=="断流":
		_prepare(e,"回斩","circle",e.pos,135,30)

func _fan(e:Dictionary,count:int) -> void:
	for i in count:
		var angle:float = lerpf(-e.spread,e.spread,float(i)/(count-1))
		shots.append({"owner":e.id,"pos":e.pos,"vel":e.face.rotated(angle)*8,"radius":10,"damage":e.damage,"life":int(e.reach/8)})
	_event("shoot",e.pos)

func _impact(e:Dictionary) -> void:
	var dist:float = player.pos.distance_to(e.target)
	var center:Vector2 = e.target
	if e.kind in ["puppet","twins"] and not dart.is_empty():
		var crosses:bool = _line_dist(e.target,player.pos,dart.pos)<=e.reach
		if e.shape=="line":
			crosses = crosses or Geometry2D.segment_intersects_segment(e.pos,e.target,player.pos,dart.pos)!=null
		if crosses:
			stats.cuts += 1
			_fx("break",dart.pos,dart.pos,46,12)
			dart = {}
			player.dart_cd = 52
	if e.shape == "line":
		dist = _line_dist(player.pos,e.pos,e.target)
		e.pos = _inside(e.target)
	if dist <= e.reach+player.radius:
		_hurt(e.damage)
	_fx("boom",center,center,e.reach,10)

func _update_shots() -> void:
	for shot in shots:
		shot.pos += shot.vel
		shot.life -= 1
		if shot.pos.distance_to(player.pos) <= shot.radius+player.radius:
			_hurt(shot.damage)
			shot.life = 0
	shots = shots.filter(func(s):return s.life > 0 and bounds.grow(42).has_point(s.pos))

func _event(kind:String,pos:Vector2) -> void:
	events.append({"type":kind,"pos":pos})

func _fx(kind:String,pos:Vector2,to:Vector2,radius:int,life:int) -> void:
	effects.append({"kind":kind,"pos":pos,"to":to,"radius":radius,"life":life,"max_life":life})
	_event(kind,pos)
