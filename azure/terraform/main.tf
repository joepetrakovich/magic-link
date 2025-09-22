# This Terraform configuration creates a Flex Consumption plan app in Azure Functions 
# with the required Storage account and Blob Storage deployment container.

# Create a random pet to generate a unique resource group name
resource "random_pet" "rg_name" {
  prefix = var.resource_group_name_prefix
}

# Create a resource group
resource "azurerm_resource_group" "example" {
  location = var.resource_group_location
  name     = random_pet.rg_name.id
}

# Random String for unique naming of resources
resource "random_string" "name" {
  length  = 8
  special = false
  upper   = false
  lower   = true
  numeric = false
}

# Create a storage account
resource "azurerm_storage_account" "example" {
  name                     = coalesce(var.sa_name, random_string.name.result)
  resource_group_name      = azurerm_resource_group.example.name
  location                 = azurerm_resource_group.example.location
  account_tier             = var.sa_account_tier
  account_replication_type = var.sa_account_replication_type
}

# Create a storage container
resource "azurerm_storage_container" "example" {
  name                  = "example-flexcontainer"
  storage_account_id    = azurerm_storage_account.example.id
  container_access_type = "private"
}

# Create a Log Analytics workspace for Application Insights
resource "azurerm_log_analytics_workspace" "example" {
  name                = coalesce(var.ws_name, random_string.name.result)
  location            = azurerm_resource_group.example.location
  resource_group_name = azurerm_resource_group.example.name
  sku                 = "PerGB2018"
  retention_in_days   = 30
}

# Create an Application Insights instance for monitoring
resource "azurerm_application_insights" "example" {
  name                = coalesce(var.ai_name, random_string.name.result)
  location            = azurerm_resource_group.example.location
  resource_group_name = azurerm_resource_group.example.name
  application_type    = "web"
  workspace_id = azurerm_log_analytics_workspace.example.id
}

# Create a service plan
resource "azurerm_service_plan" "example" {
  name                = coalesce(var.asp_name, random_string.name.result)
  resource_group_name = azurerm_resource_group.example.name
  location            = azurerm_resource_group.example.location
  sku_name            = "FC1"
  os_type             = "Linux"
}

# Create a function app
resource "azurerm_function_app_flex_consumption" "example" {
  name                = coalesce(var.fa_name, random_string.name.result)
  resource_group_name = azurerm_resource_group.example.name
  location            = azurerm_resource_group.example.location
  service_plan_id     = azurerm_service_plan.example.id

  storage_container_type      = "blobContainer"
  storage_container_endpoint  = "${azurerm_storage_account.example.primary_blob_endpoint}${azurerm_storage_container.example.name}"
  storage_authentication_type = "StorageAccountConnectionString"
  storage_access_key          = azurerm_storage_account.example.primary_access_key
  runtime_name                = var.runtime_name
  runtime_version             = var.runtime_version
  maximum_instance_count      = 50
  instance_memory_in_mb       = 2048
  
  site_config {
  }
}

# Create the Communication Service
resource "azurerm_communication_service" "example" {
  name                = var.enable_custom_domain == false ? coalesce(var.acs_name, random_string.name.result) : split(".", var.custom_domain)[0]
  resource_group_name = azurerm_resource_group.example.name
  data_location       = var.data_location
}

# Create the Email Communication Service
resource "azurerm_email_communication_service" "example" {
  name                = var.enable_custom_domain == false ? coalesce(var.aecs_name, random_string.name.result) : split(".", var.custom_domain)[0]
  resource_group_name = azurerm_resource_group.example.name
  data_location       = var.data_location
}

# Create the Email Communication Service Domain
resource "azurerm_email_communication_service_domain" "example" {
  name             = var.enable_custom_domain == false ? "AzureManagedDomain" : var.custom_domain
  email_service_id = azurerm_email_communication_service.example.id

  domain_management = var.enable_custom_domain == false ? "AzureManaged" : "CustomerManaged"
}

# Association of the Email Domain with the Communication Service
resource "azurerm_communication_service_email_domain_association" "email_domain_association" {
  communication_service_id = azurerm_communication_service.example.id
  email_service_domain_id  = azurerm_email_communication_service_domain.example.id
}

# Create Azure Table Storage tables
resource "azurerm_storage_table" "magic_code_table" {
  name                 = "MagicCode"
  storage_account_name = azurerm_storage_account.example.name
}

resource "azurerm_storage_table" "user_table" {
  name                 = "User"
  storage_account_name = azurerm_storage_account.example.name
}



# Email verification (unused and needs updating because we are using .example)

# # Create a TXT record for domain verification in the DNS zone
# resource "azurerm_dns_txt_record" "domain" {
#   count               = 1
#   name                = "@"
#   zone_name           = var.custom_domain
#   resource_group_name = var.custom_domain_rg
#   ttl                 = var.ttl_setting

#   # Add the TXT record for domain verification
#   record {
#     value = element(azurerm_email_communication_service_domain.acsdomain.verification_records[0].domain[*].value, count.index)
#   }

