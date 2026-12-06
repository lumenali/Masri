"""Run from repository root: python -m backend.download_models [--all]."""
import argparse
from huggingface_hub import snapshot_download
from backend.models import *

def download_nllb():
    snapshot_download(NLLB_REPO, revision=NLLB_REV, local_dir=MODEL_ROOT/'nllb',
        allow_patterns=['*.json','model.bin','*.model','*.txt','README.md'])

def convert(repo, revision, name):
    from ctranslate2.converters import TransformersConverter
    source = snapshot_download(repo, revision=revision, local_dir=MODEL_ROOT/(name+'-source'),
        allow_patterns=['config.json','generation_config.json','tokenizer_config.json',
            'special_tokens_map.json','vocab.json','*.spm','model.safetensors','README.md','LICENSE','NOTICE'])
    target=MODEL_ROOT/name
    if not (target/'model.bin').exists():
        TransformersConverter(source).convert(str(target), quantization='int8', force=True)

if __name__ == '__main__':
    p=argparse.ArgumentParser();p.add_argument('--all',action='store_true');a=p.parse_args()
    convert(MASRAWY_REPO,MASRAWY_REV,'masrawy')
    convert(REVERSE_REPO,REVERSE_REV,'reverse')
    if a.all:
        download_nllb()
        convert(MARIAN_REPO,MARIAN_REV,'marian')
