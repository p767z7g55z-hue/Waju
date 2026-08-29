# Video Clip MCP Server

An MCP server that clips segments out of online videos (YouTube, Vimeo,
and anything else [yt-dlp](https://github.com/yt-dlp/yt-dlp) supports) by
URL and timestamp range, so an AI client can request "grab me 1:20–1:45
of this video" and get a small file back.

## Tools

| Tool | Description |
|---|---|
| `get_video_info(url)` | Title, duration, uploader for a video URL |
| `clip_video(url, start, end, output_name?, reencode?)` | Clips `[start, end]` and saves it locally |
| `list_clips()` | Lists clips created so far |
| `delete_clip(clip_id)` | Deletes a clip |

Timestamps accept `SS`, `MM:SS`, or `HH:MM:SS`.

## Requirements

- Python 3.10+
- [`ffmpeg`](https://ffmpeg.org/) on PATH
- `yt-dlp` on PATH (installed via requirements.txt, or `pipx install yt-dlp`)

## 1. Local setup & test

```bash
cd clip-mcp
python3 -m venv venv && source venv/bin/activate
pip install -r requirements.txt
pip install -U yt-dlp   # not pinned in requirements.txt — see note there

# quick sanity check that binaries resolve
which ffmpeg
yt-dlp --version

python server.py
```

This starts the server with the **streamable-http** transport (default
port 8000, path `/mcp`) — i.e. it listens on
`http://localhost:8000/mcp` and can be reached over the network, not just
by a locally-spawned process.

## 2. Hosting it

The `Dockerfile` bundles Python, `ffmpeg`, and a fresh `yt-dlp` binary, so
the easiest deploys are ones that just build a Dockerfile and give you an
HTTPS URL automatically.

### Option A: Railway (simplest)

1. Push this folder to a GitHub repo (or use `railway up` from the CLI
   without git — see their docs).
2. [railway.app](https://railway.app) → **New Project → Deploy from
   GitHub repo** → pick the repo.
3. Railway detects the `Dockerfile` and builds it automatically.
4. **Settings → Networking → Generate Domain** — this gives you a free
   HTTPS URL like `your-app.up.railway.app`.
5. Your connector URL is `https://your-app.up.railway.app/mcp`.
6. Optional but recommended: **Settings → Volumes**, mount a volume at
   `/data/clips` so clips survive redeploys.

### Option B: Render

1. Push to GitHub.
2. [render.com](https://render.com) → **New → Web Service** → connect
   the repo → it will detect the `Dockerfile`.
3. Set **Instance Type** to something with at least 512MB RAM (video
   encoding is memory-hungry).
4. Render gives you an HTTPS URL like `your-app.onrender.com` for free.
5. Add a **Disk** (Render's persistent storage) mounted at
   `/data/clips` if you want clips to persist.

### Option C: Fly.io

```bash
fly launch          # detects the Dockerfile, asks a few questions
fly volumes create clips_data --size 1   # persistent storage
# add [[mounts]] source="clips_data" destination="/data/clips" to fly.toml
fly deploy
```

Fly gives you `https://your-app.fly.dev` with HTTPS automatically.

### Option D: Your own VPS

```bash
docker build -t clip-mcp .
docker run -d -p 8000:8000 -v clip_data:/data/clips --name clip-mcp clip-mcp
```

Then put it behind a reverse proxy for HTTPS — e.g. Caddy, which
handles Let's Encrypt certs automatically:

```
# Caddyfile
your-domain.example.com {
    reverse_proxy localhost:8000
}
```

`caddy run` and you're done — Caddy fetches and renews the cert for you.

### 3. Registering it as a connector in Claude

Once you have an HTTPS URL from any of the above:

**Settings → Connectors → Add custom connector**, and enter
`https://your-domain/mcp` (note the `/mcp` path — that's where
`FastMCP`'s streamable-http transport listens by default).

If you only need this locally for Claude Desktop (not claude.ai), you
can instead run it over stdio and point a Desktop config entry at it
directly — see the commented alternative at the bottom of `server.py`'s
entrypoint if you'd rather do that.

## 3. Where clips are stored

Clips are written to `./clips` (override with the `CLIP_MCP_OUTPUT_DIR`
env var). The tool returns a local file path. If your client needs to
*download* the bytes remotely rather than just get a path on the same
machine, put `CLIPS_DIR` behind a static file server (nginx `alias`,
an S3 bucket + upload step, etc.) and change `clip_video`'s return
value to a URL instead of a path — the hook point is clearly marked
in `server.py`.

## Notes & limits

- Clips are capped at 1 hour by default (edit the check in `clip_video`
  if you need longer).
- `clip_video` tries a fast stream-copy first (no re-encoding) using
  yt-dlp's `--download-sections`, which only fetches the needed range
  from the source where the site supports it. Pass `reencode=True` for
  a frame-accurate cut if the fast path gives you a slightly loose
  start/end.
- Respect the source site's Terms of Service and applicable copyright
  law for whatever you clip — this tool doesn't enforce that for you.
