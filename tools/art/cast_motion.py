"""Build 1.2 supplemental key poses from the supplied H3 motion clips."""
from cast import RAW, OUT, ROOT, matte, read, trim, split, preview, cv2, np, Image
import cast_pack as pack
import subprocess
import argparse
import math

LAB = ROOT/'work/cast3'
CLIPS = ROOT/'work/atelier3/raw'

def references():
    # Optional green-screen reference images used to commission the clips.
    folder=LAB/'refs'
    folder.mkdir(parents=True,exist_ok=True)
    for name,plate,index,cx,portion in [('hero_walk','hero',-1,.45,.72),
                ('hero_cut','hero_combat',0,.42,.65),('hero_dart','hero_throw',0,.405,.65)]:
        raw=read(RAW/(plate+'.png'))
        sprite=Image.fromarray(trim(matte(raw if index<0 else split(raw,3,2)[index][0]))[0])
        width,height=1920,1080
        nh=round(portion*height)
        sprite=sprite.resize((round(nh*sprite.width/sprite.height),nh),Image.Resampling.LANCZOS)
        base=Image.new('RGB',(width,height),'#00FF00')
        base.paste(sprite,(round(cx*width-sprite.width*.5),round(height*.86-nh)),sprite)
        base.save(folder/(name+'.png'))

def extract(key):
    folder = LAB/key
    folder.mkdir(exist_ok=True,parents=True)
    subprocess.run(['ffmpeg','-loglevel','error','-y','-i',str(CLIPS/(key+'.mp4')),
                    '-start_number','0',str(folder/'%03d.png')],check=True)
    return folder

def blade_tile():
    # Reuse the original short spear point for the overhead action.
    tile = trim(matte(split(read(RAW/'hero_combat.png'),3,2)[1][0]))[0]
    return tile[156:196,646:].copy()

def arm(frame,blade,no):
    # Replace the long prop and generated arc with the same short blade as in
    # the other key poses. Coordinates refer to the 864x480 motion source.
    x,y,angle = {
        47:(678,187,-5),55:(678,187,-5),
        79:(344,59,167),81:(356,54,168),84:(388,48,173),86:(412,46,176),
        106:(589,322,8),111:(588,319,7),89:(604,176,-69)
    }[no]
    if no==89:
        frame[:108,:,3]=0
        frame[:157,512:,3]=0
        frame[:174,587:,3]=0
    elif no in (47,55):
        frame[:215,x:,3] = 0
    elif no in (106,111):
        frame[280:,x:,3] = 0
    else:
        frame[:132,:x,3] = 0
    theta=math.radians(angle)
    ca,sa=math.cos(theta),math.sin(theta)
    matrix=np.float32([[ca,-sa,x+sa*19],[sa,ca,y-ca*19]])
    tip=cv2.warpAffine(blade,matrix,(864,480))
    return np.array(Image.alpha_composite(Image.fromarray(frame),Image.fromarray(tip)))

def build():
    sheet = pack.Atlas('motion')
    def add(key,no,name,base,wrist,scale,weapon=None):
        frame = matte(read(LAB/key/f'{no:03d}.png'),.86)
        if weapon is not None:
            frame = arm(frame,weapon,no)
        if key=='hero_dart':
            # The generated thrown dart lingers under the open hand. Gameplay
            # already draws a separate travelling tip from the release pose.
            limit={33:174,34:194,35:194,38:194,43:193,48:192,66:192,81:193,85:218}.get(no)
            if limit:
                frame[limit:285,585:640,3]=0
                if no>=81:
                    frame[limit:285,567:601,3]=0
        sprite,(u,v)=trim(frame)
        sheet.add(name,sprite,scale,(base[0]-u,base[1]-v),(wrist[0]-u,wrist[1]-v))
    extract('hero_walk')
    walk=[(480,202),(478,210),(468,218),(452,225),(438,229),(417,237),
          (391,239),(372,235),(359,229),(338,225),(317,218),(310,217),(311,224),
          (316,229),(326,236),(341,240),(358,243),(376,240),(394,239),
          (407,236),(432,232),(453,223),(468,215),(479,209),(481,205),(480,205)]
    for i,wrist in enumerate(walk):
        add('hero_walk',2*i,'walk%d'%i,(396,412),wrist,.46)
    extract('hero_dart')
    rain=[(20,243,139),(29,341,129),(32,594,110),(33,629,152),
          (34,630,184),(35,630,184),(38,627,184),(43,622,181),
          (48,617,181),(66,616,181),(81,616,184),(85,587,204),
          (87,554,221),(88,481,235),(92,296,157),(96,245,136)]
    for i,(no,x,y) in enumerate(rain):
        add('hero_dart',no,'dart%d'%i,(348,410),(x,y),.474)
    extract('hero_swipe')
    light=[(42,392,183),(47,393,176),(50,565,177),(51,602,176),
           (52,619,176),(54,619,176),(62,619,176),(74,619,176),
           (82,618,180),(84,536,194),(85,508,186),(87,468,175),(90,447,178)]
    for i,(no,x,y) in enumerate(light):
        add('hero_swipe',no,'swipe%d'%i,(396,410),(x,y),.497)
    extract('hero_cut')
    blade = blade_tile()
    heavy=[(19,378,174),(33,415,184),(35,423,187),(47,655,187),(55,655,187),
           (79,362,60),(81,372,52),(84,408,45),(86,435,44),(106,566,320),(111,566,320),(89,594,187)]
    for i,(no,x,y) in enumerate(heavy):
        add('hero_cut',no,'chop%d'%i,(393,410),(x,y),.489,blade if i>=3 else None)
    sheet.write()
    preview([(name,np.array(im)) for name,(im,_) in sheet.frames.items()],
            LAB/'motion.png',cols=7,size=(204,183))

if __name__=='__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--publish',action='store_true')
    parser.add_argument('--refs',action='store_true')
    args = parser.parse_args()
    if args.refs:
        references()
    else:
        pack.target = OUT if args.publish else LAB/'game/art/cast'
        pack.target.mkdir(parents=True,exist_ok=True)
        build()
