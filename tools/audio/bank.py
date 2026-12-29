"""Generate the lightweight runtime bank; all paths are relative to assets/audio."""
from __future__ import annotations
import json
from instruments import OUT
from score import BOSSES, REGIONS
from foley import VARIANTS

# Per-voice gain, re-trigger floor in ms. Settings scale these values, not the other way round.
GAINS={
 "step_light":(-14,110),"step_mid":(-14,110),"step_heavy":(-14,110),"land":(-8,115),"jump":(-11,70),
 "dash":(-8,100),"lunge":(-8,75),"draw":(-8,110),"launch":(-7,100),"lodge":(-8,65),"recall":(-7,85),
 "catch":(-8,80),"blocked":(-7,160),"weld":(-4,175),"heat":(-8,130),"split":(-7,110),"snap":(-8,90),
 "hit":(-7,65),"chip":(-10,65),"hurt":(-3.5,145),"strain":(-8,300),"transfer":(-5,300),
 "signature":(-4,600),"death":(-3,750),"kiln":(-6,650),"exchange":(-6,350),"unlock":(-5,600),
 "telegraph":(-5.5,120),"ui_move":(-14,80),"ui_accept":(-10,100),"ui_back":(-11,100),
 "crack_lr":(-6,230),"crack_rl":(-6,230),"tool":(-15,260),"bellows":(-14,1100),
 "boss_break":(-4,620),"hinge":(-9,230),"parry":(-6,105),"shatter":(-6,170),
 "impact_thin":(-10,95),"impact_thick":(-8,135),
}
def make():
    regions={n:{"base":"music/"+n+".ogg","encounter":"music/"+n+"_encounter.ogg",
                 "ambience":"ambience/"+n+".ogg"} for n in REGIONS if n not in ("intro","ending")}
    bosses={n:{k:"boss/"+n+"_"+k+".ogg" for k in ("base","pressure")} for n in BOSSES}
    sfx={}
    for n,count in VARIANTS.items():
        db,ms=GAINS[n];files=["sfx/"+n+(f"_{i+1:02d}" if count>1 else "")+".wav" for i in range(count)]
        sfx[n]={"files":files,"gain_db":db,"cooldown_ms":ms}
    return {"schema":1,"sample_rate":32000,"regions":regions,"bosses":bosses,
            "oneshots":{"intro":"music/intro.ogg","ending":"music/ending.ogg"},
            "mix":{"music_db":-2.0,"effects_db":-2.5,"ambience_db":-4.0,
                   "crossfade_ms":850,"encounter_fade_ms":600,"pause_music_db":-13.0,
                   "fracture_quiet_ms":630,"postdeath_quiet_ms":950},
            "sfx":sfx}
if __name__=="__main__":
    (OUT/"bank.json").write_text(json.dumps(make(),indent=2,ensure_ascii=False)+"\n")
