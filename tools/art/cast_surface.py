"""Bake tangent-space relief, highlights and boot contact points for the 1.2 cast.
Run after cast_pack.py and cast_motion.py. Preview outputs stay in work/cast3.
"""
from cast import ROOT, OUT, read, cv2, np, Image
import argparse
import json

TEST = ROOT/'work/cast3/game/art/cast'

def blur(src, sigma):
    return cv2.GaussianBlur(src, (0,0), sigma)

def geometry(tile):
    # Work at logical pixel density. The signed distance field rounds the large
    # forms while image gradients describe gold braid, cloth and blade bevels.
    h,w = tile.shape[:2]
    src = cv2.resize(tile,((w+1)//2,(h+1)//2), interpolation=cv2.INTER_AREA).astype('float32')/255.
    rgb,a = src[:,:,:3],src[:,:,3]
    y = rgb @ np.array([.28,.56,.16],dtype='float32')
    solid = np.pad(np.uint8(a>.34),4)
    inward = cv2.distanceTransform(solid, cv2.DIST_L2,5)
    outward = cv2.distanceTransform(1-solid,cv2.DIST_L2,5)
    distance = (inward-outward)[4:-4,4:-4]
    # Broad volume and smaller convex forms. Keep painted outlines intact.
    broad = blur(np.sqrt(np.maximum(26.+distance*17.,0.)),3.8)
    fine = blur(np.maximum(distance,-2.),1.2)
    luma = blur(y*a,1.35)/np.maximum(.045,blur(a,1.35))
    folds = luma-blur(luma,5.4)
    relief = broad*.94 + np.tanh(fine/9.)*5.8 + folds*4.8
    gy,gx = np.gradient(relief)
    inv = 1/np.sqrt(1+gx*gx+gy*gy)
    # X, Y in atlas coordinates. The blue channel stores a metal response
    # based on the source highlight and very narrow structures at the edge.
    glint = np.clip((y-.25)*1.23+folds*.62+.13*np.maximum(0,1-distance/4),0,1)
    packed = np.dstack((.5-.5*gx*inv,.5-.5*gy*inv,glint))
    return np.uint8(255*np.clip(packed,0,1)+.5)

def contacts(role,tile,sx,sy):
    if role in ('bird','kite'): return []
    # Isolate the lower legs. Only the bottom row of each boot supplies
    # the footprint; toes facing either way will not shift the ankle.
    h,w = tile.shape[:2]
    margin = round(h*.13)
    mask = np.uint8(tile[h-margin:,:,3]>124)
    n,labels,stats,_ = cv2.connectedComponentsWithStats(mask)
    points = []
    for i in range(1,n):
        x,y,bw,bh,count = map(int,stats[i])
        bottom = h-margin+y+bh
        if count<48 or sy-bottom>max(21,h*.074) or bw<7: continue
        ys,xs = np.where(labels==i)
        sole = xs[ys>=y+bh-8]
        if not len(sole): continue
        points.append((count,round(float(np.median(sole))),bottom))
    return [[x,y] for _,x,y in sorted(points,reverse=True)[:2]]

def build(role,src,dst):
    poses = json.loads((src/f'{role}.gd').read_text().split('const FRAMES := ')[1])
    image = read(src/f'{role}.png')
    h,w = image.shape[:2]
    surface = np.full(((h+1)//2,(w+1)//2,3),[128,128,0],dtype='uint8')
    boots = {}
    for pose,(x,y,width,height,sx,sy,*_) in poses.items():
        tile = image[y:y+height,x:x+width]
        boots[pose] = contacts(role,tile,sx,sy)
        normal = geometry(tile)
        u,v = x//2,y//2
        ph,pw = normal.shape[:2]
        surface[v:v+ph,u:u+pw] = normal
    Image.fromarray(surface).save(dst/f'{role}_relief.png')
    return boots

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--publish',action='store_true')
    args=parser.parse_args()
    target=OUT if args.publish else TEST
    target.mkdir(parents=True,exist_ok=True)
    contacts={}
    roles='blade blade_elite bird bow bow_elite camel guard guard_elite hero kite motion puppet twins twins_blue wheel'.split()
    for name in roles:
        for ext in ('.png','.gd'):
            if not (target/(name+ext)).is_file():
                raise FileNotFoundError(f'Missing {name}{ext}. Run cast_pack.py --current and cast_motion.py first.')
    for name in sorted(roles):
        contacts[name]=build(name,target,target)
        print(name,len(contacts[name]))
    (target/'soles.gd').write_text('extends RefCounted\n\nconst BOOTS := '+json.dumps(contacts,separators=(', ',': ')).replace(']], ',']],\n')+'\n',encoding='utf8')

if __name__=='__main__':
    main()
