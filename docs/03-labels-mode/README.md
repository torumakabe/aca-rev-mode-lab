# Deployment Labels モード

## 概要

Deployment Labels（デプロイメントラベル）は、Azure Container Apps の **3 つ目のリビジョンモード**です。Single、Multiple とは独立したモードであり、ラベルを中心としたリビジョン管理とトラフィックルーティングを提供します。

> 📝 **表記について**: 本ドキュメントでは、正式名称「Deployment Labels」を以降「Labels モード」と表記します。コマンドやリソース定義では `labels`（`activeRevisionsMode: Labels`）が使用されます。

> ⚠️ **注意**: Deployment Labels は現在プレビュー機能です。本番環境での使用には注意が必要です。

## 3 つのリビジョンモード比較

| モード | 説明 | 主な用途 |
|--------|------|---------|
| **Single** | 1 つのアクティブリビジョンのみ | シンプルなデプロイ |
| **Multiple** | 複数リビジョンとトラフィック分割 | カナリアリリース、A/B テスト |
| **Labels** | ラベルベースのルーティングと管理 | 環境管理、Blue-Green、ステージングリリース |

## なぜ Labels モードが生まれたか

Labels モードは Multiple モードと同様に複数リビジョンを扱えますが、**運用の手間を大幅に削減**できます。

### Multiple モードの課題

Multiple モードでは、以下の作業を**手動で**行う必要があります：

1. 新しいリビジョンをデプロイ（トラフィック 0% で作成される）
2. `az containerapp ingress traffic set` でトラフィック分割を設定
3. 問題があれば、再度トラフィック設定でロールバック
4. 不要になったリビジョンを手動で非アクティブ化

リビジョン名（例: `ca-app--abc123`）を正確に指定する必要があり、ミスが起きやすいです。

### Labels モードのメリット

Labels モードでは、**ラベル名だけで操作**できます：

| 操作 | Multiple モード | Labels モード |
|------|----------------|--------------|
| 新リビジョンのデプロイ | デプロイ後にトラフィック設定が必要 | `--target-label staging` で自動割り当て |
| テスト環境へのアクセス | リビジョン名を調べて URL を構築 | `https://staging---app...` で即アクセス |
| 本番昇格 | リビジョン名を指定してトラフィック設定 | `label swap --source staging --target prod` |
| ロールバック | 過去のリビジョン名を調べて設定 | ラベル履歴から選択 |
| 不要リビジョンの整理 | 手動で非アクティブ化 | ラベル未参照で自動停止 |

### どちらを選ぶべきか

| ユースケース | 推奨モード |
|-------------|-----------|
| シンプルなカナリアリリース（10%→50%→100%） | Multiple |
| Blue-Green デプロイ | **Labels**（ラベルスワップで瞬時に切り替え） |
| 複数環境（dev/staging/prod）の管理 | **Labels**（ラベル専用 URL で環境分離） |
| 厳密なトラフィック割合の制御 | Multiple（任意の割合を設定可能） |
| 運用の自動化・省力化 | **Labels**（リビジョン名を意識しない運用） |

## Labels モードの特徴

| 特徴 | 説明 |
|------|------|
| **ラベルベースのルーティング** | ラベル（dev, staging, prod など）経由でリビジョンにアクセス |
| **自動リビジョン割り当て** | 新しいリビジョンが自動的にラベルに割り当て |
| **ラベル専用 URL** | 各ラベルに専用 URL が生成される |
| **ラベル履歴** | 各ラベルの履歴を追跡可能 |
| **自動非アクティブ化** | ラベルから参照されなくなったリビジョンは自動停止 |

## Labels モード特有の機能

### targetLabel パラメータ

Labels モードでは、新しいリビジョン作成時に `--target-label` パラメータが**必須**です：

```bash
az containerapp create \
  --name my-app \
  --resource-group my-rg \
  --revisions-mode labels \
  --target-label prod
```

### ラベル履歴

各ラベルの過去のリビジョン履歴を確認できます：

```bash
az containerapp label-history show \
  --name my-app \
  --resource-group my-rg \
  --label prod
```

## ユースケース

- **Blue-Green デプロイ**: `blue` と `green` ラベルでリビジョンを管理、ラベル入れ替えで切り替え
- **ステージングリリース**: `staging` ラベルでテスト後、`prod` ラベルに昇格
- **A/B テスト**: 異なるラベルにトラフィック重み付け
- **環境分離**: dev, staging, prod を同一 Container App で管理

## URL 形式

ラベルを割り当てると、以下の形式の URL が生成されます：

```
https://<app-name>---<label>.<env>.<region>.azurecontainerapps.io
```

例：
- `https://ca-labels-xxx---staging.ashyforest-xxx.japaneast.azurecontainerapps.io`
- `https://ca-labels-xxx---prod.ashyforest-xxx.japaneast.azurecontainerapps.io`

## 動作の流れ

```
[azd deploy --target-label staging]
            ↓
[新しいリビジョン作成]
            ↓
[staging ラベルに自動割り当て]
            ↓
[staging URL でアクセス可能に]


[ラベル: staging] ───→ [v2 リビジョン]
  https://staging---app...

[ラベル: prod] ──────→ [v1 リビジョン]
  https://prod---app...

[トラフィック分割]
  staging: 20%, prod: 80%
```

## ハンズオン

