extends RefCounted

const GROUND := preload("res://art/stage/ground.gdshader")
const INK := preload("res://art/stage/ink.gdshader")
const STEM := ["road","mill","sky"]
# Normalized key, direction of shadow per vertical pixel, relative warmth.
const KEYS := [Vector2(.26,.13), Vector2(.58,.22), Vector2(.33,.16)]
const SHADE := [Color("53617b"),Color("3b4a59"),Color("475774")]
const SUN := [Color("ffdb9b"),Color("ffcc74"),Color("bce0fa")]
const RAY := [Vector2(.67,.31),Vector2(-.29,.42),Vector2(.34,.28)]
const DEPTH := {
	1:Vector2(.244,.555), 2:Vector2(.016,.061), 3:Vector2(.014,.061),
	4:Vector2(.061,.16), 5:Vector2(.014,.096), 6:Vector2(.066,.136),
	7:Vector2(.01,.185), 8:Vector2(.044,.136), 9:Vector2(.16,.24),
	10:Vector2(.022,.067), 11:Vector2(.042,.207), 12:Vector2(.052,.183),
	13:Vector2(.087,.16), 14:Vector2(.025,.134), 15:Vector2(.018,.065),
	16:Vector2(.043,.12), 17:Vector2(.044,.135), 18:Vector2(.025,.205)
}
const WINDOWS := {
	1:Vector4(.006,.005,.988,.953),4:Vector4(.052,0.,.896,.952),
	11:Vector4(.081,0.,.746,.747),18:Vector4(.068,0.,.864,.938)
}
const LAMPS := {
	1:Vector2(.18,.15), 2:Vector2(.51,.12), 3:Vector2(.77,.17),
	4:Vector2(.33,.06), 5:Vector2(.21,.19), 6:Vector2(.5,.14),
	7:Vector2(.85,.14),8:Vector2(.19,.27),9:Vector2(.17,.3),
	10:Vector2(.23,.2),11:Vector2(.18,.12),12:Vector2(.19,.32),
	13:Vector2(.16,.21),14:Vector2(.21,.14),15:Vector2(.28,.11),
	16:Vector2(.29,.13),17:Vector2(.21,.08),18:Vector2(.49,.13)
}

var base:Sprite2D
var ink_slots:Array[Sprite2D] = []
var noise:Texture2D
var glow:Texture2D
var current := -1
var palette := 0
var frame := 0.0
var key := Vector2.ZERO
var lift := Vector2.ZERO
var window := Vector4(0,0,1,1)
var next_plates := {}
var queued: Array[String] = []
var light_map:Image
var lit := 1.0

func _init() -> void:
	var generator := FastNoiseLite.new()
	generator.seed = 910811
	generator.frequency = .039
	generator.fractal_octaves = 4
	var img := generator.get_seamless_image(192,192)
	noise = ImageTexture.create_from_image(img)
	var airbrush := GradientTexture2D.new()
	airbrush.width = 128
	airbrush.height = 128
	airbrush.gradient = Gradient.new()
	airbrush.gradient.offsets = PackedFloat32Array([0,.29,.62,1])
	airbrush.gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,.73),Color(1,1,1,.23),Color(1,1,1,0)])
	airbrush.fill = GradientTexture2D.FILL_RADIAL
	airbrush.fill_from = Vector2(.5,.5)
	airbrush.fill_to = Vector2(1.,.5)
	glow = airbrush

func _layer(parent:Node2D,shader:Shader,z:int) -> Sprite2D:
	var node := Sprite2D.new()
	node.centered = false
	node.z_index = z
	node.texture = glow
	var mat := ShaderMaterial.new()
	mat.shader = shader
	node.material = mat
	parent.add_child(node)
	return node

func _file(id:int) -> String:
	var chapter := floori((id-1)/6.0)
	var n := (id-1)%6+1
	var stem:String = STEM[chapter]
	return "res://art/stage/"+stem+("" if n==1 else str(n))+".webp"

