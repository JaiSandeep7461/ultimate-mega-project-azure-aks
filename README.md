# Ultimate Mega Project – Azure AKS Edition

An end-to-end DevOps demo migrated from AWS to Microsoft Azure. It retains the original toolchain and pipeline pattern: Jenkins, Maven, SonarQube, Trivy, Nexus, Docker, Terraform, and Kubernetes. The Spring Boot banking application is deployed on Azure Kubernetes Service (AKS), with container images in Azure Container Registry (ACR).

> **Validation status:** Source conversion and deployment documentation are included. No Azure resources were created and no live Jenkins pipeline was executed during this repository upload. Terraform CLI was unavailable in the upload environment, so Terraform validation remains to be run.

## Source code

The complete converted source tree is packaged in **[ultimate-mega-project-source.zip](./ultimate-mega-project-source.zip)**. Download and extract it to work with the project directories. The package excludes the original AWS/EKS architecture image because it would misrepresent the Azure target architecture.

## Architecture

```mermaid
flowchart LR
  Dev[Developer] --> Git[GitHub]
  Git --> CI[Jenkins CI]
  CI --> Maven[Maven build and tests]
  Maven --> Sonar[SonarQube quality gate]
  Sonar --> Trivy[Trivy scans]
  Trivy --> Docker[Docker image]
  Docker --> ACR[Azure Container Registry]
  CI -->|Update image tag| Git
  Git -->|Webhook| CD[Jenkins CD]
  CD --> AKS[Azure Kubernetes Service]
  AKS --> App[Spring Boot BankApp]
  AKS --> DB[MySQL demo workload + Azure Disk PVC]
  TF[Terraform] --> Azure[Resource Group, VNet, ACR, AKS, Log Analytics]
```

| AWS service/concept | Azure replacement |
|---|---|
| EKS | AKS |
| ECR | ACR |
| VPC and subnets | VNet and subnet |
| IAM node image-pull role | AKS kubelet identity with `AcrPull` |
| EBS CSI | Azure Disk CSI / `managed-csi` |
| AWS CLI and EKS credentials | Azure CLI and `az aks get-credentials` |
| CloudWatch logs | Log Analytics via AKS monitoring add-on |

## Deployment guide

### 1. Prerequisites

Azure subscription, Azure CLI, Terraform 1.6+, kubectl, Docker, Git, and a Jenkins Linux agent with Maven 3, Azure CLI, kubectl, Docker, Trivy, and Sonar Scanner. Jenkins must be able to reach the AKS API endpoint. SonarQube and Nexus must be configured.

The Terraform sample defaults to **Central India**. Confirm AKS availability, VM SKU availability, and your subscription quota before provisioning.

### 2. Provision Azure infrastructure

Extract the source package, then run:

```bash
az login
az account set --subscription <SUBSCRIPTION_ID>
cd Mega-Project-Terraform-main/Mega-Project-Terraform-main
cp terraform.tfvars.example terraform.tfvars
```

Edit `terraform.tfvars`: set your subscription ID and a globally unique, lowercase ACR name (5–50 alphanumeric characters). The sample resource group is `rg-bankapp-aks`, cluster is `aks-bankapp`, and node size is `Standard_D2s_v5`.

To let the Jenkins service principal push to ACR and deploy to AKS, set `jenkins_service_principal_object_id` to the **service principal object ID**, not its client/application ID. Terraform then assigns `AcrPush` to ACR and `Azure Kubernetes Service Cluster Admin Role` to AKS. This is broad access for a learning project; use least-privilege RBAC in production.

```bash
terraform init
terraform fmt -recursive
terraform validate
terraform plan
terraform apply
terraform output
az aks get-credentials --resource-group rg-bankapp-aks --name aks-bankapp --overwrite-existing
kubectl get nodes
kubectl get storageclass
```

Terraform provisions a resource group, VNet/subnet, Log Analytics workspace, ACR, AKS, and role assignments. AKS pulls from ACR using its kubelet identity; registry admin credentials are not enabled.

