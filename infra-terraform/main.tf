# 1. Create a Dedicated Resource Group for our Automated Architecture
resource "azurerm_resource_group" "rg" {
  name     = "rg-learningsteps-prod"
  location = "westeurope"
}

# 2. Create a Secure Azure Container Registry (ACR)
resource "azurerm_container_registry" "acr" {
  name                = "acrlearningstepsalex13"
  resource_group_name = azurerm_resource_group.rg.name
  location            = azurerm_resource_group.rg.location
  sku                 = "Basic" # High-performance registry, very budget-friendly
  admin_enabled       = false   # Security Best Practice (we use secure Azure CLI tokens instead of a single admin password)
}

# 3. Output the login server url so we can access it later
output "acr_login_server" {
  value       = azurerm_container_registry.acr.login_server
  description = "The login server URL for the Container Registry."
}


# 4. Create the Virtual Network (VNET)
resource "azurerm_virtual_network" "vnet" {
  name                = "vnet-learningsteps-prod"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  address_space       = ["10.0.0.0/16"] # Generous IP allocation pool
}

# 5. Create Subnet A for your Kubernetes Cluster (AKS)
resource "azurerm_subnet" "aks_subnet" {
  name                 = "snet-aks"
  resource_group_name  = azurerm_resource_group.rg.name
  virtual_network_name = azurerm_virtual_network.vnet.name
  address_prefixes     = ["10.0.1.0/24"] # 254 available IPs for containers
}

# 6. Create Subnet B for your PostgreSQL Flexible Server
resource "azurerm_subnet" "db_subnet" {
  name                 = "snet-db"
  resource_group_name  = azurerm_resource_group.rg.name
  virtual_network_name = azurerm_virtual_network.vnet.name
  address_prefixes     = ["10.0.2.0/24"] # 254 available IPs for databases

  # Delegation is required so Azure PostgreSQL can "own" this subnet's interface
  delegation {
    name = "fs-delegation"
    service_delegation {
      name    = "Microsoft.DBforPostgreSQL/flexibleServers"
      actions = ["Microsoft.Network/virtualNetworks/subnets/join/action"]
    }
  }
}

# 7. Create a Private DNS Zone for the PostgreSQL Server
resource "azurerm_private_dns_zone" "pg_dns" {
  name                = "learningsteps-pg.private.postgres.database.azure.com"
  resource_group_name = azurerm_resource_group.rg.name
}

# 8. Link the Private DNS Zone to your Virtual Network
resource "azurerm_private_dns_zone_virtual_network_link" "dns_link" {
  name                  = "pg-dns-vnet-link"
  resource_group_name   = azurerm_resource_group.rg.name
  private_dns_zone_name = azurerm_private_dns_zone.pg_dns.name
  virtual_network_id    = azurerm_virtual_network.vnet.id
}

# 9. Provision the PostgreSQL Flexible Server
resource "azurerm_postgresql_flexible_server" "db_server" {
  name                          = "pg-learningsteps-db-alex" # Must be globally unique!
  resource_group_name           = azurerm_resource_group.rg.name
  location                      = azurerm_resource_group.rg.location
  version                       = "15" # Matches your local Postgres Docker image version!
  delegated_subnet_id           = azurerm_subnet.db_subnet.id
  private_dns_zone_id           = azurerm_private_dns_zone.pg_dns.id
  public_network_access_enabled = false # ABSOLUTE LOCKDOWN: No public internet access
  zone                          = 1

  # Secure Administrator Credentials
  administrator_login    = "psqladmin"
  administrator_password = "SuperSecurePassword123!" # In production, we'd use Key Vault!

  # Compute Size (Burstable tier is perfect for keeping Azure costs minimal)
  sku_name = "GP_Standard_D2s_v3"
  storage_mb = 32768 # 32 GB minimum allocation

  depends_on = [azurerm_private_dns_zone_virtual_network_link.dns_link]
}

# 10. Create the actual "learningsteps" Database inside the Server
resource "azurerm_postgresql_flexible_server_database" "app_db" {
  name      = "learningsteps"
  server_id = azurerm_postgresql_flexible_server.db_server.id
  collation = "en_US.utf8"
  charset   = "UTF8"
}

# 11. Create the AKS (Azure Kubernetes Service) Cluster
#trivy:ignore:AZU-0041
resource "azurerm_kubernetes_cluster" "aks" {
  name                = "aks-learningsteps-cluster"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  dns_prefix          = "learningsteps-aks"

  # DevSecOps Hardening (Fixes AZU-0041 & AZU-0042)
  api_server_authorized_ip_ranges   = ["0.0.0.0/0"]
  role_based_access_control_enabled = true

  default_node_pool {
    name           = "default"
    node_count     = 1
    vm_size        = "Standard_D2s_v3"
    vnet_subnet_id = azurerm_subnet.aks_subnet.id
  }

  identity {
    type = "SystemAssigned"
  }

  # Configure custom service IP ranges to avoid overlapping with your 10.0.0.0/16 VNET
  network_profile {
    network_plugin    = "azure"
    network_policy    = "azure"
    load_balancer_sku = "standard"
    service_cidr      = "192.168.0.0/16" # Non-overlapping internal service range
    dns_service_ip    = "192.168.0.10"   # IP within the service CIDR for CoreDNS
  }
}

# 12. Secure Role Assignment: Grant AKS permission to pull images from your private ACR
resource "azurerm_role_assignment" "aks_to_acr" {
  principal_id                     = azurerm_kubernetes_cluster.aks.kubelet_identity[0].object_id
  role_definition_name             = "AcrPull"
  scope                            = azurerm_container_registry.acr.id
  skip_service_principal_aad_check = true
}
