"""Decode the shipped media, check its contracts and measure a scripted combat fixture."""
from __future__ import annotations
import argparse
import hashlib
import json
import math
import subprocess
from collections import Counter
from pathlib import Path
import numpy as np
from scipy import signal
from scipy.io import wavfile
from instruments import SR, OUT
from bank import make
from score import chart, REGIONS, BOSSES

def decode(rel):
    p=OUT/rel
    if p.suffix==".wav":
        rate,x=wavfile.read(p)
        assert rate==SR and x.ndim==2 and x.shape[1]==2 and x.dtype==np.int16,p
        return x.astype(np.float32)/32768
    meta=json.loads(subprocess.check_output(["ffprobe","-v","error","-show_entries",
                                      "stream=codec_name,sample_rate,channels","-of","json",str(p)]))["streams"]
    assert len(meta)==1 and (meta[0]["codec_name"],meta[0]["sample_rate"],meta[0]["channels"])==("vorbis",str(SR),2),p
    return np.frombuffer(subprocess.check_output(["ffmpeg","-v","error","-xerror","-i",str(p),
                        "-f","f32le","-c:a","pcm_f32le","-"]),"<f4").reshape(-1,2)

def db(v):
    return round(20*math.log10(max(1e-10,float(v))),3)

def probe(rel,is_loop,expected=None):
    a=decode(rel)
    if expected is not None:
        # ffmpeg may trim at most one Vorbis block at ends; paired streams must match exactly.
        assert abs(len(a)-expected)<=256,(rel,len(a),expected)
    assert np.isfinite(a).all() and len(a)>SR*.07,rel
    rms=math.sqrt(np.mean(np.square(a,dtype=np.float64)))
    mono=math.sqrt(np.mean(np.square(a.mean(axis=1),dtype=np.float64)))
    assert .0004<rms<.4 and db(mono/rms)>-4.5,(rel,rms,mono)
    p=float(np.max(np.abs(a)))
    # Bound intersample peak in each 0.5-s interval, including filter overlap.
    tp=p
    for i in range(0,len(a),SR//2):
        chunk=a[max(0,i-24):min(len(a),i+SR//2+24)]
        b=signal.resample_poly(chunk,4,1,axis=0)
        s=4*(i-max(0,i-24));e=4*min(SR//2,len(a)-i)+s
        tp=max(tp,float(np.max(np.abs(b[s:e]))))
    assert tp<.77,(rel,tp)
    stats={"samples":len(a),"seconds":round(len(a)/SR,4),"peak_dbfs":db(p),"true_peak_dbtp":db(tp),
           "rms_dbfs":db(rms),"mono_change_db":db(mono/rms),
           "sha256":hashlib.sha256((OUT/rel).read_bytes()).hexdigest()}
    if is_loop:
        seam=float(np.max(np.abs(a[0]-a[-1])))
        assert seam<.045,(rel,seam)
        stats["loop_edge_delta"]=round(seam,6)
    return stats

def fixture(bank,music=True,mono=False):
    """Illustrative collision-heavy fixture, *not* evidence of an in-engine playthrough."""
    dur=24; frames=SR*dur
    mix=np.zeros((frames,2),np.float32)
    def add(rel,at,level,trim=None):
        data=decode(rel); start=round(at*SR); num=min(len(data),frames-start)
        if trim is not None:num=min(num,round(trim*SR))
        mix[start:start+num]+=data[:num]*10**(level/20)
    if music:
        add(bank["bosses"]["gardener"]["base"],0,bank["mix"]["music_db"])
        add(bank["bosses"]["gardener"]["pressure"],0,bank["mix"]["music_db"])
    add(bank["regions"]["garden"]["ambience"],0,bank["mix"]["ambience_db"])
    for i in range(58):
        at=.2+.395*i;add(bank["sfx"]["step_mid"]["files"][i%4],at,bank["sfx"]["step_mid"]["gain_db"]+bank["mix"]["effects_db"])
    marks=[("launch",.73),("lodge",1.01),("weld",1.25),("jump",1.98),("land",2.57),
           ("telegraph",2.74),("lunge",3.06),("recall",3.34),("cut",3.53),("hit",3.53),("catch",3.65),
           ("hurt",4.03),("shatter",4.06),("strain",4.47),("crack_lr",4.69),("impact_thick",5.04),
           ("parry",5.53),("dash",5.67),("heat",5.91),("telegraph",6.13)]
    for k in range(3):
        for name,at in marks:
            if name=="cut":name="split"
            e=bank["sfx"][name];add(e["files"][k%len(e["files"])],at+k*7.1,e["gain_db"]+bank["mix"]["effects_db"])
    return mix.mean(axis=1) if mono else mix

def all_stats(audition):
    bank=make()
    assert json.loads((OUT/"bank.json").read_text())==bank,"runtime bank out of date"
    todo={}
    for name,row in bank["regions"].items():
        span=chart(REGIONS[name])[1]
        for k,r in row.items():
            todo[r]=(True,round(span*SR) if k!="ambience" else None)
    for name,row in bank["bosses"].items():
        for r in row.values():todo[r]=(True,round(chart(BOSSES[name])[1]*SR))
    for k,r in bank["oneshots"].items():todo[r]=(False,round((chart(REGIONS[k])[1]+3.2)*SR))
    for row in bank["sfx"].values():
        for r in row["files"]:todo[r]=(False,None)
    local={p.relative_to(OUT).as_posix() for p in OUT.rglob("*") if p.suffix.lower() in (".ogg",".wav")}
    assert local==set(todo),("extra/missing shipped media",local^set(todo))
    stats={r:probe(r,*item) for r,item in sorted(todo.items())}
    for collection,k1,k2 in ((bank["regions"],"base","encounter"),(bank["bosses"],"base","pressure")):
        for name, row in collection.items():
            assert stats[row[k1]]["samples"]==stats[row[k2]]["samples"], name+" desync"
    mixes={}
    for m in (False,True):
        a=fixture(bank,music=m)
        if m and audition is not None:
            wavfile.write(audition,SR,np.rint(a.clip(-1,1)*32767).astype("<i2"))
        for mono in (False,True):
            b=a.mean(axis=1) if mono else a
            peak=float(np.abs(b).max()); assert peak<.97,("mix clipped",m,mono,peak)
            mixes[("music" if m else "muted_music")+("_mono" if mono else "_stereo")]={
                "peak_dbfs":db(peak),"rms_dbfs":db(np.sqrt((b*b).mean()))}
    totals=Counter(r.split("/")[0] for r in stats)
    report={"schema":1,"sample_rate":SR,"counts":dict(totals),"total_bytes":sum((OUT/r).stat().st_size for r in stats),
        "test_mix":mixes,"files":stats}
    return report

if __name__=="__main__":
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--report",type=Path,help="write detailed JSON with checksums and levels")
    ap.add_argument("--audition",type=Path,help="optional 24-second example, not shipped")
    args=ap.parse_args();report=all_stats(args.audition)
    if args.report:args.report.write_text(json.dumps(report,indent=2)+"\n")
    print(json.dumps({k:v for k,v in report.items() if k!="files"},indent=2))
