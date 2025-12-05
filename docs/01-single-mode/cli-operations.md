# Single モード: Azure CLI での操作

Azure CLI を使用した Single モードの Container App 操作ガイドです。

## 基本コマンド

### リビジョン一覧の確認

```bash
az containerapp revision list \
  --name sample-app-single \
  --resource-group <resource-group> \
  --output table
```

出力例：

```
Name                            Active    TrafficWeight    Created
------------------------------  --------  ---------------  ----------------------
sample-app-single--abc123       True      100              2025-12-03T10:30:00Z
sample-app-single--xyz789       False     0                2025-12-03T09:00:00Z
```

### 特定のリビジョンの詳細

```bash
az containerapp revision show \
  --name sample-app-single \
  --resource-group <resource-group> \
  --revision sample-app-single--abc123
```

### 新しいリビジョンの作成（イメージ更新）

```bash
az containerapp update \
  --name sample-app-single \
  --resource-group <resource-group> \
  --image <acr-name>.azurecr.io/sample-app:v2
```

### 環境変数の更新

```bash
az containerapp update \
  --name sample-app-single \
  --resource-group <resource-group> \
  --set-env-vars "NEW_VAR=value"
```

## ログの確認

### リアルタイムログ

```bash
az containerapp logs show \
  --name sample-app-single \
  --resource-group <resource-group> \
  --follow
```

### 特定のリビジョンのログ

```bash
az containerapp logs show \
  --name sample-app-single \
  --resource-group <resource-group> \
  --revision sample-app-single--abc123
```

## スケーリング

### スケール設定の変更

```bash
az containerapp update \
  --name sample-app-single \
  --resource-group <resource-group> \
  --min-replicas 1 \
  --max-replicas 5
```

> ⚠️ **注意**: Azure CLI でスケール設定を変更すると、次回 `azd provision` で Bicep の設定に上書きされる可能性があります。

## ハンズオン: リビジョンの動作確認

### 1. 現在のリビジョンを確認

```bash
az containerapp revision list \
  --name sample-app-single \
  --resource-group <resource-group> \
  --output table
```

### 2. 新しいリビジョンを作成

```bash
# 環境変数を追加して新しいリビジョンを作成
az containerapp update \
  --name sample-app-single \
  --resource-group <resource-group> \
  --set-env-vars "DEMO_VAR=hello"
```

### 3. リビジョンの変化を確認

```bash
az containerapp revision list \
  --name sample-app-single \
  --resource-group <resource-group> \
  --output table
```

新しいリビジョンが作成され、古いリビジョンが非アクティブになっていることを確認します。

## Azure CLI の利点

| 利点 | 説明 |
|------|------|
| **詳細な制御** | リビジョン単位での操作が可能 |
| **即時反映** | コマンド実行後すぐに変更が反映 |
| **ログアクセス** | リアルタイムでログを確認可能 |
| **デバッグ** | 問題の調査に必要な情報を取得可能 |

## azd との使い分け

| 操作 | 推奨ツール | 理由 |
|------|-----------|------|
| 日常的なデプロイ | azd | ビルドからデプロイまで一括 |
| リビジョン確認 | Azure CLI | azd にはリビジョン一覧機能なし |
| ログ確認 | Azure CLI | azd にはログ機能なし |
| 緊急対応 | Azure CLI | 即座に変更を反映可能 |

## 次のステップ

- [Single モード概要に戻る](README.md)
- [Multiple モードへ進む](../02-multiple-mode/README.md)
- [ツール比較](../04-tool-comparison/README.md)
