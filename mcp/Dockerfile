# 中央区議会の情報 MCP サーバーのイメージ（design/07 §3-4）
# 作り方（フォルダの一番上＝このリポジトリの根で。.dockerignore が mcp/ の 2 つと build/ の SQLite だけを通す）
#   docker build -f mcp/Dockerfile --build-arg DB_FILE=build/public_r20261210.sqlite -t chuo-kugikai-mcp:r20261210 .
FROM python:3.13-slim

ENV PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1

WORKDIR /app
COPY mcp/requirements.txt .
RUN pip install -r requirements.txt \
 && python -c "import sqlite3, sys; v = tuple(map(int, sqlite3.sqlite_version.split('.'))); sys.exit(0 if v >= (3, 34, 0) else 'SQLite が古い（trigram は 3.34 から）: ' + sqlite3.sqlite_version)"

COPY mcp/server.py .
# 公開用 SQLite（db/export_sqlite.py が作り、checks_sqlite.py が全部 OK のもの）。版ごとにイメージを作る
ARG DB_FILE
COPY ${DB_FILE} /app/data/public.sqlite

RUN useradd --system --uid 10001 --no-create-home app \
 && chmod 0444 /app/data/public.sqlite \
 && python -m compileall -q /app \
 && DB_PATH=/app/data/public.sqlite python server.py --self-check

USER app
ENV DB_PATH=/app/data/public.sqlite \
    PORT=8080
EXPOSE 8080
CMD ["python", "server.py"]
