# terraform-aws-caf-eip

CAF-compliant Terraform module for one Elastic IP (`aws_eip`) per module instance, with its association (`aws_eip_association`) and its reverse DNS record (`aws_eip_domain_name`). Aligned with aws provider `~> 6.68` (tested against `6.71.0`): every argument of the three resources is reachable through the single `eip` object, except the two listed under Scope.

The first consumer is the public interface of a network appliance with several interfaces: one address per appliance, associated with the interface that `terraform-aws-caf-network_interface` made, whose private address is pinned.

## Scope

| Always created | Created when the key is set |
| --- | --- |
| `aws_eip` | `aws_eip_association` (`association`), `aws_eip_domain_name` (`reverse_dns`) |

`scripts/coverage_check.sh hashicorp/aws 6.71.0 aws_eip` reports full parity: `aws_eip`, `aws_eip_association` and `aws_eip_domain_name` are the only resources of the `aws_eip` prefix in provider 6.71.0, so no resource is excluded.

Arguments not exposed, and why:

- `aws_eip_association.allocation_id`: the allocation is the address of this module. Associating an address made elsewhere (the case the provider documents for the association resource) is not what this module does; the module always creates the address.
- `aws_eip_association.public_ip`: the provider marks it deprecated, EC2-Classic networking having retired.

Resources the module does not create:

- The network interface and the instance the address attaches to: they have their own modules (`terraform-aws-caf-network_interface`, `terraform-aws-caf-ec2_instance`) and arrive as a literal ID or through a lookup map.
- An address for a load balancer or a NAT gateway: the provider tells you not to associate those with `network_interface` or the association resource (`AuthFailure`). Give their `allocation_id` argument the `id` output of this module instead.
- The `aws_eip` and `aws_eips` data sources, and the forward DNS A record that points a reverse DNS name at the address.
- `terraform-aws-caf-linux_virtual_machine` keeps the Elastic IP it bundles for a Linux VM; this module does not replace it.

## Usage

The provider notes that an Elastic IP may need the internet gateway to exist before the association: give the module call a `depends_on` on the gateway when the same stack makes both.

### ESLZ module block (`ESLZ/eip.tf`)

```hcl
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
```

Config is always a map keyed by name. See [`ESLZ/eip.tfvars`](ESLZ/eip.tfvars) for the full set of `eip` object parameters.

The lookup maps resolve foreign keys inside the module. Pass them straight from the modules that own the resources; the keys of `network_interface_ids` are the keys of the `network_interfaces` of `terraform-aws-caf-network_interface`, the same map `terraform-aws-caf-ec2_instance` takes:

```hcl
network_interface_ids = { for k, v in module.network_interface : k => v.id }
instance_ids          = { for k, v in module.ec2_instance : k => v.id }
```

A literal ID in the object (`network_interface_id`, `instance_id`) wins over its key and stays available for a resource outside the composition. A key missing from its map fails the plan with a message naming the key.

The module makes one address per instance. Collect them by key where another stack or resource needs them:

```hcl
app_public_ips = { for k, v in module.eip : k => v.public_ip }
app_eip_ids    = { for k, v in module.eip : k => v.id }
```

### Public interface of a network appliance

One address per appliance, associated with its public interface by its key, with the interface's pinned private address:

```hcl
eips = {
  app-1a = {
    association = {
      network_interface_key = "app-1a-public" # key of network_interface_ids
      private_ip_address    = "10.210.0.4"    # the private_ip pinned on that interface
      allow_reassociation   = true
    }
  }
}
```

The `Name` tag is `<env>-app-1a-eip`. The `public_ip` output is the appliance's public address for the configuration that refers to it, and `private_ip` the private address it maps to. `tests/appliance.tftest.hcl` plans this, and wires `terraform-aws-caf-network_interface` to this module in `tests/wiring` with only the lookup map between them.

The association is a separate resource, not the `network_interface` argument of the address, because the interface exists before the instance and the separate resource carries `allow_reassociation`. The two routes are not combined: a precondition rejects `association` beside `network_interface_key`, `network_interface_id`, `instance_key`, `instance_id` or `associate_with_private_ip`.

## Naming

