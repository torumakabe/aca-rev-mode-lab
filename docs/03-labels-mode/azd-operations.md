# Labels モード: azd での操作

Azure Developer CLI (azd) を使用した Labels モード（Deployment Labels）の Container App 操作ガイドです。

## azd の Labels モード対応

azd は Bicep を通じて Labels モードをサポートします。`azure.yaml` と Bicep ファイルの設定により、Labels モードでの Container App を管理できます。

### Bicep での Labels モード設定

```bicep
resource containerApp 'Microsoft.App/containerApps@2024-10-02-preview' = {
  name: containerAppName
  location: location
  properties: {
    configuration: {
      activeRevisionsMode: 'Labels'  // Labels モード
      targetLabel: targetLabel        // 新しいリビジョンに割り当てるラベル
      ingress: {
        traffic: [
          {
            label: targetLabel
            latestRevision: true
            weight: 100
          }
        ]
      }
    }
  }
}
```

### パラメータでのラベル指定

`parameters.json` で環境変数からラベルを取得：

```json
{
  "targetLabel": {
    "value": "${SERVICE_SAMPLE_APP_LABELS_TARGET_LABEL:=latest}"
  }
}
```

## azd での操作

### 初回デプロイ

```bash
# 環境変数でラベルを指定（オプション）
azd env set SERVICE_SAMPLE_APP_LABELS_TARGET_LABEL prod

# デプロイ
azd deploy --service sample-app-labels
```

### ラベルを指定したデプロイ

```bash
# staging ラベルで新しいリビジョンをデプロイ
azd env set SERVICE_SAMPLE_APP_LABELS_TARGET_LABEL staging
azd deploy --service sample-app-labels
```

## azd と Azure CLI の併用

一部のラベル操作は Azure CLI が必要です：

| 操作 | azd | Azure CLI |
|------|-----|-----------|
| 新しいリビジョンの作成 | ✅ `azd deploy` | ✅ `az containerapp update` |
| ラベル付きデプロイ | ✅ Bicep `targetLabel` | ✅ `--target-label` |
| **ラベル履歴の確認** | ❌ | ✅ `az containerapp label-history show` |
| **ラベルのスワップ** | ❌ | ✅ `az containerapp revision label swap` |
| **ラベルの削除** | ❌ | ✅ `az containerapp revision label remove` |
| **トラフィック分割** | ❌ | ✅ `az containerapp ingress traffic set` |

## 推奨ワークフロー

### ワークフロー 1: azd のみでシンプルに

```bash
# 開発環境
azd env set SERVICE_SAMPLE_APP_LABELS_TARGET_LABEL dev
azd deploy --service sample-app-labels
# https://dev---sample-app-labels... でアクセス

# ステージング環境
azd env set SERVICE_SAMPLE_APP_LABELS_TARGET_LABEL staging
azd deploy --service sample-app-labels
# https://staging---sample-app-labels... でアクセス

# 本番環境
azd env set SERVICE_SAMPLE_APP_LABELS_TARGET_LABEL prod
azd deploy --service sample-app-labels
# https://prod---sample-app-labels... でアクセス
```

### ワークフロー 2: azd + Azure CLI で高度な管理

```bash
# 1. staging ラベルでデプロイ
azd env set SERVICE_SAMPLE_APP_LABELS_TARGET_LABEL staging
azd deploy --service sample-app-labels

# 2. staging URL でテスト
curl -s https://staging---sample-app-labels.<region>.azurecontainerapps.io/

# 3. ラベル履歴を確認
az containerapp label-history show \
  --name sample-app-labels \
  --resource-group <resource-group> \
  --label staging

# 4. staging を prod に昇格（スワップ）
az containerapp revision label swap \
  --name sample-app-labels \
  --resource-group <resource-group> \
  --source staging \
  --target prod

# 5. トラフィックを prod に切り替え
az containerapp ingress traffic set \
  --name sample-app-labels \
  --resource-group <resource-group> \
  --label-weight prod=100
```

## 状態乖離に関する注意

### azd と Azure CLI の併用時

Azure CLI でラベル設定を変更した場合、azd の状態と乖離が発生します：

```
azd deploy (targetLabel=staging)
    ↓
az containerapp revision label swap --source staging --target prod
    ↓
⚠️ azd の環境変数は staging のまま
    ↓
次の azd deploy では再び staging に割り当て
```

### 推奨対策

1. **azd 環境変数を更新**: ラベル変更後、`azd env set` で同期
2. **一貫した運用**: azd または Azure CLI のどちらかに統一
3. **CI/CD での管理**: 環境変数を CI/CD パイプラインで管理

## 次のステップ

- [Azure CLI での操作](cli-operations.md)
- [Labels モード概要に戻る](README.md)
- [ツール比較へ進む](../04-tool-comparison/README.md)
