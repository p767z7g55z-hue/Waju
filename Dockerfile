FROM python:3.12-slim

# ffmpeg is required for trimming/merging; curl+ca-certs needed to fetch
# yt-dlp's latest release binary (more up-to-date than the PyPI package,
# which matters since YouTube changes frequently break older versions).
RUN apt-get update && apt-get install -y --no-install-recommends \
    ffmpeg curl ca-certificates \
    && rm -rf /var/lib/apt/lists/*

RUN curl -L https://github.com/yt-dlp/yt-dlp/releases/latest/download/yt-dlp -o /usr/local/bin/yt-dlp \
    && chmod a+rx /usr/local/bin/yt-dlp

WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY server.py .

ENV CLIP_MCP_OUTPUT_DIR=/data/clips
RUN mkdir -p /data/clips
VOLUME ["/data/clips"]

EXPOSE 8000
CMD ["python", "server.py"]
