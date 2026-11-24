"""Loggia, library, wool throw and household objects for the south-facing room."""
from math import sin,cos,pi
import numpy as np
import random
from home_mesh import select,box,loft,lathe,tube,panel,ellipsoid,finish
def dress():
    rng=random.Random(43)
    def b(m,x,y,z,w,h,d,r=0,t=0):box(m,(x,y,z),(w,h,d),r,t)
    sage=finish("CottonThrow","a5aa91",.94)
    rust=finish("RustStripe","ad7253",.91)
    fern=finish("Laurel","4d6349",.75)
    mint=finish("SageLeaf","82957a",.79)
    clay=finish("Terracotta","ad6e4a",.79)
    weathered=finish("OutdoorOak","aa9c86",.72)
    select("Loggia")
    for i in range(26):b(weathered,3.57+i*.214,-.047,3.998,.208,.088,1.72,.004)
    b("Chalk",6.25,-.123,3.998,5.78,.109,1.78)
    for x in [3.49,9.0]:
        b("Chalk",x,.394,4.04,.13,.80,1.77,.008)
        b("Marble",x,.802,4.03,.16,.027,1.81,.005)
    b("Chalk",6.245,.249,4.874,5.62,.51,.125,.006)
    b("Marble",6.245,.515,4.874,5.64,.026,.157,.004)
    for x in np.linspace(3.50,9.,26):b("Iron",x,.789,4.873,.019,.542,.025,.002)
    b("SmokedOak",6.25,1.08,4.873,5.59,.053,.072,.009)
    # Angled roof battens cast a pattern across the sill at lower sun angles.
    for x in [3.53,8.96]:
        b("SmokedOak",x,2.93,3.96,.068,.11,1.77,.004)
    b("SmokedOak",6.25,2.91,4.80,5.54,.11,.081,.004)
    for i in range(24):b(weathered,3.57+i*.233,2.98,3.99,.064,.080,1.73,.005)
    # A low reading stool and a gardener's clay pots on the loggia.
    for x,z,r,h in [(3.90,4.26,.179,.31),(4.32,4.48,.121,.21),(8.60,4.47,.159,.29)]:
        lathe(clay,x,z,[(.009,r*.66),(.035,r*.68),(h*.86,r*.96),(h*.88,r*1.03),(h,r*1.02),(h+.003,r*.92),(h*.91,r*.88),(h*.83,.002)])
        lathe("Shadow",x,z,[(h*.88,r*.87),(h*.90,r*.87)])
        for j in range(8):
            a=j*2.399+rng.random()*.6;height=h+.23+rng.random()*.34
            tip=(x+cos(a)*.17,height,z+sin(a)*.18)
            tube("SmokedOak",[(x,h*.85,z),(x+cos(a)*.078,h+.17,z+sin(a)*.078),tip],.0034,7)
            for k in range(4):
                f=.33+k*.17
                xx=x+(tip[0]-x)*f; yy=h+(tip[1]-h)*f;zz=z+(tip[2]-z)*f
                offset=a+(-1 if k%2 else 1)*.76
                dx=cos(offset)*.09;dz=sin(offset)*.09
                points=[(xx,yy,zz),(xx+dx*.5-dz*.19,yy+.038,zz+dz*.5+dx*.19),(xx+dx,yy+.052,zz+dz),(xx+dx*.5+dz*.19,yy+.038,zz+dz*.5-dx*.19)]
                panel(fern if j%3 else mint,points);panel(fern if j%3 else mint,points[::-1])
    select("LoggiaDoor",(6.315,0,3.16))
    for x in [5.635,6.995]:b("Iron",x,1.118,3.16,.045,2.23,.050,.003)
    for y in [.046,2.218]:b("Iron",6.315,y,3.16,1.39,.055,.051,.003)
    tube("Brass",[(5.673,1.043,3.135),(5.673,1.043,3.09),(5.673,1.204,3.09),(5.673,1.204,3.135)],.009)
    glass=finish("LoggiaGlass","cbd8d4",.09)
    panel(glass,[(5.656,.075,3.16),(5.656,2.187,3.16),(6.974,2.187,3.16),(6.974,.075,3.16)])
    # Long low bookcase along the wall behind the sofa, art hung at eye level.
    select("LivingLibrary")
    for y in [.145,.451,.767]:b("Walnut",3.532,y,1.33,.397,.045,2.63,.006)
    for z in [.027,.903,1.78,2.632]:b("QuarterOak",3.529,.46,z,.394,.608,.033,.003)
    for z in np.arange(.16,2.53,.055):
        if 1.1<z<1.85 or .69<z<.89:continue
        w=rng.uniform(.026,.051);h=rng.uniform(.184,.262)
        m=rng.choice(["Ochre","Indigo","Fern","SmokedOak","Bone","Petrol"])
        b("BookPaper",3.544,.475+h*.5,z,.24,h-.007,w-.005)
        b(m,3.674,.475+h*.5,z,.014,h,w,.003)
        b("Brass",3.684,.50+h*.49,z,.002,.012,w*.69)
    for j in range(4):
        b("BookPaper",3.54,.173+j*.045,1.36,.239,.041,.47,.003)
        b(["Ochre","Fern","Indigo","Petrol"][j],3.672,.173+j*.045,1.36,.014,.042,.47,.001)
    # Single landscape in a narrow walnut gallery frame; paper border catches light.
    b("Walnut",3.381,1.74,1.42,.102,.899,1.46,.012)
    b("Bone",3.44,1.74,1.42,.018,.854,1.411)
    art=finish("GalleryPhoto","ffffff",.87)
    panel(art,[(3.455,1.408,2.026),(3.455,1.408,.814),(3.455,2.072,.814),(3.455,2.072,2.026)])
    for z,r,h in [(2.32,.102,.237),(2.51,.053,.15)]:
        lathe("Celadon",3.55,z,[(.795,r*.54),(.815,r*.62),(.795+h*.37,r),(.795+h*.67,r*.91),(.795+h*.84,r*.41),(.795+h,r*.39),(.795+h+.005,r*.30),(.795+h*.86,r*.31)])
    # Soft wool follows the sectional's end cushion, arm and outer drop.
    # The weaving changes colour inside the cloth surface, without floating decals.
    select("WovenThrow")
    march=[(4.39,.92),(4.43,.96),(4.51,.905),(4.54,.78),(4.57,.64),(4.66,.571),(4.82,.58),(4.99,.579),(5.139,.555),(5.231,.512),(5.275,.421),(5.278,.312),(5.291,.198)]
    for j in range(len(march)-1):
        for i in range(42):
            def pt(row,col):
                xx,yy=march[row];u=col/42
                a=u*10.6*pi+.32*row
                return (xx+.022*cos(a)*max(0,(row-8)/4),yy+.017*sin(a)*(1+.35*sin(row)),1.903+u*.516+.047*sin(row*.44)+.01*cos(a))
            panel(rust if i in [3,4,7,35,38,39] else sage,[pt(j,i),pt(j,i+1),pt(j+1,i+1),pt(j+1,i)],[(i/14,j/6),((i+1)/14,j/6),((i+1)/14,(j+1)/6),(i/14,(j+1)/6)])
    for k in range(43):
        x,y,z=pt(len(march)-1,k)
        tube(sage,[(x,y,z),(x+.003,y-.019,z+.003),(x+.005*sin(k),y-.035-.010*sin(k*.8),z+.005)],.0018,6)
    # Remote with individual rubber buttons.
    select("Remote")
    b("Iron",6.91,.401,1.22,.051,.025,.147,.009,.10)
    for i in range(3):
        for j in range(5):
            b("Ochre" if j==0 and i==0 else "Felt",6.895+i*.014,.416,1.17+.018*j,.010,.005,.011,.002)

    select("SwatchBook")
    b("Walnut",3.55,.803,.47,.235,.027,.35,.007)
    for i,mat in enumerate(["Saddle","Fern","Oatmeal","SmokedOak"]):
        b(mat,3.55,.829+i*.005,.40+i*.044,.171,.014,.112,.005)
    # Stoneware brewer, filter and enamel cup, all detachable-looking parts.
    select("CoffeeGear")
    lathe("Iron",5.25,-5.215,[(.920,.130),(.930,.138),(.942,.130)])
    tube("Wire",[(5.29,.930,-5.28),(5.34,.933,-5.43),(5.39,.965,-5.48),(5.39,1.12,-5.50)],.0045)
    lathe("Indigo",4.81,-5.18,[(.918,.043),(.925,.047),(1.010,.057),(1.018,.058),(1.021,.055),(1.012,.051),(.933,.040),(.932,.001)])
    tube("Indigo",[(4.85,1.001,-5.181),(4.889,1.001,-5.181),(4.899,.976,-5.181),(4.89,.955,-5.181),(4.856,.953,-5.181)],.007)
    for x in [4.72,4.90]:tube("Brass",[(x,.928,-5.25),(x,1.122,-5.25),(x,1.135,-5.223),(x,1.135,-5.16)],.005)
    lathe("Celadon",4.81,-5.18,[(1.113,.021),(1.127,.061),(1.135,.065),(1.139,.040),(1.221,.082),(1.227,.083),(1.228,.077),(1.148,.026),(1.134,.012)])
    for j in range(18):
        a=j*pi/9
        tube("Celadon",[(4.81+cos(a)*.035,1.145,-5.18+sin(a)*.035),(4.81+cos(a+.09)*.073,1.211,-5.18+sin(a+.09)*.073)],.002,7)
    select("CoffeeGrounds",(4.81,1.195,-5.18))
    lathe("SmokedOak",4.81,-5.18,[(1.195,.056),(1.202,.063),(1.204,.018)])
    select("CoffeeSurface",(4.81,.94,-5.18))
    coffee=finish("Coffee","492c18",.12)
    lathe(coffee,4.81,-5.18,[(.940,.049),(.942,.05)])
    select("CoffeePour")
    liquid=finish("Pour","cad2c7",.16)
    tube(liquid,[(4.805,1.355,-5.179),(4.807,1.30,-5.18),(4.812,1.213,-5.18)],.003,8)
