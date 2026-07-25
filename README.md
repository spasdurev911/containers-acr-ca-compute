# Azure Container Apps (ACR → Container Apps)

Practical project demonstrating serverless container hosting on Azure. Built **portal-first**, then made repeatable with **Bicep (IaC)** for one-click redeployment.

---

## 🏗️ Architecture

./docs/architecture.png

**Flow:** Azure Container Registry (ACR) → Container Apps Environment → Container App (external HTTPS ingress) → Users, with a Log Analytics Workspace attached to the environment for logs.

| Component | Role (apartment analogy) |
|---|---|
| **Azure Container Registry (ACR)** | The pantry – stores the private container image |
| **Container Apps Environment** | The apartment building – shared secure boundary/network |
| **Container App** | The apartment – the running app with ingress + scaling |
| **Log Analytics Workspace** | The security camera / logbook – records everything |

---

## 🚀 What this deploys

- **ACR** (Basic SKU) with admin user enabled (lab convenience)
- **Log Analytics Workspace** for container logs
- **Container Apps Environment** wired to Log Analytics
- **Container App** with:
  - **External HTTPS ingress** (free managed TLS) on **port 80**
  - **HTTP scale rule** – scale-to-zero (`min=0`) up to `max=5` replicas via KEDA

---

## 🧰 Deploy with Bicep

```bash
# 1. Create the resource group
az group create -n rg-containers-lab -l westeurope

# 2. Deploy the template
az deployment group create -g rg-containers-lab -f bicep/main.bicep

# 3. Grab the app URL from the outputs
az deployment group show -g rg-containers-lab -n main \
  --query properties.outputs.appUrl.value -o tsv
```

> Test the URL with **https://** – Container Apps gives HTTPS out of the box (unlike ACI, which is HTTP-only).

### 🧹 Cleanup (avoid ongoing charges)

```bash
az group delete -n rg-containers-lab --yes --no-wait
```

---

## 📸 Screenshots (proof of build)

**1. Image built & pushed to ACR** — private registry holds `sample-web:v1`.
./screenshots/built-pushed-image-acr.png

**2. Container App deployed & running in the environment** — app live in `cae-containers-lab`.
./screenshots/app-deployed-running-cae.png

**3. Free HTTPS ingress works** — app reachable over `https://` (the ACI → Container Apps upgrade).
./screenshots/https-ingress-works.png

**4. App alive & serving browser requests** — access logs captured in Log Analytics (`ContainerAppConsoleLogs`).
./screenshots/webapp-alive-and-serving-browser.png

**5. Scale-to-zero configured** — `min=0`, `max=5`, KEDA HTTP scale rule.
./screenshots/scaling-to-zero-configured.png

**6. Revisions** — immutable snapshot model enabling blue/green traffic splitting.
./screenshots/revisions.png

---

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