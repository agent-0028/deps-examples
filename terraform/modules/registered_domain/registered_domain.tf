data "aws_region" "current" {}

locals {
  name_servers = sort([for ns in var.name_servers : trimsuffix(ns, ".")])
}

resource "aws_route53domains_registered_domain" "this" {
  domain_name = var.domain_name

  auto_renew         = var.auto_renew
  transfer_lock      = var.transfer_lock
  admin_privacy      = var.contact_privacy
  registrant_privacy = var.contact_privacy
  tech_privacy       = var.contact_privacy
  billing_privacy    = var.billing_privacy

  dynamic "name_server" {
    for_each = local.name_servers
    content {
      name = name_server.value
    }
  }

  lifecycle {
    precondition {
      condition     = data.aws_region.current.region == "us-east-1"
      error_message = "registered_domain needs an AWS provider in us-east-1, where the Route 53 Domains API lives. Pass one with providers = { aws = aws.us_east_1 }."
    }
  }
}
