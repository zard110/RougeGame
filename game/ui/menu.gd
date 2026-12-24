extends Node2D

const INK := Color("#102128")
const JADE := Color("#203b3e")
const GOLD := Color("#f3cb81")
const WHITE := Color("#ffefd0")
const MUTED := Color("#bdc7b0")
const RED := Color("#c3412f")
const FAINT := Color("f3cb8150")
const NAMES = ["崩山斩","聚沙缚","飞燕环"]
const SKILLS = ["重斩破开铁甲","将群敌拉到身前","旋身追击四周敌人"]
const LESSON_ART := [3,6,4,5,7,0]
var app
var body := FontVariation.new()
var brush := FontVariation.new()
var art
var boxes := []
const SCROLL := preload("res://art/overlay/landscape.png")
const VELLUM := preload("res://art/overlay/paper.png")
const INK_PAPER := preload("res://art/overlay/ink.png")
const WASH := preload("res://art/overlay/wash.png")
var printwork := preload("res://view/overlay.gd").new()

func _ready() -> void:
	body.base_font = preload("res://fonts/NotoSansSC.ttf")
	body.variation_opentype = {0x77676874: 550}
	brush.base_font = preload("res://fonts/MaShanZheng.ttf")
	brush.fallbacks = [body]
	if ResourceLoader.exists("res://art/title.png"): art = load("res://art/title.png")

func rebuild() -> void:
	boxes.clear()
	var n: int = app.entries.size()
	for i in n:
		match app.state:
			"title": boxes.append(Rect2(96,260+i*53,350,49))
			"pause": boxes.append(Rect2(193,214+i*62,345,51) if app.training else Rect2(193,224+i*66,345,55))
			"styles": boxes.append(Rect2(163+325*i,207,304,287) if i<3 else Rect2(511,541,258,52))
			"settings": boxes.append(Rect2(321,179+68*i,638,55))
			"bindings": boxes.append(Rect2(227+421*floori(i/5.0),189+66*(i%5),405,53) if i<10 else Rect2(510,545,260,52))
			"archive":
				var count := mini(6,app.profile.data.stories.size()-app.archive_page*6)
				if i < count: boxes.append(Rect2(305,170+i*57,670,49))
				else: boxes.append(Rect2(640-(n-count)*119+238*(i-count),547,227,51))
			"story": boxes.append(Rect2(823+i*165,588,147,48))
			"result": boxes.append(Rect2(229+i*277,533,260,58))
			"confirm": boxes.append(Rect2(349+i*305,394,276,52))
			_: boxes.append(Rect2(510,541,260,52))
	queue_redraw()

func hit(pos: Vector2) -> int:
	for i in boxes.size():
		if boxes[i].has_point(pos): return i
	return -1

func lock_text(i: int) -> String:
	return "击败铁甲驮将后解锁" if i==1 else "抵达第八间或结算三局后解锁"

func txt(s: String, x: float, y: float, size: int, c := WHITE, hand := false, width := -1.0, center := false) -> void:
	var font := brush if hand else body
	if width > 0:
		while size>13 and font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>width:
			size -= 1
	var base := y + (font.get_ascent(size)-font.get_descent(size))*0.5
	draw_string(font,Vector2(x,roundf(base)),s,HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT,width,size,c)

func center_text(s: String, y: float, size: int, c := WHITE, hand := false) -> void:
	txt(s,110,y,size,c,hand,1060,true)

func panel(rect:Rect2, fill:=INK, border:=GOLD, _cut:=0.0) -> void:
	draw_texture_rect(VELLUM,rect.grow(1.5),false,border)
	if fill.r<0.15: draw_texture_rect(INK_PAPER,rect,false)
	else: draw_texture_rect(VELLUM,rect,false,fill*Color(1.1,1.3,1.8))

func knot(pos: Vector2, size: float, col: Color) -> void:
	var dx := Vector2(size,0)
	var dy := Vector2(0,size)
	draw_colored_polygon([pos-dx,pos-dy,pos+dx,pos+dy],col)
	draw_colored_polygon([pos-dx*.5,pos-dy*.5,pos+dx*.5,pos+dy*.5],INK)

