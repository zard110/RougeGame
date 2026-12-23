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
const BOOTS := preload("res://art/cast/soles.gd").BOOTS
const LIGHT := preload("res://view/cast_light.gdshader")
const PROJECTION := preload("res://view/cast_shadow.gdshader")
const SUN := [Vector3(1.,.84,.61),Vector3(1.,.73,.46),Vector3(.8,.93,1.08)]
const SOIL := [Vector3(1.,.62,.29),Vector3(.84,.41,.26),Vector3(.41,.63,.91)]
var pages := {}
var actors:Array[Sprite2D] = []
var projections:Array[Sprite2D] = []
var index := 0
var shadow_index := 0
var projected := {}
var chapter := 0
var poses := {}
var stride := {}
var previous := {}
var facing := {}
var choosing := false
var dart_wait := -1
var step_ticks := 1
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
				"relief":load(path+"_relief.png")
			}
	return pages[role]

func prepare(state) -> void:
	chapter = state.chapter-1
	if not pages.has("motion"):
		page("motion")
	for node in actors:
		node.hide()
	for node in projections:
		node.hide()
	index = 0
	shadow_index = 0
	projected.clear()
	if tick==state.tick and room==state.room:
		return
	if state.room!=room or tick>=state.tick or state.tick>tick+8:
		stride.clear()
		previous.clear()
		facing.clear()
		dart_wait = -1
	step_ticks = clampi(state.tick-tick,1,8)
	choosing = state.mode=="choice"
	poses.clear()
	tick = state.tick
	room = state.room
	var hero_fx := {}
	for fx in state.effects:
		if fx.kind=="heal" or (not choosing and fx.kind in ["cast","recall","slash","skill"]):
			hero_fx[fx.kind] = fx
	# A quick K,K can leave a single empty tick between throw and recall.
	# Retain the extended wrist during this short hand-over.
	if state.dart.is_empty() or choosing:
		dart_wait = -1
	elif hero_fx.has("cast"):
		dart_wait = tick+hero_fx.cast.life+2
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
	# Straight depth travel has no horizontal intent. Keep the last
	# silhouette through vertical movement and tiny aim corrections.
	var heading:float = u.face.x
	if hero and not choosing and u.dash==0:
		if fx.has("recall"):
			heading = fx.recall.to.direction_to(fx.recall.pos).x
		elif fx.has("cast"):
			heading = fx.cast.pos.direction_to(fx.cast.to).x
		elif fx.has("slash"):
			heading = fx.slash.pos.direction_to(fx.slash.to).x
		elif tick<=dart_wait:
			heading = 0.
	var sign_x:float = facing.get(id,1.0 if hero else -1.0)
	if absf(heading)>.12:
		sign_x = signf(heading)
	facing[id] = sign_x
	var distance:float = u.pos.distance_to(previous[id]) if previous.has(id) else u.vel.length()
	var moving:bool = u.vel.length_squared()>.3 and distance>.05
	var phase:float = stride.get(id,fposmod(tick*u.vel.length()+id*52.0,201.0))
	if moving:
		phase += minf(distance,6.0*step_ticks)*(-1 if u.vel.x*sign_x < -0.7 else 1)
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
		elif fx.has("recall"):
			var frame:int = fx.recall.max_life-fx.recall.life
			animation = "dart%d" % [8,8,9,9,9,10,10,11,12,13,13,14,15,15][frame]
		elif fx.has("cast"):
			var frame:int = fx.cast.max_life-fx.cast.life
			animation = "dart%d" % [0,1,2,3,4,5,6,7,8][frame]
		elif fx.has("skill") or u.spin>0:
			if u.style=="牵引":
				var frame:int = fx.skill.max_life-fx.skill.life
				animation = "dart%d" % [0,1,2,3,4,5,6,7,8,9,10,11,12,13,13,14,14,15,15][frame]
			elif u.style=="回旋":
				animation = ["swipe0","swipe1","swipe3","swipe6","low","chop10"][int(u.spin/2.0)%6]
				if int(u.spin/6.0)%2:
					sign_x *= -1
			else:
				var frame:int = fx.skill.max_life-fx.skill.life
				animation = "chop%d" % [5,5,6,7,8,8,11,9,9,9,9,10,10,10,2,1,0][frame]
		elif fx.has("slash"):
			# The ten visible ticks cover the swing and follow-through. Hold
			# the low strike for three ticks before lifting the heavy blade.
			var frame:int = fx.slash.max_life-fx.slash.life
			match u.combo:
				1:
					animation = "swipe%d" % [0,1,2,3,4,5,6,8,9,11][frame]
				2:
					animation = ["chop10","chop9","chop9","chop3","chop4","chop11","swipe9","swipe10","swipe11","swipe12"][frame]
				3:
					animation = "chop%d" % [5,6,7,8,11,9,9,9,10,10][frame]
		elif tick<=dart_wait:
			animation = "dart8"
		elif fx.has("heal"):
			animation = "drink" if u.flask_cd>17 else "guard"
		elif moving:
			animation = "walk%d" % floori(fposmod(phase/176.,1.)*26.) if choosing else runner(role,phase)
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
	if moving and animation.begins_with("walk"):
		# Each forward contact in the two step cycle lasts 176 / 26 pixels.
		var interval := 176./26.
		lift.x = (.5-fposmod(phase/interval,1.))*interval*absf(u.vel.normalized().x)
	elif moving and animation.begins_with("run"):
		var rate:float = RUN[role][1]/RUN[role][0]
		# Hold each contact until the next source frame. Follow the floor
		# between samples instead of dragging the planted boot forwards.
		lift.x = (.5 - fposmod(phase/rate,1.0))*minf(rate,10.0)*absf(u.vel.normalized().x)
	if u.get("elite",false):
		body_scale *= 1.08
	elif role in ["bird","camel"]:
		body_scale *= 1.11
	if hero and not sheet.frames.has(animation):
		role = "motion"
		sheet = page(role)
	var frame:Array = sheet.frames[animation]
	var foot := Vector2(frame[4],frame[5])
	var wrist := Vector2(frame[6],frame[7])
	var xform := Transform2D(bend*sign_x,body_scale*Vector2(sign_x,1)*.5,0,Vector2(lift.x*sign_x,lift.y))
	var marks:Array[Vector2] = []
	for pt in BOOTS[role][animation]:
		var sole:Vector2 = xform*(Vector2(pt[0],pt[1])-foot)
		if sole.y>=-9.0:
			marks.append(sole)
	poses[id] = {
		"boots":marks,"animation":animation,"wrist":(wrist-foot)*.5,
		"sheet":sheet,"region":Rect2(frame[0],frame[1],frame[2],frame[3]),
		"dest":Rect2(-foot,Vector2(frame[2],frame[3])),"xform":xform,
		"hand":xform*(wrist-foot)
	}

