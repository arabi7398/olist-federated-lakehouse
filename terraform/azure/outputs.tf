output "resource_group_name" {
  value = azurerm_resource_group.rg.name
}

output "aks_cluster_name" {
  value = azurerm_kubernetes_cluster.aks.name
}

output "acr_login_server" {
  value = azurerm_container_registry.acr.login_server
}

output "postgres_fqdn" {
  value = azurerm_postgresql_flexible_server.db.fqdn
}

output "eventhub_namespace_name" {
  value = azurerm_eventhub_namespace.eh.name
}

output "adls_storage_account_name" {
  value = azurerm_storage_account.adls.name
}

output "fabric_capacity_id" {
  value = azapi_resource.fabric.id
}

output "get_credentials_command" {
  value = "az aks get-credentials --resource-group ${azurerm_resource_group.rg.name} --name ${azurerm_kubernetes_cluster.aks.name}"
}
