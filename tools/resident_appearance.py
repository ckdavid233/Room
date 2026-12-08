"""Sculpt and surface the original coastal resident before clothing fitting."""
from pathlib import Path
import json

import numpy as np
from PIL import Image
from scipy.interpolate import RBFInterpolator
from scipy.ndimage import gaussian_filter, map_coordinates


def bell(value, center, width):
    return np.exp(-((value-center)/width)**2)


def sculpt(vertices):
    metres = (vertices - np.array([0.,-8.58,0.]))*.1
    x,y,z = metres.T.copy()
    xx=np.abs(x)
    face = np.clip((z-.012)/.085,0.,1.)*np.clip((y-1.440)/.057,0.,1.)
    jaw = bell(y,1.508,.036)*face
    cheek = bell(y,1.571,.026)*bell(xx,.054,.022)*face
    nose = bell(xx,.007,.020)*bell(y,1.573,.030)*face
    mouth = bell(xx,0.,.035)*bell(y,1.536,.012)*face
    lower_face = bell(y,1.514,.053)*face
    torso = bell(y,1.351,.195)*np.clip((.52-xx)/.14,0.,1.)
    neck = bell(y,1.433,.056)*np.clip((.15-xx)/.09,0.,1.)
    metres[:,0] = x*(1.+.144*jaw+.037*cheek+.041*torso+.066*neck)
    metres[:,0] += nose*.0019
    metres[:,1] = y-.012*lower_face-.0015*bell(y,1.615,.018)*face-.29*(y-1.536)*mouth
    metres[:,2] = z+.0046*cheek+.0045*nose-.0065*mouth
    return metres*10.+np.array([0.,-8.58,0.])


def fitted_head(vertices, fit_path):
    if not Path(fit_path).is_file():
        return vertices,None
    fit=json.loads(Path(fit_path).read_text(encoding="utf-8"))
    positions=np.asarray(fit["points"])
    offset=np.asarray(fit["offsets"])
    # Fixed points constrain the back of the skull and the transition at the
    # neck. Eye and mouth boundaries stay connected during the solve.
    fixed=np.array([[x,y,z] for x in [-.106,0.,.106]
                    for y in [1.444,1.54,1.64,1.733]
                    for z in [-.055,.030]],dtype=float)
    positions=np.concatenate([positions,fixed])
    offset=np.concatenate([offset,np.zeros_like(fixed)])
    center=np.array([0.,1.582,.091])
    transform=RBFInterpolator((positions-center)/.1,offset,
                              smoothing=.00068,kernel="thin_plate_spline",neighbors=44)
    conversion=np.array([0.,-8.58,0.])
    result=(vertices-conversion)*.1
    at=result[:,1]>1.417
    local=result[at]
    displacement=transform((local-center)/.1)
    skin_front=np.clip((local[:,2]+.012)/.085,0.,1.)
    neck=np.clip((local[:,1]-1.425)/.060,0.,1.)
    height=np.clip((1.766-local[:,1])/.041,0.,1.)
    amplitude=(skin_front*neck*height)[:,None]
    result[at]+=amplitude*np.clip(displacement,[-.028,-.024,-.021],[.028,.024,.023])
    return result*10.+conversion,fit


def skin_palette(rgb):
    values=np.asarray(rgb,dtype=np.float32)
    return np.clip(values*np.array([.87,.825,.777],dtype=np.float32)+np.array([1.0,0.5,0.]),0.,255.)


def cloth_grade(image):
    rgb=np.asarray(image,dtype=np.float32)
    height,width=rgb.shape[:2]
    yy,xx=np.mgrid[:height,:width]
    u,v=xx/width,yy/height
    value=rgb @ np.array([.2126,.7152,.0722])
    shirt=((u>.831)&(v>.24)&(v<.56))|((u>.54)&(u<.67)&(v<.307))|((u<.158)&(v>.10)&(v<.221))|((u>.60)&(u<.80)&(v>.55)&(v<.64))
    denim=(v>.541)&(u<.649)&(rgb[:,:,2]-rgb[:,:,0]>12.)
    upper=(value>15.)&~shirt&~denim&(v<.94)
    tint=np.array([52.,59.,70.])
    amount=np.clip((value/67.)**.79,.36,1.54)
    rgb[upper]=(tint*amount[:,:,None])[upper]
    if shirt.any():
        weave=.91+.12*(gaussian_filter(value,1.1)/max(float(np.median(value[shirt])),1.)-.56)
        heather=(np.sin(xx*.91+yy*1.28)+np.sin(xx*2.2-yy*.64))*.95
        rgb[shirt]=np.stack([weave*44.+heather,weave*45.+heather,weave*47.+heather],axis=-1)[shirt]
    rgb[denim]*=np.array([.83,.82,.82])
    rgb[value<8.]=0.
    return Image.fromarray(np.uint8(np.clip(rgb,0.,255.)))


