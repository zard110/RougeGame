"""Pigment masks and paper textures for the menus. Python 3, Pillow and NumPy."""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parents[2] / "game/art/overlay"
OUT.mkdir(exist_ok=True, parents=True)
rng = np.random.default_rng(65723)


def noise(w, h, sx, sy):
    field = rng.standard_normal((max(1,round(h/sy)),max(1,round(w/sx)))).astype("f")
    return np.asarray(Image.fromarray(field).resize((w,h), Image.Resampling.BICUBIC))


def put(name, rgb, alpha):
    pixels = np.dstack((rgb,alpha*255)).clip(0,255).astype("uint8")
    Image.fromarray(pixels).save(OUT / (name + ".png"), optimize=True)


def paper():
    w,h = 1152,672
    y,x = np.mgrid[0:h,0:w]
    grain = noise(w,h,1,1)*6 + noise(w,h,4,3)*3 + noise(w,h,37,13)*4 + noise(w,h,97,87)*6
    dx = np.minimum(w-x,x) - noise(w,h,w,8)*.54-noise(w,h,w,2)*.44-4
    dy = np.minimum(h-y,y) - noise(w,h,8,h)*.48-noise(w,h,2,h)*.4-4
    edge = np.minimum(dx,dy)
    grain -= 29*np.exp(-edge.clip(0)/9)+10*np.exp(-edge.clip(0)/78)
    fibres = Image.new("L",(w,h),128)
    pen = ImageDraw.Draw(fibres)
    for j in range(13800):
        a,b = rng.uniform(0,w), rng.uniform(0,h)
        ln = rng.uniform(1,13)
        angle = rng.uniform(0,np.pi)
        pen.line((a,b,a+ln*np.sin(angle),b+ln*np.cos(angle)),fill=int(rng.uniform(104,149)))
    grain += (np.asarray(fibres,dtype="f") - 128)*.5
    grain *= .67
    alpha = ((edge+.9)*.6).clip(0,1)
    put("paper", [246,215,156]+grain[...,None], alpha)
    put("ink", [17,39,43]+grain[...,None]*.67, alpha)


def swash():
    w,h = 896,148
    y,x = np.mgrid[0:h,0:w]
    u = x/w
    v = y/h
    tufts = noise(w,h,w,3)
    hair = noise(w,h,w,1)
    wave = 5*np.sin(6*u) + 3*u
    uneven = noise(w,h,28,h)*1.1+noise(w,h,3,h)*.7
    right = (w-x)-65+tufts*29+hair*26-135*(v-.42)**2
    left = x-29+tufts*6+hair*8-104*(v-.53)**2
    edge = np.minimum(np.minimum(right,left),np.minimum(y-wave-12,h-y+wave-15)+uneven)
    a = (edge+.5).clip(0,1)
    streak = noise(w,h,120,1)+.6*noise(w,h,32,2)
    fade = np.maximum(0,1-np.minimum(left,right)/200)
    a *= np.clip(1.12+streak*.09+fade*(streak*.15-.22),0,1)
    a *= np.where((streak< -1.2)&(edge < 9),.25,1)
    ink = 242+noise(w,h,70,6)*7+noise(w,h,3,1)*9+noise(w,h,1,1)*9
    put("swash",np.repeat(ink[...,None],3,axis=-1),a)


def wash():
    w,h = 1280,126
    y,x = np.mgrid[0:h,0:w]
    u = x/w
    v = y/h
    n = noise(w,h,113,39)*.035 + noise(w,h,21,18)*.021 + noise(w,h,2,1)*.011
    depth = v + n + .02*np.sin(u*16)
    alpha = 1-(np.clip((depth-.42)/.52,0,1)**1.4)
    alpha *= .99-.15*v
    put("wash",[10,27,32]+(noise(w,h,76,14)*3+noise(w,h,1,1)*2)[...,None],alpha)


if __name__ == "__main__":
    paper()
    swash()
    wash()
