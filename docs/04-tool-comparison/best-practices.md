# azd と Azure CLI 併用のベストプラクティス

azd と Azure CLI を効果的に併用するためのベストプラクティスを解説します。

## 基本原則

### 1. 役割の明確化

| 操作カテゴリ | 推奨ツール | 理由 |
|-------------|-----------|------|
| インフラの初期構築 | azd provision | IaC で一貫性を保つ |
| アプリのデプロイ | azd deploy | ビルド・プッシュ・デプロイを統合 |
| トラフィック分割 | Azure CLI | azd にはトラフィック分割コマンドなし |
| ラベル管理 | Azure CLI | azd にはラベル管理コマンドなし |
| リビジョン管理 | Azure CLI | azd にはリビジョン管理コマンドなし |
| 緊急ロールバック | Azure CLI | 即座にトラフィックを切り替え可能 |
| 環境の削除 | azd down | 関連リソースを一括削除 |

### 2. 状態乖離を意識する

- Azure CLI での変更は一時的なものとして扱う
- 恒久的な変更は Bicep テンプレートに反映する
- `azd provision` 実行前に変更が上書きされることを認識する

### 3. ドキュメント化

- Azure CLI での手動変更を記録する
- 運用手順書に両ツールの使い分けを明記する

## 推奨ワークフロー

### 通常のデプロイフロー

```
開発者がコードを変更
        ↓
azd deploy でデプロイ
        ↓
自動テストで確認
        ↓
問題なければ完了
```

### カナリアリリースフロー

```
azd deploy で新しいリビジョンを作成
        ↓
Azure CLI でトラフィック分割を設定（10%）
        ↓
監視スクリプトで確認
        ↓
問題なければ Azure CLI で段階的に移行（50% → 100%）
        ↓
Azure CLI で古いリビジョンを非アクティブ化
```

### 緊急ロールバックフロー

```
問題発生を検知
        ↓
Azure CLI で古いリビジョンの状態を確認
        ↓
Azure CLI でトラフィックを古いリビジョンに切り替え
        ↓
問題の調査・修正
        ↓
修正後、通常のデプロイフローで再デプロイ
```

## Bicep での柔軟な設定

### トラフィック分割を Bicep で管理しない

トラフィック分割を頻繁に変更する場合、Bicep での管理を避けることも選択肢です：

```bicep
// infra/app/sample-app-multiple.bicep

// トラフィック設定を柔軟にするためにパラメータ化
@description('最新リビジョンへのトラフィック重み（-1 で管理しない）')
param latestRevisionWeight int = 100

// 条件付きでトラフィック設定
traffic: latestRevisionWeight >= 0 ? [
  {
    latestRevision: true
    weight: latestRevisionWeight
  }
] : []
```

### ラベルを Bicep で管理する場合

Bicep でラベルを管理することで、状態乖離を防げます：

```bicep
// ※ 現在の Container Apps API ではラベルの直接設定は限定的
// 将来的にサポートが拡張される可能性あり
```

## 運用のヒント

### 1. 監視スクリプトを活用

変更の影響をリアルタイムで確認：

```bash
# azd の環境変数を現在のシェルに読み込み
source <(azd env get-values)

# 別ターミナルで常時実行
./scripts/monitor-app.sh --url $SERVICE_SAMPLE_APP_MULTIPLE_URI --interval 1
```

### 2. 変更前の状態を記録

```bash
# 変更前の状態を保存
az containerapp ingress traffic show \
  --name sample-app-multiple \
  --resource-group <resource-group> \
  --output json > traffic-backup.json
```

### 3. ロールバック手順を準備

緊急時のロールバックコマンドをドキュメント化：

```bash
# ロールバック用コマンド（事前に準備）
az containerapp ingress traffic set \
  --name sample-app-multiple \
  --resource-group <resource-group> \
  --revision-weight <stable-revision>=100
```

### 4. CI/CD パイプラインでの使い分け

```yaml
# Azure Pipelines / GitHub Actions の例

# 通常のデプロイ
- script: azd deploy
  displayName: 'Deploy with azd'

# カナリアリリース
- script: |
    azd deploy
    az containerapp ingress traffic set \
      --name sample-app-multiple \
      --resource-group $(RESOURCE_GROUP) \
      --revision-weight latest=10 $(CURRENT_REVISION)=90
  displayName: 'Canary deploy'
```

## アンチパターン

### ❌ 避けるべきパターン

1. **Bicep と CLI で同じ設定を競合して管理**
   - トラフィック分割を Bicep で 100% に設定しつつ、CLI で頻繁に変更

2. **azd provision を無計画に実行**
   - CLI での変更が上書きされることを忘れる

3. **状態乖離を放置**
   - CLI での一時的な変更を恒久化せずに放置

### ✅ 推奨パターン

1. **責任分担を明確に**
   - Bicep: インフラの基本構成
   - CLI: 運用時の動的な変更

2. **変更の意図を記録**
   - CLI での変更理由と期限をドキュメント化

3. **定期的な状態確認**
   - Bicep what-if で乖離を確認

## 次のステップ

- [ツール比較概要に戻る](README.md)
- [状態乖離の解説](state-drift.md)
