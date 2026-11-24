"""Machined 33 / 45 rpm turntable with independent arm, platter and two LP faces."""
import bpy,sys,math
from pathlib import Path
from mathutils import Vector
root=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(root/'tools'))
from blender_parts import material,box,cylinder,path,rod,mesh,rings,rounded_ring,group,label
pi=math.pi
art=root/'artwork/turntable'
out=root/'native/turntable'
out.mkdir(exist_ok=True,parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
walnut=material('WalnutVeneer',(.22,.12,.049),.41)
rubber=material('Moulded neoprene',(.020,.024,.022),.81)
graphite=material('Deep graphite enamel',(.055,.061,.058),.39,.25)
al=material('Brushed aluminium',(.52,.51,.44),.31,.78)
polish=material('Polished bearing',(.72,.71,.63),.19,.91)
brass=material('Satin brass',(.52,.31,.12),.3,.77)
bone=material('Ivory cartridge',(.68,.60,.40),.39)
red=material('Oxblood cartridge grip',(.38,.041,.018),.37)
black=material('Pressed vinyl edge',(.013,.016,.019),.27,.20)
glow=material('Quartz indicator',(.88,.30,.034),.33)
g=glow.node_tree.nodes.get('Principled BSDF')
g.inputs['Emission Color'].default_value=(1.,.31,.025,1.);g.inputs['Emission Strength'].default_value=1.6
panel=material('Silk-screened aluminium',(.91,.89,.81),.37,.57,art/'brushed-panel.jpg')
faces=[]
for side in ['A','B']:
    m=material('ES-077 / '+side,(1,1,1),.32,.20,art/('press-'+side+'.jpg'))
    nt=m.node_tree;tex=nt.nodes.new('ShaderNodeTexImage')
    tex.image=bpy.data.images.load(str(art/'groove-normal.png'),check_existing=True)
    tex.image.colorspace_settings.name='Non-Color'
    bump=nt.nodes.new('ShaderNodeNormalMap');bump.inputs['Strength'].default_value=.49
    nt.links.new(tex.outputs['Color'],bump.inputs['Color']);nt.links.new(bump.outputs['Normal'],nt.nodes.get('Principled BSDF').inputs['Normal'])
    m.use_backface_culling=True
    faces.append(m)
cx,cy=-.051,-.005
ax,ay=.163,.103
def profiles(name,x,y,levels,mat,res=112):
    return rings(name,[[(x+r*math.cos(j*2*pi/res),y+r*math.sin(j*2*pi/res),z) for j in range(res)] for z,r in levels],mat)
def disk(name,z,mat,up=True):
    res=152
    verts=[(cx,cy,z)];uv=[(.5,.5)]
    for j in range(res):
        a=j*2*pi/res; x=math.cos(a); y=math.sin(a)
        verts.append((cx+.1489*x,cy+.1489*y,z));uv.append((.5+x*.5*(1 if up else -1),.5+y*.5))
    tris=[(0,j+1,(j+1)%res+1) if up else (0,(j+1)%res+1,j+1) for j in range(res)]
    return mesh(name,verts,tris,mat,uv)
for x in [-.182,.182]:
    for y in [-.126,.126]:
        profiles('Isolation foot',x,y,[(.001,.017),(.004,.021),(.008,.019),(.014,.020),(.018,.017)],rubber,40)
rings('Bent walnut plinth',[rounded_ring(0,0,z,w,d,r) for z,w,d,r in [(.014,.426,.309,.017),(.018,.453,.334,.014),(.049,.458,.340,.015),(.054,.453,.337,.014)]],walnut)
rings('Recessed chassis',[rounded_ring(0,0,z,w,d,r) for z,w,d,r in [(.052,.449,.331,.012),(.055,.450,.333,.012),(.059,.447,.330,.010)]],graphite)
label('Factory-printed top plate',0,0,.0594,.440,.321,panel,'top')
for x in [-.208,.208]:
    for y in [-.151,.149]:
        cylinder('Counterbored set screw',(x,y,.0604),.0025,.0012,polish,verts=20)
        box('Screw slot',(x,y,.0610),(.0033,.00062,.0005),graphite,.00014)
profiles('Platter drive well',cx,cy,[(.059,.14),(.066,.153),(.069,.1545),(.072,.1545)],graphite)
platter=[]
platter.append(profiles('Die-cast platter',cx,cy,[(.066,.136),(.071,.154),(.073,.155),(.077,.154),(.083,.1505),(.084,.1488)],al))
# Machine two circular rows of stroboscope facets into the beveled outer lip.
verts=[];quads=[]
for row,count in [(0,121),(1,91)]:
    for j in range(count):
        a=2*pi*(j+.36*row)/count;delta=.29*pi/count;z=.074+row*.0035
        n=len(verts)
        for ang,h,r in [(a-delta,z,.1546-row*.0019),(a+delta,z,.1546-row*.0019),(a+delta,z+.0016,.1543-row*.0019),(a-delta,z+.0016,.1543-row*.0019)]:
            verts.append((cx+r*math.cos(ang),cy+r*math.sin(ang),h))
        quads.append((n,n+1,n+2,n+3))
platter.append(mesh('Twin-row strobe indexing',verts,quads,polish))
platter.append(profiles('Ribbed rubber mat',cx,cy,[(.083,.148),(.085,.149),(.086,.147)],rubber))
group('DrivePlatter',platter,(cx,cy,.082))
lp=[profiles('Vinyl biscuit',cx,cy,[(.0865,.149),(.0871,.150),(.0885,.150),(.0892,.149)],black)]
lp +=[disk('A side',.08930,faces[0],True),disk('B side',.08640,faces[1],False)]
group('Pressing',lp,(cx,cy,.08785))
profiles('Spindle',cx,cy,[(.086,.0034),(.089,.00335),(.100,.0031),(.102,.0023),(.103,.0009)],polish,36)
profiles('Tonearm tower',ax,ay,[(.059,.027),(.063,.0285),(.066,.027),(.069,.019),(.088,.019),(.092,.017),(.097,.0165)],graphite,64)
for x in [ax-.016,ax+.016]:
    box('U-yoke pillar',(x,ay,.105),(.006,.022,.027),al,.002)
    cylinder('Jewelled bearing cap',(x+(.003 if x>ax else -.003),ay,.112),.008,.004,polish,'X',.001)
    cylinder('Pivot end',(x+(.0054 if x>ax else -.0054),ay,.112),.004,.002,graphite,'X',.0003)
arm=[]
pivot=(ax,ay,.114)
arm.append(cylinder('Vertical bearing',pivot,.012,.027,graphite,'X',.0017))
arm.append(path('Drawn S-shaped arm',[(ax,ay+.035,.114),(ax,ay,.114),(ax-.012,ay-.065,.111),(ax+.002,ay-.132,.109),(ax+.005,ay-.177,.107),(ax,ay-.193,.105)],.00365,polish))
arm.append(cylinder('Tungsten counterweight',(ax,ay+.026,.115),.0148,.026,graphite,'Y',.0015,64))
for j in range(5):
    arm.append(cylinder('Vernier serration',(ax,ay+.014+j*.004,.115),.0151,.00105,al,'Y',.0002,56))
arm.append(box('Removable headshell',(ax,ay-.196,.106),(.016,.034,.0063),graphite,.0024))
arm.append(box('Cartridge body',(ax,ay-.207,.1008),(.012,.016,.0085),bone,.0017))
arm.append(box('Stylus grip',(ax,ay-.211,.0954),(.011,.009,.0048),red,.0011))
arm.append(rod('Cantilever',(ax,ay-.210,.0933),(ax,ay-.213,.0895),.00053,polish))
arm.append(path('Finger lift',[(ax+.005,ay-.200,.108),(ax+.014,ay-.202,.109),(ax+.024,ay-.204,.116)],.00155,polish))
for dx in [-.004,.004]:arm.append(cylinder('Headshell through bolt',(ax+dx,ay-.19,.1097),.0017,.0012,al,verts=16))
tonearm=group('Tonearm',arm,pivot)
bpy.ops.object.transform_apply(location=False,rotation=True,scale=True)
# Affordances copied at the same dimensions by the in-engine pick tests.
cylinder('Armlock rest',(.178,-.040,.074),.0065,.028,graphite)
path('Rest fork',[(.172,-.041,.097),(.173,-.041,.088),(.183,-.041,.088),(.185,-.041,.095)],.0018,al)
cylinder('Switch escutcheon',(-.197,-.121,.061),.0138,.005,graphite)
speed=[cylinder('33 / 45 selector',(-.197,-.121,.067),.0119,.012,al,be=.0012,verts=48),box('Selector index',(-.197,-.114,.0732),(.0013,.0065,.0009),graphite,.00025)]
group('SpeedSelector',speed,(-.197,-.121,.061))
box('Strobe lamp window',(-.207,-.063,.065),(.011,.017,.009),graphite,.002)
box('Orange strobe lens',(-.201,-.064,.067),(.002,.012,.005),glow,.00065)
cylinder('Cue bearing',(.179,-.107,.066),.008,.012,graphite)
lever=[rod('Cue lever',(.179,-.107,.071),(.179,-.124,.081),.0016,polish),box('Cue lever tip',(.179,-.125,.081),(.005,.008,.005),rubber,.0019)]
group('CueLever',lever,(.179,-.107,.070))
bpy.ops.object.transform_apply(location=False,rotation=True,scale=True)
for x in [-.161,.15]:
    box('Dust cover hinge',(x,.153,.061),(.026,.011,.012),graphite,.0018)
    cylinder('Hinge pin',(x,.150,.068),.004,.029,al,'X',.0004)
# The opal strip is an actual light source above the console. Its long lip
# shades the listener while leaving a continuous highlight on the pressing.
box('Wall escutcheon',(0,.250,.473),(.082,.019,.042),graphite,.005)
for x in [-.029,.029]:
    cylinder('Wall mounting screw',(x,.239,.473),.003,.0024,brass,'Y',.0004,20)
path('Reading lamp arm',[(0,.242,.472),(0,.202,.472),(0,.140,.502),(0,.074,.502),(0,.052,.481)],.0052,brass)
profiles('Neck collar',0,.052,[(.472,.008),(.475,.010),(.481,.009)],graphite,36)
shade=material('Bottle-green enamel',(.028,.068,.048),.25,.31)
verts=[];quads=[]
for x in [-.163,.163]:
    for j in range(20):
        a=pi*(-.04+1.08*j/19)
        verts.append((x,.052+.024*math.cos(a),.452+.022*math.sin(a)))
for j in range(19):quads.append((j,j+20,j+21,j+1))
shell=mesh('Drawn picture-light shade',verts,quads,shade)
for poly in shell.data.polygons:poly.use_smooth=True
for x in [-.164,.164]:
    cylinder('Shade end cap',(x,.052,.4515),.022,.0045,brass,'X',.001,48)
glass=material('Warm opal tube',(.94,.78,.52),.34)
gp=glass.node_tree.nodes.get('Principled BSDF')
gp.inputs['Emission Color'].default_value=(1,.75,.44,1)
gp.inputs['Emission Strength'].default_value=3.8
cylinder('Opal light bar',(0,.052,.452),.0074,.322,glass,'X',.0008,56)
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(art/'ChoseiSW33.blend'))
moving={'DrivePlatter','Pressing','Tonearm','SpeedSelector','CueLever'}
group('DeckChassis',[o for o in bpy.context.scene.objects if o.type in {'MESH','CURVE'} and o.name not in moving])
bpy.ops.export_scene.gltf(filepath=str(out/'sw33.glb'),export_format='GLB',export_yup=True,export_apply=True)
