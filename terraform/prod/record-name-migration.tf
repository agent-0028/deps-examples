# One-time migration for dns_record and dns_alias's switch to fully qualified
# record names. State holds the old relative names ("www", "verify"), and the
# provider treats a name change as a replacement: delete, then create, with a
# moment where the record doesn't exist. Instead, drop the old addresses from
# state without destroying anything, and import the same real records under the
# renamed module calls. Route 53 sees no writes at all.
#
# Import IDs are <zone id>_<fully qualified name>_<type>. Prod only: nonprod
# has no existing records to migrate.

removed {
  from = module.stack.module.example_dns_record
  lifecycle {
    destroy = false
  }
}

removed {
  from = module.stack.module.example_dns_alias
  lifecycle {
    destroy = false
  }
}

import {
  to = module.stack.module.example_verify_record.aws_route53_record.record
  id = "Z0813594HU1KQ77NR5DC_verify.deps-examples.sproutlandscapedesign.com_TXT"
}

import {
  to = module.stack.module.example_www_alias.aws_route53_record.record
  id = "Z0813594HU1KQ77NR5DC_www.deps-examples.sproutlandscapedesign.com_A"
}
