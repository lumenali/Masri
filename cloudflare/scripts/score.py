import json,statistics
from pathlib import Path
from sacrebleu.metrics import CHRF,BLEU
path=Path(__file__).resolve().parent.parent/'benchmarks/results.json'
report=json.loads(path.read_text(encoding='utf-8'))
for key,system in report['systems'].items():
    system['metrics']={}
    for direction,rows in system['directions'].items():
        predictions=[r['output'] if not r['error'] else '' for r in rows]
        references=[r['reference'] for r in rows]
        value={'samples':len(rows),'errors':sum(bool(r['error']) for r in rows),
            'chrF++':CHRF(word_order=2).corpus_score(predictions,[references]).score,
            'BLEU':BLEU().corpus_score(predictions,[references]).score,
            'median_seconds':statistics.median(r['seconds'] for r in rows)}
        system['metrics'][direction]=value
        print(key,direction,json.dumps(value))
path.write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