### 3. Configure Jenkins credentials

Create these credentials with the exact IDs below:

| ID | Jenkins credential type | Content |
|---|---|---|
| `azure-sp` | Username with password | Entra service-principal client ID / client secret |
| `azure-tenant-id` | Secret text | Tenant ID |
| `azure-subscription-id` | Secret text | Subscription ID |
| `github-https` | Username with password | GitHub username and PAT with repository Contents read/write |
| `mysql-root-password` | Secret text | Strong demo MySQL password |
| `sonar-token` | Secret text / supported Sonar credential | SonarQube token |

Set Jenkins global environment variable `ACR_NAME` to the ACR name from `terraform.tfvars`. Configure Maven tool `maven3`, SonarQube server `sonar`, and Maven settings file `devopsshack`, or update the Jenkinsfile names to match your controller. The agent needs an active Docker daemon.

### 4. Configure the CI job

Create a Jenkins Pipeline job using the extracted repository source, configure Git SCM to this GitHub repository and the `main` branch, and set Script Path to `Jenkinsfile`.

CI stages: checkout, Maven compile/test, Trivy filesystem scan, SonarQube analysis and quality gate, Nexus publish, Docker build, Trivy image scan, push to ACR, and update the Kubernetes manifest with the new image tag. The PAT in `github-https` is used to commit that image-tag change back to `main`.

### 5. Configure the CD job

Create a second Jenkins Pipeline job against the same repository and branch, with Script Path `Jenkinsfile.cd`. Enable the GitHub push hook trigger and configure your GitHub webhook to `https://<JENKINS_URL>/github-webhook/`. Add the Azure credentials and `mysql-root-password` credential.

The CD pipeline obtains AKS admin credentials, creates/updates the `mysql-secret` from Jenkins Credentials, applies the app and database manifests plus HPA, and waits for the Deployments to roll out.

### 6. Verify

```bash
kubectl get pods,svc,hpa -n webapps -o wide
kubectl rollout status deployment/mysql -n webapps
kubectl rollout status deployment/bankapp -n webapps
kubectl logs deployment/bankapp -n webapps --tail=100
kubectl port-forward -n webapps svc/bankapp-service 8080:80
```

Open `http://localhost:8080/login` while port-forwarding is running. The service is ClusterIP; port-forwarding is only a quick local test.

## Security and operational notes

- The committed MySQL password was removed from Kubernetes YAML. CD creates the Kubernetes Secret using a Jenkins secret credential. Spring datasource settings are environment-driven.
- Base64 is not encryption. Use Key Vault integration, encryption-at-rest controls, and appropriate secret rotation for production.
- MySQL runs as a single demo workload in AKS with a PVC. This is not a production-grade or highly available database design. Prefer Azure Database for MySQL or another managed database for production.
- Terraform state, `terraform.tfvars`, credentials, PATs, certificates, and private keys must never be committed. Rotate secrets that may have been exposed in earlier versions.
- Trivy is configured to fail on HIGH/CRITICAL findings. Resolve findings rather than disabling the scans.
- Optional ingress and cert-manager manifests are examples only. Configure a real DNS name and ACME email before using them.
- No license was supplied with the original project.

## Troubleshooting

- **ImagePullBackOff:** verify the manifest image/tag, ACR repository, and AKS kubelet `AcrPull` assignment.
- **Jenkins Azure login failure:** verify credential IDs, secret expiry, tenant, subscription, and role assignments.
- **Pods Pending:** inspect `kubectl describe pod`, node capacity, quota, and PVC events.
- **MySQL unavailable:** inspect MySQL pod logs, PVC status, and whether `mysql-secret` exists.
- **HPA metrics unavailable:** verify Metrics Server and container resource requests.

## Cleanup

This deletes the resource group and all resources created inside it:

```bash
az group delete --name rg-bankapp-aks --yes --no-wait
```
