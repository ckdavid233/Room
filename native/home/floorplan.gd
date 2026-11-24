extends RefCounted
## Permitted walkable footprint including the reveals between rooms.
const BED := Rect2(-3.20,-2.80,6.40,5.60)
const WING := Rect2(3.32,-5.55,6.20,8.70)
const BATH := Rect2(.48,-5.55,2.72,2.63)
const LOGGIA:=Rect2(3.56,3.22,5.38,1.57)
const PATIO_DOOR:=Rect2(5.61,2.98,1.40,.51)
const BED_DOOR := Rect2(3.0,-1.71,.55,1.13)
const BATH_DOOR := Rect2(3.0,-4.20,.55,.96)

static func contains(p:Vector3,margin:=0.) -> bool:
	var q:=Vector2(p.x,p.z)
	for floor_:Rect2 in [BED,WING,BATH,LOGGIA]:
		if floor_.grow(-margin).has_point(q):return true
	if PATIO_DOOR.grow(-margin*.5).has_point(q):return true
	for door:Rect2 in [BED_DOOR,BATH_DOOR]:
		if Rect2(door.position+Vector2(-margin,margin),door.size+Vector2(2.*margin,-2.*margin)).has_point(q):return true
	return false

static func rug(p:Vector3) -> bool:
	return Rect2(-2.29,-1.,3.34,2.03).has_point(Vector2(p.x,p.z)) or Rect2(5.18,-.25,2.99,2.97).has_point(Vector2(p.x,p.z))
