# 機能仕様書: Azure Container Apps リビジョンモード ラボ

**機能ブランチ**: `001-revision-modes-lab`  
**作成日**: 2025-12-03  
**ステータス**: レビュー中  
**入力**: Azure Container Apps の 3 つのリビジョンモード（Single、Deployment labels、Multiple）を理解するためのラボ環境

## Clarifications

### Session 2025-12-05 (2)

- Q: 監視スクリプトでステータスコード 000（接続失敗）が発生する原因と対策は？ → A: リビジョン切り替え時の一時的な接続失敗とコールドスタートが原因。minReplicas を 1 以上に設定し、適切なプローブ設定でゼロダウンタイムを実現する
- Q: ラボでゼロダウンタイムを体験させるための Container App 設定は？ → A: minReplicas: 1（コールドスタート防止）、Startup Probe 追加（初期起動の猶予）、Readiness Probe 最適化（準備完了の早期検出）

### Session 2025-12-05

- Q: リソースグループ分離後、`azd down` での共有リソースグループ（ACR）の削除ポリシーは？ → A: `azd down` ですべてのリソースグループを削除（ラボ環境のクリーンアップを優先）
- Q: リソースグループ命名規則の `{project}` と `{env}` の値の取得元は？ → A: azd 標準変数を使用（`{project}` = azure.yaml の name、`{env}` = AZURE_ENV_NAME）
- Q: ACR へのイメージプル権限のクロスリソースグループ設定方法は？ → A: Container App ごとの User-assigned Managed Identity を維持し、ACR リソース ID を shared レイヤーから受け取り、ACR スコープでロール割り当て
- Q: 仕様のディレクトリ構造と実装の Container App Bicep ファイル構成の不一致は？ → A: 実装に合わせて仕様を修正（各リビジョンモード用に個別ファイル構成）

## ユーザーシナリオとテスト *(必須)*

### ユーザーストーリー 1 - ラボ環境のデプロイ (優先度: P1)

学習者として、単一のコマンドでラボ環境全体をデプロイし、Azure Container Apps のリビジョンモードを学習する準備を整えたい。

**この優先度の理由**: すべてのラボシナリオの前提条件。環境がなければ何も学習できない。

**独立テスト**: `azd up` または同等のコマンドを実行し、すべてのリソースが正常にデプロイされることを確認できる。

**受け入れシナリオ**:

1. **Given** Azure サブスクリプションへのアクセス権がある、**When** デプロイコマンドを実行する、**Then** 必要なすべての Azure リソース（Container Apps Environment、Container App、Container Registry）が作成される
2. **Given** デプロイが完了した、**When** アプリケーション URL にアクセスする、**Then** サンプルアプリケーションが応答を返す
3. **Given** ラボを終了したい、**When** 破棄コマンドを実行する、**Then** すべてのリソースがクリーンに削除される

---

### ユーザーストーリー 2 - Single リビジョンモードの理解 (優先度: P2)

学習者として、Single リビジョンモードの動作を理解し、新しいリビジョンがデプロイされたときに自動的にトラフィックが切り替わることを確認したい。

**この優先度の理由**: Single モードはデフォルトであり、最も基本的なリビジョン管理。他のモードを理解する前に習得すべき。

**独立テスト**: Single モードの Container App に新しいイメージをデプロイし、ダウンタイムなしで自動切り替えが行われることを確認できる。

**受け入れシナリオ**:

1. **Given** Single モードで Container App がデプロイされている、**When** アプリケーションを更新してデプロイする、**Then** 新しいリビジョンが作成され、古いリビジョンは自動的に非アクティブ化される
2. **Given** 新しいリビジョンがプロビジョニング中、**When** アプリケーション URL にアクセスする、**Then** 古いリビジョンが引き続きトラフィックを処理する（ゼロダウンタイム）
3. **Given** 新しいリビジョンの準備が完了した、**When** アプリケーション URL にアクセスする、**Then** 新しいリビジョンがトラフィックを処理している

---

### ユーザーストーリー 3 - Multiple リビジョンモードの理解 (優先度: P3)

学習者として、Multiple リビジョンモードでトラフィック分割を設定し、複数のリビジョンに異なる割合でトラフィックを分配できることを確認したい。

**この優先度の理由**: トラフィック分割は A/B テストやカナリアリリースに必要な高度な機能。

**独立テスト**: Multiple モードで 2 つのリビジョンを作成し、トラフィック分割ルールを設定して、各リビジョンが設定された割合でトラフィックを受け取ることを確認できる。

**受け入れシナリオ**:

