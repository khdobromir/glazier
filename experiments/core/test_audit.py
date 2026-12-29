"""QA oracle self-tests; these do not exercise the engine. Seed printed at failure."""
import copy
import json
import random
import unittest
from audit import audit, check, unique

M={f'p{n}':dict(origin='origin.'+str(n),mark='etch.'+str(n),voice='voice.'+str(n),glass='amber') for n in range(10)}
S=dict(tick=120,room='courts',heat=100,abilities=['return_cut','weld','draw','conduct','transfer'],
       plates={k:(dict(tag='body',slot=n,claim='player') if n<8 else
                  dict(tag='fixture',room='courts',xy=[n,0],anchor='bench.'+str(n),claim='world'))
               for n,k in enumerate(M)})
def loc(t,**data): return dict(tag=t,claim='player',room='courts',xy=[2,0],**data)
def observed(b,n,op,**args):
    audit(dict(manifest=M,initial=b,steps=[dict(after=n,op=op,**args)]))

class TestLedgerOracle(unittest.TestCase):
    def test_idle(self):
        n=copy.deepcopy(S); n['tick']+=80; observed(S,n,'wait')
        n['heat']-=1
        with self.assertRaisesRegex(ValueError,'heat dripped'): observed(S,n,'wait')
    def test_swap_full(self):
        n=copy.deepcopy(S); n['plates']['p0']=dict(S['plates']['p8'])
        n['plates']['p8']=dict(S['plates']['p0'])
        observed(S,n,'swap',incoming='p8',outgoing='p0')
        n['plates']['p0']['xy']=[0,0]
        with self.assertRaisesRegex(ValueError,'outgoing'): observed(S,n,'swap',incoming='p8',outgoing='p0')
    def test_min_and_blade(self):
        n=copy.deepcopy(S)
        for k in list(n['plates'])[:8]: n['plates'][k]=loc('loose')
        with self.assertRaisesRegex(ValueError,'protection'): check(M,n)
        n['plates']['p0']=dict(S['plates']['p0']); n['plates']['p1']=dict(S['plates']['p1'],tag='weapon')
        check(M,n)
        n['plates']['p1']['slot']=0
        with self.assertRaisesRegex(ValueError,'occupied slot'): check(M,n)
    def test_recall_rejects_bridge_remote_and_unannealed(self):
        safe=copy.deepcopy(S); safe['plates']['p0']=loc('loose')
        after=copy.deepcopy(safe); after['plates']['p0']=loc('return',**{'pass':1})
        observed(safe,after,'recall')
        for src in [loc('support',anchor='seam'),dict(loc('loose'),room='garden'),
                    loc('loose',ready=121),dict(loc('loose'),claim='world'),loc('carried',carrier='bag',mode='held')]:
            b=copy.deepcopy(safe); b['plates']['p0']=src
            with self.assertRaisesRegex(ValueError,'invalid return'): observed(b,after,'recall')
        after['plates']['p0']['hit']=['mantis','mantis']
        with self.assertRaisesRegex(ValueError,'repeat hit'): check(M,after)
    def test_transfer_leaves_all_plates(self):
        b=copy.deepcopy(S); b['plates']['p7']=loc('support',anchor='seam')
        n=copy.deepcopy(b)
        for k in list(M)[:7]: n['plates'][k]=loc('loose'); n['plates'][k]['xy']=[1,1]
        n['plates']['p7']=dict(tag='body',claim='player',slot=1)
        observed(b,n,'transfer',to='p7',source_xy=[1,1])
        n['plates']['p2']['xy']=[2,0]
        with self.assertRaisesRegex(ValueError,'former body'): observed(b,n,'transfer',to='p7',source_xy=[1,1])
    def test_rejected_operation_has_no_cost(self):
        observed(S,S,'reject'); n=copy.deepcopy(S); n['heat']-=25
        with self.assertRaisesRegex(ValueError,'rejection mutated'): observed(S,n,'reject')
    def test_exit_settles_on_departure_side(self):
        b=copy.deepcopy(S); b['plates']['p0']=loc('flight',velocity=[25,0],**{'pass':5})
        n=copy.deepcopy(b); n['room']='cistern'; n['plates']['p0']=loc('collector')
        observed(b,n,'exit')
        n['plates']['p0']['room']='cistern'
        with self.assertRaisesRegex(ValueError,'escaped cargo'): observed(b,n,'exit')
    def test_rollback_checks_whole_world(self):
        saved=copy.deepcopy(S); saved['flags']=[]
        later=copy.deepcopy(saved); later['flags']=['boss']; later['tick']+=250
        observed(later,saved,'rollback',safe=saved)
        with self.assertRaisesRegex(ValueError,'mixed checkpoint'): observed(later,later,'rollback',safe=saved)
    def test_reject_truncated_or_duplicate_manifest(self):
        n=copy.deepcopy(S); del n['plates']['p8']
        with self.assertRaisesRegex(ValueError,'lost'): check(M,n)
        with self.assertRaisesRegex(ValueError,'duplicate'): json.loads('{"p0":1,"p0":2}',object_pairs_hook=unique)
    def test_interleaved_full_swaps(self):
        # Generate plausible *observations*, not a simulator. Mutate traces to ensure the oracle catches lost identity.
        seed=40273; rng=random.Random(seed); b=copy.deepcopy(S)
        for seq in range(1000):
            held=[k for k,p in b['plates'].items() if p['tag']=='body']; others=sorted(set(M)-set(held))
            i,j=rng.choice(others),rng.choice(held); n=copy.deepcopy(b); n['tick']+=1
            n['plates'][i],n['plates'][j]=n['plates'][j],n['plates'][i]
            with self.subTest(seed=seed,step=seq,swap=(i,j)):
                observed(b,n,'swap',incoming=i,outgoing=j)
                bad=copy.deepcopy(n); bad['plates'][j]=dict(bad['plates'][i])
                with self.assertRaisesRegex(ValueError,'occupied slot'): check(M,bad)
            b=n

if __name__=='__main__': unittest.main()
