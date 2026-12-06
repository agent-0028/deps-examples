# Plan-only tests with a mocked AWS provider: no credentials or network needed.

mock_provider "aws" {
  mock_data "aws_region" {
    defaults = {
      region = "us-east-1"
    }
  }
}

variables {
  domain_name = "example.band"
  name_servers = [
    "ns-596.awsdns-10.net.",
    "ns-426.awsdns-53.com",
    "ns-1696.awsdns-20.co.uk.",
    "ns-1229.awsdns-25.org",
  ]
  auto_renew      = true
  contact_privacy = true
  billing_privacy = false
}

run "strips_trailing_dots_and_sorts_name_servers" {
  command = plan

  assert {
    condition = output.name_servers == tolist([
      "ns-1229.awsdns-25.org",
      "ns-1696.awsdns-20.co.uk",
      "ns-426.awsdns-53.com",
      "ns-596.awsdns-10.net",
    ])
    error_message = "name_servers should be stripped of trailing dots and sorted."
  }
}

run "one_name_server_block_per_name_server" {
  command = plan

  assert {
    condition     = tolist([for ns in aws_route53domains_registered_domain.this.name_server : ns.name]) == output.name_servers
    error_message = "Each name server should become one name_server block, in sorted order."
  }

  assert {
    condition     = alltrue([for ns in aws_route53domains_registered_domain.this.name_server : length(coalesce(ns.glue_ips, [])) == 0])
    error_message = "name_server blocks should have no glue IPs."
  }
}

run "transfer_lock_defaults_to_on" {
  command = plan

  assert {
    condition     = aws_route53domains_registered_domain.this.transfer_lock == true
    error_message = "transfer_lock should default to true."
  }
}

run "transfer_lock_can_be_turned_off" {
  command = plan

  variables {
    transfer_lock = false
  }

  assert {
    condition     = aws_route53domains_registered_domain.this.transfer_lock == false
    error_message = "transfer_lock = false should be passed through."
  }
}

run "contact_privacy_sets_admin_registrant_and_tech" {
  command = plan

  variables {
    contact_privacy = false
  }

  assert {
    condition = (
      aws_route53domains_registered_domain.this.admin_privacy == false &&
      aws_route53domains_registered_domain.this.registrant_privacy == false &&
      aws_route53domains_registered_domain.this.tech_privacy == false
    )
    error_message = "contact_privacy should set admin, registrant, and tech privacy together."
  }

  assert {
    condition     = aws_route53domains_registered_domain.this.billing_privacy == false
    error_message = "billing_privacy should be set on its own."
  }
}

run "passes_through_domain_and_auto_renew" {
  command = plan

  variables {
    auto_renew = false
  }

  assert {
    condition     = aws_route53domains_registered_domain.this.domain_name == "example.band"
    error_message = "domain_name should be passed through."
  }

  assert {
    condition     = aws_route53domains_registered_domain.this.auto_renew == false
    error_message = "auto_renew should be passed through."
  }
}

run "fails_outside_us_east_1" {
  command = plan

  override_data {
    target = data.aws_region.current
    values = {
      region = "us-west-2"
    }
  }

  expect_failures = [
    aws_route53domains_registered_domain.this,
  ]
}
