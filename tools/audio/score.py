"""Form, voicings and meters of the original score. Times are quarter-note units."""
from __future__ import annotations

from instruments import Field, master, save
from dataclasses import dataclass
import argparse

# Plain pitch names are used only inside this score. Integer register in the voicings
# matters: the middle of the mix is left open for the returning plate.
SHAPES = {
 "D":(38,45,52,53,60,64), "B":(35,42,50,53,57,64), "G":(31,43,50,57,59,64),
 "F":(41,48,55,57,60,64), "A":(33,45,52,55,59,62), "E":(40,47,50,55,57,62),
 "C":(36,43,50,52,57,59), "H":(37,44,51,54,59,63), "J":(39,46,53,55,60,65),
 "L":(32,44,51,55,58,63), "K":(34,41,48,50,55,60), "I":(30,42,49,54,57,61),
}
# Melody fragments: (onset as fraction of bar, scale/voicing member, octave displacement, duration fraction).
# Their order, contour, breath, and instrumentation are composed, not sampled from songs.
LINES = [
 [(0.23,4,0,.25),(.57,3,0,.15),(.81,5,0,.15)],
 [(.06,3,0,.42),(.63,2,0,.26)],
 [(.14,5,0,.22),(.47,3,0,.33),(.86,4,0,.1)],
 [(.33,2,0,.45)],
 [(.0,4,0,.18),(.255,2,0,.25),(.62,3,0,.32)],
 [(.12,3,0,.36),(.61,5,0,.12),(.79,4,0,.12)],
 [(.08,5,0,.5),(.69,2,0,.20)],
 [],
]
@dataclass(frozen=True)
class Piece:
    bpm: int
    meters: tuple
    chords: str
    phrase: tuple
    move: int=0

REGIONS = {
 "copper": Piece(54,(4,4,5,3),"DBGF DAEC FDGB GEDA",(3,7,0,1,7,5,3,7,4,1,7,6,2,7,3,1)),
 "garden": Piece(74,(7,5,6,4),"CEGB EDCA GFBE JGEA",(0,1,5,7,2,4,1,3,6,5,7,2,0,1,4,3),5),
 "tide": Piece(52,(5,4,5,4),"IEBI HKAI JHBI EAID",(6,7,1,4,3,5,7,1,6,7,3,0,2,7,3,5),0),
 "cathedral": Piece(49,(4,5,3,4),"JLKJ CKLJ HBEJ KLHJ",(3,7,1,6,7,3,2,7,0,1,7,5,3,7,1,6),-1),
 "foundry": Piece(49,(5,4,6,3),"DGBA CFEA JBDE HJGD",(3,7,7,2,7,7,1,7,6,7,3,7,7,5,7,7)),
 "intro": Piece(59,(3,4,4,3),"DBGC EFDG",(3,1,7,5,3,4,1,7)),
 "ending": Piece(54,(5,3,4,4),"DGBE CFLJ GCED",(3,1,4,7,5,0,7,3,6,5,1,3)),
}
# Separate forms for the arenas. Pressure can enter on *any* beat of the base.
BOSSES = {
 "collector": Piece(87,(5,5,3,4),"DBDF DGBA BFED GCAD",(3,0,3,1,4,7,5,1,6,7,0,4,2,1,3,7),0),
 "gardener": Piece(103,(7,5,7,5),"CEJG FEGC BJCE GJFA",(5,1,0,7,2,4,5,1,4,2,7,6,5,3,2,1),5),
 "ferryman": Piece(88,(6,4,4,6),"IBHK JIAB AHIE KJBI",(6,0,4,1,5,2,3,7,1,4,0,7,3,1,6,4)),
 "choir": Piece(67,(4,3,5,4),"JHLK FJLJ ILJF LKJH",(1,7,6,4,5,3,0,7,3,5,7,0,6,4,1,7),-1),
 "restorer": Piece(92,(5,4,6,3),"KCEH GCJH CFBE HKGC",(2,4,3,7,0,1,0,6,5,7,1,3,0,2,7,4),1),
 "last_form": Piece(78,(3,5,4,7),"DHJE CKBD JCEG FBAD",(3,7,4,2,7,5,0,6,7,1,4,0,6,3,7,5)),
}


