variable "config" {
  type = object({
    aws_region = string
    env_prefix = string
    env_suffix = string
    env        = string
    is_prod    = bool
    repo       = string
  })
  description = "Environment configuration from the deps config module, passed in by the root module."
}

variable "example_object_content" {
  type        = string
  description = "Text file body uploaded by the object module example; typically differs per environment."
}

variable "registered_domain_dry_run" {
  type        = bool
  default     = true
  description = "When true, the registered_domain example creates no resources. Only set it to false for a local plan; never apply with it off."
}

variable "delegation_set_id" {
  type        = string
  default     = null
  description = "Reusable delegation set for the example zone. Nonprod passes prod's set so its nameservers never change; prod leaves it null."
}
