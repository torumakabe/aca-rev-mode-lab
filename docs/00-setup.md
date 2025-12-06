# 環境セットアップガイド

このガイドでは、Azure Container Apps リビジョンモード ラボを開始するための環境セットアップ手順を説明します。

## 前提条件

### 動作確認環境

- **動作確認済み**: macOS Tahoe 26.1, Ubuntu 22.04(WSL)

### 必要なツール

| ツール | 動作確認済みバージョン | 確認コマンド | インストールガイド |
|--------|----------------------|-------------|------------------|
| Azure CLI | 2.81.0 | `az --version` | [Azure CLI のインストール](https://docs.microsoft.com/ja-jp/cli/azure/install-azure-cli) |
| Azure Developer CLI (azd) | **1.22.0** | `azd version` | [azd のインストール](https://learn.microsoft.com/ja-jp/azure/developer/azure-developer-cli/install-azd) |
| Docker | 29.1.2 | `docker --version` | [Docker のインストール](https://docs.docker.com/get-docker/) |
| uv | 0.7.2 | `uv --version` | [uv のインストール](https://docs.astral.sh/uv/getting-started/installation/) |
| jq | 1.6 | `jq --version` | [jq のインストール](https://jqlang.github.io/jq/download/) |

> ⚠️ **重要**: このラボでは azd 1.22 以降が必要です

### Azure サブスクリプション

- Azure サブスクリプションへのアクセスが必要です
- Container Apps、Container Registry の作成権限が必要です

## ツールのセットアップ

### Azure CLI

```bash
# Azure CLI を最新版にアップグレード
az upgrade

# containerapp 拡張機能をインストール
# Deployment Labels はプレビュー機能のため --allow-preview が必要
az extension add --name containerapp --upgrade --allow-preview true
```

> 📝 **注意**: Deployment Labels モードは現在プレビュー機能です。`--allow-preview true` フラグなしでは Labels 関連のコマンド（`--revisions-mode labels`, `--target-label`, `az containerapp label-history show` など）が使用できません。

### Azure Developer CLI (azd)

```bash
# azd のバージョン確認（1.22 以上であること）
azd version
```

> 📝 **バージョンが古い場合**: azd の更新が必要です。[azd のインストール](https://learn.microsoft.com/ja-jp/azure/developer/azure-developer-cli/install-azd) を参照してください。

## Azure へのログイン

```bash
# Azure CLI でログイン
az login

# azd でログイン
azd auth login
```

## リポジトリのクローン

```bash
git clone https://github.com/torumakabe/aca-rev-mode-lab.git
cd aca-rev-mode-lab
```

## 環境のデプロイ

### リソースグループ構成

このラボでは、Layered Provisioning を使用して 2 つのリソースグループにリソースを分離してデプロイします：

| リソースグループ | 命名規則 | 含まれるリソース |
|-----------------|---------|----------------|
| **共有 RG** | `rg-{project}-shared` | Azure Container Registry |
| **環境 RG** | `rg-{project}-{env}` | Container Apps Environment, Container Apps, Log Analytics |

> 💡 **共有リソースグループは環境に依存しません**。複数環境（dev, staging, prodなど）で同じ ACR を共有できます。

> 💡 **リソースグループ分離のメリット**:
> - ライフサイクル管理: 共有リソースと環境リソースを独立して管理・削除可能
> - リソース共有: ACR を複数環境で共有してコスト削減
> - コスト管理: リソースグループ単位でコストを追跡可能
> - アクセス制御: リソースグループ単位で RBAC を設定可能

### デプロイ

```bash
# すべてのリソースをデプロイ
azd up
```

プロンプト `? Enter a unique environment name:` には、`dev` など環境を識別できる名前を入力してください。azd では複数の環境（dev, staging, prod など）を作成し、`azd env select` で切り替えて使用できます。詳細は [azd 環境の概要](https://learn.microsoft.com/ja-jp/azure/developer/azure-developer-cli/environments-overview) を参照してください。

このコマンドは以下を実行します：
1. **shared レイヤー**: 共有リソースグループ (`rg-aca-rev-mode-lab-shared`) と Azure Container Registry のデプロイ
2. **environment レイヤー**: 環境リソースグループ (`rg-aca-rev-mode-lab-{env}`) と Container Apps Environment のデプロイ
3. **サービスデプロイ**: 3 つの Container App のビルドとデプロイ

> 📝 **注意**: Layered Provisioning は現在 beta 機能です。レイヤー個別の操作（`azd provision shared` など）も可能ですが、このラボでは一括デプロイを使用します。

## デプロイの確認

デプロイ完了後、以下のコマンドで各アプリの URL を環境変数に設定し、動作を確認します：

```bash
# azd の環境変数を現在のシェルに読み込み
source <(azd env get-values)

# Single モードのアプリ
curl -s $SERVICE_SAMPLE_APP_SINGLE_URI

# Multiple モードのアプリ
curl -s $SERVICE_SAMPLE_APP_MULTIPLE_URI

# Labels モードのアプリ
curl -s $SERVICE_SAMPLE_APP_LABELS_URI
```

期待されるレスポンス例：

```json
{
  "app_name": "sample-app",
  "version": "1.0.0",
  "revision_mode": "Single",
  "hostname": "sample-app-single--xxx-yyy",
  "timestamp": "2025-12-03T10:30:00Z"
}
```

## 環境の削除

ラボ終了後は、リソースを削除してコストを抑えましょう：

```bash
# 全リソースを一括削除（両方のリソースグループを削除）
azd down
```

> 📝 **削除されるリソースグループ**:
> - `rg-aca-rev-mode-lab-shared`（共有リソースグループ）
> - `rg-aca-rev-mode-lab-{env}`（環境リソースグループ）

> ⚠️ **注意**: 現時点では `azd down <layer>` でレイヤーを指定しても、依存関係にあるリソースグループ（共有リソースグループを含む）が削除される場合があります。レイヤー別の削除が必要な場合は、Azure CLI または Azure Portal を使用してください。（参照: [GitHub Issue #6324](https://github.com/Azure/azure-dev/issues/6324)）

## トラブルシューティング

### Azure へのログインに失敗する場合

```bash
# キャッシュをクリアして再ログイン
az account clear
az login

azd auth logout
azd auth login
```

## 次のステップ

環境のセットアップが完了したら、以下のラボに進んでください：

1. [Single リビジョンモード](01-single-mode/README.md) - 基本的なリビジョン管理
2. [Multiple リビジョンモード](02-multiple-mode/README.md) - トラフィック分割
3. [Labels モード](03-labels-mode/README.md) - ラベルによるリビジョン管理
4. [ツール比較](04-tool-comparison/README.md) - azd と Azure CLI の使い分け
