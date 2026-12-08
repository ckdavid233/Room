"""Developer-only helper to recreate the baked kitchen spray. Standard library only."""
import argparse
import pathlib

def make_scene(repo, output):
    import json
    import math
    import pathlib
    import struct
    root=output
    root.mkdir(parents=True,exist_ok=True)
    with (repo/'native/home/house.glb').open("rb") as source:
        source.seek(12)
        length,_=struct.unpack("<II",source.read(8))
        model=json.loads(source.read(length))
        length,_=struct.unpack("<II",source.read(8))
        raw=source.read(length)
    def read_accessor(index, schema, stride):
        a=model["accessors"][index]
        view=model["bufferViews"][a["bufferView"]]
        start=view.get("byteOffset",0)+a.get("byteOffset",0)
        return [struct.unpack_from(schema,raw,start+i*view.get("byteStride",stride)) for i in range(a["count"])]
    p=next(n for n in model["nodes"] if n["name"]=="MealPlate")
    vertices=[]
    weld={}
    faces=[]
    for part in model["meshes"][p["mesh"]]["primitives"]:
        lookup=[]
        for v in read_accessor(part["attributes"]["POSITION"],"<3f",12):
            key=tuple(round(x,7) for x in v)
            if key not in weld:
                weld[key]=len(vertices)+1
                vertices.append(key)
            lookup.append(weld[key])
        index_acc=model["accessors"][part["indices"]]
        code,n={5125:("<I",4),5123:("<H",2),5121:("<B",1)}[index_acc["componentType"]]
        ids=[lookup[i[0]] for i in read_accessor(part["indices"],code,n)]
        faces.extend(t for t in zip(ids[::3],ids[1::3],ids[2::3]) if len(set(t))==3)
    plate=root/"room-plate.obj"
    plate.write_text("".join("v %f %f %f\n"%v for v in vertices)+"".join("f %d %d %d\n"%t for t in faces),encoding="ascii")
    base={
        "Configuration":{"pause":False,"particleRadius":.0017,"simulationMethod":4,
             "gravitation":[0,-9.81,0],"timeStepSize":.0009,"cflMethod":1,"cflMaxTimeStepSize":.002,
             "numberOfStepsPerRenderUpdate":2,"boundaryHandlingMethod":2,"dataExportFPS":60,
             "enableVTKExport":True,"particleAttributes":"velocity;id",
             "DFSPH":{"minIterations":2,"maxIterations":35,"maxIterationsV":35,"maxError":.05,"maxErrorV":.1}},
        "Materials":[{"id":"Fluid","density0":1000,"maxEmitterParticles":3500,
            "viscosityMethod":1,"Standard viscosity":{"viscosity":.0025}}],
        "RigidBodies":[{"geometryFile":str(plate),"isDynamic":False,"mapResolution":[72,16,72]}],
        "Emitters":[{"id":"Fluid","width":3,"translation":[0,.375,-.039],
            "rotationAxis":[0,0,1],"rotationAngle":-math.pi/2,"velocity":.55,
            "emitStartTime":0,"emitEndTime":.28,"type":1}],
    }
    (root/"RoomPlateJet.json").write_text(json.dumps(base,indent=2),encoding="ascii")
    print(f"Exported authentic plate: {len(vertices)} vertices, {len(faces)} triangles.")

def compact(output):
    import base64, itertools, math, pathlib, re, struct
    root=output
    frames=[]
    for file in sorted((root/"plate-v2").rglob("*.vtk"),key=lambda p:int(p.stem.rsplit("_",1)[1])):
        b=file.read_bytes()
        m=re.search(rb"POINTS (\d+) float\r?\n",b)
        n=int(m.group(1))
        p=list(struct.iter_unpack(">3f",b[m.end():m.end()+n*12]))
        m=re.search(rb"LOOKUP_TABLE id_table\r?\n",b)
        ids=struct.unpack_from(f">{n}I",b,m.end())
        frames.append(dict(zip(ids,p)))
    fits=[]
    for particle in set().union(*frames):
        points=[f.get(particle) for f in frames]
        hit=next((i for i,p in enumerate(points) if p and p[1]<.009 and math.hypot(p[0],p[2]+.039)<.031),None)
        if hit is None or hit>23:
            continue
        # Keep only paths whose exit stays within the basin until meeting the floor.
        stop=next((i for i in range(hit,len(points)) if not points[i] or points[i][1]<-.016 or abs(points[i][0])>.17 or abs(points[i][2]+.039)>.178),len(points))
        if stop-hit<10:
            continue
        final=points[stop-1]
        az=(math.atan2(final[2]+.039,final[0])+math.tau)%math.tau
        travel=max(math.hypot(p[0],p[2]) for p in points[hit:stop])
        if travel<.107: continue
        fits.append((particle,az,travel,hit,stop,points))
    chosen=[]
    for group in range(11):
        left=math.tau*group/11
        right=math.tau*(group+1)/11
        pool=sorted([f for f in fits if left<=f[1]<right],key=lambda f:f[2],reverse=True)
        chosen.extend(pool[:2])
    if len(chosen)<22:
        chosen.extend([f for f in sorted(fits,key=lambda f:f[2],reverse=True) if f[0] not in {c[0] for c in chosen}][:22-len(chosen)])
    assert len(chosen)==22, len(chosen)
    rows=21
    samples=bytearray()
    for frame in range(rows):
        for _,_,_,hit,stop,points in chosen:
            i=min(hit+frame,stop-1)
            x,y,z=points[i]
            vis=0. if hit+frame>=stop else min(1.,(stop-hit-frame)/3)
            samples+=struct.pack("<4f",x/.73, y-.0038, (z+.039)/.73,vis)
    asset="""extends RefCounted
## Baked from the Room saucer using SPlisHSPlasH 3.0.0 (MIT).
## Data: 22 real particle paths, 60 Hz, resident surface coordinates; no native runtime dependency.
const WIDTH:=22
const FRAMES:=21
const DATA:="%s"

static func texture() -> ImageTexture:
	var image:=Image.create_from_data(WIDTH,FRAMES,false,Image.FORMAT_RGBAF,Marshalls.base64_to_raw(DATA))
	return ImageTexture.create_from_image(image)
"""%base64.b64encode(samples).decode("ascii")
    (root/"faucet_plate_sph.gd").write_text(asset,encoding="utf-8")
    print(f"{len(frames)} frames, {len(fits)} useful paths, {sum(c[2]>.138 for c in chosen)} of 22 cross the plate edge. {len(samples)} bytes (binary texture).")

def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("step",choices=("scene","compact"))
    ap.add_argument("--work",type=pathlib.Path,required=True)
    args=ap.parse_args()
    if args.step=="scene":
        make_scene(pathlib.Path(__file__).resolve().parents[1],args.work.resolve())
    else:
        compact(args.work.resolve())

if __name__=="__main__":
    main()
