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
var app
var body := FontVariation.new()
var brush := FontVariation.new()
var art
var boxes := []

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
			"pause": boxes.append(Rect2(462 if app.sim.upgrades.is_empty() else 212,224+i*66,356,55))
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

func shape(rect: Rect2, cut := 8.0) -> PackedVector2Array:
	var x := rect.position.x
	var y := rect.position.y
	var w := rect.size.x
	var h := rect.size.y
	return PackedVector2Array([Vector2(x+cut,y),Vector2(x+w-cut,y),Vector2(x+w,y+cut),
		Vector2(x+w,y+h-cut),Vector2(x+w-cut,y+h),Vector2(x+cut,y+h),Vector2(x,y+h-cut),
		Vector2(x,y+cut),Vector2(x+cut,y)])

func panel(rect: Rect2, fill := INK, border := GOLD, cut := 9.0) -> void:
	var pts := shape(rect,cut)
	draw_colored_polygon(pts,fill)
	draw_polyline(pts,border,1.4,true)

func knot(pos: Vector2, size: float, col: Color) -> void:
	var dx := Vector2(size,0)
	var dy := Vector2(0,size)
	draw_colored_polygon([pos-dx,pos-dy,pos+dx,pos+dy],col)
	draw_colored_polygon([pos-dx*.5,pos-dy*.5,pos+dx*.5,pos+dy*.5],INK)

func line_art(x: float,y: float,w: float) -> void:
	draw_line(Vector2(x,y),Vector2(x+w,y),FAINT,1.5,true)
	knot(Vector2(x,y),5,GOLD)
	knot(Vector2(x+w,y),5,GOLD)

func stroke(rect: Rect2) -> void:
	var p := rect.position
	var w := rect.size.x
	var h := rect.size.y
	var pts := PackedVector2Array([p+Vector2(8,4),p+Vector2(w*.55,3),p+Vector2(w-8,0),
		p+Vector2(w-24,5),p+Vector2(w,7),p+Vector2(w-15,15),p+Vector2(w-4,16),
		p+Vector2(w-13,h*.7),p+Vector2(w-1,h*.8),p+Vector2(w-41,h-4),p+Vector2(w-21,h-2),
		p+Vector2(w*.4,h-2),p+Vector2(0,h),p+Vector2(8,h-9),p+Vector2(2,h*.63),p+Vector2(9,13)])
	draw_colored_polygon(pts,RED)
	for i in 4:
		draw_line(p+Vector2(w*.62+i*7,4+i*10),p+Vector2(w+3-i*3,1+i*11),RED,1.2,true)

func backdrop() -> void:
	if not app.battle:
		if art: draw_texture_rect(art,Rect2(0,0,1280,720),false)
		else: draw_rect(Rect2(0,0,1280,720),INK)
	else:
		draw_rect(Rect2(0,0,1280,720),Color("03101647") if app.state=="story" else Color("031016bd"))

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
	draw_rect(Rect2(0,627,1280,93),Color("0b1a20fa"))
	line_art(83,627,1114)
	txt("方向键选择    回车确认    鼠标点击",87,662,22,WHITE)
	var k = app.settings.keys
	txt("%s 连斩    %s 投镖与收镖    %s 流派技    %s 闪避    Esc 暂停"%[k.attack,k.dart,k.skill,k.dash],542,662,22,WHITE,false,650)
	txt("F11 切换全屏",87,696,18,GOLD)

func frame(title_text: String,w := 881.0,h := 565.0) -> void:
	var rect := Rect2(640-w*.5,360-h*.5,w,h)
	if not app.battle: draw_rect(Rect2(0,0,1280,720),Color("06121677"))
	panel(rect,Color("102128fa"),GOLD,18)
	draw_polyline(shape(rect.grow(-7),15),FAINT,1.5,true)
	var y := rect.position.y+49
	center_text(title_text,y,51,GOLD,true)
	for dir in [-1,1]:
		line_art(640 + dir*228 - 50,y,100)

func buttons(start := 0) -> void:
	for i in range(start,boxes.size()):
		var r: Rect2 = boxes[i]
		if i == app.focus: stroke(r)
		else: panel(r,JADE,FAINT)
		txt(app.entries[i],r.position.x,r.get_center().y,30,WHITE,true,r.size.x,true)

