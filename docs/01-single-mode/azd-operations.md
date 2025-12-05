# Single モード: azd での操作

Azure Developer CLI (azd) を使用した Single モードの Container App 操作ガイドです。

## 基本操作

### 新しいバージョンのデプロイ

```bash
# アプリケーションのバージョンを変更後
azd deploy --service sample-app-single
```

このコマンドは以下を実行します：
1. Docker イメージのビルド
2. ACR へのプッシュ
3. Container App の更新（新しいリビジョンの作成）
4. 自動的にトラフィックが新しいリビジョンに切り替わる

### 全サービスのデプロイ

```bash
# すべての Container App を更新
azd deploy
```

## デプロイの確認

### 環境の状態確認

```bash
# デプロイされたリソースの確認
azd show
```

### アプリケーションへのアクセス

```bash
# 環境変数から URL を取得してアクセス
curl -s $(azd env get-values | grep SAMPLE_APP_SINGLE_URL | cut -d'=' -f2 | tr -d '"')
```

## バージョンアップの手順

### 1. コードの変更

```python
# src/sample-app/app/main.py
APP_VERSION = "1.2.0"  # バージョンを更新
```

### 2. デプロイ

```bash
# Single モードのアプリのみをデプロイ
azd deploy --service sample-app-single
```

### 3. 確認

```bash
curl -s $SERVICE_SAMPLE_APP_SINGLE_URI
# version が 1.2.0 になっていることを確認
```

## azd の利点

| 利点 | 説明 |
|------|------|
| **統合されたワークフロー** | ビルド、プッシュ、デプロイが一つのコマンドで完了 |
| **環境管理** | 複数環境（dev, staging, prod）を簡単に切り替え |
| **状態追跡** | `.azure/` フォルダで環境状態を追跡 |
| **再現性** | 同じコマンドで同じ結果を得られる |

## azd の制限事項

Single モードでは、azd だけで十分な操作が可能です。ただし、以下の操作には Azure CLI が必要です：

| 操作 | azd | Azure CLI |
|------|-----|-----------|
| 新しいリビジョンの作成 | ✅ `azd deploy` | ✅ `az containerapp update` |
| リビジョン一覧の確認 | ❌ | ✅ `az containerapp revision list` |
| リビジョンの詳細確認 | ❌ | ✅ `az containerapp revision show` |
| ログの確認 | ❌ | ✅ `az containerapp logs show` |

## 次のステップ

- [Azure CLI での操作](cli-operations.md)
- [Multiple モードへ進む](../02-multiple-mode/README.md)
