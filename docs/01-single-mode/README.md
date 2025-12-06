# Single リビジョンモード

## 概要

Single モードは Azure Container Apps のデフォルトのリビジョンモードです。このモードでは、新しいリビジョンがデプロイされると、自動的にすべてのトラフィックが新しいリビジョンに切り替わります。

## 特徴

| 特徴 | 説明 |
|------|------|
| **自動切り替え** | 新しいリビジョンが準備完了すると、自動的にトラフィックが切り替わる |
| **並行稼働** | 新しいリビジョンの準備中も古いリビジョンがトラフィックを処理 |
| **シンプルな運用** | トラフィック分割の設定が不要 |
| **自動非アクティブ化** | 古いリビジョンは自動的に非アクティブ化される |
| **IaC との相性** | azd/Bicep による宣言的デプロイだけで新バージョンへの切り替えが完結 |

## ユースケース

- **IaC ベースの継続的デプロイ**: azd/Bicep だけで新バージョンのデプロイを完結させたい場合
- **シンプルなアプリケーション**: トラフィック分割が不要な場合
- **開発・テスト環境**: 素早いイテレーションが必要な場合

## 動作の流れ

```
[v1 リビジョン] ← 100% トラフィック
       ↓
    新しいイメージをデプロイ
       ↓
[v1 リビジョン] ← トラフィック処理中
[v2 リビジョン] ← プロビジョニング中
       ↓
    v2 の準備完了
       ↓
[v2 リビジョン] ← 100% トラフィック
[v1 リビジョン] → 非アクティブ化
```

## ハンズオン

### 準備

Single モードの Container App が既にデプロイされていることを確認します：

```bash
# azd の環境変数を現在のシェルに読み込み
source <(azd env get-values)

# アプリの状態を確認
curl -s $SERVICE_SAMPLE_APP_SINGLE_URI
```

期待されるレスポンス：

```json
{
  "app_name": "sample-app",
  "version": "1.0.0",
  "revision_mode": "Single",
  "hostname": "sample-app-single--xxx-yyy",
  "timestamp": "2025-12-03T10:30:00Z"
}
```

### シナリオ 1: 新しいバージョンのデプロイ

1. 監視スクリプトを開始（別ターミナルで）：

```bash
source <(azd env get-values)
./scripts/monitor-app.sh --url $SERVICE_SAMPLE_APP_SINGLE_URI --interval 1
```

2. アプリケーションのバージョンを更新：

```python
# src/sample-app/app/main.py の APP_VERSION を変更
APP_VERSION = "1.1.0"
```

3. 新しいバージョンをデプロイ：

```bash
azd deploy --service sample-app-single
```

> **ポイント**: `azd deploy` は内部で Bicep テンプレートを使用してデプロイします。Single モードでは、この宣言的なデプロイだけで応答を維持しながら新バージョンへ切り替えられます。Multiple モードや Labels モードでは、Bicep でデプロイすると新しいリビジョンが作成されると同時に Bicep で定義されたトラフィック設定が適用されるため、既存のトラフィック分割やラベル設定が失われます。そのため、これらのモードでは `azd publish` + CLI の組み合わせを使用します。

4. 監視スクリプトの出力を観察：
   - デプロイ中も応答が途切れないこと
   - ある時点でホスト名とバージョンが変わること（新しいリビジョンへの切り替え）

5. バージョンの変更を確認：

```bash
curl -s $SERVICE_SAMPLE_APP_SINGLE_URI | jq .version
# "1.1.0" と表示されること
```

### シナリオ 2: リビジョンの確認

デプロイ後、リビジョンの状態を確認します：

```bash
# リビジョン一覧を表示
source <(azd env get-values)
az containerapp revision list \
  --name $SERVICE_SAMPLE_APP_SINGLE_NAME \
  --resource-group $AZURE_RESOURCE_GROUP_NAME \
  --output table
```

出力例：

```
Name                                 Active    TrafficWeight    Created
-----------------------------------  --------  ---------------  -------------------------
ca-single-xxxxxxxxxx--0000002       True      100              2025-12-03T10:30:00+00:00
```

