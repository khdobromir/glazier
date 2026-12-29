#!/usr/bin/env python3
"""Validate the shipped campaign manifest; graph assertions are not a playthrough."""
from __future__ import annotations

import argparse
import json
import math
import re
import sys
from collections import defaultdict, deque
from pathlib import Path

DEFAULT = Path(__file__).resolve().parents[1] / "design" / "world.json"
ID = re.compile(r"[a-z][a-z0-9._-]*\Z")
ABILITIES = {"return_cut", "weld", "draw", "conduct", "transfer"}


class ManifestError(ValueError):
    pass


def require(condition, message):
    if not condition:
        raise ManifestError(message)


def index(items, scope):
    result = {}
    for it in items:
        key = it["id"]
        require(isinstance(key, str) and ID.fullmatch(key) and key not in result,
                f"{scope}: invalid or duplicate ID {key!r}")
        result[key] = it
    return result


def finite(n):
    return type(n) in (float, int) and math.isfinite(n)


def coords(p, n, label):
    require(isinstance(p, list) and len(p) == n and all(map(finite, p)),
            f"{label}: expected {n} finite coordinates")


def check_feet(r, p, label):
    """Point support, not a proof of character clearance or jump reachability."""
    coords(p, 2, label)
    x, y = p
    require(0 <= x <= r["size"][0] and -2 < y < r["size"][1], f"{label}: out of bounds {p}")
    require(any(a-1e-6 <= x <= a+w+1e-6 and abs(y-b-h)<1e-5 for a,b,w,h in r["solids"]),
            f"{label}: no solid surface beneath feet at {p}")


