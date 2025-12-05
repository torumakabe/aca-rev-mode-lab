# Implementation Plan: ゼロダウンタイムデプロイ設定

**Branch**: `001-revision-modes-lab` | **Date**: 2025-12-05 | **Spec**: [spec.md](./spec.md)
**Input**: Feature specification from `/specs/001-revision-modes-lab/spec.md` - FR-018, FR-019

**Note**: This plan extends the existing implementation to add zero-downtime deployment settings.

## Summary

監視スクリプトでステータスコード 000（接続失敗）が発生する問題を解決し、リビジョン切り替え時の成功率を 99% 以上に向上させる。現在の設定 `minReplicas: 0` によるコールドスタートと、プローブ設定の最適化不足が原因。

**技術アプローチ**:
1. `minReplicas` を 0 から 1 に変更（コールドスタート防止）
2. Startup Probe を追加（初期起動の猶予確保）
3. Readiness Probe を最適化（準備完了の早期検出）
4. Liveness Probe の既存設定を維持

## Technical Context

**Language/Version**: Bicep（Azure IaC）  
**Primary Dependencies**: Azure Container Apps API 2024-03-01 (Single/Multiple), 2024-10-02-preview (Labels)  
**Storage**: N/A  
**Testing**: 監視スクリプト（scripts/monitor-app.sh）による手動検証  
**Target Platform**: Azure Container Apps  
**Project Type**: IaC ラボプロジェクト  
**Performance Goals**: リビジョン切り替え時の成功率 99% 以上（FR-019）  
**Constraints**: ラボ用途のため、コスト最適化より可用性を優先  
**Scale/Scope**: 3 つの Container App（Single、Multiple、Labels）

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| 原則 | 状態 | 備考 |
|------|------|------|
| I. Infrastructure as Code | ✅ PASS | Bicep で定義、Portal 操作なし |
| II. 再現性 | ✅ PASS | パラメータ化済み、azd で一括デプロイ可能 |
| III. ドキュメント駆動 | ✅ PASS | spec.md に FR-018/FR-019 として仕様化済み |
| IV. セキュリティ・バイ・デフォルト | ✅ PASS | Managed Identity 使用、変更なし |
| V. シンプルさ | ✅ PASS | 既存構造を維持、プローブ設定のみ変更 |
| VI. ドキュメント言語 | ✅ PASS | 日本語ドキュメント |
| VII. ドキュメント配置と管理 | ✅ PASS | specs/ 配下に計画を配置 |

**Gate Status**: ✅ ALL PASSED

## Project Structure

### Documentation (this feature)

```text
specs/001-revision-modes-lab/
├── plan.md              # This file (Phase 9 追加)
├── research.md          # Phase 0 完了済み
├── data-model.md        # Phase 1 完了済み
├── quickstart.md        # Phase 1 完了済み
├── contracts/           # Phase 1 完了済み
└── tasks.md             # Phase 2 完了済み（Phase 9 タスク追加予定）
```

### Source Code (repository root)

```text
infra/
├── sample-app-single.bicep        # 変更対象: minReplicas, Startup Probe, Readiness Probe
├── sample-app-multiple.bicep      # 変更対象: 同上
└── sample-app-labels.bicep        # 変更対象: 同上

scripts/
└── monitor-app.sh                 # 検証用（変更なし）
```

**Structure Decision**: 既存の Bicep ファイル構造を維持。`template.scale` と `template.containers[].probes` セクションのみ変更。

## Complexity Tracking

> N/A - Constitution Check に違反なし

| Violation | Why Needed | Simpler Alternative Rejected Because |
|-----------|------------|-------------------------------------|
| [e.g., 4th project] | [current need] | [why 3 projects insufficient] |
| [e.g., Repository pattern] | [specific problem] | [why direct DB access insufficient] |
