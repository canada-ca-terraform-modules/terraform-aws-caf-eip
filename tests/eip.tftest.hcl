# One run per feature, proving both presence (when configured) and absence (when not). The base object is the smallest valid
# Elastic IP: an empty one. The public interface of a network appliance is in appliance.tftest.hcl.
# A rejection run breaks only the rule it names and sits beside an accepting run of the same fixture.
# An argument the module passes through unchanged (public_ipv4_pool, ...) has no absence to observe in a plan: an unset optional
# argument is unknown until the provider answers, so only the blocks and the resources test their absence.

mock_provider "aws" {}

variables {
  env               = "Dev"
  userDefinedString = "myapp"
  tags              = { environment = "test" }
  network_interface_ids = {
    Dev-app-mgmt    = "eni-0123456789abcdef0"
    Dev-app-private = "eni-0123456789abcdef1"
    Dev-app-public  = "eni-0123456789abcdef2"
  }
  instance_ids = { Dev-app = "i-0123456789abcdef0" }
  eip          = {}
}

# ---------------------------------------------------------------------------
# the address alone: a VPC address, no association, no reverse DNS
# ---------------------------------------------------------------------------
run "default_address_only" {
  command = plan

  assert {
    condition     = aws_eip.this.domain == "vpc"
    error_message = "The address must be for use in a VPC by default"
  }
  assert {
    condition     = length(aws_eip_association.this) == 0 && length(aws_eip_domain_name.this) == 0
    error_message = "No association and no reverse DNS record must be created by default"
  }
  assert {
    condition     = aws_eip.this.timeouts == null
    error_message = "No timeouts block must be set by default"
  }
}

run "tags_are_merged_with_module_tag" {
  command = plan

  variables {
    eip = { tags = { owner = "team-x", environment = "object" } }
  }

  assert {
    condition     = aws_eip.this.tags["environment"] == "object" && aws_eip.this.tags["owner"] == "team-x"
    error_message = "Object tags must be merged over the wrapper tags"
  }
  assert {
    condition     = aws_eip.this.tags["module"] == "terraform-aws-caf-eip"
    error_message = "The module tag must be set"
  }
}

# ---------------------------------------------------------------------------
# where the address comes from
# ---------------------------------------------------------------------------
run "address_from_a_byoip_pool" {
  command = plan

  variables {
    eip = {
      address          = "203.0.113.10"
      public_ipv4_pool = "ipv4pool-ec2-0123456789abcdef0"
    }
  }

  assert {
    condition     = aws_eip.this.address == "203.0.113.10" && aws_eip.this.public_ipv4_pool == "ipv4pool-ec2-0123456789abcdef0"
    error_message = "address and public_ipv4_pool must reach the Elastic IP"
  }
}

run "address_from_an_ipam_pool_in_a_border_group" {
  command = plan

  variables {
    eip = {
      ipam_pool_id         = "ipam-pool-0123456789abcdef0"
      network_border_group = "ca-central-1"
    }
  }

  assert {
    condition     = aws_eip.this.ipam_pool_id == "ipam-pool-0123456789abcdef0" && aws_eip.this.network_border_group == "ca-central-1"
    error_message = "ipam_pool_id and network_border_group must reach the Elastic IP"
  }
}

run "address_from_a_customer_owned_pool" {
  command = plan

  variables {
    eip = { customer_owned_ipv4_pool = "ipv4pool-coip-0123456789abcdef0" }
  }

  assert {
    condition     = aws_eip.this.customer_owned_ipv4_pool == "ipv4pool-coip-0123456789abcdef0"
    error_message = "customer_owned_ipv4_pool must reach the Elastic IP"
  }
}

run "region_and_timeouts_reach_the_address" {
  command = plan

  variables {
    eip = {
      region   = "ca-west-1"
      timeouts = { read = "5m", update = "6m", delete = "7m" }
    }
  }

  assert {
    condition     = aws_eip.this.region == "ca-west-1"
    error_message = "region must reach the Elastic IP"
  }
  assert {
    condition     = aws_eip.this.timeouts.read == "5m" && aws_eip.this.timeouts.update == "6m" && aws_eip.this.timeouts.delete == "7m"
    error_message = "timeouts must reach the Elastic IP"
  }
}

run "domain_vpc_is_accepted" {
  command = plan

  variables {
    eip = { domain = "vpc" }
  }

  assert {
    condition     = aws_eip.this.domain == "vpc"
    error_message = "domain vpc must be accepted"
  }
}

run "domain_standard_is_rejected" {
  command = plan

  variables {
    eip = { domain = "standard" }
  }

  expect_failures = [aws_eip.this]
}

