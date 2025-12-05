// 環境固有リソース（environment レイヤー）
// Container Apps Environment のみをプロビジョニング
// Container Apps は azd deploy で作成（Revision-based deployment strategy）
// subscription スコープでリソースグループを動的に作成

targetScope = 'subscription'

// =====================================================
// パラメータ
// =====================================================

@description('リソースのデプロイ先リージョン')
param location string

@description('プロジェクト名（azure.yaml の name）')
param projectName string

@description('環境名（dev, staging, prod 等）')
param environmentName string

@description('リソースに付与するタグ')
param tags object = {}

// =====================================================
// 変数
// =====================================================

var abbrs = loadJsonContent('../abbreviations.json')

// 環境リソースグループ名
var environmentResourceGroupName = 'rg-${projectName}-${environmentName}'

// 共有リソースグループ名（環境に依存しない）
var sharedResourceGroupName = 'rg-${projectName}-shared'

// Container Apps Environment 名
var acaEnvName = '${abbrs.appManagedEnvironments}${environmentName}'

// Log Analytics Workspace 名
var logAnalyticsName = '${abbrs.operationalInsightsWorkspaces}${environmentName}'

// タグにプロジェクト情報を追加
var resourceTags = union(tags, {
  'azd-env-name': environmentName
})

// =====================================================
// リソースグループ
// =====================================================

resource environmentRg 'Microsoft.Resources/resourceGroups@2021-04-01' = {
  name: environmentResourceGroupName
  location: location
  tags: resourceTags
}

// =====================================================
// モジュール
// =====================================================

// Container Apps Environment + Log Analytics
module acaEnv 'aca-env.bicep' = {
  name: 'aca-environment-deployment'
  scope: environmentRg
  params: {
    location: location
    environmentName: acaEnvName
    logAnalyticsName: logAnalyticsName
    tags: resourceTags
  }
}

// =====================================================
// 出力 - azd 環境変数として保存される
// Container Apps は azd deploy で作成されるため、ここでは Environment のみ出力
// =====================================================

output AZURE_CONTAINER_APPS_ENVIRONMENT_ID string = acaEnv.outputs.environmentId
output AZURE_CONTAINER_APPS_ENVIRONMENT_NAME string = acaEnv.outputs.environmentName
output AZURE_LOG_ANALYTICS_WORKSPACE_ID string = acaEnv.outputs.logAnalyticsWorkspaceId
output AZURE_RESOURCE_GROUP_NAME string = environmentRg.name
output SHARED_RESOURCE_GROUP_NAME string = sharedResourceGroupName
