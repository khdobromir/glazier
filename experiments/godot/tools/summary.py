#!/usr/bin/env python3
"""Aggregate presented-frame intervals (not GPU-only durations); nearest-rank percentiles."""
import csv,json,math,sys
from pathlib import Path
d=Path(sys.argv[1])
rows=list(csv.DictReader((d/'frames.csv').open()))
def stats(vals):
    v=sorted(vals); quant=lambda f: round(v[max(0,math.ceil(f*len(v))-1)],3)
    return dict(n=len(v),p50_ms=quant(.50),p95_ms=quant(.95),p99_ms=quant(.99),over_16_67_pct=round(100*sum(x>1000/60 for x in v)/len(v),2))
obj=json.loads((d/'info.json').read_text())
if (d/'process.json').exists():obj['process']=json.loads((d/'process.json').read_text())
obj['intervals']={p:stats([float(x['interval_ms']) for x in rows if x['phase']==p]) for p in ('idle','field','stress')}
print(json.dumps(obj,indent=2))
