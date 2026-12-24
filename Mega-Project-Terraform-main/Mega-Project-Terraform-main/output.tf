output "resource_group_name" {
  value = azurerm_resource_group.bankapp.name
}

output "aks_cluster_name" {
  value = azurerm_kubernetes_cluster.bankapp.name
}

output "aks_cluster_id" {
  value = azurerm_kubernetes_cluster.bankapp.id
}

output "acr_name" {
  value = azurerm_container_registry.bankapp.name
}

output "acr_login_server" {
  value = azurerm_container_registry.bankapp.login_server
}

output "vnet_id" {
  value = azurerm_virtual_network.bankapp.id
}

output "aks_subnet_id" {
  value = azurerm_subnet.aks.id
}
