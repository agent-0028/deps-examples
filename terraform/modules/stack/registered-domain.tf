# Example only: it plans to nothing by default, in every environment.
#
# A registered domain should be managed from exactly one place, and this
# repo doesn't own one, so the example never takes a domain over. It still
# runs in every plan, so a change to the module's interface breaks it
# visibly. For a fuller check, plan locally with dry run off, and never
# apply that plan:
#
#   tofu plan -var 'registered_domain_dry_run=false'
#
# example.com is reserved, so an accidental apply fails instead of taking
# over a real domain. Replace it with your own domain when copying this.
module "example_registered_domain" {
  count     = var.registered_domain_dry_run ? 0 : 1
  source    = "git::https://github.com/agent-0028/deps.git//terraform/modules/registered_domain?ref=main"
  providers = { aws = aws.us_east_1 }

  domain_name     = "example.com"
  name_servers    = module.example_hosted_zone.name_servers
  auto_renew      = true
  contact_privacy = true
  billing_privacy = true
}
