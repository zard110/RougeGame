extends Node2D

const Actors := preload("res://view/actors.gd")
const SCENES := [preload("res://art/road.png"),preload("res://art/mill.png"),preload("res://art/sky.png")]
const BRUSH := preload("res://fonts/MaShanZheng.ttf")
const BODY := preload("res://fonts/NotoSansSC.ttf")
const INK := Color("10232a")
const GOLD := Color("efbf70")
const IVORY := Color("fff0cd")
const RED := Color("de412b")
const JADE := Color("76e5c4")
var actors := Actors.new()
var details := preload("res://view/scenery.gd").new()
var body := FontVariation.new()
var sim
var settings:Dictionary
var low:bool
var time:float
var offset := Vector2.ZERO
var prev_targets := {}
var prev_tick := -2
var prev_room := -1
var damage := []

func _init() -> void:
	body.base_font = BODY
	body.variation_opentype = {0x77676874: 560}

func present(run,options:Dictionary) -> void:
	sim = run
	settings = options
	low = settings.low_fx
	time = sim.tick/60.0
	actors.c = self
	_collect_hits()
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
	_place_docks()
	background(p.pos)
	details.paint(self,sim,offset,low)
	for trap in sim.mechanisms:
		mechanism(trap)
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
	var close := false
	for e in sim.enemies:
		var diff:Vector2 = (e.pos-p.pos).abs()
		if diff.x<(168 if e.boss else 66) and diff.y<(182 if e.boss else 108):
			close = true
			order.erase(p)
			order.append(p)
			break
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
		if u==p and close:
			for edge in [Vector2(-2,-2),Vector2(2,-2),Vector2(2,2),Vector2(-2,2)]:
				actors.actor(u,q+edge,time,low,action,sim.dart.is_empty(),1,true)
		actors.actor(u,q,time,low,action,sim.dart.is_empty())
	for e in sim.enemies:
		enemy_health(e,e.pos+offset)
	if not sim.dart.is_empty():
		tether(sim.dart.pos+offset)
	for shot in sim.shots:
		var q:Vector2 = shot.pos+offset
		draw_line(q-shot.vel.normalized()*32,q,Color("792021"),5,true)
		draw_circle(q,shot.radius,Color("8b1516"),true,-1,true)
		diamond(q,8,IVORY)
	for fx in sim.effects:
		effect(fx)
	for item in damage:
		var pt:Vector2 = item.at + Vector2(0,-1.32*(sim.tick-item.tick))
		var value := str(item.amount)
		draw_string_outline(body,pt,value,HORIZONTAL_ALIGNMENT_LEFT,-1,21,6,INK)
		label(pt,value,21,GOLD if item.amount>=40 else IVORY)
	for gate in sim.gates:
		gate_panel(gate)
	hud()

