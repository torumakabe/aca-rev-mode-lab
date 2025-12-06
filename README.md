# Azure Container Apps リビジョンモード ラボ

Azure Container Apps の 3 つのリビジョンモード（Single、Multiple、Deployment labels）を学習するためのハンズオンラボ環境です。

## 概要

Azure Container Apps のリビジョンモードに Deployment labels が追加され、3つのモードが利用できるようになりました。このラボには以下の価値があります：

- **3 つのリビジョンモードを触って比較**: Single、Multiple、Labels モードを試用し、違いを体感
- **Azure Developer CLI (azd) と Azure CLI の使い分けを学習**: `azd deploy` と `azd publish` の違い、CLI との併用パターンを実践
- **構成ドリフトを安全に体験**: IaC と手動操作の競合を理解し、適切な対処法を習得
- **azd の新機能を体験**: Layered Provisioning や Container Apps 向け provision/deploy 分離機能を活用

> 💡 **本番環境では**: デプロイパイプラインを構築して運用するケースが一般的です。このラボは理解のために手作業を多用していますが、ここで得た知識と経験をパイプライン設計に活かしてください。

### リビジョンモードとは

- **Single モード**: 新しいリビジョンがデプロイされると自動的にトラフィックが切り替わる
- **Multiple モード**: 複数のリビジョンを同時に実行し、トラフィック分割が可能
- **Deployment labels モード**: リビジョン名を意識せず、ラベル（blue/green など）でトラフィック制御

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

## アーキテクチャ

### azd Layered Provisioning 構成

このラボでは azd Layered Provisioning を使用して、**2 つの独立したリソースグループ**にリソースを分離してデプロイします。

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

## azd deploy の動作について

このラボでは [Azure Container Apps 向け provision/deploy 分離機能](https://github.com/Azure/azure-dev/issues/4232) を使用しています。

**分離の仕組み**:
- `azd provision`: Container Apps **環境**（CAE）を作成（Container App は作成しない）
- `azd deploy`: Container **App** を作成・更新（Bicep 適用 + イメージプッシュ）

従来の azd では、構成変更は `azd provision` で、イメージ変更は `azd deploy` で行われ、**それぞれが新しいリビジョンを作成**していました。この分離機能により、`azd deploy` で構成とイメージを**1つのリビジョンにまとめて適用**できるようになりました。

| コマンド | 従来の動作 | このラボでの動作 |
|----------|-----------|-----------------|
| `azd provision` | Bicep 適用 → 新リビジョン作成 | Bicep 適用（環境・共有リソースのみ） |
| `azd deploy` | イメージ変更 → また新リビジョン作成 | ビルド + プッシュ + **Bicep 適用**（1リビジョン） |
| `azd publish` | - | ビルド + プッシュのみ |

> ⚠️ **CLI との併用時の注意**: CLI で行ったトラフィック分割やラベル設定は `azd deploy` で上書きされます。CLI と併用する場合は `azd publish` を使用してください。

## 技術スタック

- **インフラストラクチャ**: Bicep
- **オーケストレーション**: Azure Developer CLI (azd)
- **サンプルアプリケーション**: Python / FastAPI / uv
- **コンテナ**: Azure Container Apps

## ライセンス

MIT License
