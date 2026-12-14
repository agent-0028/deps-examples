# Resolvable DNS for an ephemeral nonprod.
#
# Nonprod's zone is a subdomain of prod's: nonprod.<prod zone>. For it to
# resolve publicly, prod's zone needs an NS record delegating the "nonprod"
# label to nonprod's nameservers. Nonprod creates that record itself, so it
# exists only while nonprod's zone does: no dangling delegation when nonprod is
# destroyed, and no change to prod between nonprod cycles.
#
# Ordering comes from the references: the record reads the zone's nameservers,
# so the zone is created first and the record destroyed first. Route 53
# requires that order: it rejects an NS record delegating to its nameservers
# before they host a zone for the name (NS_DELEGATION_AUTHORITY_CHECK).
#
# The trade-off: nonprod's state owns one record inside prod's zone. Prod
# leaves parent_zone null and never defines this record, so each resource still
# has exactly one owner.

module "parent_delegation" {
  count  = var.parent_zone == null ? 0 : 1
  source = "git::https://github.com/agent-0028/deps.git//terraform/modules/dns_record?ref=main"

  zone = var.parent_zone
  # The label under the parent: nonprod.deps-examples... minus deps-examples...
  name    = trimsuffix(module.example_hosted_zone.zone.name, ".${var.parent_zone.name}")
  type    = "NS"
  ttl     = 300
  records = formatlist("%s.", module.example_hosted_zone.name_servers)
}
