# コマンドリファレンス

このラボで使用する azd と Azure CLI のコマンドをまとめています。

## Azure Developer CLI (azd) コマンド

### 基本操作

| コマンド | 説明 | 使用例 |
|---------|------|--------|
| `azd init` | プロジェクトの初期化 | `azd init` |
| `azd up` | provision + deploy をまとめて実行 | `azd up` |
| `azd down` | リソースの削除 | `azd down --purge` |
| `azd env list` | 環境一覧の表示 | `azd env list` |
| `azd env new` | 新規環境の作成 | `azd env new dev` |
| `azd env select` | 環境の切り替え | `azd env select prod` |

### プロビジョニング

| コマンド | 説明 | 使用例 |
|---------|------|--------|
| `azd provision` | インフラのデプロイ | `azd provision` |
| `azd provision --preview` | 変更のプレビュー | `azd provision --preview` |

### デプロイ

| コマンド | 説明 | 使用例 |
|---------|------|--------|
| `azd deploy` | 全サービスのデプロイ | `azd deploy` |
| `azd deploy <service>` | 特定サービスのデプロイ | `azd deploy sample-app-single` |

### その他

| コマンド | 説明 | 使用例 |
|---------|------|--------|
| `azd env get-values` | 環境変数の取得 | `azd env get-values` |
| `azd show` | プロジェクト情報の表示 | `azd show` |

## Azure CLI (az) コマンド

### Container Apps 管理

#### リビジョン一覧

```bash
az containerapp revision list \
  --name <app-name> \
  --resource-group <rg-name> \
  --output table
```

#### リビジョン詳細

```bash
az containerapp revision show \
  --name <app-name> \
  --resource-group <rg-name> \
  --revision <revision-name>
```

#### リビジョンのアクティブ化/非アクティブ化

```bash
# アクティブ化
az containerapp revision activate \
  --name <app-name> \
  --resource-group <rg-name> \
  --revision <revision-name>

# 非アクティブ化
az containerapp revision deactivate \
  --name <app-name> \
  --resource-group <rg-name> \
  --revision <revision-name>
```

### トラフィック分割（Multiple モード）

#### トラフィック重み設定

```bash
az containerapp ingress traffic set \
  --name <app-name> \
  --resource-group <rg-name> \
  --revision-weight <revision1>=<weight1> <revision2>=<weight2>
```

#### 例: 80:20 分割

```bash
az containerapp ingress traffic set \
  --name $SERVICE_SAMPLE_APP_MULTIPLE_NAME \
  --resource-group $AZURE_RESOURCE_GROUP_NAME \
  --revision-weight <revision1>=80 <revision2>=20
```

#### 最新リビジョンへ 100% ルーティング

```bash
az containerapp ingress traffic set \
  --name <app-name> \
  --resource-group <rg-name> \
  --revision-weight latest=100
```

### Deployment Labels（Labels モード）

#### ラベルの追加

```bash
az containerapp revision label add \
  --name <app-name> \
  --resource-group <rg-name> \
  --label <label-name> \
  --revision <revision-name>
```

#### ラベルの入れ替え（スワップ）

```bash
az containerapp revision label swap \
  --name <app-name> \
  --resource-group <rg-name> \
  --source <source-label> \
  --target <target-label>
```

#### ラベルの削除

```bash
az containerapp revision label remove \
  --name <app-name> \
  --resource-group <rg-name> \
  --label <label-name>
```

### ログの確認

#### ストリーミングログ

```bash
az containerapp logs show \
  --name <app-name> \
  --resource-group <rg-name> \
  --follow
```

#### 特定リビジョンのログ

```bash
az containerapp logs show \
  --name <app-name> \
  --resource-group <rg-name> \
  --revision <revision-name> \
  --tail 100
```

### Container Apps Environment

#### 環境一覧

```bash
az containerapp env list \
  --resource-group <rg-name> \
  --output table
```

#### 環境詳細

```bash
az containerapp env show \
  --name <env-name> \
  --resource-group <rg-name>
```

## 環境変数の活用

### azd 環境変数の取得

```bash
# すべての環境変数を取得
azd env get-values

# 特定の値を取得（例: リソースグループ名）
azd env get-values | grep AZURE_RESOURCE_GROUP

# シェル変数として読み込み
eval $(azd env get-values)
echo $AZURE_RESOURCE_GROUP
```

### よく使う環境変数

| 変数名 | 説明 |
|--------|------|
| `AZURE_RESOURCE_GROUP` | リソースグループ名 |
| `AZURE_LOCATION` | リージョン |
| `AZURE_ENV_NAME` | 環境名 |
| `AZURE_CONTAINER_APPS_ENVIRONMENT_ID` | Container Apps Environment の ID |

## ワンライナー集

### 全リビジョンの状態確認

```bash
for app in sample-app-single sample-app-multiple sample-app-labels; do
  echo "=== $app ==="
  az containerapp revision list \
    --name $app \
    --resource-group $AZURE_RESOURCE_GROUP_NAME \
    --query "[].{name:name, active:properties.active, trafficWeight:properties.trafficWeight}" \
    --output table
done
```

### アプリケーション URL の取得

```bash
az containerapp show \
  --name <app-name> \
  --resource-group <rg-name> \
  --query "properties.configuration.ingress.fqdn" \
  --output tsv
```

### 全アプリの URL 一覧

```bash
for app in sample-app-single sample-app-multiple sample-app-labels; do
  fqdn=$(az containerapp show \
    --name $app \
    --resource-group $AZURE_RESOURCE_GROUP_NAME \
    --query "properties.configuration.ingress.fqdn" \
    --output tsv)
  echo "$app: https://$fqdn"
done
```

## 関連ドキュメント

- [Azure Developer CLI ドキュメント](https://learn.microsoft.com/ja-jp/azure/developer/azure-developer-cli/)
- [Azure Container Apps CLI リファレンス](https://learn.microsoft.com/ja-jp/cli/azure/containerapp)
- [Container Apps リビジョン管理](https://learn.microsoft.com/ja-jp/azure/container-apps/revisions)
