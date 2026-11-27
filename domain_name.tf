## The reverse DNS (PTR) record of the address (aws_eip_domain_name). The forward A record that points the domain name at the public IP
## is the caller's to make (the public_ip output feeds it); the module creates only the record on the address.
locals {
  reverse-dns = try(var.eip.reverse_dns, null)
}

resource "aws_eip_domain_name" "this" {
  for_each = local.reverse-dns != null ? { this = local.reverse-dns } : {}

  allocation_id = aws_eip.this.allocation_id
  domain_name   = try(each.value.domain_name, null)
  region        = try(each.value.region, null) != null ? each.value.region : try(var.eip.region, null)

  dynamic "timeouts" {
    for_each = try(each.value.timeouts, null) != null ? [each.value.timeouts] : []
    content {
      create = try(timeouts.value.create, null)
      delete = try(timeouts.value.delete, null)
      update = try(timeouts.value.update, null)
    }
  }

  lifecycle {
    precondition {
      condition     = try(each.value.domain_name, "") != ""
      error_message = "eip.reverse_dns needs a domain_name (the name the PTR record of the address answers with)."
    }
  }
}
