output "object" {
  description = "Returns the full aws_eip resource object"
  value       = aws_eip.this
}

output "id" {
  description = "Returns the allocation ID of the Elastic IP; the value to collect by key, { for k, v in module.eip : k => v.id }"
  value       = aws_eip.this.allocation_id # the provider documents id as the allocation ID
}

output "arn" {
  description = "Returns the ARN of the Elastic IP"
  value       = aws_eip.this.arn
}

output "name" {
  description = "Returns the Name tag of the Elastic IP"
  value       = local.eip-name
}

# --- resource-specific outputs below this line ---

output "allocation_id" {
  description = "Allocation ID of the Elastic IP (the same value as id)"
  value       = aws_eip.this.allocation_id
}

output "public_ip" {
  description = "Public IPv4 address; the address to put in the configuration that refers to the appliance, collected by key with { for k, v in module.eip : k => v.public_ip }"
  value       = aws_eip.this.public_ip
}

output "public_dns" {
  description = "Public DNS name of the Elastic IP"
  value       = aws_eip.this.public_dns
}

output "private_ip" {
  description = "Private IPv4 address of the Elastic IP, as the provider reports it"
  value       = aws_eip.this.private_ip
}

output "private_dns" {
  description = "Private DNS name of the Elastic IP, as the provider reports it"
  value       = aws_eip.this.private_dns
}

output "association_id" {
  description = "ID of the association with the interface or instance: of the separate association when eip.association is set, otherwise the one the address reports"
  value       = local.association != null ? aws_eip_association.this["this"].id : aws_eip.this.association_id
}

output "network_interface_id" {
  description = "ID of the network interface the address is associated with: the one of eip.association, otherwise the one the address reports"
  value       = local.association != null ? one([for a in aws_eip_association.this : a.network_interface_id]) : aws_eip.this.network_interface
}

output "public_ipv4_pool" {
  description = "Address pool the Elastic IP came from"
  value       = aws_eip.this.public_ipv4_pool
}

output "network_border_group" {
  description = "Location the address is advertised from"
  value       = aws_eip.this.network_border_group
}

output "customer_owned_ip" {
  description = "Customer-owned IP address"
  value       = aws_eip.this.customer_owned_ip
}

output "carrier_ip" {
  description = "Carrier IP address"
  value       = aws_eip.this.carrier_ip
}

output "ptr_record" {
  description = "DNS pointer (PTR) record of the address; set when eip.reverse_dns is"
  value       = one([for d in aws_eip_domain_name.this : d.ptr_record])
}
