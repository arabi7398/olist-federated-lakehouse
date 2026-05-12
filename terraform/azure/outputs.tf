output "public_ip_address" {
  value       = azurerm_linux_virtual_machine.vm.public_ip_address
  description = "The public IP address of the Olist Lakehouse VM."
}

output "ssh_command" {
  value       = "ssh azureuser@${azurerm_linux_virtual_machine.vm.public_ip_address}"
  description = "Command to SSH into the VM."
}

output "grafana_url" {
  value       = "http://${azurerm_linux_virtual_machine.vm.public_ip_address}:3000"
  description = "URL to access the Grafana Dashboard."
}

output "airflow_url" {
  value       = "http://${azurerm_linux_virtual_machine.vm.public_ip_address}:8080"
  description = "URL to access the Airflow UI."
}
