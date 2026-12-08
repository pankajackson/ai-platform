resource "null_resource" "wait_for_cloud_init" {
  depends_on = [
    module.ai_vm
  ]

  triggers = {
    vm         = module.ai_vm.vm_id
    key_sha    = sha256(module.secrets.keys.vm_public_key)
    config_sha = sha256(local.bitbucket_ssh_config)
  }

  connection {
    type        = "ssh"
    host        = var.ipv4_address
    user        = var.vm_user
    private_key = nonsensitive(module.secrets.keys.vm_private_key)
    timeout     = "5m"
  }

  # Ensure SSH directory exists
  provisioner "remote-exec" {
    inline = [
      "cloud-init status --wait",
    ]
  }
}


resource "null_resource" "ssh_provisioner" {
  depends_on = [
    null_resource.wait_for_cloud_init
  ]

  triggers = {
    vm         = module.ai_vm.vm_id
    key_sha    = sha256(module.secrets.keys.vm_public_key)
    config_sha = sha256(local.bitbucket_ssh_config)
  }

  connection {
    type        = "ssh"
    host        = var.ipv4_address
    user        = var.vm_user
    private_key = nonsensitive(module.secrets.keys.vm_private_key)
    timeout     = "5m"
  }

  # Ensure SSH directory exists
  provisioner "remote-exec" {
    inline = [
      "cloud-init status --wait",

      # Set VM user's password
      "printf '%s' '${base64encode("${var.vm_user}:${module.secrets.vault_keys.vm_password}")}' | base64 -d | sudo -n chpasswd",

      # Create SSH directory with secure permissions
      "install -d -m 700 \"$HOME/.ssh\"",

      # Install private key
      "printf '%s' '${base64encode("${chomp(module.secrets.vault_keys.vm_private_key)}\n")}' | base64 -d > \"$HOME/.ssh/id_rsa_docker\"",
      "chmod 600 \"$HOME/.ssh/id_rsa_docker\"",

      # Add public key to authorized_keys (idempotent)
      "pubkey=$(printf '%s' '${base64encode(module.secrets.vault_keys.vm_public_key)}' | base64 -d)",
      "touch \"$HOME/.ssh/authorized_keys\"",
      "grep -qxF \"$pubkey\" \"$HOME/.ssh/authorized_keys\" || printf '%s\\n' \"$pubkey\" >> \"$HOME/.ssh/authorized_keys\"",
      "chmod 600 \"$HOME/.ssh/authorized_keys\""
    ]
  }

  # Copy SSH config directly
  provisioner "file" {
    content     = local.bitbucket_ssh_config
    destination = "/home/lxa/.ssh/config"
  }

  provisioner "remote-exec" {
    inline = [
      "chmod 600 /home/lxa/.ssh/config"
    ]
  }
}

resource "null_resource" "start_apps" {
  depends_on = [
    null_resource.ssh_provisioner
  ]

  triggers = {
    vm         = module.ai_vm.vm_id
    key_sha    = sha256(module.secrets.keys.vm_public_key)
    config_sha = sha256(local.bitbucket_ssh_config)
  }

  connection {
    type        = "ssh"
    host        = var.ipv4_address
    user        = var.vm_user
    private_key = nonsensitive(module.secrets.keys.vm_private_key)
    timeout     = "5m"
  }

  # Ensure SSH directory exists
  provisioner "remote-exec" {
    inline = [
      "sudo pip install dotctl || sudo pip install dotctl --break-system-packages",
      "dotctl init -u git@ssh.bitbucket.org:pankajackson/dots.git",
      "dotctl ls"
    ]
  }
}