extends RefCounted

const Folio := preload("res://art/scenery/folio.gd")
var folio := Folio.new()
var canvas:Node2D
var camera := Vector2.ZERO
var shake := Vector2.ZERO
var clock := 0.0
var sky := false

# This layer is purely decorative. It stays behind all collision markers.
func paint(surface:Node2D,run,offset:Vector2,low:bool) -> void:
	canvas = surface
	camera = (Vector2(640,432)-run.player.pos)*Vector2(.038,.013) if not low else Vector2.ZERO
	clock = run.room_tick/60.0 if not low else 0.0
	shake = offset
	sky = run.chapter==3
	match run.room_id:
		1:
			_hang("bell",78,112,.84)
			_hang("bell",179,88,.53)
			_hang("bell",1217,84,.91)
		2:
			_banner(1042,219,.73,-.85,1)
			_banner(1143,224,.86,-.35,1)
			_banner(63,228,1.18,.82,1)
		3:
			_stone(128,222,.59,.08)
			_stone(36,234,1.09,-.08)
			_stone(1169,225,.9,-.06)
			_stone(1264,231,.68,.18)
		4:
			_bridge(0,367,.83)
			_bridge(952,1310,.73)
		5:
			_stone(102,232,.79,-.21)
			_banner(149,221,.79,.12,1)
			_banner(1205,224,.99,-.26,-1)
			_stone(1250,231,.6,.13)
		6:
			_bridge(-147,111,.91)
			_bridge(1170,1452,.95)
			_hang("bell",231,94,.86)
			_hang("bell",1084,100,.73)
		7:
			_gear(84,143,.87,1)
			_gear(208,183,.43,-1)
			_gear(1262,154,.82,-1)
		8:
			_gear(64,151,.78,-1)
			_garland(869,1343,105)
			_hang("lantern",1106,134,.52)
		9:
			_garland(-24,398,84)
			_garland(936,1314,66)
		10:
			_hang("lantern",76,106,.78)
			_hang("lantern",180,92,.58)
			_hang("lantern",1112,88,.56)
			_hang("lantern",1208,109,.76)
		11:
			_bridge(-62,299,.95)
			_bridge(1019,1352,.91)
			_gear(26,165,.65,1)
			_gear(1264,167,.66,-1)
		12:
			_garland(916,1329,78)
			_garland(-44,344,78)
			_hang("lantern",89,98,.83)
			_hang("lantern",1178,99,.83)
		13:
			_kite(283,129,.62,-.31)
			_kite(1150,134,.68,.21)
		14:
			_banner(31,226,.92,.32,1)
			_banner(1237,225,1.03,-.33,-1)
			_banner(1019,219,.57,-.16,-1)
		15:
			_kite(172,135,.63,-.27)
			_kite(433,62,.34,.15)
			_kite(858,74,.43,-.19)
			_kite(1134,132,.69,.24)
		16:
			_bridge(-62,172,.82)
			_bridge(1090,1354,.85)
			_kite(317,123,.47,.12)
			_kite(971,109,.49,-.31)
		17:
			_gear(58,157,.72,1)
			_gear(1193,162,.67,-1)
			_hang("bell",206,97,.75)
			_hang("bell",1053,109,.6)
		18:
			_chime(10,1)
			_chime(1270,-1)
	canvas.draw_set_transform(Vector2.ZERO)
	canvas = null

func _piece(key:String,at:Vector2,s:float,angle:=0.0,tone:=Color("ffeed8e3")) -> void:
	canvas.draw_set_transform(shake+at,angle,Vector2(s,s))
	canvas.draw_texture_rect(folio.get_cut(key),Folio.CUTS[key][0],false,tone)
	canvas.draw_set_transform(Vector2.ZERO)

