packer {
  required_version = ">= 1.10.0"

  required_plugins {
    azure = {
      source  = "github.com/hashicorp/azure"
      version = "~> 2.1"
    }
    ansible = {
      source  = "github.com/hashicorp/ansible"
      version = "~> 1.1"
    }
  }
}

variable "azure_subscription_id" {
  type        = string
  default     = env("ARM_SUBSCRIPTION_ID")
  description = "Azure subscription ID used for golden image builds."
}

variable "azure_resource_group" {
  type        = string
  default     = "rg-aks-gitops-images"
  description = "Target resource group for the Shared Image Gallery / Managed Image."
}

variable "location" {
  type        = string
  default     = "westeurope"
  description = "Azure region where the golden image VM is built."
}

variable "image_version" {
  type        = string
  default     = "1.0.0"
  description = "Immutable semantic version tag for the golden runner image."
}

source "azure-arm" "ubuntu_cis_runner" {
  subscription_id                   = var.azure_subscription_id
  use_azure_cli_auth                = true
  managed_image_resource_group_name = var.azure_resource_group
  managed_image_name                = "ubuntu-2404-cis-runner-${replace(var.image_version, ".", "-")}"

  os_type         = "Linux"
  image_publisher = "Canonical"
  image_offer     = "ubuntu-24_04-lts"
  image_sku       = "server"
  location        = var.location
  vm_size         = "Standard_D2s_v5"

  azure_tags = {
    role       = "ci-runner"
    compliance = "cis-level-1"
    managed_by = "packer"
  }
}

build {
  name    = "ubuntu-cis-runner"
  sources = ["source.azure-arm.ubuntu_cis_runner"]

  provisioner "shell" {
    inline = [
      "sudo apt-get update -qq",
      "sudo apt-get install -y -qq python3 python3-apt ca-certificates curl jq"
    ]
  }

  provisioner "ansible" {
    playbook_file = "${path.root}/../ansible/playbooks/cis-hardening.yml"
    user          = "packer"
    extra_arguments = [
      "--extra-vars",
      "ansible_python_interpreter=/usr/bin/python3"
    ]
  }

  provisioner "shell" {
    inline = [
      "sudo /usr/sbin/waagent -force -deprovision+user && export HISTSIZE=0 && sync"
    ]
  }
}
