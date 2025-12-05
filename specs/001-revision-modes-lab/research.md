# Research: Azure Container Apps リビジョンモード ラボ

**Date**: 2025-12-03（更新: 2025-12-05）  
**Status**: Complete

## 調査項目

### 0. ゼロダウンタイムデプロイ設定（2025-12-05 追加）

**Decision**: minReplicas: 1 + Startup Probe + 最適化された Readiness Probe を適用

**調査結果（問題）**:
- 監視スクリプト実行時にステータスコード 000（接続失敗）が約 3.4% 発生
- リビジョン切り替え時に一時的な接続断が発生
- 原因: `minReplicas: 0` によるコールドスタートと、プローブ設定の最適化不足

**Rationale**:
1. **minReplicas: 1**: コールドスタートを防止。常に 1 つ以上のレプリカを稼働させることで、リビジョン切り替え時の遅延を解消
2. **Startup Probe**: 初期起動時の遅延に対応。`failureThreshold: 30` で最大 30 秒の起動時間を許容
3. **Readiness Probe 最適化**: `periodSeconds: 1` で準備完了を早期検出。トラフィック受け入れ開始を高速化

**設定変更（Before/After）**:

| 設定項目 | Before | After | 理由 |
|---------|--------|-------|------|
| `minReplicas` | 0 | 1 | コールドスタート防止 |
| Startup Probe | なし | 追加 | 初期起動の猶予確保 |
| Readiness `initialDelaySeconds` | 3 | 0 | Startup Probe で代替 |
| Readiness `periodSeconds` | 5 | 1 | 準備完了の早期検出 |
| Liveness `initialDelaySeconds` | 5 | 5 | 変更なし |
| Liveness `periodSeconds` | 10 | 10 | 変更なし |

**プローブ動作フロー**:
```
[コンテナ起動]
     ↓
[Startup Probe 開始] - 1秒間隔で /health をチェック、最大30回まで失敗許容
     ↓
[Startup Probe 成功]
     ↓
[Readiness Probe 開始] - 1秒間隔で /health をチェック
     ↓
[トラフィック受け入れ開始]
     ↓
[Liveness Probe 開始] - 10秒間隔で健全性監視
```

**Alternatives considered**:
- `minReplicas: 0` を維持しプローブのみ最適化: コールドスタート時間を完全には解消できない
- `minReplicas: 2` 以上: コスト増加、ラボ用途には過剰