func _banner(x:int,y:int,s:float,angle:float,mirror:int) -> void:
	var foot := Vector2(x,y)+camera*s
	var cap := foot+Vector2(0,-147*s).rotated(angle)
	_piece("staff",foot,s,angle)
	# Both ties follow the slanting pole, only the free end can flutter.
	var along := Vector2(float(mirror),-.06+sin(clock*1.8+x)*.055)
	canvas.draw_set_transform_matrix(Transform2D(along*s*.85,Vector2.DOWN.rotated(angle)*s*.82,cap+shake))
	canvas.draw_texture_rect(folio.get_cut("flag"),Folio.CUTS.flag[0],false,Color("ffdbb5df"))
	canvas.draw_set_transform(Vector2.ZERO)
	_piece("socket" if sky else "rubble",foot,s*.9)

func _stone(x:int,y:int,s:float,angle:float) -> void:
	var foot := Vector2(x,y)+camera*s
	_piece("stone",foot,s,angle,Color("c8cccff7"))
	_piece("rubble",foot+Vector2(-4,3),s*.94)

func _hang(key:String,x:int,y:int,s:float) -> void:
	var q := Vector2(x,y)+camera*s
	canvas.draw_line(q+shake-Vector2(0,124),q+shake,Color("61301b"),s*3,true)
	_piece(key,q,s,.056*sin(clock*1.6+x))

func _kite(x:int,y:int,s:float,angle:float) -> void:
	var at := Vector2(x,y)+camera*.5+Vector2(11*sin(clock*.85+x),9*sin(clock*1.24+y))
	var root := Vector2(32 if x<640 else 1248,193)+camera
	_cord(at,root,18,1.4)
	_piece("swallow",at,s,angle+sin(clock*1.3+y)*.11,Color("ffde99d9"))

func _cord(a:Vector2,b:Vector2,sag:float,width:float) -> void:
	var points := PackedVector2Array()
	for i in 25:
		var f := i/24.0
		points.append(a.lerp(b,f)+shake+Vector2(0,4*sag*f*(1-f)))
	canvas.draw_polyline(points,Color("57231deb"),width,true)
	if width>3:
		canvas.draw_polyline(points,Color("c07b45cc"),width*.46,true)
		for i in range(1,23,2):
			var p := points[i]
			canvas.draw_line(p+Vector2(-1,-width*.53),p+Vector2(1,width*.52),Color("481d17"),1.4,true)

func _bridge(left:int,right:int,s:float) -> void:
	var a := Vector2(left,224)+camera*s
	var b := Vector2(right,224)+camera*s
	for foot in [a,b]:
		_piece("staff",foot,s)
	var top := Vector2(0,-135*s)
	_cord(a+top,b+top,44*s,7*s)
	_cord(a+top*.62,b+top*.62,37*s,5*s)
	for i in range(1,6):
		var f := i/6.0
		var p := a.lerp(b,f)+top+Vector2(0,176*s*f*(1-f))
		_cord(p,p+Vector2(0,(51.3-28*f*(1-f))*s),0,3*s)

func _garland(left:int,right:int,sag:int) -> void:
	var a := Vector2(left,38)+camera*.76
	var b := Vector2(right,27)+camera*.76
	_cord(a,b,sag,5)
	for i in range(1,6):
		var f := i/6.0
		var q := a.lerp(b,f)+Vector2(0,sag*4*f*(1-f))
		_piece("bell",q,.29 if i%2 else .43,.09*sin(i+clock*1.3),Color("ffeac6e2"))

func _gear(x:int,y:int,s:float,turn:int) -> void:
	var p := Vector2(x,y)+camera*.87
	var foot := Vector2(p.x,224+camera.y*.87)
	var angle := PI-.19 if x<640 else .19
	_piece("staff",foot,s*.8)
	_piece("beam",p,s*1.15,angle)
	_piece("cog",p,s,clock*.21*turn/s,Color("efbd93f1"))
	_piece("socket",foot,s*.67)

func _chime(x:int,dir:int) -> void:
	var foot := Vector2(x,224)+camera
	var tip := foot+Vector2(0,-133)
	_piece("staff",foot,1.07)
	_piece("socket",foot,.83)
	_piece("beam",tip,.95,0.0 if dir==1 else PI)
	for i in 3:
		var q := tip+Vector2(dir*(62+i*64),16)
		_piece("bell",q,[.45,.79,.45][i],sin(clock*1.65+i)*.14)
