"""Recessed enamel oven with a real cavity, rack, glass leaf and thermostat."""
from math import pi,sin,cos
from home_mesh import select,box,tube,lathe,finish,panel
def build():
    def b(m,x,y,z,w,h,d,r=0):box(m,(x,y,z),(w,h,d),r)
    x,z=7.44,-4.886
    enamel=finish("OvenEnamel","394341",.29,.36)
    glass=finish("OvenGlass","53615e",.13)
    bulb=finish("LitOven","ffdca3",.22)
    select("OvenCavity")
    for dx in [-.326,.326]:
        b(enamel,x+dx,.485,-5.182,.028,.551,.573,.005)
        for y in [.314,.414,.522]:b("Brushed",x+dx*.942,y,-5.19,.014,.012,.435,.002)
    for y in [.211,.738]:b(enamel,x,y,-5.181,.654,.026,.569,.004)
    b(enamel,x,.476,-5.452,.654,.514,.03,.007)
    for i in range(13):
        angle=i*2*pi/13
        tube("Iron",[(x+cos(angle)*.038,.512+sin(angle)*.038,-5.43),(x+cos(angle+.18)*.102,.512+sin(angle+.18)*.102,-5.426)],.0027,8)
    # A front-to-back rack and an enamel roasting tray.
    for i in range(17):
        xx=x-.28+i*.035
        tube("Chrome",[(xx,.378,-5.385),(xx,.378,-4.981)],.0033,8)
    for zz in [-5.38,-4.98]:tube("Chrome",[(x-.296,.378,zz),(x+.296,.378,zz)],.0045,8)
    b("Iron",x,.393,-5.17,.472,.020,.309,.009)
    for zz in [-5.323,-5.017]:b("Brushed",x,.404,zz,.471,.020,.007,.003)
    b(bulb,x+.284,.65,-5.348,.049,.075,.033,.008)
    b("Brushed",x,.798,-4.907,.693,.112,.062,.006)
    b("Obsidian",x,.802,-4.869,.224,.059,.011,.003)
    for xx in [x-.234,x+.235]:
        tube("Shadow",[(xx,.800,-4.881),(xx,.800,-4.864)],.034,28)
        tube("Brushed",[(xx,.800,-4.866),(xx,.800,-4.833)],.029,28)
    select("OvenDial",(x-.234,.800,-4.831))
    b("Bone",x-.234,.817,-4.829,.005,.014,.003,.001)
    select("OvenLeaf",(x,.224,z))
    for dx in [-.303,.303]:b("Iron",x+dx,.48,z,.082,.506,.046,.006)
    for y,h in [(.253,.062),(.68,.104)]:b("Iron",x,y,z,.68,h,.046,.006)
    # Both surfaces are thin to preserve cabinet shadows in the RT acceleration structure.
    panel(glass,[(x-.269,.284,z+.009),(x+.269,.284,z+.009),(x+.269,.633,z+.009),(x-.269,.633,z+.009)])
    for dx in [-.228,.228]:b("Brushed",x+dx,.681,z+.026,.023,.026,.064,.004)
    tube("Brushed",[(x-.284,.682,z+.061),(x+.284,.682,z+.061)],.012,20)
