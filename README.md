# Azure Container Apps リビジョンモード ラボ

Azure Container Apps の 3 つのリビジョンモード（Single、Multiple、Deployment labels）を学習するためのハンズオンラボ環境です。

## 概要

このラボでは、Azure Container Apps のリビジョン管理機能を体験を通じて理解します：

- **Single モード**: 新しいリビジョンがデプロイされると自動的にトラフィックが切り替わる
- **Multiple モード**: 複数のリビジョンを同時に実行し、トラフィック分割が可能
- **Deployment labels モード**: リビジョンにラベルを割り当て、ラベル経由でアクセス可能

## クイックスタート

```bash
# リポジトリをクローン
git clone https://github.com/torumakabe/aca-rev-mode-lab.git
cd aca-rev-mode-lab

# Azure にログイン
az login
azd auth login

# 環境をデプロイ
azd up

# クリーンアップ
azd down
```

> 📋 **前提条件・詳細手順**: [環境セットアップガイド](docs/00-setup.md) を参照してください。
> 
> 主な要件: Azure CLI (containerapp 拡張機能)、azd 1.21+、Docker、uv

## ラボコンテンツ

### セットアップ

- [環境セットアップガイド](docs/00-setup.md)

### リビジョンモード

| モード | ドキュメント | 説明 |
|--------|-------------|------|
| **Single** | [docs/01-single-mode/](docs/01-single-mode/README.md) | デフォルトモード、自動トラフィック切り替え |
| **Multiple** | [docs/02-multiple-mode/](docs/02-multiple-mode/README.md) | トラフィック分割、カナリアリリース |
| **Labels** | [docs/03-labels-mode/](docs/03-labels-mode/README.md) | ラベルによるリビジョン管理 |

### ツール比較

- [azd と Azure CLI の使い分け](docs/04-tool-comparison/README.md)

### 付録

- [コマンドリファレンス](docs/appendix/command-reference.md)
- [トラブルシューティング](docs/appendix/troubleshooting.md)

## アーキテクチャ

### Layered Provisioning 構成

このラボでは Layered Provisioning を使用して、**2 つの独立したリソースグループ**にリソースを分離してデプロイします。

```
┌─────────────────────────────────────────────────────────────┐
│  共有リソースグループ: rg-aca-rev-mode-lab-shared           │
│                 shared レイヤー（環境に依存しない）           │
│  ┌─────────────────────────────────────────────────────────┐ │
│  │  Azure Container Registry (ACR)                         │ │
│  │  - 全環境で共有 (dev, staging, prod)                     │ │
│  └─────────────────────────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────────┘
                              ↓
┌─────────────────────────────────────────────────────────────┐
│  環境リソースグループ: rg-aca-rev-mode-lab-{env}             │
│               environment レイヤー                           │
│  ┌─────────────────────────────────────────────────────────┐ │
│  │  Container Apps Environment + Log Analytics             │ │
│  └─────────────────────────────────────────────────────────┘ │
│  ┌─────────────────┐  ┌─────────────────┐  ┌─────────────────┐
│  │ sample-app      │  │ sample-app      │  │ sample-app      │
│  │ -single         │  │ -multiple       │  │ -labels         │
│  │ (Single モード) │  │ (Multiple モード)│  │ (Labels モード) │
│  └─────────────────┘  └─────────────────┘  └─────────────────┘
└─────────────────────────────────────────────────────────────┘
```

### リソースグループ分離のメリット

| メリット | 説明 |
|---------|------|
| **ライフサイクル管理** | 共有リソースと環境リソースを独立して管理・削除可能 |
| **リソース共有** | ACR を複数環境（dev, staging, prod）で共有可能 |
| **コスト管理** | リソースグループ単位でコストを追跡可能 |
| **アクセス制御** | リソースグループ単位で RBAC を設定可能 |

> 📝 **クリーンアップ**: `azd down` で両方のリソースグループが削除されます。

## 監視スクリプト

操作（デプロイ、トラフィック分割変更、スケーリングなど）実行中のアプリケーション可用性をリアルタイムで観測するための監視スクリプトを提供しています：

```bash
source <(azd env get-values)
./scripts/monitor-app.sh --url $SERVICE_SAMPLE_APP_MULTIPLE_URI --interval 1
```

## 技術スタック

- **インフラストラクチャ**: Bicep
- **オーケストレーション**: Azure Developer CLI (azd) 1.21+
- **サンプルアプリケーション**: Python 3.12+ / FastAPI / uv
- **コンテナ**: Azure Container Apps

## ライセンス

MIT License