1. **Given** Multiple モードで Container App がデプロイされている、**When** 新しいリビジョンを作成する、**Then** 古いリビジョンと新しいリビジョンの両方がアクティブ状態を維持する
2. **Given** 2 つのアクティブなリビジョンがある、**When** トラフィック分割を 80:20 に設定する、**Then** リクエストが設定された割合で各リビジョンに分配される
3. **Given** トラフィック分割が設定されている、**When** 古いリビジョンを非アクティブ化する、**Then** すべてのトラフィックが残りのアクティブなリビジョンに向けられる

---

### ユーザーストーリー 4 - Deployment labels モードの理解 (優先度: P4)

学習者として、Deployment labels モード（プレビュー機能）を使用して、リビジョンにラベル（staging、prod など）を自動割り当てし、ラベル経由で直接アクセスできることを確認したい。Labels モードは Single や Multiple とは独立した第3のリビジョンモードである。

**この優先度の理由**: Deployment labels はプレビュー機能であり、より高度なデプロイ戦略のために使用される。

**独立テスト**: Labels モードでリビジョンをデプロイし、targetLabel が自動割り当てされることを確認できる。

**受け入れシナリオ**:

1. **Given** Labels モードで Container App がデプロイされている、**When** 新しいリビジョンをデプロイする、**Then** 指定した targetLabel が自動的に割り当てられる
2. **Given** ラベルが割り当てられたリビジョンがある、**When** 同じラベルで新しいリビジョンをデプロイする、**Then** ラベルが新しいリビジョンに移動し、古いリビジョンは自動的に非アクティブ化される
3. **Given** 複数のラベル（staging, prod など）がある、**When** ラベル経由の URL にアクセスする、**Then** 各ラベルに対応するリビジョンが応答する

---

### ユーザーストーリー 5 - azd と Azure CLI の使い分け理解 (優先度: P2)

学習者として、azd と Azure CLI それぞれの得意な操作と、併用時の注意点を理解し、適切なツール選択ができるようになりたい。

**この優先度の理由**: 実運用では両方のツールを使い分ける必要がある。ツールの特性を理解しないと、意図しない状態変更やトラブルを招く。

**独立テスト**: azd でデプロイした環境に対して Azure CLI で操作を行い、その影響を確認できる。

**受け入れシナリオ**:

1. **Given** azd でデプロイされた Container App がある、**When** Azure CLI でトラフィック分割を変更する、**Then** トラフィック分割が変更され、azd の状態とは独立して動作することを確認できる
2. **Given** Azure CLI でトラフィック分割を設定した状態、**When** `azd deploy` を実行する、**Then** トラフィック設定がどのように影響を受けるかを理解できる
3. **Given** 緊急のロールバックが必要な状況、**When** Azure CLI で即座にトラフィックを切り替える、**Then** ダウンタイムなしで古いリビジョンに戻せることを確認できる

---

### エッジケース

- デプロイ中にプロビジョニングが失敗した場合はどうなるか？ → 古いリビジョンがトラフィックを処理し続ける
- 100 を超える非アクティブなリビジョンがある場合はどうなるか？ → 最も古いリビジョンがパージされる
- トラフィック分割の合計が 100% でない場合はどうなるか？ → 残りは最新のリビジョンに割り当てられる

## 要件 *(必須)*

### 機能要件

- **FR-001**: ラボ環境は Azure Developer CLI (azd) を使用してデプロイできること
- **FR-002**: ラボ環境は `azd down` で完全に削除できること
- **FR-003**: サンプルアプリケーションは識別情報（バージョン、リビジョンモード、ホスト名等）を JSON で返すこと
- **FR-004**: サンプルアプリケーションはバージョンをソースコードに埋め込み、コード変更を明示できること
- **FR-005**: Bicep テンプレートは 3 つのリビジョンモード（Single、Multiple、Deployment labels）すべてをサポートすること
- **FR-006**: 各リビジョンモードのシナリオには、ステップバイステップの手順ドキュメントがあること
- **FR-007**: 環境固有の値（リソースグループ名、リージョン等）はパラメータ化されていること
- **FR-008**: Layered Provisioning を使用して、共有リソース（ACR 等）と環境固有リソースを分離し、**それぞれ別のリソースグループにデプロイすること**
- **FR-008a**: 共有リソース用リソースグループ（命名: `rg-{azure.yaml の name}-shared`）に ACR をデプロイすること（環境に依存しない）
- **FR-008b**: 環境固有リソース用リソースグループ（命名: `rg-{azure.yaml の name}-{AZURE_ENV_NAME}`）に Container Apps Environment をデプロイすること
- **FR-008c**: Container App の User-assigned Managed Identity に ACR スコープで AcrPull ロールを割り当てること（クロスリソースグループ対応）
- **FR-009**: 共有リソースは一度だけデプロイし、複数の環境（dev、staging 等）で再利用できること
- **FR-009a**: `azd down` 実行時は共有リソースグループと環境リソースグループの両方を削除すること（ラボ環境のクリーンアップ）
- **FR-010**: Container App のデプロイは provisioning から分離し、`azd deploy` で独立して実行できること
- **FR-011**: 各リビジョンモードに対して、azd と Azure CLI それぞれの操作方法をドキュメント化すること
- **FR-012**: azd と Azure CLI の操作が及ぼす影響（状態変更、副作用）を明確に説明すること
- **FR-013**: azd 管理下のリソースに対して Azure CLI で操作した場合の影響を体験できるシナリオを含めること
- **FR-014**: 操作中のアプリケーション可用性を監視するため、一定間隔でリクエストを送信するスクリプトを提供すること
- **FR-015**: 監視スクリプトはレスポンスからリビジョン情報を取得し、トラフィック分割の実際の動作を可視化できること
- **FR-016**: サンプルアプリケーションは Python (FastAPI) で実装し、シンプルで理解しやすい構成とすること
- **FR-017**: サンプルアプリケーションのプロジェクト管理は uv を使用すること
- **FR-018**: Container App はゼロダウンタイムデプロイを実現するため、以下のプローブとスケール設定を適用すること：
  - **minReplicas**: 1 以上（コールドスタート防止）
  - **Startup Probe**: 初期起動時の遅延に対応（initialDelaySeconds: 0, periodSeconds: 1, failureThreshold: 30）
  - **Readiness Probe**: 準備完了の早期検出（initialDelaySeconds: 0, periodSeconds: 1）
  - **Liveness Probe**: 実行中の健全性監視（initialDelaySeconds: 5, periodSeconds: 10）
