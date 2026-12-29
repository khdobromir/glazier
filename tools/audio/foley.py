"""Small-scale modal foley and acoustic environments; all exciters generated here."""
from __future__ import annotations
import math
import argparse
import numpy as np
from instruments import SR,F,TAU,Field,filtered,body,mode,seconds,gel,master,save,rng_for

MODES={
    "chip":((1,.78,.13),(2.21,.28,.085),(3.86,.13,.048),(5.63,.042,.024)),
    "cast":((1,.86,.54),(1.41,.38,.32),(2.55,.29,.26),(4.13,.14,.12),(6.1,.033,.066)),
    "copper":((1,.81,.083),(1.48,.55,.045),(2.25,.25,.034),(3.5,.12,.02)),
    "cup":((1,.83,.68),(2.62,.28,.42),(3.42,.16,.29),(5.14,.051,.15)),
    "beam":((1,.65,.14),(1.085,.46,.075),(1.89,.23,.041),(3.71,.12,.023)),
}
def struck(kind,f,sec,r,rough=.12):
    t=seconds(sec); ring=body(t,f,MODES[kind])
    attack=filtered(r,len(t),250,3650)*np.exp(-t/.008)*np.minimum(1,t/.0014)
    return (ring+rough*attack)*gel(t,.001,max(.002,sec-.045),.045)

def hush(r,d,lo,hi,a=.012,gate=.03):
    t=seconds(d)
    return filtered(r,len(t),lo,hi)*gel(t,a,gate,d-gate)

def sweep(f0,f1,d):
    t=seconds(d); k=math.log(f1/f0)/d
    return np.sin(TAU*f0*np.expm1(k*t)/k)*gel(t,.012,.12*d,.88*d)

