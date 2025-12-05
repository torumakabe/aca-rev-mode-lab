// Azure Container Registry モジュール
// 全環境で共有するコンテナレジストリ

targetScope = 'resourceGroup'

// =====================================================
// パラメータ
// =====================================================

@description('リソースのデプロイ先リージョン')
param location string = resourceGroup().location

@description('Azure Container Registry 名（グローバルで一意）')
@minLength(5)
@maxLength(50)
param acrName string

@description('ACR の SKU')
@allowed(['Basic', 'Standard', 'Premium'])
param sku string = 'Basic'

@description('リソースに付与するタグ')
param tags object = {}

// =====================================================
// リソース
// =====================================================

resource containerRegistry 'Microsoft.ContainerRegistry/registries@2023-11-01-preview' = {
  name: acrName
  location: location
  tags: tags
  sku: {
    name: sku
  }
  properties: {
    adminUserEnabled: false // セキュリティのため無効化（マネージド ID を使用）
    anonymousPullEnabled: false
    dataEndpointEnabled: false
    policies: {
      retentionPolicy: {
        status: 'disabled' // Basic SKU では利用不可
      }
      trustPolicy: {
        status: 'disabled'
      }
    }
    publicNetworkAccess: 'Enabled' // ラボ目的のため有効（VNet 統合はスコープ外）
  }
}

// =====================================================
// 出力
// =====================================================

output acrName string = containerRegistry.name
output acrLoginServer string = containerRegistry.properties.loginServer
output acrId string = containerRegistry.id
