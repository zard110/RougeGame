extends RefCounted

# Room data can place multiple anchors, moving saws or gusts. Only plain
# dictionaries enter the simulation so a checkpoint preserves every phase.
static func build(slots:Array) -> Array:
	var result := []
	for slot in slots:
		var kind:String = slot[0]
		var center := Vector2(slot[1],slot[2])
		var vel := Vector2.ZERO
		if slot.size()>4:
			vel = Vector2(slot[3],slot[4])
		var radius:int = {"lock":36,"saw":30,"wind":200}[kind]
		result.append({"kind":kind,"pos":center,"vel":vel,"radius":radius,"active":true})
	return result

static func step(run) -> void:
	for trap in run.mechanisms:
		if not trap.active:
			continue
		var p:Dictionary = run.player
		var d:float = trap.pos.distance_to(p.pos)
		match trap.kind:
			"saw":
				var next:Vector2 = trap.pos+trap.vel
				var edge:Rect2 = run.bounds.grow(-trap.radius)
				if next.x < edge.position.x or next.x > edge.end.x:
					trap.vel.x = -trap.vel.x
				if next.y < edge.position.y or next.y > edge.end.y:
					trap.vel.y = -trap.vel.y
				trap.pos = (trap.pos+trap.vel).clamp(edge.position,edge.end)
				if p.pos.distance_to(trap.pos)<=trap.radius+p.radius:
					run._hurt(10)
			"wind":
				if run.room_tick%240==0:
					trap.vel = -trap.vel
				if d<trap.radius and p.dash==0:
					p.pos = run._inside(p.pos+trap.vel)

static func recall(run,radius:int) -> void:
	for trap in run.mechanisms:
		if trap.kind!="lock" or not trap.active:
			continue
		if run._line_dist(trap.pos,run.player.pos,run.dart.pos)>trap.radius+radius:
			continue
		trap.active = false
		run.stats.locks += 1
		run._fx("break",trap.pos,trap.pos,145,20)
		for linked in run.mechanisms:
			if linked.kind=="saw":
				linked.active = false
		for e in run.enemies:
			if trap.pos.distance_to(e.pos)<=300:
				run._strike(e,64,3)
