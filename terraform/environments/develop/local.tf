locals {
  bitbucket_ssh_config = <<-EOF
    Host ssh.bitbucket.org
        HostName ssh.bitbucket.org
        User git
        IdentityFile ~/.ssh/id_rsa_docker
        IdentitiesOnly yes
        StrictHostKeyChecking accept-new
        UserKnownHostsFile ~/.ssh/known_hosts
  EOF

  gpu_ansible_files = concat(
    ["gpu-driver.yml"],
    [
      for role_file in fileset("${path.module}/../../../ansible/roles/gpu_driver", "**") :
      "roles/gpu_driver/${role_file}"
    ]
  )

  gpu_ansible_sha = sha256(join("", [
    for ansible_file in local.gpu_ansible_files :
    filesha256("${path.module}/../../../ansible/${ansible_file}")
  ]))
}
