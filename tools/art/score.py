"""Original score for 缚风行. Run with Python 3 + numpy and ffmpeg on PATH.
Samples, including winds and plucks, are synthesized entirely here."""
from pathlib import Path
import subprocess, wave
import numpy as np

OUT = Path(__file__).resolve().parents[2] / "game/audio"
RATE = 44100
rng = np.random.default_rng(89)
tau = np.pi * 2


def seconds(length):
    return np.arange(int(length*RATE))/RATE


def pitch(midi):
    return 440*2**((midi-69)/12)


def sine(t, freq):
    return np.sin(t*tau*freq)


def air(t, freq):
    noise = rng.normal(size=len(t))
    kernel = np.hanning(max(3,int(RATE/freq)))
    return np.convolve(noise, kernel, mode="same")/np.linalg.norm(kernel)


def ramp(t, attack=.006, release=.06):
    return np.minimum(1,t/attack)*np.minimum(1,(t[-1]-t)/release)


def lute(t, f):
    result = np.zeros(len(t))
    for i,v in enumerate([1,.74,.21,.28,.17,.07,.04],1):
        detune = f*i*(1+.00036*i*i)
        result += v*sine(t+.00024*(1-np.exp(-t*45)),detune)*np.exp(-t*(1.4+i*1.35))
    return (result+air(t,5300)*.27*np.exp(-t*105))*ramp(t,.0018)


def flute(t, f):
    ph = t*f+.048*sine(t,5.35)*(1-np.exp(-t*6))-.06*(1-np.exp(-t*24))
    return (sine(ph,1)+.23*sine(ph,2)+.065*sine(ph,3)+.061*air(t,3800))*ramp(t,.105,.2)*(.9+.1*sine(t,4.9))


def drum(t, f):
    return (sine(t*f+.72*(1-np.exp(-t*110)),1)*np.exp(-t*8)+.46*air(t,990)*np.exp(-t*34)+.45*air(t,6700)*np.exp(-t*95))*ramp(t,.001)


def bell(t, f):
    return sum(v*sine(t,f*i)*np.exp(-t*2*i) for i,v in [(1,.84),(2.67,.38),(4.24,.19),(6.71,.13)])*ramp(t,.002)


def save(name, data):
    x = np.clip(data*20675/max(abs(data).max(),.01),-32767,32767).astype("<i2")
    if x.ndim==2:
        subprocess.run(["ffmpeg","-loglevel","error","-y","-f","s16le","-ac","2","-ar",str(RATE),"-i","-","-c:a","libvorbis","-q:a","5",str(OUT/(name+".ogg"))],input=x.tobytes(),check=True)
    else:
        with wave.open(str(OUT/(name+".wav")),"wb") as wav:
            wav.setparams((1,2,RATE,0,"NONE","NONE"))
            wav.writeframes(x.tobytes())


def music(name,bpm,roots,melody,pulse):
    step=60/bpm
    n=int(round(64*step*RATE))
    stereo=np.zeros((n,2))
    def add(at, sound, pan, gain):
        start=int(at*step*RATE)%n
        sig=sound[:,None]*np.sqrt([.5-pan/2,.5+pan/2])*gain
        end=min(n-start,len(sig))
        stereo[start:start+end]+=sig[:end]
        stereo[:len(sig)-end]+=sig[end:]
    for bar in range(16):
        b=bar*4
        key=roots[bar%8]
        for semi,pan in [(0,.22),(7,-.38),(12,.54)]:
            t=seconds(5.4*step)
            hz=pitch(key+semi)
            add(b-.57,(sine(t,hz)+sine(t,hz+.8)*.45+sine(t,hz*2)*.18)*ramp(t,.61,.66),pan,.21)
        for i,note in enumerate(melody[bar%8]):
            if note==0:
                continue
            if bar>7 and i%2==0:
                note+=12
            add(b+i*.5,lute(seconds(1.6),pitch(note)),.35 if i%2 else -.24,.33 if i%2 else .45)
        if bar%4!=2:
            note=melody[bar%8][0]+12
            add(b+.02,flute(seconds(2.7*step),pitch(note)),-.29,.23 if name=="title" else .16)
            if bar%2:
                add(b+2.44,flute(seconds(1.62*step),pitch(melody[(bar+1)%8][0]+12)),.08,.22)
        if bar%4==0:
            add(b,bell(seconds(3),pitch(key+24)),.46,.23)
        for hit in pulse:
            add(b+hit,drum(seconds(.65),62 if hit%2==0 else 97),-.18,.93 if hit%2==0 else .51)
        if name!="title":
            for i in [0,1.5,2,3.5]:
                add(b+i,lute(seconds(.9),pitch(key+12)),.22,.44)
            for i in range(8):
                t=seconds(.132)
                add(b+i*.5,air(t,14100)*np.exp(-38*t)*ramp(t,.003),.54,.11 if i%2 else .05)
            if bar%4==3:
                for i in [3,3.25,3.5,3.75]:
                    add(b+i,drum(seconds(.47),134),.3,.45)
    # Circular stereo early reflections preserve tails across the loop.
    for lag,gain in [(.066,.11),(.159,.15),(.298,.09),(.44,.072),(.647,.055)]:
        stereo+=np.roll(stereo[:,::-1],round(lag*RATE),axis=0)*gain
    save(name,np.tanh(stereo*.79))