func line_art(x: float,y: float,w: float) -> void:
	draw_line(Vector2(x,y),Vector2(x+w,y),FAINT,1.5,true)
	knot(Vector2(x,y),5,GOLD)
	knot(Vector2(x+w,y),5,GOLD)

func stroke(rect:Rect2) -> void:
	var area := rect.grow_individual(13,7,17,7)
	printwork.swash(self,area,Color("8e211ac0"))
	printwork.swash(self,area.grow(-1.5),Color("ca3a27"))

func foot_wash(height:float) -> void:
	draw_set_transform(Vector2(0,720),0,Vector2(1,-1))
	draw_texture_rect(WASH,Rect2(0,0,1280,height),false)
	draw_set_transform(Vector2.ZERO)

func backdrop() -> void:
	if not app.battle:
		if art: draw_texture_rect(art,Rect2(0,0,1280,720),false)
		else: draw_rect(Rect2(0,0,1280,720),INK)
	else:
		draw_rect(Rect2(0,0,1280,720),Color("03101647") if app.state=="story" else Color("031016bd"))
		if app.training:
			draw_texture_rect(WASH,Rect2(0,0,1280,185),false)
			foot_wash(166)

func title() -> void:
	if not app.settings.low_fx:
		for i in 44:
			var t: float = app.elapsed * (0.55 + (i%8)*.08)
			var p := Vector2(fposmod(401*i+t*17,1280),fposmod(197*i-t*8,720))
			draw_circle(p,1+(i%5)*.3,Color(GOLD,.25+.2*sin(t+i)),true,-1,true)
	for i in 3:
		var x := 71+138*i
		var y := [119,129,119][i] as int
		txt("缚风行"[i],x+4,y+5,161,INK,true)
		txt("缚风行"[i],x,y,161,WHITE,true)
	panel(Rect2(512,130,44,76),RED,GOLD,4)
	txt("大",515,152,34,WHITE,true,38,true)
	txt("漠",515,184,34,WHITE,true,38,true)
	line_art(92,230,449)
	for i in boxes.size():
		var rect: Rect2 = boxes[i]
		var mid := rect.get_center().y
		var active: bool = app.focus==i
		if active: stroke(rect)
		knot(Vector2(119,mid),8.0 if active else 4.0,GOLD if active else MUTED)
		txt(app.entries[i],148,mid,34,WHITE if active else GOLD,true)
		if app.entries[i]=="继续旅程":
			txt("第 %d 间"%app.profile.data.active.room,329,mid,18,WHITE)
		elif i==0 and app.needs_intro():
			txt("从基础练起" if app.entries[i]=="启程" else "接着上次练",305,mid,19,WHITE if active else GOLD)
	foot_wash(145)
	txt("点按菜单选择" if app.touch_ui else "方向键选择    回车确认    鼠标点击",87,662,22,WHITE)
	if not app.web: txt("F11 切换全屏",87,696,18,GOLD)
	elif app.profile.persistent: txt("旅程自动保存在此浏览器中",87,696,18,GOLD)
	else: txt("浏览器无法保存进度，刷新或关闭页面后将丢失本次进度",87,696,18,GOLD)

func frame(title_text: String,w := 881.0,h := 565.0) -> void:
	var rect := Rect2(640-w*.5,360-h*.5,w,h)
	if not app.battle: draw_rect(Rect2(0,0,1280,720),Color("06121677"))
	draw_texture_rect(INK_PAPER,rect.grow(9),false,Color("03090680"))
	draw_texture_rect(VELLUM,rect.grow(1.4),false,Color("d8bb8ccc"))
	draw_texture_rect(SCROLL,rect,false)
	var y := rect.position.y+49
	var span := minf(110,w*.17)
	for dir in [-1,1]:
		var center:float = 640+dir*(title_text.length()*25+span*.75)
		printwork.swash(self,Rect2(center-span/2,y+3,span,3),Color("dfb57b88"))
		knot(Vector2(center-dir*span*.42,y+4),4,GOLD)
	center_text(title_text,y,51,GOLD,true)

