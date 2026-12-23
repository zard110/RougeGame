extends RefCounted

# Ink paths are authored in the blade's local frame. The outer bristle follows
# the edge of the cut. Warm metal, vermilion underpaint and paper highlights
# keep the active edge legible on both pale sand and a dark wooden floor.
const STROKES := {
	"sweep":[400,"""
701d1d 0.64 M-23 -174 Q135 -174 170 -41 C195 45 149 159 6 183 Q105 145 105 8 Q122 -135 -23 -174Z
fc4d18 0.76 M-60 -170 Q106 -191 166 -66 Q182 -21 167 36 Q166 -74 76 -138 Q24 -165 -60 -170Z
fc6721 0.76 M-7 183 C87 154 147 72 144 -7 Q150 -82 92 -117 Q176 -75 164 23 Q150 155 -7 183Z
ffa735 0.48 M25 170 C165 88 162 -71 85 -115 Q240 10 89 141Z
ffda71 1 M-27 -167 C205 -153 220 116 18 176 Q102 141 132 68 L113 96 Q184 -35 76 -130 L93 -113 Q54 -153 -27 -167Z
fffbd5 1 M9 -162 C144 -143 217 41 66 152 L92 128 83 132 Q158 61 141 -24 L147 -9 Q140 -119 9 -162Z
fffede 1 M-42 -166 Q101 -183 159 -58 Q195 25 135 100 C217 -59 73 -187 -42 -166Z
ffc854 0.87 M91 143 Q205 55 152 -92 Q224 39 91 143Z M-21 -162 Q77 -151 110 -91 Q74 -145 -21 -162Z
ffefae 0.91 M149 -109 L165 -87 157 -92Z M179 -36 L186 3 179 -18Z M125 115 L107 142 109 134Z M130 115 L137 109 124 131Z M116 141 L113 149 106 150Z M161 78 L157 94 150 104Z
ffd694 0.62 M-49 -173 Q54 -189 97 -153 Q38 -184 -49 -173Z M44 174 Q154 141 180 46 Q158 148 44 174Z
fffdf0 0.82 M104 -76 L118 -49 114 -53Z M104 -61 L107 -57 110 -44Z M112 62 L117 56 99 91Z M83 111 L98 101 60 138Z M103 88 L109 84 92 110Z
"""],
	"spark":[128,"""
e3440a 0.7 M-49 -2 L-5 -6 -23 -42 3 -9 14 -31 7 -5 62 8 9 5 28 30 3 11 -8 52 -6 8 -33 29 -15 4Z
ffdc61 0.97 M-54 -4 L-4 -3 -12 -23 2 -5 10 -50 6 -4 49 5 8 3 19 19 4 7 -3 40 -3 5 -26 20 -9 1Z
fffef2 1 M-33 -3 L-3 -3 4 -29 3 -2 31 3 3 3 -3 21 -3 2Z
"""],
	"chip":[64,"""
b14222 0.89 M-29 6 L10 -7 30 -2 4 1Z
ffb544 1 M-24 5 L6 -7 29 -3 6 -2Z
fff5be 1 M-13 1 L6 -6 23 -4 7 -4Z
"""],
	"shaft":[132,"""
501b24 1 M-64 -5 L-43 -14 -22 -6 27 -6 35 -16 61 0 32 16 19 6 -25 6 -49 14 -39 5Z
c93217 1 M-59 -4 L-43 -10 -17 -4 24 -4 32 0 20 4 -24 4 -46 11 -31 0Z
ffc889 1 M-46 -2 L24 -2 35 -11 56 0 34 11 17 2Z
fff9dc 1 M26 -1 L35 -10 53 0Z
bb4321 1 M30 1 L48 1 35 7Z
"""]
}
var memo := {}
var occupied:Array[Rect2] = []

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

func art(key:String) -> Texture2D:
	if memo.has(key):
		return memo[key]
	var size:int = STROKES[key][0]
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="%d %d %d %d">'%[size,size,-size/2,-size/2,size,size]
	for line in STROKES[key][1].replace("\r","").split("\n",false):
		var path:String = line.strip_edges()
		if path.is_empty():
			continue
		var steps := path.split(" ",true,2)
		svg += '<path fill="#%s" opacity="%s" d="%s"/>'%[steps[0],steps[1],steps[2]]
	var img := Image.new()
	var err := img.load_svg_from_string(svg+"</svg>",1.5)
	assert(err==OK)
	img.fix_alpha_edges()
	img.generate_mipmaps()
	memo[key] = ImageTexture.create_from_image(img)
	return memo[key]

func _print(c:Node2D,key:String,pt:Vector2,r:float,angle:float,opacity:float,color:=Color.WHITE) -> void:
	if key=="sweep" and r>177:
		var scale_y := lerpf(.92,.67,smoothstep(177.,294.,r))
		c.draw_set_transform_matrix(Transform2D(0.,Vector2(1.,scale_y),0.,pt)*Transform2D(angle,Vector2.ZERO))
		opacity *= .78
	else:
		c.draw_set_transform(pt,angle)
	c.draw_texture_rect(art(key),Rect2(-r,-r,2.*r,2.*r),false,Color(color,opacity))
	c.draw_set_transform(Vector2.ZERO)

func _glow(c,q:Vector2,size:Vector2,hue:Color) -> void:
	c.draw_texture_rect(c.details.glow,Rect2(q-size*.5,size),false,hue)

