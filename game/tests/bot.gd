extends RefCounted

# Pure observation -> input. No changes to the simulation or its RNG.
func _keys(dir:Vector2) -> Vector2:
	if dir.is_zero_approx():
		return Vector2.ZERO
	var snap := snappedf(dir.angle(),PI/4.0)
	return Vector2.from_angle(snap).round().normalized()

func input(sim,route:String="000000",driver:String="full") -> Dictionary:
	var p:Dictionary = sim.player
	if sim.mode == "choice":
		if sim.gates.is_empty():
			return {}
		var idx := 0
		if sim.gates.size() == 2 and sim.route.length()<route.length():
			idx = 1 if route[sim.route.length()] == "1" else 0
		var target:Vector2 = sim.gates[idx].pos
		return {"move":_keys(p.pos.direction_to(target)),"interact":p.pos.distance_to(target)<65 and sim.tick%2==0}
	if sim.mode != "combat":
		return {}
	var nearest := {}
	var dist := INF
	var danger := false
	for e in sim.enemies:
		var d:float = p.pos.distance_to(e.pos)
		if d < dist:
			nearest = e
			dist = d
		if e.windup > 0 and e.windup <= 9 and e.kind != "bow":
			var hit_dist:float = e.target.distance_to(p.pos)
			if e.shape == "line":
				hit_dist = p.pos.distance_to(Geometry2D.get_closest_point_to_segment(p.pos,e.pos,e.target))
			if hit_dist < e.reach+p.radius+25:
				danger = true
	for shot in sim.shots:
		if (shot.pos+shot.vel*3).distance_to(p.pos) < shot.radius+p.radius+23:
			danger = true
	var act := {"potion":p.hp<=p.max_hp-40 and p.flask_cd==0 and p.flasks>0 and sim.tick%2==0}
	if nearest.is_empty():
		return act
	var dir:Vector2 = p.pos.direction_to(nearest.pos)
	act.move = _keys(dir) if dist > 80 else Vector2.ZERO
	act.aim = Vector2.ZERO
	act.attack = dist < 115
	if driver != "basic" and danger and p.iframes<=3 and p.dash_cd==0:
		act.dash = true
		act.move = _keys(dir)
	if driver == "full" and sim.tick%2==0:
		act.skill = p.skill_cd==0 and dist < (145 if p.style=="回旋" else 215)
		act.dart = p.dart_cd==0 and (not sim.dart.is_empty() or dist<342)
	return act
