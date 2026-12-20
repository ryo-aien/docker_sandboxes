# workspace

このリポジトリは Docker Sandboxes(microVM)の中で作業する前提です。

## 開発ルール

- 開発サーバーは必ず `0.0.0.0` で起動すること(`127.0.0.1` だとホストから届かない)。
  例: `python3 -m http.server 8000 --bind 0.0.0.0`、`uvicorn app:app --host 0.0.0.0 --port 8000`、
  `npm run dev -- --host 0.0.0.0 --port 3000`
- ホストから見えるポートは **8000** と **3000** だけ。開発サーバーはこのどちらかを使うこと。
- Python の依存は **uv** で管理すること(`uv add`、`uv sync`、`uv run`)。`pip install` は使わない。
- **git push はしないこと。** コミットまでは可。push はホスト側で人間が行う。
