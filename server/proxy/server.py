import asyncio
import os
from urllib.parse import quote

import aiohttp
from aiohttp import web

TORRSERVER_URL = os.environ.get("TORRSERVER_URL", "http://torrserver:8090").rstrip("/")
NATIVE_DIRECT_EXTS = {"mp4", "m4v", "mov", "m3u8"}

CORS_HEADERS = {
    "Access-Control-Allow-Origin": "*",
    "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
    "Access-Control-Allow-Headers": "*",
}


def _file_ext(name: str) -> str:
    if "." not in name:
        return ""
    return name.rsplit(".", 1)[-1].lower()


@web.middleware
async def cors_middleware(request: web.Request, handler):
    if request.method == "OPTIONS":
        return web.Response(status=204, headers=CORS_HEADERS)
    response = await handler(request)
    response.headers.update(CORS_HEADERS)
    return response


async def handle_echo(request: web.Request) -> web.Response:
    session: aiohttp.ClientSession = request.app["http"]
    async with session.get(f"{TORRSERVER_URL}/echo") as resp:
        text = await resp.text()
        return web.Response(status=resp.status, text=text)


async def handle_upload(request: web.Request) -> web.Response:
    session: aiohttp.ClientSession = request.app["http"]
    body = await request.read()
    headers = {}
    if "Content-Type" in request.headers:
        headers["Content-Type"] = request.headers["Content-Type"]

    async with session.post(
        f"{TORRSERVER_URL}/torrent/upload",
        data=body,
        headers=headers,
    ) as resp:
        raw = await resp.read()
        return web.Response(
            status=resp.status,
            body=raw,
            content_type=resp.content_type,
        )


async def handle_stream(request: web.Request) -> web.StreamResponse:
    file_name = request.match_info.get("name", "video.mp4")
    ext = _file_ext(file_name)
    force_transcode = request.query.get("transcode") == "1"
    needs_transcode = force_transcode or (ext not in NATIVE_DIRECT_EXTS)

    upstream_url = f"{TORRSERVER_URL}/stream/{quote(file_name)}?{request.query_string}"

    if not needs_transcode:
        return await _proxy_direct(request, upstream_url)
    return await _stream_transcoded(request, upstream_url)


async def _proxy_direct(request: web.Request, upstream_url: str) -> web.StreamResponse:
    session: aiohttp.ClientSession = request.app["http"]
    req_headers = {}
    if "Range" in request.headers:
        req_headers["Range"] = request.headers["Range"]

    async with session.get(upstream_url, headers=req_headers) as upstream:
        resp_headers = {}
        for h in ("Content-Type", "Content-Length", "Content-Range", "Accept-Ranges"):
            if h in upstream.headers:
                resp_headers[h] = upstream.headers[h]

        response = web.StreamResponse(status=upstream.status, headers=resp_headers)
        await response.prepare(request)
        try:
            async for chunk in upstream.content.iter_chunked(64 * 1024):
                await response.write(chunk)
        except (asyncio.CancelledError, ConnectionResetError):
            pass
        return response


async def _stream_transcoded(
    request: web.Request,
    upstream_url: str,
) -> web.StreamResponse:
    # Transcode non-MP4 formats (MKV, AVI, WebM, AC3, etc.) on the fly into
    # fragmented MP4 (H.264 + AAC) so Safari/iOS, Android, Web, and Windows
    # can play them without extra codecs or apps.
    cmd = [
        "ffmpeg",
        "-loglevel",
        "error",
        "-i",
        upstream_url,
        "-c:v",
        "libx264",
        "-preset",
        "veryfast",
        "-crf",
        "23",
        "-pix_fmt",
        "yuv420p",
        "-c:a",
        "aac",
        "-b:a",
        "128k",
        "-ac",
        "2",
        "-movflags",
        "frag_keyframe+empty_moov+default_base_moof",
        "-f",
        "mp4",
        "pipe:1",
    ]

    proc = await asyncio.create_subprocess_exec(
        *cmd,
        stdout=asyncio.subprocess.PIPE,
        stderr=asyncio.subprocess.PIPE,
    )

    response = web.StreamResponse(
        status=200,
        headers={"Content-Type": "video/mp4"},
    )
    await response.prepare(request)

    try:
        assert proc.stdout is not None
        while True:
            chunk = await proc.stdout.read(64 * 1024)
            if not chunk:
                break
            await response.write(chunk)
    except (asyncio.CancelledError, ConnectionResetError):
        pass
    finally:
        if proc.returncode is None:
            proc.terminate()
            try:
                await asyncio.wait_for(proc.wait(), timeout=3)
            except asyncio.TimeoutError:
                proc.kill()
    return response


async def on_startup(app: web.Application) -> None:
    timeout = aiohttp.ClientTimeout(total=None, sock_connect=10)
    app["http"] = aiohttp.ClientSession(timeout=timeout)


async def on_cleanup(app: web.Application) -> None:
    await app["http"].close()


def create_app() -> web.Application:
    app = web.Application(middlewares=[cors_middleware], client_max_size=32 * 1024 * 1024)
    app.on_startup.append(on_startup)
    app.on_cleanup.append(on_cleanup)
    app.router.add_get("/echo", handle_echo)
    app.router.add_post("/torrent/upload", handle_upload)
    app.router.add_get("/stream/{name:.*}", handle_stream)
    return app


if __name__ == "__main__":
    web.run_app(create_app(), host="0.0.0.0", port=8080)

