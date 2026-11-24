extends RefCounted
## Keys use room time in minutes. The courtyard photographs share their
## orientation so individual buildings stay registered through twilight.
const MINUTES:=[0.,300.,432.,730.,946.,1104.,1192.,1268.,1440.]
const LOOK:=Vector3(.25,.94,-2.35)
const SUNPOS:=[Vector3(-6,4.5,1.),Vector3(-5.5,2.01,-2.80),Vector3(-5.3,3.2,-2.2),Vector3(-4.8,5.6,.72),Vector3(-5.8,2.76,2.85),Vector3(-6.2,2.22,2.97),Vector3(-6.5,1.52,3.8),Vector3(-6,4.5,1.),Vector3(-6,4.5,1.)]
const SUN:=[.05,.042,1.5,2.45,2.25,1.72,.068,.05,.05]
const SOL:=[Color("#a5bfff"),Color("#c5a6a6"),Color("#ffe5be"),Color("#f9edda"),Color("#ffdbb0"),Color("#ffae79"),Color("#c6a5af"),Color("#a5bfff"),Color("#a5bfff")]
const SKY:=[.27,.20,.83,1.0,.96,.59,.31,.27,.27]
const NIGHT:=[1.,.99,0.,0.,0.,.04,.92,1.,1.]
const AMBIENT:=[.20,.19,.63,.72,.67,.40,.26,.20,.20]
const COLOR:=[Color("#8297bc"),Color("#aa96a1"),Color("#e7ecff"),Color("#edf1f4"),Color("#f2ece0"),Color("#e5d0d4"),Color("#aaa1bb"),Color("#8297bc"),Color("#8297bc")]
const EXP:=[1.2,1.2,1.04,1.03,1.06,1.12,1.18,1.2,1.2]
const FILL:=[.16,.18,1.85,2.22,2.45,1.12,.28,.16,.16]
const BOUNCE:=[.065,.072,.41,.49,.47,.22,.085,.065,.065]
const PORTAL:=[Color("#94adf4"),Color("#aaacc9"),Color("#e5eeff"),Color("#edf4ff"),Color("#f7f0df"),Color("#f3c9ab"),Color("#b0a7c5"),Color("#94adf4"),Color("#94adf4")]
const WALL:=[Color("#939ab5"),Color("#a59cb1"),Color("#e9dfcb"),Color("#ece5d6"),Color("#f3e2c6"),Color("#e6beb1"),Color("#ad9caf"),Color("#939ab5"),Color("#939ab5")]
var room
var k:=4
var f:=0.
var sky:ShaderMaterial
var sky_mix:=-1.
var weather:=-1
var rainy_day:Texture2D
var rainy_night:Texture2D

func setup(game) -> void:
	room=game
	sky=ShaderMaterial.new()
	sky.shader=preload("res://clock/courtyard.gdshader")
	room.env.sky.process_mode=Sky.PROCESS_MODE_INCREMENTAL
	room.env.sky.sky_material=sky

func sample(minute:float) -> void:
	k=0
	while k<MINUTES.size()-2 and minute>MINUTES[k+1]:k+=1
	f=smoothstep(MINUTES[k],MINUTES[k+1],minute)
	room.sun.position=SUNPOS[k].lerp(SUNPOS[k+1],f)
	room.sun.look_at(LOOK)
	room.sun.light_color=shade(SOL)
	room.sun.light_energy=value(SUN)
	room.env.background_energy_multiplier=value(SKY)
	room.env.ambient_light_color=shade(COLOR)
	room.env.ambient_light_energy=value(AMBIENT)
	room.env.tonemap_exposure=value(EXP)
	room.air.apply_weather_light()
	room.canopy.daylight=room.sun.light_energy
	room.sun.light_energy*=room.canopy.shade
	if weather!=int(room.s.weather):
		weather=room.s.weather
		if weather and not rainy_day:
			rainy_day=room.air.panorama(1)
			rainy_night=room.air.panorama(3)
		sky.set_shader_parameter("day_view",rainy_day if weather else room.day_sky)
		sky.set_shader_parameter("night_view",rainy_night if weather else room.night_sky)
	var night:=value(NIGHT)
	if absf(sky_mix-night)>.002 or (night in [0.,1.] and night!=sky_mix):
		sky_mix=night
		sky.set_shader_parameter("twilight",night)
	fills()

func value(series:Array) -> float:return lerpf(series[k],series[k+1],f)
func shade(series:Array) -> Color:return series[k].lerp(series[k+1],f)

func fills() -> void:
	var amount:float=room.shade.openness()*lerpf(1.,.26,room.drapes.absorption())
	room.sky_fill.light_color=shade(PORTAL)
	room.wall_fill.light_color=shade(WALL)
	room.sky_fill.light_energy=value(FILL)*amount
	room.wall_fill.light_energy=value(BOUNCE)*lerpf(.76,1.,amount)
	room.air.apply_fills()
