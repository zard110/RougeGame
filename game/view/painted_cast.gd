extends RefCounted

# Body movement and image selection are sampled once per simulation tick.
# Shadows, silhouettes, the tether and dash ghosts reuse the same pose.
const RUN := {
	"hero":[9,212.0],
	"blade":[18,175.0],
	"bow":[14,165.0],
	"camel":[18,234.0],
	"guard":[24,143.0],
}
var pages := {}
var poses := {}
var stride := {}
var previous := {}
var tick := -1
var room := -1
var hand := Vector2.ZERO

func page(role:String) -> Dictionary:
	if not pages.has(role):
		var path := "res://art/cast/"+role
		if not ResourceLoader.exists(path+".gd") or not ResourceLoader.exists(path+".png"):
			pages[role] = {}
		else:
			pages[role] = {
				"texture":load(path+".png"),
				"frames":load(path+".gd").FRAMES,
				"mask":load("res://art/cast/halo.png") if role=="hero" else null
			}
	return pages[role]

func prepare(state) -> void:
	if tick==state.tick and room==state.room:
		return
	if state.room!=room or tick+1!=state.tick:
		stride.clear()
		previous.clear()
	poses.clear()
	tick = state.tick
	room = state.room
	var hero_fx := {}
	for fx in state.effects:
		if fx.kind in ["cast","recall","slash","skill","heal"]:
			hero_fx[fx.kind] = fx
	register(state.player,"hero",hero_fx)
	for e in state.enemies:
		var role:String = e.kind
		if e.elite and not page(role+"_elite").is_empty():
			role += "_elite"
		elif role=="twins" and e.id%2 and not page("twins_blue").is_empty():
			role = "twins_blue"
		register(e,role,{})

func register(u:Dictionary,role:String,fx:Dictionary) -> void:
	var sheet := page(role)
	if sheet.is_empty():
		return
	var id:int = u.get("id",0)
	var hero := id==0
	var sign_x := -1.0 if u.face.x<0 else 1.0
	var distance:float = u.pos.distance_to(previous[id]) if previous.has(id) else u.vel.length()
	var moving:bool = u.vel.length_squared()>.3 and distance>.05
	var phase:float = stride.get(id,fposmod(tick*u.vel.length()+id*52.0,201.0))
	if moving:
		phase += minf(distance,6.0)*(-1 if u.vel.x*sign_x < -0.7 else 1)
	previous[id] = u.pos
	stride[id] = phase
	var animation := "idle"
	var bend := 0.0
	var body_scale := Vector2.ONE
	var lift := Vector2.ZERO
	var seconds := tick/60.0+id*.245
	if hero:
		if u.dash>0:
			animation = "dash" if u.dash>2 else "slide"
		elif u.flash>3:
			animation = "hurt"
			lift.x = -u.flash*.9
			lift.y = -sin(PI*u.flash/11)*8
		elif fx.has("cast"):
			var frame:int = fx.cast.max_life-fx.cast.life
			animation = "load" if frame==0 else ("throw" if frame<7 else "slash")
			lift.x = 6*sin(frame*PI/9.0)
		elif fx.has("recall"):
			var frame:int = fx.recall.max_life-fx.recall.life
			animation = "throw" if frame<2 else ("pull" if frame<7 else ("ready" if frame<11 else "idle"))
			bend = -.09*sin(frame*PI/14)
		elif fx.has("skill") or u.spin>0:
			if u.style=="牵引":
				animation = "cut2" if fx.skill.life>10 else "pull"
			elif u.style=="回旋":
				animation = ["cut2","cut3","jump","low"][int(u.spin/3.0)%4]
				if int(u.spin/6.0)%2:
					sign_x *= -1
			else:
				var frame:int = fx.skill.max_life-fx.skill.life
				animation = "cut4" if frame<3 else ("jump" if frame<6 else ("low" if frame<12 else "cut5"))
				lift.y = -13*sin(frame/17.0*PI)
		elif fx.has("slash"):
			var frame:int = fx.slash.max_life-fx.slash.life
			sign_x = -1.0 if fx.slash.to.x<fx.slash.pos.x else 1.0
			match u.combo:
				1:
					animation = ["ready","ready","slash","slash","slash","slash","cut5","cut5","load","idle"][frame]
				2:
					animation = ["cut0","cut1","cut1","slash","slash","low","low","low","cut5","load"][frame]
				3:
					animation = ["cut3","cut4","cut4","jump","jump","low","low","low","low","load"][frame]
					lift.y = -18*sin(frame*PI/9)
			lift.x = 9*sin(frame*PI/9)
		elif fx.has("heal"):
			animation = "drink" if u.flask_cd>17 else "guard"
		elif moving:
			animation = runner(role,phase)
		elif tick>4:
			animation = "rest%d" % (floori(tick/5.0)%16)
	elif u.flash>1 or u.stun>0:
		animation = "hurt" if u.kind!="bow" else "idle"
		bend = -.105*minf(1,u.flash/3.0)
		lift.x = -u.flash
	elif u.windup>0:
		animation = "prepare"
		var charge:float = 1.0-float(u.windup)/u.windup_max
		if u.kind=="camel" and u.move=="铁雨":
			animation = "hurt"
		if u.kind=="bird" and u.move=="俯冲":
			animation = "left"
		if u.kind=="bow" and charge>.37:
			animation = "attack"
		bend = -.046*charge
		body_scale.y -= .027*charge
	elif u.recover>0:
		animation = "hurt" if u.kind=="bow" else "attack"
		bend = sin(PI*u.recover/31.0)*.08
		if u.kind=="camel" and u.move=="铁雨":
			animation = "hurt"
		if u.kind=="bird" and u.move!="俯冲":
			animation = "right"
	elif u.kind=="bird":
		animation = "wing%d" % floori(fposmod(seconds*15,17.0))
		lift.y = -13-6*sin(seconds*TAU)
	elif u.kind=="kite":
		var flap := seconds*1.56
		animation = ["idle","left","left","idle","right","right"][floori(fposmod(flap,1.0)*6)]
		lift.y = -24+8*sin(flap*TAU)
	elif moving and RUN.has(role):
		animation = runner(role,phase)
	elif moving:
		var step := fposmod(phase/177.0,1.0)
		animation = ["left","left","idle","idle","right","right","idle","idle"][int(step*8)]
		lift.y = -4*absf(sin(TAU*step))
		bend = .046*sin(TAU*step)
	if not hero and u.kind in ["kite","bird"] and lift.y==0:
		lift.y = -23+4*sin(seconds*5)
	if moving and animation.begins_with("run"):
		var rate:float = RUN[role][1]/RUN[role][0]
		# Hold each contact until the next source frame. Follow the floor
		# between samples instead of dragging the planted boot forwards.
		lift.x = (.5 - fposmod(phase/rate,1.0))*minf(rate,10.0)
	if animation=="idle" and not moving:
		var breath := sin(seconds*3.5)
		body_scale.y += .012*breath
		bend += .012*cos(seconds*3.5)
	if u.get("elite",false):
		body_scale *= 1.08
	elif role in ["bird","camel"]:
		body_scale *= 1.11
	var frame:Array = sheet.frames[animation]
	var foot := Vector2(frame[4],frame[5])
	var wrist := Vector2(frame[6],frame[7])
	var xform := Transform2D(bend*sign_x,body_scale*Vector2(sign_x,1)*.5,0,Vector2(lift.x*sign_x,lift.y))
	poses[id] = {
		"sheet":sheet,"region":Rect2(frame[0],frame[1],frame[2],frame[3]),
		"dest":Rect2(-foot,Vector2(frame[2],frame[3])),"xform":xform,
		"hand":xform*(wrist-foot)
	}