func buttons(start := 0) -> void:
	for i in range(start,boxes.size()):
		var r: Rect2 = boxes[i]
		if i==app.focus:
			stroke(r)
		else:
			printwork.swash(self,r.grow_individual(6,0,6,0),Color("091b2260"))
			printwork.swash(self,Rect2(r.position+Vector2(19,r.size.y-2),Vector2(r.size.x-38,2)),FAINT)
		txt(app.entries[i],r.position.x+1,r.get_center().y+2,31,Color("121818a0"),true,r.size.x,true)
		txt(app.entries[i],r.position.x,r.get_center().y,31,WHITE if i==app.focus else GOLD,true,r.size.x,true)

func _draw() -> void:
	if not app or app.state == "": return
	if app.state == "play":
		if app.training: transition()
		if app.mouse_aim and not app.touch_ui and not (app.training and app.training.complete):
			draw_arc(app.aiming,10,0,TAU,24,INK,4,true)
			draw_arc(app.aiming,10,0,TAU,24,WHITE,2,true)
			draw_circle(app.aiming,2,RED)
		return
	backdrop()
	match app.state:
		"title": title()
		"pause":
			if app.training: training_pause()
			else: pause_sheet()
		"confirm":
			frame("重新启程",721,290)
			center_text("这会放弃未完成的旅程，本局不计入战绩。",334,23)
			buttons()
		"styles": styles()
		"settings": settings()
		"bindings": bindings()
		"archive": archive()
		"records": records()
		"result": result()
		"story": story()
		"guide": guide()
	if app.touch_ui:
		if app.state=="settings": center_text("点按音量条调节音量，按键设置仅适用于外接键盘。",679,20,WHITE)
		if app.state=="pause" and not app.training: center_text("再次投镖即可收镖，红绳穿过敌人时可以破甲。",679,20,WHITE)
	elif app.state not in ["title","story"]:
		foot_wash(96)
		center_text("左右调节    回车确认    Esc 返回" if app.state == "settings" else "方向键选择    回车确认    Esc 返回",679,19,WHITE)
	if app.flash_time>0 or app.profile.error!="":
		printwork.swash(self,Rect2(150,642,980,77),INK)
		center_text(app.flash if app.flash_time>0 else app.profile.error,679,21,GOLD)

# Let the strike, heal or recall finish in place. Only the lower margin
# introduces the next move, leaving the fighters and the result legible.
func transition() -> void:
	var s = app.training
	var stage:int = s.ORDER.find(s.lesson_index)
	if not s.complete:
		if not app.settings.low_fx and s.tick<14 and stage>0 and s.room_id!=s.STAGES[s.ORDER[stage-1]]:
			draw_texture_rect(WASH,Rect2(0,-160,1280,1130),false,Color(INK,.28*(1-smoothstep(0.,14.,s.tick))))
		return
	var progress := clampf(float(app.feedback_ticks)/app.feedback_duration(),0,1)
	var following := stage+1
	var msg := "返回标题" if app.reviewing else "踏上旅程"
	if following<s.ORDER.size():
		msg = "接下来   "+s.TITLES[s.ORDER[following]]
		if app.reviewing and following==s.ORDER.size()-1: msg = "到旗边结束重温"
	var box := Rect2(408,631,464,74)
	printwork.swash(self,box,Color("0b1e24ed"))
	txt(msg,436,660,33,GOLD,true,408,true)
	line_art(497,690,286)
	var head := Vector2(497+286*progress,690)
	draw_line(Vector2(497,690),head,GOLD,2.5,true)
	knot(head,6,WHITE)
	if not app.settings.low_fx and progress>.77 and following<s.ORDER.size() and s.room_id!=s.STAGES[s.ORDER[following]]:
		var tint := Color(INK,smoothstep(.77,1.,progress)*.28)
		draw_texture_rect(WASH,Rect2(0,-160,1280,1130),false,tint)

