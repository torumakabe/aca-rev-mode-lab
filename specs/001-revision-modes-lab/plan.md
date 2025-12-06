# Implementation Plan: Azure Container Apps リビジョンモード ラボ

**Branch**: `001-revision-modes-lab` | **Date**: 2025-12-03（更新: 2025-12-06） | **Spec**: [spec.md](./spec.md)
**Input**: Feature specification from `/specs/001-revision-modes-lab/spec.md`

**Status**: ✅ 実装完了（ドキュメント最適化済み）

## Summary

Azure Container Apps の 3 つのリビジョンモード（Single、Multiple、Labels）を学習するためのラボ環境を提供する。azd 1.21+ の Layered Provisioning を使用し、共有リソース（ACR）と環境固有リソースを分離。Python/FastAPI ベースのサンプルアプリケーションと監視スクリプトにより、各モードの動作を可視化する。

## Technical Context

**Language/Version**: Python 3.12+  
**Primary Dependencies**: FastAPI, uvicorn, uv（プロジェクト管理）  
**Infrastructure**: Bicep（Azure IaC）、Azure Developer CLI 1.21+  
**Container Apps API**: 2024-03-01（Single/Multiple）、2024-10-02-preview（Labels）  
**Storage**: N/A（ステートレスアプリケーション）  
**Testing**: pytest  
**Target Platform**: Azure Container Apps  
**Project Type**: Lab/Tutorial  
**Performance Goals**: ゼロダウンタイムデプロイ（成功率 99%+）  
**Constraints**: minReplicas: 1、適切なプローブ設定  
**Scale/Scope**: 学習者 1 名が 1 時間で完了可能なラボ

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| 原則 | ステータス | 備考 |
|------|----------|------|
| I. Infrastructure as Code | ✅ PASS | Bicep で全リソースを定義 |
| II. 再現性 | ✅ PASS | `azd up` で完全再現、`azd down` で完全削除 |
| III. ドキュメント駆動 | ✅ PASS | 各モードの README.md にハンズオン手順を統合 |
| IV. セキュリティ・バイ・デフォルト | ✅ PASS | Managed Identity で ACR 認証 |
| V. シンプルさ | ✅ PASS | リファレンス系ドキュメントを削減し、README に統合 |
| VI. ドキュメント言語 | ✅ PASS | 日本語で記述 |
| VII. ドキュメント配置と管理 | ✅ PASS | 陳腐化防止のためドキュメント構造を最適化 |

## Project Structure

### Documentation (this feature)

```text
specs/001-revision-modes-lab/
├── plan.md              # This file
├── research.md          # Phase 0 output - Complete
├── data-model.md        # Phase 1 output - Complete
├── quickstart.md        # Phase 1 output - Complete
├── contracts/           # Phase 1 output - Complete
│   └── sample-app.yaml  # OpenAPI spec
├── spec.md              # Feature specification
└── tasks.md             # Phase 2 output - Complete
```

### Source Code (repository root)

```text
src/
└── sample-app/              # Python/FastAPI サンプルアプリケーション
    ├── pyproject.toml       # uv プロジェクト定義
    ├── Dockerfile           # マルチステージビルド
    └── app/
        ├── __init__.py
        └── main.py          # FastAPI アプリケーション

infra/
├── abbreviations.json       # リソース名略称
├── shared/                  # 共有レイヤー（ACR）
│   ├── shared.bicep
│   ├── shared.parameters.json
│   └── acr.bicep
├── environment/             # 環境レイヤー（Container Apps Environment）
│   ├── environment.bicep
│   ├── environment.parameters.json
│   └── aca-env.bicep
├── sample-app-single.bicep          # Single モード
├── sample-app-single.parameters.json
├── sample-app-multiple.bicep        # Multiple モード
├── sample-app-multiple.parameters.json
├── sample-app-labels.bicep          # Labels モード
├── sample-app-labels.parameters.json
└── acr-role-assignment.bicep        # ACR ロール割り当て

scripts/
└── monitor-app.sh           # 可用性監視スクリプト

docs/
├── 00-setup.md              # セットアップガイド
├── 01-single-mode/
│   └── README.md            # Single モード（ハンズオン統合）
├── 02-multiple-mode/
│   ├── README.md            # Multiple モード（ハンズオン統合）
│   └── traffic-split.md     # トラフィック分割詳細
├── 03-labels-mode/
│   └── README.md            # Labels モード（ハンズオン統合）
└── 04-tool-comparison/
    └── README.md            # ツール比較概要（構成ドリフトの注意点含む）
```

**Structure Decision**: 各モードの操作ガイド（azd-operations.md、cli-operations.md）は README.md に統合。Azure CLI/azd/Bicep の進化に伴うドキュメント陳腐化を防止。

## Recent Changes

### 2025-12-06: ドキュメント構造最適化

**削除されたファイル**:
- `docs/01-single-mode/azd-operations.md`
- `docs/01-single-mode/cli-operations.md`
- `docs/02-multiple-mode/azd-operations.md`
- `docs/02-multiple-mode/cli-operations.md`
- `docs/03-labels-mode/azd-operations.md`
- `docs/03-labels-mode/cli-operations.md`

**理由**: 
- Azure Container Apps、azd、Bicep は進化が著しく、個別のリファレンスドキュメントは陳腐化しやすい
- 各モードの README.md にハンズオン手順が既に含まれており、重複を解消
- 公式ドキュメントへのリンクで最新情報を参照可能

**更新されたファイル**:
- `docs/01-single-mode/README.md` - 削除されたファイルへのリンクを削除
- `docs/02-multiple-mode/README.md` - 削除されたファイルへのリンクを削除
- `docs/03-labels-mode/README.md` - 削除されたファイルへのリンクを削除
- `specs/001-revision-modes-lab/spec.md` - ディレクトリ構造と FR-011 を更新

## Complexity Tracking

該当なし - 憲章違反はなし
