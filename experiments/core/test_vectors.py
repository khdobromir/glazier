"""Cross-check authored TOI fixtures on an independent clipped parameter interval."""
import json
from pathlib import Path
import unittest

C = json.loads((Path(__file__).parent/'sweep-vectors.json').read_text())

def first_contact(v):
    start,end,delta,b,h=v['from'],v['to'],v['box_delta'],v['box'],v['half']
    lo,hi=0.0,1.0
    for axis in (0,1):
        a,bound=b[axis]-h[axis],b[2+axis]+h[axis]
        d=end[axis]-start[axis]-delta[axis]
        if d==0:
            if not a<=start[axis]<=bound: return None
        else:
            t=sorted(((a-start[axis])/d,(bound-start[axis])/d))
            lo=max(lo,t[0]); hi=min(hi,t[1])
            if lo>hi: return None
    return lo

class TestSweepVectors(unittest.TestCase):
    def test_enter_times(self):
        for v in C['cases']:
            with self.subTest(v=v['name']):
                t=first_contact(v)
                if v['enter'] is None: self.assertIsNone(t)
                else: self.assertAlmostEqual(t,v['enter'],places=9)
    def test_contact_order(self):
        for seq in C['orders']:
            with self.subTest(seq=seq['input']):
                log=[]; hit=set()
                for _,kind,target in sorted(seq['input'],key=lambda e:(e[0],['solid','enemy','pickup'].index(e[1]),e[2])):
                    if kind=='enemy':
                        if target not in hit: log.append('hit:'+target); hit.add(target)
                    else:
                        log.append(('lodge:' if kind=='solid' else 'catch:')+target); break
                self.assertEqual(log,seq['resolve'])