- **FR-019**: 監視スクリプトによる検証で、リビジョン切り替え時の成功率が 99% 以上であること

## アーキテクチャ *(必須)*

### Layered Provisioning 構成

Azure Developer CLI 1.20 以降の Layered Provisioning 機能を使用して、インフラストラクチャを以下の 2 つのレイヤーに分離し、**それぞれ別のリソースグループにデプロイする**：

```
┌─────────────────────────────────────────────────────────────────┐
│              共有レイヤー (shared)                               │
│  ┌─────────────────────────────────────────────────────────────┐│
│  │ Resource Group: rg-{project}-shared (環境に依存しない)        ││
│  │ ┌─────────────────────────────────────────────────────────┐ ││
│  │ │ Azure Container Registry (ACR)                          │ ││
│  │ │ - 全環境で共有 (dev, staging, prod)                         │ ││
│  │ │ - イメージのプッシュ/プル                                 │ ││
│  │ └─────────────────────────────────────────────────────────┘ ││
│  └─────────────────────────────────────────────────────────────┘│
└─────────────────────────────────────────────────────────────────┘
                              ▼
┌─────────────────────────────────────────────────────────────────┐
│              環境レイヤー (environment)                          │
│  ┌─────────────────────────────────────────────────────────────┐│
│  │ Resource Group: rg-{project}-{env}  (例: rg-aca-lab-dev)    ││
│  │ ┌─────────────────────────────────────────────────────────┐ ││
│  │ │ Container Apps Environment                              │ ││
│  │ │ - Log Analytics Workspace                               │ ││
│  │ │ - 環境固有の設定                                         │ ││
│  │ └─────────────────────────────────────────────────────────┘ ││
│  └─────────────────────────────────────────────────────────────┘│
│                                                                 │
│  ※ 複数環境（dev, staging, prod）は別々のリソースグループに展開可能  │
└─────────────────────────────────────────────────────────────────┘
                              ▼
┌─────────────────────────────────────────────────────────────────┐
│            アプリケーションレイヤー (deploy)                      │
│  ┌─────────────────────────────────────────────────────────────┐│
│  │  Container App (azd deploy で管理)                          ││
│  │  - 環境レイヤーと同じリソースグループにデプロイ                  ││
│  │  - provisioning から分離                                    ││
│  │  - リビジョンの作成・更新                                     ││
│  │  - トラフィック分割の設定                                     ││
│  └─────────────────────────────────────────────────────────────┘│
└─────────────────────────────────────────────────────────────────┘
```

### リソースグループ分離の利点

| 利点 | 説明 |
|------|------|
| **ライフサイクル管理** | 共有リソースと環境リソースを独立して管理・削除可能 |
| **コスト管理** | リソースグループ単位でコストを追跡可能 |
| **アクセス制御** | リソースグループ単位で RBAC を設定可能 |
| **複数環境対応** | 同じ共有リソースを参照しつつ、環境ごとに独立したリソースグループを作成可能 |

### Container App 構成

リビジョンモードごとに専用の Container App を作成する。これにより各モードの動作を独立して学習・比較できる。

```
Container Apps Environment
├── sample-app-single     # Single モード専用
├── sample-app-multiple   # Multiple モード専用
└── sample-app-labels     # Labels モード専用（Deployment labels）
```

**構成の利点**:
- 各モードの動作を並行して比較可能
- モード間の干渉がなく、独立した実験が可能

