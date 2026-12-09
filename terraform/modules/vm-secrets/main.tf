resource "tls_private_key" "vm_key" {
  algorithm = "RSA"
  rsa_bits  = 2048
}

resource "random_password" "vm_password" {
  length           = 16
  override_special = "_%@"
  special          = true
}

ephemeral "vault_kv_secret_v2" "docker_server" {
  mount = var.vault_ssh_mount
  name  = var.vault_ssh_secret_name
}