func training_pause() -> void:
	var s = app.training
	var i: int = s.lesson_index
	var p: Dictionary = s.prompt
	frame("暂歇",1020)
	var note := "结束重温后返回标题，不影响旅程。" if app.reviewing else "跳过后直接启程，随时可从标题重温教学。"
	center_text(note,182,22,WHITE)
	buttons()
	var r := Rect2(572,218,512,355)
	draw_texture_rect(INK_PAPER,r.grow(4),false,Color("10080699"))
	draw_texture_rect(VELLUM,r,false)
	var ink := Color("382317")
	var vermilion := Color("912618")
	printwork.picture(self,LESSON_ART[i],Vector2(828,321),Vector2(179,155))
	txt(p.goal,604,427,36,vermilion,true,448,true)
	txt(p.effect,595,477,23,ink,false,466,true)
	printwork.swash(self,Rect2(656,504,344,3),Color("a97f4799"))
	txt(lesson_control(p.action),600,532,22,vermilion,false,456,true)

func lesson_control(action: String) -> String:
	if app.touch_ui:
		return {"move":"拖动左摇杆移动","attack":"按住连斩","dash":"点按闪避","dart":"先点投镖，再点收镖",
			"skill":"点按流派技","potion":"点按饮药","interact":"靠近红旗，点按前往"}[action]
	var k := printwork.key_labels(app.settings.keys)
	return {"move":"%s %s %s %s 移动"%[k.up,k.left,k.down,k.right],"attack":"按住 %s 或鼠标左键连斩"%k.attack,
		"dash":"按 %s 闪避"%k.dash,"dart":"按 %s 或鼠标右键投镖，再按收镖"%k.dart,
		"skill":"按 %s 施展流派技"%k.skill,"potion":"按 %s 饮药"%k.potion,"interact":"靠近红旗，按 %s 前往"%k.interact}[action]

func styles() -> void:
	frame("择定流派",1020)
	center_text("本局招式随流派而定，路上所得强化仅在本局生效。",174,20,MUTED)
	for i in 3:
		var r: Rect2 = boxes[i]
		var active: bool = i==app.focus
		var enabled: bool = app.entries[i] in app.profile.data.styles
		var x := r.position.x
		var col := GOLD if enabled else MUTED
		draw_texture_rect(VELLUM,r,false,Color.WHITE if active else Color("e6c08399"))
		draw_texture_rect(INK_PAPER,r.grow(-3),false,Color("e5fbff") if active else Color("b6c8c7"))
		var tint := Color(1.17,1.14,1.1,1.0) if enabled else Color("e2dccab7")
		printwork.picture(self,[3,4,6][i],Vector2(x+152,263),Vector2(114,92),tint)
		if active: stroke(Rect2(x+43,305,217,53))
		txt(app.entries[i],x,331,47,WHITE if active else col,true,r.size.x,true)
		txt(NAMES[i],x,383,27,col,true,r.size.x,true)
		txt(SKILLS[i],x,417,20,WHITE,false,r.size.x,true)
		line_art(x+59,440,r.size.x-118)
		var start := "点按启程" if app.touch_ui else "回车启程"
		txt(start if enabled else lock_text(i),x+14,465,19,col,false,r.size.x-28,true)
	buttons(3)

func setting_row(i: int, label: String, value: String) -> void:
	var r: Rect2 = boxes[i]
	var y := r.get_center().y
	if app.focus == i: stroke(r)
	else: printwork.swash(self,Rect2(r.position+Vector2(10,r.size.y-2),Vector2(r.size.x-20,2)),FAINT)
	txt(label,r.position.x+35,y,23,WHITE)
	txt(value,r.end.x-138,y,22,GOLD,false,119,true)

func settings() -> void:
	frame("设置")
	for i in 2:
		var value: float = app.settings.music if i==0 else app.settings.sfx
		setting_row(i,app.entries[i],"")
		var y: float = boxes[i].get_center().y
		draw_line(Vector2(600,y),Vector2(880,y),INK,6)
		draw_line(Vector2(600,y),Vector2(600+280*value,y),GOLD,4)
		knot(Vector2(600+280*value,y),10,WHITE)
		txt("%d"%roundi(value*100),898,y,19,WHITE)
	setting_row(2,"低特效","开" if app.settings.low_fx else "关")
	setting_row(3,"按键设置","更改")
	buttons(4)