### ゼロダウンタイムデプロイ設定

リビジョン切り替え時のダウンタイムを防止するため、以下の設定を適用する：

#### スケール設定

| 設定 | 値 | 理由 |
|------|-----|------|
| `minReplicas` | 1 | コールドスタートを防止。常に1つ以上のレプリカを稼働させる |
| `maxReplicas` | 3 | 負荷に応じたスケールアウト上限 |

> **注記**: `minReplicas: 0` はコスト最適化には有効だが、リビジョン切り替え時にコールドスタートが発生し、一時的な接続失敗（ステータスコード 000）の原因となる。ラボではゼロダウンタイムの体験を優先するため `minReplicas: 1` を使用する。

#### プローブ設定

| プローブ | 目的 | 設定 |
|---------|------|------|
| **Startup Probe** | 初期起動の完了を待つ | `initialDelaySeconds: 0`, `periodSeconds: 1`, `failureThreshold: 30` |
| **Readiness Probe** | トラフィック受け入れ準備の確認 | `initialDelaySeconds: 0`, `periodSeconds: 5` |
| **Liveness Probe** | 実行中の健全性監視 | `initialDelaySeconds: 5`, `periodSeconds: 10` |

**プローブ動作フロー**:

```
[コンテナ起動]
     ↓
[Startup Probe 開始]
  - 1秒間隔で /health をチェック
  - 最大30回（30秒）まで失敗を許容
  - 成功するまで Readiness/Liveness は開始しない
     ↓
[Startup Probe 成功]
     ↓
[Readiness Probe 開始]
  - 5秒間隔で /health をチェック
  - 成功すればトラフィックを受け入れ開始
     ↓
[トラフィック受け入れ開始]
     ↓
[Liveness Probe 開始]
  - 5秒後から10秒間隔でチェック
  - 失敗すればコンテナを再起動
```

**Bicep 設定例**:

```bicep
probes: [
  {
    type: 'Startup'
    httpGet: {
      path: '/health'
      port: 8080
    }
    initialDelaySeconds: 0
    periodSeconds: 1
    failureThreshold: 30
  }
  {
    type: 'Readiness'
    httpGet: {
      path: '/health'
      port: 8080
    }
    initialDelaySeconds: 0
    periodSeconds: 5
  }
  {
    type: 'Liveness'
    httpGet: {
      path: '/health'
      port: 8080
    }
    initialDelaySeconds: 5
    periodSeconds: 10
  }
]
```

### Labels モード固有の設定

Labels モードは独立した第3のリビジョンモードであり、以下の追加設定が必要：

| 設定項目 | 説明 | 必須 |
|---------|------|------|
| `activeRevisionsMode` | `Labels` を指定 | ✅ |
| `targetLabel` | 新しいリビジョンに自動割り当てするラベル名 | ✅ |

**API バージョン要件**: `2024-10-02-preview` 以降

**Bicep 設定例**:

```bicep
resource containerApp 'Microsoft.App/containerApps@2024-10-02-preview' = {
  properties: {
    configuration: {
      activeRevisionsMode: 'Labels'
      targetLabel: 'latest'
      ingress: {
        traffic: [
          {
            label: 'latest'
            weight: 100
          }
        ]
      }
    }
  }
}
```

**Labels モードの特徴**:
- 新しいリビジョンをデプロイすると、指定した `targetLabel` が自動的に割り当てられる
- ラベルが別のリビジョンに移動すると、古いリビジョンは自動的に非アクティブ化される
- ラベル経由のトラフィック分割（`--label-weight`）が可能

**Bicep ファイル構造**:

```text
infra/
├── sample-app-single.bicep           # Single モード用
├── sample-app-single.parameters.json
├── sample-app-multiple.bicep         # Multiple モード用
├── sample-app-multiple.parameters.json
├── sample-app-labels.bicep           # Labels モード用
└── sample-app-labels.parameters.json
```

各 Container App は個別の Bicep ファイルで定義され、azure.yaml のサービス定義から参照されます。

> **注記**: Deployment labels は独立したリビジョンモードであり、API バージョン `2024-10-02-preview` 以降で `activeRevisionsMode: 'Labels'` として設定する。`targetLabel` パラメータが必須。

### Container Apps の Provisioning 分離

Azure Developer CLI 1.20 では、Container Apps を provisioning から分離できる機能が追加された。これにより：

1. **インフラ変更とアプリデプロイの分離**: Container Apps Environment などのインフラは `azd provision` で管理し、Container App 自体は `azd deploy` で管理
2. **高速なイテレーション**: アプリケーションの更新時にインフラの再プロビジョニングが不要
3. **リビジョン管理の柔軟性**: `azd deploy` でリビジョンを作成し、トラフィック分割を制御

### レイヤー別リソース構成

