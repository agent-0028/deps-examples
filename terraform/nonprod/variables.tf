variable "repo" {
  default = "deps-examples"
}

variable "registered_domain_dry_run" {
  type        = bool
  default     = true
  description = "Passed to the stack's registered_domain example. The pipeline always uses the default. Set it to false only for a local plan: tofu plan -var 'registered_domain_dry_run=false'."
}

variable "parent_zone" {
  description = "External dependency: prod's example zone, to delegate nonprod's zone from. Copied from prod's zone_id and zone_name outputs; changes only if prod's zone is replaced."
  type = object({
    id   = string
    name = string
  })
  default = {
    id   = "Z0813594HU1KQ77NR5DC"
    name = "deps-examples.sproutlandscapedesign.com"
  }
}
