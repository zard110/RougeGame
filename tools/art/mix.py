"""Rebuild the 1.2 soundtrack and one-shots from local recordings, offline."""
from pathlib import Path
import argparse
import subprocess
import wave
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
RATE = 44100

# ID, source, in/out seconds, playback rate, low transient gain.
CUTS = [
    ("slash", "slash", .120, .480, 1.19, 0),
    ("slash_alt", "slash_b", .099, .430, 1.20, 0),
    ("heal", "heal", 1.722, 2.123, .94, 0),
    ("hit", "hit", .165, .552, 1.10, .46),
    ("hit_alt", "hit", .887, 1.190, 1.03, .40),
    ("hit_heavy", "hit_b", .286, .777, 1.13, .44),
    ("skill", "skill", .270, 1.015, 1.05, .27),
    ("boom", "boom", .131, .914, 1.04, .28),
    ("dash", "dash", .161, .485, 1.11, 0),
    ("death", "death", .904, 1.330, 1.02, .12),
    ("ui_accept", "ui_accept", .200, .515, 1.09, 0),
    ("ui_move", "ui_move", .018, .184, 1.12, 0),
    ("cast", "cast", .221, .706, 1.18, 0),
    ("recall", "recall", 2.682, 3.089, 1.16, 0),
    ("recall_alt", "recall", .192, .758, 1.22, 0),
    ("recall_short", "recall", 2.903, 3.213, 1.05, 0),
    ("break", "break", .101, .802, 1.09, .27),
    ("hurt", "hurt", .399, .766, .96, .32),
    ("choice", "choice", 2.176, 3.240, .92, 0),
    ("shoot", "shoot", .969, 1.252, 1.07, 0),
]

def read(path, channels, filters):
    args = ["ffmpeg", "-loglevel", "error", "-i", str(path), "-af", filters,
            "-ac", str(channels), "-ar", str(RATE), "-f", "f32le", "-"]
    return np.frombuffer(subprocess.check_output(args), "<f4").reshape(-1, channels)


def shot(raw, dest, name, source, start, stop, speed, punch):
    cutoff = 6100 if source in {"cast","recall"} else 15300
    x = read(raw/(source+".wav"), 1, f"highpass=f=43,lowpass=f={cutoff}")[:, 0]
    x = x[round(start*RATE):round(stop*RATE)]
    index = np.arange(0, len(x), speed)
    y = np.interp(index, np.arange(len(x)), x)
    y /= max(np.abs(y).max(), .001)
    t = np.arange(len(y))/RATE
    if name in ["hit","hit_alt","cast","break"]:
        # Short metallic overtones sit above the hide, stone and rope transients.
        metal = read(raw/"choice.wav", 1, "highpass=f=1300,lowpass=f=9600")[:,0]
        gain, rate, decay = {"hit":(.23,.80,15), "hit_alt":(.19,.93,17),
                             "cast":(.10,1.02,5), "break":(.33,.64,8)}[name]
        bell = np.interp(index*rate, np.arange(len(metal)), metal)
        y += gain*(bell/max(.001,np.abs(bell).max()))*np.exp(-decay*t)
    if name=="heal":
        sip = read(raw/"heal.wav",1,"highpass=f=65")[round(2.654*RATE):round(3.029*RATE),0]
        y = np.concatenate([y[:round(.35*RATE)],.92*sip/max(.001,np.abs(sip).max())])
        t = np.arange(len(y))/RATE
    if punch:
        # A short pitched thump seats the recorded impact on the simulation tick.
        y += punch*np.sin(2*np.pi*(85*t+.78*(1-np.exp(-130*t))))*np.exp(-38*t)
    y *= np.minimum(1, t/.0012)*np.minimum(1, (t[-1]-t)/.045)
    y = np.tanh(y*1.48)
    peak = {"ui_move":.27, "ui_accept":.42, "boom":.54, "death":.51,
            "recall":.36, "recall_alt":.45, "recall_short":.385, "cast":.50}.get(name,.63)
    y *= peak / max(np.abs(y).max(), .001)
    with wave.open(str(dest/(name+".wav")), "wb") as wav:
        wav.setparams((1,2,RATE,0,"NONE","NONE"))
        wav.writeframes(np.rint(y*32767).astype("<i2").tobytes())
    print(name, "s=%.3f rms=%.1f dBFS" % (len(y)/RATE, 10*np.log10((y*y).mean())))


