extends RefCounted

# Screen-space paint, kept separate from world shake and actors.
const PAPER := preload("res://art/overlay/paper.png")
const INK := preload("res://art/overlay/ink.png")
const WASH := preload("res://art/overlay/wash.png")
const BRUSH := preload("res://art/overlay/swash.png")
const ICONS := [
	preload("res://art/overlay/flag.png"),
	preload("res://art/overlay/lock.png"),
	preload("res://art/overlay/saw.png"),
	preload("res://art/overlay/sword.png"),
	preload("res://art/overlay/dart.png"),
	preload("res://art/overlay/fist.png"),
	preload("res://art/overlay/boot.png"),
	preload("res://art/overlay/flask.png"),
	preload("res://art/overlay/bell.png"),
]
const SMALL := [
	preload("res://art/overlay/hud_sword.png"),
	preload("res://art/overlay/hud_dart.png"),
	preload("res://art/overlay/hud_fist.png"),
	preload("res://art/overlay/hud_boot.png"),
	preload("res://art/overlay/hud_flask.png")
]
const K := Color("101d21")
const IVORY := Color("fff5d9")
const GOLD := Color("ffdb8b")
const RED := Color("c53623")
const DARK := Color("371c16")
const GRASS := Color("8ee6c8")
var lock_offsets := {}
const SHORT_KEYS := {
	"Space":"空格",
	"PageUp":"PgUp", "PageDown":"PgDn", "Backspace":"Bksp", "Insert":"Ins", "Delete":"Del",
	"CapsLock":"Caps", "NumLock":"Num", "Print":"PrtSc", "ScrollLock":"ScrLk",
	"BracketLeft":"[", "BracketRight":"]", "Backslash":"\\", "Apostrophe":"'","Semicolon":";",
	"Minus":"-", "Equal":"=", "Period":".", "Comma":",", "Slash":"/"
}

func key_label(key:String) -> String:
	return SHORT_KEYS.get(key,key)

func key_labels(bindings:Dictionary) -> Dictionary:
	var labels := {}
	for action in bindings:
		labels[action] = key_label(bindings[action])
	return labels

func icon(i:int) -> Texture2D:
	return ICONS[i]

func picture(c:Node2D,i:int,at:Vector2,extent:Vector2,tint:=Color.WHITE) -> void:
	var tex:Texture2D = SMALL[i-3] if extent.x<58 and i>=3 and i<=7 else ICONS[i]
	var size := tex.get_size()
	var scale := extent/size
	size *= minf(scale.x,scale.y)
	c.draw_texture_rect(tex,Rect2(at-size*.5,size),false,tint)

func swash(c:Node2D,rect:Rect2,tone:Color) -> void:
	c.draw_texture_rect(BRUSH,rect,false,tone)

func lettering(c,at:Vector2,s:String,px:int,tint:=IVORY,calligraphy:=false,align:=0) -> void:
	var f:Font = c.BRUSH if calligraphy else c.body
	if align!=0:
		at.x -= f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*(.5 if align==1 else 1.0)
	c.draw_string_outline(f,at.round(),s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,4,Color("101517b8"))
	c.label(at,s,px,tint,calligraphy)

func seal(c,at:Vector2,s:String,r:float,paint:=RED) -> void:
	# Uneven cinnabar stamp, faint double impression and dry edges.
	c.draw_set_transform(at,-.069)
	c.draw_texture_rect(INK,Rect2(-r,-r,2*r,2*r),false,Color(.78,.63,.5))
	c.draw_texture_rect(PAPER,Rect2(-r+1,-r+1,2*r-2,2*r-2),false,paint*Color(1.05,1.72,1.7))
	c.draw_rect(Rect2(-r+4,-r+4,2*r-8,2*r-8),Color("ffdb99bb"),false,1.35,true)
	c.label(Vector2(0,r*.55),s,roundi(r*1.53),IVORY,true,true)
	c.draw_set_transform(Vector2.ZERO)

