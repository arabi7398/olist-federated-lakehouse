variable "resource_group_name" {
  type        = string
  description = "Name of the Azure Resource Group"
  default     = "rg-olist-lakehouse"
}

variable "location" {
  type        = string
  description = "Azure Region"
  default     = "uaenorth"
}

variable "admin_username" {
  type        = string
  description = "Administrator username for databases"
  default     = "olistadmin"
}

variable "admin_password" {
  type        = string
  description = "Administrator password for databases"
  default     = "P@ssw0rd1234!" # NOTE: In production, use .tfvars or KeyVault
}

variable "allowed_ip" {
  type        = string
  description = "Your public IP address for NSG rules (CIDR format, e.g. 1.2.3.4/32)"
  default     = "0.0.0.0/0" # OVERRIDE at plan time: -var='allowed_ip=YOUR_IP/32'
}

variable "monthly_budget" {
  type        = number
  description = "Monthly budget in USD for cost alerts"
  default     = 15
}
