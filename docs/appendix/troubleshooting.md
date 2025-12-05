# トラブルシューティング

このラボで発生しやすい問題と解決方法をまとめています。

## 目次

1. [azd 関連の問題](#azd-関連の問題)
2. [Azure CLI 関連の問題](#azure-cli-関連の問題)
3. [Container Apps 関連の問題](#container-apps-関連の問題)
4. [認証・認可の問題](#認証認可の問題)
5. [ネットワーク関連の問題](#ネットワーク関連の問題)

---

## azd 関連の問題

### `azd up` が失敗する

#### 症状

```
ERROR: failed to provision
```

#### 原因と対処法

1. **Azure CLI にログインしていない**
   ```bash
   az login
   azd auth login
   ```

2. **サブスクリプションが選択されていない**
   ```bash
   az account show  # 現在のサブスクリプションを確認
   az account set --subscription <subscription-id>
   ```

3. **リージョンの指定が間違っている**
   ```bash
   azd env set AZURE_LOCATION japaneast
   ```

4. **リソースプロバイダーが登録されていない**
   ```bash
   az provider register --namespace Microsoft.App
   az provider register --namespace Microsoft.ContainerRegistry
   az provider register --namespace Microsoft.OperationalInsights
   ```

### `azd deploy` でイメージプッシュが失敗する

#### 症状

```
ERROR: failed to push image to registry
```

#### 対処法

1. **ACR へのログイン**
   ```bash
   ACR_NAME=$(az acr list --resource-group $AZURE_RESOURCE_GROUP --query "[0].name" -o tsv)
   az acr login --name $ACR_NAME
   ```

2. **Docker デーモンが起動しているか確認**
   ```bash
   docker info
   ```

3. **イメージのビルドを手動で確認**
   ```bash
   cd src/sample-app
   docker build -t test-build .
   ```

### 環境変数が反映されない

#### 症状

デプロイ時に古い設定が使われる

#### 対処法

```bash
# 環境変数の確認
azd env get-values

# 環境変数の再設定
azd env set AZURE_LOCATION japaneast

# キャッシュのクリア（必要に応じて）
azd env refresh
```

---

## Azure CLI 関連の問題

### リビジョン一覧が表示されない

#### 症状

```
az containerapp revision list
```

が空の結果を返す

#### 対処法

1. **アプリ名とリソースグループを確認**
   ```bash
   az containerapp list --resource-group $AZURE_RESOURCE_GROUP --output table
   ```

2. **正しい名前で再実行**
   ```bash
   az containerapp revision list \
     --name sample-app-single \
     --resource-group $AZURE_RESOURCE_GROUP \
     --output table
   ```

### トラフィック分割の設定が反映されない

#### 症状

`az containerapp ingress traffic set` を実行しても変化がない

#### 対処法

1. **リビジョンモードの確認**（Single モードでは分割不可）
   ```bash
   az containerapp show \
     --name sample-app-multiple \
     --resource-group $AZURE_RESOURCE_GROUP \
     --query "properties.configuration.activeRevisionsMode"
   ```

2. **リビジョンがアクティブか確認**
   ```bash
   az containerapp revision list \
     --name sample-app-multiple \
     --resource-group $AZURE_RESOURCE_GROUP \
     --query "[].{name:name, active:properties.active}"
   ```

3. **非アクティブなリビジョンをアクティブ化**
   ```bash
   az containerapp revision activate \
     --name sample-app-multiple \
     --resource-group $AZURE_RESOURCE_GROUP \
     --revision <revision-name>
   ```

### ラベル操作でエラーが発生する

#### 症状

```
ERROR: (BadRequest) Deployment labels feature is not enabled
```

#### 対処法

Labels モードは現在プレビュー機能です。Bicep で `activeRevisionsMode: 'labels'` を設定していることを確認してください。

```bash
az containerapp show \
  --name sample-app-labels \
  --resource-group $AZURE_RESOURCE_GROUP \
  --query "properties.configuration.activeRevisionsMode"
```

---

## Container Apps 関連の問題

### アプリケーションが起動しない

#### 症状

リビジョンのステータスが `Failed` または `Provisioning`

#### 対処法

1. **ログの確認**
   ```bash
   az containerapp logs show \
     --name <app-name> \
     --resource-group $AZURE_RESOURCE_GROUP \
     --tail 100
   ```

2. **よくある原因**
   - ヘルスプローブのパスが間違っている
   - ポート番号の不一致（Dockerfile: 8080、設定: 80 など）
   - 環境変数の不足

3. **リビジョン詳細の確認**
   ```bash
   az containerapp revision show \
     --name <app-name> \
     --resource-group $AZURE_RESOURCE_GROUP \
     --revision <revision-name>
   ```

### ヘルスプローブが失敗する

#### 症状

```
Liveness probe failed
```

#### 対処法

1. **ヘルスエンドポイントの確認**
   - アプリケーションで `/health` エンドポイントが実装されているか
   - ステータスコード 200 を返しているか

2. **ローカルでテスト**
   ```bash
   cd src/sample-app
   uvicorn app.main:app --host 0.0.0.0 --port 8080 &
   curl http://localhost:8080/health
   ```

3. **プローブ設定の確認**
   - 初期遅延（initialDelaySeconds）が短すぎないか
   - タイムアウト（timeoutSeconds）が適切か

### 古いリビジョンが残り続ける

#### 症状

不要なリビジョンがリストに表示される

#### 対処法

1. **手動で非アクティブ化**
   ```bash
   az containerapp revision deactivate \
     --name <app-name> \
     --resource-group $AZURE_RESOURCE_GROUP \
     --revision <old-revision-name>
   ```

2. **注意**: Single モードでは常に 1 つのアクティブリビジョンのみ保持されます

---

## 認証・認可の問題

### ACR からのイメージプルが失敗する

#### 症状

```
ERROR: (AcrPullError) Unable to pull image
```

#### 対処法

1. **Managed Identity の確認**
   ```bash
   az containerapp identity show \
     --name <app-name> \
     --resource-group $AZURE_RESOURCE_GROUP
   ```

2. **AcrPull ロール割り当ての確認**
   ```bash
   ACR_ID=$(az acr show --name $ACR_NAME --query id -o tsv)
   az role assignment list --scope $ACR_ID --output table
   ```

3. **ロールの再割り当て（必要に応じて）**
   ```bash
   IDENTITY_PRINCIPAL_ID=$(az containerapp identity show \
     --name <app-name> \
     --resource-group $AZURE_RESOURCE_GROUP \
     --query principalId -o tsv)
   
   az role assignment create \
     --role AcrPull \
     --assignee $IDENTITY_PRINCIPAL_ID \
     --scope $ACR_ID
   ```

### azd 認証エラー

#### 症状

```
ERROR: not logged in
```

#### 対処法

```bash
# Azure CLI でログイン
az login

# azd でログイン
azd auth login

# 状態確認
az account show
azd auth show
```

---

## ネットワーク関連の問題

### アプリケーションにアクセスできない

#### 症状

`curl` がタイムアウトまたは接続拒否

#### 対処法

1. **Ingress 設定の確認**
   ```bash
   az containerapp show \
     --name <app-name> \
     --resource-group $AZURE_RESOURCE_GROUP \
     --query "properties.configuration.ingress"
   ```

2. **FQDN の確認**
   ```bash
   az containerapp show \
     --name <app-name> \
     --resource-group $AZURE_RESOURCE_GROUP \
     --query "properties.configuration.ingress.fqdn" -o tsv
   ```

3. **外部アクセスが有効か確認**
   `external: true` になっているか

### 監視スクリプトで接続エラー

#### 症状

```bash
./scripts/monitor-app.sh --url https://...
# curl: (7) Failed to connect
```

#### 対処法

1. **URL の確認**
   ```bash
   echo $URL
   curl -v $URL
   ```

2. **DNS 解決の確認**
   ```bash
   nslookup <fqdn>
   ```

3. **しばらく待つ**（デプロイ直後は DNS 伝播に時間がかかる場合あり）

---

## クリーンアップの問題

### リソースが削除できない

#### 症状

```
azd down
```

がタイムアウトまたは失敗

#### 対処法

1. **個別に削除**
   ```bash
   # Container Apps を先に削除
   az containerapp delete --name sample-app-single --resource-group $AZURE_RESOURCE_GROUP --yes
   az containerapp delete --name sample-app-multiple --resource-group $AZURE_RESOURCE_GROUP --yes
   az containerapp delete --name sample-app-labels --resource-group $AZURE_RESOURCE_GROUP --yes
   
   # その後、リソースグループごと削除
   az group delete --name $AZURE_RESOURCE_GROUP --yes
   ```

2. **強制削除（purge オプション）**
   ```bash
   azd down --purge --force
   ```

---

## 問題が解決しない場合

1. **ログの収集**
   ```bash
   # azd の詳細ログ
   azd up --debug 2>&1 | tee azd-debug.log
   
   # Container Apps のログ
   az containerapp logs show \
     --name <app-name> \
     --resource-group $AZURE_RESOURCE_GROUP \
     --tail 500 > containerapp-logs.txt
   ```

2. **公式ドキュメントの参照**
   - [Azure Container Apps のトラブルシューティング](https://learn.microsoft.com/ja-jp/azure/container-apps/troubleshooting)
   - [azd のトラブルシューティング](https://learn.microsoft.com/ja-jp/azure/developer/azure-developer-cli/troubleshoot)

3. **GitHub Issues の確認**
   - [Azure Container Apps Issues](https://github.com/microsoft/azure-container-apps/issues)
   - [azd Issues](https://github.com/Azure/azure-dev/issues)
