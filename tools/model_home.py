"""Model the other half of Apartment Seven in metres, using its surveyed floor plan."""
import random
from math import pi, sin, cos
import numpy as np
from home_mesh import box, tube, lathe, panel, ellipsoid, loft, finish, select, export, OUT
rng=random.Random(73)
plaster=finish("Chalk","eee4cc",.88)
ceiling=finish("Ceiling","f0e6d4",.91)
oak=finish("Oak","dec7a6",.56)
walnut=finish("Walnut","bd9c76",.43)
quarter=finish("QuarterOak","ddd2b8",.51)
deep=finish("SmokedOak","705540",.46)
tile=finish("Terrazzo","d6d4c7",.54)
marble=finish("Marble","fff2d8",.32)
black=finish("Iron","292c2b",.34,.62)
brass=finish("Brass","bd9865",.29,.81)
steel=finish("Brushed","aeb6b0",.28,.84)
chrome=finish("Chrome","d4dedf",.14,.95)
green=finish("Petrol","455f56",.47)
ceramic=finish("Celadon","b4c6ad",.25)
cream=finish("Bone","e4ddc7",.36)
white=finish("Porcelain","faf2d8",.22)
glass=finish("Obsidian","222d2c",.105,.42)
dark=finish("Shadow","272924",.78)
hide=finish("Saddle","d08d57",.63)
seam=finish("Welt","875834",.68)
linen=finish("Oatmeal","e2d5b5",.92)
moss=finish("Fern","789083",.93)
indigo=finish("Indigo","586a74",.92)
clay=finish("Ochre","c56d46",.42)
rug=finish("Kilim","eee2c4",.92)
print_mat=finish("Lithograph","ffffff",.82)
bookpaper=finish("BookPaper","d9c9aa",.9)
rings=finish("Etching","87908c",.38,.4)
eggs=finish("Eggshell","e6be94",.68)
yolk=finish("Yolk","f8ad34",.33)
leaf=finish("Parsley","578146",.80)
wire=finish("Wire","413931",.73)
felt=finish("Felt","667067",.93)
for material in ("LitBedroom","LitPendant","LitFloor","LitStrip","LitFridge","LitHob","Television","TapWater"):
    finish(material,{"Television":"141e21","TapWater":"91b4bb","LitHob":"9f3b25"}.get(material,"f6ead0"),.18 if material=="TapWater" else .38,.26 if material=="Television" else .0)

def b(m,x,y,z,w,h,d,r=0,t=0):box(m,(x,y,z),(w,h,d),r,t)
def line(m,a,e,r):tube(m,[a,e],r)
def pot(m,x,y,z,r,h):lathe(m,x,z,[(y,.68*r),(y+.008,.70*r),(y+h*.87,r*.99),(y+h*.95,r),(y+h,r*.95),(y+h,r*.82),(y+h*.82,r*.83),(y+h*.80,.08*r)])
def bowl(m,x,y,z,r,h):lathe(m,x,z,[(y,r*.38),(y+.008,r*.42),(y+h*.22,r*.55),(y+h*.61,r*.89),(y+h,r),(y+h+.006,r*.98),(y+h,r*.94),(y+h*.58,r*.82),(y+.015,r*.31),(y+.014,.002)])
def plate(x,y,z,r):bowl(white,x,y,z,r,.026)
def book(x,y,z,w,d,h,m,angle=0):
    b(bookpaper,x,y+h*.5,z,w-.008,h-.008,d-.009,0,angle)
    for dy in (.002,h-.002):b(m,x,y+dy,z,w,.004,d,.001,angle)

