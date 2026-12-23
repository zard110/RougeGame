"""Build sprite atlases from the locally supplied green screen plates.
Run from project root. Safe previews are written only to work/cast2.
"""
from pathlib import Path
import sys, math, argparse
import numpy as np
from PIL import Image,ImageDraw

ROOT = Path(__file__).resolve().parents[2]
LAB = ROOT/'work/cast2'
OUT = ROOT/'game/art/cast'
RAW = ROOT/'work/atelier/raw'
sys.path.insert(0, str(LAB/'deps'))
import cv2

def clean_alpha(alpha,debris):
    """Clean tiny connected components while retaining nearby wisps and bright weapons."""
    h,w=alpha.shape
    keep=alpha>.12
    if not debris:
        return alpha
    n,components,stats,centers=cv2.connectedComponentsWithStats(keep.astype('uint8'))
    valid=stats[:,4]>max(4,h*w*debris)
    valid[0]=False
    if n>1:
        main=stats[1:,4].argmax()+1
        x0,y0,bw,bh=stats[main,:4]
        dx=np.maximum(np.maximum(x0-centers[:,0],centers[:,0]-x0-bw),0)
        dy=np.maximum(np.maximum(y0-centers[:,1],centers[:,1]-y0-bh),0)
        valid &= ((dx<.045*w)&(dy<.05*h)) | (stats[:,4]>.002*h*w)
    from PIL import ImageFilter
    near=Image.fromarray(valid[components].astype('uint8')).filter(ImageFilter.MaxFilter(3))
    return alpha*np.asarray(near)

def read(path):
    return np.array(Image.open(path).convert("RGBA"))

def matte(img, sensitivity=1.0, debris=0.000014):
    """Relative excess green with explicit edge unmixing and spill suppression."""
    rgb=img[:,:,:3].astype('float32')
    r,g,b=rgb.transpose(2,0,1)
    excess=g-np.maximum(r,b)
    bg=rgb[::12,::12].reshape(-1,3)
    green=bg[bg[:,1]-np.maximum(bg[:,0],bg[:,2])>60]
    if not len(green):
        return img
    key=np.median(green,axis=0)
    limit=max(40,key[1]-max(key[0],key[2]))
    score=np.clip((excess-3)/(limit*.91*sensitivity),0,1)
    if key[0]<12 and key[2]<12:
        score=np.clip((excess-3)/max(limit-12,180),0,1)
    alpha=np.clip(1-score,0,1)*img[:,:,3]/255
    alpha=np.clip((alpha-.04)/.945,0,1)
    # Reject scattered codec noise and remote dust without losing smoke wisps.
    alpha=clean_alpha(alpha,debris)
    rgb-=key[None,None,:]*score[:,:,None]
    rgb/=np.clip(1-score[:,:,None],.12,1)
    rgb[:,:,1]=np.minimum(g,np.maximum(r,b)+5)
    if key[0]<12 and key[2]<12:
        rgb[:,:,1]=np.maximum(rgb[:,:,1],np.minimum(r,b)*np.clip(score*12,0,.92))
    if sensitivity<1:
        # Video edges are chroma-subsampled. Interpolate colour from opaque
        # neighbours instead of preserving the yellow fringe on gold trim.
        blend=np.clip((alpha-.55)*3.2,0,1)**2
        weights=cv2.GaussianBlur(blend,(9,9),1.45)
        local=cv2.GaussianBlur(rgb*blend[:,:,None],(9,9),1.45)/np.maximum(weights[:,:,None],.001)
        amount=np.clip(weights*5,0,1)*(1-blend)
        rgb+=(local-rgb)*amount[:,:,None]
        r,g,b=rgb.transpose(2,0,1)
        warm=np.where(r>b,.70*r+.30*b,.43*r+.57*b)
        rgb[:,:,1]=np.minimum(g,warm+1.6)
        alpha=np.clip((alpha-.16)/.79,0,1)
    return np.dstack([np.clip(rgb,0,255),alpha*255]).astype("uint8")

def trim(frame, threshold=28):
    ys,xs=np.where(frame[:,:,3]>threshold)
    if not len(ys):
        raise ValueError('Empty region. Review plate and bounds.')
    x0,y0=xs.min(),ys.min()
    return frame[y0:ys.max()+1,x0:xs.max()+1].copy(),(int(x0),int(y0))

