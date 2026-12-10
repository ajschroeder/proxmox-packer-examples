/*
    DESCRIPTION:
    openSUSE Leap 16.1 Immutable Mode template using the Packer Builder for Proxmox (proxmox-iso).
    Uses the Agama unattended installer (JSON profile) with a read-only Btrfs root filesystem
    and transactional-update.
*/

//  BLOCK: packer
//  The Packer configuration.

packer {
  required_version = ">= 1.12.0"
  required_plugins {
    ansible = {
      source  = "github.com/hashicorp/ansible"
      version = "~> 1"
    }
    git = {
      version = ">= 0.6.2"
      source  = "github.com/ethanmdavidson/git"
    }
    proxmox = {
      version = "= 1.2.1"
      source  = "github.com/hashicorp/proxmox"
    }
  }
}

//  BLOCK: data
//  Defines the data sources.

data "git-repository" "cwd" {}

//  BLOCK: locals
//  Defines the local variables.

locals {
  // Agama Live/Offline ISOs use GRUB2 for both UEFI (OVMF) and BIOS (SeaBIOS).
  // The default menuentry has:
  //   line 0: set gfxpayload=keep
  //   line 1: echo Loading kernel...
  //   line 2: linux ($root)/boot/x86_64/loader/linux ...
  grub_boot_command = [
    "e<wait>",
    "<down><down><end><wait>",
    " systemd.unit=multi-user.target ${local.data_source_command}",
    "<wait><leftCtrlOn>x<leftCtrlOff>"
  ]

  build_by          = "Built by: HashiCorp Packer ${packer.version}"
  build_date        = formatdate("DD-MM-YYYY hh:mm ZZZ", "${timestamp()}")
  build_version     = data.git-repository.cwd.head
  build_description = "Version: ${local.build_version}\nBuilt on: ${local.build_date}\n${local.build_by}\nCloud-Init: ${var.vm_cloudinit}"
  vm_disk_type      = var.vm_disk_type == "virtio" ? "vda" : "sda"
  vm_os_locale      = length(split(".", var.vm_os_language)) > 1 ? var.vm_os_language : "${var.vm_os_language}.UTF-8"
  manifest_date     = formatdate("YYYY-MM-DD hh:mm:ss", timestamp())
  manifest_path     = "${path.cwd}/manifests/"
  manifest_output   = "${local.manifest_path}${local.manifest_date}.json"

  data_source_content = {
    "/autoinst.json" = templatefile("${abspath(path.root)}/data/autoinst.pkrtpl.hcl", {
      build_username           = var.build_username
      build_password_encrypted = var.build_password_encrypted
      vm_os_language           = local.vm_os_locale
      vm_os_keyboard           = var.vm_os_keyboard
      vm_os_timezone           = var.vm_os_timezone
      network = templatefile("${abspath(path.root)}/data/network.pkrtpl.hcl", {
        device  = var.vm_network_device
        ip      = var.vm_ip_address
        netmask = var.vm_ip_netmask
        gateway = var.vm_ip_gateway
        dns     = var.vm_dns_list
      })
      storage             = local.rendered_storage
      additional_packages = var.additional_packages
    })
  }

  data_source_command = var.common_data_source == "http" ? "inst.auto=http://{{ .HTTPIP }}:{{ .HTTPPort }}/autoinst.json" : "inst.auto=label://OEMDRV/autoinst.json"
  vm_name             = "${var.vm_os_family}-${var.vm_os_name}-${var.vm_os_version}"
  boot_command        = local.grub_boot_command
}

//  BLOCK: source
//  Defines the builder configuration blocks.

source "proxmox-iso" "linux-opensuse-leap-immutable" {

  // Proxmox Connection Settings and Credentials
  proxmox_url              = "https://${var.proxmox_hostname}:8006/api2/json"
  username                 = "${var.proxmox_api_token_id}"
  token                    = "${var.proxmox_api_token_secret}"
  insecure_skip_tls_verify = "${var.proxmox_insecure_connection}"

  // Proxmox Settings
  node = "${var.proxmox_node}"

  // Virtual Machine Settings
  vm_name         = "${local.vm_name}"
  bios            = "${var.vm_firmware}"
  sockets         = "${var.vm_cpu_sockets}"
  cores           = "${var.vm_cpu_count}"
  cpu_type        = "${var.vm_cpu_type}"
  memory          = "${var.vm_mem_size}"
  os              = "${var.vm_os_type}"
  scsi_controller = "${var.vm_disk_controller_type}"

  dynamic "disks" {
    for_each = local.proxmox_disks
    content {
      type         = disks.value.type
      disk_size    = disks.value.disk_size
      storage_pool = disks.value.storage_pool
      format       = disks.value.format
    }
  }

  dynamic "efi_config" {
    for_each = var.vm_firmware == "ovmf" ? [1] : []
    content {
      efi_storage_pool  = var.vm_firmware == "ovmf" ? var.vm_efi_storage_pool : null
      efi_type          = var.vm_firmware == "ovmf" ? var.vm_efi_type : null
      pre_enrolled_keys = var.vm_firmware == "ovmf" ? var.vm_efi_pre_enrolled_keys : null
    }
  }

  ssh_username = "${var.build_username}"
  ssh_password = "${var.build_password}"
  ssh_timeout  = "${var.timeout}"
  qemu_agent   = true

  network_adapters {
    bridge   = "${var.vm_bridge_interface}"
    model    = "${var.vm_network_card_model}"
    vlan_tag = "${var.vm_vlan_tag}"
  }

  // Removable Media Settings
  http_content = "${var.common_data_source}" == "http" ? "${local.data_source_content}" : null

  // Boot and Provisioning Settings
  http_interface    = var.common_data_source == "http" ? var.common_http_interface : null
  http_bind_address = var.common_data_source == "http" ? var.common_http_bind_address : null
  http_port_min     = var.common_data_source == "http" ? var.common_http_port_min : null
  http_port_max     = var.common_data_source == "http" ? var.common_http_port_max : null
  boot              = var.vm_boot
  boot_wait         = var.vm_boot_wait
  boot_command      = local.boot_command

  boot_iso {
    iso_file     = "${var.common_iso_storage}:${var.iso_path}/${var.iso_file}"
    unmount      = true
    iso_checksum = "${var.iso_checksum}"
  }

  dynamic "additional_iso_files" {
    for_each = var.common_data_source == "disk" ? [1] : []
    content {
      type             = "ide"
      index            = 3
      cd_content       = var.common_data_source == "disk" ? local.data_source_content : null
      cd_label         = var.common_data_source == "disk" ? "OEMDRV" : null
      iso_storage_pool = var.common_data_source == "disk" ? var.common_iso_storage : null
      unmount          = true
    }
  }

  template_name        = "${local.vm_name}"
  template_description = "${local.build_description}"

  # VM Cloud Init Settings
  cloud_init              = var.vm_cloudinit
  cloud_init_storage_pool = var.vm_cloudinit == true ? var.vm_storage_pool : null
  cloud_init_disk_type    = var.vm_cloudinit == true ? var.vm_cloudinit_disk_type : null

}

