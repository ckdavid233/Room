"""Fit the Afterlight resident to the original front and three-quarter views.

Requires MediaPipe Tasks and a render from calibrate_resident_head.py.
Fit data stores metre-space deformations and image camera estimates, so normal
asset builds do not depend on the landmark detector.
"""
import argparse
import json
import os
from pathlib import Path

import mediapipe as mp
import numpy as np
from PIL import Image
from scipy.spatial import cKDTree

CENTER = 1.591
SPAN = .370
ROOT=Path(__file__).resolve().parents[1]
BASE = Path(os.environ["LOCALAPPDATA"]) / "AfterlightTools/face-fit"
ART = ROOT / "artwork/mirror"

OVAL=[10,338,297,332,284,251,389,356,454,323,361,288,397,365,379,378,400,377,152,
      148,176,149,150,136,172,58,132,93,234,127,162,21,54,103,67,109]
EYES=[33,7,163,144,145,153,154,155,133,173,157,158,159,160,161,246,
      263,249,390,373,374,380,381,382,362,398,384,385,386,387,388,466]
BROWS=[70,63,105,66,107,55,65,52,53,46,300,293,334,296,336,285,295,282,283,276]
MOUTH=[61,146,91,181,84,17,314,405,321,375,291,409,270,269,267,0,37,39,40,185,
       78,95,88,178,87,14,317,402,318,324,308,415,310,311,312,13,82,81,80,191]
NOSE_CHEEK=[168,6,197,195,5,4,1,19,94,2,164,0,129,98,101,49,48,64,102,97,
            326,327,331,279,278,294,305,328,425,205,206,207,203,423,422,427,411,
            111,187,192,213,214,215,345,447,416,435,436,424,117,118,119,120,121,
            128,47,126,142,330,329,346,347,348,349,350,357,277,355,371]
ANCHORS=[33,133,362,263,168,6,197,195]


def detect(detector, image):
    rgb=np.ascontiguousarray(np.asarray(image.convert("RGB")))
    result=detector.detect(mp.Image(image_format=mp.ImageFormat.SRGB,data=rgb))
    if not result.face_landmarks:
        raise RuntimeError("Face landmarks are unavailable for a calibration view")
    return np.array([[k.x*image.width,k.y*image.height,k.z*image.width]
                     for k in result.face_landmarks[0]],dtype=float)


def surface_depth(points, skin):
    vertex=np.asarray(skin["vertices"],dtype=float)
    indices=np.asarray([tuple((f[0],f[a],f[a+1])) for f in skin["faces"] for a in range(1,len(f)-1)])
    triangles=vertex[indices]
    triangles=triangles[(triangles[:,:,1].min(axis=1)>1.436)&(triangles[:,:,2].max(axis=1)>.033)]
    first,second,third=triangles.transpose(1,0,2)
    u=second-first
    v=third-first
    cross=u[:,0]*v[:,1]-u[:,1]*v[:,0]
    sane=np.abs(cross)>1.e-9
    depth=np.full(len(points),np.nan)
    search=cKDTree(vertex[(vertex[:,1]>1.436)&(vertex[:,2]>.048),:2])
    candidates=vertex[(vertex[:,1]>1.436)&(vertex[:,2]>.048)]
    for j,p in enumerate(points):
        t=p-first[:,:2]
        a=(t[:,0]*v[:,1]-t[:,1]*v[:,0])/np.where(sane,cross,1.)
        b=(u[:,0]*t[:,1]-u[:,1]*t[:,0])/np.where(sane,cross,1.)
        hits=sane&(a>-.001)&(b>-.001)&(a+b<1.001)
        if hits.any():
            depth[j]=max(first[hits,2]+a[hits]*u[hits,2]+b[hits]*v[hits,2])
        else:
            distance, nearest=search.query(p,k=3)
            if distance[0]<.012:
                depth[j]=np.average(candidates[nearest,2],weights=1./np.maximum(distance,.001))
    return depth