`aws_eip` has no name argument: the name is the `Name` tag, `<env>-<userDefinedString>-<suffix>` with the suffix `eip` from `Documentation/Standards/AWS-Naming-and-Tagging-Suffixes.md` (already listed there). Letters, digits and hyphens are kept with their case, anything else is stripped. A tag value holds at most 256 characters with no begin or end rule; the base is cut at 252 characters so the suffix fits, and a hyphen the cut or an empty `env` leaves is trimmed. Set `eip.name` to replace the whole name (same sanitizing, cut at 256; a name with no allowed character gives the derived name). The `Name` tag always wins over a `Name` in `tags` or `eip.tags`. The association and the reverse DNS record have no name and no tags.

The committed runs in `tests/naming.tftest.hcl` cover: the default name, one-character `env` and name, stripped characters, a 300-character name (cut to 256), the length that fills the cap exactly (248 characters of name) and one below it, a cut that lands on a hyphen, an `env` and a name that sanitize to nothing, an `env` that sanitizes to nothing on its own, and a custom name (sanitized, at the cap, cut on a hyphen, `null`, with no allowed character).

## TFVars Parameters

### Address (`eip`)

| Key | Type | Required | Default |
| --- | --- | --- | --- |
| name | string, custom Name tag (letters, digits, hyphens; case kept) | No | `<env>-<userDefinedString>-eip` |
| domain | `vpc`, the only value that works (the provider refuses the standard domain) | No | `vpc` |
| address | an address of your own range brought to AWS (BYOIP) | No | an Amazon address |
| public_ipv4_pool | address pool ID, or `amazon`; the provider uses `address` when both are set | No | provider default |
| customer_owned_ipv4_pool | customer-owned address pool ID (Outposts) | No | null |
| ipam_pool_id | ID of an IPAM pool with a public IPv4 range | No | provider default |
| network_border_group | location the address is advertised from | No | provider default |
| region | Region of the address; the association and the reverse DNS record follow it unless they name their own | No | provider Region |
| network_interface_key / network_interface_id | association inside the address (see below): key of `network_interface_ids`, or a literal ID that wins over the key | No | null |
| instance_key / instance_id | association inside the address: key of `instance_ids`, or a literal ID that wins over the key; not with an interface | No | null |
| associate_with_private_ip | association inside the address: private IPv4 address to associate with; needs an interface or an instance | No | the primary address |
| timeouts | `read`, `update`, `delete` | No | absent |
| tags | map of strings, merged with the `tags` variable | No | {} |
| association | the separate association, see below | No | absent |
| reverse_dns | the reverse DNS record, see below | No | absent |

### Association (`eip.association`, `aws_eip_association`)

Use it instead of the association inside the address; a precondition rejects both. It takes exactly one of an interface or an instance.

| Key | Type | Required | Default |
| --- | --- | --- | --- |
| network_interface_key | key of `network_interface_ids` | One of the interface or the instance | n/a |
| network_interface_id | literal interface ID, wins over the key | See above | n/a |
| instance_key | key of `instance_ids`; the instance must have exactly one interface | One of the interface or the instance | n/a |
| instance_id | literal instance ID, wins over the key | See above | n/a |
| private_ip_address | primary or secondary private IPv4 address of the interface to associate with | No | the primary address |
| allow_reassociation | whether the address may be moved from another resource | No | provider default |
| region | Region of the association | No | the Region of the address |

### Reverse DNS (`eip.reverse_dns`, `aws_eip_domain_name`)

| Key | Type | Required | Default |
| --- | --- | --- | --- |
| domain_name | the name the PTR record of the address answers with | Yes | n/a |
| region | Region of the record | No | the Region of the address |
| timeouts | `create`, `update`, `delete` | No | absent |

### Variables

| Variable | Type | Resolves |
| --- | --- | --- |
| env, userDefinedString | string | the Name tag |
| tags | map of strings | tags of the address |
| network_interface_ids | map of key to ID | `association.network_interface_key` and `network_interface_key` |
| instance_ids | map of key to ID | `association.instance_key` and `instance_key` |

### Outputs