func gauge(c,x:float,w:float,unit:Dictionary,tone:Color,is_boss:bool) -> void:
	var fraction := clampf(float(unit.hp)/unit.max_hp,0,1)
	var y := 54 if is_boss else 53
	var h := 10 if is_boss else 13
	c.draw_rect(Rect2(x-1,y-2,w+2,h+4),Color("201c20"))
	c.draw_rect(Rect2(x,y,w,h),Color("573136"))
	if fraction>0:
		var value := w*fraction
		c.draw_rect(Rect2(x,y,value,h),tone.darkened(.25))
		c.draw_rect(Rect2(x,y,value,h*.72),tone)
		c.draw_line(Vector2(x,y+1),Vector2(x+value,y+1),tone.lightened(.48),2)
		c.draw_line(Vector2(x+value-1,y-1),Vector2(x+value-1,y+h),IVORY,1.5)
		if fraction<.25 and not c.low and not is_boss:
			swash(c,Rect2(x-5,y-4,w+10,h+9),Color(RED,.28+.15*sin(c.time*7)))
	swash(c,Rect2(x-12,y+h,w+24,2),Color(GOLD,.78))
	for side in [0,1]:
		var end := Vector2(x+w*side,y+h*.5)
		c.diamond(end,4.4,GOLD)
		c.diamond(end,2.3,K)

func header(c) -> void:
	var s = c.sim
	var p:Dictionary = s.player
	c.draw_texture_rect(WASH,Rect2(0,0,1280,112),false)
	# Blunt even a bright fan telegraph directly under the room name.
	c.draw_texture_rect(WASH,Rect2(0,0,1280,105),false,Color("b8c1c6d4"))
	var boss_units:Array = s.enemies.filter(func(e):return e.boss)
	var danger:bool = p.hp*4<=p.max_hp
	seal(c,Vector2(48,46),"镖",29)
	var caption:String = "生命" if "lesson_index" in s and s.lesson_index!=3 else p.style+"流"
	lettering(c,Vector2(91,42),caption,28,GOLD,true)
	lettering(c,Vector2(305,41),"%d / %d"%[p.hp,p.max_hp],19,Color("ffab7b") if danger else IVORY,false,2)
	gauge(c,91,213,p,Color("f04e32"),false)
	if "lesson_index" in s:
		instruction(c)
		return
	lettering(c,Vector2(1252,58),s.title,35,IVORY,true,2)
	var divider:float = 1252-c.BRUSH.get_string_size(s.title,HORIZONTAL_ALIGNMENT_LEFT,-1,35).x-16
	c.draw_line(Vector2(divider,22),Vector2(divider,68),Color("ecbe7299"),1.5,true)
	lettering(c,Vector2(divider-14,37),"%02d / 12"%s.room,17,GOLD,false,2)
	lettering(c,Vector2(divider-14,62),s.chapter_title,18,IVORY,false,2)
	for i in boss_units.size():
		var actor:Dictionary = boss_units[i]
		var twin:bool = actor.kind=="twins"
		var tone := (GRASS if actor.id%2==1 else Color("ff9974")) if twin else IVORY
		var w := 285 if twin else 480
		var x := (342+(0 if actor.id%2==1 else 312)) if twin else 400
		lettering(c,Vector2(x,42),actor.name,23 if twin else 26,tone,true)
		lettering(c,Vector2(x+(97 if twin else 116),41),"壹式" if actor.phase==1 else "贰式",17,GOLD)
		lettering(c,Vector2(x+w,41),"%d / %d"%[actor.hp,actor.max_hp],17,IVORY,false,2)
		gauge(c,x,w,actor,Color("de4738"),true)
		for j in actor.max_armor:
			var point := Vector2(x+j*15+5,73)
			c.diamond(point,6,K)
			c.diamond(point,4.7,GOLD if j<actor.armor else Color("695241"))

