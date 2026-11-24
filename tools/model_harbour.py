"""An editable miniature island harbour and two original passenger vessels.
The data chart shared with the ferry simulation supplies all solid banks."""
import bpy,json,sys
from math import sin,cos,pi
from mathutils import Vector
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from blender_parts import material,box,cylinder,path,rod,mesh,group
root=Path(__file__).resolve().parents[1]
art=root/"artwork/harbour";art.mkdir(parents=True,exist_ok=True)
out=root/"native/harbour"; chart=json.loads((out/"chart.json").read_text(encoding="utf8"))
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
P={}
def m(n,rgb,rough=.67,metal=0):
    P[n]=material(n,rgb,rough,metal);return P[n]
sand=m("Limestone",(.45,.42,.33)); grey=m("Waterworn concrete",(.30,.37,.36))
iron=m("Sea iron",(.11,.19,.195),.45,.36); coal=m("Tar",(0.026,.044,.047),.81)
wood=m("Timber deck",(.32,.205,.112)); edge=m("Weathered rope",(.54,.44,.28))
brick=m("Ferry red",(.49,.168,.105)); deep=m("Harbour green",(.077,.211,.192),.42,.27)
cream=m("Warm ivory",(.77,.73,.54),.48); jade=m("Seafoam",(.30,.47,.38)); roof=m("Slate roof",(.131,.206,.206))
ochre=m("Signal ochre",(.78,.46,.14),.46); pane=m("Harbour glass",(.20,.36,.36),.26,.34)
lit=m("WindowLight",(.83,.60,.26),.36); beacon=m("BeaconLight",(.83,.27,.12),.28)
for mat,col in [(lit,(1.,.58,.21)),(beacon,(1.,.22,.056))]:
    bs=mat.node_tree.nodes.get("Principled BSDF");bs.inputs["Emission Color"].default_value=(*col,1);bs.inputs["Emission Strength"].default_value=.8
def pt(x,z,h):return(x,-z,h)
def block(name,x,z,y,w,d,h,mat,b=.025):
    return box(name,pt(x,z,y),(w,d,h),mat,b)
def post(name,x,z,y,r,h,mat):return cylinder(name,pt(x,z,y),r,h,mat,be=min(.012,r*.15),verts=18)
def line(name,a,b,r,mat):return rod(name,pt(*a),pt(*b),r,mat)
def rope(name,a,r,mat):return path(name,[pt(*v) for v in a],r,mat)
# Cut-stone banks line up with the playable shoreline, including each narrow pier.
for i,(x,z,w,d) in enumerate(chart["banks"]):
    cx=x+w*.5;cz=z+d*.5
    concrete=i<4 or i in [6,10]
    block("Quay wall",cx,cz,-.39,w,d,1.42,grey if concrete else wood,.045)
    block("Coping",cx,cz,.34,w+.03,d+.03,.12,sand if concrete else edge,.026)
    if i>=4:
        if w>=d:
            N=max(1,int(w/.34))
            for j in range(N):block("Board seam",x+(j+.5)*w/N,cz,.405,.012,d*.98,.008,wood,.001)
        else:
            N=max(1,int(d/.33))
            for j in range(N):block("Board seam",cx,z+(j+.5)*d/N,.405,w*.98,.012,.008,wood,.001)
        for ax in [-1,1]:
            for az in [-1,1]:
                px=cx+ax*(w*.5-.13);pz=cz+az*(d*.5-.13)
                post("Mooring bollard",px,pz,.53,.084,.30,iron)
                post("Bollard lip",px,pz,.67,.104,.053,coal)
# Near land has foreshortened streets, pitched roofs, clerestories and gantry rails.
def gable(name,x,z,w,d,y,peak,mat):
    vs=[pt(x+sx*w*.5,z+sz*d*.5,y) for sz in [-1,1] for sx in [-1,1]]+[pt(x,z-d*.5,peak),pt(x,z+d*.5,peak)]
    return mesh(name,vs,[(0,4,5,2),(4,1,3,5),(0,1,4),(2,5,3)],mat)
