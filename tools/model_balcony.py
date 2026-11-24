"""A folding garden seat, mosaic breakfast table and portable brass lantern."""
from math import cos,sin,pi
from home_mesh import select,box,tube,lathe,finish,panel
def build():
    def b(m,x,y,z,w,h,d,r=0,t=0):box(m,(x,y,z),(w,h,d),r,t)
    select("GardenBreakfast")
    x,z=7.79,4.19
    lathe("Iron",x,z,[(.026,.195),(.041,.197),(.055,.173),(.095,.046),(.660,.026),(.685,.176)])
    lathe("Brass",x,z,[(.682,.326),(.695,.331),(.707,.329),(.71,.324)])
    lathe("Bone",x,z,[(.704,.319),(.713,.319)])
    colours=["Glaze0","Glaze1","Glaze2","Glaze3","Glaze4"]
    # Individually fitted mosaic wedges leave fine joints in the glazed top.
    for j in range(4):
        lo=.040+j*.065;hi=lo+.062
        count=[8,12,18,24][j]
        for i in range(count):
            aa=(i+.024)*2*pi/count;bb=(i+.976)*2*pi/count
            verts=[(x+lo*cos(aa),.714,z-lo*sin(aa)),(x+hi*cos(aa),.714,z-hi*sin(aa)),(x+hi*cos(bb),.714,z-hi*sin(bb)),(x+lo*cos(bb),.714,z-lo*sin(bb))]
            panel(colours[(i+2*j)%5],verts)
    cx,cz=7.08,4.10
    for xx in [cx-.221,cx+.221]:
        tube("Iron",[(xx,.018,cz-.205),(xx,.445,cz+.173),(xx,.526,cz+.21)],.013)
        tube("Iron",[(xx,.019,cz+.21),(xx,.451,cz-.16),(xx,.864,cz-.287)],.013)
        tube("Brass",[(xx-.018,.268,cz),(xx+.018,.268,cz)],.019)
    for i in range(7):b("OutdoorOak",cx,.464,cz-.154+i*.048,.468,.038,.041,.006)
    for i in range(4):b("OutdoorOak",cx,.595+i*.064,cz-.211-i*.018,.46,.051,.028,.006)
    # Lantern sits near the rail, leaving the centre of the table free for a plate.
    x,z=7.98,4.29
    lathe("Brass",x,z,[(.717,.048),(.728,.05),(.740,.037),(.758,.033)])
    bulb=finish("LitLantern","f2c68f",.29)
    lathe(bulb,x,z,[(.759,.018),(.77,.026),(.84,.023),(.853,.014)])
    lathe("Brass",x,z,[(.851,.044),(.863,.044),(.877,.021),(.888,.013)])
    for i in range(6):
        a=i*pi/3;dx,dz=cos(a),sin(a)
        tube("Brass",[(x+.029*dx,.752,z+.029*dz),(x+.041*dx,.793,z+.041*dz),(x+.037*dx,.85,z+.037*dz)],.002,7)
    tube("Iron",[(x-.032,.866,z),(x-.037,.909,z),(x-.022,.933,z),(x,.937,z),(x+.022,.931,z),(x+.037,.911,z),(x+.032,.865,z)],.0023,8)
