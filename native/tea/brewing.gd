extends RefCounted
## Small mass and heat model. Volumes are ml, temperatures are Celsius. Time
## is compressed at the kettle and the infuser so the ritual fits a session.
const LEAVES:=["茉莉绿茶","焙火乌龙","金桂红茶"]
const ENGLISH:=["JASMINE GREEN","ROASTED OOLONG","OSMANTHUS BLACK"]
const T:= [80.,94.,89.]
const SOAK:=[9.,16.,12.]
const LIGHT:=["嫩叶清甜，花气在最后浮出来。","炭火香温和，余味像烤过的栗子。","桂花在杯口，茶汤圆润，稍后才回甜。"]
const WEAK:=["茉莉香清楚，茶底还很轻。","焙火香先到了，汤色仍浅。","桂花甜香先浮起，茶底很淡。"]
const STRONG:=["花香转浓，末尾有一点涩。","火香很深，口感厚而微苦。","桂花和熟果味都浓，收尾略干。"]
static func defaults() -> Dictionary:
	return {"leaf":0,"water":300.,"temp":22.,"heating":false,"brew":0.,"brew_temp":22.,"initial_temp":22.,"extraction":0.,"time":0.,"strained":false,
		"cup":0.,"cup_temp":22.,"cup_leaf":0,"cup_strength":0.,"cup_batch":-1,"id":0,"logged":-1,"tastings":[]}
static func restore(raw:Dictionary) -> Dictionary:
	var d:=defaults()
	for k in d:
		if raw.has(k) and typeof(raw[k])==typeof(d[k]):d[k]=raw[k].duplicate(true) if raw[k] is Array else raw[k]
	d.leaf=clampi(d.leaf,0,2)
	d.cup_leaf=clampi(d.cup_leaf,0,2)
	for key in ["temp","cup_temp","brew_temp","initial_temp"]:d[key]=clampf(d[key] if is_finite(d[key]) else 22.,15.,100.)
	for key in ["water","brew","cup","time","cup_strength","extraction"]:d[key]=maxf(d[key] if is_finite(d[key]) else 0.,0.)
	d.water=minf(d.water,320.)
	d.brew=minf(d.brew,164.)
	d.cup=minf(d.cup,100.)
	var log:Array=[]
	for row in d.tastings:
		if row is Dictionary and row.has_all(["leaf","strength","day","temperature","seconds"]) and int(row.leaf) in [0,1,2]:
			log.append(row)
	d.tastings=log.slice(maxi(0,log.size()-36))
	return d
static func soak(d:Dictionary,dt:float) -> void:
	if d.heating:
		d.temp=minf(100.,d.temp+dt*lerpf(5.8,3.1,clampf(d.water/320.,0,1)))
		if d.temp>=99.9 or d.water<2.:d.heating=false
	else:d.temp=22.+(d.temp-22.)*exp(-dt*.0026)
	d.cup_temp=22.+(d.cup_temp-22.)*exp(-dt*.012)
	if d.brew>1.0:
		d.brew_temp=22.+(d.brew_temp-22.)*exp(-dt*.0065)
		if not d.strained:
			d.time+=dt
			var rate:=clampf(pow(1.75,(float(d.brew_temp)-T[d.leaf])/24.),.22,2.3)
			d.extraction=minf(3.6,d.extraction+rate*dt/SOAK[d.leaf])
static func add_water(d:Dictionary,amount:float) -> float:
	if d.strained:return 0.
	var old:float=d.brew
	var take:=clampf(amount,0.,164.-old)
	if take<=0.:return 0.
	if old<=.01:
		d.id+=1
		d.time=0.
		d.extraction=0.
		d.initial_temp=d.temp
	d.brew_temp=(old*d.brew_temp+take*d.temp)/(old+take)
	d.brew=old+take
	return take
static func note(leaf:int,strength:float) -> String:
	return WEAK[leaf] if strength<.72 else (STRONG[leaf] if strength>1.53 else LIGHT[leaf])
static func strength_name(strength:float) -> String:
	return "清淡" if strength<.72 else ("浓酽" if strength>1.53 else "适口")
static func color(leaf:int,strength:float) -> Color:
	var low:Color=[Color("#a6a34f"),Color("#ac772d"),Color("#b97734")][leaf]
	var high:Color=[Color("#6b7236"),Color("#643c1c"),Color("#6f3220")][leaf]
	return low.lerp(high,clampf((strength-.13)/1.7,0,1))