def chart(piece):
    sec=60/piece.bpm; off=0; bars=[]
    for i,k in enumerate(piece.chords.replace(" ","")):
        m=piece.meters[i%len(piece.meters)]
        notes=[v+piece.move for v in SHAPES[k]]
        bars.append((i,off,m,notes,LINES[piece.phrase[i%len(piece.phrase)]%8]))
        off+=m*sec
    return sec,off,bars


def region(name):
    piece=REGIONS[name]
    sec,span,bars=chart(piece)
    loop=name not in ("intro","ending")
    field=Field(span+(0 if loop else 3.2),name,loop)
    for i,start,m,n,melody in bars:
        b=sec*m
        def put(fr,ins,p,lg,gain,pan=0):
            field.put(start+b*fr,ins,p,b*lg,gain,pan,.009 if fr>.03 else 0)
        def line(ins,gain,pan,shift=0):
            for fr,j,k,d in melody: put(fr,ins,n[j]+k+shift,d,gain,pan)
        if name in ("copper","intro"):
            put(.02,"bass",n[0],.72 if i%3 else .88,.40,-.21)
            if i%4!=3: put(.22,"alto",n[2],.54,.19,.23)
            if i%3==0: put(.57,"flute",n[3],.29,.125,.43)
            if i%3!=1: line("felt",.36,-.09)
            if i%4==2: put(.76,"pizz",n[1],.2,.23,-.33)
        elif name=="garden":
            if i%4!=3: put(.02,"alto",n[1],.71,.29,-.29)
            put(.27,"glass",n[2],.49,.18,.38)
            line("glass",.42,-.14)
            # Unequal repeated 3+2+2 or 3+2 groupings; the accent displaces the bass.
            for j in (0,3,5):
                if j<m and not(i%4==3 and j>0): put(j/m,"pizz",n[(1,2,3)[(j+i)%3]],.12,.28-(j*.012),.21)
            if i%3==1: put(.61,"flute",n[4],.26,.20,-.44)
        elif name=="tide":
            put(.01,"tide",n[0],.80,.35,-.2)
            if i%4!=3: put(.2,"tide",n[2],.68,.22,.35)
            line("flute" if i%4==2 else "tide",.255,-.12)
            for j in range(1,m+1):
                if (i+j)%3!=0:
                    put((j-.38)/m,"pebble",n[(j+i)%4]+12,.14,.34 if j%3==0 else .19,(-.5,.32,-.21)[j%3])
            if i%4==2: put(.0,"bowl",n[1],.36,.21,.38)
        elif name=="cathedral":
            put(.00,"organ",n[0]-(12 if i%5==1 else 0),.81,.42,-.07)
            if i%4!=3: put(.05,"organ",n[2],.68,.22,.23)
            line("choir",.30,-.24)
            if i%3==1: put(.41,"choir",n[4],.44,.20,.38)
            if i in (0,7,11,14): put(.76,"pin",n[4]+12,.15,.13,.47)
        elif name=="foundry":
            # Whole bars with no notes are authored; never fill these with a drone.
            if i in (0,6,10): put(.14,"felt",n[2],.1,.23,-.24)
            if i in (3,8): put(.31,"glass",n[4],.18,.19,.30)
            if i in (6,13): put(.59,"tide",n[3],.32,.15,-.30)
            if i in (0,8,13): put(.69,"bowl",n[1],.23,.19,.18)
        else:
            # At the window the workshop and greenhouse finally occupy the same space.
            put(.0,"bass",n[0],.77,.32,-.17)
            if i<9: put(.12,"alto",n[2],.65,.18,.27)
            line("felt" if i<5 else "glass",.33,-.18)
            if 3<=i<=8: put(.53,"choir",n[3],.36,.20,.31)
            if i>=9: put(.26,"felt",n[2],.34,.25,.13)
            if i==len(bars)-1: put(.41,"glass",n[4],.54,.22,.25)
    wet,scale={"copper":(.21,.6),"garden":(.32,1.),"tide":(.32,1.27),
               "cathedral":(.62,2.1),"foundry":(.38,1.43),"intro":(.32,.85),"ending":(.44,1.32)}[name]
    field.room(scale,wet)
    gain={"foundry":.23,"intro":.46,"ending":.47}.get(name,.43)
    save("music/"+name+".ogg",master(field.x,gain,loop))


