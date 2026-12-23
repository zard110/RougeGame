extends RefCounted

const EDGE := preload("res://art/stage/steel.png")
const DUST := preload("res://art/stage/dust.png")
const STEPS := 24
var uv := PackedVector2Array()
var triangles := PackedInt32Array()
var occupied:Array[Rect2] = []

func _init() -> void:
	# Two vertices per blade sample. The arclength parametrisation keeps
	# fine bristles aligned with the tangent, including on reverse swings.
	for j in STEPS+1:
		var x := float(j)/STEPS
		uv.append(Vector2(x,0))
		uv.append(Vector2(x,1))
		if j<STEPS:
			var i := j*2
			triangles.append_array([i,i+1,i+2,i+1,i+3,i+2])

func begin_frame(c) -> void:
	occupied.clear()
	occupied.append(Rect2(c.sim.player.pos-Vector2(59,166),Vector2(118,172)))
	for e in c.sim.enemies:
		occupied.append(Rect2(e.pos-Vector2(34,124),Vector2(68,122)))
	for t in c.sim.mechanisms:
		if t.kind=="saw" and t.active:
			occupied.append(Rect2(t.pos-Vector2(29,29),Vector2(58,58)))

# Reserve text after the y-sort. A combined hit can break two enemies' armour
# on the same frame, so the second callout must consider the first one's box.
func reserve(center:Vector2,size:Vector2) -> Vector2:
	var half := size*.5
	var near := center
	var best := INF
	for delta in [Vector2.ZERO,Vector2(0,-size.y),Vector2(-size.x*.87,0),Vector2(size.x*.87,0),
			Vector2(0,-size.y*2.),Vector2(-size.x,-size.y),Vector2(size.x,-size.y),Vector2(0,size.y)]:
		var p:Vector2 = (center+delta).clamp(Vector2(4,86)+half,Vector2(1276,644)-half)
		var box := Rect2(p-half,size)
		var penalty := p.distance_to(center)
		for other in occupied:
			if other.intersects(box):
				penalty += box.intersection(other).get_area()*.81
		if penalty<best:
			near = p
			best = penalty
			if best<1.:
				break
	occupied.append(Rect2(near-half,size))
	return near

func _ribbon(c:Node2D,points:PackedVector2Array,texture:Texture2D,colors:PackedColorArray) -> void:
	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(),triangles,points,colors,uv,[],[],texture.get_rid())

func _stamp(c:Node2D,tex:Texture2D,p:Vector2,extent:Vector2,angle:float,color:Color) -> void:
	c.draw_set_transform(p,angle)
	c.draw_texture_rect(tex,Rect2(-extent*.5,extent),false,color)
	c.draw_set_transform(Vector2.ZERO)

func _glow(c,q:Vector2,size:Vector2,hue:Color) -> void:
	c.draw_texture_rect(c.details.glow,Rect2(q-size*.5,size),false,hue)

func _thread(c,a:Vector2,b:Vector2,power:float) -> void:
	var vec := b-a
	if vec.length()<2.:
		return
	var bend := minf(18.,vec.length()*.046)
	var twist := vec.normalized().orthogonal()
	var sag := Vector2.DOWN*bend+twist*(sin(c.time*5.)*bend*.24 if not c.low else 0.)
	var spine := PackedVector2Array()
	var rim := PackedVector2Array()
	var gloss := PackedColorArray()
	for i in 31:
		var x := i/30.
		var p := a.lerp(b,x)+sag*(4.*x*(1.-x))
		var k := .5+.49*sin(x*18.-c.time*8.)
		spine.append(p)
		rim.append(p+twist*.91)
		gloss.append(Color("ffbe61",power*(.23+.73*k)))
	c.draw_polyline(spine,Color("371113",power*.87),4.7,true)
	c.draw_polyline(spine,Color("d33020",power),3.2,true)
	c.draw_polyline_colors(rim,gloss,1.26,true)

func _dart(c,p:Vector2,angle:float,alpha:float) -> void:
	_glow(c,p,Vector2(92,78),Color("ffcc70",alpha*.4))
	c.draw_set_transform(p,angle)
	c.draw_texture_rect(c.ink_overlay.icon(4),Rect2(-51,-20,77,53),false,Color(Color.WHITE,alpha))
	c.draw_set_transform(Vector2.ZERO)

func tether(c,anchor:Vector2,p:Vector2) -> void:
	var dir := anchor.direction_to(p)
	var end := p-dir*22.
	_glow(c,p+Vector2(0,9),Vector2(73,21),Color("401922c0"))
	_thread(c,anchor,end,1.)
	_dart(c,p,dir.angle(),1.)
	_glow(c,p+dir*23.,Vector2(27,9),Color("fff0a5",.6 if c.low else .62+.17*sin(c.time*7.2)))