# Build Definition to create the VM Template
build {
  sources = ["source.proxmox-iso.linux-opensuse-leap-immutable"]

  # Stage 1: Run the Ansible `base` role to apply OS updates and install packages
  # (including cloud-init) into a new Btrfs snapshot via transactional-update.
  provisioner "ansible" {
    user                   = "${var.build_username}"
    galaxy_file            = "${path.cwd}/ansible/linux-requirements.yml"
    galaxy_force_with_deps = true
    playbook_file          = "${path.cwd}/ansible/linux-playbook.yml"
    roles_path             = "${path.cwd}/ansible/roles"
    ansible_env_vars = [
      "ANSIBLE_CONFIG=${path.cwd}/ansible/ansible.cfg",
      "ANSIBLE_PYTHON_INTERPRETER=/usr/bin/python3"
    ]
    extra_arguments = [
      "--tags", "base",
      "--extra-vars", "display_skipped_hosts=false",
      "--extra-vars", "build_username=${var.build_username}",
      "--extra-vars", "build_key='${var.build_key}'",
      "--extra-vars", "ansible_username=${var.ansible_username}",
      "--extra-vars", "ansible_key='${var.ansible_key}'",
      "--extra-vars", "enable_cloudinit='${var.vm_cloudinit}'",
      "--extra-vars", "skip_transactional_reboot=true",
    ]
  }

  # Stage 2: Reboot into the newly created transactional-update Btrfs snapshot so
  # installed packages (e.g., cloud-init units) and the new /etc overlay are active
  # before configuring users, services, and cleaning up the image.
  provisioner "shell" {
    inline            = ["sudo systemctl reboot"]
    expect_disconnect = true
    pause_after       = "10s"
  }

  # Stage 3: Run the remaining Ansible roles (`users`, `configure`, `clean`) against
  # the active booted snapshot so all /etc overlay changes persist cleanly.
  provisioner "ansible" {
    user                   = "${var.build_username}"
    galaxy_file            = "${path.cwd}/ansible/linux-requirements.yml"
    galaxy_force_with_deps = true
    playbook_file          = "${path.cwd}/ansible/linux-playbook.yml"
    roles_path             = "${path.cwd}/ansible/roles"
    ansible_env_vars = [
      "ANSIBLE_CONFIG=${path.cwd}/ansible/ansible.cfg",
      "ANSIBLE_PYTHON_INTERPRETER=/usr/bin/python3"
    ]
    extra_arguments = [
      "--skip-tags", "base",
      "--extra-vars", "display_skipped_hosts=false",
      "--extra-vars", "build_username=${var.build_username}",
      "--extra-vars", "build_key='${var.build_key}'",
      "--extra-vars", "ansible_username=${var.ansible_username}",
      "--extra-vars", "ansible_key='${var.ansible_key}'",
      "--extra-vars", "enable_cloudinit='${var.vm_cloudinit}'",
    ]
  }

  post-processor "manifest" {
    output     = local.manifest_output
    strip_path = true
    strip_time = true
    custom_data = {
      ansible_username      = "${var.ansible_username}"
      build_username        = "${var.build_username}"
      build_date            = "${local.build_date}"
      build_version         = "${local.build_version}"
      common_data_source    = "${var.common_data_source}"
      vm_cpu_sockets        = "${var.vm_cpu_sockets}"
      vm_cpu_count          = "${var.vm_cpu_count}"
      vm_disks              = jsonencode(local.proxmox_disks)
      vm_firmware           = "${var.vm_firmware}"
      vm_os_type            = "${var.vm_os_type}"
      vm_mem_size           = "${var.vm_mem_size}"
      vm_network_card_model = "${var.vm_network_card_model}"
      vm_cloudinit          = "${var.vm_cloudinit}"
    }
  }
}
