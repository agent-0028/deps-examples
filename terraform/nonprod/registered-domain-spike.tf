# Spike for the registered_domain module, planned against a real domain.
# Plan only: never apply this branch, locally or through Deploy. Applying
# would make deps-examples manage a domain that tinisi/infra manages.
module "spike_registered_domain" {
  source    = "../modules/registered_domain"
  providers = { aws = aws.us_east_1 }

  domain_name = "sordid.band"
  name_servers = [
    "ns-596.awsdns-10.net",
    "ns-426.awsdns-53.com",
    "ns-1696.awsdns-20.co.uk",
    "ns-1229.awsdns-25.org",
  ]
  auto_renew      = true
  contact_privacy = true
  billing_privacy = true
}
