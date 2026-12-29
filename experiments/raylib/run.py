#!/usr/bin/env python3
"""Run the same study on a desktop context or Mesa Null. No package dependencies."""
from pathlib import Path
import argparse, json, subprocess, sys, tempfile
here=Path(__file__).resolve().parent
cli=argparse.ArgumentParser()
cli.add_argument('--binary',type=Path,required=True)
cli.add_argument('--assets',type=Path,default=here.parents[1]/'assets/art/generated')
known,rest=cli.parse_known_args()
def family(k):
    if k in ('flame','ember','rosemary'): return 4
    if k in ('opal','pearl'): return 3
    if k in ('lead','brass','bronze','char','ash'): return 1
    if k.startswith('fog_'): return 0
    return 2
with tempfile.TemporaryDirectory(prefix='glazier-study-') as tmp:
    preset=Path(tmp)/'palette.tsv'
    palette=json.loads((known.assets/'materials.json').read_text())
    with preset.open('w') as f:
        for name,p in palette.items():
            color=bytes.fromhex(p['srgb'].removeprefix('#'))
            print(name,*(x/255 for x in color),p['metallic'],p['roughness'],p['emission'],family(name),file=f)
    result=subprocess.run([known.binary.resolve(),'--shaders',here/'shaders','--assets',known.assets.resolve(),'--palette',preset,*rest],check=False)
    sys.exit(result.returncode)