func _draw() -> void:
	if not app or app.state == "": return
	if app.state == "play":
		if app.mouse_aim:
			draw_arc(app.aiming,10,0,TAU,24,INK,4,true)
			draw_arc(app.aiming,10,0,TAU,24,WHITE,2,true)
			draw_circle(app.aiming,2,RED)
		return
	backdrop()
	match app.state:
		"title": title()
		"pause": pause_sheet()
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
	if app.state not in ["title","story"]:
		draw_rect(Rect2(0,650,1280,70),Color("0b1a20ef"))
		center_text("左右调节    回车确认    Esc 返回" if app.state == "settings" else "方向键选择    回车确认    Esc 返回",679,19,WHITE)
	if app.flash_time>0 or app.profile.error!="":
		draw_rect(Rect2(180,653,920,53),INK)
		center_text(app.flash if app.flash_time>0 else app.profile.error,679,21,GOLD)

func styles() -> void:
	frame("择定流派",1020)
	center_text("本局招式随流派而定，路上所得强化仅在本局生效。",174,20,MUTED)
	for i in 3:
		var r: Rect2 = boxes[i]
		var active: bool = i==app.focus
		var enabled: bool = app.entries[i] in app.profile.data.styles
		var x := r.position.x
		var col := GOLD if enabled else MUTED
		panel(r,JADE if active else INK,GOLD if active else FAINT)
		if active: draw_polyline(shape(r.grow(-5)),FAINT,1.5,true)
		if active: stroke(Rect2(x+46,248,212,73))
		txt(app.entries[i],x,283,62,WHITE if active else col,true,r.size.x,true)
		txt(NAMES[i],x,357,31,col,true,r.size.x,true)
		txt(SKILLS[i],x,401,20,WHITE,false,r.size.x,true)
		line_art(x+59,431,r.size.x-118)
		txt("回车启程" if enabled else lock_text(i),x+14,461,19,col,false,r.size.x-28,true)
	buttons(3)

func setting_row(i: int, label: String, value: String) -> void:
	var r: Rect2 = boxes[i]
	var y := r.get_center().y
	if app.focus == i: stroke(r)
	else: panel(r,JADE,FAINT)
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
		panel(Rect2(334,275,612,157),INK)
		center_text("请按下新键   ·   "+app.entries[app.focus],335,33,GOLD,true)
		center_text("Esc 取消",392,19,MUTED)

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
	if app.can_practice(): practice_bell()
	var r := Rect2(106,395,1068,251)
	panel(r,Color("0a1b21f5"),GOLD,14)
	stroke(Rect2(146,367,305,75))
	txt(app.story_title,146,404,40,WHITE,true,305,true)
	txt("%d  /  %d"%[app.page+1,app.lines.size()],1065,434,19,GOLD)
	var text: String = app.lines[app.page]
	var wrap := 32
	var rows := []
	while text.length()>wrap:
		var boundary := wrap
		if text[boundary] in "，。、？！；：”」": boundary -= 1
		rows.append(text.left(boundary))
		text = text.substr(boundary)
	rows.append(text)
	for i in rows.size():
		txt(rows[i],168,486+i*41,26,WHITE,false,937)
	if app.story_end=="play" and app.sim.room==1:
		var k = app.settings.keys
		var hint := "%s %s %s %s 移动    %s 连斩    %s 闪避    Esc 跳过"%[k.up,k.left,k.down,k.right,k.attack,k.dash]
		if app.page>0: hint = "%s 投镖，走位后再按 %s 收镖破甲    %s 饮药    Esc 跳过"%[k.dart,k.dart,k.potion]
		if app.can_practice(): hint = "投镖练习不会消耗招式。回车继续，Esc 跳过，稍候自动开战。"
		txt(hint,168,612,20,GOLD,false,626)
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
	var k = app.settings.keys
	var names := [k.up+" "+k.left+" "+k.down+" "+k.right,k.attack+" ／ 左键", k.dart+" ／ 右键",k.skill,k.dash,k.potion,k.interact]
	var desc := ["移动。用鼠标指向目标，键盘攻击自动瞄准。","按住连斩，第三击威力更强。","投镖钉住落点，走位后再次按键，沿线收镖破甲。","施展所选流派的招式。","向移动方向闪避，穿过敌人的进攻。","饮药恢复体力。","靠近路口，确认所选路径。"]
	for i in names.size():
		txt(names[i],212,205+i*46,20,GOLD,false,173,true)
		txt(desc[i],416,205+i*46,22,WHITE,false,631)
	buttons()

