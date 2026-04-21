# main.tf
terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
    null = {
      source  = "hashicorp/null"
      version = "~> 3.0"
    }
  }
}

provider "azurerm" {
  features {}
}

# VARIÁVEIS - personalize conforme preferir
variable "region" {
  default = "eastus"
}
variable "cosmos_account_name" {
  default = "cosmos-db-organico"
}
variable "storage_account_name" {
  default = "organicofunctionapp1234"
}
variable "appinsights_name" {
  default = "OrganicoFunctionApp"
}

# GRUPO DE RECURSOS
resource "azurerm_resource_group" "main" {
  name     = "curso-azure-functions"
  location = var.region
}

# COSMOS DB ACCOUNT (NoSQL, Serverless)
resource "azurerm_cosmosdb_account" "main" {
  name                = var.cosmos_account_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  offer_type          = "Standard"
  kind                = "GlobalDocumentDB"

  free_tier_enabled   = false

  consistency_policy {
    consistency_level = "Session"
  }

  geo_location {
    location          = azurerm_resource_group.main.location
    failover_priority = 0
  }

  capabilities {
    name = "EnableServerless"
  }
}

# COSMOS DB DATABASE
resource "azurerm_cosmosdb_sql_database" "organico" {
  name                = "organico"
  resource_group_name = azurerm_cosmosdb_account.main.resource_group_name
  account_name        = azurerm_cosmosdb_account.main.name
}

# COSMOS DB CONTAINER
resource "azurerm_cosmosdb_sql_container" "carrinho" {
  name                = "Carrinho"
  resource_group_name = azurerm_cosmosdb_account.main.resource_group_name
  account_name        = azurerm_cosmosdb_account.main.name
  database_name       = azurerm_cosmosdb_sql_database.organico.name
  partition_key_paths = ["/id"]       
  throughput          = null       
  indexing_policy {
    indexing_mode = "consistent"

    included_path {
      path = "/*"
    }
  }
}

resource "null_resource" "seed_carrinho" {
  depends_on = [
    azurerm_cosmosdb_sql_container.carrinho
  ]

  triggers = {
    seed_file_hash      = filesha256("${path.module}/cart-seed.json")
    account_name        = azurerm_cosmosdb_account.main.name
    resource_group_name = azurerm_resource_group.main.name
    database_name       = azurerm_cosmosdb_sql_database.organico.name
    container_name      = azurerm_cosmosdb_sql_container.carrinho.name
  }

  provisioner "local-exec" {
    interpreter = ["/bin/bash", "-c"]
    command     = "bash ${path.module}/scripts/seed-cosmos.sh '${self.triggers.account_name}' '${self.triggers.resource_group_name}' '${self.triggers.database_name}' '${self.triggers.container_name}' '${path.module}/cart-seed.json'"
  }
}

# STORAGE ACCOUNT
resource "azurerm_storage_account" "main" {
  name                     = var.storage_account_name
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  min_tls_version          = "TLS1_2"
  allow_nested_items_to_be_public = false
}

# APPLICATION INSIGHTS
resource "azurerm_application_insights" "main" {
  name                = var.appinsights_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  application_type    = "web"

  lifecycle {
    ignore_changes = [workspace_id]
  }
}

# OUTPUTS PARA VARIÁVEIS DE AMBIENTE
output "CosmosDB_URI" {
  value = azurerm_cosmosdb_account.main.endpoint
}
output "CosmosDB_KEY" {
  value = azurerm_cosmosdb_account.main.primary_key
  sensitive = true
}
output "CosmosDB_CONNECTIONSTRING" {
  value = azurerm_cosmosdb_account.main.primary_sql_connection_string
  sensitive = true
}
output "Storage_Account_Name" {
  value = azurerm_storage_account.main.name
}
output "AppInsights_InstrumentationKey" {
  value = azurerm_application_insights.main.instrumentation_key
  sensitive = true
}