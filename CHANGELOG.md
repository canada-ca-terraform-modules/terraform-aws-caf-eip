# Changelog

All notable changes to this module are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).
This file must be updated as part of every change to this module.

## [Unreleased]

### Changed

- The README, the tfvars example, the comments and the tests describe a network appliance, with no product, design document or task named; the test file is tests/appliance.tftest.hcl. No behaviour changes. The examples use the neutral VPC key `main`.

## [1.0.0]

### Added

- Rejection runs for the association beside an inline instance and beside the inline private address, and the gateway-ordering note under Usage.
- Initial release: one Elastic IP (`aws_eip`) per module instance, declared with a single `eip = each.value`, with its association
  (`aws_eip_association`) and its reverse DNS record (`aws_eip_domain_name`). The public interface of a network appliance with several
  interfaces is the first consumer: one address per appliance, associated with the interface that
  `terraform-aws-caf-network_interface` made, whose private address is pinned.
- Provider `~> 6.68`, tested against `6.71.0`; `scripts/coverage_check.sh` reports full parity for the `aws_eip` prefix (three
  resources). Two arguments of the association are not exposed: `allocation_id` (the allocation is the address of the module) and
  `public_ip` (deprecated by the provider, EC2-Classic having retired). Every other argument is reachable, among them `address`
  (BYOIP), `public_ipv4_pool`, `customer_owned_ipv4_pool`, `ipam_pool_id`, `network_border_group`, `region` and the `timeouts` blocks.
- The association takes its interface by key from the `network_interface_ids` lookup map (the keys and values of the `network_interface`
  module's `id` outputs, the map `terraform-aws-caf-ec2_instance` takes too) or a literal `network_interface_id`, or an instance from
  `instance_ids` or a literal `instance_id`, with `private_ip_address` and `allow_reassociation`. The association inside the address
  (`network_interface_key`, `instance_key`, `associate_with_private_ip`) is also reachable. Preconditions name a missing key and reject:
  an association with none or both of an interface and an instance, the two association routes together, a private address that is
  not IPv4 or has nothing to associate with, a domain other than `vpc`, and a reverse DNS record with no `domain_name`.
- Outputs `id` and `allocation_id`, `public_ip`, `private_ip`, `public_dns`, `private_dns`, `arn`, `name`, `association_id`,
  `network_interface_id`, `public_ipv4_pool`, `network_border_group`, `customer_owned_ip`, `carrier_ip`, `ptr_record` and `object`; a
  blueprint collects the addresses by key with `{ for k, v in module.eip : k => v.public_ip }`.
- Name tag `<env>-<userDefinedString>-eip` (the suffix is in `Documentation/Standards/AWS-Naming-and-Tagging-Suffixes.md`), letters,
  digits and hyphens with the case kept, at most 256 characters, overridable with `name`. Test runs cover each feature (present and
  absent), the appliance public interface (also wired from `terraform-aws-caf-network_interface` in `tests/wiring`) and the Name tag
  limits.
