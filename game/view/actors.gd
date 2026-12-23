extends RefCounted

var c:Node2D
var hand := Vector2.ZERO
var painted := preload("res://view/painted_cast.gd").new()

func prepare(state) -> void:
	painted.prepare(state)

func boots(unit:Dictionary) -> Array[Vector2]:
	var id:int = unit.get("id",0)
	if painted.poses.has(id):
		return painted.poses[id].boots
	return []

func shadow(unit:Dictionary,q:Vector2,ray:Vector2,color:Color) -> bool:
	return painted.shadow(c,unit,q,ray,color)

func actor(unit:Dictionary,origin:Vector2,_clock:float,low:bool,action:float,_armed:bool,ghost := 1.0,edge := false) -> void:
	painted.draw(c,unit,origin,low,ghost,edge,action)
	hand = painted.hand
