"""Pinned model identities. No runtime requests to hosted inference services."""
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
MODEL_ROOT = ROOT / 'models'
NLLB_REPO = 'JustFrederik/nllb-200-distilled-600M-ct2-int8'
NLLB_REV = '302d78f00e6fdb50a1064059df7c392b735e9d05'
MARIAN_REPO = 'Omar-youssef/english-egyptian-arabic-translation-v1'
MARIAN_REV = '4992ca53e8b9477cdb1bc3e292279563b256b616'
REVERSE_REPO = 'miscovery/arabic-egyptian-to-english-77m'
REVERSE_REV = '9c2202be825dc4ea6ce6f3529fe392a5df6ae986'
MASRAWY_REPO = 'NAMAA-Space/masrawy-english-to-egyptian-arabic-translator-v2.9'
MASRAWY_REV = 'f6bf1426711797f73f9a8f911406d75789897d22'
