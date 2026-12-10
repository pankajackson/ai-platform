# GPU driver role

The `gpu_driver` role updates Ubuntu, installs the NVIDIA compute driver and
kernel headers, reboots and reconnects when needed, validates the GPU and
kernel module, installs NVIDIA Container Toolkit, configures Docker, and tests
GPU access from a container.

Ansible must be installed on the machine running Terraform. The Terraform
provisioner passes the VM IP, SSH user, and generated SSH private key to
`ansible-playbook`. It does not pass Proxmox host PCI addresses to the guest
role because the PCI bus address can differ inside the VM. For a direct run
from the repository root:

```sh
ANSIBLE_NOCOWS=1 ansible-playbook \
  --inventory "${VM_IP}," \
  --user "${VM_USER}" \
  --private-key /path/to/vm_ssh_key \
  ansible/gpu-driver.yml
```

Set `gpu_pci_ids` in Terraform to the PCI addresses from the Proxmox host. The
role validates that an NVIDIA GPU is visible in the VM without comparing its
guest-side BDF. The Proxmox host must already have IOMMU/VFIO configured for
passthrough.
