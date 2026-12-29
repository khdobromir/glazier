"""The instrument bench. Original additive/modal/filtered-noise instruments; no samples."""
from __future__ import annotations

import hashlib
import math
import os
import tempfile
import subprocess
from pathlib import Path

import numpy as np
from scipy import signal
from scipy.io.wavfile import write as write_wav

SR = 32000
TAU = np.float32(math.tau)
F = np.float32
OUT = Path(__file__).resolve().parents[2] / "assets/audio"


def seed(*parts) -> int:
    return int.from_bytes(hashlib.blake2b(str(parts).encode(), digest_size=8).digest(), "little")


def rng_for(*parts):
    return np.random.default_rng(seed(*parts))


def seconds(sec):
    return np.arange(max(1, round(sec * SR)), dtype=F) / SR


def hz(note):
    return 440 * 2 ** ((note - 69) / 12)


def filtered(rng, n, low, high):
    n = int(n)
    white = rng.standard_normal(n, dtype=F)
    sos = signal.butter(2, [low, high], btype="bandpass", fs=SR, output="sos")
    out = signal.sosfilt(sos, white).astype(F)
    return out / (np.std(out) + 1e-5)


def gel(t, a, gate, release):
    """Raised attack and curved release that reach zero, no DC edges."""
    start = np.minimum(t / max(a, .0003), 1)
    end = np.maximum(0, 1 - np.maximum(0, t - gate) / max(release, .0003))
    return np.square(np.sin(start * math.pi / 2)) * np.square(end)


def mode(t, f, tau, a=.0018, phase=0, slide=0):
    """Struck, damped resonant mode; optional fast initial detuning."""
    phase_cycles = f * t + slide * f * .04 * (1 - np.exp(-t / .04))
    return np.sin(TAU * phase_cycles + phase) * np.exp(-t / tau) * np.minimum(1, t / a)


def body(t, f, modes):
    out = np.zeros(len(t), dtype=F)
    for mult, amp, decay in modes:
        if f * mult < SR * .44:
            out += amp * mode(t, f * mult, decay)
    return out


def voice(name, note, gate, rng, accent=1.0):
    """Monophonic voice with natural note-off and independently seeded articulation."""
    f = hz(note)
    release = {"felt":1.55, "pizz":.50, "glass":.82, "bass":.30, "alto":.35,
               "tide":.80, "organ":.54, "choir":.93, "flute":.41,
               "pebble":.19, "tam":.51, "bowl":1.74, "pin":1.14, "pulse":.14}[name]
    t = seconds(gate + release)
    r = rng.random
    if name in ("felt", "pizz"):
        felt = name == "felt"
        tau = (1.60 if felt else .48) * (180 / max(f, 80)) ** .15
        wave = np.zeros(len(t), F)
        weights = ([1,.41,.27,.12,.063,.071,.032,.019] if felt
                   else [1,.60,.26,.095,.15,.058,.027])
        for h, amp in enumerate(weights, 1):
            if f * h >= .44*SR: break
            stretch = np.sqrt(1 + (.00018 if felt else .00007) * h*h)
            # Two bridge-coupled strings, only on the piano.
            damp = tau / (h**.50)
            wave += amp * mode(t, f*h*stretch, damp, a=.004 + h*.00022)
            if felt:
                wave += amp*.36 * mode(t, f*h*stretch*1.00165, damp*.83, .006, .12)
        hammer = filtered(rng, len(t), 250 if felt else 620, 1700 if felt else 3400)
        wave += .11 * hammer * np.exp(-t / (.014 if felt else .009))
        return wave * gel(t,.002,gate,release) * (.54 if felt else .59)
    if name in ("bass","alto","tide"):
        # A bowed string, not a detuned hard saw. Body formants are absolute Hz.
        tide = name == "tide"
        vib = (.0015 + .0007*r()) * f / 4.65 * np.sin(TAU*(4.65+.37*r())*t) * (1-np.exp(-t/.43))
        bend_cycles = .00135 * f * np.sin(TAU*.68*t + r()*3) / (TAU*.68)
        cycle = f*t + vib + bend_cycles
        wave = np.zeros(len(t), F)
        partial = [1,.55,.31,.18,.12,.099,.065,.044,.032,.024,.016]
        for h, amp in enumerate(partial,1):
            if h*f >= 7700: break
            freq=h*f
            amp *= .62 + .64*np.exp(-((freq-415)/174)**2) + .28*np.exp(-((freq-980)/290)**2)
            v = np.sin(TAU*h*cycle + h*.24)
            if tide:
                # The gallery instrument has two unequal strings, not a global chorus.
                v = .66*v + .34*np.sin(TAU*h*(cycle*1.0048) + .25*h)
            wave += amp*v
        wave += (.017 if name == "bass" else .023)*filtered(rng,len(t),630,2280)
        bow = .88 + .10*np.sin(TAU*(.43+.06*r())*t + r()*5)
        return .72*wave*bow*gel(t,min(gate*.35,.24 if name=="bass" else .16),gate,release)
    if name in ("glass","flute","organ","choir"):
        wave=np.zeros(len(t), F)
        if name == "glass":
            # A rubbed bowl: relatively pure base with quiet *inharmonic* wall modes.
            for mult,amp in [(1,.96),(2.006,.17),(2.701,.12),(4.14,.043),(5.38,.023)]:
                if mult*f < .45*SR:
                    wave += amp*np.sin(TAU*(f*mult*t+.018*np.sin(TAU*4.28*t)*mult))
            wave *= .90 + .10*np.sin(TAU*.73*t+.5)
            wave += .012*filtered(rng,len(t),800,2300)
            a=.21
        elif name == "flute":
            for h,amp in [(1,1),(2,.18),(3,.11),(4,.035)]:
                wave += amp*np.sin(TAU*(f*t*h+.041*h*np.sin(TAU*4.6*t)))
            wave += .065*filtered(rng,len(t),550,2350); a=.13
        elif name == "organ":
            for mult,amp in [(1,.83),(2,.41),(3,.19),(4,.08),(6,.024)]:
                if f*mult < .44*SR:
                    wave += amp*np.sin(TAU*f*t*mult + .20*mult)
            wave += .021*filtered(rng,len(t),180,1150)
            a=.18
        else:
            cycle = f*t + .035*np.sin(TAU*4.9*t) + .015*np.sin(TAU*.59*t+.7)
            for h in range(1,29):
                fq=h*f
                if fq>5200: break
                amp=(.40/h + .72*np.exp(-((fq-525)/110)**2) +
                     .34*np.exp(-((fq-1010)/165)**2) + .13*np.exp(-((fq-2350)/225)**2))
                wave+=amp*(.67*np.sin(TAU*h*cycle+h*.26) + .33*np.sin(TAU*h*cycle*.9988))
            a=.55
        return wave*.63*gel(t,min(gate*.45,a),gate,release)
    if name in ("bowl","pin"):
        return body(t, f, [(1,.78,1.04),(2.49,.18,.54),(3.16,.11,.44),(4.72,.05,.22)])*gel(t,.002,gate,release)
    if name == "pebble":
        return (.70*mode(t, f,.044,slide=.65) + .25*mode(t, f*1.36,.030,slide=.25)
                + .08*filtered(rng,len(t),600,2900)*np.exp(-t/.014))*gel(t,.002,gate,release)
    if name == "tam":
        return body(t, f, [(1,.9,.20),(1.54,.38,.10),(2.06,.22,.07)])*gel(t,.002,gate,release)
    return mode(t, f,.10,a=.008,slide=.08)*gel(t,.002,gate,release)