def validate(d):
    require(d["schema"] == 1, "unsupported world schema")
    regions = index(d["regions"], "regions")
    rooms = index(d["rooms"], "rooms")
    links = index(d["links"], "links")
    abilities = index(d["abilities"], "abilities")
    enemies = index(d["enemies"], "enemies")
    bosses = index(d["bosses"], "bosses")
    npcs = index(d["npcs"], "npcs")
    require((len(regions), len(bosses), len(enemies)) == (5,6,16), "region/boss/enemy count mismatch")
    require(set(abilities)==ABILITIES and len(npcs)>=3 and 45<=len(rooms)<=60, "campaign budget/abilities mismatch")
    require(d["start"] in rooms, "missing start")
    require(len({tuple(r["map"]) for r in rooms.values()})==len(rooms), "duplicate map centre")
    flags, objects, seen_types, residents, active_boss = {}, [], set(), set(), set()
    plate_ids = index(d["initialPlates"], "initial plates")
    require(len(plate_ids)==8 and {v["slot"] for v in plate_ids.values()}==set(range(8)),
            "initial body is not exactly eight distinct slots")
    for r in rooms.values():
        rid=r["id"]
        require(r["region"] in regions and rid.startswith(r["region"]+"."), f"{rid}: bad region")
        coords(r["size"],2,rid); coords(r["map"],2,rid)
        require(0<r["floorCount"]<=len(r["solids"]),f"{rid}: floor count")
        for a in r["solids"]:
            coords(a,4,rid);x,y,s,h=a
            require(s>0 and h>0 and 0<=x<x+s<=r["size"][0]+1e-6 and y>=-2 and y+h<=r["size"][1],
                    f"{rid}: invalid solid {a}")
        for k in ("spawn","collector","checkpoint"):
            if k!="checkpoint" or r[k] is not None:
                check_feet(r,r[k],rid+"."+k)
        if r["boss"]:
            b=r["boss"];require(b in bosses and bosses[b]["room"]==rid and b not in active_boss,f"{rid}: bad boss {b}")
            require(r["checkpoint"] is not None,f"{rid}: no immediate arena retry")
            active_boss.add(b)
        for k in ("grants","features","stock","encounters"):
            for o in r[k]:
                objects.append(o)
                check_feet(r,o["at"],o["id"])
                if k=="grants":
                    f=o["flag"]
                    require(f not in flags and ID.fullmatch(f),f"duplicate or invalid flag {f}")
                    require(o["kind"] in {"learn","boss","lever","witness","epilogue"},f"invalid grant {o}")
                    if o["kind"]=="boss":
                        require(r["boss"]==f,f"wrong arena grant {f}")
                    if o["kind"]=="learn":
                        require(f in abilities,f"unknown power {f}")
                    flags[f]=rid
                if k=="features" and o["kind"]=="npc":
                    require(o["npc"] in npcs and npcs[o["npc"]]["room"]==rid,f"{rid}: unknown resident")
                    residents.add(o["npc"])
                if k=="features" and o["kind"]=="moving_platform":
                    for end in ("from","to"):
                        coords(o[end],2,o["id"])
                        x,y=o[end]
                        require(0<=x<=r["size"][0]-o["width"] and -2<y<r["size"][1],
                                f"{o['id']}: moving platform endpoint out of room")
                    require(o["width"]>0 and o["periodSeconds"]>0,f"{o['id']}: degenerate mover")
                if k=="stock":
                    require(o["id"] not in plate_ids and o["origin"]==rid and o["mark"] and o["voice"],
                            f"{o['id']}: ambiguous stock identity")
                    plate_ids[o["id"]]=o
                if k=="encounters":
                    require(o["enemy"] in enemies,f"{rid}: unknown enemy {o['enemy']}")
                    seen_types.add(o["enemy"])
        require(r["stock"],f"{rid}: no finite local reserve")
    obj=index(objects,"placed objects")
    require(active_boss==set(bosses) and seen_types==set(enemies) and residents==set(npcs),
            "unplaced encounter, boss or resident")
    require(ABILITIES<=set(flags) and set(bosses)<=set(flags),"power or boss lacks grant")
    require(all(v["mark"] and v["voice"] and v["origin"] in rooms for v in plate_ids.values()),"missing plate metadata")
    engravings=set()
    for pid,plate in plate_ids.items():
        glyph=plate["glyph"]; n=plate["voiceIndex"]
        require(type(n) is int and 0<=n<8 and plate["voice"]==f"signature_{n+1:02}",
                f"{pid}: invalid audio signature")
        require(glyph["motif"] in {"seed","bubble","diamond","arc","groove","dot","cuts","crescent"}
                and type(glyph["notches"]) is int and 1<=glyph["notches"]<=4
                and glyph["side"] in {"left","right","tip"} and glyph["rim"] in {"round","facet"},
                f"{pid}: invalid engraving")
        key=tuple(glyph[k] for k in ("motif","notches","side","rim"))
        require(key not in engravings, f"{pid}: duplicate engraving");engravings.add(key)
    require(len({v["audioKey"] for v in regions.values()})==len(regions),"ambiguous regional audio")
    def requirements(o):
        p=o["requires"]
        require(isinstance(p,list) and len(p)==len(set(p)) and not(set(p)-set(flags)),f"{o['id']}: unknown/repeated prerequisite")
    for r in rooms.values():
        for g in r["grants"]:
            requirements(g)
    doors=defaultdict(list)
    for l in links.values():
        a,b=l["a"],l["b"]
        require(a in rooms and b in rooms and a!=b,f"{l['id']}: invalid endpoints")
        requirements(l)
        for k,room in (("atA",a),("atB",b)):
            check_feet(rooms[room],l[k],l["id"]+"."+k)
            p=l[k];require(all(math.dist(p,q)>=1.1 for q in doors[room]),f"{room}: overlapping door hotspots")
            doors[room].append(p)
        if "challenge" in l:
            c=l["challenge"];joint=obj.get(c["flag"],{})
            require(c["side"]=="a" and c["retreat"] is True and joint in rooms[a]["features"]
                and joint.get("kind")=="route_joint" and joint.get("link")==l["id"] and c["action"]==joint["action"]
                and joint["at"]==l["atA"],f"{l['id']}: missing matching joint")
            actions={"weld_draw":{"weld","draw"}, **{f:{f} for f in ABILITIES}}
            require(c["action"] in actions and actions[c["action"]]<=set(l["requires"]), f"{l['id']}: physical action not in requirements")
    e=d["ending"]
    require(e["arena"]==bosses["last_form"]["room"] and flags["credits"]==e["epilogue"] and e["postCredits"] in rooms,"bad ending refs")
    require({v["id"] for v in e["variants"]}=={"window","lamp"} and len(e["credits"])>=3,"incomplete ending")
    return rooms,flags,len(plate_ids)


class Model:
    """Only progression flags. Non-consuming edge latches are redundant here:
    on normal traversal an eligible learned action is assumed executable; on
    worst-case retreat every outbound joint is treated as dismantled/closed.
    Voluntary gift, swaps and the optional ending variant do not affect a door.
    Actual collision, inventory transactions, combat and controls need separate tests.
    """
    def __init__(self,d,rooms,flags):
        self.rooms=rooms; self.start=(d["start"],0)
        self.bits={f:1<<i for i,f in enumerate(sorted(flags))}
        self.neighbours=defaultdict(list);self.grants=defaultdict(list)
        for l in d["links"]:
            mask=self.mask(l["requires"])
            self.neighbours[l["a"]].append((l["b"],mask,bool(l.get("challenge")),l["secret"]))
            self.neighbours[l["b"]].append((l["a"],mask,False,l["secret"]))
        for r in rooms.values():
            for g in r["grants"]:
                self.grants[r["id"]].append((self.bits[g["flag"]], self.mask(g["requires"]),g["flag"]))
    def mask(self, flags):
        return sum(self.bits[f] for f in flags)
    def walk(self,start=None,ban=0,skip_secrets=False,forbid_regions=()):
        start=start or self.start; queue=deque([start]); parent={start:None}
        while queue:
            s=queue.popleft();room,fs=s
            children=[(dst,fs) for dst,req,_,secret in self.neighbours[room] if req&fs==req and not(secret and skip_secrets)
                      and self.rooms[dst]["region"] not in forbid_regions]
            children.extend((room,fs|bit) for bit,req,_ in self.grants[room] if bit&fs==0 and bit&ban==0 and req&fs==req)
            for child in children:
                if child not in parent:
                    parent[child]=s;queue.append(child)
        return parent
    def goal(self,reached,mask,room=None):
        return next((s for s in reached if s[1]&mask==mask and (not room or room==s[0])),None)
    def safe_retreat(self,room,fs):
        # No stock/recall, no ability or boss grants, no forward challenge;
        # destroyed constructed treads are NOT modeled as available.
        todo=[room]; seen={room}
        for r in todo:
            if self.rooms[r]["checkpoint"] is not None:
                return True
            for dst,req,joint,_ in self.neighbours[r]:
                if not joint and fs&req==req and dst not in seen:
                    todo.append(dst);seen.add(dst)
        return False