def split(plate, columns, rows, boxes=None):
    """Estimate gutters from projected alpha. Use explicit boxes for irregular sheets."""
    h,w=plate.shape[:2]
    if boxes:
        return [(plate[y:b,x:r],(x,y)) for x,y,r,b in boxes]
    alpha=matte(plate,debris=0.)[:,:,3].astype('float32')/255
    def edges(proj,count):
        stride=len(proj)/count
        gaps=[0]
        for i in range(1,count):
            lo,hi=round(stride*(i-.27)),round(stride*(i+.27))
            penalty=(np.arange(lo,hi)/stride-i)**2*10
            gaps.append(int(lo+np.argmin(proj[lo:hi]+penalty)))
        return gaps+[len(proj)]
    y=edges(alpha.sum(axis=1),rows)
    parts=[]
    for top,bot in zip(y,y[1:]):
        x=edges(alpha[top:bot].sum(axis=0),columns)
        for left,right in zip(x,x[1:]):
            parts.append((plate[top:bot,left:right],(left,top)))
    return parts

def preview(items, path, cols=3, size=(360,320)):
    box_w,box_h=size
    sheet=Image.new('RGB',(cols*box_w,math.ceil(len(items)/cols)*box_h),"#55453f")
    draw=ImageDraw.Draw(sheet)
    for i,(name,frame) in enumerate(items):
        x,y=i%cols*box_w,i//cols*box_h
        im=Image.fromarray(frame)
        im.thumbnail((box_w-12,box_h-40),Image.Resampling.LANCZOS)
        ox=x+(box_w-im.width)//2
        oy=y+box_h-im.height-12
        draw.rectangle([x+1,y+1,x+box_w-1,y+box_h-1],fill=('#e2bc8b' if i%2==0 else '#58453d'))
        sheet.paste(im,(ox,oy),im)
        draw.text((x+5,y+5),f"{name} {frame.shape[1]}x{frame.shape[0]} xy={ox},{oy} w={im.width}",fill='#ffffff',stroke_width=1,stroke_fill='#202125')
    sheet.save(path)

def inspect(name,cols=3,rows=2):
    src=read(RAW/name)
    print(name,src.shape)
    items=[]
    for i,(part,xy) in enumerate(split(src,cols,rows)):
        im,off=trim(matte(part))
        print(i, np.add(xy,off),im.shape)
        items.append((str(i),im))
        ref = Image.new("RGB",(1024,1024),"#00ff00")
        pose = Image.fromarray(im)
        pose.thumbnail((810,790),Image.Resampling.LANCZOS)
        ref.paste(pose,((1024-pose.width)//2, (1024-pose.height)//2),pose)
        ref.save(LAB/f"{Path(name).stem}-{i}.png")
    preview(items,LAB/(Path(name).stem+'-cuts.png'),cols=min(3,len(items)))

def process_clip(name, start=0, count=72, skip=1):
    import subprocess
    folder=LAB/Path(name).stem
    folder.mkdir(exist_ok=True)
    subprocess.run(['ffmpeg','-hide_banner','-loglevel','error','-y','-i',str(RAW/name),'-start_number','0',str(folder/'%03d.png')],check=True)
    items=[]
    for i in range(start,start+count,skip):
        path=folder/f"{i:03d}.png"
        if not path.exists():
            break
        frame=matte(read(path),.85)
        sprite,offset=trim(frame)
        items.append((str(i),sprite))
    preview(items,LAB/(Path(name).stem+'-frames.png'),cols=6,size=(230,178))

if __name__=='__main__':
    LAB.mkdir(exist_ok=True,parents=True)
    parser=argparse.ArgumentParser()
    parser.add_argument('name')
    parser.add_argument('--cols',type=int,default=3)
    parser.add_argument('--rows',type=int,default=2)
    parser.add_argument('--start',type=int,default=0)
    parser.add_argument('--count',type=int,default=72)
    parser.add_argument('--skip',type=int,default=1)
    args=parser.parse_args()
    if args.name.endswith(('.mp4','.mov','.avi')):
        process_clip(args.name,args.start,args.count,args.skip)
    else:
        inspect(args.name,args.cols,args.rows)