func bindings() -> void:
	frame("按键设置",970)
	center_text("选中动作后按下新键，重复按键自动对调。",168,18,MUTED)
	for i in 10:
		var action: String = app.Profile.DEFAULTS.keys()[i]
		setting_row(i,app.entries[i],app.settings.keys[action])
	buttons(10)
	if app.binding != "":
		draw_rect(Rect2(0,0,1280,720),Color("030d13af"))
		panel(Rect2(334,275,612,157),INK)
		center_text("请按下新键   ·   "+app.entries[app.focus],335,33,GOLD,true)
		center_text("按 Esc 或点按画面取消" if app.web else "Esc 取消",392,19,MUTED)

func archive() -> void:
	frame("故事回看")
	var n := mini(6,app.profile.data.stories.size()-app.archive_page*6)
	if n==0: center_text("启程后，沿途的故事将收录于此。",345,23,MUTED)
	for i in n:
		var s = app.profile.data.stories[app.archive_page*6+i]
		setting_row(i,s.title,"%d 段"%s.lines.size())
	buttons(n)

func duration(tick: int) -> String:
	return "%02d 分 %02d 秒"%[floori(tick/3600.0),floori(tick/60.0)%60]

func records() -> void:
	frame("战绩与流派",1000)
	var d = app.profile.data
	var stats := [str(d.runs),str(d.wins),str(d.best),str(d.kills),duration(d.fastest) if d.fastest>0 else "暂无"]
	for i in 5:
		var x := 208+i*173
		txt(["结算局数","通关次数","最远房间","累计击败","最快通关"][i],x,205,20,MUTED,false,173,true)
		txt(stats[i],x,252,30,GOLD,false,173,true)
	line_art(227,302,826)
	for i in 3:
		var y := 354+i*61
		var style: String = app.Profile.STYLES[i]
		txt(style,242,y,34,WHITE,true)
		txt(NAMES[i],395,y,22,GOLD)
		txt(SKILLS[i],515,y,21,WHITE)
		txt("已解锁" if style in d.styles else lock_text(i),774,y,19,MUTED,false,271,true)
	buttons()

func story() -> void:
	var r := Rect2(106,395,1068,251)
	draw_texture_rect(SCROLL,r,false)
	printwork.swash(self,Rect2(127,584,706,59),Color("10202bce"))
	printwork.swash(self,Rect2(1032,411,126,46),Color("10202bc6"))
	stroke(Rect2(146,367,305,75))
	txt(app.story_title,146,404,40,WHITE,true,305,true)
	txt("%d  /  %d"%[app.page+1,app.lines.size()],1065,434,19,GOLD)
	var text: String = app.lines[app.page]
	var wrap := 32
	var rows := []
	while text.length()>wrap:
		var boundary := wrap
		if text.length()-wrap<11:
			for j in range(wrap-1,16,-1):
				if text[j] in "，。？！；":
					boundary = j+1
					break
		if text[boundary] in "，。、？！；：”」": boundary -= 1
		rows.append(text.left(boundary))
		text = text.substr(boundary)
	rows.append(text)
	for i in rows.size():
		txt(rows[i],168,486+i*41,26,WHITE,false,937)
	if app.touch_ui:
		var hint := "稍候自动继续" if app.story_end!="archive" else "点按跳过，返回故事目录"
		txt(hint,168,612,21,GOLD,false,626)
	elif app.story_end!="archive": txt("回车继续    Esc 跳过    稍候自动继续",168,612,19,MUTED)
	else: txt("回车继续    Esc 返回故事目录",168,612,19,MUTED)
	if app.story_end!="archive" and not app.settings.low_fx:
		var progress := clampf(app.elapsed/app.story_duration(),0,1)
		draw_line(Vector2(168,572),Vector2(1111,572),FAINT,2)
		draw_line(Vector2(168,572),Vector2(168+943*progress,572),GOLD,2)
	buttons()

