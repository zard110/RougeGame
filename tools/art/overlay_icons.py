"""Prepare the four small transparent HUD icons and a native-scale contact sheet.
Run after overlay_props.py. The large world prop images stay independent.
"""
from pathlib import Path
import argparse
import numpy as np
from PIL import Image, ImageOps, ImageFilter

root = Path(__file__).resolve().parents[2]
assets = root/"game/art/overlay"
order = ("dart","boot","sword","flask")


def compact(tile, name):
    alpha = tile.getchannel("A")
    box = alpha.point(lambda level: 255 if level > 55 else 0).getbbox()
    if box is None:
        raise ValueError(f"{name} empty")
    tile = ImageOps.expand(tile.crop(box), 3)
    tile.thumbnail((150,150), Image.Resampling.LANCZOS)
    a = tile.getchannel("A")
    # Lift only the dark edges. Preserve the silver, brass and leather.
    rim = np.asarray(a,"f")-np.asarray(a.filter(ImageFilter.MinFilter(11)),"f")
    pixels = np.array(tile,"f")
    edge = np.clip(rim/255,0,1)[...,None]
    pixels[...,:3] = pixels[...,:3]*(1-edge*.65)+np.array([234,182,98])*edge*.65
    pixels[...,:3] += np.array([17,12,8])
    tile = Image.fromarray(np.clip(pixels,0,255).astype("uint8"))
    tile.thumbnail((76,76),Image.Resampling.LANCZOS)
    return tile


def show(tiles, path):
    canvas=Image.new("RGBA",(550,288),"#0e1f24")
    for row, images in enumerate(tiles):
        for col,tile in enumerate(images):
            for scale,diameter in enumerate((82,46,34)):
                im=tile.copy()
                im.thumbnail((diameter,diameter),Image.Resampling.LANCZOS)
                x=round(65+col*130-im.width/2)
                y=round(38+row*144-im.height/2) if scale==0 else round(109+144*row-im.height/2)
                if scale: x += -25 if scale==1 else 26
                canvas.alpha_composite(im,(x,y))
    canvas.save(path)


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("src",type=Path)
    parser.add_argument("--compare",type=Path)
    parser.add_argument("--use",nargs="+",choices=order,default=[])
    args=parser.parse_args()
    atlas=Image.open(args.src).convert("RGBA")
    if atlas.getchannel("A").getextrema()[0]!=0:
        raise ValueError("An atlas with transparency is required")
    out=[]
    old=[]
    w,h=atlas.width//2,atlas.height//2
    for i,name in enumerate(order):
        row,col=divmod(i,2)
        tile=atlas.crop((col*w,row*h,(col+1)*w,(row+1)*h))
        icon=compact(tile,name)
        target=assets/f"hud_{name}.png"
        old.append(Image.open(target).copy())
        out.append(icon)
        if name in args.use: icon.save(target,optimize=True)
    for name in ("sword","fist"):
        if args.use and name not in args.use:
            compact(Image.open(assets/f"{name}.png"),name).save(assets/f"hud_{name}.png",optimize=True)
    if args.compare:
        show((old,out),args.compare)


if __name__=="__main__":
    main()