func _thread(c:Node2D,a:Vector2,b:Vector2,power:float) -> void:
	var vec := b-a
	if vec.length()<2.:
		return
	var normal := vec.normalized().orthogonal()
	c.draw_line(a+normal*2.,b+normal*2.,Color("2c121462",.32*power),7.,true)
	c.draw_line(a,b,Color("65111a",power),5.7,true)
	c.draw_line(a,b,Color("ed3020",power),3.65,true)
	c.draw_line(a-normal*1.0,b-normal*1.0,Color("ffa14a",power),1.25,true)
	c.draw_dashed_line(a,b,Color("fff6d2",power*.85),1.26,5.,true,true)

func _dart(c,p:Vector2,angle:float,alpha:float) -> void:
	_glow(c,p,Vector2(92,78),Color("ffcc70",alpha*.56))
	c.draw_set_transform(p,angle)
	c.draw_texture_rect(c.ink_overlay.icon(4),Rect2(-51,-20,77,53),false,Color(Color.WHITE,alpha))
	c.draw_set_transform(Vector2.ZERO)

func tether(c,anchor:Vector2,p:Vector2) -> void:
	var dir := anchor.direction_to(p)
	var end := p-dir*22.
	_glow(c,p+Vector2(0,9),Vector2(73,21),Color("401922c0"))
	_thread(c,anchor,end,1.)
	_dart(c,p,dir.angle(),1.)
	_print(c,"spark",p+dir*23.,13.+sin(c.time*6.)*4.,c.time*.4,.93)

func projectile(c,shot:Dictionary,pt:Vector2) -> void:
	var dir:Vector2 = shot.vel.normalized()
	c.draw_line(pt-dir*47.,pt,Color("b72f1e7d"),6.,true)
	_glow(c,pt,Vector2(87,67),Color("ff5a265b"))
	_print(c,"shaft",pt-dir*11.,35.,dir.angle(),1.)

func paint(c,f:Dictionary) -> void:
	var a:Vector2 = f.pos+c.offset
	var b:Vector2 = f.to+c.offset
	var r:float = f.radius
	var u:float = 1.-float(f.life)/f.max_life
	var fade := 1.-smoothstep(.4,1.,u)
	match f.kind:
		"slash","skill":
			var combo:int = c.sim.player.combo if f.kind=="slash" else 0
			var angle := (b-a).angle()
			var center := a+Vector2(0,-48)
			var arc := r*(.99+.23*sqrt(u))
			var tint := Color(.46,1.14,1.45) if combo==0 and c.sim.player.style=="牵引" else Color.WHITE
			var sweep := angle+(u-.44)*(1.78 if combo!=2 else -1.78)
			if a.is_equal_approx(b):
				sweep += c.sim.tick*.037
				_print(c,"sweep",center,arc,sweep+PI,fade*.93,tint)
			_print(c,"sweep",center,arc,sweep,fade,tint)
			if not c.low:
				var head := center+Vector2.from_angle(sweep)*arc*.76
				_glow(c,head,Vector2(94,91),Color("ffb741",fade*.31))
				if combo in [0,3]:
					_print(c,"sweep",center,arc*1.08,sweep-.4,fade*.38,tint)
		"recall","cast":
			if f.kind=="cast":
				a = c.actors.hand
			else:
				b = c.actors.hand
			var at := a.lerp(b,smoothstep(0.,1.,u))
			if f.kind=="recall":
				_thread(c,at,b,fade*.97)
				_dart(c,at,(b-a).angle(),fade)
			else:
				_thread(c,a,at,fade*.64)
			_print(c,"spark",at,31.,(b-a).angle(),fade)
		"hit","break","death":
			if f.kind=="break" and int(f.radius) in [64,46,145,102]:
				var message:String = {64:"破甲",46:"断绳",145:"解锁",102:"变招"}[int(f.radius)]
				var point := reserve(a+Vector2(74,-84-u*31),Vector2(64,35))+Vector2(0,8)
				c.draw_string_outline(c.BRUSH,point-Vector2(27,0),message,HORIZONTAL_ALIGNMENT_LEFT,-1,27,7,c.INK)
				c.label(point,message,27,c.GOLD,true,true)
			var p := a+Vector2(0,-59)
			var near := a.distance_to(c.sim.player.pos+c.offset)<113.
			var factor := (.59 if near else .9) if f.kind=="hit" else (.84 if near else 1.27)
			var tilt := a.x*.1+a.y*.073
			_glow(c,p,Vector2(126,110)*factor,Color("ff9841",(.25 if near else .47)*fade))
			_print(c,"spark",p,59.*factor*(1.-u*.72),tilt,fade*.93)
			for i in (3 if c.low else (5 if near else 9)):
				var angle := i*2.4+tilt
				var pt := p+Vector2.from_angle(angle)*(.48+sqrt(u))*factor*(15.+(i%4)*9.)
				_print(c,"chip",pt,(9.+fmod(i*7.,8.))*(1.-u*.62),angle,fade)
		"boom","heal":
			var heal:bool = f.kind=="heal"
			var color:Color = c.JADE if heal else Color("ff6b24")
			var size := Vector2(2.5,1.64)*r
			_glow(c,a-Vector2(0,35 if heal else 0),size,Color(color,fade*.47))
			for i in (4 if c.low else 10):
				var angle := i*2.4
				var pt := a+Vector2.from_angle(angle)*r*sqrt(u+.04)
				if heal:
					pt.y -= 111.*u
					_print(c,"spark",pt,15.,0.,fade,Color("adffba"))
				else:
					_print(c,"chip",pt,18.*(1.-u*.5),angle,fade)
		"dash":
			if not c.low:
				for i in 4:
					var pt := a.lerp(b,u)+Vector2(0,-i*16.)
					var tail := pt-(b-a)*(.22+.09*i)
					c.draw_line(tail,pt,Color("fff0ad",fade*.4),1.5,true)
