variable "tags" {
  description = "Tags applied to the Elastic IP (merged with eip.tags)"
  type        = map(string)
  default     = {}
}

variable "env" {
  description = "(Required) env value used in name generation"
  type        = string
}

variable "userDefinedString" {
  description = "(Required) UserDefinedString part of the name of the Elastic IP"
  type        = string
}

variable "network_interface_ids" {
  description = "Optional map of network interface key to its ID. Resolves eip.association.network_interface_key and eip.network_interface_key. e.g. { for k, v in module.network_interface : k => v.id }"
  type        = map(string)
  default     = {}
}

variable "instance_ids" {
  description = "Optional map of EC2 instance key to its ID. Resolves eip.association.instance_key and eip.instance_key. e.g. { for k, v in module.ec2_instance : k => v.id }"
  type        = map(string)
  default     = {}
}

variable "eip" {
  description = "(Required) Object describing the Elastic IP (see TFVars Parameters in the README). Optional `name` key overrides the auto-derived \"<env>-<userDefinedString>-eip\" Name tag value."
  type        = any
  default     = {}
}