| レイヤー | リソースグループ | リソース | 管理コマンド | 説明 |
|---------|-----------------|---------|-------------|------|
| **shared** | `rg-{project}-{env}-shared` | Azure Container Registry | `azd provision --layer shared` | コンテナイメージの保存。全環境で共有 |
| **environment** | `rg-{project}-{env}` | Container Apps Environment | `azd provision --layer environment` | Container App のホスト環境 |
| **environment** | `rg-{project}-{env}` | Log Analytics Workspace | `azd provision --layer environment` | ログとメトリクスの収集 |
| **deploy** | `rg-{project}-{env}` | Container App | `azd deploy` | リビジョンモードを設定するアプリケーション |

> **注記**: `{project}` はプロジェクト名（例: `aca-rev-mode-lab`）、`{env}` は環境名（例: `dev`、`staging`、`prod`）に置き換えられます。

### azd コマンドフロー

```bash
# 1. 共有リソースのデプロイ（初回のみ）
azd provision --layer shared

# 2. 環境固有リソースのデプロイ（Container Apps Environment など）
azd provision --layer environment --environment dev

# 3. アプリケーションのデプロイ（Container App - provisioning から分離）
azd deploy

# リビジョンの更新（インフラ変更なし、高速）
azd deploy

# または、すべてを一括で実行
azd up
```

### azure.yaml の設定例

```yaml
name: aca-revision-mode-lab
metadata:
  template: aca-revision-mode-lab@1.0.0

services:
  sample-app:
    project: ./src/sample-app
    host: containerapp
    # Container App を provisioning から分離
    provision:
      skip: true
```

### 主要エンティティ

- **Container Apps Environment**: Container App をホストする環境。すべての Container App が共有するネットワーク境界
- **Container App**: リビジョンモードを設定するアプリケーション本体。複数のリビジョンを持つことができる
- **Revision**: Container App の不変のスナップショット。イメージやスケール設定の変更ごとに新しいリビジョンが作成される
- **Traffic Split Rule**: 複数のリビジョン間でトラフィックを分配するルール
- **Label**: リビジョンに割り当てる名前付きエンドポイント。特定のリビジョンへの直接アクセスに使用

## azd と Azure CLI の操作比較 *(必須)*

### 概要

このラボでは、Azure Developer CLI (azd) と Azure CLI (az) の両方を使用して Container Apps を操作する。
それぞれのツールの特性、可能な操作、および操作が及ぼす影響を理解することが重要である。

### ツールの役割分担

| 観点 | azd | Azure CLI (az) |
|------|-----|----------------|
| **主な用途** | アプリケーション開発ライフサイクル全体の管理 | 個別 Azure リソースの詳細な操作 |
| **抽象度** | 高い（アプリ中心の抽象化） | 低い（リソース中心の操作） |
| **状態管理** | `.azure/` フォルダで環境状態を追跡 | 状態管理なし（Azure 上のリソースを直接操作） |
| **IaC 連携** | Bicep/Terraform と密接に連携 | IaC なしで直接操作可能 |

### リビジョンモード別：操作と影響の比較

#### Single モード

| 操作 | azd | Azure CLI | 影響・注意点 |
|------|-----|-----------|-------------|
| **新しいリビジョンの作成** | `azd deploy` | `az containerapp update --image <image>` | 両方とも新リビジョンを作成し、古いリビジョンを自動的に非アクティブ化 |
| **リビジョン一覧の確認** | - | `az containerapp revision list` | azd には直接的なリビジョン一覧コマンドなし |
| **アプリ設定の変更** | `azd deploy`（コード変更を伴う場合） | `az containerapp update --set-env-vars` | Azure CLI で変更すると azd の状態と乖離する可能性あり |
| **スケール設定の変更** | `azd provision`（Bicep 変更を伴う） | `az containerapp update --min-replicas --max-replicas` | Azure CLI で変更すると次回 `azd provision` で上書きされる可能性あり |

#### Multiple モード

| 操作 | azd | Azure CLI | 影響・注意点 |
|------|-----|-----------|-------------|
| **新しいリビジョンの作成** | `azd deploy` | `az containerapp update --image <image>` | 両方とも新リビジョンを作成。Multiple モードでは古いリビジョンはアクティブなまま |
| **トラフィック分割の設定** | - | `az containerapp ingress traffic set --revision-weight` | azd にはトラフィック分割の直接的なコマンドなし。Azure CLI で設定 |
| **リビジョンの非アクティブ化** | - | `az containerapp revision deactivate` | azd にはリビジョン管理の直接的なコマンドなし |
| **リビジョンの再アクティブ化** | - | `az containerapp revision activate` | 非アクティブなリビジョンを再度アクティブ化 |

#### Deployment Labels モード（Labels リビジョンモード）

