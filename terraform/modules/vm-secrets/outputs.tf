output "keys" {
  description = "Sensitive VM credentials and generated secrets including VM SSH private key, VM password."

  sensitive = true

  value = {
    vm_private_key = tls_private_key.vm_key.private_key_pem
    vm_public_key  = tls_private_key.vm_key.public_key_openssh
    vm_password    = random_password.vm_password.result
  }
}

output "vault_keys" {
  description = "Sensitive VM credentials read from Vault, including VM SSH keys and password."

  ephemeral = true

  value = {
    vm_private_key = ephemeral.vault_kv_secret_v2.docker_server.data["private_key"]
    vm_public_key  = ephemeral.vault_kv_secret_v2.docker_server.data["public_key"]
    vm_password    = ephemeral.vault_kv_secret_v2.docker_server.data["password"]
  }
}