select("HouseShell")
# Wing envelope. Full-thickness reveals keep secondary rays inside the house.
for lo,hi in [(-5.55,-4.23),(-3.22,-2.8)]:b(plaster,3.26,1.5,(lo+hi)/2,.12,3.04,hi-lo)
b(plaster,3.26,2.615,-3.725,.12,.79,1.01)
b(plaster,3.26,1.5,2.98,.12,3.04,.36)
for x,w in [(4.27,2.16),(8.13,2.98)]:b(plaster,x,1.5,-5.61,w,3.12,.12)
b(plaster,5.995,.649,-5.61,1.30,1.298,.12)
b(plaster,5.995,2.83,-5.61,1.30,.46,.12)
for x in [5.35,6.64]:b(walnut,x,1.945,-5.54,.052,1.34,.18,.005)
for y in [1.295,2.608]:b(walnut,5.995,y,-5.54,1.35,.055,.195,.006)
b(marble,5.995,1.283,-5.507,1.40,.044,.247,.007)
for x in [5.391,5.987,6.598]:b(black,x,1.95,-5.57,.022,1.26,.051,.002)
b(black,5.995,2.29,-5.57,1.22,.024,.046,.002)
b(plaster,9.58,1.5,-1.20,.12,3.12,8.82)
b(ceiling,6.42,3.05,-1.19,6.39,.12,8.91)
# South-facing recessed picture window with radiused oak sill and metal transoms.
for x,w in [(3.715,.79),(9.015,1.01)]:b(plaster,x,1.50,3.21,w,3.06,.12)
for x,w in [(4.85,1.48),(7.775,1.47)]:b(plaster,x,.32,3.21,w,.64,.12)
b(plaster,6.31,2.82,3.21,4.40,.36,.12)
b(walnut,6.31,2.62,3.14,4.52,.074,.22,.009)
for x,w in [(4.85,1.48),(7.775,1.47)]:b(walnut,x,.67,3.14,w,.074,.22,.009)
for x in [4.105,8.515]:b(walnut,x,1.65,3.16,.069,2,.17,.007)
for x in [4.17,5.59,7.04,8.45]:b(black,x,1.65,3.185,.035,1.92,.062,.003)
for x,w in [(4.85,1.48),(7.775,1.47)]:b(black,x,.733,3.18,w,.036,.06,.003)
for y in [2.23,2.55]:b(black,6.31,y,3.18,4.31,.036,.06,.003)
b(oak,6.42,-.044,.72,6.23,.087,4.87)
b(tile,6.42,-.043,-3.635,6.23,.087,3.84)
b(brass,6.42,.001,-1.714,6.22,.003,.017)
for lo,hi in [(-5.54,-4.23),(-3.22,-1.75),(-.54,3.14)]:b(walnut,3.343,.058,(lo+hi)/2,.043,.115,hi-lo,.002)
b(walnut,9.50,.06,-1.19,.045,.12,8.69,.002)
b(walnut,6.40,.06,3.12,6.18,.12,.045,.002)
for x in [3.184,3.336]:
    for z in [-1.743,-.548]:b(walnut,x,1.135,z,.064,2.27,.069,.006)
    b(walnut,x,2.277,-1.146,.067,.075,1.264,.006)
b(brass,3.255,.003,-1.145,.17,.006,1.13)
b(deep,3.254,2.23,-1.145,.13,.034,1.14)
select("PocketLeaf",(3.257,0,-1.145))
b(walnut,3.26,1.113,-1.145,.041,2.216,1.136,.006)
for x in [3.236,3.284]:
    for z in [-1.626,-.667]:b(deep,x,1.115,z,.006,2.13,.012)
    for zz in [-1.47,-1.255,-1.04,-.825]:b(deep,x,1.115,zz,.003,2.10,.0025)
    b(brass,x,1.03,-1.596,.008,.134,.043,.004)
    b(dark,x+(-.004 if x<3.26 else .004),1.03,-1.596,.004,.104,.024,.004)

select("KitchenJoinery")
# A bank of inset doors and two banks of drawers. Face direction is +Z.
b(dark,6.34,.088,-5.237,5.85,.15,.52)
# Stop the solid carcass at the sink walls; let the steel bowl occupy its cavity.
for lo,hi in [(3.41,5.726),(6.367,7.084),(7.797,8.60)]:b(walnut,(lo+hi)/2,.479,-5.23,hi-lo,.75,.59)
b(walnut,6.0465,.4025,-5.23,.641,.597,.59)
for i in range(8):
    x=3.86+i*.716
    if i in [5,7]:continue
    if i in [1,5,6]:
        for j,(cy,h) in enumerate([(.29,.28),(.555,.226),(.76,.165)]):
            b(green,x,cy,-4.916,.700,h,.043,.006)
            b(brass,x,cy+h*.32,-4.879,.226,.014,.041,.004)
    else:
        b(green,x,.492,-4.916,.70,.696,.044,.006)
        b(brass,x+.232,.728,-4.881,.096,.015,.043,.003)