| 操作 | azd | Azure CLI | 影響・注意点 |
|------|-----|-----------|-------------|
| **Labels モードでアプリ作成** | `azd up` | `az containerapp create --revisions-mode labels --target-label <label>` | Labels モードでは targetLabel が必須 |
| **新リビジョンにラベル付与** | `azd deploy` | `az containerapp update --target-label <label>` | 新リビジョン作成時にラベルを自動割り当て |
| **ラベル履歴の確認** | - | `az containerapp label-history show --label <label>` | ラベルに関連付けられたリビジョン履歴 |
| **ラベルベースのトラフィック分割** | - | `az containerapp ingress traffic set --label-weight <label>=<weight>` | ラベル名でトラフィック分割 |
| **ラベルの追加** | - | `az containerapp revision label add --label <label> --revision <rev>` | 既存リビジョンにラベル追加 |
| **ラベルの削除** | - | `az containerapp revision label remove --label <label>` | ラベルを削除 |
| **ラベル経由のアクセス** | - | URL: `<label>---<app-name>.<region>.azurecontainerapps.io` | ラベル専用 URL でアクセス |

### azd と Azure CLI の併用時の注意点

#### 状態の乖離（State Drift）

```
┌─────────────────────────────────────────────────────────────┐
│                    azd の状態管理                            │
│  ┌─────────────────────────────────────────────────────────┐ │
│  │  .azure/<env>/                                          │ │
│  │  ├── .env                 # 環境変数                     │ │
│  │  └── config.json          # 環境設定                     │ │
│  └─────────────────────────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────────┘
         │                                    │
         │ azd deploy                         │ az containerapp update
         ▼                                    ▼
┌─────────────────────────────────────────────────────────────┐
│                    Azure 上のリソース                        │
│  ┌─────────────────────────────────────────────────────────┐ │
│  │  Container App                                          │ │
│  │  - Image: v2                                            │ │
│  │  - Traffic: 100% → latest                               │ │
│  │  - Labels: staging → rev-abc123                         │ │
│  └─────────────────────────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────────┘
```

**乖離が発生するケース**:

1. **Azure CLI でトラフィック分割を変更** → azd の状態には反映されない
2. **Azure CLI でラベルを設定** → 次回 `azd provision` で上書きされる可能性
3. **Azure Portal で設定変更** → azd/CLI どちらの状態にも反映されない

**推奨されるワークフロー**:

| 操作カテゴリ | 推奨ツール | 理由 |
|-------------|-----------|------|
| インフラの初期構築 | azd provision | IaC で一貫性を保つ |
| アプリのデプロイ | azd deploy | ビルド・プッシュ・デプロイを統合 |
| トラフィック分割 | Azure CLI | azd にはトラフィック分割コマンドなし |
| ラベル管理 | Azure CLI | azd にはラベル管理コマンドなし |
| リビジョン管理 | Azure CLI | azd にはリビジョン管理コマンドなし |
| 緊急ロールバック | Azure CLI | 即座にトラフィックを切り替え可能 |

### ラボシナリオ：状態乖離の体験

以下のシナリオで、azd と Azure CLI の併用による状態乖離を体験する：

**シナリオ A: Azure CLI でのトラフィック変更後の azd deploy**

1. `azd deploy` で v1 をデプロイ
2. `azd deploy` で v2 をデプロイ（Multiple モード）
3. `az containerapp ingress traffic set` で v1:80%, v2:20% に設定
4. `azd deploy` で v3 をデプロイ
5. **観察**: トラフィック分割はどうなるか？（v3 に 100% が割り当てられる）

**シナリオ B: Azure CLI でのラベル設定後の azd provision**

1. `azd up` で初期デプロイ
2. `az containerapp revision label add` で "staging" ラベルを設定
3. `azd provision` を再実行
4. **観察**: ラベルは維持されるか？（Bicep の定義による）

**シナリオ C: 緊急ロールバック**

1. `azd deploy` で v1, v2, v3 を順次デプロイ
2. v3 に問題が発生
3. `az containerapp ingress traffic set` で v2 に 100% トラフィックを切り替え
4. **観察**: ダウンタイムなしで即座にロールバック可能

## 成功基準 *(必須)*

### 測定可能な成果

- **SC-001**: 学習者はラボ環境を 15 分以内にデプロイ完了できる（`azd up` コマンド実行開始から全リソースのプロビジョニング完了まで）
- **SC-002**: 学習者は各リビジョンモードのシナリオを 30 分以内に完了できる
- **SC-003**: ラボ環境の削除後、Azure サブスクリプションに残留リソースがない
- **SC-004**: サンプルアプリケーションの更新からトラフィック切り替えまで 5 分以内に完了する

## 前提条件

- Azure サブスクリプションへのアクセス
- Azure CLI がインストールされていること（containerapp 拡張機能と `--allow-preview true` が必要）
- Azure Developer CLI (azd) 1.21 以降がインストールされていること（Layered Provisioning のため必須）
- Docker がインストールされていること（ローカルビルドの場合）
- uv がインストールされていること（ローカル開発の場合）