func _change(run) -> void:
	_receive(true)
	current = run.room_id
	palette = run.chapter-1
	var path := _file(current)
	var plate:Texture2D = next_plates.get(path)
	next_plates.clear()
	if plate == null:
		plate = load(path)
	base.texture = plate
	base.scale = Vector2(1280,720)/plate.get_size()
	light_map = plate.get_image()
	if light_map and not light_map.is_empty():
		if light_map.is_compressed():
			light_map.decompress()
		light_map.resize(80,45,Image.INTERPOLATE_BILINEAR)
	key = LAMPS.get(current,KEYS[palette])
	lift = DEPTH.get(current,Vector2.ZERO)
	window = WINDOWS.get(current,Vector4(0.,0.,1.,1.))
	var mat:ShaderMaterial = base.material
	mat.set_shader_parameter("lamp",key)
	mat.set_shader_parameter("grade",lift)
	mat.set_shader_parameter("window",window)
	mat.set_shader_parameter("recover_left",.15 if current==1 else 0.)
	mat.set_shader_parameter("bounce",{1:.82,3:.62,7:.84,8:.56,9:.47,10:.38,11:.47,12:.43,16:.42}.get(current,.21))
	mat.set_shader_parameter("glow",Vector3(SUN[palette].r,SUN[palette].g,SUN[palette].b))
	mat.set_shader_parameter("shade",Vector3(SHADE[palette].r,SHADE[palette].g,SHADE[palette].b))
	mat.set_shader_parameter("smoke",[.13,.09,.11][palette])
	mat.set_shader_parameter("amplify",[.18,.22,.12][palette])
	mat.set_shader_parameter("drift",[1.,-.57,1.5][palette])
	mat.set_shader_parameter("fg",[.61,.73,.55][palette])

func _warm(run) -> void:
	if run.mode!="choice":
		return
	if not queued.is_empty():
		_receive(false)
		return
	if not next_plates.is_empty():
		return
	var first:int = (run.chapter-1)*6+[7,2,4,6][run.room%4]
	for i in run.gates.size():
		var path := _file(first+i)
		if path not in queued and ResourceLoader.load_threaded_request(path,"Texture2D")==OK:
			queued.append(path)

# Every threaded request is paired with a get, even when leaving the run on
# the choice screen. Do not retain the unselected branch across the door.
func _receive(wait:bool) -> void:
	for i in range(queued.size()-1,-1,-1):
		var path := queued[i]
		if wait or ResourceLoader.load_threaded_get_status(path)!=ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			next_plates[path] = ResourceLoader.load_threaded_get(path)
			queued.remove_at(i)

func prepare(canvas:Node2D,run,low:bool) -> void:
	if not base:
		base = _layer(canvas,GROUND,-6)
		base.tree_exiting.connect(_receive.bind(true))
		base.material.set_shader_parameter("vapour",noise)
		for i in 9:
			var stamp := _layer(canvas,INK,-5)
			stamp.material.set_shader_parameter("grain",noise)
			stamp.hide()
			ink_slots.append(stamp)
	if current!=run.room_id:
		_change(run)
	_warm(run)
	frame = 0.0 if low else run.room_tick/60.0

func background(pos:Vector2,offset:Vector2,low:bool) -> void:
	for stamp in ink_slots:
		stamp.hide()
	var glance := Vector2.ZERO if low else (pos-Vector2(640,432))*Vector2(.000012,.000019)
	base.material.set_shader_parameter("glance",glance)
	base.material.set_shader_parameter("impact",offset/Vector2(1280,720))
	base.material.set_shader_parameter("phase",frame)

func _stamp(kind:int,start:Vector2,axis:Vector2,length:float,r:float,spread:float,count:int,amount:float) -> void:
	for node in ink_slots:
		if node.visible:
			continue
		node.show()
		var bounds := Rect2(start,Vector2.ZERO)
		if kind==1:
			bounds = bounds.expand(start+axis*length)
		bounds = bounds.grow(r+15.).intersection(Rect2(-1,-1,1282,722))
		if not bounds.has_area():
			node.hide()
			return
		node.position = bounds.position
		node.scale = bounds.size/glow.get_size()
		var mat:ShaderMaterial = node.material
		mat.set_shader_parameter("shape",kind)
		mat.set_shader_parameter("pivot",start-node.position)
		mat.set_shader_parameter("box",bounds.size)
		mat.set_shader_parameter("origin",bounds.position)
		mat.set_shader_parameter("axis",axis)
		mat.set_shader_parameter("reach",r)
		mat.set_shader_parameter("span",length)
		mat.set_shader_parameter("sweep",spread)
		mat.set_shader_parameter("count",float(count))
		mat.set_shader_parameter("clock",frame)
		mat.set_shader_parameter("progress",amount)
		return

func wind(trap:Dictionary,q:Vector2) -> void:
	_stamp(3,q,trap.vel.normalized(),0.,trap.radius,0.,0,0.)

