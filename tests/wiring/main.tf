## Test harness for appliance.tftest.hcl: the network interface module and this module wired as an ESLZ blueprint does, with only
## the lookup map between them (no adapter). Not a deployable module.
terraform {
  required_version = ">= 1.9"
}

variable "env" {
  type = string
}

variable "subnet_ids" {
  type = map(map(string))
}

variable "network_interfaces" {
  type = any
}

variable "eips" {
  type = any
}

module "network_interface" {
  source   = "github.com/canada-ca-terraform-modules/terraform-aws-caf-network_interface.git?ref=v1.0.0"
  for_each = var.network_interfaces

  userDefinedString = each.key
  env               = var.env
  subnet_ids        = var.subnet_ids
  network_interface = each.value
}

module "eip" {
  source   = "../.."
  for_each = var.eips

  userDefinedString     = each.key
  env                   = var.env
  network_interface_ids = { for k, v in module.network_interface : k => v.id }
  eip                   = each.value
}

output "interface_ids" {
  value = { for k, v in module.network_interface : k => v.id }
}

output "eip_interface_ids" {
  value = { for k, v in module.eip : k => v.network_interface_id }
}

output "eip_names" {
  value = { for k, v in module.eip : k => v.name }
}

output "public_ips" {
  value = { for k, v in module.eip : k => v.public_ip }
}

output "allocation_ids" {
  value = { for k, v in module.eip : k => v.id }
}
