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
    vm_id      = tostring(module.ai_vm.vm_id)
    config_sha = sha256(local.bitbucket_ssh_config)
  }

  connection {
    type        = "ssh"
    host        = var.ipv4_address
    user        = var.vm_user
    private_key = nonsensitive(module.secrets.keys.vm_private_key)
    timeout     = "5m"
  }

  # 1. Prepare SSH directory
  provisioner "remote-exec" {
    inline = [
      "install -d -m 700 \"$HOME/.ssh\""
    ]
  }

  # 2. Install private key
  provisioner "file" {
    content     = "${chomp(module.secrets.vault_keys.vm_private_key)}\n"
    destination = "/home/${var.vm_user}/.ssh/id_rsa_docker"
  }

  # 3. Install SSH config
  provisioner "file" {
    content     = local.bitbucket_ssh_config
    destination = "/home/${var.vm_user}/.ssh/config"
  }

  # 4. Install public key into authorized_keys
  provisioner "remote-exec" {
    inline = [
      "pubkey=$(printf '%s' '${base64encode(module.secrets.vault_keys.vm_public_key)}' | base64 -d)",
      "touch \"$HOME/.ssh/authorized_keys\"",
      "grep -qxF \"$pubkey\" \"$HOME/.ssh/authorized_keys\" || printf '%s\\n' \"$pubkey\" >> \"$HOME/.ssh/authorized_keys\""
    ]
  }

  # 5. Set permissions and password
  provisioner "remote-exec" {
    inline = [
      "chmod 600 \"$HOME/.ssh/id_rsa_docker\"",
      "chmod 600 \"$HOME/.ssh/config\"",
      "chmod 600 \"$HOME/.ssh/authorized_keys\"",
      "printf '%s' '${base64encode("${var.vm_user}:${module.secrets.vault_keys.vm_password}")}' | base64 -d | sudo -n chpasswd"
    ]
  }

  # 6. Validate private key
  provisioner "remote-exec" {
    inline = [
      "ssh-keygen -y -f \"$HOME/.ssh/id_rsa_docker\" >/dev/null"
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