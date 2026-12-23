extends RefCounted

const GROUND := preload("res://art/stage/ground.gdshader")
const INK := preload("res://art/stage/ink.gdshader")
const DUST := preload("res://art/stage/dust.png")
const STEEL := preload("res://art/stage/steel.png")
const FORE := [
	preload("res://art/stage/border0.png"),preload("res://art/stage/border1.png"),
	preload("res://art/stage/border2.png")
]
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
var calm := false
var pan := Vector2.ZERO
var leaf_clock := 0.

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
	mat.set_shader_parameter("chapter",palette)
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
	for stamp in ink_slots:
		stamp.material.set_shader_parameter("plate",plate)
		stamp.material.set_shader_parameter("window",window)
		stamp.material.set_shader_parameter("grade",lift)
		stamp.material.set_shader_parameter("climate",palette)

func _warm(run) -> void:
	# The single-threaded Web build loads just the chosen background in _change.
	if run.mode!="choice" or OS.has_feature("web"):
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
	calm = low
	frame = 0.0 if low else run.room_tick/60.0
	# A few moving leaves still communicate the current in reduced FX mode.
	leaf_clock = run.room_tick/95.0 if low else frame
	var target:Vector2 = (run.player.pos-Vector2(640,432))*Vector2(.047,.05)
	pan = Vector2.ZERO if low else pan.lerp(target,.061)

func background(_pos:Vector2,offset:Vector2,low:bool) -> void:
	for stamp in ink_slots:
		stamp.hide()
		stamp.material.set_shader_parameter("calm",low)
	base.material.set_shader_parameter("quiet",low)
	base.material.set_shader_parameter("glance",pan/Vector2(2110.,1610.))
	base.material.set_shader_parameter("front",pan/Vector2(1690.,1340.))
	base.material.set_shader_parameter("impact",offset/Vector2(1280,720))
	base.material.set_shader_parameter("phase",frame)

func _stamp(kind:int,start:Vector2,axis:Vector2,length:float,r:float,spread:float,count:int,amount:float) -> void:
	for node in ink_slots:
		if node.visible:
			continue
		node.show()
		var bounds := Rect2(start,Vector2.ZERO)
		if kind==1 or (kind==2 and count==1):
			bounds = bounds.expand(start+axis*length)
		var pad := 36. if kind==2 and count==1 else r+24.
		bounds = bounds.grow(pad).intersection(Rect2(-1,170,1282,522))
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

func wind(c:Node2D,trap:Dictionary,q:Vector2) -> void:
	var axis:Vector2 = trap.vel.normalized()
	_stamp(3,q,axis,0.,trap.radius,0.,0,0.)
	for i in (3 if calm else 9):
		var t := fposmod(i*.382+leaf_clock*(.51+.019*i)+q.y*.004,1.)
		var y := sin(i*4.52+q.x)*.74+.084*sin(t*6.28+i)
		var x := (2.*t-1.)*sqrt(1.-y*y)
		var p:Vector2 = q+(axis*x+axis.orthogonal()*y)*trap.radius
		var alpha := smoothstep(.0,.26,t)*(1.-smoothstep(.74,1.,t))
		var extent := Vector2(.81+.22*cos(i*.9),.19+.78*absf(cos(frame*4.1+i)))
		var tilt := axis.angle()+.45*sin(frame*3.2+i)
		# A leaf rolls edge-on and casts a smaller shadow as it rises.
		var lift := 7.+13.*sin(t*PI)
		var point := p-Vector2(0,lift)
		c.draw_texture_rect(glow,Rect2(p-Vector2(10,3),Vector2(20,6)),false,Color("172130",alpha*.54))
		c.draw_set_transform(point,tilt,extent)
		c.draw_colored_polygon([Vector2(-11,-1),Vector2(-1,-4),Vector2(7,-2),Vector2(11,0),Vector2(1,0)],Color("e7dca0",alpha))
		c.draw_colored_polygon([Vector2(-11,-1),Vector2(10,0),Vector2(4,3),Vector2(-3,2)],Color("a06539",alpha))
		c.draw_set_transform(Vector2.ZERO)
		if not calm and i%2==0:
			c.draw_set_transform(point,tilt*.22+axis.angle()*.78)
			c.draw_texture_rect(STEEL,Rect2(-71,-4,72,8),false,Color("c9f3ff",alpha*.36))
			c.draw_set_transform(Vector2.ZERO)

