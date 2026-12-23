extends RefCounted

const Cuts := preload("res://art/cuts.gd")
var art := Cuts.new()
var c:Node2D
var base := Transform2D.IDENTITY
var tint := Color.WHITE
var dye := ""
var time := 0.0
var root := Vector2.ZERO
var lean := 0.0
var head := Vector2.ZERO
var hand := Vector2.ZERO

func part(id:String,p:Vector2,a:float = 0.0,shade := 1.0,size := Vector2.ONE) -> void:
	c.draw_set_transform_matrix(base * Transform2D(a,size,0,p))
	c.draw_texture_rect(art.piece(id,dye),Rect2(-64,-50,128,100),false,tint*Color(shade,shade,shade))

func silk(start:Vector2, length:float, width:float, phase:float, offset:float) -> void:
	c.draw_set_transform_matrix(base)
	var old := start
	var top := start + Vector2.UP*width
	for i in range(1,23):
		var u := i/22.0
		var q := start + Vector2(-u*length,u*(offset+sin(time*6.0-u*6+phase)*11))
		var b := q + Vector2.UP*width*(1.0-0.95*u*u)
		var col := Color("f43b24") if cos(time*6.0-u*6+phase)<0.15 else Color("bb1923")
		c.draw_colored_polygon([old,top,b,q],col*tint)
		c.draw_line(top,b,Color("ff8a37")*tint,1,true)
		old = q
		top = b

func leg(side:float, stride:float, height:float, dash:bool) -> void:
	var start := root + Vector2(side*5,0)
	var end := Vector2(side*(16+stride*12),-7-height)
	if dash:
		end += Vector2(-18,0)
	var d := start.distance_to(end)
	var knee := (start+end)*0.5 + start.direction_to(end).orthogonal()*sqrt(maxf(0,24.5*24.5-d*d*0.25))
	var value := 1.0 if side<0 else 0.73
	part("thigh",start,(knee-start).angle()-PI/2,value,Vector2(1,start.distance_to(knee)/24))
	part("boot",knee,clampf((end-knee).angle()-PI/2,-.19,.44),value,Vector2(1,knee.distance_to(end)/21))

func arm(front:bool, upper:float, lower:float, weapon:String, draw:float) -> void:
	var shoulder := root + Vector2(-8 if front else 9,-26).rotated(lean)
	var elbow := shoulder + Vector2(0,16).rotated(upper)
	var wrist := elbow + Vector2(0,20).rotated(lower)
	var value := 1.0 if front else 0.78
	part("sleeve",shoulder,upper,value)
	part("arm",elbow,lower,value)
	if front and dye.is_empty():
		hand = base*wrist
	match weapon:
		"shears":
			part("shears",wrist,lower+1.12-draw*.54)
			part("shears",wrist,lower+1.5+draw*.54)
		"dart":
			hand = base*wrist
			part("dart",wrist,lower+1.36)
		"blade":
			part("blade",wrist,lower+1.22)
		"shield":
			part("shield",wrist,-0.08)
		"bow":
			c.draw_set_transform_matrix(base)
			var nock := wrist+Vector2(-17-22*draw,0)
			c.draw_polyline([wrist+Vector2(-17,-34),nock,wrist+Vector2(-17,34)],Color("301828"),1.3,true)
			if draw>0:
				c.draw_line(nock,wrist+Vector2(16,0),Color("301828"),2,true)
				part("dart",wrist+Vector2(12,0),0,1,Vector2(.45,.5))
			part("bow",wrist)

