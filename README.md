# 🚀 LearningSteps Evolution: Cloud-Native DevSecOps Architecture

[![Build, Scan, and Deploy to AKS](https://github.com/alexap120/learningsteps-devsecops-azure/actions/workflows/devsecops-pipeline.yml/badge.svg)](https://github.com/alexap120/learningsteps-devsecops-azure/actions/workflows/devsecops-pipeline.yml)
![Terraform](https://img.shields.io/badge/IaC-Terraform-623CE4?logo=terraform)
![Azure](https://img.shields.io/badge/Cloud-Azure-0089D6?logo=microsoftazure)
![Kubernetes](https://img.shields.io/badge/Orchestration-AKS-326CE5?logo=kubernetes)
![DevSecOps](https://img.shields.io/badge/Security-Trivy-2496ED?logo=aquasec)

An automated, self-healing, and secure cloud-native deployment pipeline for the **LearningSteps FastAPI** application on **Azure Kubernetes Service (AKS)**, fully provisioned via Infrastructure as Code (**Terraform**) and protected by an automated **DevSecOps CI/CD pipeline**.

---

## 📐 Architecture Overview

```mermaid
graph TD
    Developer[Developer Push] -->|Git Commit| GHA[GitHub Actions Workflow]

    subgraph CI/CD Pipeline & DevSecOps
        GHA --> Lint[Python Flake8 Linting]
        Lint --> IaCScan[Trivy IaC Static Analysis]
        IaCScan --> DockerBuild[Docker Image Build]
        DockerBuild --> VulnScan[Trivy Container CVE Scan]
        VulnScan --> ACRPush[Push to Azure Container Registry]
    end

    subgraph Azure Cloud Infrastructure
        ACRPush -->|Image Artifact| ACR[Azure Container Registry]
        GHA -->|Kubectl Apply| AKS[Azure Kubernetes Service Cluster]

        subgraph Virtual Network - VNET
            AKS --> SubnetAKS[AKS Subnet]
            SubnetAKS --> Pod1[FastAPI Pod 1]
            SubnetAKS --> Pod2[FastAPI Pod 2+]
            Pod1 --> LoadBalancer[Azure LoadBalancer / Ingress]
            Pod2 --> LoadBalancer

            SubnetDB[PostgreSQL Subnet] --> DB[(Azure Database for PostgreSQL)]
            SubnetAKS -->|Database Connectivity| SubnetDB
        end
    end

    LoadBalancer -->|Public API Traffic| Client[External Clients / Endpoints]
```

## 🛠️ Technology Stack

| Category | Tools / Technologies Used |
|---|---|
| Application Layer | Python 3.11, FastAPI, Uvicorn |
| Containerization | Docker, OCI Container Images |
| Infrastructure as Code | Terraform (azurerm provider) |
| Cloud Provider | Azure (VNET, AKS, ACR, Azure PostgreSQL Flexible Server) |
| Orchestration | Kubernetes (AKS), Horizontal Pod Autoscaler (HPA) |
| DevSecOps & CI/CD | GitHub Actions, Trivy (IaC & Container Scanning), Flake8 |

## 🔐 DevSecOps & Security Controls

Security is integrated into every stage of the development lifecycle rather than treated as an afterthought:

- **Python Static Analysis (flake8):** Enforces syntax error prevention (E9, F63, F7, F82) and code style formatting rules before container assembly.
- **Infrastructure as Code (IaC) Scanning:** Every push scans `.tf` configurations and Kubernetes `.yaml` manifests using Trivy for misconfigurations, enforcing strict policy failure thresholds on HIGH and CRITICAL findings.
- **Container Vulnerability Management:** Container images are evaluated for OS-level and package-level CVEs using Trivy prior to registry publication.
- **Kubernetes Hardening:**
  - Containers run with dropped capabilities (`drop: [ALL]`).
  - Non-root execution (`runAsNonRoot: true`, UID 10001).
  - Immutable file system policies (`readOnlyRootFilesystem: true`).
  - Enabled Role-Based Access Control (RBAC) and Azure Network Policies on AKS.

## ⚡ Automated Elasticity & Scaling (HPA)

The API cluster is configured with a Horizontal Pod Autoscaler (`k8s/hpa.yaml`) to maintain service availability during traffic surges:

- **Minimum Replicas:** 2 (ensures baseline redundancy across nodes)
- **Maximum Replicas:** 5 (prevents resource exhaustion and cost blowouts)
- **Scaling Metric:** Scales out when aggregate CPU usage exceeds 70%.

## 📂 Repository Structure

```text
.
├── .github/
│   └── workflows/
│       └── devsecops-pipeline.yml    # CI/CD automation & Trivy security scans
├── infra-terraform/                  # Infrastructure as Code resources
│   ├── main.tf                       # VNET, Subnets, AKS, ACR, and PostgreSQL
│   ├── variables.tf                  # Variable declarations
│   └── outputs.tf                    # Terraform infrastructure outputs
├── k8s/                              # Kubernetes manifests
│   ├── deployment.yaml               # Pod specification & security context
│   ├── service.yaml                  # Azure LoadBalancer configuration
│   ├── secret.yaml                   # Database connection string secrets
│   └── hpa.yaml                      # Horizontal Pod Autoscaler config
├── app/                              # FastAPI application source code
├── Dockerfile                        # Container definition
└── README.md                         # Technical documentation
```

## 🚀 Deployment Instructions

### 1. Provision Infrastructure via Terraform

```bash
cd infra-terraform
terraform init
terraform plan
terraform apply -auto-approve
```

### 2. Configure Local Kubernetes Context

```bash
az aks get-credentials \
  --resource-group rg-learningsteps-prod \
  --name aks-learningsteps-cluster \
  --overwrite-existing
```

### 3. Deploy Kubernetes Manifests

```bash
kubectl apply -f k8s/
```

### 4. Verify Cluster Health & Autoscaler

```bash
kubectl get pods,svc,hpa
```
