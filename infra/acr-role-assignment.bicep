// ACR への AcrPull ロール割り当てモジュール
// Container App から呼び出され、共有リソースグループ内の ACR スコープでロールを割り当て

targetScope = 'resourceGroup'

// =====================================================
// パラメータ
// =====================================================

@description('Azure Container Registry 名')
param containerRegistryName string

@description('ロール割り当て名（GUID）')
param roleAssignmentName string

@description('マネージド ID のプリンシパル ID')
param principalId string

// =====================================================
// 既存リソース参照
// =====================================================

resource acr 'Microsoft.ContainerRegistry/registries@2023-07-01' existing = {
  name: containerRegistryName
}

// =====================================================
// ロール割り当て
// =====================================================

resource acrPullRoleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: roleAssignmentName
  scope: acr
  properties: {
    principalId: principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      '7f951dda-4ed3-4680-a7ca-43fe172d538d'
    ) // AcrPull
  }
}
