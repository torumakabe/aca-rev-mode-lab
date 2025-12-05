# Multiple モード: azd での操作

Azure Developer CLI (azd) を使用した Multiple モードの Container App 操作ガイドです。

## 基本操作

### 新しいバージョンのデプロイ

```bash
# アプリケーションのバージョンを変更後
azd deploy --service sample-app-multiple
```

Multiple モードでは、新しいリビジョンがデプロイされても：
- 古いリビジョンはアクティブなまま
- トラフィックは自動的には切り替わらない（最新リビジョンに 100% が設定される場合あり）

## azd での制限事項

azd は高レベルの抽象化を提供するため、Multiple モード特有の操作には対応していません：

| 操作 | azd | Azure CLI |
|------|-----|-----------|
| 新しいリビジョンの作成 | ✅ `azd deploy` | ✅ `az containerapp update` |
| **トラフィック分割** | ❌ | ✅ `az containerapp ingress traffic set` |
| **リビジョンの非アクティブ化** | ❌ | ✅ `az containerapp revision deactivate` |
| リビジョン一覧の確認 | ❌ | ✅ `az containerapp revision list` |

## 推奨ワークフロー

Multiple モードでは、azd と Azure CLI を組み合わせて使用します：

### 1. 新しいバージョンのデプロイ（azd）

```bash
# バージョン変更後
azd deploy --service sample-app-multiple
```

### 2. トラフィック分割の設定（Azure CLI）

```bash
# リビジョン一覧を確認
az containerapp revision list \
  --name sample-app-multiple \
  --resource-group <resource-group> \
  --output table

# トラフィック分割を設定
az containerapp ingress traffic set \
  --name sample-app-multiple \
  --resource-group <resource-group> \
  --revision-weight <old-revision>=80 <new-revision>=20
```

### 3. 監視と検証

```bash
# 監視スクリプトで分割を確認
./scripts/monitor-app.sh --url $SERVICE_SAMPLE_APP_MULTIPLE_URI --interval 1
```

### 4. 完全移行または ロールバック

```bash
# 完全移行
az containerapp ingress traffic set \
  --name sample-app-multiple \
  --resource-group <resource-group> \
  --revision-weight <new-revision>=100

# または ロールバック
az containerapp ingress traffic set \
  --name sample-app-multiple \
  --resource-group <resource-group> \
  --revision-weight <old-revision>=100
```

## azd deploy 後のトラフィック動作

`azd deploy` を実行すると、Bicep の設定に基づいてトラフィックが設定されます：

```bicep
// infra/app/sample-app-multiple.bicep より
traffic: [
  {
    latestRevision: true
    weight: 100
  }
]
```

この設定により、`azd deploy` 後は最新リビジョンに 100% のトラフィックが割り当てられます。

> ⚠️ **注意**: Azure CLI でトラフィック分割を設定した後に `azd deploy` を実行すると、トラフィック設定が上書きされる可能性があります。

## 次のステップ

- [Azure CLI での操作](cli-operations.md)
- [トラフィック分割の詳細](traffic-split.md)
