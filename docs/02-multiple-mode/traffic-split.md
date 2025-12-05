# トラフィック分割の詳細

Multiple モードでのトラフィック分割について詳しく解説します。

## トラフィック分割の仕組み

### 重み付けによる分散

トラフィック分割は、各リビジョンに割り当てられた「重み（weight）」に基づいて、リクエストを分散します。

```
リクエスト
    ↓
┌─────────────────────────────────────────┐
│          ロードバランサー                 │
│                                         │
│  [v1: 80%] ─────────────→ [v1 レプリカ]  │
│  [v2: 20%] ─────────────→ [v2 レプリカ]  │
└─────────────────────────────────────────┘
```

### 重みの合計

- 重みの合計が 100% になる必要があります
- 合計が 100% 未満の場合、残りは最新リビジョンに割り当てられます

## 設定パターン

### パターン 1: 2 つのリビジョン間の分割

```bash
az containerapp ingress traffic set \
  --name sample-app-multiple \
  --resource-group <resource-group> \
  --revision-weight revision-v1=70 revision-v2=30
```

### パターン 2: 最新リビジョンへの分割

```bash
# latest キーワードを使用
az containerapp ingress traffic set \
  --name sample-app-multiple \
  --resource-group <resource-group> \
  --revision-weight revision-v1=50 latest=50
```

### パターン 3: 3 つ以上のリビジョン

```bash
az containerapp ingress traffic set \
  --name sample-app-multiple \
  --resource-group <resource-group> \
  --revision-weight revision-v1=50 revision-v2=30 revision-v3=20
```

## 監視スクリプトでの確認

### 分割の可視化

```bash
source <(azd env get-values)
./scripts/monitor-app.sh --url $SERVICE_SAMPLE_APP_MULTIPLE_URI --interval 1
```

出力例（80:20 分割の場合）：

```
タイムスタンプ          | ステータス | 応答時間 | ホスト名
------------------------|------------|----------|------------------
2025-12-03 10:30:01     | 200        | 45ms     | sample-app-multiple--v1
2025-12-03 10:30:02     | 200        | 42ms     | sample-app-multiple--v1
2025-12-03 10:30:03     | 200        | 51ms     | sample-app-multiple--v2
2025-12-03 10:30:04     | 200        | 44ms     | sample-app-multiple--v1
...

--- Summary ---
Total requests: 100
Success rate: 100% (100/100)
Avg response time: 46ms
Hostname distribution:
  sample-app-multiple--v1: 80 (80.0%)
  sample-app-multiple--v2: 20 (20.0%)
```

## ベストプラクティス

### カナリアリリースの段階

| 段階 | 新バージョンの割合 | 目的 |
|------|------------------|------|
| 1 | 1-5% | 初期検証、エラー検出 |
| 2 | 10-20% | パフォーマンス監視 |
| 3 | 50% | 本格的な比較テスト |
| 4 | 100% | 完全移行 |

### 監視すべきメトリクス

- **エラー率**: 新しいリビジョンでエラーが増えていないか
- **レスポンス時間**: パフォーマンスが劣化していないか
- **リソース使用率**: CPU/メモリ使用量が異常でないか

### ロールバック基準

以下の場合は即座にロールバックを検討：

- エラー率が閾値を超えた
- レスポンス時間が大幅に増加
- アプリケーションがクラッシュ

```bash
# 即座にロールバック
az containerapp ingress traffic set \
  --name sample-app-multiple \
  --resource-group <resource-group> \
  --revision-weight <stable-revision>=100
```

## 注意事項

### セッションアフィニティ

Container Apps はデフォルトでセッションアフィニティがありません。同一ユーザーのリクエストが異なるリビジョンに振り分けられる可能性があります。

### 非アクティブなリビジョン

- 非アクティブなリビジョンにはトラフィックを割り当てられません
- トラフィックを割り当てる前に、リビジョンがアクティブであることを確認してください

```bash
# リビジョンの状態を確認
az containerapp revision list \
  --name sample-app-multiple \
  --resource-group <resource-group> \
  --output table
```

## 次のステップ

- [Multiple モード概要に戻る](README.md)
- [Labels モードへ進む](../03-labels-mode/README.md)