# Counter with an actual sink aperture.
for x,w in [(4.561,2.32),(7.851,2.96)]:b(marble,x,.887,-5.205,w,.061,.686,.009)
for z,d in [(-5.475,.146),(-4.929,.136)]:b(marble,6.046,.887,z,.65,.061,d,.008)
for x in [5.745,6.347]:b(steel,x,.795,-5.203,.035,.161,.416,.012)
for z in [-5.406,-5.00]:b(steel,6.046,.795,z,.62,.161,.028,.009)
b(steel,6.046,.717,-5.203,.602,.025,.395,.012)
lathe(black,6.05,-5.21,[(.73,.033),(.733,.033)])
for j in range(5):b(steel,6.031+j*.009,.735,-5.21,.004,.003,.044)
tube(chrome,[(6.045,.914,-5.464),(6.045,1.116,-5.464),(6.045,1.204,-5.439),(6.045,1.237,-5.381),(6.045,1.227,-5.299),(6.045,1.194,-5.242),(6.045,1.133,-5.239)],.014,18)
lathe(chrome,6.045,-5.464,[(.915,.042),(.931,.038),(.95,.023)])
line(brass,(6.118,.943,-5.46),(6.118,1.023,-5.431),.011)
select("RunningWater",(6.045,1.128,-5.239))
lathe("TapWater",6.045,-5.239,[(.728,.012),(.84,.007),(1.128,.008)])
select("KitchenTile")
glazes=[finish("Glaze%d"%i,c,.25) for i,c in enumerate(["738e83","879d8c","728c7b","91a491","7e9989"])]
b(cream,6.37,1.091,-5.527,5.92,.37,.03)
for x,w in [(4.38,1.92),(7.98,2.66)]:b(cream,x,1.54,-5.527,w,.53,.03)
for j in range(5):
    for i in range(31):
        x=3.45+i*.194
        if 5.265<x<6.73 and j>=2:continue
        b(rng.choice(glazes),x,1.004+j*.174,-5.504+rng.uniform(-.002,.002),.190,.169,.019,.003)
select("WallCabinets")
for x,width in [(3.866,.92),(4.815,.92),(7.07,.69),(8.278,.55)]:
    b(walnut,x,2.169,-5.36,width,.77,.36,.008)
    for dx in [-width*.25,width*.25]:
        b(quarter,x+dx,2.171,-5.165,width*.485,.729,.026,.004)
        b(deep,x+dx,1.823,-5.143,.295,.017,.018,.002)
# Cooktop, canopy, exhaust slots, controls.
b(steel,7.628,1.86,-5.286,.91,.116,.52,.009)
b(steel,7.628,2.47,-5.447,.41,1.1,.18,.008)
for j in range(19):b(black,7.25+j*.042,1.798,-5.29,.010,.005,.245)
b(glass,7.61,.928,-5.185,.783,.019,.513,.009)
for dx,dz,r in [(-.192,.106,.106),(.186,.07,.133),(-.17,-.123,.092),(.16,-.14,.082)]:
    x,z=7.61+dx,-5.185+dz
    lathe(rings,x,z,[(.940,r),(.941,r),(.941,r-.002),(.940,r-.002)],48)
