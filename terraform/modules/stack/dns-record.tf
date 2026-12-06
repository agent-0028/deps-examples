module "example_verify_record" {
  source = "git::https://github.com/agent-0028/deps.git//terraform/modules/dns_record?ref=main"

  zone    = module.example_hosted_zone.zone
  name    = "verify"
  type    = "TXT"
  records = ["deps-examples-dns-record-example"]
  ttl     = 300
}
