"""Build compact 2x sprite sheets. Anchors are the actor ground contact
and nearest wrist. Video anchors are in the clip's source coordinates."""
from cast import read, matte, trim, split, LAB, RAW, OUT
import argparse, json, cv2, numpy as np
from PIL import Image
from PIL import ImageFilter
import subprocess

target=LAB/"game/art/cast"

class Atlas:
    def __init__(self,role):
        self.frames={}
        self.role=role

    def add(self,name,frame,scale,foot,wrist,mirror=False):
        w,h=frame.shape[1],frame.shape[0]
        sx,sy=foot
        hx,hy=wrist
        if mirror:
            sx=w-sx
            hx=w-hx
            frame=np.fliplr(frame).copy()
        # Keep the archive in straight-alpha format. Premultiplied filtering
        # avoids sampling green or dark fringes as the plate is reduced.
        size=tuple(round(x*scale*2) for x in (w,h))
        im=Image.fromarray(frame).convert("RGBa").resize(size,Image.Resampling.LANCZOS).convert("RGBA")
        # Preserve the costume palette across differently exposed video frames.
        rgb=np.array(im.convert("RGB").filter(ImageFilter.UnsharpMask(radius=1.4,percent=61,threshold=4)),dtype=float)
        gamma=.88 if self.role in ("hero","motion") else .94
        if self.role=="motion" or name.startswith(("run","rest","cut","wing")):
            gamma-=.03
            # Restore midtone separation after H.264 has softened the ink.
            rgb=np.clip(rgb+(rgb-cv2.GaussianBlur(rgb,(11,11),2.2))*.56,0,255)
        rgb=255*(rgb/255)**gamma
        rgb=rgb*1.10-rgb.mean(axis=2,keepdims=True)*.1
        # Suppress the last fringes introduced by 4:2:0 chroma subsampling.
        rgb[:,:,1]=np.minimum(rgb[:,:,1],np.maximum(rgb[:,:,0],rgb[:,:,2])+4)
        im=Image.fromarray(np.dstack((rgb.clip(0,255).astype('uint8'),np.asarray(im.getchannel("A")))))
        self.frames[name]=(im,[round(v*scale*2) for v in (sx,sy,hx,hy)])

    def plate(self,name,source,height,px=.5,wx=.5,wy=.45,mirror=False,py=1.):
        tile,_=trim(matte(source))
        h,w=tile.shape[:2]
        self.add(name,tile,height/h,(w*px,h*py),(wx*w,wy*h),mirror)

    def clip(self,name,video,nos,keys,scale):
        folder=LAB/video
        if not (folder/f'{max(nos):03d}.png').exists() or (folder/f'{max(nos):03d}.png').stat().st_mtime<(RAW/(video+'.mp4')).stat().st_mtime:
            folder.mkdir(parents=True,exist_ok=True)
            subprocess.run(['ffmpeg','-loglevel','error','-y','-i',str(RAW/(video+'.mp4')),'-start_number','0',str(folder/'%03d.png')],check=True)
        for i,(no,(x,y,hx,hy)) in enumerate(zip(nos,keys,strict=True)):
            frame=read(folder/f'{no:03d}.png')
            sprite,(u,v)=trim(matte(frame,.91))
            self.add(f"{name}{i}",sprite,scale,(x-u,y-v),(hx-u,hy-v))

    def write(self):
        entries={}
        x=y=8
        row=0
        right=0
        for name,(im,anchor) in self.frames.items():
            if x+im.width+8>(3072 if self.role=="motion" else 2048):
                x=8
                y+=row+12
                row=0
            entries[name]=[x,y,im.width,im.height]+anchor
            x+=im.width+12
            right=max(x,right)
            row=max(im.height,row)
        sheet=Image.new("RGBA",(right,y+row+8))
        for key,(im,_) in self.frames.items():
            sheet.paste(im,entries[key][:2])
        if sheet.height>4096:
            raise ValueError('Atlas too large: '+self.role)
        sheet.save(target/(self.role+'.png'))
        (target/(self.role+'.gd')).write_text('extends RefCounted\n\nconst FRAMES := '+json.dumps(entries,ensure_ascii=False,separators=(', ',': ')).replace('], ','],\n')+'\n',encoding="utf8")
        if self.role=="hero":
            mask=Image.new("RGBA",sheet.size,"#FFFFFF")
            mask.putalpha(sheet.getchannel("A"))
            mask.save(target/'halo.png')
        print(self.role,len(entries),sheet.size)