func runner(role:String,phase:float) -> String:
	return "run%d" % floori(fposmod(phase/RUN[role][1],1.0)*RUN[role][0])

func draw(c:Node2D,u:Dictionary,origin:Vector2,low:bool,opacity:float,edge:bool) -> bool:
	var id:int = u.get("id",0)
	if not poses.has(id):
		return false
	var pose:Dictionary = poses[id]
	var xform:Transform2D = pose.xform
	xform.origin += origin
	var light:Color = c.get("stage_light") if "stage_light" in c else Color.WHITE
	var color := light.lerp(Color.WHITE,.28 if id==0 else .13)
	if u.get("phase",1)==2:
		color *= Color(1.23,.9,.8)
	var texture:Texture2D = pose.sheet.texture
	if edge:
		texture = pose.sheet.mask
		color = Color(1,.933,.79,.5)
		if opacity==1:
			# Keep a narrow rim when silhouettes meet. Preserve camera shake.
			var center:Vector2 = u.pos+c.get("offset")
			xform.origin -= (origin-center)*.51
	elif u.flash>0:
		color *= Color(1.68,1.04,.88)
	elif id==0 and not low and u.iframes>0:
		color *= Color(.94,1.16,1.25)
	if edge:
		color.a *= opacity
	elif opacity<1:
		color *= Color(1,.66,.41,opacity)
	c.draw_set_transform_matrix(xform)
	c.draw_texture_rect_region(texture,pose.dest,pose.region,color)
	c.draw_set_transform(Vector2.ZERO)
	if id==0:
		hand = origin + pose.hand
	return true

func shadow(c:Node2D,u:Dictionary,origin:Vector2,ray:Vector2,tint:Color) -> bool:
	var id:int = u.get("id",0)
	if not poses.has(id):
		return false
	var pose:Dictionary = poses[id]
	c.draw_set_transform_matrix(Transform2D(Vector2.RIGHT,-ray,origin)*pose.xform)
	c.draw_texture_rect_region(pose.sheet.texture,pose.dest,pose.region,tint)
	c.draw_set_transform(Vector2.ZERO)
	return true
