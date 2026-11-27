terraform {
  required_version = ">= 1.9"
}

variable "eips" {
  description = "Elastic IPs to deploy, keyed by name"
  type        = any
  default     = {}
}

variable "network_interface_ids" {
  description = "Map of network interface config-name to its ID, e.g. { for k, v in module.network_interface : k => v.id }. An address picks one with association.network_interface_key (or network_interface_key), keyed by the same names."
  type        = map(string)
  default     = {}
}

variable "instance_ids" {
  description = "Map of EC2 instance config-name to its ID, e.g. { for k, v in module.ec2_instance : k => v.id }. An address picks one with association.instance_key (or instance_key)."
  type        = map(string)
  default     = {}
}

module "eip" {
  source   = "github.com/canada-ca-terraform-modules/terraform-aws-caf-eip.git?ref=v1.0.0"
  for_each = var.eips

  userDefinedString     = each.key
  env                   = var.env
  network_interface_ids = var.network_interface_ids
  instance_ids          = var.instance_ids
  eip                   = each.value
  tags                  = var.tags
}
