terraform {
  required_version = ">= 1.6.0"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
  }
}

provider "azurerm" {
  features {}
  subscription_id = var.subscription_id
}

resource "azurerm_resource_group" "bankapp" {
  name     = var.resource_group_name
  location = var.location
  tags     = var.tags
}

resource "azurerm_virtual_network" "bankapp" {
  name                = "${var.cluster_name}-vnet"
  address_space       = ["10.0.0.0/16"]
  location            = azurerm_resource_group.bankapp.location
  resource_group_name = azurerm_resource_group.bankapp.name
  tags                = var.tags
}

resource "azurerm_subnet" "aks" {
  name                 = "aks-subnet"
  resource_group_name  = azurerm_resource_group.bankapp.name
  virtual_network_name = azurerm_virtual_network.bankapp.name
  address_prefixes     = ["10.0.0.0/22"]
}

resource "azurerm_log_analytics_workspace" "aks" {
  name                = "${var.cluster_name}-logs"
  location            = azurerm_resource_group.bankapp.location
  resource_group_name = azurerm_resource_group.bankapp.name
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = var.tags
}

resource "azurerm_container_registry" "bankapp" {
  name                = var.acr_name
  resource_group_name = azurerm_resource_group.bankapp.name
  location            = azurerm_resource_group.bankapp.location
  sku                 = "Basic"
  admin_enabled       = false
  tags                = var.tags
}

resource "azurerm_kubernetes_cluster" "bankapp" {
  name                = var.cluster_name
  location            = azurerm_resource_group.bankapp.location
  resource_group_name = azurerm_resource_group.bankapp.name
  dns_prefix          = var.cluster_name
  kubernetes_version  = var.kubernetes_version

  default_node_pool {
    name           = "system"
    node_count     = var.node_count
    vm_size        = var.node_vm_size
    vnet_subnet_id = azurerm_subnet.aks.id
    os_disk_size_gb = 64
    type           = "VirtualMachineScaleSets"
  }

  identity {
    type = "SystemAssigned"
  }

  # Azure CNI Overlay keeps pod IPs separate from the VNet subnet.
  network_profile {
    network_plugin      = "azure"
    network_plugin_mode = "overlay"
    network_policy      = "azure"
    load_balancer_sku   = "standard"
    service_cidr        = "172.20.0.0/16"
    dns_service_ip      = "172.20.0.10"
    pod_cidr            = "172.21.0.0/16"
    outbound_type       = "loadBalancer"
  }

  oms_agent {
    log_analytics_workspace_id = azurerm_log_analytics_workspace.aks.id
  }

  role_based_access_control_enabled = true
  tags = var.tags
}

# Allows AKS kubelets to pull private images from ACR without registry passwords.
resource "azurerm_role_assignment" "aks_acr_pull" {
  scope                = azurerm_container_registry.bankapp.id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_kubernetes_cluster.bankapp.kubelet_identity[0].object_id
}

# Optional Jenkins service-principal access. Supply the service principal's
# OBJECT ID (not its application/client ID) in terraform.tfvars.
resource "azurerm_role_assignment" "jenkins_aks_admin" {
  count                = var.jenkins_service_principal_object_id == "" ? 0 : 1
  scope                = azurerm_kubernetes_cluster.bankapp.id
  role_definition_name = "Azure Kubernetes Service Cluster Admin Role"
  principal_id         = var.jenkins_service_principal_object_id
}

# Allows the same Jenkins service principal to push built images to ACR.
resource "azurerm_role_assignment" "jenkins_acr_push" {
  count                = var.jenkins_service_principal_object_id == "" ? 0 : 1
  scope                = azurerm_container_registry.bankapp.id
  role_definition_name = "AcrPush"
  principal_id         = var.jenkins_service_principal_object_id
}
