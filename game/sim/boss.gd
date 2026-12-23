extends RefCounted

# Telegraph geometry is fixed here. The view and collision code consume the
# very same points. Phase changes cancel a pending move before another wind-up.
static func think(run,e:Dictionary,dist:float) -> void:
	if e.cd > 0:
		if e.kind=="twins":
			var flank:Vector2 = run._inside(run.player.pos+Vector2(151,65)*(1 if e.id%2 else -1))
			if e.pos.distance_to(flank)>18:
				run._walk(e,e.pos.direction_to(flank))
			return
		if dist > 125:
			run._walk(e,e.face)
		return
	match e.kind:
		"camel":
			if e.phase==2 and e.sequence%3==0:
				e.spread = PI*0.29
				run._prepare(e,"铁雨","fan",e.pos+e.face*616,616,43)
			elif dist>220 or e.sequence%2==0:
				var target:Vector2 = run._inside(e.pos+e.face*minf(dist+130,540))
				run._prepare(e,"撞关","line",target,64,48 if e.phase==1 else 34)
			else:
				run._prepare(e,"裂地","circle",e.pos,181,47 if e.phase==1 else 35)
		"twins":
			if e.phase==2 and e.sequence%3==0:
				run._prepare(e,"乱剪","circle",run.player.pos,145,39)
			elif dist>149 or (e.sequence+e.id)%2==0:
				var end:Vector2 = run._inside(e.pos+e.face*minf(744,dist+147))
				run._prepare(e,"穿梭","line",end,50,46 if e.phase==1 else 35)
			else:
				run._prepare(e,"裁丝","circle",e.pos+e.face*81,111,39)
		"bird":
			if e.sequence%4==0:
				e.spread = PI*0.35
				run._prepare(e,"千羽","fan",e.pos+e.face*800,800,44 if e.phase==1 else 35)
			elif e.sequence%4==1:
				run._prepare(e,"吞风","circle",e.pos,273,60)
			else:
				run._prepare(e,"俯冲","line",run._inside(e.pos+e.face*(dist+102)),69,46 if e.phase==1 else 35)

static func phase(run,e:Dictionary) -> void:
	if e.phase == 2 or e.hp<=0 or e.hp*2 > e.max_hp:
		return
	for ally in run.enemies:
		if ally.boss and ally.phase==1 and ally.hp>0:
			_shift(ally)
	for trap in run.mechanisms:
		if trap.kind in ["saw","wind"]:
			trap.vel *= -1.35
	run._event("phase",e.pos)
	run._fx("break",e.pos,e.pos,102,21)

static func _shift(e:Dictionary) -> void:
	e.phase = 2
	e.armor = e.max_armor
	e.windup = 0
	e.cd = 18+(17 if e.kind=="twins" and e.id%2 else 0)
	e.recover = 0
	e.stun = 0
	e.sequence = 0
	e.speed *= 1.22

static func release(run,e:Dictionary) -> void:
	var label:String = e.name+"·"+str(e.phase)+"·"+e.move
	var moves:Dictionary = run.stats.boss_moves
	moves[label] = moves.get(label,0)+1
	e.recover = 31 if e.phase==1 else 17
	e.cd = 50 if e.phase==1 else 31
	if e.shape=="fan":
		run._fan(e,9 if e.kind=="bird" and e.phase==2 else 5)
	else:
		run._impact(e)
		if e.phase==2 and e.move=="撞关":
			# A second stomp has its own warning and remains interruptible.
			run._prepare(e,"追踏","circle",e.pos,168,33)
		elif e.phase==2 and e.move=="穿梭":
			run._prepare(e,"合剪","circle",e.pos,138,33)
		elif e.phase==2 and e.move=="俯冲":
			run._prepare(e,"回卷","circle",e.pos,210,36)