def uv_anatomy(shape, vertices, texture_uv, faces, face_uv):
    rows,cols=shape
    atlas=np.full((rows,cols,3),np.nan,dtype=np.float32)
    for indices, texture in zip(faces,face_uv):
        points=vertices[indices]
        if points[:,1].max()<1.419 or points[:,1].min()>1.735 or points[:,2].max()<.035:
            continue
        uv=np.asarray([texture_uv[i] for i in texture])
        pixels=np.column_stack((uv[:,0]*(cols-1),(1.-uv[:,1])*(rows-1)))
        for j in range(1,len(indices)-1):
            p,q,r=pixels[[0,j,j+1]]
            basis=np.column_stack((q-p,r-p))
            if abs(np.linalg.det(basis))<1e-6:continue
            x0,y0=np.maximum(np.floor(np.min([p,q,r],axis=0)).astype(int),[0,0])
            x1,y1=np.minimum(np.ceil(np.max([p,q,r],axis=0)).astype(int)+1,[cols,rows])
            yy,xx=np.mgrid[y0:y1,x0:x1]
            values=(np.column_stack((xx.ravel(),yy.ravel()))-p)@np.linalg.inv(basis).T
            valid=(values>=-.015).all(axis=1)&(values.sum(axis=1)<1.015)
            coords=points[[0,j,j+1]]
            position=coords[0]+values[valid]@(coords[1:]-coords[0])
            atlas[yy.ravel()[valid],xx.ravel()[valid]]=position
    return atlas


def hair_finish(image, vertices, texture_uv, faces, face_uv, reference_path, fit):
    if not fit or not Path(reference_path).is_file():
        return image
    rgba=np.asarray(image,dtype=np.float32)
    anatomy=uv_anatomy(rgba.shape[:2],vertices,texture_uv,faces,face_uv)
    good=np.isfinite(anatomy[:,:,0])
    x,y,z=np.nan_to_num(anatomy).transpose(2,0,1)
    reference=Image.open(reference_path).convert("RGB")
    width=round(reference.width/3)
    front=np.asarray(reference.crop((0,0,width,reference.height)),dtype=np.float32)
    three_quarter=np.asarray(reference.crop((width,0,2*width,reference.height)),dtype=np.float32)
    xy=np.stack([x,y],axis=-1)-np.asarray(fit["front_origin"])
    fx,fy=np.moveaxis(xy@np.asarray(fit["front_inverse"]),-1,0)
    xyz=np.stack([x,y,z-fit["bridge_depth"],np.ones_like(x)],axis=-1)
    qx,qy=np.moveaxis(xyz@np.asarray(fit["angled_project"]),-1,0)
    def exposed(panel,xx,yy):
        value=panel@np.array([.2126,.7152,.0722])
        sampled=map_coordinates(value,[yy,xx],order=1,mode="nearest")
        patch=map_coordinates(gaussian_filter(value,12.),[yy,xx],order=1,mode="nearest")
        texture=np.clip((sampled+12.)/(patch+12.),.63,1.52)
        coverage=np.clip((87.-sampled)/43.,0.,1.)*(yy>4.)*(yy<228.)
        return texture,coverage
    a,covera=exposed(front,fx,fy)
    b,coverb=exposed(three_quarter,qx,qy)
    side=np.clip((-x-.012)/.057,0.,.68)
    weight=good*np.clip((y-1.615)/.081,0.,1.)*np.clip((z-.020)/.111,0.,1.)
    tint=1.+weight*((1.-side)*(a-1.)*covera+side*(b-1.)*coverb)*.74
    rgba[:,:,:3]*=tint[:,:,None]
    return Image.fromarray(np.uint8(np.clip(rgba,0.,255.)))


