variable "vault_ssh_mount" {
  description = "Vault mount containing SSH secrets"
  type        = string
}
variable "vault_ssh_secret_name" {
  description = "Vault secret name for the Docker server"
  type        = string
}