func warning(c:Node2D,e:Dictionary,offset:Vector2) -> void:
	var pct := 1.0-float(e.windup)/maxi(e.windup_max,1)
	var advance := pct*(.69+.31*pct)
	var intensity := .44+advance*.56
	if e.shape=="circle":
		_stamp(0,e.target+offset,Vector2.RIGHT,0.,e.reach,0.,0,pct)
		if not calm:
			for i in 6:
				var radial := Vector2.from_angle(i*2.4+e.id*.7)
				var pt:Vector2 = e.target+offset+radial*e.reach*(.58+.39*advance)
				_rake(c,pt,radial,intensity*.77)
	elif e.shape=="fan":
		var n := 3 if e.kind=="kite" else (9 if e.kind=="bird" and e.phase==2 else 5)
		_stamp(2,e.pos+offset,e.face,0.,e.reach,e.spread,n,pct)
		if not calm:
			for i in n:
				var radial:Vector2 = e.face.rotated(lerpf(-e.spread,e.spread,i/float(n-1)))
				_rake(c,e.pos+offset+radial*e.reach*advance,radial,intensity)
	elif e.kind=="bow":
		# A standard arrow travels 7 px per tick for up to 210 ticks.
		_stamp(2,e.pos+offset,e.face,1470.,1470.,0.,1,pct)
		if not calm:
			_rake(c,e.pos.lerp(e.target,advance)+offset,e.face,intensity)
	else:
		var d:Vector2 = e.target-e.pos
		_stamp(1,e.pos+offset,d.normalized() if d.length()>0.1 else Vector2.RIGHT,d.length(),e.reach,0.,0,pct)
		if not calm:
			var dir := d.normalized()
			var p:Vector2 = e.pos.lerp(e.target,advance)+offset
			for i in [-1.,1.]:
				_rake(c,p+dir.orthogonal()*e.reach*i*.9,dir,intensity)

func _rake(c:Node2D,at:Vector2,dir:Vector2,alpha:float) -> void:
	if at.y<205. or at.y>670.:
		return
	var size := lerpf(.67,1.25,smoothstep(200.,626.,at.y))
	var span := Vector2(155,60)*size
	c.draw_set_transform(at-dir*11.,0.,Vector2(-1. if dir.x<0 else 1.,1.))
	c.draw_texture_rect(DUST,Rect2(span*Vector2(-.65,-.79),span),false,Color("ffbc8e",alpha*.81))
	c.draw_set_transform(at,dir.angle())
	c.draw_texture_rect(STEEL,Rect2(-65,-5,72,10),false,Color("ffcd7e",alpha*.83))
	c.draw_set_transform(Vector2.ZERO)
	if palette==1:
		for i in 7:
			var t := fposmod(frame*2.1+i*.38,1.)
			var v := dir.rotated(sin(i*3.66+at.x*.01)*1.34)
			var p := at+v*(19.+41.*t)-Vector2(0,58.*t*(1.-t))
			c.draw_set_transform(p,t*(i+1)*2.7)
			var a := alpha*(1.-t)
			c.draw_colored_polygon([Vector2(-8,-1),Vector2(-5,-3),Vector2(5,-1),Vector2(9,1)],Color("542415",a))
			c.draw_colored_polygon([Vector2(-7,-1),Vector2(8,1),Vector2(-1,2)],Color("ffcf7b",a))
		c.draw_set_transform(Vector2.ZERO)

func paint(c:Node2D,run,offset:Vector2,low:bool) -> void:
	if low:
		return
	for fx in run.effects:
		if fx.kind in ["break","hit","boom"]:
			var duration := 9. if fx.kind!="hit" else 5.
			var strength := 1.-smoothstep(0.,duration,fx.max_life-fx.life)
			if strength>.01:
				var extent := Vector2(216,87) if fx.kind!="hit" else Vector2(148,43)
				c.draw_texture_rect(glow,Rect2(fx.pos+offset-extent*.5,extent),false,Color("ffb85c",.41*strength))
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

func ray_at(q:Vector2) -> Vector2:
	var ray:Vector2 = RAY[palette]
	ray.x = clampf((q.x/1280.-key.x)*1.05+(0.5-key.x)*1.17,-.78,.78)
	ray.y = minf(ray.y+.11,.65)-.12*absf(ray.x)
	return ray

func ground(c:Node2D,actors,u:Dictionary,q:Vector2,low:bool) -> void:
	var hero := u.has("style")
	var width := 124. if hero else 98.
	var flying:bool = u.get("kind","") in ["kite","bird"]
	if u.get("boss",false):
		width = 187. if u.kind!="twins" else 131.
	if u.get("elite",false):
		width *= 1.15
	var shade := Color("221320") if palette!=2 else Color("081221")
	var ray := ray_at(q)
	if not low and actors.has_method("shadow"):
		actors.shadow(u,q,ray,Color(shade,.19+lit*.31))
		if palette>0 and not flying:
			var strength := .21 if current in [8,10,12,16,17] else .105
			actors.shadow(u,q,Vector2(.01,.52),Color(.69,.57,.45,strength))
	var moving:bool = u.vel.length_squared()>0.3
	var size := Vector2(width*1.57,39. if not flying else 44.)
	c.draw_texture_rect(glow,Rect2(q-size*.5,size),false,Color(shade,.83 if not flying else .49))
	if not flying:
		var feet := size*Vector2(.54,.62)
		var boots:Array = actors.boots(u)
		for shoe in boots:
			var p:Vector2 = q+shoe
			c.draw_texture_rect(glow,Rect2(p-feet*.5,feet),false,Color(shade,.61 if moving else .85))
			var contact := Vector2(47,11)
			c.draw_texture_rect(glow,Rect2(p-contact*.5,contact),false,Color(shade,.54 if moving else .92))
		if moving and not calm:
			var trail:Vector2 = q-u.vel.normalized()*34.
			var wave := .44+.27*sin(frame*14.+q.y*.004)
			var tint:Color = [Color("f7ce94"),Color("ac855d"),Color("acbbd5")][palette]
			c.draw_set_transform(trail,0.,Vector2(-1. if u.vel.x>0 else 1.,1.))
			c.draw_texture_rect(DUST,Rect2(-42,-26,115,33),false,Color(tint,.15+wave*(.68 if hero else .29)))
			c.draw_set_transform(Vector2.ZERO)
	if hero:
		var hue:Color = SUN[palette]
		c.draw_texture_rect(glow,Rect2(q-Vector2(121,189),Vector2(227,164)),false,Color(hue,(.32 if palette==1 else .23)-.14*lit))

