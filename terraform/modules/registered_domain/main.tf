terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

variable "domain_name" {
  type        = string
  description = "A domain already registered with Route 53 Domains in this account. The module takes it over; it never registers a domain."
}

variable "name_servers" {
  type        = list(string)
  description = "Nameservers to set at the registrar, usually the hosted zone's. Trailing dots are stripped, and the list is sorted to match how the registrar reports it."
}

variable "auto_renew" {
  type        = bool
  description = "Whether the registration renews automatically."
}

variable "transfer_lock" {
  type        = bool
  default     = true
  description = "Whether the domain is locked against transfer. On by default; turn it off only for a planned transfer, or for a TLD that doesn't support the lock."
}

variable "contact_privacy" {
  type        = bool
  description = "WHOIS privacy for the admin, registrant, and tech contacts. The provider requires all three to match, so one input sets them together."
}

variable "billing_privacy" {
  type        = bool
  description = "WHOIS privacy for the billing contact."
}
