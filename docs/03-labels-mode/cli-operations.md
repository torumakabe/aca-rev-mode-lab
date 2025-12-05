# Labels モード: Azure CLI での操作

Azure CLI を使用した Labels モード（Deployment Labels）の Container App 操作ガイドです。

## Labels モードでのアプリ作成

Labels モードは `--revisions-mode labels` で指定します：

```bash
az containerapp create \
  --name sample-app-labels \
  --resource-group <resource-group> \
  --image <image> \
  --environment <environment-name> \
  --ingress external \
  --target-port 8080 \
  --revisions-mode labels \
  --target-label prod
```

## 新しいリビジョンの作成

Labels モードでは、`--target-label` で新しいリビジョンに割り当てるラベルを指定します：

```bash
az containerapp update \
  --name sample-app-labels \
  --resource-group <resource-group> \
  --image <new-image> \
  --target-label staging
```

## ラベル履歴の表示

各ラベルの履歴を確認できます：

```bash
az containerapp label-history show \
  --name sample-app-labels \
  --resource-group <resource-group> \
  --label staging
```

## トラフィック分割（ラベルベース）

Labels モードでは、ラベル名でトラフィック分割を設定します：

```bash
az containerapp ingress traffic show \
  --name sample-app-labels \
  --resource-group <resource-group>

az containerapp ingress traffic set \
  --name sample-app-labels \
  --resource-group <resource-group> \
  --label-weight staging=20 prod=80
```

## ラベル管理コマンド

### ラベルの一覧表示

```bash
az containerapp revision label list \
  --name sample-app-labels \
  --resource-group <resource-group>
```

### ラベルの割り当て

既存のリビジョンにラベルを割り当て：

```bash
az containerapp revision label add \
  --name sample-app-labels \
  --resource-group <resource-group> \
  --label <label-name> \
  --revision <revision-name>
```

例：

```bash
# staging ラベルを割り当て
az containerapp revision label add \
  --name sample-app-labels \
  --resource-group <resource-group> \
  --label staging \
  --revision sample-app-labels--abc123
```

### ラベルのスワップ

ラベルを別のリビジョンに移動：

```bash
az containerapp revision label swap \
  --name sample-app-labels \
  --resource-group <resource-group> \
  --source <label-name> \
  --target <new-revision-or-label>
```

例：

```bash
# staging ラベルを新しいリビジョンに移動
az containerapp revision label swap \
  --name sample-app-labels \
  --resource-group <resource-group> \
  --source staging \
  --target sample-app-labels--xyz789
```

### ラベルの削除

```bash
az containerapp revision label remove \
  --name sample-app-labels \
  --resource-group <resource-group> \
  --label <label-name>
```

## ハンズオン: Blue-Green デプロイ

### シナリオ: blue → green 切り替え

#### 1. 初期状態の確認

```bash
# 現在のリビジョンとラベルを確認
az containerapp revision list \
  --name sample-app-labels \
  --resource-group <resource-group> \
  --output table

az containerapp revision label list \
  --name sample-app-labels \
  --resource-group <resource-group>
```

#### 2. 初期ラベルの設定

```bash
# 現在のリビジョンに blue ラベルを設定
az containerapp revision label add \
  --name sample-app-labels \
  --resource-group <resource-group> \
  --label blue \
  --revision sample-app-labels--<current-revision>

# トラフィックを blue に 100%
az containerapp ingress traffic set \
  --name sample-app-labels \
  --resource-group <resource-group> \
  --label-weight blue=100
```

#### 3. 新しいバージョンを green としてデプロイ

```bash
# green ラベルで新しいリビジョンを作成
az containerapp update \
  --name sample-app-labels \
  --resource-group <resource-group> \
  --image <new-image> \
  --target-label green
```

#### 4. green 環境でテスト

```bash
# green ラベル URL でアクセス
curl -s https://green---sample-app-labels.<region>.azurecontainerapps.io/
```

#### 5. トラフィックを green に切り替え

```bash
# 徐々に切り替え
az containerapp ingress traffic set \
  --name sample-app-labels \
  --resource-group <resource-group> \
  --label-weight blue=50 green=50

# 完全に切り替え
az containerapp ingress traffic set \
  --name sample-app-labels \
  --resource-group <resource-group> \
  --label-weight green=100
```

#### 6. 確認

```bash
# メイン URL でアクセス
curl -s $SERVICE_SAMPLE_APP_LABELS_URI

# ラベル履歴を確認
az containerapp label-history show \
  --name sample-app-labels \
  --resource-group <resource-group> \
  --label green
```

#### 7. ロールバック（必要な場合）

```bash
# 問題があれば blue に戻す
az containerapp ingress traffic set \
  --name sample-app-labels \
  --resource-group <resource-group> \
  --label-weight blue=100
```

## ハンズオン: ステージングリリース

### シナリオ: staging → prod プロモーション

#### 1. staging ラベルで新機能をデプロイ

```bash
az containerapp update \
  --name sample-app-labels \
  --resource-group <resource-group> \
  --image <new-image> \
  --target-label staging
```

#### 2. staging 環境でテスト

```bash
curl -s https://staging---sample-app-labels.<region>.azurecontainerapps.io/
```

#### 3. staging を prod に昇格

```bash
# staging のリビジョンを確認
STAGING_REVISION=$(az containerapp revision label list \
  --name sample-app-labels \
  --resource-group <resource-group> \
  --query "[?name=='staging'].revisionName" -o tsv)

# prod ラベルを staging のリビジョンに割り当て
az containerapp revision label add \
  --name sample-app-labels \
  --resource-group <resource-group> \
  --label prod \
  --revision $STAGING_REVISION

# トラフィックを prod に切り替え
az containerapp ingress traffic set \
  --name sample-app-labels \
  --resource-group <resource-group> \
  --label-weight prod=100
```

## 注意事項

### ラベル名の制限

- 英数字とハイフンのみ使用可能
- 最大 64 文字
- 先頭と末尾はハイフン以外

### 予約されたラベル名

- `latest`: Container Apps が内部で使用（使用非推奨）

### プレビュー機能

Deployment Labels は現在プレビュー機能です。本番環境での使用には注意が必要です。

### 自動非アクティブ化

Labels モードでは、ラベルから参照されなくなったリビジョンは自動的に停止されます。これにより、リソース使用量が最適化されます。

## 次のステップ

- [Labels モード概要に戻る](README.md)
- [azd での操作](azd-operations.md)
- [ツール比較へ進む](../04-tool-comparison/README.md)