def house(name,x,z,w,d,h,body,windows=5):
    block(name,x,z,.38+h/2,w,d,h,body,.035)
    gable("Folded roof",x,z,w+.22,d+.23,.38+h,.38+h+.63,roof)
    for sign in [-1,1]:
        for j in range(windows):
            pz=z+(j/(windows-1)-.5)*(d-.58) if windows>1 else z
            for y in [.98,max(1.,h-.20)]:
                block("Window surround",x+sign*(w*.5+.012),pz,y,.025,.39,.46,cream,.006)
                block("Window sash",x+sign*(w*.5+.029),pz,y,.018,.32,.37,lit if j%3!=1 else pane,.005)
                block("Mullion",x+sign*(w*.5+.041),pz,y,.008,.024,.37,iron,0)
    block("Loading door",x,z+d*.5+.015,.91,w*.45,.03,1.06,deep,.009)
    for sign in [-1,1]:post("Gutter downpipe",x+sign*(w*.49),z+d*.5+.06,h*.5+.36,.037,h,iron)
house("West gate warehouse",-15.1,-3.1,3.35,4.90,2.11,brick,6)
house("Port office",-14.9,3.3,2.69,3.28,2.83,jade,4)
house("North harbour exchange",-4.1,-12.35,3.85,3.44,3.26,sand,4)
house("Cold store",5.4,-12.53,3.65,3.51,2.72,cream,4)
house("Eastern customs",15.28,-3.65,3.02,5.74,2.35,brick,5)
house("Repair shed",-.25,12.46,5.61,3.46,2.48,jade,6)
# Lit glass pavilion: posts, back bench, roof canopy and row of clerestory lights.
block("Passenger platform",-1.12,-8.65,.49,4.95,1.41,.17,sand)
for axis in [-1,0,1]:
    for face in [-1,1]:post("Pavilion standard",-1.12+axis*2.14,-8.65+face*.52,1.16,.055,1.35,iron)
for i in range(7):
    block("Shelter pane",-3.24+i*.707,-9.18,1.10,.650,.042,.97,pane,.009)
block("Waiting bench",-1.24,-8.80,.71,3.95,.39,.11,wood)
block("Gabled canopy",-1.12,-8.62,1.88,5.12,1.63,.16,deep)
block("Platform sign",-1.12,-7.77,1.64,2.32,.10,.31,cream)
# Stacks, trusses, cables, quay lights and separate rail fenders.
for x,z in [(-15.5,-8.2),(-17.5,-8.2),(15.2,3.2),(16.9,3.2),(7.6,-11.3)]:
    for k in range(2):
        block("Cargo crate",x,z,.75+.72*k,1.38,1.18,.71,ochre if k==0 else deep)
        for a in [-.51,.51]:block("Crate binding",x+a,z,.75+.72*k,.045,1.19,.72,iron,.002)
for x,z in [(-13.15,-4.62),(-2.98,-8.0),(11.15,-1.08),(1.87,8.02),(-13.1,1.0)]:
    post("Pier lamp",x,z,1.35,.048,1.95,iron)
    post("Enamel lantern",x,z,2.37,.14,.21,lit)
    post("Lantern top",x,z,2.50,.168,.054,deep)
for i in range(5):
    x=-16.8+i*.94
    block("Rail sleeper",x,7.41,.43,.13,1.82,.06,wood)
for z in [6.84,7.90]:block("Crane rail",-14.9,z,.49,6.0,.076,.09,iron)
for x in [-16.6,-14.95]:
    for z in [6.90,7.89]:line("Crane tower",(x,z,.56),(-15.65,7.34,4.17),.075,iron)
line("Derrick",(-15.65,7.34,4.17),(-11.64,6.75,5.03),.102,ochre)
rope("Hoist cable",[(-15.65,7.34,4.30),(-13.46,7.10,4.28),(-11.63,6.75,5.04),(-11.63,6.75,2.91)],.022,coal)
block("Bridge cab",-15.64,7.35,3.64,1.03,.97,.80,deep)
block("Cab windscreen",-15.09,7.35,3.74,.035,.84,.35,lit)
# Geographic landmarks on the chart: lighthouse and two ledge rocks.
for x,z,r in chart["rocks"]:
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1,radius=1,location=pt(x,z,.018))
    o=bpy.context.object;o.name="Exposed granite";o.scale=(r,r*.78,r*.60);o.data.materials.append(grey);o.rotation_euler.z=x*.49
for i,(r,hgt,mat) in enumerate([(.53,.60,sand),(.42,.53,brick),(.37,.49,cream),(.34,.45,brick),(.29,.43,cream)]):
    base=sum(v[1] for v in [(.53,.60),(.42,.53),(.37,.49),(.34,.45),(.29,.43)][:i])
    post("Painted lighthouse",11.41,3.41,.39+base+hgt*.5,r,hgt,mat)
