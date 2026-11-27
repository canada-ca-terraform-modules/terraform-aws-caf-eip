## The association of the address with a network interface or an instance, as its own resource (aws_eip_association). It is the route
## for the public interface of a network appliance: the interface exists before the instance, so the address is associated with the interface by key.
## The allocation is the address of this module; associating an address made elsewhere is not what this module does.
locals {
  association = try(var.eip.association, null)

  # A literal id wins; otherwise the key resolves through the lookup map.
  association-interface-key     = try(local.association.network_interface_key, null) != null ? local.association.network_interface_key : ""
  association-interface-literal = try(local.association.network_interface_id, null)
  association-interface-set     = local.association-interface-key != "" || local.association-interface-literal != null
  association-interface-id      = local.association-interface-literal != null ? local.association-interface-literal : try(var.network_interface_ids[local.association-interface-key], null)

  association-instance-key     = try(local.association.instance_key, null) != null ? local.association.instance_key : ""
  association-instance-literal = try(local.association.instance_id, null)
  association-instance-set     = local.association-instance-key != "" || local.association-instance-literal != null
  association-instance-id      = local.association-instance-literal != null ? local.association-instance-literal : try(var.instance_ids[local.association-instance-key], null)

  association-private-ip = try(local.association.private_ip_address, null)
}

resource "aws_eip_association" "this" {
  for_each = local.association != null ? { this = local.association } : {}

  allocation_id        = aws_eip.this.allocation_id
  network_interface_id = local.association-interface-id
  instance_id          = local.association-instance-id
  private_ip_address   = local.association-private-ip
  allow_reassociation  = try(each.value.allow_reassociation, null)
  region               = try(each.value.region, null) != null ? each.value.region : try(var.eip.region, null)

  lifecycle {
    precondition {
      condition     = local.association-interface-literal != null || local.association-interface-key == "" || contains(keys(var.network_interface_ids), local.association-interface-key)
      error_message = "eip.association.network_interface_key ${local.association-interface-key} is not in network_interface_ids (known: ${join(", ", keys(var.network_interface_ids))}); give a literal network_interface_id or a key of the map."
    }
    precondition {
      condition     = local.association-instance-literal != null || local.association-instance-key == "" || contains(keys(var.instance_ids), local.association-instance-key)
      error_message = "eip.association.instance_key ${local.association-instance-key} is not in instance_ids (known: ${join(", ", keys(var.instance_ids))}); give a literal instance_id or a key of the map."
    }
    precondition {
      condition     = local.association-interface-set != local.association-instance-set
      error_message = "eip.association takes one network interface (network_interface_key or network_interface_id) or one instance (instance_key or instance_id), not none and not both: the provider requires exactly one of instance_id and network_interface_id."
    }
    precondition {
      condition     = local.association-private-ip == null || can(regex(local.ipv4-pattern, local.association-private-ip))
      error_message = "eip.association.private_ip_address must be an IPv4 address (for example 10.210.0.4)."
    }
  }
}
