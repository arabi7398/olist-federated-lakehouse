variable "resource_group_name" {
  type        = string
  description = "Name of the Azure Resource Group"
  default     = "rg-olist-lakehouse"
}

variable "location" {
  type        = string
  description = "Azure Region"
  default     = "eastus"
}