def encounter(name):
    """Same sample length/form as exploration loop. Run silently until a threat is active."""
    piece=REGIONS[name]; sec,span,bars=chart(piece)
    f=Field(span,name+"/encounter",True)
    pulse={"copper":"pizz","garden":"pizz","tide":"pebble","cathedral":"organ","foundry":"pulse"}[name]
    for i,start,m,n,melody in bars:
        if name=="foundry" and i%3!=0:continue
        for j in range(m):
            if (j+i)%3==1:continue
            f.put(start+sec*(j+.11),pulse,n[1+((i+j)%3)],sec*(.32 if j else .76),
                  (.22 if j else .38), .28 if j%2 else -.22)
        if i%2==0:
            f.put(start+sec*(m-.62),"tam" if name!="tide" else "pebble",n[0],.25,.25,-.11)
    f.room(1.52 if name=="cathedral" else .85,.22)
    save("music/"+name+"_encounter.ogg", master(f.x,.13 if name=="foundry" else .21,True))


def boss(name,layer):
    piece=BOSSES[name]; sec,span,bars=chart(piece)
    field=Field(span,name+"-"+layer,True)
    base_voice,mel_voice,hit,pressure_voice = {
        "collector":("bass","felt","tam","pizz"),
        "gardener":("alto","glass","pin","pizz"),
        "ferryman":("tide","flute","pebble","tide"),
        "choir":("organ","choir","bowl","choir"),
        "restorer":("pizz","felt","tam","pin"),
        "last_form":("bass","glass","bowl","organ")}[name]
    for i,start,m,n,melody in bars:
        b=m*sec
        def put(fr, ins,p,lg,gain,pan=0):field.put(start+b*fr,ins,p,b*lg,gain,pan,.006 if fr else 0)
        if layer=="base":
            put(0,base_voice,n[0],.71,.51,-.22)
            if i%4!=3: put(.23,base_voice,n[2],.45,.24,.25)
            for fr,j,k,d in melody: put(fr,mel_voice,n[j]+k,d,.40,-.05)
            # Boss-specific ostinato, articulated rather than a constant drum loop.
            patterns={"collector":(0,2.5),"gardener":(.5,3,5.5),"ferryman":(.75,2.25,4.0),
                "choir":(0,),"restorer":(0,1.25,3.5),"last_form":(0,2.5,4.5)}
            for j,beat in enumerate(patterns[name]):
                if beat<m: put(beat/m,hit,n[j%2]+(12 if name in ("gardener","ferryman") else 0),.15,
                               .25 if j==0 else .18,(-.1,.38,-.4)[j%3])
        else:
            # Written counter-voice, not a louder copy of the complete base.
            for j in range(m*2):
                k=(j+i)%7
                if k not in (0,3,5) or (i%4==3 and k==3): continue
                z=(j+.22)/(m*2)
                if z>=1:continue
                put(z,pressure_voice,n[(2,3,1,4)[(i+j)%4]],
                    .21 if name in ("choir","ferryman") else .09,
                    (.28 if k==0 else .17),(-.36,.47,.23)[k%3])
            if i%2==0:
                put(.0,"pulse",n[0]-5,.16,.32,0)
                if name not in ("choir","last_form"): put(.53,"tam",n[0],.11,.16,.32)
    field.room(1.7 if name=="choir" else .85,.38 if name=="choir" else .23)
    save("boss/"+name+"_"+layer+".ogg",master(field.x,.45 if layer=="base" else .23,True))


if __name__=="__main__":
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("names",nargs="*",help="named region, boss or all (default)")
    args=ap.parse_args(); todo=args.names or list(REGIONS)+[n+"_encounter" for n in REGIONS if n not in ("intro","ending")]+list(BOSSES)
    for n in todo:
        print(n,flush=True)
        if n in REGIONS:region(n)
        elif n.endswith("_encounter") and n.removesuffix("_encounter") in REGIONS:
            encounter(n.removesuffix("_encounter"))
        elif n in BOSSES:
            for layer in ("base","pressure"): boss(n,layer)
        else:raise SystemExit("unknown score: "+n)
