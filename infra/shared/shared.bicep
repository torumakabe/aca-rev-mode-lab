// 共有リソース（shared レイヤー）
// Azure Container Registry を全環境で共有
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

// 共有リソースグループ名（環境に依存しない）
var sharedResourceGroupName = 'rg-${projectName}-shared'

// リソース用の一意トークン（subscription レベルで生成、環境に依存しない）
var resourceToken = toLower(uniqueString(subscription().id, sharedResourceGroupName, location))

// ACR 名（グローバルで一意）
var acrName = '${abbrs.containerRegistryRegistries}${resourceToken}'

// タグにプロジェクト情報を追加
var resourceTags = union(tags, {
  'azd-env-name': environmentName
})

// =====================================================
// リソースグループ
// =====================================================

resource sharedRg 'Microsoft.Resources/resourceGroups@2021-04-01' = {
  name: sharedResourceGroupName
  location: location
  tags: resourceTags
}

// =====================================================
// モジュール
// =====================================================

module acr 'acr.bicep' = {
  name: 'acr-deployment'
  scope: sharedRg
  params: {
    location: location
    acrName: acrName
    tags: resourceTags
  }
}

// =====================================================
// 出力 - azd 環境変数として保存される
// =====================================================

output AZURE_CONTAINER_REGISTRY_NAME string = acr.outputs.acrName
output AZURE_CONTAINER_REGISTRY_ENDPOINT string = acr.outputs.acrLoginServer
output AZURE_CONTAINER_REGISTRY_ID string = acr.outputs.acrId
output SHARED_RESOURCE_GROUP_NAME string = sharedRg.name