def hero():
    atlas=Atlas("hero")
    atlas.plate("idle",read(RAW/'hero.png'),166,.513,.788,.386)
    strike=split(read(RAW/'hero_combat.png'),3,2)
    throw=split(read(RAW/'hero_throw.png'),3,2)
    poses=[
        ("ready",157,.54,.763,.28),
        ("slash",143,.452,.813,.32),
        ("low",139,.515,.396,.685,True),
        ("jump",172,.522,.767,.087,False,1.08),
        ("slide",90,.5,.762,.857),
        ("hurt",132,.51,.562,.073),
        ("load",149,.495,.875,.389),
        ("throw",150,.49,.867,.278),
        ("pull",168,.523,.874,.251),
        ("guard",171,.567,.797,.337),
        ("dash",126,.56,.073,.365,True,1.1),
        ("drink",170,.51,.483,.397)
    ]
    for (part,_),(name,*meta) in zip(strike+throw,poses,strict=True):
        atlas.plate(name,part,*meta)
    atlas.clip("run","hero_run",range(18,36,2),[
        (247,442,328,220),(244,441,323,195),(246,444,342,182),
        (248,442,334,191),(242,444,305,228),(246,444,183,224),
        (246,443,149,166),(246,445,141,176),(247,445,181,224)
    ],.40)
    atlas.clip("cut","hero_strike",[24,28,66,72,88,106],[
        (226,439,175,90),(225,439,198,84),(230,436,85,121),
        (225,439,103,88),(222,437,192,39),(225,438,409,229)
    ],.403)
    # Idle loop. The planted boots stay fixed while hair, ribbons and chest move.
    atlas.clip("rest","hero_idle",range(0,96,6),[
        (226,443,317,y) for y in [198,199,200,201,201,200,199,198,198,197,197,197,198,198,198,198]
    ],.407)
    atlas.write()

# Per-pose visible height and horizontal registration in trimmed coordinates.
SETTINGS={
    "blade":[(142,.394),(148,.51),(147,.51),(158,.478),(140,.372),(151,.565)],
    "bow":[(154,.467),(150,.51),(150,.51),(162,.40),(162,.435),(162,.46)],
    "guard":[(159,.45),(161,.53),(161,.53),(144,.525),(137,.406),(159,.547)],
    "puppet":[(157,.38),(151,.432),(152,.413),(179,.522),(138,.374),(147,.456)],
    "wheel":[(142,.54),(128,.456),(119,.447),(151,.506),(124,.417),(129,.55)],
    "kite":[(87,.59),(125,.65),(83,.57),(90,.615),(100,.58),(125,.545)],
    "camel":[(228,.405),(201,.47),(193,.55),(242,.428),(177,.512),(235,.435)],
    "twins":[(184,.437),(178,.40),(177,.398),(215,.5),(150,.38),(173,.485)],
    "bird":[(191,.568),(227,.605),(193,.547),(179,.523),(218,.628),(220,.586)]
}
def foe(kind):
    atlas=Atlas(kind)
    plate={'blade':'blade_b','guard_elite':'guard_gold'}.get(kind,kind)
    parts=split(read(RAW/(plate+'.png')),3,2)
    for (src,_),pose,opts in zip(parts,["idle","left","right","prepare","attack","hurt"],SETTINGS[kind.split("_")[0]],strict=True):
        atlas.plate(pose,src,*opts)
    if kind=="blade":
        atlas.clip("run","blade_b_run",range(8,44,2),[
            (219,y,0,0) for y in [374,374,374,374,374,386,386,384,384,385,384,384,384,384,384,384,376,375]
        ],.489)
    if kind=="bow":
        atlas.clip("run","bow_run",range(16,30),[(241,411,0,0)]*14,.448)
    if kind=="camel":
        atlas.clip("run","camel_run",range(14,50,2),[(226,405,0,0)]*18,.676)
    if kind=="bird":
        atlas.clip("wing","bird_fly",range(32,66,2),[(262,443,0,0)]*17,.648)
    if kind=="guard":
        atlas.clip("run","guard_run",range(10,58,2),[
            (235,y,0,0) for y in [396,396,396,396,396,398,403,404,406,406,406,406,406,406,406,406,406,406,404,403,402,399,398,398]
        ],.487)
    atlas.write()

if __name__=="__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("roles",nargs="+")
    parser.add_argument("--publish",action="store_true")
    parser.add_argument("--current",action="store_true",help="Use 1.2 preview folder and frame cache")
    args=parser.parse_args()
    if args.current:
        LAB=LAB.parent/"cast3"
    target=OUT if args.publish else LAB/"game/art/cast"
    target.mkdir(parents=True,exist_ok=True)
    for role in args.roles:
        if role=="hero": hero()
        else: foe(role)
