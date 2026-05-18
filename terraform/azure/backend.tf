# Remote State Backend
# State storage is deployed to 'uaenorth' to comply with the Azure for Students policy:
# "Allowed resource deployment regions"
#
# BOOTSTRAP: Run these commands ONCE before `terraform init`:
#   az group create -n rg-olist-tfstate-uaenorth -l uaenorth
#   az storage account create -n olisttfstate2026 -g rg-olist-tfstate-uaenorth -l uaenorth --sku Standard_LRS
#   az storage container create -n tfstate --account-name olisttfstate2026

terraform {
  backend "azurerm" {
    resource_group_name  = "rg-olist-tfstate-uaenorth"
    storage_account_name = "olisttfstate2026"
    container_name       = "tfstate"
    key                  = "olist-lakehouse.tfstate"
  }
}