for i in range(7):b(rings,7.63+i*.037,.942,-4.968,.019,.002,.002)
select("HobIndicator",(7.425,.942,-5.08))
lathe("LitHob",7.425,-5.08,[(.942,.112),(.943,.112),(.943,.106),(.942,.106)],64)
select("SautePan")
lathe(black,7.425,-5.08,[(.942,.090),(.950,.093),(.964,.104),(.99,.120),(1.002,.121),(1.003,.118),(.970,.102),(.957,.089),(.957,.002)])
tube(deep,[(7.524,.984,-5.091),(7.593,1.003,-5.091),(7.734,1.021,-5.091)],.015)
select("PanEgg")
eggwhite=finish("EggWhite","fff1bb",.38)
ellipsoid(eggwhite,(7.422,.965,-5.082),(.073,.008,.085),.31,40,10,1,.11)
ellipsoid(yolk,(7.438,.971,-5.081),(.032,.016,.03),.2,32,12)
# Refrigerator cabinet, inner cavity, shelves and door pivot.
select("ColdCabinet")
for x in [8.62,9.37]:b(green,x,1.133,-5.146,.066,2.245,.781,.01)
b(cream,8.995,1.13,-5.48,.718,2.16,.055,.007)
for y in [.093,2.23]:b(green,8.996,y,-5.147,.799,.068,.78,.009)
for y in [.34,.73,1.09,1.46,1.85]:
    b(cream,8.996,y,-5.134,.692,.025,.61,.005)
    b(steel,8.996,y,-4.823,.689,.028,.012,.003)
for xx in [8.81,8.91,9.01]:
    for zz in [-4.94,-5.055]:
        ellipsoid(eggs,(xx,1.139,zz),(.039,.050,.04),0,20,10)
for j in range(3):
    x=8.80+j*.124
    lathe([ceramic,clay,cream][j],x,-5.08,[(1.474,.046),(1.487,.048),(1.62,.046),(1.65,.03),(1.699,.023),(1.702,.026)])
    lathe(brass,x,-5.08,[(1.699,.026),(1.715,.026)])
b("LitFridge",8.997,2.185,-5.17,.42,.018,.16,.007)
select("FridgeLeaf",(9.38,0,-4.737))
b(green,8.993,1.137,-4.74,.764,2.167,.081,.019)
b(walnut,8.67,1.27,-4.666,.033,.385,.037,.011)
for y in [1.117,1.422]:b(brass,8.67,y,-4.700,.032,.022,.07,.007)
for y in [.48,.96,1.42]:
    b(cream,8.994,y,-4.832,.638,.038,.12,.005)
    b(cream,8.994,y+.063,-4.892,.638,.10,.018,.004)
# Island: waterfall worktop, fluted front, drawn end panels, chairs.
select("KitchenIsland")
b(deep,5.62,.105,-3.23,2.014,.19,.744)
b(walnut,5.62,.484,-3.23,2.13,.751,.78,.012)
for j in range(51):b(quarter,4.59+j*.0412,.50,-2.834,.025,.719,.022,.006)
b(marble,5.62,.894,-3.195,2.265,.075,.992,.012)
for x in [4.77,5.48,6.19]:b(green,x,.5,-3.636,.687,.70,.035,.004)
for x in [4.95,6.20]:
    lathe(deep,x,-2.32,[(.026,.19),(.042,.19),(.062,.081),(.10,.032),(.581,.026),(.60,.119)])
    lathe(brass,x,-2.32,[(.268,.154),(.282,.154),(.282,.143),(.268,.143)])
    for z in [-2.46,-2.18]:line(brass,(x,.271,-2.32),(x,.272,z),.006)
    ellipsoid(hide,(x,.623,-2.32),(.202,.043,.186),0,36,13,.68)
# Culinary still life: board, chef's knife, oil, stacked bowls, towels, citrus.
b(quarter,5.23,.947,-3.23,.51,.026,.31,.012,.09)
b(steel,5.294,.968,-3.221,.192,.004,.041,.001,-.30)
b(deep,5.439,.97,-3.174,.111,.014,.024,.004,-.30)
for j in range(3):bowl(ceramic,6.38,.936+j*.034,-3.40,.104,.057)
for x in [4.13,4.25,4.385]:
    lathe([green,deep,ceramic][int(round((x-4.13)*8))%3],x,-5.37,[(.922,.039),(.94,.043),(1.075,.042),(1.10,.024),(1.18,.017)])
    lathe(brass,x,-5.37,[(1.17,.02),(1.19,.02)])