func runner(role:String,phase:float) -> String:
	return "run%d" % floori(fposmod(phase/RUN[role][1],1.0)*RUN[role][0])

func _layer(c:Node2D,pool:Array[Sprite2D],slot:int,shader:Shader,pose:Dictionary,world:Transform2D,z:int) -> Sprite2D:
	if slot>=pool.size():
		var sprite := Sprite2D.new()
		var mat := ShaderMaterial.new()
		mat.shader = shader
		sprite.material = mat
		sprite.centered = false
		sprite.region_enabled = true
		sprite.region_filter_clip_enabled = true
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		pool.append(sprite)
		c.add_child(sprite)
	var node := pool[slot]
	node.texture = pose.sheet.texture
	node.region_rect = pose.region
	node.offset = pose.dest.position
	node.transform = world
	node.z_index = z
	node.show()
	return node

func draw(c:Node2D,u:Dictionary,origin:Vector2,low:bool,opacity:float,edge:bool,action:float) -> bool:
	var id:int = u.get("id",0)
	if not poses.has(id) or edge:
		return false
	var pose:Dictionary = poses[id]
	var world:Transform2D = pose.xform
	world.origin += origin
	var light:Color = c.get("stage_light") if "stage_light" in c else Color.WHITE
	var ray:Vector2 = c.get("stage_ray") if "stage_ray" in c else Vector2(.54,.36)
	var overlap:float = c.get("stage_edge") if id==0 and "stage_edge" in c else 0.
	var z := -1 if id==0 and (overlap>0. or u.dash>0) else -2
	var node := _layer(c,actors,index,LIGHT,pose,world,z)
	index+=1
	var mat:ShaderMaterial = node.material
	var exposure:float = c.details.lit if "details" in c else .74
	light = light.lerp(Color.WHITE,.18 if id==0 else .08)
	if u.get("phase",1)==2:
		light *= Color(1.14,.94,.87)
	node.self_modulate = Color(1.,.69,.39,opacity) if opacity<1. else Color.WHITE
	mat.set_shader_parameter("relief",pose.sheet.relief)
	mat.set_shader_parameter("light_axis",Vector2(-ray.x*1.65,-.83))
	mat.set_shader_parameter("flip_sign",signf(world.x.x))
	mat.set_shader_parameter("skylight",SUN[chapter])
	mat.set_shader_parameter("ground_light",SOIL[chapter])
	mat.set_shader_parameter("tint",Vector3(light.r,light.g,light.b))
	mat.set_shader_parameter("exposure",.4+.6*exposure if id==0 else .28+.72*exposure)
	mat.set_shader_parameter("contact",0. if pose.boots.is_empty() else 1.)
	mat.set_shader_parameter("foot_range",maxf(12.,pose.region.size.y*.09))
	mat.set_shader_parameter("edge",overlap)
	mat.set_shader_parameter("impact",smoothstep(0.,6.,u.flash)*(.48 if low else 1.))
	mat.set_shader_parameter("afterglow",0. if low or id!=0 else smoothstep(0.,14.,u.iframes))
	mat.set_shader_parameter("hand",pose.wrist)
	mat.set_shader_parameter("charge",action if id==0 else 0.)
	if id==0 and opacity>=1.:
		hand = origin + pose.hand
	return true

func shadow(c:Node2D,u:Dictionary,origin:Vector2,ray:Vector2,tint:Color) -> bool:
	var id:int = u.get("id",0)
	if not poses.has(id):
		return false
	var pose:Dictionary = poses[id]
	var reflected := projected.has(id)
	projected[id] = true
	var world:Transform2D = Transform2D(Vector2.RIGHT,-ray,origin)*pose.xform
	var node := _layer(c,projections,shadow_index,PROJECTION,pose,world,-3)
	shadow_index+=1
	var mat:ShaderMaterial = node.material
	mat.set_shader_parameter("reflected",reflected)
	mat.set_shader_parameter("shade",tint)
	return true
