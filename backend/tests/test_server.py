from fastapi.testclient import TestClient
from backend.server import create_app
TOKEN='test-token-abcdefghijklmnopqrstuvwxyz'
class Model:
    def translate(self,text,direction):return 'ازيك' if direction=='en-arz' else 'How are you?'
def client(model=None):
    return TestClient(create_app(model or Model(),TOKEN))
HEADERS={'Authorization':'Bearer '+TOKEN}
def test_authorization():
    with client() as c:assert c.post('/translate',json={'text':'hi','direction':'en-arz'}).status_code==401
def test_both_directions():
    with client() as c:
        for d,expected in [('en-arz','ازيك'),('arz-en','How are you?')]:
            r=c.post('/translate',headers=HEADERS,json={'text':'hello','direction':d})
            assert r.json()=={'text':expected};assert r.headers['cache-control']=='no-store'
def test_validation_never_echoes_input():
    with client() as c:
        r=c.post('/translate',headers=HEADERS,json={'text':'PRIVATE CONTENT','direction':'invalid'})
        assert r.status_code==422;assert 'PRIVATE' not in r.text
        assert c.post('/translate',headers=HEADERS,json={'text':'x'*700,'direction':'en-arz'}).status_code==422
        assert c.post('/translate',headers=HEADERS,content=b'x'*4097).status_code==413
def test_errors_hide_text():
    class Broken:
        def translate(self,*args):raise RuntimeError('PRIVATE CONTENT')
    with client(Broken()) as c:
        r=c.post('/translate',headers=HEADERS,json={'text':'secret','direction':'en-arz'})
        assert r.status_code==503;assert 'PRIVATE' not in r.text
def test_weak_token_rejected():
    import pytest
    with pytest.raises(RuntimeError):create_app(Model(),'short')
