# Multiple リビジョンモード

## 概要

Multiple モードは、複数のリビジョンを同時にアクティブに保ち、トラフィックを分割できるリビジョンモードです。カナリアリリースや A/B テストに最適です。

## 特徴

| 特徴 | 説明 |
|------|------|
| **複数リビジョンの同時実行** | 複数のリビジョンを同時にアクティブ状態に維持 |
| **トラフィック分割** | リビジョン間でトラフィックを任意の割合で分配 |
| **段階的なロールアウト** | 新しいバージョンを徐々に展開可能 |
| **即時ロールバック** | トラフィック分割を変更するだけで即座にロールバック |

## ユースケース

- **カナリアリリース**: 新しいバージョンを一部のトラフィックで検証
- **A/B テスト**: 異なるバージョンの比較テスト
- **ブルーグリーンデプロイ**: 新旧バージョンの切り替え
- **段階的なロールアウト**: リスクを最小化した展開

## 動作の流れ

```
[v1 リビジョン] ← 100% トラフィック
       ↓
    新しいイメージをデプロイ
       ↓
[v1 リビジョン] ← 100% トラフィック
[v2 リビジョン] ← 0% トラフィック（準備完了）
       ↓
    トラフィック分割を設定
       ↓
[v1 リビジョン] ← 80% トラフィック
[v2 リビジョン] ← 20% トラフィック
       ↓
    問題なければ徐々に移行
       ↓
[v1 リビジョン] ← 0% トラフィック
[v2 リビジョン] ← 100% トラフィック
```

## ハンズオン

### 準備

Multiple モードの Container App が既にデプロイされていることを確認します：

```bash
# azd の環境変数を現在のシェルに読み込み
source <(azd env get-values)

# アプリの状態を確認
curl -s $SERVICE_SAMPLE_APP_MULTIPLE_URI
```

期待されるレスポンス：

```json
{
  "app_name": "sample-app",
  "version": "1.0.0",
  "revision_mode": "Multiple",
  "hostname": "sample-app-multiple--xxx-yyy",
  "timestamp": "2025-12-03T10:30:00Z"
}
```

### シナリオ 1: 新しいバージョンのデプロイとトラフィック分割

1. 監視スクリプトを開始（別ターミナルで）：

```bash
source <(azd env get-values)
./scripts/monitor-app.sh --url $SERVICE_SAMPLE_APP_MULTIPLE_URI --interval 1
```

2. アプリケーションのバージョンを更新：

```python
# src/sample-app/app/main.py の APP_VERSION を変更
APP_VERSION = "2.0.0"
```

3. `azd publish` で新しいイメージをビルド・プッシュ：

```bash
# sample-app-multiple サービスのイメージをビルドしてレジストリにプッシュ
azd publish sample-app-multiple
```

> 📝 **azd publish について**: `azd publish` は `azd deploy` と異なり、コンテナイメージのビルドとレジストリへのプッシュのみを行います。Container App の更新は行いません。Multiple モードでは、既存のトラフィック設定を維持しながら新しいリビジョンを追加するため、この方法を使用します。

> ⚠️ **なぜ azd deploy を使わないのか**: `azd deploy` は Bicep テンプレートによる宣言的デプロイを行います。新しいリビジョンが作成されると同時に、Bicep で定義されたトラフィック設定（通常 100%）が適用されるため、既存のトラフィック分割が失われます。これは Multiple モードの「段階的なトラフィック移行」という価値を損なうため、`azd publish` + `az containerapp update` の組み合わせを使用します。

4. プッシュされたイメージを確認：

```bash
# azd の環境変数を現在のシェルに読み込み
source <(azd env get-values)

# リポジトリ名を環境変数から抽出
REPO_NAME=$(echo $SERVICE_SAMPLE_APP_MULTIPLE_IMAGE_NAME | sed 's|^[^/]*/||' | sed 's|:[^:]*$||')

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

5. 最新のイメージタグで新しいリビジョンを作成：

```bash
# 最新タグを変数に設定（上記出力の一番上のタグ）
IMAGE_TAG="azd-deploy-1764925393"  # 実際の出力に合わせて変更

az containerapp update \
  --name $SERVICE_SAMPLE_APP_MULTIPLE_NAME \
  --resource-group $AZURE_RESOURCE_GROUP_NAME \
  --image ${AZURE_CONTAINER_REGISTRY_ENDPOINT}/${REPO_NAME}:${IMAGE_TAG}
```

6. リビジョン一覧を確認：

```bash
az containerapp revision list \
  --name $SERVICE_SAMPLE_APP_MULTIPLE_NAME \
  --resource-group $AZURE_RESOURCE_GROUP_NAME \
  --output table
```

> **ポイント**: Multiple モードでは、`az containerapp update` で新しいリビジョンを作成しても、既存のトラフィック設定が維持されます。新しいリビジョンは 0% のトラフィックで開始されるため、安全にテストできます。

7. トラフィック分割を設定（80:20）：

```bash
az containerapp ingress traffic set \
  --name $SERVICE_SAMPLE_APP_MULTIPLE_NAME \
  --resource-group $AZURE_RESOURCE_GROUP_NAME \
  --revision-weight <old-revision>=80 <new-revision>=20
```

8. 監視スクリプトの出力を観察：
   - 新しいリビジョン作成中も応答が途切れないこと
   - トラフィック分割設定後、2つの異なるリビジョンからの応答が混在すること

9. 監視スクリプトを `Ctrl+C` で停止し、サマリーを確認：
   - ホスト名ごとのリクエスト数と割合が表示される
   - 設定した割合（80:20）に近い分布になっていることを確認

> **注記**: サマリーに表示される割合は**スクリプト開始からの累積**です。トラフィック分割を設定する前のリクエスト（すべて v1）も含まれるため、設定直後に停止すると 80:20 にはなりません。分割設定後に十分なリクエストが蓄積されると、設定した割合に近づきます。

### シナリオ 2: 完全移行

1. 監視スクリプトを開始（別ターミナルで）：

```bash
source <(azd env get-values)
./scripts/monitor-app.sh --url $SERVICE_SAMPLE_APP_MULTIPLE_URI --interval 1
```

2. 新しいリビジョンに 100% のトラフィックを割り当て：

```bash
az containerapp ingress traffic set \
  --name $SERVICE_SAMPLE_APP_MULTIPLE_NAME \
  --resource-group $AZURE_RESOURCE_GROUP_NAME \
  --revision-weight <new-revision>=100
```

3. 監視スクリプトの出力を観察：
   - トラフィック切り替え中も応答が途切れないこと
   - すべての応答が新しいリビジョンからになること

### シナリオ 3: ロールバック

問題が発生した場合、即座に古いリビジョンにロールバック：

1. 監視スクリプトを開始（別ターミナルで、まだ実行中でなければ）：

```bash
source <(azd env get-values)
./scripts/monitor-app.sh --url $SERVICE_SAMPLE_APP_MULTIPLE_URI --interval 1
```

2. 古いリビジョンに 100% のトラフィックを戻す：

```bash
az containerapp ingress traffic set \
  --name $SERVICE_SAMPLE_APP_MULTIPLE_NAME \
  --resource-group $AZURE_RESOURCE_GROUP_NAME \
  --revision-weight <old-revision>=100
```

3. 監視スクリプトの出力を観察：
   - ロールバック中も応答が途切れないこと
   - すべての応答が古いリビジョンからになること

## 次のステップ

- [トラフィック分割の詳細](traffic-split.md)
- [Labels モードへ進む](../03-labels-mode/README.md)
