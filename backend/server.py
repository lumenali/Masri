"""Private, memory-only translation service. No access logs, text logs, analytics or caches."""
import os, secrets, json, asyncio
from contextlib import asynccontextmanager
from pathlib import Path
from fastapi import FastAPI, Request
from fastapi.responses import JSONResponse
from fastapi.exceptions import RequestValidationError
from pydantic import BaseModel, Field
from typing import Literal

class Translation(BaseModel):
    text: str = Field(min_length=1,max_length=600)
    direction: Literal['en-arz','arz-en']

def create_app(engine=None,token=None):
    token=token or os.environ.get('MASRI_TOKEN','')
    if not 24<=len(token)<=128 or not token.isascii() or any(ord(c)<33 or ord(c)>126 for c in token):
        raise RuntimeError('Set MASRI_TOKEN to 24-128 printable ASCII characters without spaces')
    @asynccontextmanager
    async def lifespan(app):
        if app.state.engine is None:
            from backend.engine import Engine
            app.state.engine=Engine(os.environ.get('MASRI_FORWARD','masrawy'),os.environ.get('MASRI_REVERSE','reverse'))
        yield
        app.state.engine=None
    app=FastAPI(lifespan=lifespan,docs_url=None,redoc_url=None,openapi_url=None)
    app.state.engine=engine
    gate=asyncio.Lock()
    @app.middleware('http')
    async def protect(request,call_next):
        if not secrets.compare_digest(request.headers.get('authorization','').encode('utf-8'),('Bearer '+token).encode('ascii')):
            return JSONResponse({'error':'Unauthorized'},status_code=401)
        # Bound streamed bodies too, not only Content-Length. Never echo invalid input.
        body=bytearray()
        async for chunk in request.stream():
            body.extend(chunk)
            if len(body)>4096:return JSONResponse({'error':'Request too large'},status_code=413)
        request._body=bytes(body)
        response=await call_next(request)
        response.headers['Cache-Control']='no-store'
        return response
    @app.exception_handler(RequestValidationError)
    async def invalid(request,exc): return JSONResponse({'error':'Invalid request'},status_code=422)
    @app.get('/health')
    async def health():return {'status':'ready','protocol':1}
    @app.post('/translate')
    async def translate(data:Translation):
        if not data.text.strip():return JSONResponse({'error':'Empty text'},status_code=422)
        if gate.locked():return JSONResponse({'error':'Busy; try again'},status_code=429)
        async with gate:
            try:
                worker=asyncio.create_task(asyncio.to_thread(app.state.engine.translate,data.text,data.direction))
                try:
                    output=await asyncio.shield(worker)
                except asyncio.CancelledError:
                    # Keep the single-inference gate until CPU work actually stops.
                    await worker
                    raise
                if not output or len(output)>1000:raise ValueError()
                return {'text':output}
            except ValueError:return JSONResponse({'error':'Text could not be translated'},status_code=422)
            except Exception:return JSONResponse({'error':'Translation unavailable'},status_code=503)
    return app

def main():
    import uvicorn
    config=Path(__file__).with_name('masri-config.json')
    if config.exists():
        settings=json.loads(config.read_text(encoding='utf-8-sig'));os.environ.setdefault('MASRI_TOKEN',settings['token'])
    # Disable all request and exception logging so error handlers cannot persist text.
    uvicorn.run(create_app(),host=os.environ.get('MASRI_HOST','127.0.0.1'),port=int(os.environ.get('MASRI_PORT','8765')),
                access_log=False,log_config=None,log_level='critical')
if __name__=='__main__':main()
