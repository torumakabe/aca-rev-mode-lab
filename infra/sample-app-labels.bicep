// Sample App Labels - Revision-based deployment
// azd deploy で Container App を作成・更新
// Labels モード: Deployment labels によるリビジョン管理
// 参考: https://learn.microsoft.com/en-us/azure/container-apps/deployment-labels

targetScope = 'resourceGroup'

// =====================================================
// パラメータ（azd から自動的に渡される）
// =====================================================

@minLength(1)
@maxLength(64)
@description('環境名')
param environmentName string

@minLength(1)
@description('リソースのデプロイ先リージョン')
param location string

@description('Container Apps Environment ID')
param containerAppsEnvironmentId string

@description('Azure Container Registry のログインサーバー')
param containerRegistryLoginServer string

@description('Azure Container Registry 名')
param containerRegistryName string

@description('共有リソースグループ名（ACR が存在）')
param sharedResourceGroupName string

@description('コンテナイメージ名（azd deploy 時に自動設定）')
param imageName string

@description('新しいリビジョンに割り当てるラベル（Labels モードで必須）')
param targetLabel string = 'prod'

// =====================================================
// 変数
// =====================================================

var abbrs = loadJsonContent('./abbreviations.json')
var resourceToken = toLower(uniqueString(subscription().id, environmentName, location))
// 基本タグ（すべてのリソースに適用）
var baseTags = {
  'azd-env-name': environmentName
}

// サービスタグ（azd がターゲットリソースを識別するため、Container App にのみ適用）
var tags = union(baseTags, {
  'azd-service-name': 'sample-app-labels'
})

// Container App 名
var containerAppName = '${abbrs.appContainerApps}labels-${resourceToken}'

// =====================================================
// ユーザー割り当てマネージド ID
// =====================================================

resource managedIdentity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: 'id-${containerAppName}'
  location: location
  tags: baseTags
}

// =====================================================
// クロスリソースグループ ACR ロール割り当て
// =====================================================

module acrRoleAssignment 'acr-role-assignment.bicep' = {
  name: 'acr-role-assignment-labels'
  scope: resourceGroup(sharedResourceGroupName)
  params: {
    containerRegistryName: containerRegistryName
    roleAssignmentName: guid(containerAppName, managedIdentity.id, 'acrpull')
    principalId: managedIdentity.properties.principalId
  }
}

// =====================================================
// Container App
// =====================================================

resource containerApp 'Microsoft.App/containerApps@2024-10-02-preview' = {
  name: containerAppName
  location: location
  tags: tags
  identity: {
    type: 'UserAssigned'
    userAssignedIdentities: {
      '${managedIdentity.id}': {}
    }
  }
  properties: {
    managedEnvironmentId: containerAppsEnvironmentId
    configuration: {
      activeRevisionsMode: 'Labels' // Deployment labels モード
      targetLabel: targetLabel // 新しいリビジョンに割り当てるラベル
      ingress: {
        external: true
        targetPort: 8080
        transport: 'http'
        allowInsecure: false
        traffic: [
          {
            label: targetLabel
            latestRevision: true
            weight: 100
          }
        ]
      }
      registries: [
        {
          server: containerRegistryLoginServer
          identity: managedIdentity.id
        }
      ]
    }
    template: {
      containers: [
        {
          name: 'main'
          image: imageName
          resources: {
            cpu: json('0.25')
            memory: '0.5Gi'
          }
          env: [
            {
              name: 'REVISION_MODE'
              value: 'Labels'
            }
          ]
          probes: [
            {
              type: 'Startup'
              httpGet: {
                path: '/health'
                port: 8080
              }
              initialDelaySeconds: 0
              periodSeconds: 1
              failureThreshold: 30
            }
            {
              type: 'Readiness'
              httpGet: {
                path: '/health'
                port: 8080
              }
              initialDelaySeconds: 0
              periodSeconds: 5
            }
            {
              type: 'Liveness'
              httpGet: {
                path: '/health'
                port: 8080
              }
              initialDelaySeconds: 5
              periodSeconds: 10
            }
          ]
        }
      ]
      scale: {
        minReplicas: 1
        maxReplicas: 3
        rules: [
          {
            name: 'http-scaling'
            http: {
              metadata: {
                concurrentRequests: '10'
              }
            }
          }
        ]
      }
    }
  }
  dependsOn: [
    acrRoleAssignment
  ]
}

// =====================================================
// 出力
// =====================================================

output SERVICE_SAMPLE_APP_LABELS_NAME string = containerApp.name
output SERVICE_SAMPLE_APP_LABELS_URI string = 'https://${containerApp.properties.configuration.ingress.fqdn}'