#   # Add record for SPF Verification
#   record {
#     value = element(azurerm_email_communication_service_domain.acsdomain.verification_records[0].spf[*].value, count.index)
#   }

#   # Ensure the ACS Email service & Azure DNS serviec has been deployed before creating these records
#   depends_on = [azurerm_email_communication_service_domain.acsdomain]
# }

# # Create a CNAME record for DKIM verification in the DNS zone
# resource "azurerm_dns_cname_record" "dkim" {
#   count               = 1
#   name                = element(azurerm_email_communication_service_domain.acsdomain.verification_records[0].dkim[*].name, count.index)
#   zone_name           = var.custom_domain
#   resource_group_name = var.custom_domain_rg
#   ttl                 = element(azurerm_email_communication_service_domain.acsdomain.verification_records[0].dkim[*].ttl, count.index)
#   record              = element(azurerm_email_communication_service_domain.acsdomain.verification_records[0].dkim[*].value, count.index)

#   # Ensure the ACS Email service & Azure DNS serviec has been deployed before creating these records
#   depends_on = [azurerm_email_communication_service_domain.acsdomain]
# }

# # Create a CNAME record for DKIM2 verification in the DNS zone
# resource "azurerm_dns_cname_record" "dkim2" {
#   count               = 1
#   name                = element(azurerm_email_communication_service_domain.acsdomain.verification_records[0].dkim2[*].name, count.index)
#   zone_name           = var.custom_domain
#   resource_group_name = var.custom_domain_rg
#   ttl                 = element(azurerm_email_communication_service_domain.acsdomain.verification_records[0].dkim2[*].ttl, count.index)
#   record              = element(azurerm_email_communication_service_domain.acsdomain.verification_records[0].dkim2[*].value, count.index)

#   # Ensure the ACS Email service & Azure DNS serviec has been deployed before creating these records
#   depends_on = [azurerm_email_communication_service_domain.acsdomain]
# }

# # Initiate Domain Verification
# # API: https://learn.microsoft.com/en-us/rest/api/communication/resourcemanager/domains/initiate-verification?view=rest-communication-resourcemanager-2023-03-31&tabs=HTTP
# resource "azapi_resource_action" "validate_domain" {
#   count       = 1
#   type        = "Microsoft.Communication/emailServices/domains@2023-03-31"
#   action      = "initiateVerification"
#   resource_id = azurerm_email_communication_service_domain.acsdomain.id

#   body = {
#     verificationType = "Domain" # or use "SPF", "DKIM", "DMARC", "DKIM2" as needed
#   }
#   depends_on = [azurerm_dns_txt_record.domain]
# }

# # Initiate SPF Verification
# # API: https://learn.microsoft.com/en-us/rest/api/communication/resourcemanager/domains/initiate-verification?view=rest-communication-resourcemanager-2023-03-31&tabs=HTTP
# resource "azapi_resource_action" "validate_spf" {
#   count       = 1
#   type        = "Microsoft.Communication/emailServices/domains@2023-03-31"
#   action      = "initiateVerification"
#   resource_id = azurerm_email_communication_service_domain.acsdomain.id

#   body = {
#     verificationType = "SPF" # or use "SPF", "DKIM", "DMARC", "DKIM2" as needed
#   }
#   depends_on = [azapi_resource_action.validate_domain]
# }

# # Initiate DKIM Verification
# # API: https://learn.microsoft.com/en-us/rest/api/communication/resourcemanager/domains/initiate-verification?view=rest-communication-resourcemanager-2023-03-31&tabs=HTTP
# resource "azapi_resource_action" "validate_dkim" {
#   count       = 1
#   type        = "Microsoft.Communication/emailServices/domains@2023-03-31"
#   action      = "initiateVerification"
#   resource_id = azurerm_email_communication_service_domain.acsdomain.id

#   body = {
#     verificationType = "DKIM" # or use "SPF", "DKIM", "DMARC", "DKIM2" as needed
#   }
#   depends_on = [azapi_resource_action.validate_spf]
# }

# # Initiate DKIM2 Verification
# # API: https://learn.microsoft.com/en-us/rest/api/communication/resourcemanager/domains/initiate-verification?view=rest-communication-resourcemanager-2023-03-31&tabs=HTTP
# resource "azapi_resource_action" "validate_dkim2" {
#   count       = 1
#   type        = "Microsoft.Communication/emailServices/domains@2023-03-31"
#   action      = "initiateVerification"
#   resource_id = azurerm_email_communication_service_domain.acsdomain.id

#   body = {
#     verificationType = "DKIM2" # or use "SPF", "DKIM", "DMARC", "DKIM2" as needed
#   }
#   depends_on = [azapi_resource_action.validate_dkim]
# }

# # Association of the Email Domain with the Communication Service
# resource "azurerm_communication_service_email_domain_association" "email_domain_association" {
#   communication_service_id = azurerm_communication_service.acs.id
#   email_service_domain_id  = azurerm_email_communication_service_domain.acsdomain.id
#   depends_on               = [azapi_resource_action.validate_dkim2]
# }