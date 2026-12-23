extends Node2D

const Actors := preload("res://view/actors.gd")
const ROAD := preload("res://art/road.png")
const BRUSH := preload("res://fonts/MaShanZheng.ttf")
const BODY := preload("res://fonts/NotoSansSC.ttf")
const INK := Color("10232a")
const GOLD := Color("efbf70")
const IVORY := Color("fff0cd")
const RED := Color("de412b")
const JADE := Color("76e5c4")
var actors := Actors.new()
var body := FontVariation.new()
var sim
var settings:Dictionary
var low:bool
var time:float
var offset := Vector2.ZERO

func _init() -> void:
	body.base_font = BODY
	body.variation_opentype = {0x77676874: 560}

func present(run,options:Dictionary) -> void:
	sim = run
	settings = options
	low = settings.low_fx
	time = sim.tick/60.0
	actors.c = self
	queue_redraw()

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

func _draw() -> void:
	if not sim:
		return
	var p:Dictionary = sim.player
	offset = Vector2.ZERO
	if p.flash>0 and not low:
		offset = Vector2.from_angle(sim.tick*2.2)*p.flash*.45
	background(p.pos)
	var action := 0.0
	for fx in sim.effects:
		if fx.kind in ["cast","recall","slash","skill"]:
			action = maxf(action,sin(sqrt(1.0-float(fx.life-1)/fx.max_life)*PI))
	for e in sim.enemies:
		if e.windup>0:
			telegraph(e)
	for g in sim.gates:
		var near:bool = p.pos.distance_to(g.pos)<=88
		draw_set_transform(g.pos,0,Vector2(1,.5))
		draw_circle(Vector2.ZERO,82,Color("55271755"),true,-1,true)
		draw_arc(Vector2.ZERO,82,0,TAU,64,IVORY if near else INK,4,true)
		draw_set_transform(g.pos+Vector2(74,-71),sin(time*2)*.018,Vector2(1.62,1.62))
		draw_texture_rect(actors.art.piece("flag"),Rect2(-64,-50,128,100),false)
		draw_set_transform(Vector2.ZERO)
	var order:Array = sim.enemies.duplicate()
	order.append(p)
	order.sort_custom(func(a,b):return a.pos.y<b.pos.y)
	for u in order:
		var q:Vector2 = u.pos+offset
		draw_set_transform(q,0,Vector2(1,.26))
		draw_circle(Vector2.ZERO,44 if u==p else 36,Color("5c24194a"),true,-1,true)
		draw_circle(Vector2.ZERO,29,Color("49172145"),true,-1,true)
		if u==p:
			draw_arc(Vector2.ZERO,40,0,TAU,44,Color("fff5ad"),4,true)
		draw_set_transform(Vector2.ZERO)
		if u==p and u.dash>0 and not low:
			for i in [3,2,1]:
				actors.actor(u,q-u.vel*i,time-i*.02,low,action,sim.dart.is_empty(),.38-i*.075)
		actors.actor(u,q,time,low,action,sim.dart.is_empty())
		if u!=p:
			enemy_health(u,q)
	if not sim.dart.is_empty():
		tether(sim.dart.pos+offset)
	for shot in sim.shots:
		var q:Vector2 = shot.pos+offset
		draw_line(q-shot.vel.normalized()*32,q,Color("792021"),5,true)
		draw_circle(q,shot.radius,Color("8b1516"),true,-1,true)
		diamond(q,8,IVORY)
	for fx in sim.effects:
		effect(fx)
	for gate in sim.gates:
		gate_panel(gate)
	hud()

func background(pos:Vector2) -> void:
	var x := -22.0 if low else -12-pos.x*.019
	draw_texture_rect_region(ROAD,Rect2(Vector2(x,-4)+offset,Vector2(1328,225)),Rect2(0,0,1672,346))
	draw_texture_rect_region(ROAD,Rect2(offset+Vector2(-8,221),Vector2(1296,508)),Rect2(0,345,1672,596))
	if low:
		return
	for i in 44:
		var q := Vector2(fposmod(i*433+time*(68+i*1.8),1340)-40,140+fmod(i*147.3,540)+sin(i+time*2)*5)
		draw_line(q,q+Vector2(2+i%7,-.6),Color("fff7b28b"),1.4,true)

