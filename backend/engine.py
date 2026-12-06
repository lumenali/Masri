import os
os.environ['HF_HUB_OFFLINE']='1'
os.environ['HF_HUB_DISABLE_TELEMETRY']='1'
os.environ['TOKENIZERS_PARALLELISM']='false'
import threading
import emoji
from backend.models import MODEL_ROOT

class Engine:
    def __init__(self, forward='masrawy', reverse='reverse', threads=4):
        import ctranslate2
        from transformers import AutoTokenizer
        self.names={'en-arz':forward,'arz-en':reverse}
        self.models={}; self.tokenizers={}; self.lock=threading.Lock()
        for name in set(self.names.values()):
            folder=MODEL_ROOT/name
            tokfolder=folder if name=='nllb' else MODEL_ROOT/(name+'-source')
            self.tokenizers[name]=AutoTokenizer.from_pretrained(str(tokfolder),local_files_only=True)
            self.models[name]=ctranslate2.Translator(str(folder),device='cpu',compute_type='int8',
                inter_threads=1,intra_threads=threads)

    def translate_raw(self, text, direction):
        name=self.names[direction]; tok=self.tokenizers[name]
        if name=='nllb': tok.src_lang='eng_Latn' if direction=='en-arz' else 'arz_Arab'
        ids=tok.encode(text)
        if len(ids)>256: raise ValueError('Input exceeds model token limit')
        tokens=tok.convert_ids_to_tokens(ids)
        kwargs={}
        if name=='nllb': kwargs['target_prefix']=[['arz_Arab' if direction=='en-arz' else 'eng_Latn']]
        result=self.models[name].translate_batch([tokens],beam_size=4,max_decoding_length=320,
            repetition_penalty=1.1,**kwargs)[0].hypotheses[0]
        if name=='nllb': result=result[1:]
        output=tok.decode(tok.convert_tokens_to_ids(result),skip_special_tokens=True).strip()
        if not output: raise ValueError('Empty model output')
        return output

    def translate(self,text,direction):
        with self.lock:
            return self._translate(text,direction)

    def _translate(self,text,direction):
        # Translate spans around emojis; preserve exact graphemes, newlines and edge whitespace.
        # No substitutions that pretend to make formal Arabic Egyptian.
        pieces=[];start=0
        for item in emoji.emoji_list(text):
            pieces.append(self._span(text[start:item['match_start']],direction))
            pieces.append(item['emoji']);start=item['match_end']
        pieces.append(self._span(text[start:],direction))
        return ''.join(pieces)

    def _span(self,text,direction):
        output=[]
        for line in text.splitlines(keepends=True):
            core=line.strip()
            if not core or not any(c.isalpha() for c in core): output.append(line);continue
            left=len(line)-len(line.lstrip());right=len(line.rstrip())
            output.append(line[:left]+self.translate_raw(core,direction)+line[right:])
        return ''.join(output)
