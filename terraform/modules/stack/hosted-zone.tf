module "example_hosted_zone" {
  source = "git::https://github.com/agent-0028/deps.git//terraform/modules/hosted_zone?ref=main"

  # A subdomain of sproutlandscapedesign.com, whose zone is managed outside this repo; see External
  # dependencies in the README. example.com can't be used here: AWS reserves it.
  name    = "deps-examples.sproutlandscapedesign.com"
  env     = var.config.env
  is-prod = var.config.is_prod
  repo    = var.config.repo

  delegation_set_id = var.delegation_set_id
}
