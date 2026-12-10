# Packer Examples for Proxmox

## Table of Contents

1. [Introduction](#introduction)
1. [Requirements](#requirements)
1. [Download](#download)
1. [Configuration](#configuration)
1. [Packer Machine Image Builds](#packer-machine-image-builds)
1. [Troubleshoot](#troubleshoot)
1. [Known Issues](#known-issues)
1. [Unsupported Features](#unsupported-features)
1. [Contributing](#contributing)
1. [Credits](#credits)

## Introduction

This repository provides opinionated infrastructure-as-code examples to automate the creation of virtual machine images and their guest operating systems on Proxmox using [HashiCorp Packer][packer] and the [Packer Plugin for Proxmox][packer-plugin-proxmox] (`proxmox-iso` builder). All examples are authored in the HashiCorp Configuration Language ("HCL2").

By default, the machine image artifacts are converted to templates within Proxmox after a virtual machine is built and configured according to the individual templates.

A key feature of this repository is the Storage API, which provides a consistent, validated way to define disk layouts across all supported Linux distributions.

Instead of embedding storage logic inside OS-specific installers, storage is defined once, validated at plan time, and rendered deterministically.

The following builds are available:

## Linux Distributions

| Operating System | Version   | Storage API Compatibility | Static IP Support | UEFI Bootloader | BIOS Bootloader |
| :---             | :---      | :---:                     | :---:             | :---:           | :---:           |
| AlmaLinux        | 10 Kitten | &check;                   | &check;           | &check;         | &check;         |
| AlmaLinux        | 10        | &check;                   | &check;           | &check;         | &check;         |
| AlmaLinux        | 9         | &check;                   | &check;           | &check;         | &check;         |
| AlmaLinux        | 8         | &check;                   | &check;           | &check;         | &check;         |
| CentOS Stream    | 10        | &check;                   | &check;           | &check;         | &check;         |
| CentOS Stream    | 9         | &check;                   | &check;           | &check;         | &check;         |
| Debian           | 13        | &check;                   | &check;           | &check;         | &check;         |
| Debian           | 12        | &check;                   | &check;           | &check;         | &check;         |
| Debian           | 11        | &check;                   | &check;           | &check;         | &check;         |
| OpenSUSE Leap       | 16.1           | &check;                   | &check;           | &check;         | &check;         |
| OpenSUSE Leap       | 16.1 Immutable | :warning:                 | &check;           | &check;         | &check;         |
| OpenSUSE Leap       | 15.6           | &check;                   | &check;           | &check;         | &check;         |
| OpenSUSE Leap       | 15.5           | &check;                   | &check;           | &check;         | &check;         |
| OpenSUSE Tumbleweed | Rolling        | &check;                   | &check;           | &check;         | &check;         |
| Oracle Linux     | 10        | &check;                   | &check;           | &check;         | &check;         |
| Oracle Linux     | 9         | &check;                   | &check;           | &check;         | &check;         |
| Oracle Linux     | 8         | &check;                   | &check;           | &check;         | &check;         |
| Red Hat Enterprise Linux | 10 | &check;                   | &check;           | &check;         | &check;         |
| Rocky Linux      | 10        | &check;                   | &check;           | &check;         | &check;         |
| Rocky Linux      | 9         | &check;                   | &check;           | &check;         | &check;         |
| Rocky Linux      | 8         | &check;                   | &check;           | &check;         | &check;         |
| Ubuntu Server    | 26.04 LTS | :warning:                 | &check;           | &check;         | :x:             |
| Ubuntu Server    | 25.04     | :warning:                 | &check;           | &check;         | :x:             |
| Ubuntu Server    | 24.04 LTS | :warning:                 | &check;           | &check;         | :x:             |
| Ubuntu Server    | 22.04 LTS | :warning:                 | &check;           | &check;         | :x:             |
| Ubuntu Server    | 20.04 LTS | :warning:                 | &check;           | &check;         | :x:             |
| Windows Desktop  | 11        |                           |                   | &check;         | N/A             |

> [!CAUTION]
> Ubuntu BIOS Support: Due to limitations in the Subiquity installer's handling of GPT/LVM on non-UEFI systems, BIOS (SeaBIOS) is unsupported for Ubuntu builds.
> All Ubuntu templates must be configured with UEFI (OVMF) to ensure Storage API compatibility.

> [!NOTE]
> openSUSE Leap 16.1 Immutable Mode Storage API Caveats: Immutable Mode (which replaces standalone Leap Micro) requires a read-only Btrfs root filesystem with snapshots for `transactional-update`.
> The Agama storage translator automatically adapts standard Storage API layouts (`config/linux-storage.pkrvars.hcl`) by formatting `/` as Btrfs with snapshots enabled (regardless of the `fstype` specified in `vm_storage`), omitting any separate `/boot` partition so `/boot` and `/boot/writable` stay inside the Btrfs root for atomic kernel snapshots, and adding `x-initrd.mount` to any separate `/var` mount so `/var/lib/overlay` is available in initrd for the writable `/etc` overlay. Both LVM and non-LVM recipes work without modifying `config/linux-storage.pkrvars.hcl`.

## Requirements

**Dev Container (Recommended)**:

This repository includes a ready-to-use [VS Code Dev Container](.devcontainer/Dockerfile) with HashiCorp Packer, required Packer plugins (`proxmox` and `ansible`), Ansible, `xorriso`, and `mkpasswd` (`whois`) pre-installed.

> **Note**
>
> When running builds from inside the Dev Container, set `common_data_source = "disk"` in `config/common.pkrvars.hcl` so Packer attaches the installer configuration via a `cidata` CD-ROM image instead of serving it over an internal container bridge IP.

**Operating Systems**:

Operating systems and versions tested with the project:

- Proxmox PVE Version >= 8
- Ubuntu Server 22.04 LTS (`x86_64`)
- CentOS Stream 9 (`x86_64`)

**Packer**:

- HashiCorp [Packer][packer-install] 1.12.0 or higher.

  > **Note**
  >
  > Click on the operating system name to display the installation steps.

  - <details>
      <summary>Ubuntu</summary>

    The Terraform packages are signed using a private key controlled by HashiCorp, so you must configure your system to trust that HashiCorp key for package authentication.

    To configure your repository:

    ```shell
    sudo bash -c 'wget -O- https://apt.releases.hashicorp.com/gpg | gpg --dearmor > /usr/share/keyrings/hashicorp-archive-keyring.gpg'
    ```

    Verify the key's fingerprint:

    ```shell
    gpg --no-default-keyring --keyring /usr/share/keyrings/hashicorp-archive-keyring.gpg --fingerprint
    ```

    The fingerprint must match E8A0 32E0 94D8 EB4E A189 D270 DA41 8C88 A321 9F7B. You can also verify the key on [Security at HashiCorp][hcp-security] under Linux Package Checksum Verification.

    Add the official HashiCorp repository to your system:

    ```shell
    sudo bash -c 'echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] \
    https://apt.releases.hashicorp.com $(lsb_release -cs) main" > /etc/apt/sources.list.d/hashicorp.list'
    ```

    Install Packer from HashiCorp repository:

    ```shell
    sudo apt update && sudo apt install packer
    ```

    </details>

  - <details>
      <summary>CentOS Stream 9</summary>

    Install `yum-config-manager` to manage your repositories.

    ```shell
    sudo yum install -y yum-utils
    ```

    Use `yum-config-manager` to add the official HashiCorp Linux repository:

    ```shell
    sudo yum-config-manager --add-repo https://rpm.releases.hashicorp.com/RHEL/hashicorp.repo
    ```

    Install.

    ```shell
    sudo yum -y install packer
    ```
    </details>


- Packer plugins:

  > **Note**
  >
  > Required plugins are automatically downloaded and initialized when using `./build.sh`. For dark sites, you may download the plugins and place these same directory as your Packer executable `/usr/local/bin` or `$HOME/.packer.d/plugins`.

  - [Packer Plugin for Git][packer-plugin-git] 0.6.2 or later - a community plugin for HashiCorp Packer.
  - HashiCorp [Packer Plugin for Proxmox-ISO][packer-plugin-proxmox] version 1.2.1 - the plugin for HashiCorp Packer to communicate with Proxmox VE. This needs to be pinned to version 1.2.1 at this time due to a [CPU bug](https://github.com/hashicorp/packer-plugin-proxmox/issues/307).

**Ansible**:

- [Ansible][ansible] [Core][ansible-core] version 2.14 or higher.

  > **Note**
  >
  > Click on the operating system name to display the installation steps.

  - <details>
      <summary>Ubuntu</summary>

    It is recommended that you install ansible-core using your system's package manager instead of via pip.

    Refresh the repositories:
    ```shell
    sudo apt update
    ```

    Install software-properties-common:
    ```shell
    sudo apt install -y software-properties-common
    ```

    Add the Ansible repository to your system:

    ```shell
    sudo add-apt-repository --yes --update ppa:ansible/ansible
    ```

    Install ansible-core from the Ansible repository:

    ```shell
    sudo apt install -y ansible-core
    ```

    </details>


  - <details>
      <summary>CentOS Stream 9</summary>

    It is recommended that you install ansible using your system's package manager instead of via pip.

    Install.

    ```shell
    dnf -y install ansible
    ```
    </details>


**Platform**:

- Proxmox PVE 8.0 or later.

# Download

After installing the required software, the quickest way to get building is to clone this repository.

```shell
git clone https://github.com/ajschroeder/proxmox-packer-examples.git
cd proxmox-packer-examples
```

The following table describes the directory structure.

| Directory       | Description                                                                              |
| :---            | :---                                                                                     |
| **`ansible`**   | Contains the Ansible roles to prepare Linux machine image builds.                        |
| **`builds`**    | Contains the templates, variables, and configuration files for the machine image builds. |
| **`manifests`** | Manifests created after the completion of the machine image builds.                      |


# Configuration

## Example Variables

The project includes example variables files that you can use as a starting point for your own configuration.

The [variables][packer-variables] are defined in `.pkrvars.hcl` files.

Run the config script `./config.sh` to copy the `.pkrvars.hcl.example` files to a `config` directory.

```shell
./config.sh
./build.sh
```

> **Tip**
>
> Both `./config.sh` and `./build.sh` accept an optional `CONFIG_PATH` argument if you want to maintain separate configuration directories for multiple Proxmox hosts or environments (defaults to `config/`):
>
> ```shell
> ./config.sh pve-lab
> ./build.sh pve-lab
> ```

## Configuration Variables

### Ansible Variables

Edit the `config/ansible.pkrvars.hcl` file to configure the dedicated Ansible service account created on Linux machine images for Day-2 configuration management (after a VM is cloned from the template).

```hcl title="config/ansible.pkrvars.hcl"
ansible_username = "ansible"
ansible_key      = "ssh-ed25519 AAAA... <comment>"
```

- **Ansible User Password**: Password login is locked (`!`) for the `ansible_username` account; it only accepts SSH public key authentication via `ansible_key` and is configured with passwordless `sudo`.
- **Public Key Format**: Make sure `ansible_key` contains the full line from your `.pub` file, including the key type prefix (such as `ssh-ed25519 ` or `ssh-rsa `).

### Build Variables

Edit the `config/build.pkrvars.hcl` file to configure the initial bootstrap account created by the guest OS installer. During the Packer build itself, Packer (and the Packer Ansible provisioner) connects to the VM using `build_username` and `build_password`.

```hcl title="config/build.pkrvars.hcl"
build_username           = "deploy"
build_password           = "<plaintext_password>"
build_password_encrypted = "<sha512_encrypted_password>"
build_key                = "ssh-ed25519 AAAA... <comment>"
```

You will need to generate a SHA-512 encrypted password for `build_password_encrypted` (which must match `build_password`) using `mkpasswd`:

```shell
mkpasswd -m sha512crypt
```

The following output is displayed:

```shell
Password: ***************
[password hash]
```

To generate an SSH key pair for `build_key` (or `ansible_key`), run:

```shell
ssh-keygen -t ed25519 -C "<name@example.com>"
```

The following output is displayed:

```shell
Generating public/private ed25519 key pair.
Enter file in which to save the key (/home/example/.ssh/id_ed25519):
Enter passphrase (empty for no passphrase): **************
Enter same passphrase again: **************
Your identification has been saved in /home/example/.ssh/id_ed25519
Your public key has been saved in /home/example/.ssh/id_ed25519.pub
```

Copy the full contents of the `.pub` file (including the `ssh-ed25519` prefix) into `build_key`. During the build, Ansible adds `build_key` to `~/.ssh/authorized_keys` for `build_username` on Linux guest operating systems so you can log in with your private key after cloning a VM from the template.

> [!IMPORTANT]
>
> Make sure to replace the placeholder public keys in both `config/ansible.pkrvars.hcl` and `config/build.pkrvars.hcl`, as well as the default passwords! The Ansible `users` role validates both keys during the build and will fail if placeholder text is left in place.
>
> By default, both Public Key Authentication and Password Authentication are enabled for Linux distributions.
>
> If you wish to disable Password Authentication and only use Public Key Authentication, you can configure that in the associated Ansible `configure` role.

### Common Variables

Edit the `config/common.pkrvars.hcl` file to configure the following common variables:

- Removable Media Settings
- Boot and Provisioning Settings
- HCP Packer Registry

```hcl title="config/common.pkrvars.hcl"
// Removable Media Settings
common_iso_storage = "<Proxmox Storage Location>"

// Proxmox storage pool for Cloud-Init drives (Linux) and VM template disks (Windows)
vm_storage_pool = "<Proxmox Storage Pool>"

// Boot and Provisioning Settings
common_data_source       = "http"
common_http_interface    = null
common_http_bind_address = null
common_http_port_min     = 8000
common_http_port_max     = 8099
common_ip_wait_timeout   = "20m"
common_shutdown_timeout  = "15m"

// HCP Packer
common_hcp_packer_registry_enabled = false
```

#### Data Source

The default provisioning data source for Linux machine image builds is `http`. This is used to serve the kickstart files to the Linux guest operating system during the build.

```hcl title="config/common.pkrvars.hcl"
common_data_source = "http"
```

> **Note**
>
>    Packer includes a built-in HTTP server that is used to serve the kickstart files for Linux machine image builds.
>
>    If iptables/nftables is enabled on your Packer host, you will need to open `common_http_port_min` through `common_http_port_max` ports.
>
>    iptables command:
>    ```shell
>    iptables -A INPUT -p tcp --match multiport --dports 8000:9000 -j ACCEPT
>    ```
>
>    firewall-cmd example:
>    ```shell
>    firewall-cmd --zone=public --add-port=8000-9000/tcp --permanent
>    firewall-cmd --reload
>    ```

You can change the `common_data_source` from `http` to `disk` to build supported Linux machine images without the need to use Packer's HTTP server. This is required when running Packer from inside a **Dev Container** (where the container uses an internal bridge IP unreachable from Proxmox), and is also useful when a firewall or VPN prevents the VM on Proxmox from routing back to the system running Packer.

```hcl title="config/common.pkrvars.hcl"
common_data_source = "disk"
```

When `disk` is selected, Packer uses `xorriso` (or `mkisofs` / `genisoimage`) and the Proxmox plugin's `cd_content` option to generate a temporary `cidata` ISO containing the installer configuration (`ks.cfg`, `preseed.cfg`, `user-data`, etc.), upload it to `common_iso_storage` on Proxmox, and attach it as a secondary CD-ROM drive during installation.

> **Note**
>
> When building **Debian** templates with `common_data_source = "disk"`, the Debian installer will briefly display a red **"Failed to retrieve the preconfiguration file"** screen for ~20–30 seconds after booting. **Do not cancel the build!** This is expected: the `boot_command` waits 30 seconds for the installer to initialize, then automatically switches to `tty2`, mounts the `cidata` CD-ROM drive (`/dev/sr1`) to `/media`, and reloads `/media/preseed.cfg` to continue the hands-off installation.

#### HTTP Interface

Name of the network interface that Packer gets `HTTPIP` from. Defaults to the first non loopback interface.

```hcl title="config/common.pkrvars.hcl"
common_http_interface = "eth2"
```

#### HTTP Bind Address

IP address on the build server to bind the Packer HTTP instance to. Must be an interface that is reachable from the Proxmox server.
```hcl title="config/common.pkrvars.hcl"
common_http_bind_address = 172.16.15.97"
```

### Network Variables

Edit the `config/network.pkrvars.hcl` file to configure the following:

#### Proxmox Specific Network Variables for VM Templates
These variables are used by Packer to configure the network interface for the VM template. These are specific to your environment. For example, to use the default `vmbr0` interface and the tag for VLAN 102, you would set it as follows:

```hcl title="config/network.pkrvars.hcl"
// Proxmox settings for VM templates
vm_bridge_interface  = "vmbr0"
vm_vlan_tag          = "102"
```

Configuring a static IP address under the `configs/network.pkrvars.hcl` file is supported. If you want to use DHCP for the templates then leave these variables commented out. The default is DHCP.

> **Note**
>
> - These settings are site specific for each Proxmox host and are going to be needed regardless if you use DHCP or static IP addresses.

#### Static IP address settings
The Packer build templates default to using DHCP, however, you can use static IP addressing for your VM templates. Simply uncomment the following vars and configure to your specific requirements:

```hcl title="config/network.pkrvars.hcl"
vm_ip_address = "192.168.101.100"
vm_ip_netmask = 24
vm_ip_gateway = "192.168.101.1"
vm_dns_list   = [ "8.8.8.8", "8.8.4.4" ]
```

> **Note**
>
> - If you need/want to go back to using DHCP, just comment these variables out again and the templates should go back to using DHCP.

### Proxmox Variables

Edit the `config/proxmox.pkrvars.hcl` file to configure the following:

- Promxox Endpoint and Credentials

```hcl title="config/proxmox.pkrvars.hcl"
// Proxmox Credentials
proxmox_api_token_id        = "name@realm!token"
proxmox_api_token_secret    = "<token secret>"
proxmox_insecure_connection = false

// Proxmox Specific Settings
proxmox_hostname = "<FQDN or IP of proxmox server>"
proxmox_node     = "<proxmox node name>"
```

The `proxmox_api_token_id` variable uses a specific format and, as the time of this writing, needs to be assigned to the `PVEAdmin` role. One of the to-do's is to document a least-privilege method of creating the Proxmox API token.

For more information, please see the [Proxmox documentation][proxmox-api-tokens] on authentication.

For Proxmox installs that use a self-signed certificate, you will want to set `proxmox_insecure_connection` to `true`.

### Storage Configuration

Linux templates use a normalized **Storage API** to define VM firmware/EFI settings and disk layouts.

Storage is configured in:

`config/linux-storage.pkrvars.hcl`

By default, this file is pre-populated with a **baseline single-disk LVM layout** (`docs/storage/recipes/01-baseline-lvm.md`) that works across all supported distributions. Make sure to update `vm_efi_storage_pool` and each disk's `storage_pool` in `config/linux-storage.pkrvars.hcl` to match your Proxmox storage pool.

You can customize storage by modifying `config/linux-storage.pkrvars.hcl` in place or by replacing its contents with one of the predefined storage recipes.

👉 See: [`docs/storage/`](docs/storage/README.md)

The Storage API provides:

- consistent disk layouts across distributions
- validation at plan time (before build)
- support for multi-disk and LVM configurations

> **Note**
>
> Storage configuration in `config/linux-storage.pkrvars.hcl` is only applied to Linux templates. Windows builds use a separate model:
> - The main OS disk (`virtio0`) uses `vm_storage_pool` in `config/common.pkrvars.hcl` and `vm_disk_size` in `config/windows-desktop-11.pkrvars.hcl`.
> - The EFI and TPM 2.0 state disks use `vm_efi_storage_pool` and `vm_tpm_storage_pool` in `config/windows-desktop-11.pkrvars.hcl`.
> - Windows builds also require `virtio-win.iso` to be present in your `common_iso_storage` pool (`<common_iso_storage>:iso/virtio-win.iso`).

## Packer Machine Image Builds

Edit the `<build type>.pkrvars.hcl` file in the `config` directory for each type of build to set the following virtual machine hardware settings, as required:

- CPUs `(int)`
- CPU Cores `(int)`
- Memory in MB `(int)`
- .iso Path `(string)`
- .iso File `(string)`

```hcl title="config/linux-ubuntu-22-04-lts.pkrvars.hcl"
// Guest Operating System Metadata
vm_os_language   = "en_US"
vm_os_keyboard   = "us"
vm_os_timezone   = "UTC"
vm_os_family     = "linux"
vm_os_name       = "ubuntu"
vm_os_version    = "22.04-lts"

// Virtual Machine Guest Operating System Setting
vm_os_type       = "l26"
vm_cloudinit     = true

// Virtual Machine Hardware Settings
vm_cpu_count            = 1
vm_cpu_sockets          = 1
vm_cpu_type             = "kvm64"
vm_mem_size             = 2048
vm_disk_type            = "virtio"
vm_disk_format          = "raw"
vm_disk_controller_type = "virtio-scsi-pci"
vm_network_card_model   = "virtio"

// Removable Media Settings
iso_path     = "iso"
iso_file     = "ubuntu-22.04-live-server-amd64.iso"
// The checksum can be a URL or an actual checksum value. URL is preferred
iso_checksum = "file:https://releases.ubuntu.com/jammy/SHA256SUMS"

// Boot Settings
vm_boot      = "order=virtio0;ide2;net0"
vm_boot_wait = "5s"
```

> **Note**
>
>   All `config/<build type>.pkrvars.hcl` default to using:
>   - VirtIO SCSI storage device
>   - VirtIO (paravirtualized) network card device
>   - UEFI boot firmware (configured via `config/linux-storage.pkrvars.hcl` for Linux builds)

The defaults use VirtIO to balance out performance, compatibility, and ease of use. Feel free to change the storage and network controllers to suit your needs. However, if you change the storage or network controllers and run into issues you should change them back to defaults and try the builds again. Builds using non-VirtIO drivers are not supported.

Both UEFI and BIOS booting are supported for non-Ubuntu Linux builds (Ubuntu requires UEFI per ADR-0002). Inside `config/linux-storage.pkrvars.hcl`, you can set the `vm_firmware` variable to either `ovmf` for UEFI or `seabios` for BIOS booting.

> **Note**
>
>   The storage layouts are different for each bootloader type so you'll need to configure `vm_storage` in `config/linux-storage.pkrvars.hcl` accordingly.

### Cloud-Init
All builds for operating systems that support [cloud-init][cloud-init] now have the option to enable it. This can be done on a per-build basis inside the `<build type>.pkrvars.hcl` files in the `config` directory. The default setting is `true`.

If a particular linux distribution ships with cloud-init (e.g. Ubuntu) and cloud-init is set to `false` in the `config/<build type>.pkrvars.hcl` file for the build, then cloud-init will be disabled in the operating system **and** within Proxmox for that specific template.

By default, the Proxmox cloud-init drive is attached using the **`scsi`** bus (`vm_cloudinit_disk_type = "scsi"`), which ensures compatibility with modern UEFI (OVMF) Linux guests such as Debian 13. If a specific build requires a different bus type (`ide` or `sata`), you can override `vm_cloudinit_disk_type` in that build's `config/<build type>.pkrvars.hcl` file.

# Known Issues

## Red Hat Enterprise Linux (RHEL) Builds
Red Hat Enterprise Linux ISOs require an active Red Hat subscription (including the free [Red Hat Developer Subscription for Individuals](https://developers.redhat.com/articles/faqs-no-cost-red-hat-enterprise-linux)) and cannot be downloaded from an unauthenticated public mirror.

Before building a RHEL 10 template:

1. Download the RHEL 10 Binary DVD ISO (for example, `rhel-10.0-x86_64-dvd.iso`) from the [Red Hat Developer Portal](https://developers.redhat.com) or [Red Hat Customer Portal](https://access.redhat.com/downloads) and upload it to your Proxmox `common_iso_storage` pool.
2. Update `iso_file` (and optionally `iso_checksum`) in `config/linux-rhel-10.pkrvars.hcl` to match the uploaded ISO filename.
3. Configure Red Hat Subscription Manager (RHSM) credentials in `config/linux-rhel-10.pkrvars.hcl` so the VM can register during Kickstart, pull OS updates and `cloud-init` during Ansible provisioning, and then automatically unregister via `community.general.redhat_subscription` before being converted to a template:

```hcl title="config/linux-rhel-10.pkrvars.hcl"
// Option 1 (Recommended): Organization ID + Activation Key
rhsm_org_id         = "<your_org_id>"
rhsm_activation_key = "<your_activation_key>"

// Option 2: Red Hat account username + password
// rhsm_username       = "<your_redhat_username>"
// rhsm_password       = "<your_redhat_password>"
```

> **Note**
>
> Activation keys can be created in the [Red Hat Hybrid Cloud Console](https://console.redhat.com/insights/connector/activation-keys) and are recommended over username/password authentication. During the `configure` Ansible role, the template is cleanly unregistered from RHSM and `/var/log/rhsm` is removed so cloned VMs do not share a registration identity.

## Windows Builds
For obvious reasons, product keys and actual ISO names are not provided for any of the Windows builds in this repository. For example, if you wanted to build a Windows 11 template VM, the Windows 11 build uses the Windows 11 Enterprise Eval ISO. By default packer will build the Windows 11 Enterprise Eval whether you choose the Pro or Enterprise build when running `build.sh`. Also, this build by default should not require any interventions by a human.

If you have a valid product key and want to build a Windows 11 Pro or Enterprise template VM, you will need to change the following variables (if building Pro you don't need to change Enterprise vars and vice versa):

```hcl title="config/windows-desktop-11.pkrvars.hcl"
vm_inst_os_image_pro = "Windows 11 Enterprise Evaluation"   <-- If building Professional with a valid key, you will need to enter in whatever the name of the Operating System is when the Windows install prompts you
vm_inst_os_key_pro   = "XXXXX-XXXXX-XXXXX-XXXXX-XXXXX"
vm_inst_os_image_ent = "Windows 11 Enterprise Evaluation"   <-- If building Enterprise with a valid key, you can remove the Evaluation from this string
vm_inst_os_key_ent   = "XXXXX-XXXXX-XXXXX-XXXXX-XXXXX"
...
iso_file             = "Name-of-Windows-11-Non-Evaluation-DVD.iso"  <-- This is the name of the real Windows 11 DVD
```

If your template build hangs or times out, re-run it and then open the console of the template VM and see if Windows is waiting for you to select an Operating System. Select the Operating System version and then click Next and the build should work hands-off the rest of the way. If you want this to be completely hands-off, just change the `vm_inst_os_image_pro` and/or `vm_inst_os_image_ent` vars to match the Operating System selection entry exactly. Then the next time you execute the particular Windows template build, it shouldn't get stuck waiting for input.

# Unsupported Features

# Contributing
Contributions are welcome, please read the [CONTRIBUTING](.github/CONTRIBUTING.md) document for more details.

# Credits
The repository is modeled after the [VMware Packer Examples][packer-examples-for-vsphere] repository. As someone who initially struggled with organization of a packer project, the VMware repository helped me significantly.


[//]: Links
[ansible]: https://www.ansible.com
[ansible-core]: https://docs.ansible.com/ansible/latest/installation_guide/intro_installation.html#selecting-an-ansible-package-and-version-to-install
[cloud-init]: https://cloud-init.io/
[packer]: https://www.packer.io
[packer-examples-for-vsphere]: https://github.com/vmware-samples/packer-examples-for-vsphere
[packer-install]: https://developer.hashicorp.com/packer/tutorials/docker-get-started/get-started-install-cli
[packer-plugin-git]: https://github.com/ethanmdavidson/packer-plugin-git
[packer-plugin-proxmox]: https://developer.hashicorp.com/packer/integrations/hashicorp/proxmox
[packer-variables]: https://developer.hashicorp.com/packer/docs/templates/hcl_templates/variables
[proxmox-api-tokens]: https://pve.proxmox.com/pve-docs/pveum-plain.html


[^1]: If you try to create a VM with the same ID as an existing VM the Proxmox API will generate a 500 error.