# The prompt describes the action. Its actual binding is resolved each frame,
# including after a visit to settings or switching from keyboard to touch.
func cap(c,at:Vector2,key:String,w:float,h:float) -> void:
	var box := Rect2(at-Vector2(w,h)*.5,Vector2(w,h))
	c.draw_texture_rect(PAPER,Rect2(box.position+Vector2(0,3),box.size),false,Color("844a23"))
	c.draw_texture_rect(PAPER,box,false)
	var px := roundi(h*.68)
	while px>12 and c.body.get_string_size(key,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>w-9: px -= 1
	c.label(at+Vector2(0,px*.38),key,px,K,false,true)

func lesson_keys(c,action:String) -> void:
	var k := key_labels(c.settings.keys)
	if c.touch_ui:
		var labels := {"move":"左摇杆","attack":"连斩","dart":"投镖" if c.sim.dart.is_empty() else "收镖","skill":"流派技","dash":"闪避","potion":"饮药","interact":"前往"}
		cap(c,Vector2(422,56),labels[action],127,53)
	elif action=="move":
		cap(c,Vector2(422,31),k.up,52,39)
		for i in 3: cap(c,Vector2(365+57*i,77),[k.left,k.down,k.right][i],52,39)
	elif action in ["attack","dart"]:
		cap(c,Vector2(422,31),k[action],119,40)
		lettering(c,Vector2(422,89),"或鼠标左键" if action=="attack" else "或鼠标右键",22,GOLD,false,1)
	else:
		cap(c,Vector2(422,56),k[action],135,53)

func instruction(c) -> void:
	var s = c.sim
	var p:Dictionary = s.prompt
	var current:int = s.ORDER.find(s.lesson_index)
	var col := GRASS if s.complete else GOLD
	var pos := Vector2(1020,32)
	c.draw_line(pos,pos+Vector2(207,0),Color(GOLD,.45),2,true)
	for i in s.ORDER.size():
		var point := pos+Vector2(207*i/(s.ORDER.size()-1.0),0)
		var reached:bool = i<current or (i==current and s.complete)
		c.diamond(point,12 if i==current else 8,GOLD if i<=current else Color("8a8068"))
		c.diamond(point,9 if i==current else 6,GOLD if reached else (RED if i==current else K))
		if i==current: c.diamond(point,4,IVORY)
	var detail:String = p.progress if p.progress!="" else s.TITLES[s.lesson_index]
	if s.lesson_index==0 and p.action=="move": detail = "移动"
	if s.lesson_index==5 and s.reviewing: detail = "重温"
	lettering(c,Vector2(1124,78),detail,28,col,true,1)
	c.draw_texture_rect(PAPER,Rect2(321,0,642,113),false,col)
	c.draw_texture_rect(INK,Rect2(322,-3,640,114),false)
	if s.complete:
		seal(c,Vector2(422,55),"成",34)
	elif p.ready:
		lesson_keys(c,p.action)
	else:
		picture(c,{"move":6,"attack":3,"dash":6,"potion":7,"dart":4,"skill":5,"interact":0}[p.action],Vector2(422,54),Vector2(98,82))
	swash(c,Rect2(517,12,2,86),Color(col,.65))
	var px := 38
	while px>20 and c.body.get_string_size(p.goal,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>404: px -= 1
	lettering(c,Vector2(538,37+px*.35),p.goal,px,col)
	px = 24
	while px>16 and c.body.get_string_size(p.effect,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>404: px -= 1
	lettering(c,Vector2(538,79+px*.35),p.effect,px,IVORY)

# Paint under the fighters so the target never covers a sword, rope or hit.
func destination(c) -> void:
	var s = c.sim
	if s.complete or s.prompt.marker==Vector2.ZERO: return
	var q:Vector2 = s.prompt.marker+c.offset
	var walk:bool = s.prompt.action=="move"
	var pulse:float = 0.0 if c.low else sin(c.time*4)
	var radius := (57 if walk else 44)+pulse*3
	c.draw_set_transform(q,0,Vector2(1,.46))
	c.draw_circle(Vector2.ZERO,radius,Color("ffdc7040"),true,-1,true)
	c.draw_arc(Vector2.ZERO,radius,0,TAU,56,K,10,true)
	c.draw_arc(Vector2.ZERO,radius,0,TAU,56,GOLD,5,true)
	c.draw_arc(Vector2.ZERO,radius-11,0,TAU,56,IVORY,2.5,true)
	c.draw_set_transform(Vector2.ZERO)
	if not walk: return
	var start:Vector2 = s.player.pos+c.offset
	var dir := start.direction_to(q)
	var length := start.distance_to(q)
	for i in range(55,int(length)-57,35):
		var tip:Vector2 = start+dir*(i+pulse*5)
		var points := PackedVector2Array([tip-dir*12+dir.orthogonal()*9,tip,tip-dir*12-dir.orthogonal()*9])
		c.draw_polyline(points,K,8,true)
		c.draw_polyline(points,GOLD,4,true)
	swash(c,Rect2(q+Vector2(-65,-87),Vector2(130,45)),K)
	lettering(c,q+Vector2(0,-55),"走到这里",23,GOLD,false,1)
	c.draw_colored_polygon([q+Vector2(-10,-42),q+Vector2(10,-42),q+Vector2(0,-30)],K)

func skill(c,i:int,data:Array) -> void:
	var x:float = [22,194,366,538,1033][i]
	var pos := Vector2(x+26,681)
	var key := key_label(c.settings.keys[data[0]])
	var key_px := mini(17,floori(17*93/maxf(1,c.body.get_string_size(key,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x)))
	var cooling:bool = data[2]>0
	var ready:float = 1.0-float(data[2])/data[3]
	var empty:bool = i==4 and c.sim.player.flasks==0
	var highlight:bool = i==1 and not c.sim.dart.is_empty()
	var pop := GRASS if highlight else GOLD
	if "lesson_index" in c.sim:
		if data[0] not in c.sim.learned: return
		if c.sim.prompt.action!=data[0]:
			picture(c,3+i,pos,Vector2(39,39),Color("fff2df93"))
			lettering(c,Vector2(x+55,688),data[1],21,Color("ffefd6aa"),true)
			return
		if c.sim.prompt.ready:
			swash(c,Rect2(x-13,650,173 if i!=4 else 244,64),RED)
	c.draw_circle(pos,26,Color("423325") if not cooling else Color("18232a"),true,-1,true)
	c.draw_arc(pos,24,-1.45,4.56,48,Color("8e7146"),2,true)
	if cooling:
		c.draw_arc(pos,25,-PI/2,-PI/2+maxf(.01,TAU*ready),40,GRASS,3.7,true)
	else:
		c.draw_arc(pos,25,-PI*.45,PI*.7,32,pop,1.5,true)
	picture(c,3+i,pos,Vector2(46,46),Color(1.03,.96,.88) if cooling or empty else Color(1.33,1.22,1.12))
	lettering(c,Vector2(x+62,680),data[1],22,IVORY if not highlight else GRASS,true)
	lettering(c,Vector2(x+62,704),key,key_px,pop)
	if i==4:
		lettering(c,Vector2(1172,687),"×",18,IVORY,false,2)
		lettering(c,Vector2(1192,688),str(c.sim.player.flasks),22,GOLD,false,1)
	if cooling:
		lettering(c,Vector2(1250 if i==4 else x+146,681),"%.1f"%(ceilf(data[2]/6.0)*.1),18,GOLD,false,2)

func hud(c) -> void:
	header(c)
	c.draw_set_transform(Vector2(0,720),0,Vector2(1,-1))
	c.draw_texture_rect(WASH,Rect2(0,0,1280,101),false)
	c.draw_set_transform(Vector2.ZERO)
	var s = c.sim
	if "lesson_index" in s:
		if s.complete: return
		if not c.touch_ui: lettering(c,Vector2(853,691),"Esc   暂停",22,IVORY,false,1)
	if c.touch_ui and s.gates.is_empty(): return
	if not s.gates.is_empty():
		if "lesson_index" in s: return
		var next := ""
		for g in s.gates:
			if s.player.pos.distance_to(g.pos)<=88: next = g.title
		var prompt := "靠近旗帜    按 %s 确认"%key_label(c.settings.keys.interact) if next=="" else "按 %s 前往   %s"%[key_label(c.settings.keys.interact),next]
		if c.touch_ui:
			prompt = "靠近旗帜，点按前往" if next=="" else "点按前往    "+next
		if s.room==1 and s.gates.size()==2 and next=="":
			prompt = "比较风险和奖励，走近一面旗"
		lettering(c,Vector2(640,690),prompt,25,GOLD if next!="" else IVORY,false,1)
		return
	var p:Dictionary = s.player
	var skills := [
		["attack","连斩",0,1],
		["dart","投镖" if s.dart.is_empty() else "收镖",p.dart_cd,8 if not s.dart.is_empty() else (30 if "回风结" in s.upgrades else 45)],
		["skill",p.style,p.skill_cd,270 if "换气诀" in s.upgrades else 360],
		["dash","闪避",p.dash_cd,48 if "轻身符" in s.upgrades else 60],
		["potion","饮药",p.flask_cd,40]
	]
	for i in skills.size(): skill(c,i,skills[i])

func flag(c,g:Dictionary) -> void:
	var q:Vector2 = g.pos
	var near:bool = c.sim.player.pos.distance_to(q)<=88
	var pulse:float = 0 if c.low else sin(c.time*3)
	var stamp := Color("aa3320") if near else Color("743c20")
	var sign_text := "壹" if g==c.sim.gates[0] else "贰"
	var practice:bool = "lesson_index" in c.sim
	if practice:
		c.draw_texture_rect(c.details.glow,Rect2(q-Vector2(153,75),Vector2(306,150)),false,Color(GOLD,.67+pulse*.14))
		if not near:
			swash(c,Rect2(q+Vector2(-87,-100),Vector2(154,50)),K)
			lettering(c,q+Vector2(-10,-66),"走进旗圈",25,GOLD,false,1)
			c.draw_colored_polygon([q+Vector2(-22,-52),q+Vector2(2,-52),q+Vector2(-10,-37)],K)
	else:
		var r := Rect2(33,q.y-108,380,161)
		c.draw_texture_rect(PAPER,Rect2(r.position+Vector2(3,5),r.size),false,Color("170e07a8"))
		c.draw_texture_rect(PAPER,r,false,Color.WHITE if near else Color("f7efde"))
		swash(c,Rect2(45,q.y-30,343,3),Color("924322b2"))
		seal(c,Vector2(78,q.y-66),sign_text,22,stamp)
		c.label(Vector2(113,q.y-52),g.title,34,K,true)
		c.label(Vector2(334,q.y-58),g.risk,18,Color("8c2e20"),false,true)
		var icon_id := 3
		if g.reward in ["金疮散","水囊","饮月碗","镖局令","补给","歇脚","续命线"]: icon_id = 7
		if g.reward in ["引沙铃","换气诀","铜护腕","驼绒袄"]: icon_id = 8
		if g.reward in ["轻身符","踏雪靴"]: icon_id = 6
		if g.reward in ["回风结","追星纹","穿甲锥","鹰爪钩","燕尾镖"]: icon_id = 4
		if g.reward in ["破阵旗","赤心印","断玉佩"]: icon_id = 5
		picture(c,icon_id,Vector2(372,q.y-1),Vector2(55,55),Color("8d543175"))
		c.label(Vector2(63,q.y+4),g.reward,23,DARK)
		c.label(Vector2(63,q.y+32),g.desc,18,K)
		if near:
			swash(c,Rect2(185,q.y-26,165,39),RED)
			c.label(Vector2(266,q.y), "已选中",18,IVORY,false,true)
	# Keep the path to the player entirely open. A pair of crescent strokes
	# and short brush tips point to the 88-pixel interaction radius at the flag.
	c.draw_set_transform(q,0,Vector2(1,.48))
	for j in 6:
		c.draw_circle(Vector2.ZERO,92-j*7,Color("4c1e0a14"),true,-1,true)
	for side in [-1.0,1.0]:
		var points := PackedVector2Array()
		var shade := PackedVector2Array()
		for j in 33:
			var u := j/32.0
			var angle:float = (u-.5)*2.45
			var d := Vector2(sin(angle),cos(angle)*side)
			points.append(d*(87.5+1.8*sin(j*.39)))
			shade.append(d*(89+2*sin(j*.39)))
		for j in range(32,-1,-1):
			var u := j/32.0
			var angle:float = (u-.5)*2.45
			var d := Vector2(sin(angle),cos(angle)*side)
			points.append(d*(87.5+1.8*sin(j*.39)-8.5*pow(maxf(sin(u*PI),0.0),1.6)))
			shade.append(d*(87+2*sin(j*.39)-14*pow(maxf(sin(u*PI),0.0),1.6)))
		c.draw_colored_polygon(shade,Color("601d0cb0"))
		c.draw_colored_polygon(points,Color("fff6bb") if near else Color("ffcf69"))
		c.draw_arc(Vector2.ZERO,72+2*pulse,(PI*.5-.71)*side,(PI*.5+.71)*side,32,Color(GOLD,.9 if near else .53),2.6,true)
	c.draw_set_transform(Vector2.ZERO)
	for i in 2:
		var tip := q+Vector2(-113+20*i+pulse*4,1)
		c.draw_colored_polygon([tip+Vector2(-16,-12),tip+Vector2(6,0),tip+Vector2(-17,14),tip+Vector2(-9,0)],DARK)
		c.draw_colored_polygon([tip+Vector2(-13,-9),tip+Vector2(3,0),tip+Vector2(-14,10),tip+Vector2(-7,0)],GOLD if not near else IVORY)
	# Flatten the banner's silhouette away from the brass spike, leaving
	# a much darker contact patch immediately under the pole.
	var foot := q+Vector2(60,2)
	c.draw_set_transform_matrix(Transform2D(Vector2(.65,-.06),Vector2(.60,.19),foot))
	picture(c,0,Vector2(44,-92),Vector2(165,189),Color("23130d62"))
	c.draw_set_transform(foot,0,Vector2(1,.27))
	for radius in [32,24,16,10]:
		c.draw_circle(Vector2.ZERO,radius,Color("2414074b"),true,-1,true)
	c.draw_set_transform(foot,pulse*.015)
	picture(c,0,Vector2(44,-92),Vector2(165,189))
	c.draw_set_transform(Vector2.ZERO)
	if not practice: seal(c,q+Vector2(192,-67),sign_text,21,stamp)

func tool(c,trap:Dictionary,tint:Color) -> void:
	var live:bool = trap.active
	var q:Vector2 = trap.pos + c.offset
	if trap.kind=="saw":
		c.details.saw(c,trap,q,icon(2),tint)
	else:
		c.draw_set_transform(q,0,Vector2(1,.35))
		for radius in [48,42,36]:
			c.draw_circle(Vector2(0,14),radius,Color("1d100b5b"),true,-1,true)
		if live:
			c.draw_arc(Vector2.ZERO,48,0,TAU,64,Color("56280f"),5.5,true)
			c.draw_arc(Vector2.ZERO,48,0,TAU,64,GOLD,2.7,true)
		c.draw_set_transform(Vector2.ZERO)
		picture(c,1,Vector2(0,-34)+q,Vector2(84,96),tint)
		if live: lock_prompt(c,trap.pos)

func lock_prompt(c,center:Vector2) -> void:
	# A reader can follow a stationary label more easily. Keep its last anchor
	# until a character actually crosses it, then select a free side.
	var anchors := [Vector2(0,-98),Vector2(-90,-83),Vector2(90,-83),Vector2(0,43)]
	var slots := anchors.duplicate()
	if lock_offsets.has(center): slots.push_front(lock_offsets[center])
	for delta in slots:
		var at:Vector2 = center + delta
		var box := Rect2(at-Vector2(50,13),Vector2(100,26))
		if box.position.y<93 or box.end.y>646: continue
		var free := true
		for unit in c.sim.enemies+[c.sim.player]:
			var radius := 103 if unit.get("boss",false) else 76
			var height := 228 if unit.get("boss",false) else 171
			if box.intersects(Rect2(unit.pos-Vector2(radius,height),Vector2(radius*2,height+8))):
				free = false
				break
		if not free: continue
		lock_offsets[center] = delta
		at += c.offset
		if delta!=anchors[0]:
			c.draw_line(at,center+c.offset+Vector2(0,-33).lerp(delta,.43),Color("61381f"),3,true)
			c.draw_line(at,center+c.offset+Vector2(0,-33).lerp(delta,.43),GOLD,1.5,true)
		swash(c,Rect2(at-Vector2(64,17),Vector2(128,35)),K)
		lettering(c,at+Vector2(0,7),"收镖解锁",17,GOLD,false,1)
		break
