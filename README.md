# Azure Container Apps (ACR → Container Apps)

Practical project demonstrating serverless container hosting on Azure. Built **portal-first**, then made repeatable with **Bicep (IaC)** for one-click redeployment.

---

##  Architecture

![Architecture diagram](screenshots/architecture.png)

**Flow:** Azure Container Registry (ACR) → Container Apps Environment → Container App (external HTTPS ingress) → Users, with a Log Analytics Workspace attached to the environment for logs.

---

## 🚀 What this deploys

- **ACR** (Basic SKU) with admin user enabled (lab convenience)
- **Log Analytics Workspace** for container logs
- **Container Apps Environment** wired to Log Analytics
- **Container App** with:
  - **External HTTPS ingress** (free managed TLS) on **port 80**
  - **HTTP scale rule** – scale-to-zero (`min=0`) up to `max=5` replicas via KEDA

## 📊 Monitoring (KQL queries)

Run these in the Container App → **Logs** blade:

```kusto
// All page-load requests, newest first
ContainerAppConsoleLogs_CL
| where ContainerAppName_s == "ca-sample-web"
| where Log_s contains "GET"
| project TimeGenerated, Log_s, RevisionName_s
| order by TimeGenerated desc
```

```kusto
// Requests per minute (traffic trend)
ContainerAppConsoleLogs_CL
| where ContainerAppName_s == "ca-sample-web"
| summarize Requests = count() by bin(TimeGenerated, 1m)
| order by TimeGenerated desc
```
