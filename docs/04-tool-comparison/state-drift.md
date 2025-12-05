# 状態乖離（State Drift）の解説

azd と Azure CLI を併用すると、「状態乖離」が発生する可能性があります。このドキュメントでは、状態乖離の仕組みと対処法を解説します。

## 状態乖離とは

状態乖離（State Drift）とは、azd が管理する「期待される状態」と Azure 上の「実際の状態」が異なることを指します。

```
┌─────────────────────────────────────────────────────────────┐
│                    azd の状態管理                            │
│  ┌─────────────────────────────────────────────────────────┐ │
│  │  .azure/<env>/                                          │ │
│  │  ├── .env                 # 環境変数                     │ │
│  │  └── config.json          # 環境設定                     │ │
│  └─────────────────────────────────────────────────────────┘ │
│                                                             │
│  Bicep テンプレート（infra/）= 期待される状態                  │
└─────────────────────────────────────────────────────────────┘
         │                                    │
         │ azd deploy                         │ az containerapp update
         │ (Bicep の状態を適用)                │ (直接変更)
         ▼                                    ▼
┌─────────────────────────────────────────────────────────────┐
│                    Azure 上のリソース                        │
│  ┌─────────────────────────────────────────────────────────┐ │
│  │  Container App                                          │ │
│  │  - Image: v2                                            │ │
│  │  - Traffic: ???                                         │ │
│  │  - Labels: ???                                          │ │
│  └─────────────────────────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────────┘
```

## 乖離が発生するケース

### ケース 1: Azure CLI でトラフィック分割を変更

1. azd で初期デプロイ（Bicep: latest=100%）
2. Azure CLI でトラフィック分割を 80:20 に変更
3. azd deploy を実行
4. **結果**: トラフィック設定が Bicep の定義（latest=100%）に戻る

### ケース 2: Azure CLI でラベルを設定

1. azd で初期デプロイ
2. Azure CLI で staging ラベルを設定
3. azd provision を実行
4. **結果**: ラベルは Bicep で定義されていないため、削除される可能性

### ケース 3: Azure Portal で設定変更

1. azd で初期デプロイ
2. Azure Portal でスケール設定を変更
3. azd provision を実行
4. **結果**: スケール設定が Bicep の定義に戻る

## 体験シナリオ

### シナリオ A: トラフィック変更後の azd deploy

目的: Azure CLI でのトラフィック変更が azd deploy でどう影響を受けるかを体験

```bash
# azd の環境変数を現在のシェルに読み込み
source <(azd env get-values)

# 1. 初期状態を確認
curl -s $SERVICE_SAMPLE_APP_MULTIPLE_URI
# version: 1.0.0

# 2. 監視スクリプトを開始（別ターミナル）
./scripts/monitor-app.sh --url $SERVICE_SAMPLE_APP_MULTIPLE_URI --interval 1

# 3. バージョンを変更して azd deploy
# src/sample-app/app/main.py: APP_VERSION = "1.1.0"
azd deploy --service sample-app-multiple

# 4. トラフィック分割を設定
az containerapp ingress traffic set \
  --name sample-app-multiple \
  --resource-group <resource-group> \
  --revision-weight <v1-revision>=80 <v2-revision>=20

# 5. 監視スクリプトで 80:20 の分割を確認

# 6. バージョンを再度変更して azd deploy
# src/sample-app/app/main.py: APP_VERSION = "1.2.0"
azd deploy --service sample-app-multiple

# 7. 監視スクリプトを確認
# → トラフィックが v3 に 100% になっている（Bicep の設定に戻った）
```

### シナリオ B: ラベル設定後の azd provision

目的: Azure CLI でのラベル設定が azd provision でどう影響を受けるかを体験

```bash
# 1. 初期デプロイ
azd up

# 2. ラベルを設定
az containerapp revision label add \
  --name sample-app-labels \
  --resource-group <resource-group> \
  --label staging \
  --revision sample-app-labels--<revision>

# 3. ラベル URL でアクセス確認
curl -s https://staging---sample-app-labels.<region>.azurecontainerapps.io/

# 4. azd provision を実行
azd provision

# 5. ラベルが維持されているか確認
az containerapp revision label list \
  --name sample-app-labels \
  --resource-group <resource-group>

# → Bicep にラベル定義がないため、削除される可能性がある
```

### シナリオ C: 緊急ロールバック

目的: azd と Azure CLI を併用した緊急ロールバックの手順を体験

```bash
# 1. 問題のあるバージョンをデプロイ
# src/sample-app/app/main.py: APP_VERSION = "2.0.0-broken"
azd deploy --service sample-app-multiple

# 2. 問題発生！即座にロールバック
# まず、古いリビジョンを確認
az containerapp revision list \
  --name sample-app-multiple \
  --resource-group <resource-group> \
  --output table

# 3. 古いリビジョンがアクティブか確認し、必要なら再アクティブ化
az containerapp revision activate \
  --name sample-app-multiple \
  --resource-group <resource-group> \
  --revision sample-app-multiple--<old-revision>

# 4. トラフィックを古いリビジョンに切り替え
az containerapp ingress traffic set \
  --name sample-app-multiple \
  --resource-group <resource-group> \
  --revision-weight sample-app-multiple--<old-revision>=100

# 5. 監視スクリプトで確認
./scripts/monitor-app.sh --url $SERVICE_SAMPLE_APP_MULTIPLE_URI --interval 1
# → 古いバージョンに戻っている
```

## 乖離の検出方法

### Bicep what-if

```bash
# Bicep の what-if で変更を確認
az deployment group what-if \
  --resource-group <resource-group> \
  --template-file infra/main.bicep \
  --parameters @infra/main.parameters.json
```

### Azure CLI での状態確認

```bash
# 現在のトラフィック設定を確認
az containerapp ingress traffic show \
  --name <app-name> \
  --resource-group <resource-group>

# 現在のラベル設定を確認
az containerapp revision label list \
  --name <app-name> \
  --resource-group <resource-group>
```

## 次のステップ

- [ベストプラクティス](best-practices.md)
- [ツール比較概要に戻る](README.md)
