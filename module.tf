## The core, always-created resource: the Elastic IP. The association with an interface or an instance is in association.tf and the
## reverse DNS record in domain_name.tf. The interface and the instance are made elsewhere and arrive through the lookup maps
## (variables.tf) or as literal ids.
## An association inside the address (network_interface_key / network_interface_id, instance_key / instance_id and
## associate_with_private_ip, the arguments of aws_eip) or the separate resource (the association key): use one, not both.
locals {
  ipv4-pattern = "^(25[0-5]|2[0-4][0-9]|1[0-9][0-9]|[1-9]?[0-9])(\\.(25[0-5]|2[0-4][0-9]|1[0-9][0-9]|[1-9]?[0-9])){3}$"

  # A literal id wins; otherwise the key resolves through the lookup map.
  inline-interface-key     = try(var.eip.network_interface_key, null) != null ? var.eip.network_interface_key : ""
  inline-interface-literal = try(var.eip.network_interface_id, null)
  inline-interface-set     = local.inline-interface-key != "" || local.inline-interface-literal != null
  inline-interface-id      = local.inline-interface-literal != null ? local.inline-interface-literal : try(var.network_interface_ids[local.inline-interface-key], null)

  inline-instance-key     = try(var.eip.instance_key, null) != null ? var.eip.instance_key : ""
  inline-instance-literal = try(var.eip.instance_id, null)
  inline-instance-set     = local.inline-instance-key != "" || local.inline-instance-literal != null
  inline-instance-id      = local.inline-instance-literal != null ? local.inline-instance-literal : try(var.instance_ids[local.inline-instance-key], null)

  inline-private-ip = try(var.eip.associate_with_private_ip, null)
  domain            = coalesce(try(var.eip.domain, null), "vpc")
  timeouts          = try(var.eip.timeouts, null)
}

resource "aws_eip" "this" {
  domain = local.domain

  # Where the address comes from
  address                  = try(var.eip.address, null)
  public_ipv4_pool         = try(var.eip.public_ipv4_pool, null)
  customer_owned_ipv4_pool = try(var.eip.customer_owned_ipv4_pool, null)
  ipam_pool_id             = try(var.eip.ipam_pool_id, null)
  network_border_group     = try(var.eip.network_border_group, null)
  region                   = try(var.eip.region, null)

  # Association inside the address
  network_interface         = local.inline-interface-id
  instance                  = local.inline-instance-id
  associate_with_private_ip = local.inline-private-ip

  dynamic "timeouts" {
    for_each = local.timeouts != null ? [local.timeouts] : []
    content {
      delete = try(timeouts.value.delete, null)
      read   = try(timeouts.value.read, null)
      update = try(timeouts.value.update, null)
    }
  }

  # Tags - Merging tags provided by ESLZ with tags provided by the user. Name is last so the naming standard wins.
  tags = merge(var.tags, try(var.eip.tags, {}), local.module_tag, { Name = local.eip-name })

  lifecycle {
    precondition {
      condition     = local.domain == "vpc"
      error_message = "eip.domain must be vpc: the provider refuses an address of the standard (EC2-Classic) domain after EC2-Classic's retirement. This one is ${local.domain}."
    }
    precondition {
      condition     = local.inline-interface-literal != null || local.inline-interface-key == "" || contains(keys(var.network_interface_ids), local.inline-interface-key)
      error_message = "eip.network_interface_key ${local.inline-interface-key} is not in network_interface_ids (known: ${join(", ", keys(var.network_interface_ids))}); give a literal network_interface_id or a key of the map."
    }
    precondition {
      condition     = local.inline-instance-literal != null || local.inline-instance-key == "" || contains(keys(var.instance_ids), local.inline-instance-key)
      error_message = "eip.instance_key ${local.inline-instance-key} is not in instance_ids (known: ${join(", ", keys(var.instance_ids))}); give a literal instance_id or a key of the map."
    }
    precondition {
      condition     = !(local.inline-interface-set && local.inline-instance-set)
      error_message = "eip takes a network interface (network_interface_key or network_interface_id) or an instance (instance_key or instance_id), not both: the provider documents undefined behaviour when both are set."
    }
    precondition {
      condition     = local.inline-private-ip == null || local.inline-interface-set || local.inline-instance-set
      error_message = "eip.associate_with_private_ip needs a network interface or an instance to associate with; the provider ignores it otherwise. Use eip.association.private_ip_address for the separate association resource."
    }
    precondition {
      condition     = local.inline-private-ip == null || can(regex(local.ipv4-pattern, local.inline-private-ip))
      error_message = "eip.associate_with_private_ip must be an IPv4 address (for example 10.210.0.4)."
    }
    precondition {
      condition     = try(var.eip.association, null) == null || !(local.inline-interface-set || local.inline-instance-set || local.inline-private-ip != null)
      error_message = "eip.association (the separate aws_eip_association) cannot be combined with network_interface_key, network_interface_id, instance_key, instance_id or associate_with_private_ip (the association inside the address): the two would fight over the same association. Use one."
    }
  }
}
