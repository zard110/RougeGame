"""Run: python tools/art/check_hud.py h0 h1 h5
Each path is a PNG or output directory for an otherwise identical --capture=hud
--flasks=0, 1, 5 fixture. Reports pixel differences and verifies neighboring
labels and cooldown pixels, including the separator and cooldown string.
"""
from itertools import combinations
from pathlib import Path
import argparse
import json
from PIL import Image, ImageChops

parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument("screens",nargs=3,type=Path,metavar="PNG_OR_DIR")
args=parser.parse_args()
frames=[]
for path in args.screens:
    with Image.open(path/"frame00000.png" if path.is_dir() else path) as im:
        frames.append(im.convert("RGB"))

def verify(ok,reason):
    if not ok:
        raise SystemExit("HUD_FAILED "+reason)

w,h=frames[0].size
verify(all(im.size==(w,h) for im in frames),"different resolutions")
scale=min(w/1280,h/720)
def box(x,y,u,v):
    return tuple(round((p-center)*scale+offset) for p,center,offset in (
        (x,640,w/2),(y,360,h/2),(u,640,w/2),(v,360,h/2)))

count=box(1180,662,1206,697)
cooldown=box(1214,666,1255,692)
neighbor=box(1037,660,1180,698)
panel=box(1027,654,1265,708)
def lit(frame,region):
    return sum(1 for r,g,b in frame.crop(region).get_flattened_data() if r>196 and g>144 and b<180) if hasattr(Image.Image,"get_flattened_data") else sum(1 for r,g,b in frame.crop(region).getdata() if r>196 and g>144 and b<180)
for frame in frames:
    verify(lit(frame,count)>=12*scale**2,"missing count")
    verify(lit(frame,cooldown)>=18*scale**2,"missing cooldown")
report={"resolution":[w,h],"count":count,"cooldown":cooldown,"diffs":[]}
for a,b in combinations(frames,2):
    diff=ImageChops.difference(a,b)
    verify(diff.crop(count).getbbox(),"unchanged count")
    verify(not diff.crop(neighbor).getbbox(),"neighbor changed")
    verify(not diff.crop(cooldown).getbbox(),"cooldown changed")
    report["diffs"].append(diff.getbbox())
    diff.paste("black",count)
    verify(not diff.crop(panel).getbbox(),"unexpected change in inventory panel")
print("HUD_OK",json.dumps(report))