func telegraph(e:Dictionary) -> void:
	var start:Vector2 = e.pos+offset
	var end:Vector2 = e.target+offset
	var radius:float = e.reach
	var progress:float = 1.0-float(e.windup)/e.windup_max
	var tint := Color("c62320",.17+.25*progress)
	var danger := Color("991928")
	var path := PackedVector2Array()
	if e.shape=="circle":
		draw_circle(end,radius,tint)
		draw_arc(end,radius,0,TAU,72,danger,3,true)
		draw_arc(end,radius*maxf(.01,progress),0,TAU,72,IVORY,2,true)
		diamond(end,6,danger)
	elif e.shape=="fan":
		path.append(start)
		for i in 41:
			path.append(start+Vector2.from_angle(e.face.angle()+e.spread*(i/20.0-1))*radius)
		draw_colored_polygon(path,tint)
		path.append(start)
		draw_polyline(path,danger,2,true)
		for i in 5:
			draw_line(start,start+Vector2.from_angle(e.face.angle()+e.spread*(i/2.0-1))*radius*progress,IVORY,1.5,true)
	else:
		var angle := (end-start).angle()
		for i in 25:
			path.append(end+Vector2.from_angle(angle+PI*(i/24.0-.5))*radius)
		for i in 25:
			path.append(start+Vector2.from_angle(angle+PI*(i/24.0+.5))*radius)
		draw_colored_polygon(path,tint)
		path.append(path[0])
		draw_polyline(path,danger,2,true)
		draw_line(start,start.lerp(end,progress),IVORY,2,true)

func enemy_health(e:Dictionary,q:Vector2) -> void:
	q.y -= 128 if e.kind=="guard" else 112
	if e.windup>0 or e.stun>0:
		var text:String = e.move if e.windup>0 else "眩晕"
		var w:float = maxf(70,18*text.length()+12)
		q.x = clampf(q.x,w*.5+3,1277-w*.5)
		q.y = maxf(q.y,119)
		plate(q.x-w*.5,q.y-34,w,25,Color("9b2722") if e.windup>0 else INK)
		label(q-Vector2(0,15),text,16,IVORY,false,true)
	draw_rect(Rect2(q-Vector2(30,4),Vector2(60,8)),INK)
	draw_rect(Rect2(q-Vector2(28,2),Vector2(56.0*e.hp/e.max_hp,4)),Color("dc4830"))
	for i in e.max_armor:
		diamond(q+Vector2(i*11-23,9),6,INK)
		diamond(q+Vector2(i*11-23,9),4,GOLD if e.armor>i else INK)

func tether(q:Vector2) -> void:
	var anchor := actors.hand
	var a := anchor.direction_to(q)
	draw_line(anchor,q,Color("77151a"),6,true)
	draw_line(anchor,q,Color("ff3322"),3,true)
	draw_dashed_line(anchor,q,Color("ffdd7a"),1.3,9,true,true)
	draw_arc(q,19,0,TAU,40,Color("921a14"),3,true)
	draw_arc(q,16,0,TAU,40,IVORY,2,true)
	draw_set_transform(q,a.angle(),Vector2(1.4,1.4))
	draw_texture_rect(actors.art.piece("dart"),Rect2(-64,-50,128,100),false)
	draw_set_transform(Vector2.ZERO)

func effect(f:Dictionary) -> void:
	var a:Vector2 = f.pos+offset
	var b:Vector2 = f.to+offset
	var r:float = f.radius
	var u:float = 1.0-float(f.life)/f.max_life
	var col := Color(IVORY,1-u)
	match f.kind:
		"slash","skill":
			var angle := (b-a).angle()
			var full:bool = f.kind=="skill" and a==b
			var length := TAU if full else 3.1
			for i in range(1,30):
				var v := i/30.0
				var theta := angle + length*(v-.73+u*.55)
				var next := theta+length/30
				var w := sin(PI*v)*(1-u)*17
				var n := Vector2.from_angle(theta)
				var m := Vector2.from_angle(next)
				var center := a + Vector2(0,-39)
				var arc := r*(.85+u*.18)
				draw_colored_polygon([center+n*(arc-w),center+n*arc,center+m*arc,center+m*(arc-w)],col)
				draw_line(center+n*arc,center+m*arc,Color(RED,1-u),3,true)
		"recall","cast":
			if f.kind=="cast":
				a = actors.hand
			else:
				b = actors.hand
			draw_line(a,b,Color(RED,1-u),5,true)
			draw_line(a,b,Color(IVORY,1-u),2,true)
			diamond(a.lerp(b,u),10,IVORY)
		"hit","break","death":
			for i in (5 if low else 10):
				var ray := Vector2.from_angle(i*2.424)
				var q := a+Vector2(0,-46)+ray*(4+u*r*1.2)
				var side := ray.orthogonal()*3
				var hue := Color("6f2221") if f.kind=="death" else IVORY
				draw_colored_polygon([q-side,q+ray*22*(1-u),q+side],hue if i%2 else RED)
		"heal","boom":
			draw_arc(a,r*(.5+.5*u),0,TAU,48,Color(JADE if f.kind=="heal" else RED,1-u),5,true)