# ---------------------------------------------------------------------------
# the association (aws_eip_association): by interface key, literal id, or instance
# ---------------------------------------------------------------------------
run "association_by_interface_key" {
  command = plan

  variables {
    eip = {
      association = { network_interface_key = "Dev-app-public" }
    }
  }

  assert {
    condition     = length(aws_eip_association.this) == 1 && aws_eip_association.this["this"].network_interface_id == "eni-0123456789abcdef2"
    error_message = "The association must take the interface the key names in network_interface_ids"
  }
}

run "association_by_interface_literal_wins_over_the_key" {
  command = plan

  variables {
    eip = {
      association = { network_interface_key = "not-in-the-map", network_interface_id = "eni-0aaaaaaaaaaaaaaaa" }
    }
  }

  assert {
    condition     = aws_eip_association.this["this"].network_interface_id == "eni-0aaaaaaaaaaaaaaaa"
    error_message = "A literal network_interface_id must win over network_interface_key"
  }
}

run "association_by_instance_key" {
  command = plan

  variables {
    eip = {
      association = { instance_key = "Dev-app" }
    }
  }

  assert {
    condition     = aws_eip_association.this["this"].instance_id == "i-0123456789abcdef0"
    error_message = "The association must take the instance the key names in instance_ids"
  }
}

run "association_by_instance_literal" {
  command = plan

  variables {
    eip = {
      association = { instance_id = "i-0aaaaaaaaaaaaaaaa" }
    }
  }

  assert {
    condition     = aws_eip_association.this["this"].instance_id == "i-0aaaaaaaaaaaaaaaa"
    error_message = "A literal instance_id must reach the association"
  }
}

run "association_private_address_and_reassociation" {
  command = plan

  variables {
    eip = {
      association = {
        network_interface_key = "Dev-app-public"
        private_ip_address    = "10.210.0.4"
        allow_reassociation   = true
      }
    }
  }

  assert {
    condition     = aws_eip_association.this["this"].private_ip_address == "10.210.0.4" && aws_eip_association.this["this"].allow_reassociation == true
    error_message = "private_ip_address and allow_reassociation must reach the association"
  }
}

run "association_region_follows_the_address" {
  command = plan

  variables {
    eip = {
      region      = "ca-west-1"
      association = { network_interface_key = "Dev-app-public" }
    }
  }

  assert {
    condition     = aws_eip_association.this["this"].region == "ca-west-1"
    error_message = "The association must be managed in the Region of the address unless it names its own"
  }
}

run "association_region_can_differ_when_named" {
  command = plan

  variables {
    eip = {
      region      = "ca-west-1"
      association = { network_interface_key = "Dev-app-public", region = "ca-central-1" }
    }
  }

  assert {
    condition     = aws_eip_association.this["this"].region == "ca-central-1"
    error_message = "A region named in the association must win"
  }
}

run "association_unknown_interface_key_is_rejected" {
  command = plan

  variables {
    eip = {
      association = { network_interface_key = "nope" }
    }
  }

  expect_failures = [aws_eip_association.this]
}

run "association_unknown_instance_key_is_rejected" {
  command = plan

  variables {
    eip = {
      association = { instance_key = "nope" }
    }
  }

  expect_failures = [aws_eip_association.this]
}

run "association_without_a_target_is_rejected" {
  command = plan

  variables {
    eip = {
      association = { private_ip_address = "10.210.0.4" }
    }
  }

  expect_failures = [aws_eip_association.this]
}

run "association_with_an_interface_and_an_instance_is_rejected" {
  command = plan

  variables {
    eip = {
      association = { network_interface_key = "Dev-app-public", instance_key = "Dev-app" }
    }
  }

  expect_failures = [aws_eip_association.this]
}

run "association_with_an_interface_and_an_inline_instance_is_rejected" {
  command = plan

  variables {
    eip = {
      instance_key = "Dev-app"
      association  = { network_interface_key = "Dev-app-public" }
    }
  }

  expect_failures = [aws_eip.this]
}

run "association_beside_the_inline_private_address_is_rejected" {
  command = plan

  variables {
    eip = {
      associate_with_private_ip = "10.210.0.4"
      association               = { network_interface_key = "Dev-app-public" }
    }
  }

  expect_failures = [aws_eip.this]
}

run "association_private_address_must_be_ipv4" {
  command = plan

  variables {
    eip = {
      association = { network_interface_key = "Dev-app-public", private_ip_address = "10.210.0.400" }
    }
  }

  expect_failures = [aws_eip_association.this]
}

