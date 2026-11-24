"""Bake two compatible cloth poses with Verlet integration and distance constraints.

Coordinates are in metres relative to the bed centre in X. Stretch, shear and
short-range bending constraints preserve warp and weft lengths as gravity
draws the hems down a rounded mattress. The second pass settles a smaller
bouclé blanket on a height field sampled from the finished duvet surface.
"""
from pathlib import Path
import json
import numpy as np
from numba import njit
from scipy.interpolate import griddata
from scipy.ndimage import gaussian_filter
from scipy.spatial import cKDTree

OUT = Path(__file__).resolve().parents[1] / "public" / "bedding"
NX, NZ = 111, 90
GRID = 128
GX = np.linspace(-1.075, 1.075, GRID)
GZ = np.linspace(-2.7, -.34, GRID)
XX, ZZ = np.meshgrid(GX, GZ)

def graph(rows, columns, spacing_x, spacing_z, bending):
    ids = np.arange(rows * columns).reshape(rows, columns)
    pairs, lengths, stiffness = [], [], []
    for dx, dz, strength in [(1, 0, .97), (0, 1, .97), (1, 1, .69),
                              (-1, 1, .69), (2, 0, bending), (0, 2, bending),
                              (5, 0, .421*bending), (0, 5, .421*bending)]:
        a = ids[:rows-dz, max(-dx, 0):columns-max(dx, 0)].ravel()
        b = ids[dz:, max(dx, 0):columns-max(-dx, 0)].ravel()
        pairs.extend(np.stack([a, b], axis=-1))
        lengths.extend([np.hypot(dx*spacing_x, dz*spacing_z)] * len(a))
        stiffness.extend([strength] * len(a))
    order = np.random.default_rng(4966).permutation(len(pairs))
    return np.asarray(pairs)[order], np.asarray(lengths)[order], np.asarray(stiffness)[order]

@njit
def solve(p, pairs, rest, stiffness, surface, width, foot, t):
    old = p.copy()
    start = p.copy()
    contact = np.zeros(len(p), np.bool_)
    for frame in range(t):
        for i in range(len(p)):
            vx, vy, vz = (p[i] - old[i]) * .975
            old[i] = p[i]
            if contact[i]:
                vx *= .72
                vz *= .72
            p[i, 0] += vx
            p[i, 1] += vy - 9.81 * (.0125**2)
            p[i, 2] += vz
            contact[i] = False
        for iteration in range(7):
            for e in range(len(pairs)):
                a, b = pairs[e]
                dx = p[b, 0]-p[a, 0]
                dy = p[b, 1]-p[a, 1]
                dz = p[b, 2]-p[a, 2]
                length = max(1e-8, np.sqrt(dx*dx + dy*dy + dz*dz))
                scale = .5 * stiffness[e] * (1-rest[e]/length)
                p[a, 0] += dx*scale
                p[b, 0] -= dx*scale
                p[a, 1] += dy*scale
                p[b, 1] -= dy*scale
                p[a, 2] += dz*scale
                p[b, 2] -= dz*scale
            for i in range(len(p)):
                x, y, z = p[i]
                fx = min(126.999, max(0., (x+1.075)*127/2.15))
                fz = min(126.999, max(0., (z+2.7)*127/2.36))
                ix, iz = int(fx), int(fz)
                tx, tz = fx-ix, fz-iz
                s = ((1-tx)*surface[iz, ix]+tx*surface[iz, ix+1])*(1-tz)
                s += ((1-tx)*surface[iz+1, ix]+tx*surface[iz+1, ix+1])*tz
                # Signed distance to the union of the mattress and its soft upper fill.
                radius = .057
                qx = max(abs(x) - (width-radius), 0.)
                qz = max(z - (foot-radius), -2.664+radius-z, 0.)
                qy = max(y - (s-radius), 0.)
                dist = np.sqrt(qx*qx + qz*qz + qy*qy)
                if dist < radius:
                    contact[i] = True
                    if dist < 1e-7:
                        p[i, 1] = s
                    else:
                        force = (radius-dist)/dist
                        p[i, 0] += np.sign(x)*qx*force
                        p[i, 1] += qy*force
                        p[i, 2] += (1 if z > -1.5 else -1)*qz*force
                if abs(start[i, 0]) < width-.10 and start[i, 2] < foot-.11 and y > s-.012:
                    # Static friction holds the interior on the mattress while its hems hang free.
                    p[i, 0] += .018 * (start[i, 0]-p[i, 0])
                    p[i, 2] += .018 * (start[i, 2]-p[i, 2])
                # The timber rail sits proud of the mattress below its soft edge.
                # Keep deep folds outside the rail instead of allowing the hem
                # to disappear through the wood.
                rx, ry, rz = abs(p[i,0]), p[i,1], p[i,2]
                if .19 < ry < .414 and rx < 1.028 and -.445 < rz < -.383:
                    p[i,2] = -.383
                elif .19 < ry < .414 and .91 < rx < 1.028 and rz <= -.383:
                    p[i,0] = np.sign(p[i,0])*1.028
                p[i, 1] = max(.118, p[i, 1])
    return p