func projectile(c,shot:Dictionary,pt:Vector2) -> void:
	var dir:Vector2 = shot.vel.normalized()
	var a := dir.angle()
	_glow(c,pt+Vector2(0,6),Vector2(61,14),Color("271623a3"))
	_stamp(c,EDGE,pt-dir*29.,Vector2(91,21),a,Color("e83813"))
	_glow(c,pt,Vector2(77,45),Color("ff5a2680"))
	_stamp(c,EDGE,pt-dir*7.,Vector2(42,15),a,Color("ffedac"))
	if not c.low:
		for i in 3:
			var t := fposmod(c.time*3.6+i*.36+shot.owner*.13,1.)
			var head := pt-dir*(18.+51.*t)+dir.orthogonal()*sin(shot.owner+i*3.46)*(6.+13.*t)
			_stamp(c,EDGE,head,Vector2(11,4),a,Color("ff955b",1.-t))

func _blade(c,at:Vector2,face:float,radius:float,amount:float,alpha:float,combo:int,second:bool) -> void:
	var heavy := combo in [0,3]
	var turn := -1. if combo==2 else 1.
	if cos(face)<0.:
		turn *= -1.
	var spin:bool = combo==0 and c.sim.player.style=="回旋"
	var inward:bool = combo==0 and c.sim.player.style=="牵引"
	var cut := smoothstep(-.24,.58,amount)
	var lead := face+turn*(-1.16+cut*2.17+amount*.69)
	var sweep := (2.37 if heavy else 1.92)*(.65+.47*sin(amount*PI))
	var flatten := .68 if heavy else .82
	var peak := radius*(.82+.21*cut)
	if spin or inward:
		flatten = .54
		lead = face+amount*4.55
		if inward:
			peak = radius*lerpf(1.,.33,smoothstep(.21,1.,amount))
	var width := (40. if heavy else 28.)*(.65+.6*sin(amount*PI))
	var tint := Color("ffcf7a") if not inward else Color("9effed")
	var halo := Color("f0711c") if not inward else Color("3faeb7")
	var points := PackedVector2Array()
	var aura := PackedVector2Array()
	var colors := PackedColorArray()
	var head := at
	for i in STEPS+1:
		var t := float(i)/STEPS
		var angle := lead-turn*sweep*(1.-t)
		var dir := Vector2.from_angle(angle)
		dir.y *= flatten
		var arm := peak*(.87+.13*t)+sin(t*4.4)*4.
		var w := width*(.68+.43*t)
		var pt := at+dir*arm
		points.append(pt-dir*w*.75)
		points.append(pt+dir*w*.75)
		aura.append(pt+dir*w*.83)
		aura.append(pt-dir*w*1.6)
		var hot := tint.lerp(Color.WHITE,.73*t)
		hot.a = alpha*smoothstep(0.,.43,t)
		colors.append(hot)
		colors.append(hot)
		if i==STEPS-2:
			head = pt
	if not c.low:
		_ribbon(c,aura,DUST,[Color(halo,alpha*.79)])
		_glow(c,head,Vector2(92,79),Color(halo,alpha*.52))
	_ribbon(c,points,EDGE,colors)
	if second or c.low:
		return
	for i in (10 if heavy else 5):
		var t := fposmod(amount*1.4+i*.37,1.)
		var angle := lead-turn*sweep*(.08+.52*t)
		var dir := Vector2.from_angle(angle)*Vector2(1.,flatten)
		var pt := at+dir*(peak+(14.+i*1.87)*t)
		var size := Vector2(8.+15.*(1.-t),3.+i%4)
		_stamp(c,EDGE,pt,size,angle+turn*1.4,Color(tint,alpha*(1.-t)))

