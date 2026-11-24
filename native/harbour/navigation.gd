extends RefCounted
## A small displacement-hull simulation in chart coordinates. X is east, Y is
## south; heading zero points north. The GLB and collision banks share one chart.
const NAMES:=["头班接驳","玻璃海面","末班回航"]
const ENGLISH:=["FIRST SERVICE","GLASS WATER","LAST CROSSING"]
const STOPS:=[[1,2],[2,3,0],[1,3,2,0]]
const CONDITIONS:=["清晨  ·  平潮","午后  ·  涨潮","入夜  ·  横流"]
const POWER:=[-.84,0.,.82,1.55,2.28]
const TELEGRAPH:=["倒车","空挡","微速","半速","全速"]
var banks:Array[Rect2]=[]
var rocks:Array[Vector3]=[]
var berths:Array=[]
var route:=0
var leg:=0
var pos:=Vector2.ZERO
var velocity:=Vector2.ZERO
var heading:=0.
var yaw_rate:=0.
var rudder:=0.
var throttle:=0
var time:=0.
var bumps:=0
var closest:=99.
var fender:=0.
var docking:=0.
var land_start:=Vector2.ZERO
var turn_start:=0.
var dock_sign:=0.
var finish:=false
var delivered:=0
var message:=""
var message_until:=0.
var last_event:=""
var traffic_pos:=Vector2.ZERO
var traffic_angle:=0.
var last_checkpoint:=0.
var dock_accuracy:=0.
var accuracy_total:=0.

func setup() -> void:
	var chart:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://harbour/chart.json"))
	for r in chart.banks:banks.append(Rect2(r[0],r[1],r[2],r[3]))
	for r in chart.rocks:rocks.append(Vector3(r[0],r[1],r[2]))
	berths=chart.berths

func berth(id:int) -> Vector2:
	var p:Array=berths[id].at
	return Vector2(p[0],p[1])

func destination() -> int:return STOPS[route][mini(leg,STOPS[route].size()-1)]

func direction() -> Vector2:return Vector2(sin(heading),-cos(heading))

func reset(index:int) -> void:
	route=clampi(index,0,2)
	leg=0
	pos=berth(0)+Vector2(0,-.19)
	velocity=Vector2.ZERO
	heading=-PI*.5
	yaw_rate=0.
	rudder=0.
	throttle=0
	time=0.
	bumps=0
	fender=0.
	docking=0.
	finish=false
	delivered=0
	accuracy_total=0.
	dock_accuracy=0.
	closest=pos.distance_to(berth(destination()))
	last_event=""
	tell("先开微速，再用舵离开船厂。",5.)

func tell(value:String,span:=3.) -> void:
	message=value
	message_until=time+span

func current(at:Vector2) -> Vector2:
	var level:float=[.045,.135,.216][route]
	return Vector2(sin(at.y*.22+time*.063+.9),.55*cos(at.x*.31-time*.041-.4))*level

func adjust(n:int) -> void:
	if docking>0 or finish:return
	throttle=clampi(throttle+n,-1,3)
	last_event="detent"

func align_error() -> float:
	var quay:=deg_to_rad(float(berths[destination()].heading))
	return minf(absf(angle_difference(heading,quay)),absf(angle_difference(heading,quay+PI)))

func dock() -> void:
	if finish or docking>0:return
	var target:=berth(destination())
	if pos.distance_to(target)>2.08:
		throttle=0
		tell("已回空挡。把船带到闪烁的靠泊圈内。")
		return
	if velocity.length()>1.04:
		throttle=0
		tell("余速较高，收油后再靠泊。")
		return
	if align_error()>deg_to_rad(55.):
		tell("沿码头边缘把船身摆正，然后按空格系缆。")
		return
	var angle:=deg_to_rad(float(berths[destination()].heading))
	dock_sign=angle if absf(angle_difference(heading,angle))<=PI*.5 else angle+PI
	land_start=pos
	turn_start=heading
	docking=.001
	dock_accuracy=clampf(1.-.19*pos.distance_to(target)-.25*velocity.length()-.20*align_error(),.08,1.)
	throttle=0
	last_event="rope"
	tell("缆绳已接住，正在交接邮袋。",2.1)

func snapshot() -> Dictionary:
	return {"route":route,"leg":leg,"pos":pos,"velocity":velocity,"heading":heading,"yaw_rate":yaw_rate,"throttle":throttle,
		"time":time,"bumps":bumps,"accuracy":accuracy_total,"delivered":delivered}

