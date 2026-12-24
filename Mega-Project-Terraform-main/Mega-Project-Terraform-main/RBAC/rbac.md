# AKS and Jenkins access (Azure RBAC)

This Azure version does not need the EKS/IAM service-account setup. Terraform can assign the Azure role **Azure Kubernetes Service Cluster Admin Role** to the Jenkins service principal when `jenkins_service_principal_object_id` is supplied.

- Use the service principal **application/client ID** and client secret for Jenkins' Azure login.
- Use the service principal **object ID** in `terraform.tfvars` for the role assignment. These are different IDs.
- Scope is limited to this AKS cluster. For production, prefer namespace-scoped Kubernetes RBAC and a least-privilege deployment identity rather than cluster-admin.
- AKS kubelet identity receives `AcrPull` on the ACR through Terraform; do not put registry credentials in Kubernetes manifests.

Verify the Jenkins identity has access after login:

```bash
az aks get-credentials --resource-group rg-bankapp-aks --name aks-bankapp --overwrite-existing
kubectl auth can-i apply deployments -n webapps
kubectl auth can-i get pods -n webapps
```