def main_pose(tidy):
    u, v = np.meshgrid(np.linspace(-1, 1, NX), np.linspace(0, 1, NZ))
    # Leave extra cloth under the sleeper's hand and pull the opposite corner
    # toward the foot. Slack becomes localized folds rather than a periodic wave.
    slack = np.exp(-((u+.25)/.54)**2 - ((v-.19)/.29)**2)
    head = -2.205 + (.061 + .225*np.exp(-((u+.37)/.51)**2))*(1-tidy)
    x = u*(1.118 + .014*tidy) + .048*(1-tidy)*slack
    z = head + (-.255-head)*v + .030*u*(1-v)
    y = .78 + .008*np.sin(13*u+9*v) + .116*(1-tidy)*slack
    # Feather fill supports a small number of asymmetric ridges under the cover.
    surface = .674 + .018*np.exp(-((XX+.07)/.69)**2 - ((ZZ+1.4)/.83)**2)
    wrinkles = [(-.51,-1.65,.091,.34,.049,-.82), (.22,-1.89,.072,.41,.054,.56),
                (.46,-1.02,.050,.28,.045,-.48), (-.56,-.77,.045,.22,.037,.67),
                (-.10,-1.50,.058,.26,.057,.39), (.75,-1.32,.045,.25,.03,.85)]
    for cx,cz,h,long,short,angle in wrinkles:
        dx, dz = XX-cx, ZZ-cz
        a = dx*np.cos(angle)+dz*np.sin(angle)
        b = -dx*np.sin(angle)+dz*np.cos(angle) + .04*np.sin(7*a)
        surface += h*(1-.60*tidy)*np.exp(-(a/long)**2 - (b/short)**2)
    p = np.stack([x,y,z],axis=-1).reshape(-1,3)
    grid = graph(NZ,NX,2.295/(NX-1),1.985/(NZ-1),.50)
    result = solve(p,*grid,surface,.985,-.407,101).reshape(NZ,NX,3)
    return gaussian_filter(result, [.78,.78,0], mode="nearest")

def blanket_pose(tidy, duvet):
    u, v = np.meshgrid(np.linspace(-.5,.5,77),np.linspace(-.5,.5,60))
    a = -.19 + .075*tidy
    x = .30 + u*1.57*np.cos(a) + v*.78*np.sin(a)
    z = -.64 - u*1.57*np.sin(a) + v*.78*np.cos(a)
    p = np.stack([x, .818 + .017*np.sin(9*u + 4*v), z],axis=-1).reshape(-1,3)
    points=duvet.reshape(-1,3)
    top=points[points[:,1]>.63]
    support=griddata(top[:,[0,2]],top[:,1],(XX,ZZ),method='linear')
    nearest=griddata(top[:,[0,2]],top[:,1],(XX,ZZ),method='nearest')
    support=gaussian_filter(np.where(np.isfinite(support),support,nearest),.55)+.014
    grid=graph(60,77,1.655/76,.835/59,.10)
    result=solve(p,*grid,support,1.023,-.374,91).reshape(60,77,3)
    result=gaussian_filter(result, [.63,.63,0], mode="nearest")
    # A height field alone cannot represent the vertical face of an overhang.
    # Project the end blanket onto the actual outer side and foot of the duvet.
    verts=result.reshape(-1,3)
    for outward, other, near in [(2,0,-.57),(0,2,.85)]:
        rim=points[(points[:,outward]>near)&(points[:,1]<.66)]
        tree=cKDTree(rim[:,[1,other]])
        candidates=np.flatnonzero((verts[:,outward]>near)&(verts[:,1]<.66))
        for i,ids in zip(candidates,tree.query_ball_point(verts[candidates][:,[1,other]],r=.037)):
            if len(ids):
                verts[i,outward]=max(verts[i,outward],np.max(rim[ids,outward])+.014)
    return gaussian_filter(result, [.56,.56,0], mode="nearest")

if __name__ == "__main__":
    OUT.mkdir(parents=True,exist_ok=True)
    layers={"duvet":[],"throw":[]}
    for tidy in [0,1]:
        duvet=main_pose(tidy)
        layers["duvet"].append(duvet)
        layers["throw"].append(blanket_pose(tidy,duvet))
    info = {}
    data = bytearray()
    for name, poses in layers.items():
        rows, cols, _ = poses[0].shape
        info[name]={"rows":rows,"cols":cols,"offset":len(data)//4}
        data.extend(np.asarray(poses,dtype="<f4").tobytes())
    (OUT/"drape.f32").write_bytes(data)
    (OUT/"drape.json").write_text(json.dumps(info),encoding="utf8")