**Reference**: 
- [Azure Container Apps - Health probes](https://learn.microsoft.com/en-us/azure/container-apps/health-probes)
- [Azure Container Apps - Scaling](https://learn.microsoft.com/en-us/azure/container-apps/scale-app)

### 1. Azure Developer CLI 1.20 Layered Provisioning

**Decision**: azd 1.20+ の Layered Provisioning を使用して shared/environment レイヤーを分離

**Rationale**:
- 共有リソース（ACR）を一度だけデプロイし、複数環境で再利用可能
- Container App を provisioning から分離し、`azd deploy` で高速イテレーション
- 仕様書の FR-008, FR-009, FR-010 要件を満たす

**Alternatives considered**:
- 従来の単一レイヤー azd: 環境ごとに ACR を作成し、コスト増・複雑化
- Bicep モジュールのみ（azd なし）: デプロイ手順が複雑化

**Reference**: [azd 1.20 Release Notes](https://github.com/Azure/azure-dev/releases/tag/azure-dev-cli_1.20.0)

### 2. Container Apps リビジョン名のアプリケーション取得

**Decision**: 保留（実装時に調査）

**調査結果**:
- `CONTAINER_APP_REVISION` 環境変数は Container Apps が自動設定するが、利用可能かどうか要確認
- `CONTAINER_APP_REPLICA_NAME` 環境変数でレプリカ名は取得可能
- hostname（`socket.gethostname()`）にはリビジョン名が含まれる可能性あり

**Rationale**: 
- hostname からリビジョン名を抽出できる可能性が高い（形式: `<app-name>--<suffix>-<replica-id>`）
- 実装時に実際の環境で確認し、最適な方法を選択

**Alternatives considered**:
- Azure SDK でメタデータ取得: 過剰な複雑さ、追加依存関係
- Bicep で環境変数として注入: リビジョン作成時の循環参照問題

### 3. 同一ソースからの複数サービスデプロイ

**Decision**: 各サービスで個別にビルドを実行（標準フロー）

**Rationale**:
- ラボの手順をシンプルに保つため、標準的な azd ワークフローを採用
- Docker のレイヤーキャッシュにより、2回目以降のビルドは高速
- 追加の設定やスクリプトが不要

**Alternatives considered**:
- **Customizable azd up workflow（hooks）**: `prepackage` / `postpackage` フックで1回ビルドし、複数サービスにプッシュ可能だが、ラボ手順が複雑化
- **azd package + azd publish**: 別々のコマンドでパッケージとレジストリへのプッシュを分離可能。1回のビルドでパッケージを作成し、`azd publish` で複数回プッシュできるが、手順が増加
- **azd deploy --from-package**: ビルド済みパッケージからのデプロイが可能だが、azure.yaml の `image` プロパティでイメージ参照する場合、タグの動的解決が困難（azd は `azd-deploy-{timestamp}` 形式のタグを使用するため、ビルドサービスとイメージ参照サービス間でタグを共有する標準的な方法がない）

**Reference**: [azd October 2024 Release - Customizable azd up workflow](https://devblogs.microsoft.com/azure-developer-cli/azd-october-2024/)

### 4. FastAPI + uv による Python アプリケーション構成

**Decision**: FastAPI + uvicorn + uv（マルチステージ Docker ビルド）

**Rationale**:
- FastAPI: 軽量、高速、自動 OpenAPI ドキュメント生成
- uv: 高速な依存関係解決、モダンな Python ツール
- マルチステージビルド: イメージサイズ削減（~100MB 以下を目標）

**Alternatives considered**:
- Flask: FastAPI より機能が限定的
- Poetry: uv より遅い依存関係解決
- 単一ステージビルド: イメージサイズ増大

### 4. Bicep での Layered Provisioning 実装パターン

**Decision**: レイヤーごとに個別の Bicep ファイル（shared/shared.bicep, environment/environment.bicep）

**Rationale**:
- azure.yaml でレイヤー定義することで、azd が適切なデプロイ順序を管理
- 各レイヤーが独立したファイルのため、メンテナンス性向上
- subscription スコープでリソースグループを動的に作成

**実装パターン**:
```yaml
# azure.yaml
infra:
  provider: bicep
  layers:
    shared:
      path: ./infra/shared
    environment:
      path: ./infra/environment
```

### 5. リソースグループ分離の実装

**Decision**: `targetScope: 'subscription'` でリソースグループを動的作成

**Rationale**:
- 参考ドキュメント（Azure Developer CLI: Dev-to-Prod Deployment with Layered Infrastructure）に準拠
- 共有リソース（ACR）と環境固有リソース（Container Apps Environment）を完全に分離
- `azd down` で両リソースグループを完全削除可能

**リソースグループ命名規則**:
- 共有: `rg-{azure.yaml name}-{AZURE_ENV_NAME}-shared`
- 環境固有: `rg-{azure.yaml name}-{AZURE_ENV_NAME}`

**実装パターン**:
```bicep
// shared/shared.bicep
targetScope = 'subscription'

param location string
param environmentName string
param principalId string = ''

var abbrs = loadJsonContent('../abbreviations.json')
var resourceToken = toLower(uniqueString(subscription().id, environmentName, location))
var tags = { 'azd-env-name': environmentName }
var sharedResourceGroupName = '${abbrs.resourcesResourceGroups}${environmentName}-shared'

resource sharedRg 'Microsoft.Resources/resourceGroups@2021-04-01' = {
  name: sharedResourceGroupName
  location: location
  tags: tags
}

module acr 'acr.bicep' = {
  name: 'acr-deployment'
  scope: sharedRg
  params: {
    name: '${abbrs.containerRegistryRegistries}${resourceToken}'
    location: location
    tags: tags
    adminUserEnabled: true
  }
}

output AZURE_CONTAINER_REGISTRY_NAME string = acr.outputs.name
output AZURE_CONTAINER_REGISTRY_ENDPOINT string = acr.outputs.loginServer
output AZURE_CONTAINER_REGISTRY_ID string = acr.outputs.id
output SHARED_RESOURCE_GROUP_NAME string = sharedRg.name
```

**Reference**: [Azure Developer CLI: Dev-to-Prod Deployment with Layered Infrastructure](https://devblogs.microsoft.com/azure-developer-cli/azure-developer-cli-dev-to-prod-deployment-with-layered-infrastructure/)

### 6. クロスリソースグループ ACR ロール割り当て

**Decision**: Container App Bicep で ACR を既存リソースとして参照し、ACR スコープでロール割り当て

**Rationale**:
- 共有リソースグループの ACR に対して、環境リソースグループの Managed Identity にロールを割り当てる必要がある
- `existing` キーワードと `scope` パラメータでクロスリソースグループ参照が可能
- User-assigned Managed Identity を使用（最小権限の原則）

**実装パターン**:
```bicep
// sample-app-*.bicep
param containerRegistryName string
param sharedResourceGroupName string

// 共有リソースグループの ACR を参照
resource acr 'Microsoft.ContainerRegistry/registries@2023-07-01' existing = {
  name: containerRegistryName
  scope: resourceGroup(sharedResourceGroupName)
}

// User-assigned Managed Identity
resource managedIdentity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: '${containerAppName}-identity'
  location: location
}

// ACR スコープでロール割り当て（リソースグループスコープではなく）
resource acrPullRoleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(containerAppName, managedIdentity.id, 'acrpull')
  scope: acr  // ← 重要: ACR リソースをスコープに指定
  properties: {
    principalId: managedIdentity.properties.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      '7f951dda-4ed3-4680-a7ca-43fe172d538d'  // AcrPull
    )
  }
}
```

**注意点**:
- `scope: resourceGroup()` を使用した暗黙的スコープは現在のリソースグループを参照
- クロスリソースグループの場合は `scope: acr` で ACR リソース自体をスコープに指定
- principalType は User-assigned Managed Identity の場合 `'ServicePrincipal'` を使用

### 7. 監視スクリプトの実装言語

**Decision**: Bash スクリプト

**Rationale**:
- 追加依存関係なし（curl, jq のみ）
- すべての開発環境で動作
- シンプルで理解しやすい

**Alternatives considered**:
- Python スクリプト: 追加依存関係が必要
- PowerShell: クロスプラットフォーム対応が複雑

### 6. Container Apps リビジョンモードの Bicep 設定

**Decision**: `activeRevisionsMode` プロパティで制御

**実装パターン**:
```bicep
resource containerApp 'Microsoft.App/containerApps@2024-03-01' = {
  properties: {
    configuration: {
      activeRevisionsMode: revisionMode // 'Single' or 'Multiple'
      ingress: {
        traffic: trafficConfig // Multiple モード時のトラフィック分割
      }
    }
  }
}
```

**Deployment Labels**: Azure CLI で設定（`az containerapp revision label add`）。Bicep での直接サポートは限定的。

### 7. Container App 構成

**Decision**: リビジョンモードごとに専用の Container App を作成（3 つの Container App）

**調査結果**:

| 構成 | メリット | デメリット |
|------|---------|-----------|
| **モード別 Container App** | 並行比較可能、独立実験、モジュール再利用 | リソース数増加 |

**Rationale**:
- 各モードの動作を独立して学習・比較可能
- ゼロスケール機能により、使用していない Container App のコストを抑制
- モード間の干渉がなく、独立した実験が可能

**実装構造**:
```text
infra/app/
├── sample-app-single.bicep           # Single モード用
├── sample-app-single.parameters.json
├── sample-app-multiple.bicep         # Multiple モード用
├── sample-app-multiple.parameters.json
├── sample-app-labels.bicep           # Labels モード用
└── sample-app-labels.parameters.json
```

azure.yaml のサービス定義から各 Bicep ファイルが参照されます。

## 未解決事項

| 項目 | 状態 | 解決予定 |
|------|------|---------|
| リビジョン名のアプリ取得方法 | 保留 | 実装フェーズで実環境確認 |
| azd 1.20 の Container Apps 分離設定 | 要確認 | azure.yaml 設定時に確認 |

## 次のステップ

Phase 1 に進み、以下を作成:
1. `data-model.md`: API レスポンスモデル、Bicep パラメータモデル
2. `contracts/sample-app.yaml`: OpenAPI スキーマ
3. `quickstart.md`: 環境構築クイックスタート
