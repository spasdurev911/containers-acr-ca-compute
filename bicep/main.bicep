// =========================================================================
// Azure Container Apps (ACR -> Container Apps Environment -> App)
// AZ-104 practice project | Portal-first build, IaC redeploy
// =========================================================================
// Deploys:
//   1. Azure Container Registry (ACR)          -> "the pantry"
//   2. Log Analytics Workspace                 -> "the security camera / logbook"
//   3. Container Apps Environment              -> "the apartment building"
//   4. Container App (external HTTPS ingress)  -> "the apartment"
//
// Deploy (resource-group scope):
//   az group create -n rg-containers-lab -l westeurope
//   az deployment group create -g rg-containers-lab -f main.bicep
// =========================================================================

// ---------- Parameters ----------
@description('Azure region for all resources.')
param location string = resourceGroup().location

@description('Globally-unique ACR name (lowercase letters + numbers only). Add your initials.')
param acrName string = 'acrcontainerslab${uniqueString(resourceGroup().id)}'

@description('Container Apps Environment name.')
param environmentName string = 'cae-containers-lab'

@description('Container App name.')
param containerAppName string = 'ca-sample-web'

@description('Log Analytics workspace name.')
param logAnalyticsName string = 'law-containers-lab'

@description('Full image reference to deploy (build/push this to your ACR first).')
param containerImage string = 'mcr.microsoft.com/azuredocs/aci-helloworld:latest'

@description('Port your app listens on inside the container.')
param targetPort int = 80

@description('Minimum replicas. 0 = scale-to-zero (pay nothing when idle).')
param minReplicas int = 0

@description('Maximum replicas.')
param maxReplicas int = 5

// ---------- 1. Azure Container Registry ----------
resource acr 'Microsoft.ContainerRegistry/registries@2023-07-01' = {
  name: acrName
  location: location
  sku: {
    name: 'Basic' // Exam hook: geo-replication + private link require "Premium"
  }
  properties: {
    adminUserEnabled: true // convenient for labs; use managed identity in production
  }
}

// ---------- 2. Log Analytics Workspace ----------
resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logAnalyticsName
  location: location
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: 30
  }
}

// ---------- 3. Container Apps Environment ("the building") ----------
resource environment 'Microsoft.App/managedEnvironments@2024-03-01' = {
  name: environmentName
  location: location
  properties: {
    appLogsConfiguration: {
      destination: 'log-analytics'
      logAnalyticsConfiguration: {
        customerId: logAnalytics.properties.customerId
        sharedKey: logAnalytics.listKeys().primarySharedKey
      }
    }
  }
}

// ---------- 4. Container App ("the apartment") ----------
resource containerApp 'Microsoft.App/containerApps@2024-03-01' = {
  name: containerAppName
  location: location
  properties: {
    managedEnvironmentId: environment.id
    configuration: {
      ingress: {
        external: true          // public HTTPS URL (front door to the street)
        targetPort: targetPort  // "door number" - must match app's port
        transport: 'auto'
        allowInsecure: false    // free managed TLS = HTTPS out of the box
      }
      registries: [
        {
          server: acr.properties.loginServer
          username: acr.name
          passwordSecretRef: 'acr-password'
        }
      ]
      secrets: [
        {
          name: 'acr-password'
          value: acr.listCredentials().passwords[0].value
        }
      ]
    }
    template: {
      containers: [
        {
          name: 'sample-web'
          image: containerImage
          resources: {
            cpu: json('0.25')
            memory: '0.5Gi'
          }
        }
      ]
      scale: {
        minReplicas: minReplicas // 0 = scale-to-zero (KEDA)
        maxReplicas: maxReplicas
        rules: [
          {
            name: 'http-rule'
            http: {
              metadata: {
                concurrentRequests: '10' // +1 replica per ~10 concurrent requests
              }
            }
          }
        ]
      }
    }
  }
}

// ---------- Outputs ----------
output acrLoginServer string = acr.properties.loginServer
output containerAppFqdn string = containerApp.properties.configuration.ingress.fqdn
output appUrl string = 'https://${containerApp.properties.configuration.ingress.fqdn}'