select("CounterEgg")
for x in [5.18,5.28]:ellipsoid(eggs,(x,.999,-3.24),(.038,.047,.038),0,28,13)
select("MixingBowl")
bowl(ceramic,5.245,.963,-3.21,.094,.063)
lathe(yolk,5.245,-3.21,[(1.003,.067),(1.005,.068)])
select("RecipeCard")
recipe=finish("RecipeCard","ffffff",.85)
b(deep,4.716,.939,-3.02,.174,.012,.228,.004)
panel(recipe,[(4.637,.947,-2.915),(4.796,.947,-2.915),(4.796,.947,-3.121),(4.637,.947,-3.121)])
select("MealPlate",(6.03,.951,-3.15))
plate(6.03,.937,-3.15,.139)
select("ServedEgg",(6.03,.951,-3.15))
ellipsoid(eggwhite,(6.03,.969,-3.15),(.079,.009,.084),.6,36,10,1,.095)
ellipsoid(yolk,(6.018,.978,-3.15),(.033,.015,.031))
for i in range(12):
    a=rng.random()*6.28;r=rng.uniform(.025,.071)
    ellipsoid(leaf,(6.03+r*cos(a),.979,-3.15+r*sin(a)),(.004,.002,.006),a,8,5)
select("LivingSofa")
# Saddle leather cushions use separate padded shells, with piped seams and soft dents.
b(deep,4.75,.20,1.20,.93,.18,2.57,.035)
for x in [4.44,5.11]:
    for z in [.105,2.29]:
        tube(walnut,[(x,.035,z),(x,.191,z)],.041)
        lathe(brass,x,z,[(.027,.039),(.052,.042)])
for z in [.35,1.20,2.05]:
    ellipsoid(hide,(4.83,.421,z),(.435,.154,.425),0,56,23,.38,.012)
    ellipsoid(hide,(4.46,.685,z),(.163,.324,.431),-.014,56,24,.40,.017)
    pts=[]
    for i in range(81):
        a=i*pi/40; cc=cos(a);ss=sin(a)
        pts.append((4.83+.428*np.sign(cc)*abs(cc)**.4,.454+.002*sin(3*a),z+.417*np.sign(ss)*abs(ss)**.4))
    tube(seam,pts,.0031,6)
for z in [-.136,2.531]:ellipsoid(hide,(4.77,.546,z),(.516,.229,.113),0,48,20,.40,.014)
for z in [.248,2.14]:
    ellipsoid(moss if z<1 else linen,(4.613,.771,z),(.123,.226,.253),-.08 if z<1 else .16,48,22,.61,.057)
select("LoungeObjects")
# Wool rug, brushed-brass coffee table and reading material.
panel(rug,[(5.18,.008,-.25),(5.18,.008,2.72),(8.17,.008,2.72),(8.17,.008,-.25)])
for x in [6.44,7.06]:
    for z in [.73,1.67]:line(brass,(x,.019,z),(x,.32,z),.015)
b(walnut,6.75,.341,1.20,.828,.055,1.27,.027)
b(marble,6.75,.372,1.20,.794,.024,1.234,.011)
book(6.67,.386,1.45,.292,.20,.036,indigo,-.14)
book(6.68,.422,1.45,.241,.177,.02,clay,.04)
pot(ceramic,6.83,.388,.93,.079,.128)
for j in range(8):
    a=rng.random()*2*pi
    tip=(6.83+cos(a)*rng.uniform(.07,.18),.68+rng.random()*.25,.93+sin(a)*.13)
    tube(leaf,[(6.83,.49,.93),((tip[0]+6.83)*.5,.62,(tip[2]+.93)*.5),tip],.0023,7)
    for f in [.64,.84]:
        x=6.83+(tip[0]-6.83)*f;z=.93+(tip[2]-.93)*f;y=.49+(tip[1]-.49)*f
        ellipsoid(moss,(x,y,z),(.028,.004,.014),a,12,7)
# Media console, recessed speaker grilles, louvres and television.
select("HiFi")
b(deep,9.245,.24,1.12,.445,.147,2.84,.012)
b(walnut,9.235,.47,1.12,.482,.407,2.87,.012)
for i in range(68):b(quarter,8.985,.473,-.271+i*.0415,.020,.329,.018,.004)
for z in [.03,2.24]:
    b(black,9.18,.917,z,.212,.457,.236,.012)
    for y,sz in [(.840,.083),(1.015,.04)]:
        line(dark,(9.071,y,z),(9.058,y,z),sz)
        line(black,(9.057,y,z),(9.050,y,z),sz*.66)
