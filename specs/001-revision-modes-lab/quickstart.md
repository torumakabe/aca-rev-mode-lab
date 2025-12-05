# Quickstart: Azure Container Apps リビジョンモード ラボ

このガイドでは、ラボ環境を素早くセットアップし、最初のデプロイを完了する手順を説明します。

## 前提条件

以下のツールがインストールされていることを確認してください：

| ツール | バージョン | 確認コマンド |
|--------|----------|-------------|
| Azure CLI | 2.50+ | `az --version` |
| Azure Developer CLI (azd) | **1.20+** | `azd version` |
| Docker | 20.10+ | `docker --version` |
| uv | 0.4+ | `uv --version` |

> ⚠️ **重要**: azd 1.20 以降が必要です（Layered Provisioning 機能のため）

## セットアップ手順

### 1. リポジトリのクローン

```bash
git clone https://github.com/torumakabe/aca-rev-mode-lab.git
cd aca-rev-mode-lab
```

### 2. Azure へのログイン

```bash
# Azure CLI でログイン
az login

# azd でログイン
azd auth login
```

### 3. 環境の初期化

```bash
# azd 環境を初期化（環境名を指定）
azd init --environment dev
```

### 4. デプロイ

```bash
# すべてのリソースをデプロイ
azd up
```

デプロイが完了すると、以下が作成されます：
- **共有リソースグループ** (`rg-aca-rev-mode-lab-shared`): Azure Container Registry（環境に依存しない）
- **環境リソースグループ** (`rg-aca-rev-mode-lab-dev`): Container Apps Environment と 3 つの Container App

### 5. 動作確認

```bash
# Single モードのアプリにアクセス
curl https://sample-app-single.<region>.azurecontainerapps.io/

# Multiple モードのアプリにアクセス
curl https://sample-app-multiple.<region>.azurecontainerapps.io/

# Labels モードのアプリにアクセス
curl https://sample-app-labels.<region>.azurecontainerapps.io/

# 期待されるレスポンス例（Single モード）:
# {
#   "app_name": "sample-app",
#   "version": "1.0.0",
#   "revision_mode": "Single",
#   "hostname": "sample-app-single--xxx-yyy",
#   "timestamp": "2025-12-03T10:30:00Z"
# }
```

## Layered Provisioning（オプション）

共有リソースと環境固有リソースを分けてデプロイする場合：

```bash
# 1. 共有リソース（ACR）をデプロイ
# → rg-aca-rev-mode-lab-shared リソースグループを作成（環境に依存しない）
azd provision --layer shared

# 2. 環境固有リソース（Container Apps Environment）をデプロイ
# → rg-aca-rev-mode-lab-dev リソースグループを作成
azd provision --layer environment

# 3. アプリケーションをデプロイ
azd deploy
```

## クリーンアップ

```bash
# すべてのリソースを削除（両方のリソースグループを削除）
azd down
```

> 📝 **削除されるリソースグループ**:
> - `rg-aca-rev-mode-lab-shared`（共有リソースグループ）
> - `rg-aca-rev-mode-lab-dev`（環境リソースグループ）

## 次のステップ

- [Single モードのラボ](../../docs/01-single-mode/README.md)
- [Multiple モードのラボ](../../docs/02-multiple-mode/README.md)
- [Labels モードのラボ](../../docs/03-labels-mode/README.md)
- [ツール比較](../../docs/04-tool-comparison/README.md)

## トラブルシューティング

### azd up が失敗する

1. Azure サブスクリプションの権限を確認
2. リージョンの Container Apps 可用性を確認
3. `azd down` で既存リソースを削除してから再試行

### アプリケーションにアクセスできない

1. Container App のプロビジョニング状態を確認（各アプリ名で実行）:
   ```bash
   # Single モード
   az containerapp show --name sample-app-single --resource-group <rg-name> --query properties.provisioningState
   
   # Multiple モード
   az containerapp show --name sample-app-multiple --resource-group <rg-name> --query properties.provisioningState
   
   # Labels モード
   az containerapp show --name sample-app-labels --resource-group <rg-name> --query properties.provisioningState
   ```
2. リビジョンの状態を確認:
   ```bash
   az containerapp revision list --name sample-app-single --resource-group <rg-name> --output table
   ```
