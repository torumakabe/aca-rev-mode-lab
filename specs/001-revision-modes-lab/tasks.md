# Tasks: Azure Container Apps リビジョンモード ラボ

**Input**: Design documents from `/specs/001-revision-modes-lab/`
**Prerequisites**: plan.md ✅, spec.md ✅, research.md ✅, data-model.md ✅, contracts/ ✅, quickstart.md ✅

**Tests**: テストは明示的に要求されていないため、手動検証のみ。監視スクリプトによる動作確認を実施。

**Organization**: タスクはユーザーストーリー単位でグループ化し、独立して実装・テスト可能。

## Format: `[ID] [P?] [Story?] Description`

- **[P]**: 並列実行可能（異なるファイル、依存関係なし）
- **[Story]**: 所属するユーザーストーリー（例: US1, US2, US3, US4, US5）
- 説明には正確なファイルパスを含める

---

## Phase 1: Setup (プロジェクト初期化)

**Purpose**: プロジェクト構造の作成と azd/Bicep の基盤構築

- [x] T001 プロジェクトルートに `azure.yaml` を作成（azd プロジェクト定義、Layered Provisioning 設定）
- [x] T002 [P] `infra/main.bicep` を作成（レイヤーパラメータによる条件分岐エントリポイント）
- [x] T003 [P] `infra/main.parameters.json` を作成（共通パラメータ定義）
- [x] T004 [P] `.gitignore` に azd 関連の除外設定を追加

---

## Phase 2: Foundational (ブロッキング前提条件)

**Purpose**: すべてのユーザーストーリーの前提となる共通インフラとアプリケーション

**⚠️ CRITICAL**: このフェーズが完了するまで、どのユーザーストーリーも開始できない

### 共有レイヤー (shared)

- [x] T005 `infra/shared/shared.bicep` を作成（共有リソースのエントリポイント）
- [x] T006 [P] `infra/shared/acr.bicep` を作成（Azure Container Registry モジュール）

### 環境レイヤー (environment)

- [x] T007 `infra/environment/environment.bicep` を作成（環境固有リソースのエントリポイント）
- [x] T008 [P] `infra/environment/aca-env.bicep` を作成（Container Apps Environment + Log Analytics）

### Container App Bicep ファイル

- [x] T009 `infra/sample-app-*.bicep` を作成（3 つの Container App 定義、revisionMode パラメータ対応、マネージド ID で ACR 認証）

### サンプルアプリケーション

- [x] T010 `src/sample-app/pyproject.toml` を作成（uv プロジェクト定義、FastAPI/uvicorn 依存関係）
- [x] T011 [P] `src/sample-app/app/__init__.py` を作成（パッケージ初期化）
- [x] T012 `src/sample-app/app/main.py` を作成（FastAPI アプリ、`/` と `/health` エンドポイント、data-model.md と contracts/sample-app.yaml に準拠）
- [x] T013 [P] `src/sample-app/Dockerfile` を作成（マルチステージビルド、uv 使用）
- [x] T014 `uv lock` を実行して `src/sample-app/uv.lock` を生成

### 監視スクリプト

- [x] T015 `scripts/monitor-app.sh` を作成（spec.md の監視スクリプト仕様に準拠、--url, --interval, --format オプション対応）

**Checkpoint**: 基盤準備完了 - ユーザーストーリーの実装を開始可能

---

## Phase 3: User Story 1 - ラボ環境のデプロイ (Priority: P1) 🎯 MVP

**Goal**: 学習者が単一のコマンドでラボ環境全体をデプロイし、Azure Container Apps のリビジョンモードを学習する準備を整える

**Independent Test**: `azd up` を実行し、3 つの Container App（sample-app-single, sample-app-multiple, sample-app-labels）がすべて正常にデプロイされ、各 URL にアクセスして JSON レスポンスが返ることを確認

### Implementation for User Story 1