def target(name,idx=0):
    r=rng_for("foley",name,idx)
    offset = (1,.955,1.052,.981)[idx%4]
    dur={"step_light":.22,"step_mid":.23,"step_heavy":.27,"land":.42,"jump":.23,"dash":.27,
         "lunge":.27,"draw":.49,"launch":.31,"lodge":.32,"recall":.45,"catch":.41,
         "blocked":.35,"weld":.72,"heat":.61,"split":.61,"snap":.53,"hit":.42,
         "chip":.28,"hurt":.61,"strain":.68,"transfer":.85,"signature":1.02,
         "death":1.81,"kiln":1.49,"exchange":.73,"unlock":1.57,"telegraph":.56,
         "ui_move":.16,"ui_accept":.27,"ui_back":.22,"crack_lr":.78,"crack_rl":.78,
         "tool":.28,"bellows":1.32,"boss_break":1.27,"hinge":.62,
         "parry":.40,"shatter":.89,"impact_thin":.32,"impact_thick":.84}
    field=Field(dur[name],name+str(idx))
    def m(fr,k,hz,secs,g=1,p=0):field.add(fr,struck(k,hz*offset,secs,r),g,p)
    def air(fr,d,lo,hi,g,a=.012,ga=.03,p=0):field.add(fr,hush(r,d,lo,hi,a,ga),g,p)
    def s(fr,l,h,d,g,p=0):field.add(fr,sweep(l*offset,h*offset,d),g,p)
    if name.startswith("step_"):
        mass=name.split("_")[1]; low={"light":180,"mid":132,"heavy":92}[mass]
        m(.0,"copper",low,.13,.73)
        m(.022,"beam",low*2.07,.15,.25,-.08)
        if mass=="heavy":m(.041,"cast",270,.18,.21,.08)
        if mass=="light":m(.016,"chip",960,.105,.15,.1)
        air(.0,.075,95,1200,.15)
    elif name=="land":
        m(0,"copper",81,.19,.95);m(.025,"cast",237,.32,.49,-.13);m(.053,"chip",965,.19,.16,.20)
    elif name in ("jump","dash","lunge","launch","draw","recall","heat","transfer"):
        gestures={
          "jump":(245,420,.15,370,1450,.11), "dash":(640,170,.20,280,1980,.27),
          "lunge":(570,220,.19,620,2670,.39), "launch":(290,920,.22,570,2410,.22),
          "draw":(167,518,.41,370,1960,.18), "recall":(1250,319,.37,920,3070,.11),
          "heat":(112,201,.40,190,1150,.31), "transfer":(165,752,.52,210,1820,.28)}
        lo,hi,d,al,ah,vol=gestures[name];s(.0,lo,hi,d,.44)
        air(0,d,al,ah,vol,a=.023,ga=.095)
        if name in ("launch","recall","draw"):m(.01,"chip",735 if name!="recall" else 514,.20,.27,.12)
        if name in ("heat","transfer"):m(.14,"cup",250,.45,.36,-.16)
        if name=="lunge":m(.03,"copper",425,.10,.26)
        if name=="transfer":m(.40,"cup",561,.38,.33,.2)
    elif name in ("lodge","catch","blocked","hit","chip","hurt","tool","parry","impact_thin","impact_thick"):
        impact={
         "lodge":("cast",410,.26,"copper",860,.19), "catch":("cup",339,.34,"chip",760,.22),
         "blocked":("beam",139,.27,"copper",270,.30),"hit":("copper",176,.21,"cast",350,.24),
         "chip":("chip",903,.20,"beam",315,.17),"hurt":("cast",216,.51,"chip",896,.27),
         "tool":("copper",410,.19,"chip",749,.11),"parry":("cup",391,.32,"copper",885,.21),
         "impact_thin":("chip",1001,.23,"copper",734,.13),"impact_thick":("cast",165,.76,"cup",316,.67)}
        a,f,d,b,fb,db=impact[name]
        m(0,a,f,d,.9,-.06);m(.023,b,fb,db,.31,.16)
        if name in ("hurt","chip"):m(.058,"chip",1181,.14,.18,-.21)
    elif name in ("weld","exchange","kiln","unlock"):
        if name in ("weld","kiln"):air(0,.37,150,1520,.23,.09,.18)
        tones={"weld":(289,302,443),"exchange":(472,353,541),"kiln":(212,317,441),
               "unlock":(341,521,469)}[name]
        for j,f in enumerate(tones):
            delay=(.0,.13,.24)[j]*(1.85 if name in ("kiln","unlock") else 1)
            m(delay,"cup" if j!=1 else "cast",f,.87 if name in ("kiln","unlock") else .39,.62-j*.09,(j-1)*.16)
    elif name in ("shatter","split","snap","strain","crack_lr","crack_rl","boss_break"):
        if name=="strain":
            s(.0,355,472,.58,.49);air(.11,.42,800,2300,.067,.09,.23)
            for j in range(3):m(.25+j*.09,"beam",605+j*48,.07,.17)
        else:
            width={"shatter":1,"split":.62,"snap":.4,"boss_break":1.3,
                   "crack_lr":1,"crack_rl":1}[name]
            m(0,"beam",205 if name!="boss_break" else 103,.24,.93)
            n=12 if name=="boss_break" else (5 if name=="snap" else 9)
            for j in range(n):
                u=j/(n-1); delay=.012+.48*width*u**1.25
                p=np.interp(u,[0,1],[-.82,.82]) * (-1 if name=="crack_rl" else 1)
                m(delay,("chip","cast","beam")[j%3],(475+730*r.random())*(.56 if j%3==1 else 1),
                  .11+.11*r.random(),(.5-.28*u),p)
            if name=="boss_break":m(.34,"cast",124,.80,.62,-.13)
    elif name=="signature":
        # Index is persistent; no random selection on body/world ownership change.
        fundamental=(463,412,498,367,518,442,395,548)[idx%8]
        for j,ratio in enumerate((1,1.205,1.007)):
            field.add((0,.149,.335)[j],struck("cup",fundamental*ratio,(.53,.39,.62)[j],r),(.70,.40,.81)[j],(-.11,.16,-.02)[j])
    elif name=="death":
        m(0,"cast",159,.64,.65);s(.080,289,69,.65,.26);air(.56,.85,120,670,.12,.18,.24)
    elif name=="telegraph":
        m(0,"beam",328,.16,.62);m(.12,"cup",524,.34,.68)
    elif name in ("ui_move","ui_accept","ui_back"):
        f={"ui_move":582,"ui_accept":436,"ui_back":525}[name]
        m(0,"copper",f,.088,.65)
        if name!="ui_move":m(.062,"chip",f*(1.25 if name=="ui_accept" else .75),.14,.45)
    elif name=="bellows":
        air(.0,.54,110,1280,.18,.11,.27,-.11);air(.66,.62,120,790,.17,.19,.32,.1)
    elif name=="hinge":
        m(.0,"beam",193,.27,.5);air(.03,.46,240,1260,.13,.06,.24)
        m(.39,"copper",316,.19,.39,.12)
    return field.x

