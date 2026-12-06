output "domain_name" {
  value = aws_route53domains_registered_domain.this.domain_name
}

output "name_servers" {
  value = local.name_servers
}
