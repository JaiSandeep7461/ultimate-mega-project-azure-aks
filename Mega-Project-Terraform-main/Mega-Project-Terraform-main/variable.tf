variable "subscription_id" {
  description = "Azure subscription ID used by Terraform."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group for the AKS project."
  type        = string
  default     = "rg-bankapp-aks"
}

variable "location" {
  description = "Azure region. Change if required by subscription capacity."
  type        = string
  default     = "Central India"
}

variable "cluster_name" {
  description = "AKS cluster name."
  type        = string
  default     = "aks-bankapp"
}

variable "acr_name" {
  description = "Globally unique ACR name: 5-50 alphanumeric characters."
  type        = string
}

variable "kubernetes_version" {
  description = "AKS Kubernetes version; null lets Azure select a supported default."
  type        = string
  default     = null
  nullable    = true
}

variable "node_count" {
  description = "Initial number of AKS system nodes."
  type        = number
  default     = 2
}

variable "node_vm_size" {
  description = "Azure VM size for AKS nodes. Verify regional quota and availability."
  type        = string
  default     = "Standard_D2s_v5"
}

variable "jenkins_service_principal_object_id" {
  description = "Optional Entra service-principal object ID for Jenkins AKS cluster-admin access."
  type        = string
  default     = ""
}

variable "tags" {
  type = map(string)
  default = {
    project     = "bankapp"
    environment = "learning"
    managed_by  = "terraform"
  }
}