def similarity(source, target):
    source_mid=source.mean(axis=0)
    target_mid=target.mean(axis=0)
    a,b=source-source_mid,target-target_mid
    u,s,vt=np.linalg.svd(a.T@b)
    rotation=u@vt
    if np.linalg.det(rotation)<0:
        u[:,-1]*=-1.
        rotation=u@vt
    scale=s.sum()/np.square(a).sum()
    transform=rotation*scale
    return transform,target_mid-source_mid@transform


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--reference",type=Path,default=ART/"ResidentConcept.png")
    parser.add_argument("--output",type=Path,default=ART/"ResidentFit.json")
    args=parser.parse_args()
    source=Image.open(BASE/"head-fit-base.png")
    concept=Image.open(args.reference)
    panel=round(concept.width/3)
    front=concept.crop((0,0,panel,concept.height))
    three_quarter=concept.crop((panel,0,2*panel,concept.height))
    Options=mp.tasks.vision.FaceLandmarkerOptions
    options=Options(base_options=mp.tasks.BaseOptions(model_asset_path=str(BASE/"face_landmarker.task")),
                    num_faces=1,min_face_detection_confidence=.45,min_face_presence_confidence=.45)
    with mp.tasks.vision.FaceLandmarker.create_from_options(options) as detector:
        base=detect(detector,source)
        a=detect(detector,front)
        b=detect(detector,three_quarter)

    source_xy=np.column_stack(((base[:,0]/source.width-.5)*SPAN,
                               CENTER+(.5-base[:,1]/source.height)*SPAN))
    mp_source_z=-base[:,2]*SPAN/source.width
    mp_source_z-=mp_source_z[168]
    flip=np.diag([1.,-1.])
    matrix,bias=similarity(a[ANCHORS,:2]@flip,source_xy[ANCHORS])
    matrix=flip@matrix
    target_xy=a[:,:2]@matrix+bias
    scale=np.linalg.norm(matrix[0])
    mp_target_z=-a[:,2]*scale
    mp_target_z-=mp_target_z[168]
    calibrated=np.column_stack((target_xy,mp_target_z,np.ones(len(a))))
    trusted=sorted(set(EYES+BROWS+MOUTH+NOSE_CHEEK)-set(OVAL))
    angle_matrix=np.linalg.lstsq(calibrated[trusted],b[trusted,:2],rcond=None)[0]
    residual=b[:,:2]-calibrated@angle_matrix
    depth_weight=angle_matrix[2]
    projected_depth=residual@depth_weight/max(float(depth_weight@depth_weight),1.)

    src_root=BASE.parent/"MakeHuman-resident"/"resident-mesh.json"
    resident=json.loads(src_root.read_text(encoding="utf-8"))
    skin=next(p for p in resident["parts"] if p["name"]=="ResidentSkin")
    ids=sorted(set(OVAL+EYES+BROWS+MOUTH+NOSE_CHEEK))
    points_z=surface_depth(source_xy,skin)
    keep=np.isfinite(points_z)
    points=[]
    offsets=[]
    for i in ids:
        if not keep[i]:continue
        xyz=np.r_[source_xy[i],points_z[i]]
        if xyz[2]<.060 or xyz[1]<1.445:continue
        if points and np.min(np.linalg.norm(np.asarray(points)-xyz,axis=1))<.00145:continue
        shift=(target_xy[i]-source_xy[i])*.91
        depth=(mp_target_z[i]-mp_source_z[i])*.56+np.clip(projected_depth[i],-.016,.016)*.23
        depth*=.62 if i in OVAL else 1.
        points.append(xyz)
        offsets.append(np.clip(np.r_[shift,depth],[-.029,-.025,-.019],[.029,.025,.021]))

    if len(points)<130:
        raise RuntimeError(f"Only {len(points)} landmark-to-surface matches survived")
    inverse=np.linalg.inv(matrix)
    output={
        "source_image":args.reference.name, "source_landmarks":len(ids),
        "landmarks_matched":len(points),
        "points":np.round(points,7).tolist(),"offsets":np.round(offsets,7).tolist(),
        "front_inverse":inverse.round(7).tolist(),"front_origin":bias.round(7).tolist(),
        "angled_project":angle_matrix.round(7).tolist(),
        "bridge_depth":float(points_z[168]),
        "panel_width":panel,"reference_height":concept.height,
    }
    distances=np.linalg.norm(offsets,axis=1)
    if np.median(distances)>.020:
        raise RuntimeError("The frontal camera axes did not match the face")
    args.output.write_text(json.dumps(output,separators=(",",":")),encoding="utf-8")
    print("FIT",len(points),"landmarks, surface shift median / 95th in mm",
          np.round(np.percentile(distances,[50,95])*1000.,2),
          "angle reprojection RMS",round(np.sqrt(np.mean(residual[trusted]**2)),2),"px")
    print("Front origin / scale",np.round(bias,4),round(scale,6),"depth Z",points_z[168])


if __name__=="__main__":
    main()
