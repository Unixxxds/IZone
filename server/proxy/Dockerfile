FROM python:3.12-slim

RUN apt-get update \
    && apt-get install -y --no-install-recommends ffmpeg \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app
RUN pip install --no-cache-dir aiohttp==3.10.10

COPY server.py /app/server.py

EXPOSE 8080
CMD ["python", "/app/server.py"]

