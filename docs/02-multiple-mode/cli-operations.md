# Multiple モード: Azure CLI での操作

Azure CLI を使用した Multiple モードの Container App 操作ガイドです。

## リビジョン管理

### リビジョン一覧の確認

```bash
az containerapp revision list \
  --name sample-app-multiple \
  --resource-group <resource-group> \
  --output table
```

出力例：

```
Name                              Active    TrafficWeight    Created
--------------------------------  --------  ---------------  ----------------------
sample-app-multiple--abc123       True      80               2025-12-03T10:30:00Z
sample-app-multiple--xyz789       True      20               2025-12-03T11:00:00Z
```

### 新しいリビジョンの作成

```bash
az containerapp update \
  --name sample-app-multiple \
  --resource-group <resource-group> \
  --image <acr-name>.azurecr.io/sample-app:v2
```

### リビジョンの非アクティブ化

```bash
az containerapp revision deactivate \
  --name sample-app-multiple \
  --resource-group <resource-group> \
  --revision sample-app-multiple--abc123
```

### リビジョンの再アクティブ化

```bash
az containerapp revision activate \
  --name sample-app-multiple \
  --resource-group <resource-group> \
  --revision sample-app-multiple--abc123
```

## トラフィック分割

### 現在のトラフィック設定を確認

```bash
az containerapp ingress traffic show \
  --name sample-app-multiple \
  --resource-group <resource-group>
```

### トラフィック分割の設定

```bash
# 80:20 の分割
az containerapp ingress traffic set \
  --name sample-app-multiple \
  --resource-group <resource-group> \
  --revision-weight sample-app-multiple--abc123=80 sample-app-multiple--xyz789=20
```

### 最新リビジョンへの設定

```bash
# latestRevision を使用
az containerapp ingress traffic set \
  --name sample-app-multiple \
  --resource-group <resource-group> \
  --revision-weight latest=100
```

## ハンズオン: カナリアリリース

### 1. 現在の状態を確認

```bash
az containerapp revision list \
  --name sample-app-multiple \
  --resource-group <resource-group> \
  --output table
```

### 2. 新しいリビジョンを作成（トラフィックなし）

```bash
# 環境変数を追加して新しいリビジョンを作成
az containerapp update \
  --name sample-app-multiple \
  --resource-group <resource-group> \
  --set-env-vars "CANARY=true"
```

### 3. カナリアリリース（10% トラフィック）

```bash
az containerapp ingress traffic set \
  --name sample-app-multiple \
  --resource-group <resource-group> \
  --revision-weight <old-revision>=90 <new-revision>=10
```

### 4. 監視スクリプトで確認

```bash
./scripts/monitor-app.sh --url $SERVICE_SAMPLE_APP_MULTIPLE_URI --interval 1
```

約 10% のリクエストが新しいリビジョンに向かうことを確認します。

### 5. 段階的に移行

```bash
# 30% に増加
az containerapp ingress traffic set \
  --name sample-app-multiple \
  --resource-group <resource-group> \
  --revision-weight <old-revision>=70 <new-revision>=30

# 50% に増加
az containerapp ingress traffic set \
  --name sample-app-multiple \
  --resource-group <resource-group> \
  --revision-weight <old-revision>=50 <new-revision>=50

# 100% に移行
az containerapp ingress traffic set \
  --name sample-app-multiple \
  --resource-group <resource-group> \
  --revision-weight <new-revision>=100
```

### 6. 古いリビジョンを非アクティブ化

```bash
az containerapp revision deactivate \
  --name sample-app-multiple \
  --resource-group <resource-group> \
  --revision <old-revision>
```

## 緊急ロールバック

問題が発生した場合、即座にロールバック：

```bash
# 古いリビジョンがアクティブであることを確認
az containerapp revision list \
  --name sample-app-multiple \
  --resource-group <resource-group> \
  --output table

# 古いリビジョンがアクティブでなければ再アクティブ化
az containerapp revision activate \
  --name sample-app-multiple \
  --resource-group <resource-group> \
  --revision <old-revision>

# トラフィックを古いリビジョンに切り替え
az containerapp ingress traffic set \
  --name sample-app-multiple \
  --resource-group <resource-group> \
  --revision-weight <old-revision>=100
```

## 次のステップ

- [トラフィック分割の詳細](traffic-split.md)
- [Multiple モード概要に戻る](README.md)