# ---------------------------------------------------------------------------
# the association inside the address (the instance, network_interface and associate_with_private_ip arguments of aws_eip)
# ---------------------------------------------------------------------------
run "inline_association_by_interface_key" {
  command = plan

  variables {
    eip = {
      network_interface_key     = "Dev-app-public"
      associate_with_private_ip = "10.210.0.4"
    }
  }

  assert {
    condition     = aws_eip.this.network_interface == "eni-0123456789abcdef2" && aws_eip.this.associate_with_private_ip == "10.210.0.4"
    error_message = "The address must take the interface the key names, and the private address to associate with"
  }
  assert {
    condition     = length(aws_eip_association.this) == 0
    error_message = "An association inside the address must not create the separate association resource"
  }
}

run "inline_association_by_instance_key" {
  command = plan

  variables {
    eip = { instance_key = "Dev-app" }
  }

  assert {
    condition     = aws_eip.this.instance == "i-0123456789abcdef0"
    error_message = "The address must take the instance the key names in instance_ids"
  }
}

run "inline_association_literals_win_over_keys" {
  command = plan

  variables {
    eip = {
      network_interface_key = "nope"
      network_interface_id  = "eni-0aaaaaaaaaaaaaaaa"
    }
  }

  assert {
    condition     = aws_eip.this.network_interface == "eni-0aaaaaaaaaaaaaaaa"
    error_message = "A literal network_interface_id must win over network_interface_key"
  }
}

run "inline_unknown_interface_key_is_rejected" {
  command = plan

  variables {
    eip = { network_interface_key = "nope" }
  }

  expect_failures = [aws_eip.this]
}

run "inline_unknown_instance_key_is_rejected" {
  command = plan

  variables {
    eip = { instance_key = "nope" }
  }

  expect_failures = [aws_eip.this]
}

run "inline_instance_and_interface_are_rejected" {
  command = plan

  variables {
    eip = { network_interface_key = "Dev-app-public", instance_key = "Dev-app" }
  }

  expect_failures = [aws_eip.this]
}

run "inline_private_address_without_a_target_is_rejected" {
  command = plan

  variables {
    eip = { associate_with_private_ip = "10.210.0.4" }
  }

  expect_failures = [aws_eip.this]
}

run "inline_private_address_must_be_ipv4" {
  command = plan

  variables {
    eip = { network_interface_key = "Dev-app-public", associate_with_private_ip = "10.210.0.400" }
  }

  expect_failures = [aws_eip.this]
}

run "inline_association_and_association_resource_are_rejected" {
  command = plan

  variables {
    eip = {
      network_interface_key = "Dev-app-public"
      association           = { network_interface_key = "Dev-app-public" }
    }
  }

  expect_failures = [aws_eip.this]
}

# ---------------------------------------------------------------------------
# the reverse DNS record (aws_eip_domain_name)
# ---------------------------------------------------------------------------
run "reverse_dns_present" {
  command = plan

  variables {
    eip = {
      reverse_dns = { domain_name = "app-1a.example.ca" }
    }
  }

  assert {
    condition     = length(aws_eip_domain_name.this) == 1 && aws_eip_domain_name.this["this"].domain_name == "app-1a.example.ca"
    error_message = "The reverse DNS record must carry the domain name"
  }
  assert {
    condition     = length(aws_eip_association.this) == 0
    error_message = "A reverse DNS record must not create an association"
  }
}

run "reverse_dns_region_and_timeouts" {
  command = plan

  variables {
    eip = {
      region = "ca-west-1"
      reverse_dns = {
        domain_name = "app-1a.example.ca"
        timeouts    = { create = "5m", update = "6m", delete = "7m" }
      }
    }
  }

  assert {
    condition     = aws_eip_domain_name.this["this"].region == "ca-west-1"
    error_message = "The reverse DNS record must be managed in the Region of the address"
  }
  assert {
    condition     = aws_eip_domain_name.this["this"].timeouts.create == "5m" && aws_eip_domain_name.this["this"].timeouts.update == "6m" && aws_eip_domain_name.this["this"].timeouts.delete == "7m"
    error_message = "timeouts must reach the reverse DNS record"
  }
}

run "reverse_dns_without_a_domain_name_is_rejected" {
  command = plan

  variables {
    eip = {
      reverse_dns = { region = "ca-central-1" }
    }
  }

  expect_failures = [aws_eip_domain_name.this]
}

run "reverse_dns_with_a_region_is_accepted" {
  command = plan

  variables {
    eip = {
      reverse_dns = { domain_name = "app-1a.example.ca", region = "ca-central-1" }
    }
  }

  assert {
    condition     = aws_eip_domain_name.this["this"].region == "ca-central-1"
    error_message = "The reverse DNS record must take the Region it names"
  }
}