### 準備

Labels モードの Container App を確認：

```bash
# azd の環境変数を現在のシェルに読み込み
source <(azd env get-values)

# アプリの設定を確認
az containerapp show \
  --name $SERVICE_SAMPLE_APP_LABELS_NAME \
  --resource-group $AZURE_RESOURCE_GROUP_NAME \
  --query "properties.configuration.activeRevisionsMode"
```

出力: `"Labels"`

### シナリオ 1: 新しいリビジョンをラベルに割り当て

1. アプリケーションのバージョンを更新：

```python
# src/sample-app/app/main.py の APP_VERSION を変更
APP_VERSION = "3.0.0"
```

2. `azd publish` で新しいイメージをビルド・プッシュ：

```bash
# sample-app-labels サービスのイメージをビルドしてレジストリにプッシュ
azd publish sample-app-labels
```

> 📝 **azd publish について**: `azd publish` は `azd deploy` と異なり、コンテナイメージのビルドとレジストリへのプッシュのみを行います。Container App の更新は行いません。これにより、イメージを準備してから手動で Container App を更新する柔軟なワークフローが可能になります。

3. プッシュされたイメージを確認し、staging ラベルで新しいリビジョンを作成：

```bash
# azd の環境変数を現在のシェルに読み込み
source <(azd env get-values)

# リポジトリ名を環境変数から抽出（例: aca-rev-mode-lab/sample-app-labels-dev）
# SERVICE_SAMPLE_APP_LABELS_IMAGE_NAME から レジストリ部分とタグを除去
REPO_NAME=$(echo $SERVICE_SAMPLE_APP_LABELS_IMAGE_NAME | sed 's|^[^/]*/||' | sed 's|:[^:]*$||')

# プッシュされたイメージタグを確認
az acr repository show-tags \
  --name ${AZURE_CONTAINER_REGISTRY_NAME} \
  --repository ${REPO_NAME} \
  --orderby time_desc \
  --top 3 \
  --output table
```

出力例：
```
Result
---------------------
azd-deploy-1764925393
azd-deploy-1764919413
azd-deploy-1764913295
```

> 📝 **azd のタグ形式**: `azd publish` は `azd-deploy-<Unix タイムスタンプ>` 形式でタグを生成します。数字が大きいほど新しいイメージです。一番上のタグが最新です。

4. 監視スクリプトを起動して prod ラベルへの影響を確認：

```bash
# 別ターミナルで監視スクリプトを起動
source <(azd env get-values)
./scripts/monitor-app.sh --url $SERVICE_SAMPLE_APP_LABELS_URI --interval 1
```

> 📝 **確認ポイント**: この監視は prod ラベル（本番トラフィック）を対象としています。次のステップで staging ラベルに新しいリビジョンをデプロイしますが、prod ラベルのレスポンスには影響がないことを確認できます。

5. 最新のイメージタグで staging ラベルに新しいリビジョンを作成：

```bash
# 最新タグを変数に設定（上記出力の一番上のタグ）
IMAGE_TAG="azd-deploy-1764925393"  # 実際の出力に合わせて変更

az containerapp update \
  --name $SERVICE_SAMPLE_APP_LABELS_NAME \
  --resource-group $AZURE_RESOURCE_GROUP_NAME \
  --image ${AZURE_CONTAINER_REGISTRY_ENDPOINT}/${REPO_NAME}:${IMAGE_TAG} \
  --target-label staging
```

6. staging ラベルの URL で新しいリビジョンを確認：

```bash
# staging ラベルの URL を構築（<app-name>---<label>.<env>.<region>... の形式）
# SERVICE_SAMPLE_APP_LABELS_URI のアプリ名部分の後に "---staging" を挿入
STAGING_URL=$(echo $SERVICE_SAMPLE_APP_LABELS_URI | sed 's|://\([^.]*\)\.|://\1---staging.|')

# バージョンを確認（3.0.0 が返れば成功）
curl -s ${STAGING_URL} | jq .version
```

> 📝 **ラベル専用 URL**: Labels モードでは各ラベルに専用の URL が割り当てられます。`<app-name>---<label>.<env>.<region>.azurecontainerapps.io` の形式です。これにより、本番トラフィックに影響を与えずに新しいリビジョンをテストできます。

### シナリオ 2: ラベル履歴の確認

```bash
az containerapp label-history show \
  --name $SERVICE_SAMPLE_APP_LABELS_NAME \
  --resource-group $AZURE_RESOURCE_GROUP_NAME \
  --label staging \
  --output json
```

### シナリオ 3: ラベルのスワップ（Blue-Green）

```bash
# staging を prod に昇格
az containerapp revision label swap \
  --name $SERVICE_SAMPLE_APP_LABELS_NAME \
  --resource-group $AZURE_RESOURCE_GROUP_NAME \
  --source staging \
  --target prod
```

### シナリオ 4: トラフィック分割（ラベルベース）

```bash
az containerapp ingress traffic set \
  --name $SERVICE_SAMPLE_APP_LABELS_NAME \
  --resource-group $AZURE_RESOURCE_GROUP_NAME \
  --label-weight staging=20 prod=80
```

## 次のステップ

- [azd での操作](azd-operations.md)
- [Azure CLI での操作](cli-operations.md)
- [ツール比較へ進む](../04-tool-comparison/README.md)