func background(pos:Vector2) -> void:
	var variant:int = (sim.room_id-1)%6
	var x := -22.0 if low else -12-pos.x*.019
	var scenery:Texture2D = SCENES[sim.chapter-1]
	var mood:Color = [Color.WHITE,Color("ffdbbd"),Color("c4ddff"),Color("ffecbf"),Color("e4c4cd"),Color("ffba92")][variant]
	var crop:float = [0,70,116,250,305,180][variant]
	var left:float = [0,0,220,134,490,210][variant]
	draw_texture_rect_region(scenery,Rect2(Vector2(x,-4)+offset,Vector2(1328,225)),Rect2(left,crop*.18,1672-crop*2,346-crop*.18),mood)
	draw_texture_rect_region(scenery,Rect2(offset+Vector2(-8,221),Vector2(1296,508)),Rect2(0,345,1672,596),mood.lerp(Color.WHITE,.52))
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
		var spread_count := 3 if e.kind=="kite" else (9 if e.kind=="bird" and e.phase==2 else 5)
		for i in spread_count:
			var ray:Vector2 = e.face.rotated(lerpf(-e.spread,e.spread,float(i)/(spread_count-1)))
			draw_line(start,start+ray*radius,Color("ffe5bd68"),1.5,true)
			draw_line(start,start+ray*radius*progress,IVORY,2,true)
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
	q.y -= {"guard":130,"puppet":140,"twins":188,"camel":206,"bird":175,"kite":100}.get(e.kind,118)
	if e.elite:
		q.y -= 31
	if e.boss or e.elite:
		q.y = maxf(q.y,130)
	var hero:Vector2 = sim.player.pos
	if absf(q.x-hero.x)<78 and q.y>hero.y-148 and q.y<hero.y+40:
		q.x = hero.x + (96 if hero.x<640 else -96)
	if e.elite:
		diamond(q-Vector2(38,0),7,INK)
		diamond(q-Vector2(38,0),5,GOLD)
	if e.windup>0 or e.stun>0:
		var text:String = e.move if e.windup>0 else "眩晕"
		if e.kind=="bird" and text in ["吞风","回卷"]:
			text += " · 收镖反制"
		var w:float = maxf(70,18*text.length()+12)
		q.x = clampf(q.x,w*.5+3,1277-w*.5)
		q.y = maxf(q.y,174 if _above_dock(q) else 119)
		plate(q.x-w*.5,q.y-34,w,25,Color("9b2722") if e.windup>0 else INK)
		label(q-Vector2(0,15),text,16,IVORY,false,true)
	if e.boss:
		return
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
			var combo:int = sim.player.combo if f.kind=="slash" else 0
			if combo==2:
				length *= -1
			if f.kind=="skill":
				col = Color(JADE,1-u*.8) if sim.player.style=="牵引" else Color("fff7b8",1-u*.8)
			if combo==3:
				col = Color("ffcf62",1-u*.8)
			for i in range(1,30):
				var v := i/30.0
				var theta := angle + length*(v-.73+u*.55)
				var next := theta+length/30
				var w := sin(PI*v)*(1-u)*(26 if combo==3 else 17)
				var n := Vector2.from_angle(theta)
				var m := Vector2.from_angle(next)
				var center := a + Vector2(0,-39)
				var arc := r*(.85+u*.18)
				draw_colored_polygon([center+n*(arc-w),center+n*arc,center+m*arc,center+m*(arc-w)],col)
				draw_line(center+n*arc,center+m*arc,Color(RED,1-u),3,true)
				if not low and combo in [0,3]:
					draw_line(center+n*(arc+9),center+m*(arc+9),col,1.5,true)
		"recall","cast":
			if f.kind=="cast":
				a = actors.hand
			else:
				b = actors.hand
			draw_line(a,b,Color(RED,1-u),5,true)
			draw_line(a,b,Color(IVORY,1-u),2,true)
			diamond(a.lerp(b,u),10,IVORY)
		"hit","break","death":
			if f.kind=="break" and f.radius in [64,46,145,102]:
				var message:String = {64:"破甲",46:"断绳",145:"解锁",102:"变招"}[int(f.radius)]
				var point := (a+Vector2(74,-77-u*31)).clamp(Vector2(52,161),Vector2(1224,624))
				draw_string_outline(BRUSH,point-Vector2(27,0),message,HORIZONTAL_ALIGNMENT_LEFT,-1,27,7,INK)
				label(point,message,27,GOLD,true,true)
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
		x -= 496
	var marker:Vector2 = g.pos + Vector2(107,-95+sin(time*5)*3)
	diamond(marker,14,INK)
	diamond(marker,10,GOLD)
	diamond(marker,6,RED if near else INK)
	if near:
		draw_polyline([marker+Vector2(-10,18),marker+Vector2(0,25),marker+Vector2(10,18)],INK,4,true)
		var prompt:String = "按 "+settings.keys.interact+" 进入"
		var width := maxf(144,body.get_string_size(prompt,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+25)
		var button:Vector2 = g.pos+Vector2(0,18)
		if sim.player.pos.y>g.pos.y:
			button.y = g.pos.y-161
		plate(button.x-width/2,button.y,width,33,Color("9a231e"))
		label(button+Vector2(0,23),prompt,18,IVORY,false,true)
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
	var bosses := sim.enemies.filter(func(e):return e.boss) as Array
	for i in bosses.size():
		var boss:Dictionary = bosses[i]
		var name_tone:Color = (JADE if boss.id%2==1 else Color("ff9477")) if boss.kind=="twins" else IVORY
		var w := 510 if bosses.size()==1 else 303
		var x := 385 if bosses.size()==1 else (360+i*310)
		plate(x,17,w,64,Color("231c25f8"))
		label(Vector2(x+16,45),boss.name,22,name_tone,true)
		label(Vector2(x+111,44),"壹式" if boss.phase==1 else "贰式",17,GOLD)
		label(Vector2(x+w-132,44),"%d / %d" % [boss.hp,boss.max_hp],16,IVORY)
		draw_rect(Rect2(x+14,53,w-28,11),Color("753237"))
		draw_rect(Rect2(x+14,53,(w-28)*float(boss.hp)/boss.max_hp,11),RED)
		for j in boss.max_armor:
			diamond(Vector2(x+21+j*16,69),5,GOLD if j<boss.armor else Color("503f38"))
	var skills := [
		["attack","连斩",0,1],
		["dart","投镖" if sim.dart.is_empty() else "收镖",p.dart_cd,8 if not sim.dart.is_empty() else (30 if "回风结" in sim.upgrades else 45)],
		["skill",p.style,p.skill_cd,270 if "换气诀" in sim.upgrades else 360],
		["dash","闪避",p.dash_cd,48 if "轻身符" in sim.upgrades else 60],
		["potion","饮药",p.flask_cd,40]
	]
	for i in skills.size():
		var move:bool = avoid_right if i==4 else avoid_left
		_render_skill(i,skills[i],move)
	draw_set_transform(Vector2.ZERO)

var avoid_left := false
var avoid_right := false

func _above_dock(q:Vector2) -> bool:
	return (avoid_left and q.x<710) or (avoid_right and q.x>968)

func _place_docks() -> void:
	avoid_left = false
	avoid_right = false
	for e in sim.enemies:
		if e.windup<=0:
			continue
		var box := Rect2(e.target,Vector2.ZERO)
		if e.shape!="circle":
			box = box.expand(e.pos)
		box = box.grow(e.reach+6)
		avoid_left = avoid_left or box.intersects(Rect2(18,652,640,68))
		avoid_right = avoid_right or box.intersects(Rect2(1030,652,250,68))

func _render_skill(i:int,data:Array,move:bool) -> void:
	draw_set_transform(Vector2(0,-568 if move else 0))
	var x:int = [21,171,321,471,1032][i]
	var w:int = [143,143,143,174,227][i]
	var key:String = settings.keys[data[0]]
	var size := clampf(11*key.length()+18,34,74)
	plate(x,657,w,46,Color("10232af5"))
	plate(x+9,665,size,29,Color("433236") if data[2]>0 else Color("215052"),4)
	var key_px := mini(16,floori(16*(size-6)/maxf(1,body.get_string_size(key,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x)))
	label(Vector2(x+9+size*.5,686),key,key_px,GOLD,false,true)
	label(Vector2(x+17+size,686),data[1],17)
	if i==4:
		label(Vector2(1165,686),"×",17,IVORY)
		label(Vector2(1192,686),str(sim.player.flasks),20,GOLD,false,true)
		draw_line(Vector2(1210,666),Vector2(1210,694),Color("a88a60"))
	if data[2]>0:
		draw_rect(Rect2(x+6,697,(w-12)*(1.0-float(data[2])/data[3]),3),JADE)
		var anchor:float = x+w-36
		if size>40 and i<3:
			plate(anchor-4,630,40,25,INK,3)
		label(Vector2(anchor,648 if size>40 and i<3 else 687),"%.1f" % (ceilf(data[2]/6.0)*.1),18,Color("ffe293"))

	draw_set_transform(Vector2.ZERO)

func mechanism(trap:Dictionary) -> void:
	var q:Vector2 = trap.pos+offset
	var tint:Color = Color.WHITE if trap.active else Color(.47,.58,.58,.6)
	match trap.kind:
		"saw":
			draw_set_transform(q,time*4 if trap.active else 0,Vector2(.94,.94))
			draw_texture_rect(actors.art.piece("gear"),Rect2(-64,-50,128,100),false,tint)
			draw_set_transform(Vector2.ZERO)
			if trap.active:
				draw_arc(q,31,0,TAU,48,RED,2.6,true)
		"lock":
			draw_arc(q,36,0,TAU,52,INK,3,true)
			draw_arc(q,33,0,TAU,52,GOLD,2,true)
			plate(q.x-19,q.y-60,38,66,Color("58362a"))
			draw_set_transform(q-Vector2(0,38),.37,Vector2(.82,.82))
			draw_texture_rect(actors.art.piece("gear"),Rect2(-64,-50,128,100),false,tint)
			draw_set_transform(Vector2.ZERO)
			if trap.active:
				plate(q.x-43,q.y-99,86,26)
				label(q-Vector2(0,80),"收镖解锁",16,GOLD,false,true)
			else:
				diamond(q-Vector2(0,38),12,JADE)
		"wind":
			draw_circle(q,trap.radius,Color("75cde023"))
			draw_arc(q,trap.radius,0,TAU,100,Color("cefaff92"),2,true)
			var dir:Vector2 = trap.vel.normalized()
			for i in range(-2,3):
				for j in range(-1,2):
					var delta := 0.0 if low else fposmod(time*43,55)-27.5
					var tip := q + dir*(i*55+delta) + dir.orthogonal()*j*68
					var tail := tip-dir*14
					draw_polyline([tail+dir.orthogonal()*9,tip,tail-dir.orthogonal()*9],Color("ecfffddd"),3,true)


# Only consecutive simulation ticks can be compared. Seeking and restoring a
# save must not attribute a whole encounter's damage to one strike.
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