func warning(e:Dictionary,offset:Vector2) -> void:
	var pct := 1.0-float(e.windup)/maxi(e.windup_max,1)
	if e.shape=="circle":
		_stamp(0,e.target+offset,Vector2.RIGHT,0.,e.reach,0.,0,pct)
	elif e.shape=="fan":
		var n := 3 if e.kind=="kite" else (9 if e.kind=="bird" and e.phase==2 else 5)
		_stamp(2,e.pos+offset,e.face,0.,e.reach,e.spread,n,pct)
	else:
		var d:Vector2 = e.target-e.pos
		_stamp(1,e.pos+offset,d.normalized() if d.length()>0.1 else Vector2.RIGHT,d.length(),e.reach,0.,0,pct)

func paint(c:Node2D,run,offset:Vector2,low:bool) -> void:
	if low:
		return
	var hue:Color = SUN[palette]
	for i in 22:
		var age := fposmod(i*.231+frame*(.14+(i%8)*.013),1.)
		var x := fposmod(541*i+frame*(60+7*(i%9)),1300.)
		var y := fposmod(339*i,475)+146.+sin(frame+i*.72)*15.-age*21.
		var light := sin(age*PI)*(.3+.3*cos(x*.007+y*.004))
		if light<.04:
			continue
		var p := Vector2(x,y)+offset
		var drift := Vector2(1.8+(i%8),-1.6+cos(frame+i)*1.3)
		c.draw_line(p,p+drift,Color("fff3d8",light),1.05,true)
		c.draw_texture_rect(glow,Rect2(p-Vector2(5,6),Vector2(13,13)),false,Color(hue,light*.39))

func sample(point:Vector2) -> Color:
	var uv := point/Vector2(1280,720)
	var y := uv.y
	var dy := y-.25
	y += lerpf(lift.x,lift.y,pow(absf(uv.x-.5)*2.,1.74))*(y-(dy+sqrt(dy*dy+.012))/.75*.5)*4.
	uv.x = window.x+uv.x*window.z
	y = window.y+y*window.w
	lit = .73
	if light_map:
		var value := light_map.get_pixel(clampi(int(uv.x*80),0,79),clampi(int(y*45),0,44)).get_luminance()
		lit = smoothstep(.11,.78,value)
	var sky := palette==2
	var shadow := Color(.83,.88,.98) if sky else Color(.99,.95,.95)
	if palette==1:
		shadow = Color(1.13,1.08,1.05)
	return shadow.lerp(Color(1.04,1.06,1.12) if sky else Color(1.13,1.04,.94),lit)

func ground(c:Node2D,actors,u:Dictionary,q:Vector2,low:bool) -> void:
	var hero := u.has("style")
	var width := 124. if hero else 98.
	var flying:bool = u.get("kind","") in ["kite","bird"]
	if u.get("boss",false):
		width = 187. if u.kind!="twins" else 131.
	if u.get("elite",false):
		width *= 1.15
	var shade := Color("221320") if palette!=2 else Color("081221")
	var ray:Vector2 = RAY[palette]
	ray.x = clampf((q.x/1280.-key.x)*1.05+(0.5-key.x)*1.17,-.78,.78)
	ray.y = minf(ray.y+.11,.65)-.12*absf(ray.x)
	if not low and actors.has_method("shadow"):
		actors.shadow(u,q-Vector2(0,3.5),ray,Color(shade,.17+lit*.29))
		if palette>0 and not flying:
			var strength := .21 if current in [8,10,12,16,17] else .105
			actors.shadow(u,q,Vector2(.01,.52),Color(.69,.57,.45,strength))
	var moving:bool = u.vel.length_squared()>0.3
	var size := Vector2(width*1.45,31. if not flying else 37.)
	c.draw_texture_rect(glow,Rect2(q-size*.5,size),false,Color(shade,.62 if not flying else .48))
	if not flying:
		var feet := size*Vector2(.48,.53)
		for i in [-1,1]:
			var p := q+Vector2(width*.374*i,2.2*i-3.2)
			c.draw_texture_rect(glow,Rect2(p-feet*.5,feet),false,Color(shade,.37 if moving else .76))
			var contact := Vector2(39,8)
			c.draw_texture_rect(glow,Rect2(p-contact*.5,contact),false,Color(shade,.26 if moving else .84))
	if hero:
		var hue:Color = SUN[palette]
		c.draw_texture_rect(glow,Rect2(q-Vector2(121,189),Vector2(227,184)),false,Color(hue,(.38 if palette==1 else .24)-.13*lit))
