# マルチステージビルドで軽量イメージを作成
# Azure Container Apps リビジョンモード ラボ サンプルアプリケーション

# =====================================================
# ビルドステージ
# =====================================================
FROM ghcr.io/astral-sh/uv:python3.12-bookworm-slim AS builder

WORKDIR /app

# 依存関係ファイルをコピー（README.md は pyproject.toml で参照されるため必要）
COPY pyproject.toml uv.lock README.md ./

# 依存関係をインストール（開発用依存関係を除く）
RUN uv sync --frozen --no-dev

# アプリケーションコードをコピー
COPY app ./app

# =====================================================
# ランタイムステージ
# =====================================================
FROM python:3.12-slim-bookworm AS runtime

# セキュリティ: 非 root ユーザーで実行
RUN groupadd --gid 1000 appgroup && \
    useradd --uid 1000 --gid 1000 --create-home appuser

WORKDIR /app

# ビルドステージから仮想環境とアプリケーションをコピー
COPY --from=builder --chown=appuser:appgroup /app/.venv /app/.venv
COPY --from=builder --chown=appuser:appgroup /app/app ./app

# 仮想環境をパスに追加
ENV PATH="/app/.venv/bin:$PATH"

# 非 root ユーザーに切り替え
USER appuser

# ポートを公開
EXPOSE 8080

# ヘルスチェック
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
    CMD python -c "import urllib.request; urllib.request.urlopen('http://localhost:8080/health')" || exit 1

# アプリケーションを起動
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8080"]
