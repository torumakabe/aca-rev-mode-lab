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
| 新リビジョンのデプロイ | デプロイ後にトラフィック設定が必要 | `--target-label green` で自動割り当て |
| テスト環境へのアクセス | リビジョン名を調べて URL を構築 | `https://green---app...` で即アクセス |
| 本番切り替え | リビジョン名を指定してトラフィック設定 | `--label-weight green=100` で切り替え |
| ロールバック | 過去のリビジョン名を調べて設定 | `--label-weight blue=100` で切り戻し |
| 不要リビジョンの整理 | 手動で非アクティブ化 | ラベル未参照で自動停止 |

### どちらを選ぶべきか

| ユースケース | 推奨モード |
|-------------|------------|
| シンプルなカナリアリリース（10%→50%→100%） | Multiple |
| Blue-Green デプロイ | **Labels**（トラフィック切り替えで瞬時に切り替え） |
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
  --target-label blue
```

### ラベル履歴

各ラベルの過去のリビジョン履歴を確認できます：

```bash
az containerapp label-history show \
  --name my-app \
  --resource-group my-rg \
  --label blue
```

## ユースケース

- **Blue-Green デプロイ**: `blue` と `green` ラベルでリビジョンを管理、トラフィック切り替えで本番を入れ替え
- **環境分離**: dev, staging, prod を同一 Container App で管理、ラベル専用 URL でアクセス
- **A/B テスト**: 異なるラベルにトラフィック重み付け

## URL 形式

ラベルを割り当てると、以下の形式の URL が生成されます：

```
https://<app-name>---<label>.<env>.<region>.azurecontainerapps.io
```

例：
- `https://ca-labels-xxx---blue.ashyforest-xxx.japaneast.azurecontainerapps.io`
- `https://ca-labels-xxx---green.ashyforest-xxx.japaneast.azurecontainerapps.io`

## 動作の流れ

```
[初期状態]
[ラベル: blue] ───→ [v1 リビジョン] ← 100% トラフィック
[ラベル: green] ─→ (未割り当て)

[新バージョンを green にデプロイ]
azd publish → az containerapp update --target-label green
            ↓
[ラベル: blue] ───→ [v1 リビジョン] ← 100% トラフィック
[ラベル: green] ─→ [v2 リビジョン] ← 0% （green URL でテスト可能）

[トラフィック切り替え]
az containerapp ingress traffic set --label-weight green=100
            ↓
[ラベル: blue] ───→ [v1 リビジョン] ← 0% （待機）
[ラベル: green] ─→ [v2 リビジョン] ← 100% トラフィック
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

### シナリオ 1: Green 環境への新バージョンデプロイ

Blue-Green デプロイメントでは、現在の本番（Blue）に影響を与えずに新バージョン（Green）をデプロイします。

1. 現在のラベル割り当てとトラフィック状態を確認：

```bash
# azd の環境変数を現在のシェルに読み込み
source <(azd env get-values)

az containerapp ingress show \
  --name $SERVICE_SAMPLE_APP_LABELS_NAME \
  --resource-group $AZURE_RESOURCE_GROUP_NAME \
  --query "traffic" \
  --output table
```

2. アプリケーションのバージョンを更新：

```python
# src/sample-app/app/main.py の APP_VERSION を変更
APP_VERSION = "3.0.0"
```

3. `azd publish` で新しいイメージをビルド・プッシュ：

```bash
# sample-app-labels サービスのイメージをビルドしてレジストリにプッシュ
azd publish sample-app-labels
```

> 📝 `azd publish` の詳細は [Multiple モード](../02-multiple-mode/README.md) を参照してください。

4. プッシュされたイメージタグを確認：

```bash
# リポジトリ名を環境変数から抽出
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
```

5. 監視スクリプトを起動して本番（blue ラベル）への影響を確認：

```bash
# 別ターミナルで監視スクリプトを起動
source <(azd env get-values)
./scripts/monitor-app.sh --url $SERVICE_SAMPLE_APP_LABELS_URI --interval 1
```

> 📝 **確認ポイント**: blue ラベル（現在の本番）を監視します。green ラベルへのデプロイ中も影響がないことを確認できます。

6. 最新のイメージタグで green ラベルに新しいリビジョンを作成：

```bash
# 最新タグを変数に設定（上記出力の一番上のタグ）
IMAGE_TAG="azd-deploy-1764925393"  # 実際の出力に合わせて変更

az containerapp update \
  --name $SERVICE_SAMPLE_APP_LABELS_NAME \
  --resource-group $AZURE_RESOURCE_GROUP_NAME \
  --image ${AZURE_CONTAINER_REGISTRY_ENDPOINT}/${REPO_NAME}:${IMAGE_TAG} \
  --target-label green
```

7. green ラベルの URL で新しいリビジョンをテスト：

```bash
# green ラベルの URL を構築
GREEN_URL=$(echo $SERVICE_SAMPLE_APP_LABELS_URI | sed 's|://\([^.]*\)\.|://\1---green.|')

# バージョンを確認（3.0.0 が返れば成功）
curl -s ${GREEN_URL} | jq .version
```

> 📝 本番トラフィックに影響を与えずに、green URL でテストできます。

### シナリオ 2: ラベル履歴の確認

ラベルにどのリビジョンが割り当てられてきたかの履歴を確認できます。

```bash
az containerapp label-history show \
  --name $SERVICE_SAMPLE_APP_LABELS_NAME \
  --resource-group $AZURE_RESOURCE_GROUP_NAME \
  --label green \
  --output json
```

### シナリオ 3: 本番トラフィックの切り替え（Blue → Green）

テストが完了したら、トラフィックを green ラベルに切り替えます。

```bash
# トラフィックを green ラベルに 100% 切り替え
az containerapp ingress traffic set \
  --name $SERVICE_SAMPLE_APP_LABELS_NAME \
  --resource-group $AZURE_RESOURCE_GROUP_NAME \
  --label-weight green=100

# 結果を確認（監視スクリプトでバージョンが 3.0.0 に変わることを確認）
```

> 📝 **ポイント**: Blue-Green デプロイでは、`label swap` は不要です。トラフィックを切り替えるだけで本番環境を入れ替えられます。

### シナリオ 4: ロールバック

問題が発生した場合、元の blue ラベルにトラフィックを戻します。

```bash
# 元の blue ラベル（旧バージョン）にロールバック
az containerapp ingress traffic set \
  --name $SERVICE_SAMPLE_APP_LABELS_NAME \
  --resource-group $AZURE_RESOURCE_GROUP_NAME \
  --label-weight blue=100
```

> 📝 Blue-Green パターンでは、旧バージョンのリビジョンがラベルに割り当てられたまま残っているため、ラベル名だけでロールバックできます。ただし、Scale to zero（minReplicas: 0）の場合はコールドスタートが発生します。

## 次のステップ

- [ツール比較へ進む](../04-tool-comparison/README.md)
