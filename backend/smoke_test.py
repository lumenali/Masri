"""Real loopback HTTP + model integration, synthetic texts only, no persistent server.
Run from the source root: .venv/Scripts/python -m backend.smoke_test
"""
import json,os,secrets,socket,subprocess,sys,time,urllib.request,urllib.error
from pathlib import Path

def main():
    with socket.socket() as sock:
        sock.bind(('127.0.0.1',0));port=sock.getsockname()[1]
    token=secrets.token_urlsafe(32)
    env={**os.environ,'MASRI_TOKEN':token,'MASRI_HOST':'127.0.0.1','MASRI_PORT':str(port),
         'PYTHONIOENCODING':'utf-8','HF_HUB_OFFLINE':'1','HF_HUB_DISABLE_TELEMETRY':'1'}
    process=subprocess.Popen([sys.executable,'-m','backend.server'],env=env,stdout=subprocess.PIPE,stderr=subprocess.PIPE)
    base=f'http://127.0.0.1:{port}'
    def request(path,data=None,auth=True):
        req=urllib.request.Request(base+path,data=json.dumps(data,ensure_ascii=False).encode('utf-8') if data else None,
            headers={'Authorization':'Bearer '+token,'Content-Type':'application/json'} if auth else {})
        try:
            with urllib.request.urlopen(req,timeout=30) as response:
                return response.status,json.load(response),dict(response.headers)
        except urllib.error.HTTPError as e:return e.code,json.load(e),dict(e.headers)
    cases=[('Where are you now? 😂','en-arz'),('وحشتني اوي ❤️','arz-en'),
           ('Good night 😴\nTalk to you tomorrow.','en-arz')]
    report={'transport':'real loopback HTTP','synthetic_only':True,'tests':[]}
    try:
        deadline=time.monotonic()+90
        while True:
            if process.poll() is not None:raise RuntimeError('Backend did not start')
            try:
                if request('/health')[0]==200:break
            except (urllib.error.URLError,TimeoutError):pass
            if time.monotonic()>deadline:raise RuntimeError('Backend startup timed out')
            time.sleep(.25)
        assert request('/health',auth=False)[0]==401
        for source,direction in cases:
            start=time.monotonic();status,body,headers=request('/translate',{'text':source,'direction':direction})
            assert status==200,(status,body)
            assert headers.get('cache-control',headers.get('Cache-Control'))=='no-store'
            assert body['text'].strip()
            import emoji
            assert [x['emoji'] for x in emoji.emoji_list(source)]==[x['emoji'] for x in emoji.emoji_list(body['text'])]
            assert source.count('\n')==body['text'].count('\n')
            report['tests'].append({'source':source,'direction':direction,'output':body['text'],
                'seconds':round(time.monotonic()-start,3),'status':status})
        status,body,_=request('/translate',{'text':'SYNTHETIC_PRIVATE_SENTINEL','direction':'bad'})
        assert status==422 and 'SYNTHETIC_PRIVATE_SENTINEL' not in json.dumps(body)
        report['auth_rejected']=True;report['validation_redacted']=True
    finally:
        process.terminate()
        try:stdout,stderr=process.communicate(timeout=10)
        except subprocess.TimeoutExpired:
            process.kill();stdout,stderr=process.communicate()
        # Runtime must not produce application text logs, including on error.
        for marker in ['Where are you now?','وحشتني','SYNTHETIC_PRIVATE_SENTINEL']:
            assert marker.encode() not in stdout+stderr,'Conversation text appeared in process output'
        report['no_test_text_in_process_output']=True;report['server_stopped']=True
    path=Path('benchmarks/http-smoke-results.json')
    path.write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding='utf-8')
    print('Real model HTTP tests passed; temporary server stopped. Results:',path)

if __name__=='__main__':main()