def skin_finish(base, vertices, texture_uv, faces, face_uv, reference_path, roughness_path, fit=None):
    rgb=skin_palette(base)
    anatomy=uv_anatomy(rgb.shape[:2],vertices,texture_uv,faces,face_uv)
    valid=np.isfinite(anatomy[:,:,0])
    x,y,z=np.nan_to_num(anatomy).transpose(2,0,1)
    xx=np.abs(x)
    front=np.clip((z-.052)/.047,0.,1.)
    jaw=bell(y,1.501,.030)*np.clip((1.546-y)/.024,0.,1.)*np.clip((.081-xx)/.044,0.,1.)
    mustache=bell(y,1.544,.0076)*np.clip((.039-xx)/.019,0.,1.)*np.clip((z-.128)/.017,0.,1.)
    sideburn=bell(xx,.069,.010)*bell(y,1.56,.033)*.49
    clear_lip=1.-bell(y,1.527,.009)*np.clip((.031-xx)/.016,0.,1.)
    region=(.72*jaw+.64*mustache+sideburn)*front*clear_lip*valid
    region=gaussian_filter(region,.8)
    rng=np.random.default_rng(1407)
    speckle=gaussian_filter(np.maximum(rng.normal(size=region.shape)-.76,0.),.58)
    shade=np.clip(region*(.115+speckle*.57),0.,.45)
    rgb=rgb*(1.-shade[:,:,None])+np.array([23.,20.,17.])*shade[:,:,None]
    if Path(reference_path).exists():
        # Transfer skin detail from the original design, while keeping lighting
        # out of the material and keeping the eyelid and lip texture registered.
        reference=Image.open(reference_path).convert("RGB")
        w,h=reference.size
        panel=np.asarray(reference.crop((0,0,round(w/3),h)),dtype=np.float32)
        luminance=panel @ np.array([.2126,.7152,.0722])
        detail=luminance-gaussian_filter(luminance,9.5)
        if fit:
            xy=np.stack([x,y],axis=-1)-np.asarray(fit["front_origin"])
            sx,sy=np.moveaxis(xy@np.asarray(fit["front_inverse"]),-1,0)
        else:
            sx=(313.+x*1990.)*(w/1774.)
            sy=np.interp(y,[1.47,1.488,1.525,1.559,1.598,1.619,1.674,1.73],
                         [510.,484.,393.,332.,257.,213.,149.,120.])*(h/887.)
        genuine=map_coordinates(detail,[sy,sx],order=1,mode="nearest")
        eyes=bell(y,1.601,.015)*bell(xx,.036,.033)
        nose_shadow=bell(y,1.553,.010)*bell(xx,.012,.025)
        lip=bell(y,1.524,.013)*bell(xx,0.,.036)
        skin_area=front*valid*bell(y,1.583,.082)*np.clip((.076-xx)/.024,0.,1.)
        weight=skin_area*(1.-eyes)*(1.-nose_shadow)*(1.-lip)
        projection=np.stack([map_coordinates(panel[:,:,i],[sy,sx],order=1,mode="nearest")
                             for i in range(3)],axis=-1)
        shade=map_coordinates(gaussian_filter(luminance,21.),[sy,sx],order=1,mode="nearest")
        correction=np.clip((128./np.maximum(shade,63.))**.46,.86,1.24)
        projection*=correction[:,:,None]
        if fit:
            coordinates=np.stack([x,y,z-float(fit["bridge_depth"]),np.ones_like(x)],axis=-1)
            qx,qy=np.moveaxis(coordinates@np.asarray(fit["angled_project"]),-1,0)
            side=np.asarray(reference.crop((round(w/3),0,2*round(w/3),h)),dtype=np.float32)
            side_sample=np.stack([map_coordinates(side[:,:,i],[qy,qx],order=1,mode="nearest")
                                  for i in range(3)],axis=-1)
            side_luma=side@np.array([.2126,.7152,.0722])
            side_shade=map_coordinates(gaussian_filter(side_luma,21.),[qy,qx],order=1,mode="nearest")
            side_sample*=np.clip((128./np.maximum(side_shade,63.))**.46,.86,1.24)[:,:,None]
            # One cheek is foreshortened in the angled image. Use the view
            # only to bring higher-frequency detail to the visible cheek.
            side_weight=np.clip((-x-.016)/.046,0.,.36)*np.clip((z-.058)/.048,0.,1.)
            projection=projection*(1.-side_weight[:,:,None])+side_sample*side_weight[:,:,None]
            semantic_range=np.clip((z-.073)/.054,0.,1.)*np.clip((.081-xx)/.02,0.,1.)
            weight=np.maximum(weight,.81*valid*semantic_range*(1.-eyes*.97)*(1.-nose_shadow*.88))
        transfer=(weight*(.82 if fit else .66))[:,:,None]
        rgb=rgb*(1.-transfer)+projection*transfer
        rgb+=np.clip(genuine,-15.,13.)[:,:,None]*weight[:,:,None]*.23
    lip_tint=(front*valid*bell(y,1.527,.012)*bell(xx,0.,.028)*.27)[:,:,None]
    neutral=np.sum(rgb*np.array([.2126,.7152,.0722]),axis=2)
    rgb=rgb*(1.-lip_tint)+(neutral[:,:,None]*np.array([1.16,.949,.89]))*lip_tint
    forehead=bell(y,1.650,.037)*bell(xx,0.,.066)*front
    nose=bell(y,1.570,.032)*bell(xx,0.,.023)*front
    lips=bell(y,1.526,.009)*bell(xx,0.,.030)*front
    cheek=bell(y,1.580,.064)*bell(xx,.052,.024)*front
    roughness=.61+valid*(.068*cheek+.077*region-.087*forehead-.126*nose-.105*lips)
    roughness+=gaussian_filter(rng.normal(0.,.012,size=region.shape),.76)
    Image.fromarray(np.uint8(np.clip(roughness,0.,1.)*255)).save(roughness_path,quality=94)
    return Image.fromarray(np.uint8(np.clip(rgb,0.,255.)))