class Field:
    def __init__(self, duration, key, loop=False):
        self.x = np.zeros((round(duration*SR),2), F)
        self.rng = rng_for(key)
        self.loop = loop

    def add(self,time,wave,level=1.,pan=0.):
        """Pan without phase inversion; loop-wrap tails before convolution."""
        start = round(time*SR)
        wave = np.asarray(wave,dtype=F)
        p = (np.clip(pan,-1,1)+1)*math.pi/4
        gains = np.array([math.cos(p), math.sin(p)],F)*level
        while len(wave):
            if self.loop: start %= len(self.x)
            if start<0:
                wave=wave[-start:]; start=0
            if start>=len(self.x): break
            n=min(len(wave),len(self.x)-start)
            self.x[start:start+n] += wave[:n,None]*gains
            start += n; wave=wave[n:]
            if not self.loop: break

    def put(self,time,instrument,note,gate,level,pan=0.,jitter=0.):
        drift = self.rng.uniform(-jitter,jitter) if jitter else 0
        self.add(time+drift,voice(instrument,note,gate,self.rng),level*self.rng.uniform(.945,1.045),pan)

    def room(self, scale, wet):
        """A short early reflection network and damped diffusion; exact circular delays."""
        dry=self.x.copy()
        for i,(dt,amp) in enumerate([(0.027,.40),(.049,.30),(.078,.25),(.119,.21),
                                     (.154,.17),(.216,.135),(.283,.091),(.397,.072),(.521,.045),
                                     (.703,.036),(.919,.025),(1.18,.015)]):
            for ch in range(2):
                k=round(dt*scale*(1+.042*ch)*SR)
                source=dry[:,(ch+i%2)%2]*(wet*amp)
                # Air and textile absorb progressively more highs in late taps.
                if i>=3:
                    source=signal.lfilter([.25,.25,.25,.25],[1],source).astype(F)
                if self.loop: self.x[:,ch]+=np.roll(source,k)
                elif k<len(source): self.x[k:,ch]+=source[:-k]


def master(x,peak,loop=False):
    """Soft mastering with conservative peaks; no compressor pumping between rests."""
    x = x - np.mean(x,axis=0)
    # Reserve the raw balance of score vs foley in the bank rather than normalize each event in-game.
    x = (x / max(float(np.max(np.abs(x))),1e-8)).astype(F)
    x = np.tanh(x*1.15)/np.tanh(1.15)*peak
    if not loop:
        for i in [0,-1]:
            n = min(round(.004*SR) if i==0 else round(.025*SR),len(x)//4)
            if i==0: x[:n]*=np.linspace(0,1,n,dtype=F)[:,None]
            else: x[-n:]*=np.linspace(1,0,n,dtype=F)[:,None]
    return np.ascontiguousarray(x,dtype=F)


def save(path,x):
    path=OUT/path
    path.parent.mkdir(parents=True,exist_ok=True)
    # Do not replace verified media with a truncated container after an interrupted render.
    with tempfile.NamedTemporaryFile(dir=path.parent, suffix=".tmp", delete=False) as handle:
        temp = handle.name
    try:
        if path.suffix==".wav":
            write_wav(temp, SR, np.rint(np.clip(x,-1,1)*32767).astype('<i2'))
        elif path.suffix==".ogg":
            subprocess.run(["ffmpeg","-v","error","-y","-f","f32le","-ar",str(SR),
                            "-ac","2","-i","pipe:0","-c:a","libvorbis","-flags:a","+bitexact",
                            "-fflags","+bitexact","-serial_offset","157","-q:a","3",
                            "-metadata","artist=GLAZIER","-metadata","title="+path.stem,
                            "-f","ogg",temp],input=x.astype('<f4',copy=False).tobytes(),check=True)
        else:
            raise ValueError(path)
        os.chmod(temp, 0o644)
        os.replace(temp,path)
    finally:
        if os.path.exists(temp):
            os.unlink(temp)