# Source sections are selected in seconds. The last entry joins to the first
# through a short stretch before the first downbeat, keeping the attack intact.
SCORES = {
    "theme": ("overture", [(2.300, 199.610)], .185),
    "duel": ("mill_theme", [(96.329, 123.395)], .126),
    "road_theme": ("theme", [(64.308, 115.263)], .160),
    "mill_theme": ("mill_theme", [(8.038, 43.754)], .190),
    "sky_theme": ("sky_theme", [(13.540, 56.669)], .235),
}


def song(raw, dest, name, source, parts, overlap):
    stereo = read(raw/(source+".mp3"), 2, "highpass=f=31")
    n = round(overlap*RATE)
    mix = (.5-.5*np.cos(np.linspace(0,np.pi,n)))[:,None]
    cuts = []
    for i,(start,end) in enumerate(parts):
        a,b = round(start*RATE), round(end*RATE)
        j = round(parts[(i+1)%len(parts)][0]*RATE)
        segment = stereo[a:b].copy()
        segment[-n:] = segment[-n:]*(1-mix) + stereo[j-n:j]*mix
        cuts.append(segment)
    x = np.concatenate(cuts)
    # A slow, circular gain envelope follows the dynamics across the loop.
    indices = np.arange(0,len(x),RATE//10)
    means = np.add.reduceat((x*x).mean(axis=1),indices)/np.diff(np.append(indices,len(x)))
    w = np.hanning(41)
    level = np.sqrt(np.maximum(1e-6,np.convolve(np.pad(means,20,mode="wrap"),w/w.sum(),mode="valid")))
    gain = np.clip((.129/level)**.78,.52,3.4)
    x *= np.interp(np.arange(len(x)),indices,gain,period=len(x))[:,None]
    if name=="duel":
        # The low drum model and syncopation from score.py follow the two
        # tempi in the second, faster pipa passage. Wrap the last echo.
        rng = np.random.default_rng(89)
        bars = np.interp(np.arange(16),[0,4,15],[.029,7.080,27.095])
        t = np.arange(round(.72*RATE))/RATE
        for bar in range(15):
            for step in [0,.75,1.5,2,2.5,3.5]:
                accent = step in [0,2]
                hz = 62 if accent else 97
                low = np.sin(2*np.pi*(hz*t+.72*(1-np.exp(-110*t))))*np.exp(-t*8)
                air = rng.normal(size=len(t))
                noise = np.convolve(air,np.hanning(33),mode="same")/3.46
                body = low+.46*noise*np.exp(-t*34)+.31*air*np.exp(-t*95)
                body *= np.minimum(1,t/.001)*np.minimum(1,(t[-1]-t)/.060)
                body *= .251 if accent else .135
                start = round(RATE*np.interp(bar+step/4,np.arange(16),bars))
                x[(start+np.arange(len(body)))%len(x)] += body[:,None]
    x = .592*np.tanh(x/.592)
    subprocess.run(["ffmpeg","-loglevel","error","-y","-f","f32le","-ac","2",
                    "-ar",str(RATE),"-i","-","-c:a","libvorbis","-q:a","5",
                    str(dest/(name+".ogg"))],input=x.astype("<f4").tobytes(),check=True)
    print(name,"s=%.3f rms=%.1f dBFS" % (len(x)/RATE,10*np.log10((x*x).mean())))



if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--raw", type=Path, default=ROOT/"work/atelier3/raw")
    ap.add_argument("--dest", type=Path, default=ROOT/"game/audio")
    opts = ap.parse_args()
    opts.dest.mkdir(parents=True, exist_ok=True)
    for cut in CUTS:
        shot(opts.raw, opts.dest, *cut)


    for name, score in SCORES.items():
        song(opts.raw, opts.dest, name, *score)