b(black,9.399,1.420,1.13,.064,.980,1.713,.018)
for z in [.53,1.72]:tube(black,[(9.366,.949,z),(9.328,.779,z),(9.176,.687,z)],.014)
select("TVPicture")
panel("Television",[(9.361,.956,.294),(9.361,.956,1.967),(9.361,1.89,1.967),(9.361,1.89,.294)])
select("WallArt")
for z,w in [(-3.58,.65),(-2.74,.65)]:
    b(walnut,9.486,1.73,z,.057,.94,w+.07,.005)
    b(cream,9.450,1.73,z,.023,.90,w+.03)
    panel(print_mat,[(9.435,1.38,z-w*.42),(9.435,1.38,z+w*.42),(9.435,2.09,z+w*.42),(9.435,2.09,z-w*.42)])
select("LampFixtures")
# Paired spun brass pendants, an opal floor lamp and the bedroom ceiling fixture.
for x in [5.01,6.20]:
    lathe(black,x,-3.20,[(2.96,.069),(2.996,.069)])
    line(wire,(x,2.96,-3.20),(x,2.20,-3.20),.004)
    lathe(brass,x,-3.20,[(2.017,.210),(2.028,.211),(2.066,.192),(2.119,.137),(2.149,.077),(2.153,.033),(2.213,.025)])
    lathe("LitPendant",x,-3.20,[(2.012,.013),(2.015,.196),(2.020,.198)])
x,z=4.10,2.68
lathe(marble,x,z,[(.014,.216),(.031,.218),(.069,.207),(.078,.092)])
line(brass,(x,.07,z),(x,1.60,z),.014)
lathe(finish("FloorShade","e2d5b5",.92),x,z,[(1.35,.253),(1.357,.258),(1.697,.186),(1.707,.180),(1.697,.168),(1.359,.243)])
lathe("LitFloor",x,z,[(1.345,.012),(1.35,.238),(1.356,.238)])
lathe(brass,.05,.15,[(2.949,.19),(2.998,.19)])
lathe("LitBedroom",.05,.15,[(2.84,.08),(2.848,.152),(2.879,.203),(2.940,.212),(2.952,.191)])
for x,w in [(4.34,1.83),(7.07,.65),(7.62,.78),(8.28,.51)]:b("LitStrip",x,1.776,-5.185,w,.012,.028,.003)
for x in [5.0,8.16]:
    b(walnut,x,2.896,3.021,.035,.08,.23,.004)
tube(brass,[(4.01,2.86,3.028),(8.60,2.86,3.028)],.013)
# Side drapes have curved hems, changing folds, stitched selvages and real rear faces.
for start,w in [(4.025,.72),(7.96,.62)]:
    rows=[]
    for j in range(15):
        v=j/14;row=[]
        for i in range(85):
            u=i/84;a=u*9*pi*2
            row.append((start+u*w+.026*sin(pi*v)*cos(a),.08+v*2.74+.022*(1-v)**5*sin(a),2.951+.062*cos(a+.29*sin(4*v+2*u))*(1.24-.22*v)))
        rows.append(row)
    loft(linen,rows,False,False)
# Wall plates and physical rocker links. Models get separate origins for rotation.
for key,x,z,side in [("Bedroom",3.159,-.42,-1),("Pendant",3.359,-1.92,1),("Floor",3.359,-.34,1),("Strip",7.028,-5.466,0)]:
    select("Face"+key)
    y=1.23
    if side:
        b(cream,x,y,z,.015,.127,.086,.005)
        select("Rocker"+key,(x+side*.012,y,z))
        b(ceramic,x+side*.012,y,z,.014,.078,.046,.002)
    else:
        b(cream,x,y,z,.094,.118,.016,.005)
        select("Rocker"+key,(x,y,z+.012))
        b(ceramic,x,y,z+.012,.05,.069,.016,.002)
from model_balcony import build as balcony
balcony()
from model_oven import build
build()
from model_living import dress
dress()
from model_bath import bathroom
bathroom()
if __name__=="__main__":export(OUT/"house.glb")