# The bell and cord are part of the narrator's overlay. No simulation state is changed.
func practice_bell() -> void:
	var stage: int = app.lesson
	var since: float = app.elapsed-app.lesson_start
	var recall: float = app.elapsed-app.lesson_return if stage==2 else -1
	var swing := sin(recall*19.0)*exp(-2*recall) if recall>=0 else 0.0
	var short_fx: bool = app.settings.low_fx
	if short_fx: swing = 0
	var hand := Vector2(267,353)
	var hook := Vector2(910,83)
	var pivot := hook+Vector2(0,84).rotated(swing*0.17)
	var anchor := pivot+Vector2(0,34).rotated(swing*0.48)
	# Braided suspension and a cut-paper brass shell
	draw_line(hook-Vector2(0,83),pivot,INK,10,true)
	draw_line(hook-Vector2(0,83),pivot,RED,6,true)
	draw_set_transform(pivot,swing*.48)
	draw_arc(Vector2.ZERO,12,0,TAU,30,INK,11,true)
	draw_arc(Vector2.ZERO,12,0,TAU,30,GOLD,6,true)
	draw_circle(Vector2(0,64),10,INK)
	draw_circle(Vector2(0,64),7,GOLD)
	var bell := PackedVector2Array([Vector2(-41,60),Vector2(-31,45),Vector2(-25,19),
		Vector2(-15,9),Vector2(15,9),Vector2(25,19),Vector2(31,45),Vector2(41,60),Vector2(-41,60)])
	draw_colored_polygon(bell,Color("ce873c"))
	draw_polyline(bell,INK,6,true)
	draw_colored_polygon([Vector2(-27,45),Vector2(-21,20),Vector2(-13,13),Vector2(1,13),
		Vector2(-3,45)],GOLD)
	draw_line(Vector2(-29,47),Vector2(29,47),INK,4,true)
	draw_line(Vector2(-32,54),Vector2(32,54),GOLD,5,true)
	knot(Vector2(0,31),10,INK)
	draw_set_transform(Vector2.ZERO)
	if recall>=0 and not short_fx:
		for side in [-1,1]:
			for j in 3:
				var radius := 50.0+fposmod(recall*104+j*21,63)
				var angle := PI if side<0 else 0.0
				draw_arc(anchor,radius,angle-.4,angle+.4,16,Color(WHITE,clampf(1.2-recall,0,1)),4,true)
	if stage>0:
		var t := clampf(since/.32,0,1)
		if recall>=0: t = clampf(1-recall/.29,0,1)
		if short_fx: t = 0.0 if recall>=0 else 1.0
		var tip := hand.lerp(anchor,t)
		if t>0.01:
			var cord := PackedVector2Array()
			for i in 24:
				var f := i/23.0
				cord.append(hand.lerp(tip,f)+Vector2(0,sin(f*PI)*16*(1-t)))
			draw_polyline(cord,INK,9,true)
			draw_polyline(cord,RED,6,true)
			draw_polyline(cord,Color("ff915a"),1.5,true)
			draw_set_transform(tip,hand.angle_to_point(anchor))
			draw_colored_polygon([Vector2(-26,-9),Vector2(18,0),Vector2(-26,9),Vector2(-19,0)],INK)
			draw_colored_polygon([Vector2(-20,-5),Vector2(12,0),Vector2(-20,5)],WHITE)
			draw_set_transform(Vector2.ZERO)
	var action := app.settings.keys.dart as String
	var message: String = ["按 %s 或右键投镖，牵住断铃"%action,"再按 %s 或右键收镖，拉响断铃"%action,"铃响了，循着红绳去找风。"][stage]
	panel(Rect2(350,105,482,63),Color("102128f5"),GOLD)
	txt(message,365,136,24,WHITE,false,452,true)

func pause_sheet() -> void:
	var s = app.sim
	var buffs: Array = s.upgrades
	frame("暂歇",512 if buffs.is_empty() else 1000,523)
	center_text("%s   ·   第 %d 间   %s"%[s.player.style,s.room,s.title],193,20,MUTED)
	buttons()
	if buffs.is_empty(): return
	draw_line(Vector2(609,240),Vector2(609,530),FAINT,1.5)
	txt("本局强化",648,240,30,GOLD,true)
	line_art(785,240,293)
	for i in buffs.size():
		var y := 291+46*i
		txt(buffs[i],648,y,21,GOLD)
		txt(s.Relics.TEXT[buffs[i]],748,y,20,WHITE,false,338)