func result() -> void:
	var s = app.sim
	var won: bool = s.mode=="win"
	frame("风回大漠" if won else "折戟黄沙",965)
	center_text("%s流   ·   %s   ·   第 %d 间   %s"%[s.player.style,s.chapter_title,s.room,s.title],201,25,WHITE)
	line_art(271,240,738)
	for i in 4:
		var x := 253+193*i
		txt(["本局用时","击败","造成伤害","饮药"][i],x,284,20,MUTED,false,193,true)
		txt(str([duration(s.tick),s.stats.kills,s.stats.damage,s.stats.flasks][i]),x,329,29,GOLD,false,193,true)
	line_art(271,377,738)
	center_text("本局强化   "+("、".join(s.upgrades) if s.upgrades else "无"),425,20,WHITE)
	var msg := "战绩与故事已收录。再次启程时，需重新收集强化。"
	if app.unlocked: msg = "新流派已解锁    " + "、".join(app.unlocked)
	center_text(msg,480,22,GOLD)
	buttons()

func guide() -> void:
	frame("招式手册",955)
	var k := printwork.key_labels(app.settings.keys)
	var names := [k.up+" "+k.left+" "+k.down+" "+k.right,k.attack+" ／ 左键", k.dart+" ／ 右键",k.skill,k.dash,k.potion,k.interact]
	var desc := ["移动。用鼠标指向目标，键盘攻击自动瞄准。","按住连斩，第三击威力更强。","投镖钉住落点，走位后再次按键，沿线收镖破甲。","施展所选流派的招式。","向移动方向闪避，穿过敌人的进攻。","饮药恢复体力。","靠近路口，确认所选路径。"]
	if app.touch_ui:
		names = ["左摇杆","连斩","投镖 ／ 收镖","流派技","闪避","饮药","前往"]
		desc[0] = "拖动摇杆移动，攻击时自动瞄准。"
		desc[2] = "投镖钉住落点，走位后点按收镖，沿线破甲。"
	for i in names.size():
		if i==0 and body.get_string_size(names[0],HORIZONTAL_ALIGNMENT_LEFT,-1,18).x>173:
			txt(k.up+"   "+k.left,197,193,17,GOLD,false,203,true)
			txt(k.down+"   "+k.right,197,216,17,GOLD,false,203,true)
		else:
			txt(names[i],212,205+i*46,20,GOLD,false,173,true)
		txt(desc[i],416,205+i*46,22,WHITE,false,631)
	buttons()

func pause_sheet() -> void:
	var s = app.sim
	var buffs: Array = s.upgrades
	frame("暂歇",1020,555)
	center_text("%s流   ·   第 %d 间   %s"%[s.player.style,s.room,s.title],184,21,MUTED)
	buttons()
	var r := Rect2(572,217,512,344)
	draw_texture_rect(INK_PAPER,r.grow(4),false,Color("10080699"))
	draw_texture_rect(VELLUM,r,false)
	var ink := Color("382317")
	var vermilion := Color("882419")
	txt("本局强化" if buffs else "行镖要诀",614,258,34,ink,true)
	printwork.swash(self,Rect2(789,257,249,3),Color("a97f4799"))
	if buffs.is_empty():
		printwork.picture(self,4,Vector2(828,360),Vector2(165,135))
		txt("投出绳镖后，绕到敌人身后。",591,464,21,ink,false,474,true)
		var recall := "红绳穿过敌人时，按 %s 收镖破甲。"%printwork.key_label(app.settings.keys.dart)
		txt("红绳穿过敌人时，点按收镖破甲。" if app.touch_ui else recall,591,502,21,vermilion,false,474,true)
	else:
		for i in buffs.size():
			var y := 304+42*i
			txt(buffs[i],614,y,22,vermilion)
			txt(s.Relics.TEXT[buffs[i]],715,y,20,ink,false,340)
		if buffs.size()<4:
			printwork.picture(self,8,Vector2(964,471),Vector2(126,115),Color("98653771"))