VARIANTS={
 "step_light":4,"step_mid":4,"step_heavy":4,"land":3,"jump":2,"dash":2,"lunge":3,
 "draw":2,"launch":3,"lodge":3,"recall":2,"catch":3,"blocked":2,"weld":2,"heat":2,
 "split":2,"snap":2,"hit":3,"chip":3,"hurt":2,"strain":2,"transfer":1,
 "signature":8,"death":1,"kiln":1,"exchange":1,"unlock":1,"telegraph":2,"ui_move":2,
 "ui_accept":1,"ui_back":1,"crack_lr":2,"crack_rl":2,"tool":2,"bellows":2,
 "boss_break":1,"hinge":2,"parry":2,"shatter":2,"impact_thin":3,"impact_thick":3,
}
def effects():
    for name,count in VARIANTS.items():
        for i in range(count):
            save("sfx/"+name+(f"_{i+1:02d}" if count>1 else "")+".wav",master(target(name,i),.59))

def ambience(name):
    base={"copper":37,"garden":41,"tide":43,"cathedral":47,"foundry":53}[name]
    f=Field(base,"air/"+name,True); r=f.rng
    def noise(at,d,lo,hi,lev,a,g,p):
        f.add(at,hush(r,d,lo,hi,a,g),lev,p)
    def tap(at,k,hz,d,v,p):
        f.add(at,struck(k,hz,d,r),v,p)
    # Slow individual gusts rather than a strip of periodically reset white noise.
    for j in range(7):
        dur=r.uniform(5,12);at=j*base/7
        low,hi={"copper":(56,460),"garden":(100,1140),"tide":(94,880),
                "cathedral":(45,590),"foundry":(60,540)}[name]
        noise(at,dur,low,hi,.016 if name!="foundry" else .004,dur*.32,dur*.48,r.uniform(-.66,.66))
    if name=="copper":
        for j,at in enumerate([1.3,1.9,5.7,13.3,18.9,19.5,26.8,31.9]):
            tap(at,"copper" if j%3 else "beam",164+32*(j%3),.4,.15 if j<4 else .095,(-.53,.33,-.1)[j%3])
        for at in (3,15,28):noise(at,2.1,140,950,.022,.49,1.13,-.31)
    elif name=="garden":
        for j,at in enumerate((2.2,9.3,11.9,20.2,27.7,28.5,34.6,38.9)):
            tap(at,"cup" if j%4 else "beam",(597,316,466,742)[j%4],.57,.065 if j%3 else .11,(.6,-.41,.1)[j%3])
    elif name=="tide":
        for j in range(22):
            at=j*base/22+r.uniform(-.45,.45);t=seconds(.26);fq=r.uniform(460,840)
            f.add(at,mode(t,fq,.065,a=.003,slide=.62),r.uniform(.035,.12),r.uniform(-.7,.7))
        for at in (0,11.4,23.2,36.1):noise(at,4.7,170,1130,.026,1.8,2.7,.36)
    elif name=="cathedral":
        for at,h,p in ((3.7,105,-.5),(19.6,148,.63),(34.5,179,-.23)):
            tap(at,"cast",h,1.17,.145,p);tap(at+.48,"cast",h*.998,1.22,.023,-p)
    elif name=="foundry":
        tap(10.3,"beam",138,.34,.085,-.45);tap(37.8,"cast",249,.62,.045,.58)
    f.room({"cathedral":2.35,"foundry":1.63}.get(name,.9),.48 if name=="cathedral" else .24)
    gain={"foundry":.07,"copper":.18,"garden":.16,"tide":.18,"cathedral":.16}[name]
    save("ambience/"+name+".ogg",master(f.x,gain,True))

if __name__=="__main__":
    ap=argparse.ArgumentParser(description=__doc__);ap.add_argument("names",nargs="*");args=ap.parse_args()
    for n in args.names or ["effects","copper","garden","tide","cathedral","foundry"]:
        print(n,flush=True)
        if n=="effects":effects()
        else:ambience(n)
