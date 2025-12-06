"""
Azure Container Apps リビジョンモード ラボ サンプルアプリケーション

このアプリケーションは、Container Apps のリビジョンモードを学習するための
シンプルな FastAPI アプリケーションです。
"""

import os
import socket
from datetime import datetime, timezone

from fastapi import FastAPI
from pydantic import BaseModel

# =====================================================
# アプリケーションバージョン
# バージョンアップ時はこの値を変更してください
# =====================================================
APP_VERSION = "3.0.0"

# =====================================================
# 定数
# =====================================================
APP_NAME = "sample-app"

# =====================================================
# モデル定義
# =====================================================


class AppInfo(BaseModel):
    """アプリケーション情報レスポンス"""

    app_name: str
    version: str
    revision_mode: str
    hostname: str
    timestamp: str


class HealthResponse(BaseModel):
    """ヘルスチェックレスポンス"""

    status: str


# =====================================================
# FastAPI アプリケーション
# =====================================================

app = FastAPI(
    title="Sample App API",
    description="Azure Container Apps リビジョンモード ラボ用サンプルアプリケーション",
    version=APP_VERSION,
)


@app.get(
    "/",
    response_model=AppInfo,
    summary="アプリケーション情報を取得",
    description="アプリケーションのバージョン、リビジョンモード、ホスト名などの情報を JSON で返す。",
)
async def get_app_info() -> AppInfo:
    """
    アプリケーション情報を取得する。

    Returns:
        AppInfo: アプリケーション情報
    """
    # 環境変数からリビジョンモードを取得（デフォルト: Single）
    revision_mode = os.environ.get("REVISION_MODE", "Single")

    # ホスト名を取得（レプリカ識別子を含む）
    hostname = socket.gethostname()

    # 現在時刻を ISO 8601 形式で取得
    timestamp = datetime.now(timezone.utc).isoformat()

    return AppInfo(
        app_name=APP_NAME,
        version=APP_VERSION,
        revision_mode=revision_mode,
        hostname=hostname,
        timestamp=timestamp,
    )


@app.get(
    "/health",
    response_model=HealthResponse,
    summary="ヘルスチェック",
    description="Container Apps の liveness/readiness probe 用エンドポイント。",
)
async def health_check() -> HealthResponse:
    """
    ヘルスチェックを実行する。

    Returns:
        HealthResponse: ヘルス状態
    """
    return HealthResponse(status="healthy")
