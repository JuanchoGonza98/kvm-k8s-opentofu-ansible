terraform {
  required_providers {
    libvirt = { source = "dmacvicar/libvirt" }
    local   = { source = "hashicorp/local" }
  }
}

provider "libvirt" {
  uri = "qemu:///system"
}

locals {
  vms = {
    svc1 = { ip = "192.168.100.210", mem = 3072, vcpu = 2, tmpl = "svc.yaml.tmpl" }
    cp1  = { ip = "192.168.100.211", mem = 4096, vcpu = 2, tmpl = "node.yaml.tmpl" }
    w1   = { ip = "192.168.100.212", mem = 3072, vcpu = 2, tmpl = "node.yaml.tmpl" }
    w2   = { ip = "192.168.100.213", mem = 3072, vcpu = 2, tmpl = "node.yaml.tmpl" }
  }

  hostnames = {
    for k, v in local.vms : k => "${var.name_prefix}-${k}"
  }

  disk_bytes = 20 * 1024 * 1024 * 1024
}

resource "libvirt_volume" "ubuntu_base" {
  name = "${var.name_prefix}-ubuntu-base.qcow2"
  pool = var.pool

  target = {
    format = {
      type = "qcow2"
    }
  }

  create = {
    content = {
      url = abspath(var.base_image_path)
    }
  }
}

resource "libvirt_volume" "os" {
  for_each = local.vms

  name     = "${var.name_prefix}-${each.key}.qcow2"
  pool     = var.pool
  capacity = local.disk_bytes

  target = {
    format = {
      type = "qcow2"
    }
  }

  backing_store = {
    path = libvirt_volume.ubuntu_base.path
    format = {
      type = "qcow2"
    }
  }
}

# Cloud-init disk (user_data + meta_data). La red la hace netplan desde user_data.
resource "libvirt_cloudinit_disk" "init" {
  for_each = local.vms

  name = "${var.name_prefix}-${each.key}-init"

  user_data = templatefile("${path.module}/../cloud-init/${each.value.tmpl}", {
    hostname   = local.hostnames[each.key]
    ssh_pubkey = var.ssh_pubkey

    ip_cidr = "${each.value.ip}/${var.net_prefix}"
    gateway = var.gateway
    dns1    = local.vms.svc1.ip
    dns2    = "1.1.1.1"
    domain  = var.domain
  })

  meta_data = yamlencode({
    instance-id    = local.hostnames[each.key]
    local-hostname = local.hostnames[each.key]
  })
}

resource "libvirt_volume" "cloudinit" {
  for_each = local.vms

  name = "${var.name_prefix}-${each.key}-cidata.iso"
  pool = var.pool

  target = {
    format = {
      type = "iso"
    }
  }

  create = {
    content = {
      url = libvirt_cloudinit_disk.init[each.key].path
    }
  }
}

resource "libvirt_domain" "vm" {
  for_each = local.vms

  name      = local.hostnames[each.key]
  type      = "kvm"
  running   = true
  autostart = true

  memory      = each.value.mem
  memory_unit = "MiB"
  vcpu        = each.value.vcpu

  os = {
    type         = "hvm"
    type_arch    = "x86_64"
    type_machine = "q35"
    boot_devices = [{ dev = "hd" }]
  }

  devices = {
    disks = [
      # Disco root (IMPORTANTE: forzar qcow2)
      {
        driver = {
          name = "qemu"
          type = "qcow2"
        }
        source = {
          volume = {
            pool   = var.pool
            volume = libvirt_volume.os[each.key].name
          }
        }
        target = {
          dev = "vda"
          bus = "virtio"
        }
      },

      # Cloud-init como CDROM
      {
        device = "cdrom"
        source = {
          volume = {
            pool   = var.pool
            volume = libvirt_volume.cloudinit[each.key].name
          }
        }
        target = {
          dev = "sda"
          bus = "sata"
        }
      }
    ]

    interfaces = [
      {
        model = { type = "virtio" }
        source = {
          bridge = {
            bridge = var.bridge
          }
        }
      }
    ]
  }
}

resource "local_file" "ansible_inventory" {
  filename = "${path.module}/../ansible/inventory.ini"
  content  = <<-EOT
[svc]
svc1 ansible_host=${local.vms.svc1.ip}

[control]
cp1 ansible_host=${local.vms.cp1.ip}

[workers]
w1 ansible_host=${local.vms.w1.ip}
w2 ansible_host=${local.vms.w2.ip}

[all:vars]
ansible_user=dev
ansible_ssh_common_args=-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null
  EOT
}

output "ips" {
  value = { for k, v in local.vms : k => v.ip }
}