> **注記**: Single モードでは、新しいリビジョンがアクティブになると古いリビジョンは自動的に非アクティブ化されます。そのため、通常は**アクティブなリビジョンが1つだけ**表示されます。ただし、非アクティブなリビジョンは一定期間保持されており、シナリオ 3 で再アクティブ化できます。

### シナリオ 3: 非アクティブなリビジョンへのロールバック

Single モードでも、非アクティブなリビジョンを再アクティブ化してロールバックできます。

1. 非アクティブなリビジョンを含むすべてのリビジョンを確認：

```bash
source <(azd env get-values)
az containerapp revision list \
  --name $SERVICE_SAMPLE_APP_SINGLE_NAME \
  --resource-group $AZURE_RESOURCE_GROUP_NAME \
  --all \
  --output table
```

出力例：

```
Name                                 Active    TrafficWeight    Created
-----------------------------------  --------  ---------------  -------------------------
ca-single-xxxxxxxxxx--0000002       True      100              2025-12-03T10:30:00+00:00
ca-single-xxxxxxxxxx--0000001       False     0                2025-12-03T09:00:00+00:00
```

2. 監視スクリプトを開始（別ターミナルで）：

```bash
source <(azd env get-values)
./scripts/monitor-app.sh --url $SERVICE_SAMPLE_APP_SINGLE_URI --interval 1
```

3. 非アクティブなリビジョンを再アクティブ化：

```bash
# 古いリビジョン名を変数に設定（出力から確認した名前を使用）
OLD_REVISION="ca-single-xxxxxxxxxx--0000001"

az containerapp revision activate \
  --name $SERVICE_SAMPLE_APP_SINGLE_NAME \
  --resource-group $AZURE_RESOURCE_GROUP_NAME \
  --revision $OLD_REVISION
```

> **注記**: Single モードでは、リビジョンを再アクティブ化すると自動的にそのリビジョンが 100% のトラフィックを受けるようになります。Multiple モードのようにトラフィック分割を設定する必要はありません。

4. 監視スクリプトの出力を観察：
   - ホスト名が古いリビジョンに切り替わること
   - 応答が途切れないこと

5. リビジョンの状態を確認：

```bash
az containerapp revision list \
  --name $SERVICE_SAMPLE_APP_SINGLE_NAME \
  --resource-group $AZURE_RESOURCE_GROUP_NAME \
  --output table
```

> **ポイント**: Single モードでもロールバックは可能ですが、手動でのリビジョン管理が必要です。頻繁にロールバックが必要な場合は、[Multiple モード](../02-multiple-mode/README.md)の使用を検討してください。

### 非アクティブなリビジョンの保持について

Azure Container Apps は非アクティブなリビジョンを**最大 100 件**まで保持します。この上限を超えると、最も古いリビジョンから順に削除（パージ）されます。

| 項目 | 値 |
|------|-----|
| 非アクティブリビジョンの上限 | 100 件（デフォルト） |
| 上限超過時の動作 | 最も古いリビジョンが自動削除 |
| 上限のカスタマイズ | `--max-inactive-revisions` で変更可能（プレビュー） |

詳細は [Azure Container Apps のリビジョン管理](https://learn.microsoft.com/ja-jp/azure/container-apps/revisions#lifecycle) を参照してください。

## ふりかえり: azd/Bicep と Multiple/Labels モードの違い

Single モードは azd/Bicep による宣言的デプロイと相性が良く、IaC だけでデプロイワークフローが完結します。一方、Multiple モードや Labels モードでは：

- Bicep でデプロイすると新しいリビジョンが作成され、Bicep で定義されたトラフィック設定が適用される
- 既存のトラフィック分割やラベル設定は失われるため、`azd publish` + CLI の組み合わせを使用する
- Bicep は初期構築や環境変更に使い、リビジョン操作は CLI で行う運用パターンが一般的

詳細は [ツール比較](../04-tool-comparison/README.md) を参照してください。

## 次のステップ

- [Multiple モードへ進む](../02-multiple-mode/README.md)