func _impact(c,f:Dictionary,at:Vector2,u:float,fade:float) -> void:
	var hero:Vector2 = c.sim.player.pos+c.offset
	var tilt := hero.direction_to(at)
	tilt.y *= .44
	if tilt.length_squared()<.06:
		tilt = c.sim.player.face
	var loud:bool = f.kind!="hit" or c.sim.player.combo==3
	var near := at.distance_to(hero)<112.
	var push := (1.15 if loud else .82)*(.72 if near else 1.)
	var p := at+Vector2(0,-68)
	var hit := minf(1.,u*1.46)
	var a := tilt.angle()
	_glow(c,p,Vector2(140,93)*push,Color("ff9137",.61*fade))
	_stamp(c,EDGE,p,Vector2(76.,21.)*push,a-.69,Color("fff5bb",fade*(1.-hit)))
	if not c.low:
		_stamp(c,DUST,p+tilt*32.*u,Vector2(107.,62.)*push,a,Color("f29257",fade*.54))
		_glow(c,p,Vector2(47,35)*push,Color("fffbe0",.86*fade*(1.-hit)))
	for i in (3 if c.low else (17 if loud else 10)):
		var dir := Vector2.from_angle(a+sin(i*7.61+p.x*.07)*1.47)
		if i%4==2:
			dir *= -.76
		var speed := 35.+fposmod(i*36.1+p.y,97.)
		var travel := (.11+u*(1.7-u*.80))*push
		var q := p+dir*speed*travel+Vector2(0,-28.*u+63.*u*u)
		var size := Vector2(6.+speed*.21,4.+i%4)*push*(1.-u*.72)
		var color := Color("ff7824") if i%3==1 else Color("fff2bf")
		_stamp(c,EDGE,q,size,(dir+Vector2(0,u*.48)).angle(),Color(color,fade))

func paint(c,f:Dictionary) -> void:
	var a:Vector2 = f.pos+c.offset
	var b:Vector2 = f.to+c.offset
	var r:float = f.radius
	var u:float = 1.-float(f.life)/f.max_life
	var fade := 1.-smoothstep(.4,1.,u)
	match f.kind:
		"slash","skill":
			var combo:int = c.sim.player.combo if f.kind=="slash" else 0
			var center := a+Vector2(0,-67)
			if combo>0:
				var wrist:Vector2 = c.wrist
				center = a.lerp(c.sim.player.pos+c.offset,.36)
				center += Vector2(wrist.x*.115,clampf(wrist.y*.77,-97.,-59.))
			var angle := (b-a).angle()
			if a.is_equal_approx(b):
				angle = (c.sim.tick-f.max_life+f.life)*.036
				_blade(c,center,angle+PI,r,u,fade*.75,combo,true)
			_blade(c,center,angle,r,u,fade,combo,false)
		"recall","cast":
			if f.kind=="cast":
				if c.sim.dart.is_empty():
					return
				a = c.actors.hand
				u = clampf((f.max_life-f.life-1.)/6.,0.,1.)
			else:
				b = c.actors.hand
				u = clampf((f.max_life-f.life)/10.,0.,1.)
			var at := a.lerp(b,smoothstep(0.,1.,u))
			if f.kind=="recall":
				_thread(c,at,b,fade*.97)
				_dart(c,at,(b-a).angle(),fade)
			else:
				_thread(c,a,at,1.)
				_dart(c,at,(b-a).angle(),1.)
			_stamp(c,EDGE,at,Vector2(141,19),(b-a).angle(),Color("ffcd79",fade*sin(u*PI)))
		"hit","break","death":
			if f.kind=="break" and int(f.radius) in [64,46,145,102]:
				var message:String = {64:"破甲",46:"断绳",145:"解锁",102:"变招"}[int(f.radius)]
				var point := reserve(a+Vector2(74,-84-u*31),Vector2(64,35))+Vector2(0,8)
				c.draw_string_outline(c.BRUSH,point-Vector2(27,0),message,HORIZONTAL_ALIGNMENT_LEFT,-1,27,7,c.INK)
				c.label(point,message,27,c.GOLD,true,true)
			_impact(c,f,a,u,fade)
		"boom","heal":
			var heal:bool = f.kind=="heal"
			var color:Color = c.JADE if heal else Color("f39153")
			_glow(c,a-Vector2(0,35 if heal else 0),Vector2(2.5,1.64)*r,Color(color,fade*.33))
			for i in (4 if c.low else 13):
				var angle := i*2.4
				var pt := a+Vector2.from_angle(angle)*r*sqrt(u+.04)
				if heal:
					pt.y -= 111.*u
					_stamp(c,EDGE,pt,Vector2(21,6),-1.37,Color("adffba",fade))
				else:
					_stamp(c,EDGE,pt,Vector2(29,6),angle,Color("ffd886",fade*(1.-u*.5)))
		"dash":
			if not c.low:
				var pt := a.lerp(b,u)+Vector2(0,-9)
				_stamp(c,DUST,pt-(b-a)*.42,Vector2(182,66),0.,Color("ffdfae",fade*.91))
				_stamp(c,EDGE,pt-(b-a)*.32,Vector2(136,15),(b-a).angle(),Color("ffeab7",fade*.36))