def witness(parent,node):
    steps=[]
    while node is not None:
        steps.append(node);node=parent[node]
    return list(reversed(steps))


def verify_routes(d,rooms,flags,route=None):
    m=Model(d,rooms,flags);full=m.walk(); seen={r for r,_ in full}
    require(seen==set(rooms),"unreachable rooms: "+str(set(rooms)-seen))
    require(m.goal(full,m.mask(flags)),"no single playthrough can acquire all permanent flags")
    mincheck=set(full)
    for r,f in mincheck:
        require(m.safe_retreat(r,f),f"one-plate, exhausted stock: no static graph retreat from {r} flags={f:x}")
    no_secret=m.walk(ban=m.bits["restorer"],skip_secrets=True)
    require(m.goal(no_secret,m.bits["credits"]),"mandatory campaign needs a secret")
    for power in ABILITIES:
        incomplete=m.walk(ban=m.bits[power])
        require(not m.goal(incomplete,m.bits["credits"]),f"credits bypass {power}")
    for first,second,first_power,second_power in [('gardener','ferryman','weld','draw'),('ferryman','gardener','draw','weld')]:
        other_region="tide" if first=="gardener" else "garden"
        unlocked=m.walk(ban=m.mask([second,second_power,'restorer']),skip_secrets=True,forbid_regions=(other_region,))
        a=m.goal(unlocked,m.mask([first,first_power]))
        require(a,f"can't clear {first} before {second_power}")
        continuation=m.walk(start=a,ban=m.bits['restorer'],skip_secrets=True)
        end=m.goal(continuation,m.bits['credits'])
        require(end,f"can't finish in order {first} > {second}")
        print(f"  {first} without visiting {other_region} -> {second} -> credits: OK (no secrets)")
        if route==first:
            trail=witness(unlocked,a)+witness(continuation,end)[1:]
            print("  Ordered navigation targets for input QA; these are NOT evidence of a playthrough:")
            for i,(r,fs) in enumerate(trail):
                if i==0 or trail[i-1][0]!=r:
                    print("    enter",r)
                else:
                    change=fs^trail[i-1][1]; print("    perform",next(k for k,bit in m.bits.items() if bit==change),"in",r)
    require(not m.goal(m.walk(ban=m.bits["collector"]),m.bits["weld"]) and not m.goal(m.walk(ban=m.bits["collector"]),m.bits["draw"]),
            "can skip first boss to acquire a branch ability")
    for banned in ("homecoming","bellows_open","gardener","ferryman","choir","last_form"):
        require(not m.goal(m.walk(ban=m.bits[banned]),m.bits["credits"]),f"skippable main beat {banned}")
    ended=m.goal(no_secret,m.bits['credits']);again=m.walk(start=ended)
    require({r for r,_ in again}==set(rooms),"an optional or earlier room locks after credits")
    print(f"  {len(full)} exact (room, progression flags) states; exhausted-stock retreat and postcredits revisit: OK")
    return len(full)


def load_manifest(path):
    def nodups(pairs):
        o={}
        for k,v in pairs:
            require(k not in o,f"duplicate JSON key {k}");o[k]=v
        return o
    with path.open(encoding="utf-8") as f:
        return json.load(f,object_pairs_hook=nodups)


def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument("manifest",type=Path,nargs="?",default=DEFAULT)
    p.add_argument("--route",choices=["gardener","ferryman"], help="print one ordered witness, without debug warps or granting any real items")
    args=p.parse_args()
    try:
        d=load_manifest(args.manifest)
        rooms,flags,plates=validate(d); verify_routes(d,rooms,flags,args.route)
    except (OSError,ValueError,TypeError,KeyError) as e:
        print(f"world validation failed: {e}",file=sys.stderr);return 1
    print(f"  {len(rooms)} rooms / {len(d['links'])} links / {plates} unique finite plates")
    print("Validated manifest and abstract routes, not physical jumps, combat, duration, or an exported game.")
    return 0


if __name__=="__main__":
    sys.exit(main())
