"""Cut the licensed green-screen prop atlas and prepare the printed menu sheet.
Usage from repository root: py -3 tools/art/overlay_props.py work/atelier/raw
"""
from pathlib import Path
import sys
from PIL import Image, ImageOps, ImageFilter
import numpy as np

OUT = Path(__file__).resolve().parents[2] / "game/art/overlay"
OUT.mkdir(exist_ok=True, parents=True)
names = ["flag","lock","saw","sword","dart","fist","boot","flask","bell"]
sizes = [460,300,200,260,240,220,220,210,300]


def key(source):
    pixels = np.asarray(source.convert("RGB"),"f")
    red,green,blue = pixels.transpose(2,0,1)
    bg = np.median(pixels[::18,::18].reshape(-1,3),axis=0)
    # The backing is yellow-green while the highlights and glints are amber.
    # Use the red/green difference to preserve gold without retaining its spill.
    delta = green-red
    alpha = ((bg[1]-bg[0]-13-delta)/(bg[1]-bg[0]-14)).clip(0,1)
    alpha = np.where((blue>green-3)|(green<50),1,alpha)
    alpha[alpha<.075]=0
    rgb = ((pixels-bg*(1-alpha[...,None]))/np.maximum(.12,alpha[...,None])).clip(0,255)
    rgb[...,1]=np.minimum(rgb[...,1],np.maximum(rgb[...,0],rgb[...,2])+3)
    return Image.fromarray(np.dstack((rgb,255*alpha)).astype('uint8'))


def prepare(folder):
    props = Image.open(folder/"props.png")
    w,h = props.size
    for index,name in enumerate(names):
        y,x = divmod(index,3)
        tile = key(props.crop((round(x*w/3),round(y*h/3),round((x+1)*w/3),round((y+1)*h/3))))
        tile = tile.crop(tile.getbbox())
        if name=="dart":
            tile = tile.rotate(-46,Image.Resampling.BICUBIC,expand=True)
            tile = tile.crop(tile.getbbox())
        tile.thumbnail((sizes[index],sizes[index]),Image.Resampling.LANCZOS)
        tile = ImageOps.expand(tile,2)
        tile.save(OUT/(name+".png"),optimize=True)
        if index in (3,4,5,6,7):
            tile.thumbnail((76,76),Image.Resampling.LANCZOS)
            tile.save(OUT/("hud_"+name+".png"),optimize=True)
        print(name,tile.size)
    sheet=Image.open(folder/"paper.png").convert("RGB")
    sheet.thumbnail((1536,864),Image.Resampling.LANCZOS)
    mask=Image.open(OUT/"paper.png").getchannel("A").resize(sheet.size,Image.Resampling.BICUBIC)
    # Preserve gilded edges, lower the contrast of motifs behind menu labels.
    y,x=np.mgrid[0:sheet.height,0:sheet.width]
    x=x/sheet.width
    y=y/sheet.height
    field=np.minimum.reduce([x/.14,(1-x)/.12,y/.25,(1-y)/.19]).clip(0,1)
    field = field * field * (3-2*field)
    rgb = np.asarray(sheet,dtype="f")
    dark = np.minimum(rgb,[20,40,46])
    sheet = Image.fromarray((rgb+(dark-rgb)*(.77*field[...,None])).clip(0,255).astype("uint8"))
    sheet.putalpha(mask.filter(ImageFilter.GaussianBlur(.55)))
    sheet.save(OUT/"landscape.png",optimize=True)


if __name__=="__main__":
    prepare(Path(sys.argv[1]))