- [x] T016 [US1] `infra/environment/environment.bicep` に 3 つの Container App モジュール呼び出しを追加（single/multiple/labels）
- [x] T017 [US1] `azure.yaml` に sample-app サービス定義を追加（3 つの Container App への deploy 設定）
- [x] T018 [US1] `README.md` を作成（プロジェクト概要、クイックスタートへのリンク）
- [x] T019 [US1] `docs/00-setup.md` を作成（環境セットアップガイド、前提条件チェック、azd up 手順）

**Checkpoint**: `azd up` で 3 つの Container App がデプロイされ、`azd down` で完全削除可能

---

## Phase 3.5: リソースグループ分離の実装 (FR-008) 🔄 NEW

**Goal**: 共有リソース（ACR）と環境固有リソースを別々のリソースグループにデプロイ

**Independent Test**: `azd provision --layer shared` で共有リソースグループが作成され、`azd provision --layer environment` で環境リソースグループが作成されることを確認

**Reference**: [Azure Developer CLI: Dev-to-Prod Deployment with Layered Infrastructure](https://devblogs.microsoft.com/azure-developer-cli/azure-developer-cli-dev-to-prod-deployment-with-layered-infrastructure/)

### Shared Layer の更新（subscription スコープ化）

- [x] T038 [US1] `targetScope: 'subscription'` に変更し、リソースグループを動的に作成 in infra/shared/shared.bicep
- [x] T039 [US1] abbreviations.json からリソースグループ略称を読み込むよう更新 in infra/shared/shared.bicep
- [x] T040 [US1] ACR モジュールを resourceGroup スコープで呼び出すよう変更 in infra/shared/shared.bicep
- [x] T041 [US1] `SHARED_RESOURCE_GROUP_NAME` を出力に追加 in infra/shared/shared.bicep
- [x] T042 [P] [US1] subscription スコープ用にパラメータファイルを更新 in infra/shared/shared.parameters.json

**Checkpoint**: `az deployment sub create --what-if` で shared レイヤーが subscription スコープで動作することを確認

### Environment Layer の更新（subscription スコープ化）

- [x] T043 [US1] `targetScope: 'subscription'` に変更し、リソースグループを動的に作成 in infra/environment/environment.bicep
- [x] T044 [US1] Container Apps Environment モジュールを resourceGroup スコープで呼び出すよう変更 in infra/environment/environment.bicep
- [x] T045 [US1] `sharedResourceGroupName` パラメータを追加し、出力 in infra/environment/environment.bicep
- [x] T046 [P] [US1] subscription スコープ用にパラメータファイルを更新 in infra/environment/environment.parameters.json

**Checkpoint**: `az deployment sub create --what-if` で environment レイヤーが subscription スコープで動作することを確認

### Container App Bicep の更新（クロスリソースグループ ACR 参照）

- [x] T047 [P] [US1] `containerRegistryName` と `sharedResourceGroupName` パラメータを追加 in infra/sample-app-single.bicep
- [x] T048 [P] [US1] ACR を既存リソースとして参照（クロスリソースグループ）in infra/sample-app-single.bicep
- [x] T049 [US1] `acrPullRoleAssignment` に `scope: acr` を追加 in infra/sample-app-single.bicep
- [x] T050 [P] [US1] sample-app-single.parameters.json を更新 in infra/sample-app-single.parameters.json

- [x] T051 [P] [US1] `containerRegistryName` と `sharedResourceGroupName` パラメータを追加 in infra/sample-app-multiple.bicep
- [x] T052 [P] [US1] ACR を既存リソースとして参照（クロスリソースグループ）in infra/sample-app-multiple.bicep
- [x] T053 [US1] `acrPullRoleAssignment` に `scope: acr` を追加 in infra/sample-app-multiple.bicep
- [x] T054 [P] [US1] sample-app-multiple.parameters.json を更新 in infra/sample-app-multiple.parameters.json

- [x] T055 [P] [US1] `containerRegistryName` と `sharedResourceGroupName` パラメータを追加 in infra/sample-app-labels.bicep
- [x] T056 [P] [US1] ACR を既存リソースとして参照（クロスリソースグループ）in infra/sample-app-labels.bicep
- [x] T057 [US1] `acrPullRoleAssignment` に `scope: acr` を追加 in infra/sample-app-labels.bicep
- [x] T058 [P] [US1] sample-app-labels.parameters.json を更新 in infra/sample-app-labels.parameters.json

**Checkpoint**: 3 つの Container App すべてでクロスリソースグループ ACR 参照が設定されていることを確認

### azure.yaml と設定ファイルの更新

- [x] T059 [US1] azure.yaml の layers 設定で新しいパラメータ参照を更新

**Checkpoint**: `azd up` で両リソースグループが作成され、すべてのリソースがデプロイされることを確認

---

## Phase 4: User Story 2 - Single リビジョンモードの理解 (Priority: P2)

**Goal**: 学習者が Single リビジョンモードの動作を理解し、新しいリビジョンがデプロイされたときに自動的にトラフィックが切り替わることを確認

**Independent Test**: sample-app-single に対して `azd deploy` で新バージョンをデプロイし、監視スクリプトで自動切り替えを確認

### Implementation for User Story 2

- [x] T020 [P] [US2] `docs/01-single-mode/README.md` を作成（Single モード概要、特徴、ユースケース、ハンズオン手順を統合）

**Checkpoint**: Single モードでのリビジョン自動切り替えを体験・理解可能

> **Note (2025-12-06)**: T021, T022 は削除。ドキュメント陳腐化防止のため、azd-operations.md と cli-operations.md は README.md に統合。

---

## Phase 5: User Story 5 - azd と Azure CLI の使い分け理解 (Priority: P2)

**Goal**: 学習者が azd と Azure CLI それぞれの得意な操作と、併用時の注意点を理解し、適切なツール選択ができるようになる

**Independent Test**: azd でデプロイ後、Azure CLI でトラフィック分割を変更し、状態乖離の影響を確認

### Implementation for User Story 5

- [x] T023 [P] [US5] `docs/04-tool-comparison/README.md` を作成（ツール比較概要、役割分担表、構成ドリフトの注意点）

**Checkpoint**: azd と Azure CLI の併用時の構成ドリフトを体験・理解可能

---

## Phase 6: User Story 3 - Multiple リビジョンモードの理解 (Priority: P3)

**Goal**: 学習者が Multiple リビジョンモードでトラフィック分割を設定し、複数のリビジョンに異なる割合でトラフィックを分配できることを確認

**Independent Test**: sample-app-multiple で 2 つのリビジョンを作成し、80:20 のトラフィック分割を設定、監視スクリプトで分散を確認

### Implementation for User Story 3

- [x] T026 [P] [US3] `docs/02-multiple-mode/README.md` を作成（Multiple モード概要、特徴、ユースケース、ハンズオン手順を統合）
- [x] T029 [P] [US3] `docs/02-multiple-mode/traffic-split.md` を作成（トラフィック分割の詳細、設定例、監視スクリプトでの確認方法）

**Checkpoint**: Multiple モードでのトラフィック分割を体験・理解可能

> **Note (2025-12-06)**: T027, T028 は削除。ドキュメント陳腐化防止のため、azd-operations.md と cli-operations.md は README.md に統合。

---

## Phase 7: User Story 4 - Deployment labels モードの理解 (Priority: P4)

**Goal**: 学習者が Deployment labels（プレビュー機能）を使用して、特定のリビジョンにラベルを割り当て、ラベル経由で直接アクセスできることを確認

**Independent Test**: sample-app-labels でリビジョンに "staging" ラベルを割り当て、ラベル専用 URL でアクセス確認

### Implementation for User Story 4

- [x] T030 [P] [US4] `docs/03-labels-mode/README.md` を作成（Labels モード概要、プレビュー機能の注意点、ハンズオン手順を統合）

**Checkpoint**: Deployment labels でのラベル経由アクセスを体験・理解可能

> **Note (2025-12-06)**: T031, T032 は削除。ドキュメント陳腐化防止のため、azd-operations.md と cli-operations.md は README.md に統合。

---

## Phase 8: Polish & Cross-Cutting Concerns

**Purpose**: 全体的な品質向上と補足ドキュメント

- [x] T035 quickstart.md の手順を実環境で検証し、必要に応じて修正
- [x] T036 すべてのドキュメントで日本語表記の統一性を確認
- [x] T037 README.md にラボ全体のナビゲーションリンクを追加

### リソースグループ分離関連のドキュメント更新

- [x] T060 [P] リソースグループ分離の説明を追加 in docs/00-setup.md
- [x] T061 [P] `azd up` / `azd down` の動作説明を更新 in README.md
- [ ] T062 `azd down` で両リソースグループが削除されることを確認（手動テスト）
- [x] T063 quickstart.md にリソースグループ分離の手順を追加 in specs/001-revision-modes-lab/quickstart.md

---

## Dependencies & Execution Order

### Phase Dependencies

```
Phase 1: Setup
    ↓
Phase 2: Foundational ← ⚠️ BLOCKS all user stories
    ↓
Phase 3: US1 - ラボ環境のデプロイ (P1) 🎯 MVP
    ↓
Phase 3.5: リソースグループ分離 (FR-008)
    ↓
┌───────────────────────────────────────────┐
│ 以下は独立して並行実行可能                    │
├───────────────────────────────────────────┤
│ Phase 4: US2 - Single モード (P2)          │
│ Phase 5: US5 - ツール比較 (P2)              │
│ Phase 6: US3 - Multiple モード (P3)        │
│ Phase 7: US4 - Labels モード (P4)          │
└───────────────────────────────────────────┘
    ↓
Phase 8: Polish
    ↓
Phase 9: ゼロダウンタイム (FR-018/FR-019) ← ⚠️ CURRENT PRIORITY
```

### Phase 3.5 内の依存関係（リソースグループ分離）

```
Shared Layer 更新:
T038 (targetScope) → T039 (abbreviations) → T040 (ACR モジュール) → T041 (出力追加)
T042 (パラメータファイル) は T038-T041 と並列可能

Environment Layer 更新:
T043 (targetScope) → T044 (ACE モジュール) → T045 (パラメータ追加)
T046 (パラメータファイル) は T043-T045 と並列可能

Container App Bicep 更新:
T047, T051, T055 (パラメータ追加) は並列可能
T048, T052, T056 (ACR 参照) は各ファイルのパラメータ追加後
T049, T053, T057 (scope 追加) は各ファイルの ACR 参照後
T050, T054, T058 (パラメータファイル) は並列可能

azure.yaml 更新:
T059 はすべての Bicep 変更後
```

### Phase 9 内の依存関係（ゼロダウンタイム設定）

```
Bicep 更新（3 ファイルすべて並列実行可能）:
T064, T067, T070 (minReplicas 変更) は並列可能
T065, T068, T071 (Startup Probe 追加) は並列可能
T066, T069, T072 (Readiness Probe 最適化) は並列可能

検証:
T073 (手動テスト) はすべての Bicep 更新後
```

### Parallel Execution Examples

**Phase 3.5 内での並列実行**:

```bash
# Shared Layer のパラメータファイルは Bicep 更新と並列可能:
Task T038-T041: "infra/shared/shared.bicep の更新"
Task T042: "infra/shared/shared.parameters.json の更新" (並列)

# Container App パラメータ追加は 3 ファイルで並列実行可能:
Task T047: "infra/sample-app-single.bicep にパラメータ追加"
Task T051: "infra/sample-app-multiple.bicep にパラメータ追加"
Task T055: "infra/sample-app-labels.bicep にパラメータ追加"

# ドキュメント更新は並列可能:
Task T060: "docs/00-setup.md 更新"
Task T061: "README.md 更新"

# Phase 9: Bicep 更新は 3 ファイルすべてで並列実行可能:
Task T064, T065, T066: "infra/sample-app-single.bicep の更新"
Task T067, T068, T069: "infra/sample-app-multiple.bicep の更新"
Task T070, T071, T072: "infra/sample-app-labels.bicep の更新"
```

### User Story Independence

| User Story | 独立テスト可能 | 前提条件 |
|------------|--------------|---------|
| US1 (P1) | ✅ | Phase 2 完了 |
| US1 + RG分離 | ✅ | Phase 3.5 完了（別 RG にデプロイ確認） |
| US2 (P2) | ✅ | US1 + RG分離 完了（環境デプロイ済み） |
| US5 (P2) | ✅ | US1 + RG分離 完了（環境デプロイ済み） |
| US3 (P3) | ✅ | US1 + RG分離 完了（環境デプロイ済み） |
| US4 (P4) | ✅ | US1 + RG分離 完了（環境デプロイ済み） |

---

## Implementation Strategy

### リソースグループ分離の実装順序（MVP）

1. **Phase 3.5 Step 1**: Shared Layer の更新 (T038-T042)
   - `az deployment sub create --what-if` で確認
   - 共有リソースグループ `rg-{project}-{env}-shared` が作成されることを確認

2. **Phase 3.5 Step 2**: Environment Layer の更新 (T043-T046)
   - `az deployment sub create --what-if` で確認
   - 環境リソースグループ `rg-{project}-{env}` が作成されることを確認

3. **Phase 3.5 Step 3**: Container App Bicep の更新 (T047-T058)
   - 3 つの Container App すべてでクロスリソースグループ ACR 参照を設定
   - `scope: acr` でロール割り当てを ACR スコープに変更

4. **Phase 3.5 Step 4**: azure.yaml の更新 (T059)
   - 新しいパラメータ参照を設定

5. **Validation**: 
   - `azd up` で両リソースグループにリソースがデプロイされることを確認
   - `azd down` で両リソースグループが削除されることを確認 (T062)

### Incremental Delivery

1. **既存 MVP**: Phase 1-3 完了 → ラボ環境のデプロイ・削除が可能
2. **+RG分離**: Phase 3.5 完了 → 共有/環境リソースが別リソースグループにデプロイ
3. **+ドキュメント**: Phase 8 の T060-T063 完了 → ドキュメント更新
4. **+ゼロダウンタイム**: Phase 9 完了 → リビジョン切り替え時の成功率 99% 以上

---

## Phase 9: ゼロダウンタイムデプロイ設定 (FR-018, FR-019)

**Goal**: リビジョン切り替え時のダウンタイムを防止し、監視スクリプトによる検証で成功率 99% 以上を達成

**Independent Test**: デプロイ後に監視スクリプトを実行しながら `azd deploy` でリビジョンを更新、ステータスコード 000 の発生がほぼゼロであることを確認

### Implementation for FR-018/FR-019

- [x] T064 [P] [FR-018] `minReplicas: 0` を `minReplicas: 1` に変更 in infra/sample-app-single.bicep
- [x] T065 [P] [FR-018] Startup Probe を追加（initialDelaySeconds: 0, periodSeconds: 1, failureThreshold: 30）in infra/sample-app-single.bicep
- [x] T066 [P] [FR-018] Readiness Probe を最適化（initialDelaySeconds: 0, periodSeconds: 5）in infra/sample-app-single.bicep

- [x] T067 [P] [FR-018] `minReplicas: 0` を `minReplicas: 1` に変更 in infra/sample-app-multiple.bicep
- [x] T068 [P] [FR-018] Startup Probe を追加（initialDelaySeconds: 0, periodSeconds: 1, failureThreshold: 30）in infra/sample-app-multiple.bicep
- [x] T069 [P] [FR-018] Readiness Probe を最適化（initialDelaySeconds: 0, periodSeconds: 5）in infra/sample-app-multiple.bicep

- [x] T070 [P] [FR-018] `minReplicas: 0` を `minReplicas: 1` に変更 in infra/sample-app-labels.bicep
- [x] T071 [P] [FR-018] Startup Probe を追加（initialDelaySeconds: 0, periodSeconds: 1, failureThreshold: 30）in infra/sample-app-labels.bicep
- [x] T072 [P] [FR-018] Readiness Probe を最適化（initialDelaySeconds: 0, periodSeconds: 5）in infra/sample-app-labels.bicep

- [x] T073 [FR-019] `azd deploy` で更新をデプロイし、監視スクリプトで成功率を検証（手動テスト）
- [x] T074 [P] research.md にゼロダウンタイム設定の調査結果を追記 in specs/001-revision-modes-lab/research.md
- [x] T075 [P] data-model.md にプローブ設定を追記 in specs/001-revision-modes-lab/data-model.md

**Checkpoint**: 監視スクリプト実行中に `azd deploy` を実行し、ステータスコード 000 の発生がほぼゼロ（成功率 99% 以上）であることを確認

---

## Summary

| Metric | Value |
|--------|-------|
| **Total Tasks** | 65 |
| **Completed Tasks** | 65 |
| **Pending Tasks** | 0 (T062: 手動テスト) |
| **Setup Tasks** | 4 (完了) |
| **Foundational Tasks** | 11 (完了) |
| **US1 Tasks** | 4 (完了) |
| **RG分離 Tasks (Phase 3.5)** | 22 (完了) |
| **US2 Tasks** | 1 (完了、2タスク削除) |
| **US5 Tasks** | 1 (完了、2タスク削除) |
| **US3 Tasks** | 2 (完了、2タスク削除) |
| **US4 Tasks** | 1 (完了、2タスク削除) |
| **Polish Tasks** | 7 (完了、2タスク削除) |
| **ゼロダウンタイム Tasks (Phase 9)** | 12 (完了) |

### ドキュメント削減による変更 (2025-12-06)

| 削除されたタスク | 理由 |
|----------------|------|
| T021 `docs/01-single-mode/azd-operations.md` | README.md に統合 |
| T022 `docs/01-single-mode/cli-operations.md` | README.md に統合 |
| T027 `docs/02-multiple-mode/azd-operations.md` | README.md に統合 |
| T028 `docs/02-multiple-mode/cli-operations.md` | README.md に統合 |
| T031 `docs/03-labels-mode/azd-operations.md` | README.md に統合 |
| T032 `docs/03-labels-mode/cli-operations.md` | README.md に統合 |
| T033 `docs/appendix/command-reference.md` | 陳腐化防止のため削除 |
| T034 `docs/appendix/troubleshooting.md` | 陳腐化防止のため削除 |
| T024 `docs/04-tool-comparison/configuration-drift.md` | README.md に統合 |
| T025 `docs/04-tool-comparison/workflow-guide.md` | README.md に統合 |

**理由**: Azure Container Apps、azd、Bicep は進化が著しく、個別のリファレンスドキュメントは陳腐化しやすい。各モードの README.md にハンズオン手順を統合することで、メンテナンス性を向上。

### Phase 9 タスク内訳

| カテゴリ | タスク数 | ステータス |
|---------|---------|-----------|
| sample-app-single.bicep 更新 | 3 | ✅ 完了 |
| sample-app-multiple.bicep 更新 | 3 | ✅ 完了 |
| sample-app-labels.bicep 更新 | 3 | ✅ 完了 |
| 検証（手動テスト） | 1 | ✅ 完了 |
| ドキュメント更新 | 2 | ✅ 完了 |

### Phase 3.5 タスク内訳

| カテゴリ | タスク数 | ステータス |
|---------|---------|-----------|
| Shared Layer 更新 | 5 | ✅ 完了 |
| Environment Layer 更新 | 4 | ✅ 完了 |
| Container App Single | 4 | ✅ 完了 |
| Container App Multiple | 4 | ✅ 完了 |
| Container App Labels | 4 | ✅ 完了 |
| azure.yaml | 1 | ✅ 完了 |

---

## Notes

- [P] タスク = 異なるファイル、依存関係なし
- [US1] ラベルはユーザーストーリー 1 に属するタスク
- [FR-018] [FR-019] ラベルはゼロダウンタイムデプロイ設定に関するタスク
- 各チェックポイントで手動テストを実施
- `azd` コマンドの what-if オプションを活用してデプロイ前に確認
- Bicep の構文エラーは `az bicep build` で事前にチェック
- **リソースグループ分離のテスト**: `azd up` 後に Azure Portal で 2 つのリソースグループが存在することを確認
- **ゼロダウンタイムのテスト**: 監視スクリプト実行中に `azd deploy` を実行し、ステータスコード 000 の発生がほぼゼロであることを確認