func saw(c:Node2D,trap:Dictionary,q:Vector2,disc:Texture2D,tint:Color) -> void:
	var active:bool = trap.active
	var roll := frame*7.4*signf(trap.vel.x+trap.vel.y) if active else 0.
	var dir:Vector2 = trap.vel.normalized()
	var ray := ray_at(q)
	var foot := q+Vector2(0,27)
	var shade := Color("120e17")
	c.draw_texture_rect(glow,Rect2(foot+ray*24.-Vector2(69,18),Vector2(138,37)),false,Color(shade,.8))
	c.draw_texture_rect(glow,Rect2(foot-Vector2(35,7),Vector2(71,15)),false,Color(shade,.95))
	if active and not calm:
		c.draw_set_transform(foot-dir*21.,0.,Vector2(-1. if dir.x>0. else 1.,1.))
		c.draw_texture_rect(DUST,Rect2(-42,-25,105,33),false,Color("eba865",.7))
		c.draw_set_transform(Vector2.ZERO)
	var face := Transform2D(Vector2(1.,-.09),Vector2(.14,.86),q)
	var tilt := Transform2D(roll,Vector2.ZERO)
	for depth in [5.,2.5,0.]:
		var at := face*tilt
		at.origin += Vector2(-.5,1.)*depth
		c.draw_set_transform_matrix(at)
		var color := tint if depth==0. else Color("391e12")
		c.draw_texture_rect(disc,Rect2(-34,-34,68,68),false,color)
	c.draw_set_transform(Vector2.ZERO)
	if active:
		var flash := q+Vector2(-14,-20)
		c.draw_texture_rect(glow,Rect2(flash-Vector2(24,13),Vector2(48,26)),false,Color("ffdeb5",.36+.21*sin(roll)))
		c.draw_set_transform(flash,-.61)
		c.draw_texture_rect(STEEL,Rect2(-19,-4,40,7),false,Color("fff2d0",.81))
		c.draw_set_transform(Vector2.ZERO)
		if not calm:
			for i in 5:
				var t := fposmod(frame*2.6+i*.381,1.)
				var spark := foot-dir*(13.+41.*t)+Vector2(4*i-9,-(16.+i*3.)*sin(t*PI))
				c.draw_set_transform(spark,(-dir+Vector2(0,t*2.-1.)).angle())
				c.draw_texture_rect(STEEL,Rect2(-8,-1.5,16,4),false,Color("ffb54e",1.-t))
			c.draw_set_transform(Vector2.ZERO)

func foreground(c:Node2D,run,offset:Vector2) -> void:
	var plate:Texture2D = FORE[palette]
	var tint:Color = [Color("907574"),Color("a28c7a"),Color("9fb2c5")][palette]
	var crop := float(current%3)*9.
	var lean := offset-pan+Vector2(1.8*sin(frame*1.2),1.8*cos(frame*.54))
	for i in 2:
		var x:float = run.player.pos.x if i==0 else 1280.-run.player.pos.x
		var alpha := (.42+.51*smoothstep(49.,208.,x)) if run.player.pos.y>485 else .91
		var shift := lean+Vector2(-1.,0.)*(crop if i==0 else -crop)
		var source := Rect2(530*i,0,530,195)
		var pos := Vector2(-126,549) if i==0 else Vector2(890,532)
		var size := Vector2(530.,195.)
		var tilt := 0.
		if palette==1:
			if i==0:
				pos = Vector2(-130,542)
				tilt = -.047+.034*sin(frame*.8)
			else:
				pos = Vector2(841,-13)
				alpha *= .78
		elif palette==2:
			pos = Vector2(-121,-12) if i==0 else Vector2(913,542)
			if i==0:
				tilt = .04*sin(frame*1.88)
		c.draw_set_transform(pos+shift,tilt)
		c.draw_texture_rect_region(plate,Rect2(Vector2.ZERO,size),source,Color(tint,alpha))
	c.draw_set_transform(Vector2.ZERO)
	if calm:
		return
	var hue:Color = SUN[palette]
	for i in 4:
		var phase := frame*(.12+i*.021)+i*1.413
		var at := Vector2(fposmod(phase*1346.,1346.)-55.,615.-102.*sin(phase*4.7+i))
		var life := .13+.19*sin(phase*5.1)
		c.draw_texture_rect(glow,Rect2(at-Vector2(11,9),Vector2(22,18)),false,Color(hue,maxf(0.,life)))
