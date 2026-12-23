extends Node2D

const Actors := preload("res://view/actors.gd")
var stage_light := Color.WHITE
var stage_ray := Vector2(-.4,.65)
var stage_edge := 0.
var stage_fx := preload("res://art/stage/fx.gd").new()
const BRUSH := preload("res://fonts/MaShanZheng.ttf")
const BODY := preload("res://fonts/NotoSansSC.ttf")
const INK := Color("10232a")
const GOLD := Color("efbf70")
const IVORY := Color("fff0cd")
const RED := Color("de412b")
const JADE := Color("76e5c4")
var actors := Actors.new()
var details := preload("res://view/scenery.gd").new()
var ink_overlay := preload("res://view/overlay.gd").new()
var body := FontVariation.new()
var sim
var settings:Dictionary
var touch_ui := false
var low:bool
var time:float
var offset := Vector2.ZERO
var prev_targets := {}
var prev_tick := -2
var prev_room := -1
var damage := []
var field := FloorLayer.new()
var near_cut := FloorLayer.new()
var close := false
var order:Array = []

# Separate canvas layers let masked character sprites cast a reflection
# between the contact shadows and the raised edge of a slash.
class FloorLayer extends Node2D:
	var sim
	var details
	var low:bool
	var touch_ui:bool
	var time:float
	var offset:Vector2
	var body:Font
	var wrist := Vector2.ZERO

	func sync(c) -> void:
		sim = c.sim
		details = c.details
		low = c.low
		touch_ui = c.touch_ui
		time = c.time
		offset = c.offset
		body = c.body
		wrist = c.actors.painted.poses.get(0,{}).get("hand",Vector2(0,-103))
		queue_redraw()

	func label(pos:Vector2,msg:String,size:int,col := IVORY,brush := false,center := false) -> void:
		var f:Font = BRUSH if brush else body
		if center:
			pos.x -= f.get_string_size(msg,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x*.5
		draw_string(f,pos.round(),msg,HORIZONTAL_ALIGNMENT_LEFT,-1,size,col)

func _init() -> void:
	body.base_font = BODY
	body.variation_opentype = {0x77676874: 560}
	field.z_index = -4
	near_cut.z_index = -2
	add_child(field)
	add_child(near_cut)
	field.draw.connect(_floor)
	near_cut.draw.connect(_cut)

func present(run,options:Dictionary) -> void:
	sim = run
	settings = options
	low = settings.low_fx
	time = sim.tick/60.0
	actors.c = self
	actors.prepare(sim)
	details.prepare(self,run,low)
	offset = _impact_offset()
	close = false
	var p:Dictionary = sim.player
	order = sim.enemies.duplicate()
	order.append(p)
	order.sort_custom(func(a,b):return a.pos.y<b.pos.y)
	for e in sim.enemies:
		var diff:Vector2 = (e.pos-p.pos).abs()
		if diff.x<(174 if e.boss else 91) and diff.y<(195 if e.boss else 130):
			close = true
			order.erase(p)
			order.append(p)
			break
	field.sync(self)
	near_cut.sync(self)
	_collect_hits()
	queue_redraw()

func _impact_offset() -> Vector2:
	if low:
		return Vector2.ZERO
	var p:Dictionary = sim.player
	var kick:Vector2 = Vector2.from_angle(sim.tick*2.2)*p.flash*.41
	for fx in sim.effects:
		var age:int = fx.max_life-fx.life
		if age>=6:
			continue
		var heavy:bool = fx.kind=="break" or (fx.kind=="hit" and p.combo==3)
		if heavy:
			var dir:Vector2 = p.pos.direction_to(fx.pos)
			var amount:float = (3.9 if fx.kind=="break" else 2.15)*(1.-age/6.)
			if amount>kick.length():
				kick = (dir+Vector2(.09,-.21))*amount*cos(age*1.38)
	return kick.limit_length(4.5)

func label(pos:Vector2,msg:String,size:int,col := IVORY,brush := false,center := false) -> void:
	var f:Font = BRUSH if brush else body
	if center:
		pos.x -= f.get_string_size(msg,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x*.5
	draw_string(f,pos.round(),msg,HORIZONTAL_ALIGNMENT_LEFT,-1,size,col)

func plate(x:float,y:float,w:float,h:float,tone := INK,bevel := 6.0) -> void:
	var v := PackedVector2Array([Vector2(x+bevel,y),Vector2(x+w,y),Vector2(x+w,y+h-bevel),Vector2(x+w-bevel,y+h),Vector2(x,y+h),Vector2(x,y+bevel)])
	draw_colored_polygon(v,tone)
	v.append(v[0])
	draw_polyline(v,GOLD,1,true)

func diamond(q:Vector2,r:float,col:Color) -> void:
	draw_colored_polygon([q+Vector2.LEFT*r,q+Vector2.UP*r,q+Vector2.RIGHT*r,q+Vector2.DOWN*r],col)

func _floor() -> void:
	if not sim:
		return
	background(sim.player.pos)
	details.paint(field,sim,offset,low)
	for trap in sim.mechanisms:
		mechanism(trap)
	for e in sim.enemies:
		if e.windup>0:
			telegraph(e)
	for g in sim.gates:
		ink_overlay.flag(field,g)
	if "lesson_index" in sim:
		ink_overlay.destination(field)
	for u in order:
		stage_light = details.sample(u.pos)
		stage_ray = details.ray_at(u.pos)
		details.ground(field,actors,u,u.pos+offset,low)

func _cut() -> void:
	if not sim:
		return
	for fx in sim.effects:
		if fx.kind in ["slash","skill","hit","death"]:
			stage_fx.paint(near_cut,fx)

func _draw() -> void:
	if not sim:
		return
	var p:Dictionary = sim.player
	var action := 0.0
	for fx in sim.effects:
		if fx.kind in ["cast","recall","slash","skill"]:
			action = maxf(action,sin(sqrt(1.0-float(fx.life-1)/fx.max_life)*PI))
	for u in order:
		var q:Vector2 = u.pos+offset
		stage_light = details.sample(u.pos)
		stage_ray = details.ray_at(u.pos)
		stage_edge = (1. if close else maxf(.001,.53-details.lit)) if u==p else 0.
		if close and u!=p:
			var gap:Vector2 = (u.pos-p.pos).abs()
			var overlap := (gap/(Vector2(157,158) if u.boss else Vector2(83,110))).length()
			var light := lerpf(.82,1.,smoothstep(.63,1.05,overlap))
			stage_light *= Color(light,light,light)
		if u==p and u.dash>0 and not low:
			for i in [3,2,1]:
				actors.actor(u,q-u.vel*i,time-i*.02,low,action,sim.dart.is_empty(),.38-i*.075)
		actors.actor(u,q,time,low,action,sim.dart.is_empty())
	if near_cut.get_index()!=get_child_count()-1:
		near_cut.move_to_front()
	stage_fx.begin_frame(self)
	for e in sim.enemies:
		enemy_health(e,e.pos+offset)
	if not sim.dart.is_empty() and not sim.effects.any(func(f):return f.kind=="cast"):
		tether(sim.dart.pos+offset)
	for shot in sim.shots:
		var q:Vector2 = shot.pos+offset
		stage_fx.projectile(self,shot,q)
	for fx in sim.effects:
		if fx.kind not in ["slash","skill","hit","death"]:
			effect(fx)
	details.foreground(self,sim,offset)
	for item in damage:
		var pt:Vector2 = item.at + Vector2(0,-1.32*(sim.tick-item.tick))
		var value := str(item.amount)
		# Keep damage numbers clear of the armour-break label at the same hit.
		var center := Vector2(6*value.length(),-8)
		pt = stage_fx.reserve(pt+center,Vector2(2*center.x+9,30))-center
		draw_string_outline(body,pt,value,HORIZONTAL_ALIGNMENT_LEFT,-1,21,6,INK)
		label(pt,value,21,GOLD if item.amount>=40 else IVORY)
	for gate in sim.gates:
		gate_panel(gate)
	hud()

func background(pos:Vector2) -> void:
	details.background(pos,offset,low)

func telegraph(e:Dictionary) -> void:
	details.warning(field,e,offset)

func enemy_health(e:Dictionary,q:Vector2) -> void:
	var height:float = {"blade":145,"guard":160,"bow":160,"puppet":153,"twins":194,"camel":220,"bird":201,"kite":129}.get(e.kind,148)
	q.y -= height*(1.08 if e.elite else 1.)+14.
	var active:bool = e.windup>0 or e.stun>0
	if e.boss and not active:
		return
	q.y = maxf(q.y,126 if active else 97)
	if active:
		var text:String = e.move if e.windup>0 else "眩晕"
		if e.kind=="bird" and text in ["吞风","回卷"]:
			text += " · 收镖反制"
		var w:float = maxf(86,19*text.length()+31)
		q = stage_fx.reserve(q-Vector2(0,13),Vector2(w+8,54))+Vector2(0,13)
		var top := q-Vector2(w*.5,38)
		ink_overlay.swash(self,Rect2(top,Vector2(w,34)),Color("932317") if e.windup>0 else Color("20343c"))
		ink_overlay.lettering(self,q-Vector2(0,14),text,18,IVORY,false,1)
	else:
		q = stage_fx.reserve(q,Vector2(85,22))
	if e.boss:
		return
	var w := 74. if e.elite else 59.
	draw_texture_rect(details.glow,Rect2(q-Vector2(w,12),Vector2(2*w,24)),false,Color("2414106e"))
	ink_overlay.swash(self,Rect2(q-Vector2(w*.5+12,6),Vector2(w+24,13)),Color("291712"))
	draw_rect(Rect2(q-Vector2(w*.5,2),Vector2(w,4)),Color("512225"))
	var left := q-Vector2(w*.5,0)
	var end := left+Vector2(w*e.hp/e.max_hp,0)
	draw_line(left,end,Color("e14628"),4.0,true)
	draw_line(left-Vector2(0,1.5),end-Vector2(0,1.5),Color("ffac59"),1.1,true)
	if e.elite:
		diamond(left-Vector2(6,0),6,INK)
		diamond(left-Vector2(6,0),4,GOLD)
	for i in e.max_armor:
		var point := q+Vector2((i-(e.max_armor-1)*.5)*11,8)
		diamond(point,5.2,INK)
		diamond(point,3.45,GOLD if e.armor>i else Color("68554c"))

func tether(q:Vector2) -> void:
	stage_fx.tether(self,actors.hand,q)

func effect(f:Dictionary) -> void:
	stage_fx.paint(self,f)

func gate_panel(g:Dictionary) -> void:
	# The pole and marker stay behind the hero. Only motes pass in front.
	if not low and sim.player.pos.distance_to(g.pos)<=88:
		for i in 9:
			var u := fposmod(time*.58+i*.618,1.0)
			var mote:Vector2 = g.pos+Vector2(78*cos(i*2.4)+u*14,25*sin(i*2.4)-u*74)
			draw_line(mote,mote+Vector2(1.7,-4),Color(GOLD,sin(u*PI)),2.1,true)

func hud() -> void:
	ink_overlay.hud(self)

func _above_dock(_q:Vector2) -> bool:
	# The controls sit outside the walkable area and never move to the top.
	return false

func _place_docks() -> void:
	pass

func mechanism(trap:Dictionary) -> void:
	var q:Vector2 = trap.pos+offset
	var tint:Color = Color.WHITE if trap.active else Color(.47,.58,.58,.6)
	match trap.kind:
		"saw","lock":
			ink_overlay.tool(field,trap,tint)
		"wind":
			details.wind(field,trap,q)

# Only compare consecutive simulation ticks. A restored game starts a new history.
func _collect_hits() -> void:
	if low or sim.room!=prev_room or sim.tick<prev_tick or sim.tick>prev_tick+1:
		prev_targets.clear()
		damage.clear()
	elif sim.tick==prev_tick:
		return
	prev_tick = sim.tick
	prev_room = sim.room
	if low:
		return
	damage = damage.filter(func(h):return sim.tick-h.tick<21)
	var next := {}
	for e in sim.enemies:
		next[e.id] = {"hp":e.hp,"pos":e.pos}
	for id in prev_targets:
		var old:Dictionary = prev_targets[id]
		var loss:int = old.hp - next.get(id,{}).get("hp",0)
		if loss>0:
			var side := -1.0 if old.pos.x<sim.player.pos.x else 1.0
			var pt:Vector2 = old.pos+Vector2(67*side-13,-73)
			damage.append({"tick":sim.tick,"at":pt.clamp(Vector2(9,171),Vector2(1230,641)),"amount":loss})
	prev_targets = next
