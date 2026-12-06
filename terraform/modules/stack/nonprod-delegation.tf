# Resolvable DNS for an ephemeral nonprod.
#
# Nonprod's zone is a subdomain of prod's: nonprod.<prod zone>. For it to
# resolve publicly, prod's zone needs an NS record pointing the "nonprod" label
# at nonprod's nameservers. A new zone normally gets new, random nameservers,
# so destroying and redeploying nonprod would break that record every time.
#
# Instead, prod owns a reusable delegation set: four fixed nameservers. Nonprod
# creates its zone with that set (see delegation_set_id in nonprod's
# variables.tf), so its nameservers never change, and the NS record below never
# needs updating. While nonprod is destroyed, lookups under it simply fail.
#
# Prod only: count is 0 in nonprod.

resource "aws_route53_delegation_set" "nonprod" {
  count          = var.config.is_prod ? 1 : 0
  reference_name = "deps-examples-nonprod"
}

module "nonprod_delegation" {
  count  = var.config.is_prod ? 1 : 0
  source = "git::https://github.com/agent-0028/deps.git//terraform/modules/dns_record?ref=main"

  zone    = module.example_hosted_zone.zone
  name    = "nonprod" # nonprod's env, which names its subdomain
  type    = "NS"
  ttl     = 300
  records = formatlist("%s.", aws_route53_delegation_set.nonprod[0].name_servers)
}

# Route 53 won't create a zone whose nameservers overlap its parent zone's.
# A new delegation set's nameservers could, by chance, overlap prod's zone. This
# warns in the prod plan before any nonprod zone fails to create. To fix it,
# change reference_name, which replaces the set with one that has new
# nameservers.
check "nonprod_delegation_set_is_distinct" {
  assert {
    # Nonprod has no delegation set, so the check passes there outright instead of
    # waiting on the new zone's nameservers.
    condition = length(aws_route53_delegation_set.nonprod) == 0 ? true : length(setintersection(
      toset(aws_route53_delegation_set.nonprod[0].name_servers),
      toset(module.example_hosted_zone.name_servers),
    )) == 0
    error_message = "The nonprod delegation set shares a nameserver with the example zone, so the nonprod zone would fail to create. Change reference_name to replace the set."
  }
}
