# sample-app

Azure Container Apps リビジョンモード ラボ用サンプルアプリケーション。

## 概要

FastAPI を使用したシンプルな HTTP API で、レスポンスにリビジョン情報（ホスト名、バージョン、タイムスタンプなど）を含めます。トラフィック分割やスケールアウト時のレプリカ確認に使用します。

## エンドポイント

### `GET /` - アプリケーション情報

アプリケーションのバージョン、リビジョンモード、ホスト名などの情報を返します。

```json
{
  "app_name": "sample-app",
  "version": "1.0.0",
  "revision_mode": "Multiple",
  "hostname": "sample-app--abc123-6f7b8c9d0e",
  "timestamp": "2025-12-03T10:30:00Z"
}
```

### `GET /health` - ヘルスチェック

Container Apps の liveness/readiness probe 用エンドポイント。

```json
{
  "status": "healthy"
}
```

## バージョンの変更

新しいリビジョンをデプロイする際は、`app/main.py` の `APP_VERSION` 定数を変更します：

```python
APP_VERSION = "2.0.0"  # バージョンを変更
```

## ローカル実行

```bash
# 依存関係のインストールと実行
uv run uvicorn app.main:app --reload

# アクセス確認
curl http://localhost:8000/
curl http://localhost:8000/health
```

## Docker ビルド

```bash
docker build -t sample-app .
docker run -p 8000:8000 sample-app
```
