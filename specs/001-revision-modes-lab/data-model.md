# Data Model: Azure Container Apps リビジョンモード ラボ

**Date**: 2025-12-03（更新: 2025-12-05）  
**Status**: Complete

## API レスポンスモデル

### AppInfo（メインレスポンス）

| フィールド | 型 | 必須 | 説明 |
|-----------|-----|------|------|
| `app_name` | string | Yes | アプリケーション名（固定値: "sample-app"）。3 つの Container App で共通の値を返す。Container App の識別は `hostname` フィールドで行う |
| `version` | string | Yes | アプリケーションバージョン（ソースコードに埋め込み） |
| `revision_mode` | string | Yes | リビジョンモード（"Single" / "Multiple"） |
| `hostname` | string | Yes | コンテナのホスト名（レプリカ識別子含む） |
| `timestamp` | string (ISO 8601) | Yes | レスポンス生成時刻 |

**例**:
```json
{
  "app_name": "sample-app",
  "version": "1.0.0",
  "revision_mode": "Multiple",
  "hostname": "sample-app--abc123-6f7b8c9d0e",
  "timestamp": "2025-12-03T10:30:00Z"
}
```

### HealthResponse（ヘルスチェック）

| フィールド | 型 | 必須 | 説明 |
|-----------|-----|------|------|
| `status` | string | Yes | ヘルス状態（"healthy"） |

**例**:
```json
{
  "status": "healthy"
}
```

## Bicep パラメータモデル

### 共有レイヤー（shared）

| パラメータ | 型 | 必須 | デフォルト | 説明 |
|-----------|-----|------|-----------|------|
| `location` | string | No | resourceGroup().location | リソースのリージョン |
| `acrName` | string | No | 自動生成 | Container Registry 名 |
| `tags` | object | No | {} | リソースタグ |

### 環境レイヤー（environment）

| パラメータ | 型 | 必須 | デフォルト | 説明 |
|-----------|-----|------|-----------|------|
| `location` | string | No | resourceGroup().location | リソースのリージョン |
| `environmentName` | string | Yes | - | 環境名（dev, staging, prod 等） |
| `acrName` | string | Yes | - | 共有レイヤーの ACR 名 |
| `tags` | object | No | {} | リソースタグ |

### Container App（deploy）

3 つの Container App（single/multiple/labels）をデプロイする。共通モジュールを使用。

| パラメータ | 型 | 必須 | デフォルト | 説明 |
|-----------|-----|------|-----------|------|
| `containerAppName` | string | Yes | - | Container App 名（sample-app-single, sample-app-multiple, sample-app-labels） |
| `imageName` | string | Yes | - | コンテナイメージ名 |
| `imageTag` | string | No | "latest" | イメージタグ |
| `revisionMode` | string | Yes | - | リビジョンモード（"Single" / "Multiple"） |
| `minReplicas` | int | No | 1 | 最小レプリカ数（ゼロダウンタイムのため 1 を推奨） |
| `maxReplicas` | int | No | 3 | 最大レプリカ数 |

### Container App 一覧

| 名前 | revisionMode | 用途 |
|------|--------------|------|
| `sample-app-single` | Single | Single モードの学習 |
| `sample-app-multiple` | Multiple | Multiple モードの学習 |
| `sample-app-labels` | Labels | Labels モードの学習 |

### Container App プローブ設定（FR-018）

ゼロダウンタイムデプロイを実現するためのプローブ設定:

| プローブ | 設定項目 | 値 | 説明 |
|---------|---------|-----|------|
| **Startup** | `type` | `Startup` | 初期起動完了を確認 |
| | `path` | `/health` | ヘルスチェックエンドポイント |
| | `port` | `8080` | アプリケーションポート |
| | `initialDelaySeconds` | `0` | 即座に開始 |
| | `periodSeconds` | `1` | 1秒間隔でチェック |
| | `failureThreshold` | `30` | 最大30秒の起動時間を許容 |
| **Readiness** | `type` | `Readiness` | トラフィック受け入れ準備を確認 |
| | `path` | `/health` | ヘルスチェックエンドポイント |
| | `port` | `8080` | アプリケーションポート |
| | `initialDelaySeconds` | `0` | Startup Probe 成功後即座に開始 |
| | `periodSeconds` | `1` | 1秒間隔でチェック |
| **Liveness** | `type` | `Liveness` | 実行中の健全性を監視 |
| | `path` | `/health` | ヘルスチェックエンドポイント |
| | `port` | `8080` | アプリケーションポート |
| | `initialDelaySeconds` | `5` | 起動後5秒から開始 |
| | `periodSeconds` | `10` | 10秒間隔でチェック |

## 環境変数モデル

### アプリケーション環境変数

| 変数名 | 必須 | 設定元 | 説明 |
|--------|------|--------|------|
| `REVISION_MODE` | Yes | Bicep | リビジョンモード（"Single" / "Multiple"） |

### Container Apps 自動設定（参考）

| 変数名 | 説明 |
|--------|------|
| `CONTAINER_APP_REPLICA_NAME` | レプリカ名 |
| `CONTAINER_APP_REVISION` | リビジョン名（要確認） |

## 監視スクリプト出力モデル

### リクエストログ行

```
<timestamp> | <status> | <response_time> | <hostname>
```

**例**:
```
2025-12-03 10:30:01 | 200 | 45ms | sample-app--abc123
```

### サマリー出力

```
--- Summary ---
Total requests: <count>
Success rate: <percentage>% (<success>/<total>)
Avg response time: <time>ms
Hostname distribution:
  <hostname1>: <count> (<percentage>%)
  <hostname2>: <count> (<percentage>%)
```

## 状態遷移

### リビジョンモードの状態

```
Single モード:
  [Active Revision] --deploy--> [New Active] (旧リビジョンは自動非アクティブ化)

Multiple モード:
  [Active Revision 1]
  [Active Revision 2] --traffic split--> トラフィック分配
  [Active Revision N]

Labels モード（Multiple の拡張）:
  [Revision A] <-- label: "staging"
  [Revision B] <-- label: "prod"
  ラベル経由で直接アクセス可能
```

## 検証ルール

### AppInfo

- `version`: セマンティックバージョニング形式（例: "1.0.0"）
- `revision_mode`: "Single" または "Multiple" のみ
- `timestamp`: ISO 8601 形式

### Bicep パラメータ

- `revisionMode`: "Single" または "Multiple" のみ
- `minReplicas`: 0 以上
- `maxReplicas`: minReplicas 以上