func gate_panel(g:Dictionary) -> void:
	var near:bool = sim.player.pos.distance_to(g.pos)<=88
	var x:float = g.pos.x-382
	var y:float = g.pos.y-80
	if absf(sim.player.pos.x-x-126)<215:
		x -= 376
	var marker:Vector2 = g.pos + Vector2(107,-95+sin(time*5)*3)
	diamond(marker,14,INK)
	diamond(marker,10,GOLD)
	diamond(marker,6,RED if near else INK)
	if near:
		draw_polyline([marker+Vector2(-10,18),marker+Vector2(0,25),marker+Vector2(10,18)],INK,4,true)
		plate(g.pos.x-72,g.pos.y+18,144,33,Color("9a231e"))
		label(g.pos+Vector2(0,41),"按 "+settings.keys.interact+" 进入",18,IVORY,false,true)
	draw_line(Vector2(x+252,y+82),Vector2(g.pos.x-88,g.pos.y),Color("7d3c2c"),2,true)
	plate(x,y,252,142,Color("124339") if near else INK)
	label(Vector2(x+14,y+35),g.title,29,GOLD,true)
	label(Vector2(x+14,y+64),g.risk,17,Color("ff9575"))
	label(Vector2(x+14,y+95),g.reward,20,IVORY)
	label(Vector2(x+14,y+124),g.desc,15,JADE)
	label(Vector2(x+169,y+32),"已选中" if near else "靠近旗帜",17)
	
func hud() -> void:
	var p:Dictionary = sim.player
	plate(20,17,324,65,Color("10232af5"),10)
	diamond(Vector2(54,49),27,RED)
	label(Vector2(54,62),"镖",33,IVORY,true,true)
	label(Vector2(93,43),p.style+"流",22,GOLD,true)
	label(Vector2(213,42),"%d / %d" % [p.hp,p.max_hp],18)
	draw_rect(Rect2(93,53,226,12),Color("653135"))
	draw_rect(Rect2(93,53,226.0*p.hp/p.max_hp,12),RED)
	draw_rect(Rect2(93,53,226.0*p.hp/p.max_hp,2),Color("ff9770"))
	plate(995,17,264,65,Color("10232af5"),10)
	label(Vector2(1012,43),"%02d / 12" % sim.room,16,GOLD)
	label(Vector2(1012,67),sim.chapter_title,16)
	label(Vector2(1102,62),sim.title,33,IVORY,true)
	var skills := [
		["attack","连斩",0,1],
		["dart","投镖" if sim.dart.is_empty() else "收镖",p.dart_cd,8 if not sim.dart.is_empty() else (30 if "回风结" in sim.upgrades else 45)],
		["skill",p.style,p.skill_cd,270 if "换气诀" in sim.upgrades else 360],
		["dash","闪避",p.dash_cd,48 if "轻身符" in sim.upgrades else 60],
		["potion","饮药 ×%d" % p.flasks,p.flask_cd,40]
	]
	for i in skills.size():
		var data:Array = skills[i]
		var x:int = [21,171,321,471,1079][i]
		var w:int = [143,143,143,174,180][i]
		var key:String = settings.keys[data[0]]
		var size := clampf(11*key.length()+18,34,74)
		plate(x,657,w,46,Color("10232af5"))
		plate(x+9,665,size,29,Color("433236") if data[2]>0 else Color("215052"),4)
		var key_px := mini(16,floori(16*(size-6)/maxf(1,body.get_string_size(key,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x)))
		label(Vector2(x+9+size*.5,686),key,key_px,GOLD,false,true)
		label(Vector2(x+17+size,686),data[1],17)
		if data[2]>0:
			draw_rect(Rect2(x+6,697,(w-12)*(1.0-float(data[2])/data[3]),3),JADE)
			var anchor:float = x+w-36
			if size>40 and (i<3 or i==4):
				plate(anchor-4,630,40,25,INK,3)
			label(Vector2(anchor,648 if size>40 and (i<3 or i==4) else 685),"%.1f" % (ceilf(data[2]/6.0)*.1),15,GOLD)