## スコープ外

- プライベートネットワーク（VNet 統合）の構成（シンプルさのため）
- カスタムドメインと SSL 証明書の設定
- Dapr 統合
- 本番環境向けのセキュリティ強化（ラボ目的のため）

## ディレクトリ構造

```
/
├── azure.yaml                    # azd プロジェクト定義
├── infra/
│   ├── abbreviations.json       # リソース名の略称定義
│   ├── shared/                  # 共有レイヤー（別リソースグループにデプロイ）
│   │   ├── shared.bicep         # 共有リソース定義
│   │   ├── shared.parameters.json
│   │   └── acr.bicep            # Azure Container Registry
│   ├── environment/             # 環境レイヤー（別リソースグループにデプロイ）
│   │   ├── environment.bicep    # 環境固有リソース定義
│   │   ├── environment.parameters.json
│   │   └── aca-env.bicep        # Container Apps Environment
│   ├── sample-app-single.bicep          # Single モード用 Container App
│   ├── sample-app-single.parameters.json
│   ├── sample-app-multiple.bicep        # Multiple モード用 Container App
│   ├── sample-app-multiple.parameters.json
│   ├── sample-app-labels.bicep          # Labels モード用 Container App
│   └── sample-app-labels.parameters.json
├── src/
│   └── sample-app/              # サンプルアプリケーション (Python/FastAPI)
│       ├── pyproject.toml       # uv プロジェクト定義
│       ├── uv.lock              # 依存関係ロックファイル
│       ├── Dockerfile           # マルチステージビルド
│       └── app/
│           ├── __init__.py
│           └── main.py          # FastAPI アプリケーション
├── scripts/
│   └── monitor-app.sh           # アプリケーション可用性監視スクリプト
└── docs/
    ├── 00-setup.md              # 環境セットアップガイド
    ├── 01-single-mode/
    │   ├── README.md            # Single モード概要
    │   ├── azd-operations.md    # azd での操作ガイド
    │   └── cli-operations.md    # Azure CLI での操作ガイド
    ├── 02-multiple-mode/
    │   ├── README.md            # Multiple モード概要
    │   ├── azd-operations.md    # azd での操作ガイド
    │   ├── cli-operations.md    # Azure CLI での操作ガイド
    │   └── traffic-split.md     # トラフィック分割の詳細
    ├── 03-labels-mode/
    │   ├── README.md            # Labels モード概要
    │   ├── azd-operations.md    # azd での操作ガイド
    │   └── cli-operations.md    # Azure CLI での操作（ラベル管理）
    ├── 04-tool-comparison/
    │   ├── README.md            # ツール比較概要
    │   ├── state-drift.md       # 状態乖離の解説と体験
    │   └── best-practices.md    # 併用のベストプラクティス
    └── appendix/
        ├── command-reference.md # コマンドリファレンス
        └── troubleshooting.md   # トラブルシューティング
```

## 監視スクリプト仕様

### 目的

操作（デプロイ、トラフィック分割変更、スケーリングなど）実行中のアプリケーション可用性をリアルタイムで観測し、各リビジョンモードの動作特性を視覚的に理解する。

## サンプルアプリケーション仕様

### 技術スタック

| 項目 | 選定 | 理由 |
|------|------|------|
| **言語** | Python 3.12+ | シンプルで読みやすく、学習者が理解しやすい |
| **フレームワーク** | FastAPI | 軽量で高速、自動 API ドキュメント生成 |
| **プロジェクト管理** | uv | 高速な依存関係解決、モダンな Python ツール |
| **ASGI サーバー** | uvicorn | FastAPI の推奨サーバー |

### エンドポイント設計

| エンドポイント | メソッド | 説明 |
|---------------|---------|------|
| `/` | GET | アプリケーション情報を JSON で返す |
| `/health` | GET | ヘルスチェック用。Container Apps の liveness/readiness probe に使用 |

### レスポンス例

#### GET /

```json
{
  "app_name": "sample-app",
  "version": "1.0.0",
  "revision_mode": "Multiple",
  "hostname": "sample-app--abc123-6f7b8c9d0e",
  "timestamp": "2025-12-03T10:30:00Z"
}
```

**フィールド説明**:

| フィールド | 説明 | 用途 |
|---------|------|------|
| `app_name` | アプリケーション名 | 識別用 |
| `version` | アプリケーションバージョン（ソースコードに埋め込み） | コード変更の確認 |
| `revision_mode` | Container App のリビジョンモード（環境変数から取得） | 現在のモード確認 |
| `hostname` | コンテナのホスト名（レプリカ識別子含む） | スケールアウト時のレプリカ分散確認 |
| `timestamp` | レスポンス生成時刻 | デバッグ用 |

