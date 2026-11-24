"""A cast brass letter slot, catch basket and folded airmail on the room door."""
import bpy,sys,math
from pathlib import Path
root=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(root/'tools'))
from blender_parts import material,box,cylinder,rod,path,label,mesh,group
art=root/'artwork/post';out=root/'native/post'
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
brass=material('Patinated brass',(.40,.27,.125),.39,.78)
bright=material('Polished rim',(.58,.37,.14),.27,.83)
black=material('Oxidised guide',(.037,.032,.022),.76,.20)
paper=material('Cream wove paper',(.73,.66,.48),.89)
ink=material('Gummed seam',(.48,.41,.28),.93)
letter=material('Printed airmail envelope',(1,1,1),.89,image=art/'envelope.jpg')
casting=material('Lettered lid',(.95,.92,.83),.49,.50,art/'lettres.jpg')
# Separate rail pieces leave an unobstructed black slot behind the sprung flap.
box('Dark throat',(0,-.001,.056),(.277,.006,.049),black,.005)
for x in [-.149,.149]:
    box('Cast return',(x,-.008,.056),(.032,.018,.091),brass,.009)
for z in [.019,.092]:
    box('Framed surround',(0,-.008,z),(.313,.017,.018),brass,.004)
for x in [-.145,.145]:
    for z in [.035,.078]:
        cylinder('Domed brass screw',(x,-.018,z),.0042,.0032,bright,'Y',.001,30)
        slit=box('Slotted screw',(x,-.0198,z),(.0051,.0004,.0010),black,.0002);slit.rotation_euler.y=(-.51 if z>.05 else .30)
lid=[box('Mail flap',(0,-.022,.056),(.268,.006,.047),bright,.0037),
     label('Lid legend',0,-.0253,.056,.261,.044,casting,'front')]
for x in [-.119,-.041,.041,.119]:
    lid.append(cylinder('Hinge knuckle',(x,-.017,.081),.0042,.035,brass,'X',.0006,32))
group('MailFlap',lid,(0,-.017,.081))
cylinder('Continuous hinge pin',(0,-.017,.081),.0023,.273,black,'X',.0004,32)
# Captive wire basket, rectangular wire rounded into continuous U forms.
for x in [-.122,-.097,-.072,-.047,-.022,.003,.028,.053,.078,.103,.126]:
    path('Woven wire stay',[(x,-.018,-.039),(x,-.033,-.128),(x,-.047,-.141),(x,-.087,-.138),(x,-.100,-.121),(x,-.118,-.064)],.0015,brass)
for y,z in [(-.116,-.064),(-.108,-.088),(-.101,-.115),(-.040,-.140),(-.020,-.045)]:
    path('Basket rim',[(-.134,y+.008,z),(-.126,y,z),(0,y-.001,z),(.126,y,z),(.134,y+.008,z)],.0021,bright)
for x in [-.132,.132]:
    path('Return wire',[(x,-.017,-.038),(x,-.024,-.111),(x,-.043,-.138),(x,-.092,-.138),(x,-.114,-.098),(x,-.115,-.062)],.0021,bright)
    box('Attachment lug',(x,-.008,-.040),(.017,.012,.027),brass,.003)
    cylinder('Screw head',(x,-.016,-.040),.003,.003,bright,'Y',.0005)
# The envelope has a lifted pointed flap and an actual folded seam on its back.
envelope=[box('Air mail',(0,0,0),(.211,.0028,.124),paper,.0011),
          label('Air mail front',0,-.00152,0,.208,.121,letter,'front')]
envelope.append(mesh('Humped folded flap',[(-.104,.0016,.060),(.104,.0016,.060),(.005,.0035,-.006),(-.005,.0035,-.006)],[(0,1,2,3)],paper))
for x in [-.102,.102]:
    envelope.append(rod('Envelope fold',(x,.0017,.059),(0,.0035,-.006),.00042,ink))
group('Airmail',envelope)
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(art/'DoorLetters.blend'))
group('BasketAndSlot',[o for o in bpy.context.scene.objects if o.type in {'MESH','CURVE'} and o.name not in {'Airmail','MailFlap'}])
bpy.ops.export_scene.gltf(filepath=str(out/'door-mail.glb'),export_format='GLB',export_yup=True,export_apply=True)
