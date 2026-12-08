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
}