func restore(value:Dictionary) -> bool:
	if not value.has_all(["route","leg","pos","velocity","heading","time"]) or not value.pos is Vector2 or not value.velocity is Vector2:return false
	reset(int(value.route))
	if int(value.leg)<0 or int(value.leg)>=STOPS[route].size() or not value.pos.is_finite() or absf(value.pos.x)>19. or absf(value.pos.y)>13.:return false
	leg=int(value.leg)
	delivered=clampi(int(value.get("delivered",leg)),0,STOPS[route].size())
	pos=value.pos
	velocity=value.velocity.limit_length(3.4)
	heading=wrapf(float(value.heading),-PI,PI)
	yaw_rate=clampf(float(value.get("yaw_rate",0)), -1.5,1.5)
	throttle=clampi(int(value.get("throttle",0)),-1,3)
	time=maxf(0.,float(value.time))
	bumps=maxi(0,int(value.get("bumps",0)))
	accuracy_total=clampf(float(value.get("accuracy",0)),0,4.)
	tell("接续上一次的航次。")
	return true

func grade() -> int:
	var target:float=[62.,79.,115.][route]
	var accuracy:float=accuracy_total/maxi(1,delivered)
	return 3 if bumps==0 and accuracy>.46 and time<target else (2 if bumps<=3 and accuracy>.22 else 1)

func traffic() -> void:
	var t:=time*.205+route*1.22
	traffic_pos=Vector2(6.18+2.56*cos(t),3.76+1.71*sin(t))
	traffic_angle=atan2(-2.56*sin(t),-1.71*cos(t))

func collide_at(point:Vector2,radius:float,center:Vector2,distance:float) -> void:
	var away:=point-center
	var gap:=radius-distance
	if gap<=0:return
	if away.length_squared()<.000001:away=Vector2.UP
	var normal:=away.normalized()
	pos+=normal*(gap+.0008)
	var approach:=velocity.dot(normal)
	if approach<0.:
		if -approach>.59 and fender<=0:
			bumps+=1
			fender=1.2
			last_event="bump"
		velocity-=normal*approach*1.18
		velocity*=.82

func collisions() -> void:
	for sign_ in [-1.,0.,1.]:
		var point:Vector2=pos+direction()*float(sign_)*.70
		for rect in banks:
			var closest_pt:=point.clamp(rect.position,rect.end)
			if rect.has_point(point):
				var sides:=[point.x-rect.position.x,rect.end.x-point.x,point.y-rect.position.y,rect.end.y-point.y]
				var normals:=[Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]
				var side:=int(sides.find(sides.min()))
				pos+=normals[side]*(float(sides[side])+.35)
				velocity*=.42
				point=pos+direction()*float(sign_)*.70
			else:collide_at(point,.355,closest_pt,point.distance_to(closest_pt))
		for rock in rocks:
			var center:=Vector2(rock.x,rock.y)
			collide_at(point,rock.z+.33,center,point.distance_to(center))
		if route>0:collide_at(point,.76,traffic_pos,point.distance_to(traffic_pos))

func step(dt:float,wheel:float,brake:bool) -> void:
	if finish:return
	time+=dt
	fender=maxf(0.,fender-dt)
	traffic()
	if docking>0:
		docking+=dt
		var factor:=smoothstep(0.,1.,minf(1.,docking/.92))
		pos=land_start.lerp(berth(destination()),factor)
		heading=lerp_angle(turn_start,dock_sign,factor)
		velocity=Vector2.ZERO
		yaw_rate=0
		rudder=0
		if docking>=1.62:
			accuracy_total+=dock_accuracy
			delivered+=1
			leg+=1
			docking=0.
			finish=leg>=STOPS[route].size()
			last_event="finish" if finish else "delivery"
			if not finish:tell("已交接。下一站，"+str(berths[destination()].name)+"。",4.2)
		return
	rudder=move_toward(rudder,clampf(wheel,-1,1),dt*(3.7 if wheel==0 else 2.8))
	var steer:=direction()
	var starboard:=Vector2(-steer.y,steer.x)
	var flow:=current(pos)
	var speed:float=(velocity-flow).dot(steer)
	var lateral:float=(velocity-flow).dot(starboard)
	var desired:float=POWER[throttle+1]
	var helm:=rudder*(.22+.78*clampf(absf(speed)/1.15,0,1))*( -1. if speed<-.18 else 1.)
	yaw_rate=lerpf(yaw_rate,helm*1.05,1.-exp(-dt*2.1))
	heading=wrapf(heading+yaw_rate*dt,-PI,PI)
	var accel:=clampf((desired-speed)*.89,-1.52,1.38)
	velocity+=(steer*accel-starboard*lateral*2.65)*dt
	if brake:
		throttle=0
		velocity=velocity.lerp(flow,1.-exp(-dt*1.9))
	pos+=velocity*dt
	collisions()
	closest=pos.distance_to(berth(destination()))
