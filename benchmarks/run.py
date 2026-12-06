"""Small reproducible chat diagnostic; references are authored, not a validated test corpus."""
import json,time,statistics,platform,sys
from pathlib import Path
from sacrebleu.metrics import CHRF, BLEU
from backend.engine import Engine
from backend.models import *

def main():
    root=Path(__file__).parent
    cases=json.loads((root/'cases.json').read_text(encoding='utf-8'))
    report={'platform':platform.platform(),'python':sys.version,'threads':4,
        'revisions':{'nllb':NLLB_REV,'marian':MARIAN_REV,'reverse':REVERSE_REV},
        'method':'20 authored synthetic pairs per direction; one reference; beam=4; emoji-preserving wrapper; cold load excluded; no native-speaker ratings',
        'systems':{}}
    systems=[('nllb','nllb','nllb'),('marian-pair','marian','reverse'),('masrawy-pair','masrawy','reverse')]
    if '--append-masrawy' in sys.argv:
        report=json.loads((root/'results.json').read_text(encoding='utf-8'))
        systems=systems[-1:]
    report['revisions']['masrawy']=MASRAWY_REV
    for label,forward,reverse in systems:
        print('Loading',label,flush=True); engine=Engine(forward,reverse)
        result={}
        for direction in ['en-arz','arz-en']:
            predictions=[];references=[];rows=[];times=[]
            for case in cases:
                source=case['en' if direction=='en-arz' else 'arz']
                reference=case['arz' if direction=='en-arz' else 'en']
                start=time.perf_counter();output=engine.translate(source,direction);seconds=time.perf_counter()-start
                predictions.append(output);references.append(reference);times.append(seconds)
                rows.append({'source':source,'reference':reference,'output':output,'seconds':round(seconds,3),'tag':case['tag']})
                print(label,direction,len(rows),round(seconds,2),flush=True)
            result[direction]={'chrF++':CHRF(word_order=2).corpus_score(predictions,[references]).score,
                'BLEU':BLEU().corpus_score(predictions,[references]).score,
                'median_seconds':statistics.median(times),'max_seconds':max(times),'rows':rows}
        report['systems'][label]=result
        del engine
        (root/'results.json').write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding='utf-8')
    print('Saved benchmarks/results.json',flush=True)
if __name__=='__main__':main()
