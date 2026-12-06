import asyncio
import threading
import httpx
from backend.server import create_app

TOKEN='test-token-abcdefghijklmnopqrstuvwxyz'

def test_overlapping_requests_reject_queue_without_recording_text():
    class Slow:
        def __init__(self): self.entered=threading.Event();self.release=threading.Event()
        def translate(self,*args):
            self.entered.set()
            assert self.release.wait(3)
            return 'ازيك'
    async def run():
        engine=Slow();app=create_app(engine,TOKEN)
        async with httpx.AsyncClient(transport=httpx.ASGITransport(app=app),base_url='http://test',
                headers={'Authorization':'Bearer '+TOKEN}) as c:
            first=asyncio.create_task(c.post('/translate',json={'text':'hello','direction':'en-arz'}))
            try:
                assert await asyncio.to_thread(engine.entered.wait,2)
                second=await c.post('/translate',json={'text':'ANOTHER PRIVATE DRAFT','direction':'en-arz'})
                assert second.status_code==429;assert 'PRIVATE' not in second.text
            finally:engine.release.set()
            assert (await first).status_code==200
    asyncio.run(run())

def test_streamed_body_limit_and_health_authentication():
    async def run():
        app=create_app(object(),TOKEN)
        async def chunks():
            for _ in range(8):yield b'x'*600
        async with httpx.AsyncClient(transport=httpx.ASGITransport(app=app),base_url='http://test') as c:
            assert (await c.get('/health')).status_code==401
            headers={'Authorization':'Bearer '+TOKEN}
            assert (await c.get('/health',headers=headers)).json()['status']=='ready'
            r=await c.post('/translate',content=chunks(),headers=headers)
            assert r.status_code==413
    asyncio.run(run())
