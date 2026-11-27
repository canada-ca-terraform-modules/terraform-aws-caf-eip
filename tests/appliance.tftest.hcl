# The public interface of a network appliance with several interfaces: one Elastic IP per appliance, associated with its public
# interface, the private address of the interface pinned because the appliance's configuration refers to it. The interface comes
# from the network_interface_ids lookup map, whose keys are the keys of the network_interfaces of terraform-aws-caf-network_interface
# (the map ec2_instance takes too), so a blueprint passes { for k, v in module.network_interface : k => v.id } with no adapter.
# The EIP key is the appliance (app-1a), the interface key is the appliance and the interface (app-1a-public); the address is not
# the interface, so the Name tag is <env>-app-1a-eip.

mock_provider "aws" {}

variables {
  env               = "G3Pg"
  userDefinedString = "app-1a"
  tags              = { environment = "prod" }
  network_interface_ids = {
    app-1a-mgmt    = "eni-0aaaaaaaaaaaaaaa0"
    app-1a-private = "eni-0aaaaaaaaaaaaaaa1"
    app-1a-public  = "eni-0aaaaaaaaaaaaaaa2"
    app-1b-public  = "eni-0bbbbbbbbbbbbbbb2"
  }
  eip = {
    association = {
      network_interface_key = "app-1a-public"
      private_ip_address    = "10.210.0.4"
      allow_reassociation   = true
    }
    tags = { workload = "appliance" }
  }
}

run "appliance_public_interface_address_is_expressible" {
  command = plan

  assert {
    condition     = aws_eip.this.domain == "vpc" && aws_eip.this.tags["Name"] == "G3Pg-app-1a-eip" && aws_eip.this.tags["workload"] == "appliance"
    error_message = "The appliance address must be a VPC address named <env>-<appliance>-eip"
  }
  assert {
    condition     = aws_eip_association.this["this"].network_interface_id == "eni-0aaaaaaaaaaaaaaa2"
    error_message = "The address must be associated with the public interface"
  }
  assert {
    condition     = aws_eip_association.this["this"].private_ip_address == "10.210.0.4" && aws_eip_association.this["this"].allow_reassociation == true
    error_message = "The association must carry the pinned private address of the public interface"
  }
}

run "appliance_in_another_zone_takes_its_own_interface" {
  command = plan

  variables {
    userDefinedString = "app-1b"
    eip = {
      association = { network_interface_key = "app-1b-public", private_ip_address = "10.210.0.20" }
    }
  }

  assert {
    condition     = aws_eip.this.tags["Name"] == "G3Pg-app-1b-eip" && aws_eip_association.this["this"].network_interface_id == "eni-0bbbbbbbbbbbbbbb2"
    error_message = "Each appliance must associate its own address with its own public interface"
  }
}

# The mocked apply gives the computed attributes values, so the link between the association and the address and the outputs the
# address configuration and the load balancer targets read can be checked. No infrastructure is touched.
run "appliance_public_address_is_published" {
  command = apply

  assert {
    condition     = aws_eip_association.this["this"].allocation_id == aws_eip.this.allocation_id
    error_message = "The association must use the allocation of the address of the module"
  }
  assert {
    condition     = output.id == aws_eip.this.allocation_id && output.allocation_id == aws_eip.this.allocation_id
    error_message = "id must be the allocation ID of the address"
  }
  assert {
    condition     = output.public_ip == aws_eip.this.public_ip && output.private_ip == aws_eip.this.private_ip && output.association_id == aws_eip_association.this["this"].id
    error_message = "The public address, the private address it maps to and the association ID must be outputs"
  }
}

# The interface module and this one wired as a blueprint does: the interface made by terraform-aws-caf-network_interface, the
# address associated with it through network_interface_ids = { for k, v in module.network_interface : k => v.id } and nothing else.
run "appliance_public_interface_is_wired_from_the_interface_module" {
  command = apply

  module {
    source = "./tests/wiring"
  }

  variables {
    subnet_ids = { main = { Public-1a = "subnet-0aaaaaaaaaaaaaaa2", Public-1b = "subnet-0bbbbbbbbbbbbbbb2" } }
    network_interfaces = {
      app-1a-public = { vpc_key = "main", subnet_key = "Public-1a", private_ip = "10.210.0.4", source_dest_check = false }
      app-1b-public = { vpc_key = "main", subnet_key = "Public-1b", private_ip = "10.210.0.20", source_dest_check = false }
    }
    eips = {
      app-1a = { association = { network_interface_key = "app-1a-public", private_ip_address = "10.210.0.4" } }
      app-1b = { association = { network_interface_key = "app-1b-public", private_ip_address = "10.210.0.20" } }
    }
  }

  assert {
    condition     = output.eip_interface_ids == { app-1a = output.interface_ids["app-1a-public"], app-1b = output.interface_ids["app-1b-public"] }
    error_message = "Each appliance address must be associated with the public interface the interface module made for it"
  }
  assert {
    condition     = output.eip_names == { app-1a = "G3Pg-app-1a-eip", app-1b = "G3Pg-app-1b-eip" } && length(output.public_ips) == 2 && length(output.allocation_ids) == 2
    error_message = "The addresses and their allocation IDs must be collectable by appliance key"
  }
}