music("title",80,[38,38,33,36,41,36,33,38],[
    [62,0,69,0,72,0,69,65],[67,0,65,0,62,0,0,0],[57,0,62,65,69,0,72,0],[67,0,60,0,62,0,0,0],
    [65,0,69,0,72,74,72,0],[67,0,72,0,69,65,62,0],[57,0,60,0,65,0,60,0],[62,0,0,0,50,0,0,0]],[])
music("battle",116,[38,36,41,33,38,43,36,38],[
    [62,57,0,62,65,67,69,0],[60,55,60,0,67,0,65,60],[65,60,65,69,0,72,69,65],[57,0,64,67,69,0,64,0],
    [62,0,69,67,65,67,69,72],[67,62,67,0,70,0,67,65],[60,55,0,60,64,67,65,60],[62,57,62,0,50,0,57,60]],[0,1.5,2,3])
music("boss",138,[35,35,38,33,35,31,33,35],[
    [59,59,54,59,62,59,64,62],[59,54,59,0,66,64,62,59],[62,57,62,64,66,69,66,64],[57,52,57,61,64,0,61,57],
    [59,54,59,62,66,71,69,66],[55,59,62,67,66,62,59,55],[57,57,64,61,64,61,57,54],[59,0,59,54,47,54,59,62]],[0,.75,1.5,2,2.5,3.5])

for name, hz, length, pitchfall in [
    ("slash",1300,.23,-650),("cast",1800,.32,1850),("recall",2250,.36,-1820),
    ("dash",620,.23,-250),("shoot",2700,.23,-1900),("skill",1190,.59,770)]:
    t=seconds(length)
    noise=air(t,hz)
    env=ramp(t,.033,length*.74)*np.sin(t*np.pi/length)
    save(name,env*(noise+.22*sine(t,hz+t*pitchfall/(2*length))))
for name,hz,weight in [("hit",112,.19),("break",170,.83),("boom",54,.04),("hurt",92,.27),
                        ("death",68,.12),("phase",79,.72)]:
    t=seconds(.81)
    save(name,drum(t,hz)+weight*(bell(t,hz*4.83)+air(t,6200)*np.exp(-t*23)*ramp(t,.002)))
for name,notes in {"ui_move":[74],"ui_accept":[62,69],"heal":[72,74,81],"clear":[62,67,69,74],
                   "choice":[69,76,81],"win":[62,67,69,74,76,81],"loss":[62,57,53,50]}.items():
    duration=.21 if name=="ui_move" else .79
    delay=3600 if name.startswith("ui_") else 6300
    sig=np.zeros(int(RATE*duration)+delay*len(notes))
    for i,note in enumerate(notes):
        t=seconds(duration)
        voice=lute(t,pitch(note)) if name.startswith("ui_") else bell(t,pitch(note))
        sig[i*delay:i*delay+len(t)]+=voice
    save(name,sig)