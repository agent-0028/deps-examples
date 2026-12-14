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

variable "parent_zone" {
  type = object({
    id   = string
    name = string
  })
  default     = null
  description = "A zone to delegate this environment's zone from, if any. Nonprod passes prod's zone; prod leaves it null, because its parent is managed outside this repo."
}