func actor(unit:Dictionary,origin:Vector2,clock:float,low:bool,action:float,armed:bool,ghost := 1.0,edge := false) -> void:
	var hero := unit.has("style")
	var kind:String = unit.get("kind","")
	var moving:bool = unit.vel.length_squared()>0.3
	var dash:bool = unit.get("dash",0)>0
	var stunned:bool = unit.get("stun",0)>0
	if not hero:
		action = 0.0
	var wind:float = 1.0-float(unit.windup)/unit.windup_max+0.01 if unit.get("windup",0)>0 else 0.0
	var swing := clampf(unit.get("recover",0)*.055,0,1)
	var flash:bool = unit.flash>0
	var facing := -1.0 if unit.face.x<0 else 1.0
	var scale := 1.24 if hero else 1.06
	if kind=="guard":
		scale *= 1.16
	if kind=="twins":
		scale = 1.56
	if unit.get("elite",false):
		scale *= 1.18
	time = clock + unit.get("id",0)*1.78
	var stride := sin(time*15) if moving else 0.0
	var bob := absf(cos(time*15))*4 if moving else sin(time*3)*1.6
	base = Transform2D(0,Vector2(facing,1)*scale,0,origin)
	dye = "edge" if edge else kind
	tint = Color.WHITE
	if edge:
		tint = Color.WHITE
	elif flash:
		tint = Color(1.7,0.65,0.52)
	elif hero and not low and unit.get("iframes",0)>0:
		tint = Color(1,1.35,1.4,.72)
	tint.a *= ghost
	root = Vector2(-4 if flash else 0,-45+bob+action*4+wind*4)
	lean = .13 + (.24 if moving else 0.0)+action*.43 - wind*.31+swing*.53
	if stunned:
		lean = .84
	if flash:
		lean = -.36
	if dash:
		root.y += 12
		lean = 1.02
	head = root + Vector2(2,-41).rotated(lean)
	if kind=="camel":
		caravan(stride,bob,wind,swing,unit.phase)
		return
	if kind in ["bird","kite"]:
		kite(kind=="bird",wind,swing,unit.phase)
		return
	if kind=="twins" and unit.id%2==1:
		dye="twin_blue"
	var neck := root + Vector2(-4,-32).rotated(lean)
	if hero:
		part("cape",neck,-.21+.1*sin(time*6))
		part("plume",head+Vector2(-7,-11),sin(time*6)*.13)
		if not edge:
			silk(neck,108,10,0,-9)
			silk(neck,86,6,1.5,14)
	var far_weapon := "bow" if kind=="bow" else ""
	arm(false,-.8-stride*.6-wind*.7,-2.0+action*.9+wind*.34,far_weapon,wind)
	if kind=="wheel":
		part("gear",Vector2(1,-26),time*4 if moving else 0,1,Vector2(.8,.8))
	else:
		leg(1,stride,maxf(0,-cos(time*15)*14) if moving else 0.0,dash)
		leg(-1,stride,maxf(0,cos(time*15)*14) if moving else 0.0,dash)
	part("skirt",root,.07*sin(time*5) if hero else -.58,1,Vector2.ONE if hero else Vector2(.53,.84))
	part("vest",root,lean)
	var mask := "face" if hero else ("helmet" if kind=="guard" else "bandit")
	if kind in ["puppet","twins"]:
		mask = "mask"
		part("cape",neck,-.53,1,Vector2(.85,1.22))
		if kind=="twins":
			for i in 3:
				part("wing",neck,2.6+i*.55,1,Vector2(.7,.45))
			if unit.phase==2:
				silk(neck,75,12,1,-12)
	if kind=="wheel":
		mask = "helmet"
	if unit.get("elite",false):
		part("plume",head+Vector2(-6,-14),.34,1,Vector2(1.36,1))
		part("gear",head+Vector2(-3,-12),time*.34,1,Vector2(.46,.46))
		silk(neck,64,7,1,-16)
	part(mask,head,-.1+lean*.27,1,Vector2.ONE if hero else Vector2(1.05,1.05))
	var up := .43 + stride*.5 + wind*.74 - swing*1.9
	var fore := -1.13 + stride*.4 - wind*1.57 + swing*.1
	var weapon := "blade"
	if hero:
		weapon = "dart" if armed else ""
		up = lerpf(.62+stride*.53,-1.5,action)
		fore = lerpf(-1.22+stride*.58,-1.69,action)
		if dash:
			up = 1.15
			fore = .93
	elif kind in ["puppet","twins"]:
		weapon = "shears"
	elif kind=="guard":
		weapon = "shield"
		up = -.35-swing
		fore = -1.45
	elif kind=="bow":
		weapon = ""
		up = .35+wind
		fore = -1.72-wind*.74
	elif wind>0:
		fore -= .56
	if stunned:
		up = .51
		fore = .19
	arm(true,up,fore,weapon,wind)
	c.draw_set_transform(Vector2.ZERO)


func caravan(step:float,bob:float,wind:float,swing:float,phase:int) -> void:
	base = base.scaled_local(Vector2(1.39,1.39))
	dye = "rage" if phase==2 else "guard"
	var mount := Vector2(-8,-49+bob)
	for i in [-1,1]:
		part("hoof",mount+Vector2(30*i,10),i*step*.4,.68)
	part("mount",mount,-wind*.1+swing*.1)
	part("neck",mount+Vector2(48,-24+12*swing),-.23*wind+swing*.5)
	for i in [-1,1]:
		part("hoof",mount+Vector2(32*i,13),-i*step*.51)
	root = mount+Vector2(-3,-20)
	head = root+Vector2(1,-43).rotated(lean)
	var shoulders := root+Vector2(0,-30).rotated(lean)
	part("cape",shoulders,-.3,1,Vector2(1.42,1.62))
	silk(shoulders,86,11,0,-12)
	part("vest",root,lean,1,Vector2(1.44,1.08))
	part("plume",head+Vector2(-8,-15),.34,1,Vector2(1.46,1.35))
	part("helmet",head,lean*.6,1,Vector2(1.18,1.12))
	arm(true,-.42-swing,-1.6-wind*.4,"",0.0)
	part("halberd",shoulders+Vector2(32+swing*26,18),-.46-wind*.94+.68*swing,1,Vector2(1.22,1))
	c.draw_set_transform(Vector2.ZERO)

func kite(giant:bool,wind:float,swing:float,phase:int) -> void:
	var size := 1.61 if giant else .88
	base = base.scaled_local(Vector2(size,size))
	if phase==2:
		dye="rage"
	var wing := sin(time*5)*.32-wind*.38+swing*.47
	var center := Vector2(0,-58+sin(time*5)*6+21*swing)
	silk(center,87,9,1,21)
	silk(center,106,5,3,-23)
	part("wing",center,PI-.53,1,Vector2(1,-.85))
	for side in [-1,1]:
		part("wing",center+Vector2(0,-6),side*wing,1,Vector2(1.36*side,1.17))
		if giant:
			part("wing",center+Vector2(0,-4),side*(wing-.56),.87,Vector2(1.19*side,.78))
	part("gear",center,time,1,Vector2(.75,.75))
	part("beak",center+Vector2(13,-8),.11+swing*.48)
	if giant:
		for i in [-1,1]:
			part("dart",center+Vector2(i*15,14),1.42+i*.28)
	c.draw_set_transform(Vector2.ZERO)
