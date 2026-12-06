variable "repo" {
  default = "deps-examples"
}

variable "registered_domain_dry_run" {
  type        = bool
  default     = true
  description = "Passed to the stack's registered_domain example. The pipeline always uses the default. Set it to false only for a local plan: tofu plan -var 'registered_domain_dry_run=false'."
}