post("Lantern gallery",11.41,3.41,2.93,.48,.11,iron)
post("Lantern room",11.41,3.41,3.17,.29,.42,lit)
for k in range(5):
    a=k*2*pi/5
    post("Lantern mullion",11.41+cos(a)*.285,3.41+sin(a)*.285,3.17,.020,.44,iron)
post("Beacon roof",11.41,3.41,3.42,.39,.09,deep)
# Thin rubrails and life rings are clearly readable even in the PC's small view.
def ship(pilot=False):
    before=set(bpy.context.scene.objects)
    sc=.61 if pilot else 1.
    def sbox(n,x,z,y,w,d,h,m,b=.02):return block(n,x*sc,z*sc,y*sc,w*sc,d*sc,h*sc,m,b*sc)
    levels=[(-1.18,.025),(-1.03,.22),(-.80,.375),(-.46,.417),(.45,.417),(.87,.37),(1.03,.25),(1.09,.074)]
    vs=[];faces=[]
    for z,r in levels:
        for sx,yy in [(-.60,-.098),(-.95,.037),(-1.,.216),(1.,.216),(.95,.037),(.60,-.098)]:
            vs.append(pt(sx*r*sc,z*sc,yy*sc))
    for j in range(len(levels)-1):
        for i in range(6):
            k=j*6+i;n=j*6+(i+1)%6
            faces.append((k,n,n+6,k+6))
    faces.extend([(5,4,3,2,1,0),tuple(range(len(vs)-6,len(vs)))])
    hull=mesh("Built up hull",vs,faces,deep if not pilot else brick)
    for side in [-1,1]:
        points=[(side*r*sc,z*sc,.202*sc) for z,r in levels]
        rope("Cream rubrail",points,.024*sc,cream)
        points=[(side*r*.98*sc,z*sc,.060*sc) for z,r in levels]
        rope("Waterline stripe",points,.017*sc,brick if not pilot else cream)
    sbox("Saloon deck",0,.05,.239,.721,1.53,.055,wood)
    sbox("Enclosed cabin",0,-.05,.382,.623,1.08,.275,cream)
    for j in range(5):
        for sign in [-1,1]:
            sbox("Passenger window",sign*.316,-.467+j*.211,.407,.018,.148,.158,lit)
            if j in [0,3]:sbox("Open window",sign*.328,-.467+j*.211,.412,.008,.086,.091,pane,.003)
    for x in [-.19,0,.19]:sbox("Wheelhouse glass",x,-.598,.417,.153,.024,.128,pane)
    sbox("Flying bridge",0,-.046,.543,.723,1.23,.070,deep if not pilot else cream)
    sbox("Roof cream cap",0,-.046,.588,.664,1.18,.022,cream)
    post("Cowl",0,.071*sc,.683*sc,.091*sc,.18*sc,coal)
    post("Funnel band",0,.071*sc,.713*sc,.095*sc,.038*sc,ochre)
    for x in [-.345,.345]:
        for z in [-.75,.65,.86]:
            post("Deck stanchion",x*sc,z*sc,.31*sc,.012*sc,.17*sc,iron)
        line("Handrail",(x*sc,.64*sc,.38*sc),(x*sc,.86*sc,.38*sc),.013*sc,cream)
    sbox("Rear bench",0,.691,.309,.53,.146,.064,wood)
    sbox("Rear bench back",0,.753,.365,.53,.035,.14,jade)
    post("Mast",0,-.385*sc,.782*sc,.018*sc,.40*sc,iron)
    sbox("Navigation lamp",-.35,-.20,.593,.048,.075,.057,beacon)
    sbox("Navigation lamp",.35,-.20,.593,.048,.075,.057,jade)
    for x,z in [(-.253,.628),(.229,.652)]:
        post("Passenger coat",x*sc,z*sc,.397*sc,.052*sc,.152*sc,ochre if x<0 else roof)
        post("Cap",x*sc,z*sc,.495*sc,.044*sc,.057*sc,cream)
    return group("TrafficLaunch" if pilot else "NightFerry",[o for o in bpy.context.scene.objects if o not in before])
vessel=ship();tender=ship(True)
# Save the unjoined port so the buildings and fittings remain individually editable.
bpy.ops.wm.save_as_mainfile(filepath=str(art/"NightCrossing.blend"))
group("HarbourArchitecture",[o for o in bpy.context.scene.objects if o!=vessel and o!=tender and o.type in {'MESH','CURVE'}])
bpy.ops.export_scene.gltf(filepath=str(out/"harbour.glb"),export_format='GLB',export_yup=True,export_apply=True)
