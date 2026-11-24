"""Trace short contact rays against immutable surfaces of the home's glTF."""
from pathlib import Path
import subprocess,sys,tempfile
import numpy as np
import model_home
from home_mesh import parts,origins
from model_living import dress
ROOT=Path(__file__).resolve().parents[1]
dynamic={"PocketLeaf","BathLeaf","FridgeLeaf","LoggiaDoor","RunningWater","PanEgg","ServedEgg","CounterEgg","MealPlate","MixingBowl","Remote"}
if __name__=="__main__":
    triangles=[]
    for key,surfs in parts.items():
        if key in dynamic:continue
        for m,arr in surfs.items():
            if m in ("Kilim","Television") or m.startswith("Lit"):continue
            p=np.concatenate(arr[0])+origins[key];ids=np.concatenate(arr[3]);tri=p[ids]
            # Only shapes capable of reaching a floor ray within 1.05 m.
            triangles.append(tri[tri[:,:,1].min(1)<1.12])
    with tempfile.NamedTemporaryFile(suffix='.tri',delete=False) as f:
        np.concatenate(triangles).astype('<f4').tofile(f)
        path=Path(f.name)
    try:subprocess.run([sys.executable,str(ROOT/'tools/bake_contacts.py'),str(path),'--house'],check=True)
    finally:path.unlink(missing_ok=True)
