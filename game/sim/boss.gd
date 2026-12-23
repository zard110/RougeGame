extends RefCounted

# Telegraph geometry is fixed here. The view and collision code consume the
# very same points. Phase changes cancel a pending move before another wind-up.
static func think(run,e:Dictionary,dist:float) -> void:
	if e.cd > 0:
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

static func phase(run,e:Dictionary) -> void:
	if e.phase == 2 or e.hp<=0 or e.hp*2 > e.max_hp:
		return
	e.phase = 2
	e.armor = e.max_armor
	e.windup = 0
	e.cd = 18
	e.recover = 0
	e.stun = 0
	e.sequence = 0
	e.speed *= 1.22
	run._event("phase",e.pos)
	run._fx("break",e.pos,e.pos,102,21)

static func release(run,e:Dictionary) -> void:
	var label:String = e.name+"·"+str(e.phase)+"·"+e.move
	var moves:Dictionary = run.stats.boss_moves
	moves[label] = moves.get(label,0)+1
	e.recover = 31 if e.phase==1 else 17
	e.cd = 50 if e.phase==1 else 31
	if e.shape=="fan":
		run._fan(e,5)
	else:
		run._impact(e)
		if e.phase==2 and e.move=="撞关":
			# A second stomp has its own warning and remains interruptible.
			run._prepare(e,"追踏","circle",e.pos,168,33)
