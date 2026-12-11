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

resource "null_resource" "configure_gpu_with_ansible" {
  count = length(var.gpu_pci_ids) > 0 ? 1 : 0

  depends_on = [
    null_resource.ssh_provisioner
  ]

  triggers = {
    vm_id       = tostring(module.ai_vm.vm_id)
    gpu_pci_ids = sha256(jsonencode(var.gpu_pci_ids))
    ansible_sha = local.gpu_ansible_sha
  }

  provisioner "local-exec" {
    interpreter = ["/bin/bash", "-c"]
    command     = <<-EOT
      set -euo pipefail
      command -v ansible-playbook >/dev/null || {
        echo "ansible-playbook is required on the Terraform runner." >&2
        exit 1
      }

      key_file="$(mktemp)"
      trap 'rm -f "$key_file"' EXIT
      printf '%s' "$ANSIBLE_SSH_PRIVATE_KEY_B64" | base64 --decode > "$key_file"
      chmod 600 "$key_file"

      ansible-playbook \
        "${path.module}/../../../ansible/gpu-driver.yml" \
        --inventory "${var.ipv4_address}," \
        --user "${var.vm_user}" \
        --timeout 20 \
        --private-key "$key_file"
    EOT

    environment = {
      ANSIBLE_HOST_KEY_CHECKING   = "False"
      ANSIBLE_NOCOWS              = "1"
      ANSIBLE_SSH_PRIVATE_KEY_B64 = base64encode(nonsensitive(module.secrets.keys.vm_private_key))
    }
  }
}

resource "null_resource" "start_apps" {
  depends_on = [
    null_resource.configure_gpu_with_ansible
  ]

  triggers = {
    vm          = module.ai_vm.vm_id
    key_sha     = sha256(module.secrets.keys.vm_public_key)
    config_sha  = sha256(local.bitbucket_ssh_config)
    gpu_pci_ids = sha256(jsonencode(var.gpu_pci_ids))
    ansible_sha = local.gpu_ansible_sha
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
      "dotctl sw ai-server",
      "dotctl apply"
    ]
  }
}
