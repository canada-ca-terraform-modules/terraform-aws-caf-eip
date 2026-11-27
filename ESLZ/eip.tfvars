## One example instance per key; the key becomes userDefinedString (Name tag: <env>-<key>-eip).
## The first is the public interface of a network appliance with several interfaces: one address per appliance, associated with
## its public interface made by terraform-aws-caf-network_interface, whose private address is pinned. Every optional key of the
## second is listed commented out; group headings match the README.

eips = {
  app-1a = {
    association = {
      network_interface_key = "app-1a-public" # key of network_interface_ids: the public interface of the appliance of zone a
      private_ip_address    = "10.210.0.4"    # the pinned private address of that interface (the interface's private_ip); an example inside a Public-1a subnet range
      allow_reassociation   = true            # AWS may move the address here even if it is associated with another resource
    }
    tags = { workload = "appliance" } # merged with the ESLZ-level tags
  }

  example01 = {
    # --- where the address comes from (the default is an Amazon address of the VPC domain) ---
    # domain                   = "vpc"                              # the only value that works; the provider refuses the standard (EC2-Classic) domain
    # address                  = "203.0.113.10"                     # an address of your own range brought to AWS (BYOIP)
    # public_ipv4_pool         = "ipv4pool-ec2-0123456789abcdef0"   # an address pool of yours; or "amazon"
    # customer_owned_ipv4_pool = "ipv4pool-coip-0123456789abcdef0"  # a customer-owned pool (Outposts)
    # ipam_pool_id             = "ipam-pool-0123456789abcdef0"      # an IPAM pool with a public IPv4 range
    # network_border_group     = "ca-central-1"                     # where the address is advertised from
    # region                   = "ca-central-1"                     # the Region of the address; the association and the reverse DNS record follow it

    # --- association: a separate aws_eip_association; ONE of an interface or an instance ---
    association = {
      network_interface_key = "app-1-eth0" # key of network_interface_ids (another interface than app-1a: one interface takes one address)
      # network_interface_id = "eni-0123456789abcdef0"   # literal id, wins over the key
      # instance_key         = "app-1"                   # key of instance_ids; instead of the interface; the instance must have exactly one interface
      # instance_id          = "i-0123456789abcdef0"     # literal id, wins over the key
      # private_ip_address   = "10.210.0.4"              # primary or secondary private address of the interface to associate with
      # allow_reassociation  = true                      # whether the address may be moved from another resource
      # region               = "ca-central-1"            # defaults to the Region of the address
    }

    # --- association inside the address (aws_eip arguments): instead of association above, not with it ---
    # network_interface_key     = "app-1a-public"      # key of network_interface_ids; or network_interface_id = "eni-..."
    # instance_key              = "app-1"              # key of instance_ids; or instance_id = "i-..."; not with an interface
    # associate_with_private_ip = "10.210.0.4"         # private address to associate with; needs an interface or an instance

    # --- reverse DNS (aws_eip_domain_name) ---
    # reverse_dns = {
    #   domain_name = "app-1a.example.ca"                             # the name the PTR record answers with; the A record is yours to make
    #   region      = "ca-central-1"                                   # defaults to the Region of the address
    #   timeouts    = { create = "10m", update = "10m", delete = "10m" }
    # }

    # timeouts = { read = "15m", update = "15m", delete = "15m" } # of the address
    # name = "custom-name" # replaces <env>-<key>-eip (letters, digits and hyphens kept, at most 256 characters)
    tags = { workload = "example" } # merged with the ESLZ-level tags
  }
}