> **調査結果**: リビジョン名は環境変数 `CONTAINER_APP_REVISION` で取得可能。Container Apps ランタイムが自動的に設定する。
>
> ```python
> import os
> revision = os.getenv("CONTAINER_APP_REVISION", "unknown")
> ```

#### GET /health

```json
{
  "status": "healthy"
}
```

### 環境変数

| 変数名 | 説明 | 設定元 |
|--------|------|--------|
| `REVISION_MODE` | リビジョンモード（Single / Multiple / Labels） | Bicep/azd から注入 |

### ホスト名の取得

ホスト名はコンテナ内で Python の標準ライブラリを使用して取得する：

```python
import socket

hostname = socket.gethostname()  # 例: "sample-app--abc123-6f7b8c9d0e"
```

これにより、環境変数に依存せず、アプリケーション内部でレプリカを識別できる。

### バージョン管理

アプリケーションバージョンは「コードを変えた」ことを明示するため、実行時の環境変数ではなく、以下のいずれかの方法で管理する：

**方法 1: ソースコードに埋め込み（推奨）**

```python
# app/main.py
APP_VERSION = "1.0.0"  # バージョンアップ時にこの値を変更
```

**方法 2: pyproject.toml から取得**

```python
# app/main.py
from importlib.metadata import version
APP_VERSION = version("sample-app")  # pyproject.toml の version を参照
```

### Dockerfile 構成

```dockerfile
# マルチステージビルドで軽量イメージを作成
FROM ghcr.io/astral-sh/uv:python3.12-bookworm-slim AS builder

WORKDIR /app
COPY pyproject.toml uv.lock ./
RUN uv sync --frozen --no-dev

COPY app ./app

FROM python:3.12-slim-bookworm AS runtime

WORKDIR /app
COPY --from=builder /app/.venv /app/.venv
COPY --from=builder /app/app ./app

ENV PATH="/app/.venv/bin:$PATH"

EXPOSE 8080
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8080"]
```

### pyproject.toml

```toml
[project]
name = "sample-app"
version = "1.0.0"
description = "Azure Container Apps revision mode lab sample application"
requires-python = ">=3.12"
dependencies = [
    "fastapi>=0.115.0",
    "uvicorn[standard]>=0.32.0",
]

[build-system]
requires = ["hatchling"]
build-backend = "hatchling.build"
```

### 監視スクリプト機能要件（詳細）

- 指定したエンドポイントに対して一定間隔でHTTPリクエストを送信
- レスポンスヘッダまたはボディからリビジョン情報を抽出
- リクエストごとにタイムスタンプ、HTTPステータス、レスポンスタイム、リビジョン名を記録
- トラフィック分割時の実際の分散状況を可視化
- 操作ログと突き合わせることで、操作の影響タイミングを特定可能

### 使用例

```bash
# 基本的な使用方法
./scripts/monitor-app.sh --url https://<app-name>.<region>.azurecontainerapps.io --interval 1

# 出力例（トラフィック分割 80:20 の場合）
2024-01-15 10:30:01 | 200 | 45ms  | sample-app--v1
2024-01-15 10:30:02 | 200 | 42ms  | sample-app--v1
2024-01-15 10:30:03 | 200 | 51ms  | sample-app--v2
2024-01-15 10:30:04 | 200 | 44ms  | sample-app--v1
2024-01-15 10:30:05 | 200 | 47ms  | sample-app--v1
2024-01-15 10:30:06 | 200 | 43ms  | sample-app--v1
2024-01-15 10:30:07 | 200 | 48ms  | sample-app--v1
2024-01-15 10:30:08 | 200 | 52ms  | sample-app--v2
...
# Ctrl+C で終了時にサマリーを表示
--- Summary ---
Total requests: 100
Success rate: 100% (100/100)
Avg response time: 46ms
Revision distribution:
  sample-app--v1: 80 (80.0%)
  sample-app--v2: 20 (20.0%)
```

### 観測シナリオ

| シナリオ | 観測ポイント |
|---------|-------------|
| Single モードでの更新 | 新リビジョンへの即時切り替え、旧リビジョンからのレスポンス消失タイミング |
| Multiple モードでの段階的移行 | 設定した重み付け通りにトラフィックが分散されているか |
| Labels モードでのラベル切り替え | ラベル付きエンドポイントの切り替え前後の動作 |
| スケールイン/アウト | レスポンスタイムへの影響、特定リビジョンの比率変化 |
| エラー発生時 | HTTPステータスコードの変化、復旧までの時間 |

### 出力オプション

- `--format json` : JSON形式で出力（後処理用）
- `--output <file>` : ファイルに結果を保存
- `--no-summary` : サマリー表示を抑制
- `--header <name>` : リビジョン情報を取得するカスタムヘッダ名を指定