`id` and `allocation_id` (the allocation ID), `public_ip`, `public_dns`, `private_ip`, `private_dns`, `arn`, `name`, `association_id`, `network_interface_id`, `public_ipv4_pool`, `network_border_group`, `customer_owned_ip`, `carrier_ip`, `ptr_record` (set with `reverse_dns`) and `object` (the `aws_eip` resource).

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.9 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | ~> 6.68 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_aws"></a> [aws](#provider\_aws) | 6.71.0 |

## Modules

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [aws_eip.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eip) | resource |
| [aws_eip_association.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eip_association) | resource |
| [aws_eip_domain_name.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eip_domain_name) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_eip"></a> [eip](#input\_eip) | (Required) Object describing the Elastic IP (see TFVars Parameters in the README). Optional `name` key overrides the auto-derived "<env>-<userDefinedString>-eip" Name tag value. | `any` | `{}` | no |
| <a name="input_env"></a> [env](#input\_env) | (Required) env value used in name generation | `string` | n/a | yes |
| <a name="input_instance_ids"></a> [instance\_ids](#input\_instance\_ids) | Optional map of EC2 instance key to its ID. Resolves eip.association.instance\_key and eip.instance\_key. e.g. { for k, v in module.ec2\_instance : k => v.id } | `map(string)` | `{}` | no |
| <a name="input_network_interface_ids"></a> [network\_interface\_ids](#input\_network\_interface\_ids) | Optional map of network interface key to its ID. Resolves eip.association.network\_interface\_key and eip.network\_interface\_key. e.g. { for k, v in module.network\_interface : k => v.id } | `map(string)` | `{}` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags applied to the Elastic IP (merged with eip.tags) | `map(string)` | `{}` | no |
| <a name="input_userDefinedString"></a> [userDefinedString](#input\_userDefinedString) | (Required) UserDefinedString part of the name of the Elastic IP | `string` | n/a | yes |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_allocation_id"></a> [allocation\_id](#output\_allocation\_id) | Allocation ID of the Elastic IP (the same value as id) |
| <a name="output_arn"></a> [arn](#output\_arn) | Returns the ARN of the Elastic IP |
| <a name="output_association_id"></a> [association\_id](#output\_association\_id) | ID of the association with the interface or instance: of the separate association when eip.association is set, otherwise the one the address reports |
| <a name="output_carrier_ip"></a> [carrier\_ip](#output\_carrier\_ip) | Carrier IP address |
| <a name="output_customer_owned_ip"></a> [customer\_owned\_ip](#output\_customer\_owned\_ip) | Customer-owned IP address |
| <a name="output_id"></a> [id](#output\_id) | Returns the allocation ID of the Elastic IP; the value to collect by key, { for k, v in module.eip : k => v.id } |
| <a name="output_name"></a> [name](#output\_name) | Returns the Name tag of the Elastic IP |
| <a name="output_network_border_group"></a> [network\_border\_group](#output\_network\_border\_group) | Location the address is advertised from |
| <a name="output_network_interface_id"></a> [network\_interface\_id](#output\_network\_interface\_id) | ID of the network interface the address is associated with: the one of eip.association, otherwise the one the address reports |
| <a name="output_object"></a> [object](#output\_object) | Returns the full aws\_eip resource object |
| <a name="output_private_dns"></a> [private\_dns](#output\_private\_dns) | Private DNS name of the Elastic IP, as the provider reports it |
| <a name="output_private_ip"></a> [private\_ip](#output\_private\_ip) | Private IPv4 address of the Elastic IP, as the provider reports it |
| <a name="output_ptr_record"></a> [ptr\_record](#output\_ptr\_record) | DNS pointer (PTR) record of the address; set when eip.reverse\_dns is |
| <a name="output_public_dns"></a> [public\_dns](#output\_public\_dns) | Public DNS name of the Elastic IP |
| <a name="output_public_ip"></a> [public\_ip](#output\_public\_ip) | Public IPv4 address; the address to put in the configuration that refers to the appliance, collected by key with { for k, v in module.eip : k => v.public\_ip } |
| <a name="output_public_ipv4_pool"></a> [public\_ipv4\_pool](#output\_public\_ipv4\_pool) | Address pool the Elastic IP came from |
<!-- END_TF_DOCS -->
