
data "azurerm_client_config" "current" {}

# ============================================================
# KEY VAULT
# ============================================================

resource "azurerm_key_vault" "kv" {
  name                        = var.name
  location                    = var.location
  resource_group_name         = var.resource_group_name
  enabled_for_disk_encryption = true
  tenant_id                   = var.tenant_id

  # Stage 1: false - Access Policy mode
  # Stage 2: true  - Azure RBAC mode
  rbac_authorization_enabled = var.enable_rbac_authorization

  sku_name = "standard"

  network_acls {
    default_action             = "Deny"
    bypass                     = "AzureServices"
    ip_rules                   = var.allowed_ips
    virtual_network_subnet_ids = var.allowed_subnet_ids
  }

  tags = var.tags
}


# ============================================================
# LEGACY ACCESS POLICIES
# Retained in both stages for rollback.
# ============================================================

# Terraform execution identity
resource "azurerm_key_vault_access_policy" "kv_access_terraform" {
  key_vault_id = azurerm_key_vault.kv.id
  tenant_id    = data.azurerm_client_config.current.tenant_id
  object_id    = data.azurerm_client_config.current.object_id

  key_permissions = [
    "Create",
    "Get",
  ]

  secret_permissions = [
    "Set",
    "Get",
    "Delete",
    "Recover",
    "Purge"
  ]
}

# Application identities
resource "azurerm_key_vault_access_policy" "kv_read_access" {
  for_each     = var.read_access_objects
  key_vault_id = azurerm_key_vault.kv.id
  tenant_id    = var.tenant_id
  object_id    = each.value

  key_permissions = [
    "List",
    "Get",
  ]

  secret_permissions = [
    "List",
    "Get"
  ]
}


# ============================================================
# RBAC ROLE ASSIGNMENTS
# Created in Stage 1 and retained in Stage 2.
# ============================================================

# Terraform execution identity - secret management
resource "azurerm_role_assignment" "kv_secrets_officer_terraform" {
  scope                = azurerm_key_vault.kv.id
  role_definition_name = "Key Vault Secrets Officer"
  principal_id         = data.azurerm_client_config.current.object_id
  principal_type       = "ServicePrincipal"
}

# Terraform execution identity - key management
resource "azurerm_role_assignment" "kv_crypto_officer_terraform" {
  scope                = azurerm_key_vault.kv.id
  role_definition_name = "Key Vault Crypto Officer"
  principal_id         = data.azurerm_client_config.current.object_id
  principal_type       = "ServicePrincipal"
}

# Application identities - read key, secret and certificate metadata
resource "azurerm_role_assignment" "kv_reader_read_access" {
  for_each             = var.read_access_objects
  scope                = azurerm_key_vault.kv.id
  role_definition_name = "Key Vault Reader"
  principal_id         = each.value
  principal_type       = "ServicePrincipal"
}

resource "azurerm_role_assignment" "kv_secrets_user_read_access" {
  for_each = {
    for k, v in var.read_access_objects : k => v
    if k != "webapp_service"
  }

  scope                = azurerm_key_vault.kv.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = each.value
  principal_type       = "ServicePrincipal"
}


# ============================================================
# KEY VAULT SECRETS
# ============================================================

resource "azurerm_key_vault_secret" "passed_in_secrets" {
  count        = length(var.secrets)
  name         = keys(var.secrets)[count.index]
  value        = values(var.secrets)[count.index]
  key_vault_id = azurerm_key_vault.kv.id
  tags         = var.tags

  depends_on = [
    azurerm_role_assignment.kv_secrets_officer_terraform,
    azurerm_key_vault_access_policy.kv_access_terraform
  ]
}
